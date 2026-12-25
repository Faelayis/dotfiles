#!/usr/bin/env bash
# Switch display manager from SDDM (Xorg + autologin) to greetd (direct Wayland autologin into Hyprland).
# Takes effect on next reboot (does not stop the active session).
set -euo pipefail

USER_NAME="${SUDO_USER:-$USER}"
if [[ "$USER_NAME" == "root" ]]; then
    echo "Refusing to configure autologin for root; run as your normal user (not root)." >&2
    exit 1
fi

sudo pacman -S --needed --noconfirm greetd

sudo install -d -m 0755 /etc/greetd
sudo tee /etc/greetd/config.toml >/dev/null <<EOF
[terminal]
vt = 1

[default_session]
command = "agreety --cmd /usr/bin/start-hyprland"
user = "greeter"

[initial_session]
command = "/usr/bin/start-hyprland"
user = "$USER_NAME"
EOF

sudo systemctl disable sddm.service
sudo systemctl enable greetd.service

echo ""
echo "Done! greetd is enabled for user '$USER_NAME' -> /usr/bin/start-hyprland (sddm disabled)."
echo "Reboot to test. If anything goes wrong, switch to TTY2 (Ctrl+Alt+F2) and run:"
echo "  sudo systemctl disable greetd.service && sudo systemctl enable sddm.service"
