#!/bin/zsh
set -eu

REPO="${0:A:h:h}"   # repo root (this script lives in macos/)

echo "Installing commandline tools..."
xcode-select --install 2>/dev/null || true

if ! command -v brew >/dev/null; then
    echo "Installing Brew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"
brew analytics off

echo "Installing Brewfile..."
brew bundle --file="$REPO/macos/Brewfile"

# rustup ships without a toolchain
rustup toolchain list | grep -q default || rustup default stable

# German no dead keys keyboard layout
echo "Installing keyboard layout..."
sudo unzip -o "$REPO/macos/keyboard/german_noDeadKeys.zip" -d "/Library/Keyboard Layouts/"
defaults write com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID -string "org.sil.ukelele.keyboardlayout.german_nodeadkeys.german-nodeadkeys"

# macOS Settings
echo "Changing macOS defaults..."
defaults write com.apple.spaces spans-displays -bool false
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock "mru-spaces" -bool "false"
defaults write com.apple.dock "show-recents" -bool "false"

defaults write NSGlobalDomain com.apple.swipescrolldirection -bool true
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

defaults write com.apple.screencapture location -string "$HOME/Pictures"
defaults write com.apple.screencapture disable-shadow -bool true
defaults write com.apple.screencapture type -string "png"

defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
defaults write com.apple.finder ShowMountedServersOnDesktop -bool false
defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false
defaults write com.apple.finder ShowStatusBar -bool true
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false
defaults write com.apple.finder _FXShowPosixPathInTitle -bool true
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"

defaults write com.jetbrains.intellij ApplePressAndHoldEnabled -bool false
defaults write com.microsoft.VSCode ApplePressAndHoldEnabled -bool false

# oh-my-zsh and the theme used by common/zsh/.zshrc; cloned directly because
# the oh-my-zsh installer would write its own ~/.zshrc
echo "Installing oh-my-zsh..."
omz="$HOME/.oh-my-zsh"
[ -d "$omz" ] || git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$omz"
theme="$omz/custom/catppuccin-zsh"
[ -d "$theme" ] || git clone --depth=1 https://github.com/JannoTjarks/catppuccin-zsh.git "$theme"
# the theme finds its flavor files next to the resolved symlink target
ln -sfn ../catppuccin-zsh/catppuccin.zsh-theme "$omz/custom/themes/catppuccin.zsh-theme"

# Config files via stow (each package mirrors the path relative to $HOME)
echo "Planting Configuration Files..."
# ~/.local/bin must exist, otherwise stow links all of ~/.local into the repo
mkdir -p ~/.config ~/.local/bin
stow -d "$REPO/common" -t ~ ghostty nvim tmux zsh todotxt-tui zellij
stow -d "$REPO/macos" -t ~ aerospace borders sketchybar zsh
# scripts exist in both trees and share ~/.scripts, so link file by file
stow --no-folding -d "$REPO/common" -t ~ scripts
stow --no-folding -d "$REPO/macos" -t ~ scripts

git config --global core.hooksPath "$HOME/.scripts/git-hooks"

# AeroSpace starts sketchybar and borders itself (after-startup-command)
echo "Starting AeroSpace (grant permissions)..."
open -a AeroSpace

echo "Installation complete. Put secrets (tokens) into ~/.zshrc.local"
