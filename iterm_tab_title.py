#!/usr/bin/env python3
"""Setzt den Tab-Titel (wie 'Edit Tab Title') fuer den iTerm-Tab, der die Session mit dem
gegebenen tty enthaelt. Braucht die iTerm-Python-API (Settings > General > Magic > Enable Python API).
Aufruf: iterm_tab_title.py /dev/ttysNNN "Name"
"""
import sys
import iterm2

tty, title = sys.argv[1], sys.argv[2]
# async_set_title nimmt einen interpolierten String: Backslash und \( sind Steuerzeichen
title = title.replace("\\", "\\\\").replace("\\(", "\\\\(")


async def main(connection):
    app = await iterm2.async_get_app(connection)
    for w in app.terminal_windows:
        for t in w.tabs:
            for s in t.sessions:
                if await s.async_get_variable("tty") == tty:
                    await t.async_set_title(title)
                    print("ok")
                    return
    print("tab mit tty nicht gefunden: " + tty, file=sys.stderr)
    sys.exit(2)


iterm2.run_until_complete(main)
