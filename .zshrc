#
# ~/.zshrc
#

# PATH
typeset -U path
path=("$HOME/.local/bin" "$HOME/.bun/bin" $path)
export PATH

# Bootstrap Zinit
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
if [[ -f "${ZINIT_HOME}/zinit.zsh" ]]; then
   source "${ZINIT_HOME}/zinit.zsh"
fi

# Starship (uses ~/.config/starship.toml managed by Lucid/dotfiles)
if command -v starship >/dev/null 2>&1; then
   eval "$(starship init zsh)"
fi

# Import alias
if [[ -f "$HOME/Documents/GitHub/faelayis/dotfiles/alias.sh" ]]; then
   source "$HOME/Documents/GitHub/faelayis/dotfiles/alias.sh"
fi

# Import Zinit plugins & widgets
if (( $+functions[zinit] )) && [[ -f "$HOME/Documents/GitHub/faelayis/dotfiles/zsh/zinit.sh" ]]; then
   source "$HOME/Documents/GitHub/faelayis/dotfiles/zsh/zinit.sh"
fi

# bun completions
[ -s "/home/fae/.bun/_bun" ] && source "/home/fae/.bun/_bun"
