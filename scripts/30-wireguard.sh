#!/bin/bash
# WireGuard setup — runs before Supervisor at boot step 30
# NOTE: Requires NET_ADMIN capability. On Vast.ai, this may not be available.
#       If WireGuard fails, use SSH tunneling or the Instance Portal instead.

if [ -z "$WG_CONF_BASE64" ] && [ -z "$WG_CONF" ]; then
    return 0
fi

WG_IFACE="${WG_IFACE:-wg0}"

if ip link show "$WG_IFACE" &>/dev/null; then
    echo "WireGuard interface $WG_IFACE already up"
    return 0
fi

mkdir -p /etc/wireguard

if [ -n "$WG_CONF_BASE64" ]; then
    echo "Configuring WireGuard from WG_CONF_BASE64..."
    echo "$WG_CONF_BASE64" | base64 -d > "/etc/wireguard/${WG_IFACE}.conf"
elif [ -n "$WG_CONF" ]; then
    echo "Configuring WireGuard from WG_CONF..."
    echo "$WG_CONF" > "/etc/wireguard/${WG_IFACE}.conf"
fi

chmod 600 "/etc/wireguard/${WG_IFACE}.conf"

# Try to bring up WireGuard
if wg-quick up "$WG_IFACE" 2>&1; then
    echo "WireGuard interface $WG_IFACE is up"
else
    echo "---"
    echo "WARNING: WireGuard failed to start."
    echo "This container lacks NET_ADMIN capability."
    echo "Use SSH tunnels or the Instance Portal to access services instead:"
    echo "  ssh -L 47989:localhost:47989 -p <ssh-port> user@<host-ip>"
    echo "---"
fi
