# Brew
eval "$(/opt/homebrew/bin/brew shellenv)"

# Added by OrbStack: command-line tools and integration
# This won't be added again if you remove it.
source ~/.orbstack/shell/init.zsh 2>/dev/null || :

# pnpm global executables (also configured in ~/.config/dotfiles/home.nix).
if [[ ":$PATH:" != *":$PNPM_HOME/bin:"* ]]; then
  export PATH="$PNPM_HOME/bin:$PATH"
fi
