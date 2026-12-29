#!/bin/bash
set -eu

REPO="$(cd "$(dirname "$0")/../.." && pwd)"   # repo root (this script lives in linux/cachyos/)

# yay ships with CachyOS and handles repo and AUR packages alike
echo "Installing packages..."
yay -S --needed stow zsh ghostty zellij otf-monaspace neovim wl-clipboard brightnessctl playerctl hyprsunset noctalia oh-my-zsh-git

# oh-my-zsh theme (the system oh-my-zsh tree is read-only, so it goes into ZSH_CUSTOM)
THEME_DIR="$HOME/.oh-my-zsh/custom/themes"
if [ ! -d "$THEME_DIR/catppuccin-ohmyzsh" ]; then
    mkdir -p "$THEME_DIR"
    git clone https://github.com/zyoNoob/catppuccin-ohmyzsh "$THEME_DIR/catppuccin-ohmyzsh"
fi
ln -sf "$THEME_DIR/catppuccin-ohmyzsh/catppuccin.zsh-theme" "$THEME_DIR/catppuccin.zsh-theme"

# ELECOM HUGE: Fn2 becomes middle click (system-wide, needs root)
echo "Installing udev hwdb rule..."
sudo install -Dm644 "$REPO/linux/cachyos/udev/70-elecom-huge.hwdb" /etc/udev/hwdb.d/70-elecom-huge.hwdb
sudo systemd-hwdb update
sudo udevadm trigger

# Config files via stow (each package mirrors the path relative to $HOME)
echo "Planting Configuration Files..."
mkdir -p ~/.config ~/.local/bin
stow -d "$REPO/common" -t ~ ghostty nvim zellij zsh
stow -d "$REPO/linux/cachyos" -t ~ zsh
# these share directories with other files (~/.config/hypr, ~/.local/bin, ~/.scripts): link file by file
stow --no-folding -d "$REPO/common" -t ~ scripts
stow --no-folding -d "$REPO/linux/cachyos" -t ~ hyprland

git config --global core.hooksPath "$HOME/.scripts/git-hooks"

echo "Installation complete. Put secrets (tokens) into ~/.zshrc.local"
