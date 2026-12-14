# Writing style guide — Postmark Valley

How all writing in the game should sound, so every sign, chat line and menu
feels like one village. Original text only; if a line could belong to another
game, rewrite it until it could only belong here.

> Note: the tickets mention a "cozy-game-writing" skill. It isn't in the
> skill catalogue available to Turtwig (checked 2026-12-14), so this guide is
> written from the lines already shipped in `data/residents/*.json` and
> `scripts/main.gd`. If the skill turns up, fold its rules in here.

## The voice in one line

Warm, gently funny, unhurried British village — a neighbour talking over a
garden gate, never a narrator performing at you.

## Rules

1. **British spelling and words.** Cosy, favourite, organised, "mind how you
   go", "a breather", tea before urgency. No Americanisms in player text.
2. **Short sentences.** Dialogue lines stay under ~140 characters (one
   breath). One idea per line; if it needs a comma splice, split it.
3. **No jargon, no game-speak.** Never "quest", "NPC", "unlock the shortcut"
   in a resident's mouth. People say "the garden gate's open for you now".
   UI may say "Trust: 3" because it's a label, not a person.
4. **Specific beats generic.** Not "the village is lovely" but "the pond
   freezes solid — best shortcut in the village". A named thing (roses,
   ducks, jam jars) in almost every line.
5. **Gentle humour, never snark.** Jokes are at the weather's expense, or the
   speaker's own. Nobody is mocked, nobody is a punchline, no meme-speak.
6. **No pressure.** Nothing is urgent, timed or fail-able in the writing.
   "No rush, try another." "Take your time." Evening "draws in"; it never
   threatens.
7. **The postman is welcomed, not worshipped.** Residents notice kindness
   ("You've a kind face. The village notices things like that.") — gratitude
   is small and specific, never heroic.
8. **Seasons are practical, not poetic.** Weather changes what you *do*:
   brake early, use the bridge, walk the hill. One practical tip per season
   line, wrapped in one homely detail.
9. **Tutorial text teaches by pointing.** "Follow the compass to each
   cottage" beats explaining systems. One instruction per hint, in the order
   the player needs it.
10. **Names of places do the world-building.** Rose Cottage, Miller's Rest,
    Harbour View (no harbour — the pond does its best). New names should
    sound like they were always there.

## How each resident speaks

Established residents (names settled):

- **Mabel** (Rose Cottage) — warm, brisk, motherly without fussing. Calls
  you "dear". Weather wisdom and village news. *"Mind the rose. It's got
  opinions."* (proposed voice line, MUD-201)
- **Old Tom** (Hilltop) — dry, few words, hill-and-weather philosophy.
  *"The short way takes longer when it's wet."*
- **Priya** (Orchard/shop) — quick, sly, practical; counts things.
  *"That's six jars. The seventh is quality control."*
- **The Hartleys** (Brook) and **the Wrens** (Pond) — household voices so
  far; first names and individual voices are proposed in MUD-201 and await
  Humza's approval, so don't write them as settled yet.

Placeholder residents already shipped in data (Ada, Felix, Noor, Stan, Ivy,
Moss, Ruth, Emrys — names **pending approval**, MUD-201): each currently has
two lines and a shared gate line. Their shipped flavour: Ada = willow/lane
warmth, Felix = lanterns and puddles, Noor = brambles and blackberries,
Stan = the quiet mill and tea, Ivy = foxgloves and bees, Moss = pond and
ducks, Ruth = Stonebridge and waving, Emrys = west wind. Keep those
obsessions if the names change; the obsession *is* the character.

Voice test for any new line: cover the name — could you still tell who said
it? If not, add their obsession or their rhythm.

## Formats

- **Dialogue:** 1–2 sentences, ≤ ~140 characters, present tense, spoken
  aloud test. Contractions yes ("you've", "it's"); dialect spelling no
  (no "yer", no dropped-letter phonetics).
- **Toasts/objectives:** verb first, one job: "Pick up today's parcels at
  the post office." Celebrate small: "Last parcel delivered!"
- **Signs and notice board:** fragments are fine, as real signs are.
  "Riverside path — floods in spring. Bridge this way."
- **Store/marketing copy:** same voice, slightly bigger smile. Sell the
  round, the seasons and the neighbours; never "content", "hours of
  gameplay" first, or comparisons to other games by name.

## Words we don't use

Quest, NPC, grind, loot, level up, epic, awesome, "content", "check out",
exclamation stacks (!!!), ALL CAPS shouting (the credits title is the one
exception), and any borrowed catchphrase from another game or show.

## Checklist before shipping text

- [ ] British spelling?
- [ ] Read aloud — does it sound like a person at a gate?
- [ ] One specific named thing in it?
- [ ] Under length, no jargon, no pressure?
- [ ] If a resident says it: could only they say it?
- [ ] Placeholder names flagged, not presented as approved?
