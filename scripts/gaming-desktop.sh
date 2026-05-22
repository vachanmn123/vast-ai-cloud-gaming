#!/bin/bash
set -e

export DISPLAY=${DISPLAY:-:0}
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/tmp/runtime-user}
export DBUS_SESSION_BUS_ADDRESS="unix:path=/tmp/dbus-session"

PROC_NAME="${PROC_NAME:-gaming-desktop}"

log() { echo "[${PROC_NAME}] $*"; }

cleanup() {
    log "Shutting down gaming session..."
    kill $(jobs -p) 2>/dev/null
    sleep 1
    kill -9 $(jobs -p) 2>/dev/null
    wait 2>/dev/null
}
trap cleanup EXIT

# -- GPU detection (works inside Docker)
detect_gpu() {
    if nvidia-smi &>/dev/null || ls /dev/nvidia* &>/dev/null 2>&1; then
        echo "nvidia"
    elif ls /dev/dri/renderD* &>/dev/null 2>&1; then
        # Check if AMD by looking at driver symlink
        if readlink /sys/class/drm/card*/device/driver 2>/dev/null | grep -qi "amdgpu"; then
            echo "amd"
        else
            echo "dri"
        fi
    else
        echo "none"
    fi
}

# -- Xorg configuration
setup_xorg() {
    if [ -f /etc/X11/xorg.conf.d/99-headless.conf ]; then
        log "Xorg already configured"
        return 0
    fi

    local gpu_type
    gpu_type=$(detect_gpu)
    mkdir -p /etc/X11/xorg.conf.d

    case "$gpu_type" in
        nvidia)
            log "Configuring Xorg for NVIDIA GPU"
            cat > /etc/X11/xorg.conf.d/99-headless.conf << 'XORG'
Section "Device"
    Identifier  "NVIDIA"
    Driver      "nvidia"
    Option      "AllowEmptyInitialConfiguration" "True"
    Option      "ConnectedMonitor" "DFP-0"
    Option      "CustomEDID" "DFP-0:/etc/X11/edid.bin"
EndSection
XORG
            ;;
        amd)
            log "Configuring Xorg for AMD GPU"
            cat > /etc/X11/xorg.conf.d/99-headless.conf << 'XORG'
Section "Device"
    Identifier  "AMD"
    Driver      "amdgpu"
EndSection
XORG
            ;;
        dri)
            log "Configuring Xorg for modesetting driver"
            cat > /etc/X11/xorg.conf.d/99-headless.conf << 'XORG'
Section "Device"
    Identifier  "GPU"
    Driver      "modesetting"
    Option      "AccelMethod" "glamor"
EndSection
XORG
            ;;
        *)
            log "No GPU detected — using Xvfb virtual display"
            cat > /etc/X11/xorg.conf.d/99-headless.conf << 'XORG'
Section "Device"
    Identifier  "VirtualGPU"
    Driver      "dummy"
    Option      "VideoRAM" "256000"
EndSection
Section "Monitor"
    Identifier  "VirtualMonitor"
    Option      "PreferredMode" "1920x1080"
EndSection
Section "Screen"
    Identifier  "VirtualScreen"
    Device      "VirtualGPU"
    Monitor     "VirtualMonitor"
    DefaultDepth 24
    SubSection "Display"
        Depth 24
        Modes "1920x1080"
    EndSubSection
EndSection
XORG
            ;;
    esac
}

# -- DBus session bus
start_dbus() {
    if [ -z "$DBUS_SESSION_BUS_PID" ] || ! kill -0 "$DBUS_SESSION_BUS_PID" 2>/dev/null; then
        mkdir -p "$XDG_RUNTIME_DIR"
        chmod 700 "$XDG_RUNTIME_DIR"
        dbus-daemon --session --fork --print-pid --address="$DBUS_SESSION_BUS_ADDRESS"
        export DBUS_SESSION_BUS_PID=$!
        log "DBus session bus started (PID: $DBUS_SESSION_BUS_PID)"
    fi
}

