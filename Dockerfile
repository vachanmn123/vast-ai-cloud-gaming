FROM vastai/base-image:cuda-12.8.1-cudnn-devel-ubuntu22.04

USER root

ENV DEBIAN_FRONTEND=noninteractive

# Enable 32-bit architecture for Steam/gaming
RUN dpkg --add-architecture i386

# Install desktop environment, display server, audio, and tools
RUN apt-get update && apt-get install -y \
    xfce4 xfce4-goodies \
    xserver-xorg xinit x11-xserver-utils \
    x11-utils mesa-utils x11-xkb-utils xdg-utils \
    xserver-xorg-video-dummy xserver-xorg-video-amdgpu \
    xvfb \
    dbus-x11 pulseaudio pulseaudio-utils pavucontrol \
    wireguard-tools net-tools iproute2 pciutils \
    libxcb-shm0 libxcb-keysyms1 libxcb-randr0 libxcb-xfixes0 \
    libegl1 libgl1 libgles2 libglvnd0 \
    libopus0 libevdev2 libudev1 \
    libboost-thread1.74.0 libboost-filesystem1.74.0 libboost-log1.74.0 \
    libminiupnpc17 libnatpmp1 \
    libxtst6 libglu1-mesa libpulse0 \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Install Steam
RUN curl -sqL "https://repo.steampowered.com/steam/archive/stable/steam_latest.deb" \
    -o /tmp/steam.deb && \
    dpkg -i /tmp/steam.deb 2>&1 || true; \
    apt-get update && apt-get install -f -y; \
    rm -f /tmp/steam.deb && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Install Sunshine
ARG SUNSHINE_VERSION=v2026.516.143833
RUN curl -sL "https://github.com/LizardByte/Sunshine/releases/download/${SUNSHINE_VERSION}/sunshine-ubuntu-22.04-amd64.deb" \
    -o /tmp/sunshine.deb && \
    dpkg -i /tmp/sunshine.deb 2>&1 || true; \
    apt-get update && apt-get install -f -y; \
    rm -f /tmp/sunshine.deb && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# VERIFY: Sunshine binary must exist
RUN which sunshine || (echo "ERROR: sunshine binary not found!" && exit 1)

# Grant user access to GPU, audio, input devices
RUN usermod -aG video,render,audio,pulse,input,plugdev user 2>/dev/null || true

# --- Supervisor config for the gaming desktop + Sunshine ---
COPY conf/gaming-desktop.conf /etc/supervisor/conf.d/gaming-desktop.conf

# --- Orchestrator script ---
COPY scripts/gaming-desktop.sh /opt/supervisor-scripts/gaming-desktop.sh
RUN chmod +x /opt/supervisor-scripts/gaming-desktop.sh

# --- WireGuard boot hook (runs before Supervisor at step 30) ---
RUN mkdir -p /etc/vast_boot.d
COPY scripts/30-wireguard.sh /etc/vast_boot.d/30-wireguard.sh
RUN chmod +x /etc/vast_boot.d/30-wireguard.sh

# --- SSH public key injection for user account (step 28, every boot) ---
COPY scripts/28-user-ssh-key.sh /etc/vast_boot.d/28-user-ssh-key.sh
RUN chmod +x /etc/vast_boot.d/28-user-ssh-key.sh

# --- First-boot: Sunshine default config ---
RUN mkdir -p /etc/vast_boot.d/first_boot
COPY scripts/20-firstboot-sunshine.sh /etc/vast_boot.d/first_boot/20-firstboot-sunshine.sh
RUN chmod +x /etc/vast_boot.d/first_boot/20-firstboot-sunshine.sh

ENV PORTAL_CONFIG="localhost:8080:18080:/:Jupyter|localhost:47989:47989:/:Sunshine"

ENTRYPOINT ["/opt/instance-tools/bin/entrypoint.sh"]
