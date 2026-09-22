# ccStars - Favoriten für Claude-Code-Sessions

Menüleisten-Tool (★), das Claude-Code-Sessions aus iTerm als Bookmarks hält.
Klick auf einen Favoriten fokussiert die laufende Session oder öffnet sie per
`claude --resume` in einem neuen iTerm-Tab im richtigen Ordner.

## Dateien

| Datei | Zweck |
|---|---|
| `bookmarks.jsonl` | Flatfile, eine JSON-Zeile pro Favorit (`id`, `title`, `tab`, `cwd`, `note`, `added`; bei Netzlaufwerken zusätzlich `share`, `share_path`). Liegt neben der CLI, ist per `.gitignore` ausgeschlossen |
| `ccstars` | Python-CLI (nur stdlib) - die ganze Logik |
| `ccStars.swift` + `build.sh` | Menüleisten-App, `./build.sh` baut `ccStars.app` |
| `iterm_tab_title.py` | Helper für Tab-Namen über die iTerm-Python-API (optional) |
| `skill/ccstars/SKILL.md` | Claude-Code-Skill: "schreibe dich in die ccStars bookmarks" (nach `~/.claude/skills/` kopieren oder verlinken) |
| `de.noltensmeier.ccstars.plist` | launchd-Agent für Autostart beim Login (Pfad anpassen) |

## Menü

- **Favoriten**: `● [Tab-Name]  Titel` - ● = läuft gerade (Klick fokussiert den iTerm-Tab), ○ = geschlossen (Klick öffnet neuen Tab + `--resume` und setzt den gespeicherten Tab-Namen wieder)
  - ⌥ gedrückt halten: Favorit entfernen
  - ⌃ gedrückt halten: Ordner im Finder
- **Laufende Session merken**: alle aktiven Sessions, die noch kein Favorit sind - Klick = merken
- **bookmarks.jsonl bearbeiten**: Datei im Standard-Editor

## CLI

```
ccstars add [--id SID] [--cwd DIR] [--title T] [--note N]   # ohne --id: eigene Session (aus Claude heraus)
ccstars list | running | state --json
ccstars open <id|prefix>      # fokussieren oder resume
ccstars remove <id|prefix>
ccstars note <id|prefix> <text>
```

## Wie es funktioniert

- Laufende Sessions: `~/.claude/sessions/<pid>.json` (PID, sessionId, cwd), PID-Lebendcheck per `kill -0`
- Titel: letzte `ai-title`-Zeile im Transkript `~/.claude/projects/<cwd-kodiert>/<sid>.jsonl`
- Tab-Name: `title of tab` per AppleScript, nur wenn vom User gesetzt (Auto-Titel `✳ … (python3)` wird ignoriert); wird beim Merken gespeichert, bei laufenden Sessions live überlagert
- Selbsterkennung in `add`: Elternprozess-Kette vom Bash-Tool hoch bis zur claude-PID
- iTerm: AppleScript - Fokus über `tty of session`, Öffnen über `create tab` + `write text`

Beim ersten Klick fragt macOS einmal, ob ccStars iTerm2 steuern darf (Automation) - bestätigen.

## Netzlaufwerke (SMB & Co.)

macOS hängt Freigaben je nach Mount-Reihenfolge unter `/Volumes/x`, `/Volumes/x-1`, `/Volumes/x-2` … ein -
z.B. drei Server, die alle `c$` freigeben. Ein fester `cwd` wie `/Volumes/c$-1/…` zeigt nach dem nächsten
Login also womöglich auf einen anderen Server oder ins Leere. Deshalb:

- `add` merkt sich zusätzlich die **Quelle** der Freigabe (`share`, z.B. `//user@host/c%24`, aus `mount`)
  und den Pfad relativ zum Mountpunkt (`share_path`)
