# Shell
alias reload='exec "${SHELL##*/}"'

# Packages (NodeJS)
alias pn='pnpm'

# Packages (Arch / AUR / Topgrade)
if command -v topgrade >/dev/null 2>&1; then
   alias update-all='topgrade'
elif command -v paru >/dev/null 2>&1; then
   alias update-all='paru -Syu'
fi

# Utility
alias nf='fastfetch'
alias ff='fastfetch'

# ADB
alias adb-reload='sudo adb kill-server && sudo adb start-server && adb devices'
