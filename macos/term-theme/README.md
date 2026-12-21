# term-theme

Wechselt das Profil von Terminal.app mit dem Hell/Dunkel-Modus von macOS. Terminal.app
folgt dem Modus nur mit dem unveränderten Profil „Basic“, eigene Profile wie die
Catppuccin-Themes bleiben sonst stehen. Keine Abhängigkeiten, nur die Standardbibliothek.

`term-theme` fragt alle zwei Sekunden `defaults read -g AppleInterfaceStyle` ab und setzt bei
einer Änderung per `osascript` das Profil in allen offenen Tabs sowie für neue Fenster.
Läuft Terminal.app nicht, schreibt es nur die `defaults` und startet die App nicht.
Beim Start prüft es, ob beide Profile existieren.

Die Profile müssen vorher in Terminal.app importiert sein (Einstellungen, Profile, Import).
Die Namen stehen in `de.gkrebs.term-theme.plist` (`catppuccin-latte`, `catppuccin-macchiato`).

## Installation

```bash
cd macos/term-theme
cargo build --release
mkdir -p ~/.local/bin ~/Library/LaunchAgents ~/Library/Logs
cp target/release/term-theme ~/.local/bin/term-theme
sed "s|__HOME__|$HOME|g" de.gkrebs.term-theme.plist > ~/Library/LaunchAgents/de.gkrebs.term-theme.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/de.gkrebs.term-theme.plist
```

Beim ersten Wechsel fragt macOS, ob `term-theme` Terminal steuern darf. Das muss erlaubt werden
(Datenschutz & Sicherheit, Automation). Nach einem Update das Binary kopieren und den Dienst
neu starten: `launchctl kickstart -k gui/$(id -u)/de.gkrebs.term-theme`.

Log: `~/Library/Logs/term-theme.log`.

## Ausprobieren

```bash
term-theme --light catppuccin-latte --dark catppuccin-macchiato --once --dry-run
```

`--once` wendet das Profil für den aktuellen Modus an und beendet sich, `--dry-run` gibt nur
aus, was getan würde, `--interval SECS` ändert die Abfragezeit.
