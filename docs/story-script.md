# Story script — day by day (Day 1 → final day)

Beat sheet for the seven-day week: deliveries, story moments, unlocks,
season, and the new thing each day teaches. Voice: `docs/writing-style.md`.
Cast: `docs/residents.md`.

## ⚠️ Status and reconciliation

- **Story spine not locked:** MUD-199 (Humza: lock the spine and ending) is
  still open. This script is written around the **recommended** Pitch B,
  "Tom's Weather Book" (`docs/story-options.md`), because a script was
  asked for now — but the spine column is deliberately separable: if Humza
  picks Pitch A or C, only the "story parcel" rows change; deliveries,
  seasons, teaching and unlocks stand.
- **Week shape decided:** MUD-183 is Done; shipped schedule
  (`season_manager.gd` DAY_SEASONS) is Spring 1–2, Summer 3–4, Autumn 5–6,
  Winter 7 — a magical year in a week.
- **Shipped placeholder beats disagree with that schedule:**
  `data/story_beats.json` says Day 3 "Spring flood" (schedule: summer) and
  Day 6 "Winter coming" (schedule: autumn). Those toasts are placeholders
  pending this script; updating them is a follow-up code/data change once
  MUD-199 is decided — not silently rewritten here.
- Placeholder resident names (Ada/Felix/Noor/Stan/Ivy/Moss/Ruth/Emrys)
  pending MUD-201; scenes are written to homes/obsessions so a rename
  doesn't break them.
- No timers, no fail states: a story parcel waits in the satchel until
  delivered. Each day ≈ 15–20 minutes of round + 1–2 story moments;
  whole game ≈ 2–2.5 hours.

Required deliveries below are the shipped `story_days` targets in
`data/residents/*.json`; the round generator adds ordinary parcels around
them.

---

## Day 1 — First round (Spring)
- **Teaches:** ride, steer, brake, pick up at the post office, follow the
  compass, deliver at a door, return to finish the day (tutorial hints).
- **Required deliveries:** Mabel (Rose Cottage).
- **Scenes:** Title → Mabel by the green welcomes you; riverside path is
  flooded (spring) so the first route lesson is "the bridge stays dry".
- **Story parcel (Pitch B):** Old Tom's weather book is mentioned by Mabel
  ("Tom's been asking after the new postman") — hook only, no item yet.
- **Unlocks:** journal, trust display. **Toast:** "Day 1: Mabel is waiting
  by the green."

## Day 2 — New faces (Spring)
- **Teaches:** chatting (trust +1/day), bell, respawn-to-road.
- **Required deliveries:** Ada (Willow Cottage) — the west lane opens up.
- **Scenes:** Ada's welcome; first request offered on a chat.
- **Story parcel:** Tom lends the weather book at Hilltop: "Jot down what
  the paths are doing." Book screen unlocks (route table in his handwriting).
- **Unlocks:** requests, weather book. **Toast:** "Day 2: the west lane
  residents are expecting post."

## Day 3 — Long light (Summer)
- **Teaches:** sorting mini-game (skippable), cosmetics at trust thresholds.
- **Required deliveries:** the Hartleys (Brook), Felix (Lantern House),
  the Wrens (Pond).
- **Scenes:** riverside path open again — first season route change the
  player *feels*; Hartleys add the brook-gauge page to the book.
- **Story parcel:** gauge log to the Hartleys; their correction carried
  back towards Tom. **Unlocks:** sorting, first cosmetic.
- **Toast (proposed, replaces placeholder):** "Day 3: summer. The riverside
  path is dry again — Tom will want that written down."

## Day 4 — Halfway (Summer)
- **Teaches:** trust unlocks change routes (garden gate shortcut).
- **Required deliveries:** Noor (Bramble), Priya (Orchard/shop).
- **Scenes:** Mabel opens the garden gate (trust milestone scene); Priya
  adds the orchard page — first frost dates, in summer, because Priya plans.
- **Story parcel:** seed catalogue to Mabel; her pencilled order back.
- **Unlocks:** garden shortcut, stamp album hinted. **Toast:** "Day 4:
  halfway through the week. Trust opens shortcuts."

## Day 5 — Leaves on the lanes (Autumn)
- **Teaches:** slippery surfaces, brake early; photo mode / journal review.
- **Required deliveries:** Stan (Miller's Rest).
- **Scenes:** autumn colour turn overnight (the magical year); Stan's mill
  page for the book; you reach the book's first page — Tom arrived as a
  newcomer too. The village has been doing for you what it did for him.
- **Story parcel:** harvest parcel to Stan; a page in an older hand.
- **Unlocks:** —. **Toast:** "Day 5: leaves on the lanes. Brake early,
  ring the bell often."

## Day 6 — First frost (Autumn)
- **Teaches:** icy hill is slow (walk-it-down honesty), headlamp at dusk.
- **Required deliveries:** Ivy (Foxglove), Old Tom (Hilltop).
- **Scenes:** Ivy enters your first delivery in her notebook of firsts;
  Tom, at the bench: the book is nearly full, one page left, "for winter".
- **Story parcel:** the book carried up to Tom for checking; he returns it
  with the last page blank. **Unlocks:** —.
- **Toast (proposed):** "Day 6: first frost on the hill. Slow and steady."

## Day 7 — Final delivery (Winter)
- **Teaches:** frozen pond shortcut (the winter route), ending, free roam.
- **Required deliveries:** Moss (Harbour View), Mabel (Rose), Ruth
  (Stonebridge), Emrys (Westfield) — the far corners, now familiar.
- **Scenes:** snow; pond crossing open; every neighbour passed adds a last
  line to the book. Final delivery: the full book back up the icy hill to
  Tom — careful climb, not a race.
- **Ending scene:** summit bench, lamps coming on in the valley; Tom hands
  the book back with a fresh one inside, first page headed with your name.
  Credits; then free roam (ENDING → FREE_ROAM states, MUD-197).
- **Toast:** "Day 7: one last round. Make it count, postman."

## After the ending
Free roam on Day 7 winter: no rounds, no clock, chats and stamps remain.
Post-launch ideas live in `docs/post-launch.md` (#154).

## Build implications (for whoever implements the spine)
1. Weather-book screen reading the existing route table + written pages.
2. ~7 story parcels (one/day) using the normal satchel/deliver flow.
3. Update `data/story_beats.json` toasts to the proposed Day 3/Day 6 text
   (and clear its `placeholder` flag) once MUD-199 is decided.
4. Ending scene staging at the summit bench; states already exist.
