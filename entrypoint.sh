#!/bin/bash

# 1. Start SSH for Vast.ai management
/usr/sbin/sshd

# 2. Configure WireGuard from Env Var
# We use Base64 to avoid issues with newlines in the Vast.ai UI
if [ -n "$WG_CONF_BASE64" ]; then
    echo "Configuring WireGuard..."
    mkdir -p /etc/wireguard
    echo "$WG_CONF_BASE64" | base64 -d > /etc/wireguard/wg0.conf
    chmod 600 /etc/wireguard/wg0.conf
    wg-quick up wg0
fi

# 3. Configure Wolf App (Steam)
# You can override the run command via an Env Var
RUN_CMD=${STEAM_RUN_CMD:-"dbus-run-session startxfce4 & steam -bigpicture"}

mkdir -p /etc/wolf/cfg
cat <<EOF > /etc/wolf/cfg/config.toml
[[apps]]
title = "Steam"
render_node = "/dev/dri/renderD128"
run_cmd = "$RUN_CMD"
EOF

# 4. Start Wolf
/wolf/wolf &

# Keep container alive
tail -f /dev/null
