# Village Postman — cosy low-poly 3D game for Steam
Prepared 2026-12-10 for Humza. Locked so far: solo, single-player, 3D, cosy low-poly
exploration, **village postman doing delivery rounds**.

## UPDATE — locked 2026-12-10, 10:46–10:48 (main chat)
- **On a bike, fast and breezy. Twist: seasons change the routes** (Humza picked this
  over The Undelivered Letters). Scope guard: 2–3 routes that actually change per season.
- **Engine: Godot 4** — accepted by Humza, who knows basically nothing about game dev,
  on the condition it can go on Steam. Confirmed yes. Use **Godot 4.7.2 stable**
  (18 Aug 2026); 4.8 is only rc1. Standard build, export templates matching 4.7.2.
- Next step still unanswered in chat: "Want me to start the skeleton now?" He then asked
  whether there's a desktop app — answered: Mac app + muse.ai on desktop. He'll need
  desktop for Godot.
- Full ready-to-start plan: `~/workspace/postman-vertical-slice-plan.md` (vertical slice,
  season route table, project layout, first-session checklist, Steam timing).

## Locked shape (from main chat, 2026-12-10)
- You're the new postman in a small valley village. Each day: pick up post at the post
  office → walk/ride your round → deliver to cottages, farm, shop, lighthouse on the hill.
- Earn residents' trust → new requests, shortcuts open, new areas unlock. End of day,
  back home; next day brings new deliveries and little stories.
- Suggested scope in chat: a 2–3 hour game, ~12–15 residents, a week of in-game days.
  Name ideas floated: *Postmark Valley*, *The Village Post*, *Letters to Larkspur*.

## Twist options — what to pick, and what each one costs

### 1. The Undelivered Letters (recommended)
A box of decades-old letters is found in the post office attic. Delivering them — to
the original addresses, or their descendants — slowly reveals the village's history
and gives the game a proper ending.
- What it adds: a narrative spine and a reason to finish; each old letter is a small quest.
- Scope cost: **Low.** No new systems — same delivery loop, just a second, special
  satchel. The work is writing ~8–10 short letters, not new mechanics.
- Steam hook: "deliver the mail that never arrived" is a one-line pitch that stands out.
- Risk: needs good short writing; weak if the letters are filler.

### 2. The Village Changes With the Seasons
One week per season, or days that shift weather: rain floods the low path, snow opens
the frozen pond shortcut, autumn leaves hide collectibles.
- Scope cost: **Medium.** Same map, but weather/season variants, path states, and
  seasonal dialogue. Easy to half-finish.
- Risk: four versions of everything tempts scope creep. Keep it to weather affecting
  2–3 routes if chosen.

### 3. Strange Parcels
Some parcels are odd — a ticking (but harmless) clock, a plant that hums, a letter
addressed to the lighthouse keeper from the sea. Delivering them triggers small,
gentle oddities around the village.
- Scope cost: **Low–medium.** A handful of scripted moments; no new core system.
- Risk: can drift into "wacky for its own sake" and dilute the cosy tone.

### 4. A Rival / The Last Postman
The previous postman vanished, or a courier company wants to replace the village
post. You win the village over one delivery at a time.
- Scope cost: **Low** as story, **high** if it becomes a timed/competitive mechanic.
- Risk: competition/timers fight the cosy brief. Keep it as story only, never a countdown.

**Recommendation:** Twist 1, The Undelivered Letters — it gives the game an ending and a
pitch without adding a system, which is exactly what a solo first Steam game needs.
Twist 3 (a few strange parcels) can be sprinkled in later as flavour, not as the spine.

## One-page starter plan (once the twist is picked)
- **Map:** one hand-built valley village, not open world. Hub: post office. Districts:
  village green + shop, farm, riverside cottages, hill + lighthouse, woods edge.
  Reuse 3–4 low-poly cottage variants; distinct props (signs, fences, gardens) do the
  character work.
- **Residents:** 12–15, each with 3–4 short chats. Trust = deliveries done for them;
  trust unlocks a shortcut, a request, or a new area — never a stat grind.
- **Structure:** 7 in-game days. Days 1–2 teach the round; days 3–5 add the twist
  letters/requests; day 6–7 resolve the story and end with a final delivery.
- **Vertical slice (build first):** walk the village, pick up 3 parcels, deliver them,
  one NPC chat, day/night change, save/load. If that 15-minute slice feels good, the
  game exists.
- **Art:** low-poly, warm palette, one hero shot (post office at golden hour / lighthouse
  on the hill). No combat, no procedural generation in v1.
- **Audio — a twist only Humza can do cheaply:** he already builds original synthetic
  voices (bombaclart.js, 30 Kokoro voices, synthetic-only, no ripped clips). The same
  Kokoro approach could give each resident a distinct synthetic voice for short
  barks/greetings. Optional; keep out of v1 until the slice is done.
- **Engine (suggested default): Godot 4.** Free forever (MIT, no royalties), GDScript
  is Python-like — fits Humza, whose Pokémon Battle Simulator used Python (Flask).
  Good for stylised low-poly 3D, Jolt physics built in. Unity 6 is the alternative if
  he already knows C# or expects the project to grow large (Personal free under $200k
  revenue/funding; deeper asset store, heavier start). Don't switch mid-project.

## Steam — know now, act later
- Steam Direct fee: **$100 per product**, non-refundable, recouped after $1,000 in
  Adjusted Gross Revenue; Valve takes 30% up to $10m.
- Store page must be public as "Coming Soon" for **at least 2 weeks**; tax verification
  can take up to 30 days; plan at least a month for onboarding.
- **Don't pay the $100 yet** — pay when the vertical slice exists and the twist is locked.
- Page needs a trailer + at least 5 gameplay screenshots; page and build reviewed separately.

## Next decision (one question)
Pick a twist — recommended: **The Undelivered Letters**. After that, the next step is
a Godot project skeleton + the vertical slice, not more brainstorming.

Sources: main-chat messages 2026-12-10 09:59–10:04 (solo / single-player / 3D / cosy
low-poly / village postman; 2–3 hr, 12–15 residents, week of days; name ideas);
Steam fee/review facts from https://manalens.dev/blog/how-to-publish-a-game-on-steam
and https://manalens.dev/blog/indie-game-publishing-guide; engine comparison from
https://zeroraised.com/blog/godot-vs-unity-for-indie-developers and
https://www.theaitools.tech/2026/10/godot-vs-unity-for-indie-beginners.html;
cosy-game lengths from https://ashortsail.com/blog/best-cozy-indie-games/.
