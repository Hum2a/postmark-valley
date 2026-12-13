# Postmark Valley — Art Direction Sheet

One-page visual guide. Everything here is our own: screenshots are from
`tools/screenshot_harness.gd` running the real game, and every hex value is
taken from the colours already in code (`scripts/main.gd`,
`scripts/village_builder.gd`). No reference art from other games.

![Village overview](images/village-overview.jpg)

## The look in one sentence

Cosy low-poly storybook village: chunky readable shapes, warm cream-and-red
buildings, saturated greens, soft fog, and seasons that recolour the whole
valley rather than swapping models.

## Palette by season

Ground and path colours are the actual per-season values in `_apply_season()`:

| Season | Ground | Path | Accent | Mood |
|---|---|---|---|---|
| Spring | `#80B863` | `#D1B280` | flood blue `#478CD1`, blossom petals | fresh, wet, riverside path flooded |
| Summer | `#75B05C` | `#D6B885` | flower colours, drifting motes | warm, lazy, everything open |
| Autumn | `#A39E5C` | `#C7A373` | foliage turns orange (base lerped to `#D97A2E`), falling leaves | golden, slippery leaves |
| Winter | `#EBF0FA` | `#E6E8F0` | ice `#DBEDFA`, snow caps, snowfall | quiet, pond frozen into a shortcut |

Shared colours (all seasons):

- Sky: day top `#4C8FE6`, horizon `#B8D6F0`; dusk `#6B5C9E` → `#FC9961`;
  night `#060B21` with warm lamp/window glow.
- Postbox/bike red `#C73833` — the hero accent; use sparingly so it pops.
- Cream walls `#F5E0C2`-ish, dark UI panels `rgba(31,41,61,0.72)`, cream
  cards `#FAF2E0`, toast cream `#FFF2CC`.
- River `#478CD1`; frozen river/pond pale `#B8D6E0`-ish with ice `#DBEDFA`.

## Shape language

- **Chunky primitives, softened**: boxes/cylinders/cones/spheres with
  generous proportions; roofs are simple prisms, trees are blobs on trunks.
- **Readable silhouettes first**: every building has a hanging sign, every
  route a landmark (bridge, pond, hill, gate). If you can't tell where you
  are from shapes alone, the layout is wrong (see MUD-204).
- **Procedural detail, not textures**: noise texture only for ground/path
  grain; detail comes from small props (crates, laundry, bunting, lamps,
  post boxes, sheep, birds) rather than surface detail.
- **Characters**: simple capsule-ish bodies, big heads, one signature
  accessory each (bun, flat cap, scarf). Animation is squash/breathe/wave,
  not skeletal realism.
- **UI**: cream cards, red buttons, dark translucent HUD panels, one
  compass arrow. Friendly rounded corners (radius 12–18).

## Lighting moods

- Sun driven by time of day (`day_cycle.gd`): warm at dawn/dusk
  (`#FFAE75`-ish), bright neutral midday, dim blue night with moonlight.
- Lamps and windows glow up as daylight falls; fireflies on summer nights.
- Soft fog + slight glow + ACES tonemapping; shadows soft (PCF, blur 1.35).
- Season dressing: petals (spring), motes (summer), leaves (autumn),
  snow (winter); snow caps and frozen water only in winter; flowers hide
  in winter; grass tufts hide under snow.

## Season reference (our screenshots)

Spring — riverside path flooded, bridge is the dry route:

![Spring riverside flood](images/spring-riverside.jpg)

Summer — the hill in full green:

![Summer hill](images/summer-hill.jpg)

Autumn — orange foliage, golden light:

![Autumn village](images/autumn-village.jpg)

Winter — Mill Pond frozen into a shortcut:

![Winter pond](images/winter-pond.jpg)

## Rules for new content

1. Original shapes/colours only — no assets or designs from other games.
2. New buildings: cream/pastel walls, one saturated roof colour, a sign.
3. New props: one primitive family, one accent colour, readable at 20 m.
4. Seasonal variants recolour/dress existing geometry; don't fork models.
5. If it needs a texture to read, simplify the shape instead.
