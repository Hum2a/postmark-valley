# Story options: the week and the final day

Three short story ideas ("pitches") for Postmark Valley's week of in-game days and
its last day, plus a recommendation. Pick one, mix two, or send them back. Nothing
here has been built yet; this is a planning document only.

**Words used here**

- **Story spine:** the one thread that runs through the whole week and gives the
  player a reason to reach the end. The daily parcel rounds stay as they are; the
  spine sits on top of them.
- **Story parcel:** a special parcel or letter that moves the story on. It goes in
  the satchel with the normal parcels and is delivered the same way (ride there,
  press E).
- **Beat:** one moment in the story, such as "Tom shows you his book".

**Rules every pitch keeps**

- **Cosy:** no timers, no countdowns, no way to fail. A story parcel waits in the
  satchel until you deliver it, however long you take. Evening only brings the lamps
  on, as it does now.
- **Length: 2 to 3 hours.** Seven days. Each day is the normal round (about 15 to
  20 minutes) plus one or two story moments. Seven rounds of 15 to 20 minutes, plus
  chats and a 10-minute ending, comes to about 2 to 2.5 hours, with room for people
  who like to wander.
- **The seasons twist matters to the story,** not only to the scenery. Each pitch
  needs at least one route that only works, or only feels right, in one season.
- **Original.** None of these borrow a plot, scene or character from another game.
  The old "Undelivered Letters" idea stays out of the spine, as agreed in
  `docs/postman-vertical-slice-plan.md`.
- **Keep the residents we have:** Mabel (Rose Cottage), Old Tom (Hilltop Cottage),
  Priya (Orchard Cottage, runs the shop), the Hartleys (Brook Cottage) and the Wrens
  (Pond Cottage). The 7 to 10 residents still to come slot in as extra senders and
  receivers; no pitch depends on them.

## First, a problem all three share: how do seasons fit in one week?

Right now the season changes every three days (`start_next_day` in
`scripts/main.gd`), so a 7-day game goes spring, spring, spring, summer, summer,
summer, autumn. **Winter never arrives,** and winter holds the best route change
(the frozen pond shortcut). Two simple ways round it:

1. **Seven rounds across one year (recommended).** Each in-game day is one working
   day from your first year as postman, a few weeks apart. A title card at the start
   of each day says "Early spring", "Midsummer" and so on. Suggested order:
   spring (days 1 and 2), summer (day 3), autumn (days 4 and 5), winter (days 6
   and 7). Summer has no route changes, so it is a gentle easy day in the middle.
   Winter on day 6 lets the player learn the pond shortcut before the last day.
2. **A valley quirk.** Postmark Valley simply has odd weather and everyone shrugs
   about it. Cheaper to explain, but it asks the player to accept magic in a village
   that has so far felt real.

All three pitches below use option 1. Changing the schedule is a one-line game-code
change for whoever owns gameplay; this document does not make it.

---

## Pitch A: "Across the Pond"

**In one line:** two neighbouring families who stopped speaking years ago are
brought back together one delivery at a time, and only the winter ice lets you
finish the job.

**Opening (day 1, spring).** Your first round. Mabel, who knows everyone, mentions
that the Hartleys (Brook Cottage) and the Wrens (Pond Cottage) live a short walk
apart but have not spoken since a silly argument about a borrowed rowing boat that
sank. Neither will say sorry first. Both still ask after each other, sideways, when
you deliver.

**Midweek turn (days 3 to 5, summer into autumn).** The Hartleys give you a parcel
"for nobody in particular" and ask you to "leave it somewhere near the pond". It is
a repaired oar. The Wrens, a day later, ask you to drop a jar of pond-side
blackberries "near the brook". You start carrying little unsigned gifts between
them. In autumn Priya spots what is going on and quietly helps, putting both
families' orders in one box so you have an excuse to visit both.

**Final delivery (day 7, winter).** The pond has frozen. The Hartleys hand you a
real letter, signed this time: an invitation. The quickest way to Pond Cottage is
the frozen pond crossing, a route that only opens in winter. You can ride round the
long way if you like; nothing is lost.

**Ending scene.** Evening. Both families are out on the ice with lanterns. The old
boat argument turns into a joke. Mabel and Old Tom watch from the bank. The Wrens
ask you to stay for cocoa, and the camera pulls back over the snowy valley.

**Who matters most:** the Hartleys and the Wrens (the heart of it), Mabel (who
explains it), Priya (who helps), Old Tom (a small, funny cameo).

**Seasons twist:** the ending is only possible in winter, because the pond crossing
in `season_manager.gd` only opens then. The spring flood on the riverside path can
also be the Hartleys' excuse for "not getting round" to visiting early on.

**What it would take to build:** about 6 story parcels, a few extra dialogue lines
for the Hartleys and Wrens (who have none yet), and one ending scene. No new
systems.

