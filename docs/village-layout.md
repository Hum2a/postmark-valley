# Postmark Valley — Village Layout

Top-down layout (north up), drawn from the actual coordinates in
`scripts/village_builder.gd`:

![Top-down village layout](images/village-layout.jpg)

## How to read the village without the compass

- **Spine**: post office (north) → village green → south lane. The green's
  signpost is the hub; bunting marks it from a distance.
- **East–west lane** at the green crosses the spine: shop and Rose Cottage
  west, Brook Cottage and the garden gate east, orchard/pond lane far east.
- **Landmarks**: Brook Bridge (west), Mill Pond (north-east), the hill
  (north-west), Valley Farm (east), Mabel's garden gate (centre-east).

## The 3 season routes (signposted in game)

| Route | Where | Season behaviour | Signposting |
|---|---|---|---|
| `riverside_path` | West, along the river | Flooded/blocked in spring | Sign at the bridge end + blue-banded flood marker posts showing the spring waterline |
| `pond_crossing` | Across Mill Pond | Open only in winter (ice) | Sign at the dock: "Mill Pond Crossing (winter ice)" |
| `hill_path` | Up the hill, north-west | Slow/icy in winter | Sign at the approach: "Hill Path (icy in winter)" |

Each route is a real choice: the bridge is always dry, the pond is the
winter shortcut, the hill is the scenic climb, and Mabel's garden gate
(trust unlock) cuts the east–west lane.

## Room to grow: 12–15 homes

5 homes are built; **8 reserved plots** (foundation slab + "Future cottage"
sign in game, white outlines above) take the village to 13 homes without
moving any street: two north, one north-east of the spine, two on the east
lane, three along the south. Adding a home = resident data file
(`data/residents/`) + building on a reserved plot; the round generator
(MUD-188) already scales to that many addresses.

## Not decided yet

New areas (lighthouse hill, woods edge) are **MUD-203, Humza's decision** —
nothing here builds them; reserved plots deliberately avoid those edges.
