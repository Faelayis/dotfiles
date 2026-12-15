#!/bin/bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_SUFFIX="backup-$(date +%Y%m%d-%H%M%S)"

link_item() {
   local src="$1"
   local dest="$2"

   if [ ! -e "$src" ]; then
      echo "skip (missing source): $src"
      return 0
   fi

   mkdir -p "$(dirname "$dest")"

   if [ -L "$dest" ] && [ "$(readlink -f "$dest")" = "$(readlink -f "$src")" ]; then
      return 0
   fi

   if [ -e "$dest" ] || [ -L "$dest" ]; then
      mv "$dest" "${dest}.${BACKUP_SUFFIX}"
      echo "backed up: $dest -> ${dest}.${BACKUP_SUFFIX}"
   fi

   ln -s "$src" "$dest"
   echo "linked: $dest -> $src"
}

# Shell & Git
link_item "$REPO_DIR/.bashrc" "$HOME/.bashrc"
link_item "$REPO_DIR/.zshrc" "$HOME/.zshrc"
link_item "$REPO_DIR/git/.gitconfig" "$HOME/.gitconfig"

# Terminal, Prompt & CLI
link_item "$REPO_DIR/shell/fish/config.fish" "$HOME/.config/fish/config.fish"
link_item "$REPO_DIR/shell/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"
link_item "$REPO_DIR/starship/starship.toml" "$HOME/.config/starship.toml"
link_item "$REPO_DIR/topgrade/topgrade.toml" "$HOME/.config/topgrade.toml"

# Hyprland (individual items so Lucid auto-generated colors.conf & lucid-glass.lua stay untouched)
for item in "$REPO_DIR/hypr/"*; do
   name="$(basename "$item")"
   link_item "$item" "$HOME/.config/hypr/$name"
done

# Lucid user configs
for item in "$REPO_DIR/lucid/"*; do
   name="$(basename "$item")"
   link_item "$item" "$HOME/.config/lucid/$name"
done

# Bootstrap Zinit
ZINIT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git"
if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname "$ZINIT_HOME")"
   git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
   echo "installed: zinit -> $ZINIT_HOME"
fi

# Switch Kitty & login shell to zsh if installed
if command -v zsh >/dev/null 2>&1; then
   if grep -q '^shell fish$' "$REPO_DIR/shell/kitty/kitty.conf"; then
      sed -i 's/^shell fish$/shell zsh/' "$REPO_DIR/shell/kitty/kitty.conf"
      echo "updated: kitty.conf shell -> zsh"
   fi

   ZSH_BIN="$(command -v zsh)"
   if [ "${SHELL:-}" != "$ZSH_BIN" ]; then
      echo "To set zsh as your default login shell, run:"
      echo "  chsh -s $ZSH_BIN"
   fi
else
   echo "zsh is not installed yet. Install it and re-run setup.sh:"
   echo "  sudo pacman -S --needed zsh && chsh -s /usr/bin/zsh"
fi
