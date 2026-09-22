---
name: ccstars
description: Aktuelle Claude-Code-Session als Favorit in ccStars (Menüleisten-Tool für iTerm-Sessions) speichern, damit sie später per Klick wieder geöffnet werden kann. Nutzen wenn der User sagt "schreibe dich in die ccStars bookmarks", "merk dir diese Session", "als Favorit speichern", "ccStars" oder eine Session fürs spätere Weiterarbeiten sichern will.
---

# ccStars - Session als Favorit speichern

Das Flatfile liegt in `~/Documents/Projekte/ccStars/bookmarks.jsonl`, geschrieben wird es
ausschließlich über die CLI (nie von Hand anhängen):

```
~/Documents/Projekte/ccStars/ccstars add --title "<Titel>" --note "<Stand>"
```

- Die CLI erkennt die eigene Session selbst (Elternprozess-Kette Bash-Tool -> claude ->
  `~/.claude/sessions/<pid>.json`). Nur wenn sie meldet "eigene Session nicht erkannt",
  zusätzlich `--id <UUID aus dem Scratchpad-Pfad> --cwd <Arbeitsverzeichnis>` angeben.
- `--title`: prägnant, max. ~60 Zeichen, Thema statt Verlauf (z. B. "Liqui Ablösedatum-Bug").
  Weglassen, wenn der automatische Session-Titel schon passt.
- `--note`: ein Satz, was offen ist bzw. der nächste Schritt - das ist der Grund, warum die
  Session gemerkt wird. Ohne Note ist der Favorit halb so nützlich.
- Existiert der Favorit schon, aktualisiert `add` Titel/Note statt zu doppeln.
- Antwort an den User: eine Zeile mit Titel und Kurz-ID, mehr nicht.

Weitere Befehle (falls der User fragt): `list`, `running`, `open <id>`, `remove <id>`, `note <id> <text>`.
