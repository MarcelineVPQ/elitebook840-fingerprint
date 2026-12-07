#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$REPO_DIR/work/synaTudor/build"
TARGET_USER="${SUDO_USER:-$USER}"

echo "=== 1/5 Stopping fprintd and tudor-host-launcher ==="
sudo systemctl stop fprintd.service tudor-host-launcher.service 2>/dev/null || true

echo "=== 2/5 Installing synaTudor + libfprint-2-tod1 driver ==="
sudo ninja -C "$BUILD_DIR" install

echo "=== 3/5 Reloading udev, D-Bus, and systemd ==="
sudo udevadm control --reload-rules
sudo udevadm trigger
sudo systemctl daemon-reload
sudo systemctl reload dbus.service 2>/dev/null || true

echo "=== 4/5 Starting tudor-host-launcher and fprintd ==="
sudo systemctl restart tudor-host-launcher.service
sudo systemctl restart fprintd.service
systemctl is-active tudor-host-launcher.service fprintd.service

echo "=== 5/5 Verifying fprintd sees the sensor ==="
if ! fprintd-list "$TARGET_USER"; then
    echo ""
    echo "!!! fprintd-list failed; recent service logs:" >&2
    sudo journalctl -u tudor-host-launcher -u fprintd -n 40 --no-pager >&2 || true
    exit 1
fi

echo ""
echo "Success! Next steps:"
echo "  1. Enroll your finger(s):  fprintd-enroll   (or GNOME Settings -> Users -> Fingerprint Login)"
echo "  2. Test verification:      fprintd-verify"
echo "  3. Enable login/sudo auth: sudo pam-auth-update   (check 'Fingerprint authentication')"
