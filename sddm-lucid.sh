#!/usr/bin/env bash
# Switch back to SDDM with Lucid greeter (no autologin, no "Welcome back").
# Takes effect on next reboot (does not stop the active session).
set -euo pipefail

# 1. Disable SDDM autologin so the Lucid login screen appears directly on boot
sudo rm -f /etc/sddm.conf.d/autologin.conf

# 2. Remove "Welcome back" text from SDDM Lucid theme (idempotent)
SDDM_LOCK="/usr/share/sddm/themes/lucid/components/Lock.qml"
if [[ -f "$SDDM_LOCK" ]] && grep -q 'return root.tr("Welcome back");' "$SDDM_LOCK"; then
    sudo python3 - "$SDDM_LOCK" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text()
old = '        if (root.granted)\n            return root.tr("Welcome back");\n\n'
if old in s:
    p.write_text(s.replace(old, '', 1))
    print("Removed 'Welcome back' from", p)
else:
    print("Pattern not found in", p, file=sys.stderr)
    sys.exit(1)
PY
else
    echo "SDDM Lock.qml already has 'Welcome back' removed (or not found)."
fi

# 3. Switch display manager from greetd to sddm (without killing current session)
sudo systemctl disable greetd.service 2>/dev/null || true
sudo systemctl enable sddm.service

echo ""
echo "Done! SDDM Lucid greeter (no autologin, no 'Welcome back') is enabled."
echo "Reboot to test."
