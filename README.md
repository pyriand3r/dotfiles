# dotfiles

Dotfiles verwaltet mit [GNU Stow](https://www.gnu.org/software/stow/). Jeder Paketordner bildet den Pfad relativ zu `$HOME` nach, `stow` legt daraus Symlinks an.

## Aufbau

```
common/     plattformunabhängig
  nvim/       Neovim (Kickstart), -> ~/.config/nvim
  tmux/       .tmux.conf (oh-my-tmux) + .tmux.conf.local
  zsh/        .zshrc, lädt ~/.zshrc.platform und ~/.zshrc.local
  scripts/    ~/.scripts: Shell-Funktionen (shell/) und globale Git-Hooks (git-hooks/)
  todotxt-tui/
  vscode/     styles.css (kein Stow-Paket, manuell einbinden)
macos/      nur macOS
  install.sh  Gesamtinstallation (Brew, Tastaturlayout, defaults, Stow)
  Brewfile    Formulae, Casks, Mac-App-Store-Apps
  aerospace/  Tiling-Window-Manager
  borders/    Fensterrahmen
  sketchybar/ Statusleiste (items/ je ein Widget, plugins/ die Skripte)
  zsh/        .zshrc.platform (Brew-Pfade, nvm, Docker-Completions)
  scripts/    ip_address.sh
  hugefn/     Rust-Dienst für die Zusatztasten des ELECOM HUGE (eigene README)
  warp/       warp.scpt
  keyboard/   Tastaturlayout „German, no dead keys"
linux/      geplant: ein Ordner pro Distribution und Window-Manager
```

## macOS einrichten

```bash
git clone git@github.com:pyriand3r/dotfiles-mac.git ~/projects/dotfiles
cd ~/projects/dotfiles
macos/install.sh
```

Das Script installiert Xcode-CLI-Tools und Homebrew, führt `brew bundle` über `macos/Brewfile` aus, kopiert das Tastaturlayout, setzt die `defaults`, verlinkt alle Pakete per Stow, aktiviert die globalen Git-Hooks (`core.hooksPath`) und startet AeroSpace. AeroSpace startet seinerseits Sketchybar und Borders.

Einzelne Pakete verlinken:

```bash
stow -d common -t ~ nvim
stow -d macos  -t ~ sketchybar
# ~/.scripts liegt in common/ und macos/, deshalb Datei für Datei verlinken:
stow --no-folding -d common -t ~ scripts
stow --no-folding -d macos  -t ~ scripts
```

## Lokale Konfiguration

Nicht im Repo, wird von `.zshrc` am Ende geladen:

- `~/.zshrc.local`: Tokens und rechnerspezifische Einstellungen (z. B. `GITLAB_TOKEN`, `OBSIDIAN_MCP_TOKEN`)
- `macos/sketchybar/.config/sketchybar/plugins/claude-usage/.env`: Einstellungen der Claude-Anzeige, Vorlage ist `.env.example`

## Hinweise

- **Sketchybar und macOS 27:** Bei ausgeblendeter Menüleiste fängt `MenuBarAgent` Klicks auf die Bar ab ([SketchyBar #852](https://github.com/FelixKratz/SketchyBar/issues/852), Fix in [#892](https://github.com/FelixKratz/SketchyBar/pull/892)). Die Brewfile nutzt bis zum Release `strayer/tap/sketchybar`, danach zurück auf `felixkratz/formulae`.
- **Brewfile:** Eintrag für Eintrag mit `brew bundle dump` abgleichen. `brew bundle cleanup` würde alles deinstallieren, was nicht in der Datei steht.
- **Dia:** Per Hand installiert, danach einmal `brew install --cask --adopt thebrowsercompany-dia`.
- **hugefn:** Nicht Teil von `install.sh`, weil es Rust und Systemfreigaben braucht. Anleitung in `macos/hugefn/README.md`.
