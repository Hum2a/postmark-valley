# Store screenshot candidates (#113)

10 candidates at **1920x1080** (JPEG q90 for repo size; regenerate PNGs
any time with the harness below), captured from the real game with
`tools/screenshot_harness.tscn` at `--resolution 1920x1080`.
Steam needs at least 5; Humza picks the final set/order.

| File | Shows |
|---|---|
| 01_spawn.jpg | Hero shot: postman at the post office, spring |
| 02_village_overview.jpg | Whole village from above |
| 03_post_office.jpg | Post office front with bike |
| 04_cottage_a.jpg | Cottage delivery point |
| 05_mabel_green.jpg | Mabel on the village green |
| 06_riverside_spring_flood.jpg | Spring flood blocks the riverside path |
| 07_pond_winter.jpg | Winter pond frozen into a shortcut |
| 08_hill_summer.jpg | Hill in summer |
| 09_village_autumn.jpg | Autumn village, late afternoon |
| 10_village_night.jpg | Night, lamps lit |

Suggested first five: 01, 02, 07, 09, 10 (hero, scale, winter twist,
autumn colour, night mood). Note the HUD is visible — Steam allows HUD
in screenshots; photo mode (#74) can capture clean versions if preferred.
Re-capture after lighting/HUD changes (#38/#64 are already in this stack):

`xvfb-run godot --path . --resolution 1920x1080 res://tools/screenshot_harness.tscn -- --shots=/tmp/shots`
