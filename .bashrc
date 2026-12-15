#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

# PATH
export PATH="$HOME/.local/bin:$HOME/.bun/bin:$PATH"

# Starship (uses ~/.config/starship.toml managed by Lucid/dotfiles)
if command -v starship >/dev/null 2>&1; then
   eval "$(starship init bash)"
fi

# Import alias
if [ -f "$HOME/Documents/GitHub/faelayis/dotfiles/alias.sh" ]; then
   source "$HOME/Documents/GitHub/faelayis/dotfiles/alias.sh"
fi
