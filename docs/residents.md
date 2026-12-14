# Resident bible — Postmark Valley

Every resident: home, personality, wants, three trust stages, season quirks,
routine and mini story arc. Voice rules live in `docs/writing-style.md`;
dialogue lines live in `data/residents/*.json`.

## ⚠️ Reconciliation — read this first (decision needed, MUD-201)

Three rosters exist and they don't yet agree. This bible documents what is
**shipped**, and flags the rest rather than silently rewriting it:

1. **Settled (5 households):** Mabel (Rose Cottage), Old Tom (Hilltop),
   Priya (Orchard/shop), the Hartleys (Brook), the Wrens (Pond). Keep.
2. **Shipped placeholders (8):** Ada (Willow), Felix (Lantern House), Noor
   (Bramble), Stan (Miller's Rest), Ivy (Foxglove), Moss (Harbour View),
   Ruth (Stonebridge), Emrys (Westfield). These are in the live game with
   `placeholder_name: true` in their data files, pending Humza's approval.
3. **Proposed in MUD-201 (15 people):** a different, richer roster — first
   names for the Hartleys (Nora & Felix) and Wrens (Edith & Kit), plus June
   Bell, Leena Shah, Owen Pike, Sana Moss, Bea Ellis, Rowan Vale, Idris
   Finch and Alma Reed, with trust arcs. **Not approved yet** (MUD-201 is
   still open, agent:humza) and it collides with roster 2 (e.g. "Felix" is
   both a Hartley there and the Lantern House resident in game; "Moss" is a
   surname there and a first name in game).

**Recommendation:** Humza picks one direction on MUD-201 — (a) approve the
shipped 13 homes and deepen them (this bible is written for that), (b)
approve the MUD-201 15 and treat roster 2 as renamed/replaced, or (c) a
merge: keep shipped homes, adopt MUD-201's trust-arc writing for them.
Until then, new dialogue (#15) is written against the shipped roster and
marked provisional where names are placeholders.

Trust stages used below: **1 Stranger** (polite, practical) → **2 Regular**
(personal detail, small favour) → **3 One of us** (they ask for help, share
something, or change something visible). Missed rounds never reset trust.

---

## Settled residents

### Mabel — Rose Cottage
Dry, capable, secretly proud of unruly roses. The village's memory and its
unofficial welcome committee; her garden gate shortcut is the game's first
trust reward. **Wants:** her old seed-swap circle back, without a fuss.
**Routine:** green in the morning, home midday, shop afternoons.
**Trust:** 1 weather-and-route wisdom → 2 seed catalogue left in the dry box
→ 3 a swap envelope she signs herself; gate opens. **Seasons:** spring seed
envelopes; summer porch shade; autumn rose hips on the sill; winter the side
box when the step ices. **Arc:** newcomer-welcomer becomes the one being
looked after, slightly, and pretends not to notice.

### Old Tom — Hilltop Cottage
Unhurried former sign painter; notices every weather change, pretends not to
notice visitors. **Wants:** his walking map finished and actually used.
**Routine:** fields early, green at midday, home to paint.
**Trust:** 1 hill warnings → 2 a replacement pencil, rough map carried
downhill → 3 the marked-up map he chooses to share. **Seasons:** spring mud
avoided; summer bench chats; autumn rattling signs; winter lower-gate
handoffs. **Arc:** the valley's knowledge passes to the new postman.

### Priya — Orchard Cottage (runs the shop)
Quick with figures, sly with jokes, bad at leaving a job half done.
**Wants:** one quiet afternoon the shop doesn't depend on her for.
**Routine:** shop mornings, green after lunch, orchard, shop to close.
**Trust:** 1 shop small-talk → 2 corrected crate counts carried to the shed
→ 3 the first order she lets someone else sign for. **Seasons:** spring
blossom orders; summer checkout bell; autumn crates; winter shorter hours.
**Arc:** learning to delegate, one parcel at a time.

### The Hartleys — Brook Cottage
Household voice so far (no individual dialogue shipped yet — see #15).
Practical, brook-watchers; the riverside path flood is their weather.
**Wants:** a clear record of which crossing stays usable in wet weather.
**Trust:** 1 gauge readings → 2 corrections carried to Tom → 3 a revised
route card in the Brook box. **Seasons:** spring high water; summer front
gate; autumn leaf-clogged step; winter lane-side handoff.
MUD-201 proposes Nora (gauge keeper) & Felix (tinkerer) — unapproved.

### The Wrens — Pond Cottage
Household voice so far. Pond people: birds, ice, blackberries.
**Wants:** the pond record kept properly, with room for other people's
observations. **Trust:** 1 notebook deliveries → 2 someone else's
contradictory count carried back → 3 the joint record, both counts credited.
**Seasons:** spring dawn counts; summer shade; autumn migration notes;
winter the frozen-pond shortcut is *their* front path.
MUD-201 proposes Edith (bird counter) & Kit (sketcher) — unapproved.

## Shipped placeholder residents (names pending MUD-201)

### Ada — Willow Cottage *(placeholder name)*
Lane warmth; "willow bends but never breaks" is her whole philosophy.
**Wants:** the west lane to feel as known as the green. **Routine:** home,
green midday, home. **Trust:** 1 welcome → 2 lane news → 3 a willow cutting
for the post office yard. **Seasons:** spring catkins; summer shade;
autumn leaf-fall; winter bare branches, earlier lamp.

### Felix — Lantern House *(placeholder name; collides with MUD-201's Felix Hartley)*
Keeps a lantern lit for late rounds, out of habit and kindness.
**Wants:** nobody to ride the dark lane unlit. **Trust:** 1 puddle warnings
→ 2 lamp oil deliveries → 3 a second lantern, for the bridge. **Seasons:**
spring longer evenings, lantern later; summer barely lit; autumn lit at
tea-time; winter lit all day, proudly.

### Noor — Bramble Cottage *(placeholder name)*
Fights the brambles, accepts blackberries as the apology.
**Wants:** a fence the brambles respect (they won't). **Trust:** 1 bramble
reports → 2 a jar of blackberries for the round → 3 a cutting planted by
the post office, "for next year". **Seasons:** spring blossom; summer
fruit; autumn jam; winter bare canes, plans drawn.

### Stan — Miller's Rest *(placeholder name)*
The mill is quiet, the wheel still dreams; Stan is at peace with both.
**Wants:** slow rounds and warm tea, for everyone. **Trust:** 1 tea
philosophy → 2 mill stories → 3 the wheel turned once, for old times.
**Seasons:** spring high water; summer dust and swallows; autumn harvest
talk; winter the wheel iced still.

### Ivy — Foxglove Cottage *(placeholder name)*
Foxgloves by the door, bees by the dozen, mind both. Keeps a notebook of
firsts (first stamp pressed in it). **Wants:** every first thing recorded.
**Trust:** 1 bee warnings → 2 notebook pages shown → 3 your first delivery
entered in the book. **Seasons:** spring seedlings; summer foxglove spires;
autumn seed heads; winter notebook by the fire.

### Moss — Harbour View *(placeholder name; "Moss" is a surname in MUD-201)*
No harbour, but the pond does its best; ducks judge the gardening, fairly.
**Wants:** a garden the ducks approve of. **Trust:** 1 duck reports → 2
seed packets → 3 a duck-proof bed, mostly. **Seasons:** spring ducklings;
summer pond weed; autumn migration; winter ice, ducks unimpressed.

### Ruth — Stonebridge House *(placeholder name)*
Stonebridge has stood a hundred years; Ruth waves at every bell, tradition
now. **Wants:** the bridge's stories kept. **Trust:** 1 waves → 2 bridge
history in instalments → 3 a plaque, wording argued over happily.
**Seasons:** spring flood marks; summer swallows under the arch; autumn
mist; winter frost on the parapet.

### Emrys — Westfield Cottage *(placeholder name)*
Westfield wind could post a letter by itself. The valley's far corner,
glad to be found. **Wants:** the west field path kept on the round.
**Trust:** 1 wind reports → 2 a windsock for the lane → 3 the path named
on Tom's map. **Seasons:** spring lambs; summer hay; autumn stubble;
winter wind with opinions.

---

## Appendix: MUD-201 proposal (unapproved)

The full 15-person proposal with arcs lives on MUD-201. Its first eight
(Mabel, Tom, Priya, Nora & Felix Hartley, Edith & Kit Wren, June Bell) and
seven supporting residents (Leena, Owen, Sana, Bea, Rowan, Idris, Alma) are
**not** in the game. If approved, this bible and `data/residents/*.json`
need a renaming pass, and shipped placeholder dialogue (#15) should be
re-voiced, not just renamed. Nothing in this document approves that roster;
the decision is Humza's on MUD-201.
