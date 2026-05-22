#!/bin/bash
# First-boot Sunshine setup

echo "Setting up Sunshine default config..."

SUNSHINE_CONF="/home/user/.config/sunshine/sunshine.conf"
mkdir -p "$(dirname "$SUNSHINE_CONF")"
chown -R user:user "$(dirname "$SUNSHINE_CONF")"

# Only write if file doesn't exist (preserve user changes across restarts)
if [ ! -f "$SUNSHINE_CONF" ]; then
    cat > "$SUNSHINE_CONF" << 'EOF'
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
    chown user:user "$SUNSHINE_CONF"
    echo "Default Sunshine config created"

    # Set credentials if provided
    if [ -n "$SUNSHINE_USER" ] && [ -n "$SUNSHINE_PASS" ]; then
        sunshine --creds "$SUNSHINE_USER" "$SUNSHINE_PASS" 2>/dev/null || true
        echo "Sunshine credentials configured"
    fi
fi