# -- PulseAudio (system mode)
start_pulse() {
    if pulseaudio --check 2>/dev/null; then
        log "PulseAudio already running"
        return 0
    fi
    pulseaudio --start --disallow-exit --exit-idle-time=-1 2>/dev/null || true
    log "PulseAudio started"
}

# -- Xorg display server
start_xorg() {
    if xdpyinfo -display "$DISPLAY" &>/dev/null 2>&1; then
        log "Xorg already running on $DISPLAY"
        return 0
    fi

    rm -f /tmp/.X*-lock /tmp/.X11-unix/X* 2>/dev/null || true

    log "Starting Xorg on $DISPLAY..."
    Xorg "$DISPLAY" \
        -nolisten tcp \
        -noreset \
        +extension GLX \
        +extension RENDER \
        +extension RANDR \
        -logfile /var/log/xorg.log \
        -configdir /etc/X11/xorg.conf.d \
        &
    XORG_PID=$!

    for i in $(seq 1 30); do
        if xdpyinfo -display "$DISPLAY" &>/dev/null 2>&1; then
            log "Xorg ready on $DISPLAY (PID: $XORG_PID)"
            return 0
        fi
        sleep 1
    done

    log "Xorg failed to start. Xorg log:"
    tail -30 /var/log/xorg.log >&2 || true
    return 1
}

# -- XFCE desktop
start_xfce() {
    if pgrep -f "xfce4-session" >/dev/null 2>&1; then
        log "XFCE already running"
        return 0
    fi

    log "Starting XFCE desktop..."
    export DISPLAY
    export DBUS_SESSION_BUS_ADDRESS
    export XDG_RUNTIME_DIR
    startxfce4 &
    sleep 4

    if pgrep -f "xfce4-session" >/dev/null 2>&1; then
        log "XFCE desktop started"
    else
        log "WARNING: XFCE may not have started. Continuing anyway..."
    fi
}

# -- Sunshine streaming server
start_sunshine() {
    if pgrep -x "sunshine" >/dev/null 2>&1; then
        log "Sunshine already running"
        return 0
    fi

    log "Starting Sunshine streaming server..."
    export DISPLAY

    # Default config dir
    mkdir -p /home/user/.config/sunshine

    # Generate default config if missing
    if [ ! -f /home/user/.config/sunshine/sunshine.conf ]; then
        cat > /home/user/.config/sunshine/sunshine.conf << 'EOF'
output_name = 0
resolutions = [
    1920x1080,
    2560x1440,
    3840x2160
]
fps = [10,30,60,90,120]
origin_pin_allowed = pc
address_family = both
port = 47989
EOF
    fi

    # Set web UI credentials if provided (hash them via sunshine CLI)
    if [ -n "$SUNSHINE_USER" ] && [ -n "$SUNSHINE_PASS" ] && [ ! -f /home/user/.config/sunshine/.sunshine_creds ]; then
        sunshine --creds "$SUNSHINE_USER" "$SUNSHINE_PASS" 2>/dev/null && \
            touch /home/user/.config/sunshine/.sunshine_creds || true
    fi

    chown -R 1001:1001 /home/user/.config/sunshine 2>/dev/null || true

    sunshine &
    sleep 3

    if pgrep -x "sunshine" >/dev/null 2>&1; then
        log "Sunshine streaming server started"
        log "Web UI: http://localhost:47989"
    else
        log "WARNING: Sunshine may have failed to start"
        log "Check logs with: cat /var/log/sunshine.log"
    fi
}

# ================================================================
log "=== Starting gaming desktop session ==="
start_dbus
start_pulse
setup_xorg
start_xorg
start_xfce
start_sunshine

log "Gaming desktop session fully started"

# Keep running — restart if any component crashes
while true; do
    if ! xdpyinfo -display "$DISPLAY" &>/dev/null 2>&1; then
        log "Xorg died, restarting..."
        start_xorg
    fi
    if ! pgrep -x "sunshine" >/dev/null 2>&1; then
        if ! command -v sunshine &>/dev/null; then
            log "Sunshine binary not installed — not attempting restart"
        else
            log "Sunshine died, restarting..."
            start_sunshine
        fi
    fi
    sleep 5
done
