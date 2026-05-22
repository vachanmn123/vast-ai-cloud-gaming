FROM ghcr.io/games-on-whales/wolf:stable

USER root

# Install dependencies
RUN apt-get update && apt-get install -y \
    openssh-server wireguard iproute2 xfce4 dbus-x11 curl coreutils \
    && apt-get clean

# Install Steam
RUN curl -sqL "https://repo.steampowered.com/steam/archive/stable/steam_latest.deb" -o steam.deb && \
    apt-get install -y ./steam.deb && rm steam.deb

# Copy the new dynamic entrypoint
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
