#!/bin/bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

sudo cp "$REPO_DIR/grub" /etc/default/grub
sudo grub-mkconfig -o /efi/grub/grub.cfg
sudo grub-script-check /efi/grub/grub.cfg
