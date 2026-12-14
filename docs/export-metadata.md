# Export metadata — what Windows and Linux builds show

This is the plain-language note for the export settings in
`export_presets.cfg`. Those settings are the form Godot fills in when it
builds the downloadable game. They are not the game itself.

## Windows

Right-click the `.exe` in Explorer, choose **Properties**, then **Details**.
The fields below are what that window reads.

| What you see | Setting | Value |
|---|---|---|
| Icon | `application/icon` | `res://icon.svg` (the project's own icon) |
| Product name | `application/product_name` | Postmark Valley |
| Company | `application/company_name` | Humza Butt |
| File description | `application/file_description` | Postmark Valley — village postman game |
| File version and product version | left blank on purpose | Taken from the project version |

**Company name.** Windows calls this field "Company". There is no studio
name written down in the repo. The credits say the game is by Humza Butt,
so that name is used. Change the one string in `export_presets.cfg` if a
different name should appear.

**File version.** Godot 4.7 treats a blank `application/file_version` and
`application/product_version` as "use the project version". The project
version is the `config/version` line under `[application]` in
`project.godot`. Godot turns `0.3.0` into the four-part number Windows
expects, `0.3.0.0`.

That line is **not in `project.godot` on `main` today**, even though
MUD-171 (version numbers and release tags) is marked Done. Until the line
exists, Godot's own fallback is `1.0.0.0`. This file does not invent a
version to hide that gap. Adding `config/version` is the version-number
change, not this one.

**Icon.** The ticket said to use the icon from "A17" once it exists. There
is no A17 file and no A17 ticket in the repo. The original project icon is
already here: `icon.svg` (also `config/icon` in `project.godot`). Godot 4.7
accepts an SVG for the Windows icon and scales it. No new icon was drawn
or downloaded. The debug console program, if you export a debug build, uses
the same SVG.

## Linux

Reviewed against Godot 4.7.2's Linux export options. Linux builds do not
have the Windows Details fields (no icon, company, or file version in the
preset). What the Linux preset does set:

- Name: `Linux`, output `builds/linux/postmark-valley.x86_64`
- Architecture: `x86_64` (a normal 64-bit PC)
- Game data embedded in the one file (`binary_format/embed_pck=true`), same
  idea as the Windows exe
- Desktop texture format on, mobile texture format off
- A console wrapper only for debug exports, not for the release build
- Remote deploy over SSH left off, so a build does not try to copy itself
  to another computer

Nothing else on the Linux preset needed changing.
