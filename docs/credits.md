# Credits text

Ready to paste into the credits screen (issue #22, roadmap C13). It has two
parts. Both are needed: the short credits alone do not include every licence.

## Part 1: credits (scrolling screen)

```text
POSTMARK VALLEY

A game by Humza Butt

Made with Godot Engine
godotengine.org

Font: Open Sans
Copyright 2020 The Open Sans Project Authors
SIL Open Font License 1.1

Portions of this software are copyright © 2025 The FreeType Project
(https://freetype.org). All rights reserved.

ENet
Copyright (c) 2002-2024 Lee Salzman

Mbed TLS
Copyright The Mbed TLS Contributors

See "Third-party licences" for the full licence texts.

Thank you for playing.
```

Playtester names, and any mention of AI tools, are for Humza to add.

## Part 2: "Third-party licences" screen

Show the full text of [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)
together with [licenses/GODOT_COPYRIGHT.txt](../licenses/GODOT_COPYRIGHT.txt).

Godot can also supply the engine's own texts at run time, so they stay correct
after an upgrade: `Engine.get_license_text()`, `Engine.get_copyright_info()`
and `Engine.get_license_info()`. Open Sans, FreeType and the other engine
libraries are in that data; anything added to the game itself (such as
GodotSteam or a new font) is not and has to be added by hand.

Note that `.md` and `.txt` files are not packed into exports with the current
export presets. A screen that reads these files needs them added to the presets'
include filter, or the text copied into the scene.