**Risk:** a quarrel is a small amount of conflict. It has to stay gentle and a bit
silly, never bitter.

---

## Pitch B: "Tom's Weather Book" (recommended)

**In one line:** Old Tom has kept a notebook about the valley's weather and paths
for fifty years; this year he asks you to help fill it in, and by the end it is
yours to keep.

**Opening (day 1, spring).** Old Tom says his hands are not what they were and the
hill is a long way down. He lends you his weather book, full of notes such as "Brook
over the low path again. Use the bridge." He asks you to jot down what the paths are
doing on your rounds. This book is how the game teaches the seasons: the route
table becomes Tom's handwriting.

**Midweek turn (days 3 to 5, summer into autumn).** Neighbours start adding their
own lines when you deliver. Mabel adds which week her roses opened. The Hartleys
add how high the brook came. Priya adds the first frost on the orchard. In autumn
you reach the very first page and find Tom arrived in the valley as a newcomer too,
unsure anyone would talk to him. The village has been doing for you what it once
did for him.

**Final delivery (day 7, winter).** The book is full. You carry it back up to
Hilltop Cottage. Winter makes the hill path icy and slow, so it is a careful,
unhurried climb rather than a race. Every neighbour you pass on the way gives you a
last line to add.

**Ending scene.** Tom and you sit on the summit bench above the snowy village. He
reads the last page, then hands the book back with a fresh one tucked inside it,
the first page already headed with your name. The lamps come on down in the valley,
one by one.

**Who matters most:** Old Tom (the heart of it), Mabel, the Hartleys and Priya (who
each add pages), the Wrens (who add the winter page about the pond freezing).

**Seasons twist:** the twist becomes the story. Every route change is something to
write down, and the book shows the player the route rules in a friendly way. The
final climb uses the slow winter hill path.

**What it would take to build:** a simple book screen that reads its notes from
the existing route table plus a few written lines, about 7 story beats (one a day),
and one ending scene. One small new screen; no other new systems.

**Risk:** Tom getting older must feel warm, not sad. He is passing on a hobby, not
saying goodbye.

---

## Pitch C: "The Valley Postmark"

**In one line:** the post office's ink stamp has worn smooth, the whole village
helps design a new one, and the first letter stamped with it is addressed to you.

**Opening (day 1, spring).** Every letter you deliver carries a faded, blank
postmark. Priya says the old rubber stamp wore out before you arrived and suggests
the village design a new one. Each household offers one small thing for it, linked
to its season.

**Midweek turn (days 3 to 5, summer into autumn).** You collect the pieces on your
rounds: a pressed rose from Mabel (spring), a sketch of the bridge that stays dry
in the flood from the Hartleys (spring), Old Tom's outline of the hill from his
bench (summer), an orchard leaf from Priya (autumn). In autumn the residents start
holding things back and whispering. The design is "nearly finished, but missing
something", and nobody will tell you what.

**Final delivery (day 7, winter).** The Wrens give you the last piece, a curl of
ice-skate track from the frozen pond. The new stamp is made. Your last parcel of the
week is the first letter to carry it, and the address on it is the post office:
it is for you.

**Ending scene.** You open it at the post office counter as evening falls. It is a
card signed by every resident. The new postmark shows the valley's rose, bridge,
hill, leaf and pond, and in the middle a small bicycle with a bell. Outside,
everyone has gathered and rings their bicycle bells.

**Who matters most:** everyone about equally. Priya starts it, the Wrens finish it,
Mabel, Old Tom and the Hartleys each give one piece.

**Seasons twist:** each piece comes from one season, so the player has to see the
whole year to finish the stamp. The Wrens' winter piece is fetched across the
frozen pond.

**What it would take to build:** about 6 story parcels and pickups, one stamp
picture that fills in piece by piece, and one ending scene. No new systems.

**Risk:** a letter for the player at the end is lovely but expected. The ending has
to earn it with details from the week.

---

## Recommendation: Pitch B, "Tom's Weather Book"

- **It makes the seasons twist the story,** instead of a backdrop for it. The book
  is the route table in Tom's handwriting, so the story and the teaching are the
  same thing. A and C use the seasons; B is about them.
- **It is cheap to build.** One small book screen that reads data the game already
  has (`season_manager.gd`), one beat a day, one ending. Nothing that could grow
  into a big system.
- **It grows with the cast.** Each new resident just adds a line or a page, so the
  village can go from 5 to 12 or 15 people without rewriting the spine.
- **It suits a first game.** It is quiet and warm, with no conflict to balance and
  no surprise that has to land perfectly.

Good parts of the others can be folded in later as side moments rather than spines:
the Hartleys' and Wrens' gift swap from A could be a small side story, and the new
postmark from C could appear on the very last letter in B.

**Next step after a pick:** write the 7 daily beats as short lines in the chosen
pitch, then open a gameplay issue to (1) change the season schedule as described
above and (2) add story parcels.
