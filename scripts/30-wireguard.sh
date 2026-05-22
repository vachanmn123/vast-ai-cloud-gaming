#!/bin/bash
# WireGuard setup — runs before Supervisor at boot step 30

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
wg-quick up "$WG_IFACE" && echo "WireGuard interface $WG_IFACE is up"
