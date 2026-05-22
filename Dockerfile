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
    libboost-thread-dev libboost-filesystem-dev libboost-log-dev \
    libminiupnpc-dev libnatpmp-dev \
    libxtst6 libglu1-mesa libpulse0 \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Install Steam (pulls in i386 dependencies)
RUN curl -sqL "https://repo.steampowered.com/steam/archive/stable/steam_latest.deb" \
    -o /tmp/steam.deb && \
    apt-get install -y /tmp/steam.deb 2>/dev/null; \
    apt-get install -f -y; \
    rm -f /tmp/steam.deb

# Install Sunshine (streaming server)
ARG SUNSHINE_VERSION=v2026.516.143833
RUN curl -sL "https://github.com/LizardByte/Sunshine/releases/download/${SUNSHINE_VERSION}/sunshine-ubuntu-22.04-amd64.deb" \
    -o /tmp/sunshine.deb && \
    apt-get install -y /tmp/sunshine.deb 2>/dev/null; \
    apt-get install -f -y; \
    rm -f /tmp/sunshine.deb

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

# --- First-boot: Sunshine default config ---
RUN mkdir -p /etc/vast_boot.d/first_boot
COPY scripts/20-firstboot-sunshine.sh /etc/vast_boot.d/first_boot/20-firstboot-sunshine.sh
RUN chmod +x /etc/vast_boot.d/first_boot/20-firstboot-sunshine.sh

ENV PORTAL_CONFIG="localhost:8080:18080:/:Jupyter|localhost:47989:47989:/:Sunshine"

ENTRYPOINT ["/opt/instance-tools/bin/entrypoint.sh"]
