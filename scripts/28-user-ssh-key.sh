#!/bin/bash
# Inject SSH public key for user account from env var
# Set SSH_PUBKEY to a raw public key string (e.g. "ssh-ed25519 AAAAC3...")
# Runs every boot at step 28

if [ -z "$SSH_PUBKEY" ]; then
    return 0
fi

SSH_DIR="/home/user/.ssh"
AUTH_KEYS="$SSH_DIR/authorized_keys"

mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

if [ -f "$AUTH_KEYS" ] && grep -qF "$SSH_PUBKEY" "$AUTH_KEYS" 2>/dev/null; then
    echo "SSH public key already present for user"
    return 0
fi

echo "$SSH_PUBKEY" >> "$AUTH_KEYS"
chmod 600 "$AUTH_KEYS"
chown -R 1001:1001 "$SSH_DIR"
echo "SSH public key injected for user account"
