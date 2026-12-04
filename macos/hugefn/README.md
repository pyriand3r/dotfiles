# hugefn

Macht die Tasten Fn1 bis Fn3 des ELECOM HUGE Trackballs (VID 1390, PID 268) unter macOS nutzbar.
Sie stecken in den Füllbits 5 bis 7 des Tasten-Bytes im Input-Report 1, macOS ignoriert sie.
`hugefn` liest die Reports und erzeugt daraus synthetische Maustasten 5, 6 und 7 (nullbasiert).
Mac Mouse Fix & Co. sehen sie dann als Zusatztasten.

## Installation

```bash
cd macos/hugefn
cargo build --release
mkdir -p ~/.local/bin ~/Library/LaunchAgents
cp target/release/hugefn ~/.local/bin/hugefn
sed "s|__HOME__|$HOME|" de.gkrebs.hugefn.plist > ~/Library/LaunchAgents/de.gkrebs.hugefn.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/de.gkrebs.hugefn.plist
```

Danach `~/.local/bin/hugefn` unter Systemeinstellungen, Datenschutz & Sicherheit bei
**Eingabeüberwachung** und **Bedienungshilfen** freigeben und den Dienst neu starten:
`launchctl kickstart -k gui/$(id -u)/de.gkrebs.hugefn`.
Nach jedem Neukompilieren muss die Freigabe erneut erteilt werden.

Debug: `hugefn -v` gibt jeden Tastendruck aus. Dabei darf der Dienst nicht parallel laufen.
