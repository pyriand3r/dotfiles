# dotfiles

Dotfiles verwaltet mit [GNU Stow](https://www.gnu.org/software/stow/). Jeder Paketordner bildet den Pfad relativ zu `$HOME` nach, `stow` legt daraus Symlinks an.

## Aufbau

```
common/     plattformunabhängig
  ghostty/    Ghostty-Konfiguration (-> ~/.config/ghostty)
  nvim/       Neovim (Kickstart), -> ~/.config/nvim
  tmux/       .tmux.conf (oh-my-tmux) + .tmux.conf.local
  zsh/        .zshrc, lädt ~/.zshrc.platform und ~/.zshrc.local
  zellij/     Zellij-Konfiguration und Layouts (-> ~/.config/zellij), zellij-copy (-> ~/.local/bin)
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
linux/      ein Ordner pro Distribution
  cachyos/
    install.sh  Gesamtinstallation (pacman, udev-Regel, Stow)
    hyprland/   Hyprland (Lua) + Hyprsunset, Skripte screenshot und toggle-layout (-> ~/.local/bin)
    zsh/        .zshrc.platform (oh-my-zsh-Pfad, PATH, SSH-Agent)
    udev/       hwdb-Regel für den ELECOM HUGE (nach /etc, braucht root, kein Stow-Paket)
```

## macOS einrichten

```bash
git clone git@github.com:pyriand3r/dotfiles.git ~/projects/dotfiles
cd ~/projects/dotfiles
macos/install.sh
```

Das Script installiert Xcode-CLI-Tools und Homebrew, führt `brew bundle` über `macos/Brewfile` aus, kopiert das Tastaturlayout, setzt die `defaults`, installiert oh-my-zsh samt Catppuccin-Theme, verlinkt alle Pakete per Stow, aktiviert die globalen Git-Hooks (`core.hooksPath`) und startet AeroSpace. AeroSpace startet seinerseits Sketchybar und Borders.

Einzelne Pakete verlinken:

```bash
stow -d common -t ~ nvim
stow -d macos  -t ~ sketchybar
# ~/.scripts liegt in common/ und macos/, deshalb Datei für Datei verlinken:
stow --no-folding -d common -t ~ scripts
stow --no-folding -d macos  -t ~ scripts
```

## CachyOS einrichten

```bash
git clone <remote> ~/projects/dotfiles
cd ~/projects/dotfiles
linux/cachyos/install.sh
```

Das Script installiert Pakete per `yay` (Repo und AUR, auf CachyOS vorinstalliert), klont das oh-my-zsh-Theme `catppuccin` nach `~/.oh-my-zsh/custom/themes`, legt die udev-Regel an, verlinkt `common/` (nvim, tmux, zsh, scripts) und `linux/cachyos/` (zsh, hyprland) per Stow und aktiviert die globalen Git-Hooks. Vorhandene Dateien wie `~/.zshrc` oder `~/.config/hypr/hyprland.lua` blockieren Stow und müssen vorher gesichert und entfernt werden.

`todotxt-tui` ist für Linux nicht verlinkt, die Pfade in der Config zeigen auf `/Users/gkrebs`.

`hyprland.lua` lädt die Noctalia-Konfiguration per `require("noctalia")` aus `noctalia.lua`. Die Datei liegt im Repo.

## Linux: Ghostty und Zellij

Nicht Teil von `linux/cachyos/install.sh`. Benötigt: `ghostty`, `zellij`, `stow`, die Schrift Monaspace Argon und für das Kopieren `wl-clipboard` (Wayland) bzw. `xclip`/`xsel` (X11).

```bash
# ~/.local/bin muss existieren, sonst verlinkt stow ganz ~/.local ins Repo
mkdir -p ~/.config ~/.local/bin
stow -d common -t ~ ghostty zellij
```

`zellij-copy` landet in `~/.local/bin`; die `.zshrc` aus `common/zsh` nimmt den Ordner in den `PATH` auf. Die `macos-*`-Optionen in der Ghostty-Konfiguration ignoriert Linux.

## Lokale Konfiguration

Nicht im Repo, wird von `.zshrc` am Ende geladen:

- `~/.zshrc.local`: Tokens und rechnerspezifische Einstellungen (z. B. `GITLAB_TOKEN`, `OBSIDIAN_MCP_TOKEN`)
- `macos/sketchybar/.config/sketchybar/plugins/claude-usage/.env`: Einstellungen der Claude-Anzeige, Vorlage ist `.env.example`

## Hinweise

- **Sketchybar und macOS 27:** Bei ausgeblendeter Menüleiste fängt `MenuBarAgent` Klicks auf die Bar ab ([SketchyBar #852](https://github.com/FelixKratz/SketchyBar/issues/852), Fix in [#892](https://github.com/FelixKratz/SketchyBar/pull/892)). Die Brewfile nutzt bis zum Release `strayer/tap/sketchybar`, danach zurück auf `felixkratz/formulae`.
- **Brewfile:** Eintrag für Eintrag mit `brew bundle dump` abgleichen. `brew bundle cleanup` würde alles deinstallieren, was nicht in der Datei steht.
- **Dia:** Per Hand installiert, danach einmal `brew install --cask --adopt thebrowsercompany-dia`.
- **Ghostty:** Ebenso bei einer bereits per Hand installierten App: `brew install --cask --adopt ghostty`.
- **hugefn:** Nicht Teil von `install.sh`, weil es Rust und Systemfreigaben braucht. Anleitung in `macos/hugefn/README.md`.
- **Zellij-Kopieren:** `copy_command` ruft `zellij-copy` auf, das `pbcopy`, `wl-copy`, `xclip` oder `xsel` nutzt. Unter Linux muss eines davon installiert sein.
- **Zellij-Plugins:** `plugins/*.wasm` sind nicht im Repo. Die Layouts `sidebar*.kdl` und `tabby-zj.kdl` brauchen `zellij-sidebar.wasm` bzw. `tabby-zj.wasm` in `~/.config/zellij/plugins/`.