- `open` sucht den aktuellen Mountpunkt dieser Quelle, prüft den Ordner und schreibt den korrigierten
  `cwd` ins Flatfile zurück ("Pfad angepasst: …"). Ist die Freigabe nicht gemountet, kommt eine
  klare Meldung statt "Ordner fehlt"
- `state` (Menü) zieht Pfade nur über die Mount-Tabelle nach - ohne Dateizugriff, damit ein
  hängendes Netzlaufwerk das Menü nicht blockiert
- Alte Favoriten ohne `share`: fehlt der Ordner, werden die Geschwister-Mounts `/Volumes/x*/…`
  durchsucht; bei genau einem Treffer wird er übernommen und die Quelle nachgetragen

`claude --resume` findet die Session auch aus dem neuen Pfad (Transkripte werden über alle Projektordner
gesucht). Nur das Projekt-Memory (`~/.claude/projects/<cwd-kodiert>/memory`) hängt am kodierten `cwd`
und ist nach einem Mount-Wechsel ein anderes.

## Tab-Namen beim Wiederöffnen (optional, braucht iTerm-Python-API)

AppleScript kann den Tab-Titel nur lesen, nicht setzen. Damit ccStars beim Wiederöffnen den
gespeicherten Tab-Namen ("Edit Tab Title") wieder setzt, einmalig:

1. iTerm2 → Settings → General → Magic → **Enable Python API** anhaken
2. Beim ersten Aufruf fragt iTerm, ob `iterm_tab_title.py` verbinden darf → erlauben

Technik: `.venv` mit `iterm2`-Paket, Helper `iterm_tab_title.py <tty> <name>` (`tab.async_set_title`).
Ohne API wird der Name nur im Menü angezeigt; `open` funktioniert trotzdem (Hinweis auf stderr).

## Neu bauen

```
./build.sh && launchctl kickstart -k gui/$(id -u)/de.noltensmeier.ccstars
```

## Einrichtung auf einem neuen Mac

Voraussetzungen: macOS 13+, iTerm2, Claude Code, Xcode Command Line Tools (`swiftc`), Python 3.

```
git clone https://github.com/cnolti/ccStars.git ~/Documents/Projekte/ccStars
cd ~/Documents/Projekte/ccStars
python3 -m venv .venv && .venv/bin/pip install iterm2      # nur für Tab-Namen beim Wiederöffnen
./build.sh                                                  # signiert mit Apple-Development-Identität, falls vorhanden
cp de.noltensmeier.ccstars.plist ~/Library/LaunchAgents/    # Pfad im plist ggf. anpassen
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/de.noltensmeier.ccstars.plist
ln -s ~/Documents/Projekte/ccStars/skill/ccstars ~/.claude/skills/ccstars   # Skill für Claude Code
```

Die App sucht die CLI in dieser Reihenfolge: `$CCSTARS_HOME/ccstars`, neben `ccStars.app`, `~/Documents/Projekte/ccStars/ccstars`.

## Robustheit (Review-Stand 22.09.2026)

- Flatfile-Schreibzugriffe laufen unter `flock` (`bookmarks.jsonl.lock`), Temp-Datei pro PID, atomares `os.replace`
- Session-IDs werden validiert (nur UUID-Zeichen) und beim `--resume` shell-gequotet
- Laufend = PID lebt **und** ist ein `claude`-Prozess **und** Startzeit passt zu `startedAt` (±5 s) - kein Treffer bei PID-Wiederverwendung
- Kaputte/halbe Session-Dateien werden übersprungen, halbe `ai-title`-Zeilen rückwärts übersprungen
- Neuer Tab wird über die zurückgegebene Tab-Referenz beschrieben, nicht über "current session" (Fokuswechsel dazwischen ist egal)
- App liest stdout/stderr der CLI vor `waitUntilExit` (kein Pipe-Deadlock), PATH explizit gesetzt (launchd vererbt nur /usr/bin:/bin)
- Netzfreigaben werden über ihre Quelle statt über den Mountpunkt wiedergefunden (siehe "Netzlaufwerke")
