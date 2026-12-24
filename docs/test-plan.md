# Postmark Valley: test plan

How to check that a build of the game works. You don't need to know any code.

| Test | When to run it | Time |
|---|---|---|
| [Smoke test](#smoke-test-about-10-minutes) | Every build, and before asking for a deploy | About 10 minutes |
| [Full checklist](#full-checklist-each-milestone) | At the end of each milestone | About an hour |

A **smoke test** is a quick check that nothing is badly broken. A **build** is
one particular copy of the game that you are testing. A **milestone** is one of
the big numbered stages of the roadmap (shown in each GitHub issue).

This plan describes the game as it is now. **When a feature is added or
changed, update this file in the same pull request.**

## Before you start

1. **Know what you are testing.** Run `git rev-parse --short HEAD` in the repo
   folder and write down the result (the "commit"). Also note whether you are
   testing the Windows, Linux or web build.
2. **Get Godot and the build.** The README's "Build it yourself" section
   explains how.
3. **Back up your save if you care about it.** The automated test **writes over
   your save file**, and so does playing. The save is here:

   | System | Folder |
   |---|---|
   | Windows | `%APPDATA%\Godot\app_userdata\Postmark Valley\` |
   | Linux | `~/.local/share/godot/app_userdata/Postmark Valley/` |
   | macOS | `~/Library/Application Support/Godot/app_userdata/Postmark Valley/` |
   | Web | Inside the browser. Clearing the site's data deletes it |

   The saves are `savegame_slot1.json`, `savegame_slot2.json` and
   `savegame_slot3.json`; the old `savegame.json` is migrated into slot 1 on
   first open and kept. Settings are in `settings.json`. Each slot can also
   have a `.bak` backup and a `.tmp` pending write (see
   [save-recovery.md](save-recovery.md)).
4. **For a clean start**, move the save files (`savegame_slot*.json`, any
   `.bak`/`.tmp` files, and the old `savegame.json`) somewhere else (do this
   after the automated test). In a browser, use a private window.

## Controls

| Key | Does |
|---|---|
| W / S or ↑ / ↓ | Pedal / reverse |
| A / D or ← / → | Steer |
| Space | Brake |
| E or Enter | Pick up, deliver, chat, finish the round |
| B | Bell |
| R | Back to the post office |
| Esc or P | Pause |
| M | Mute |
| F5 / F9 | Quick save / quick load |

## Smoke test (about 10 minutes)

If any step fails, the build fails. Stop and [report it](#reporting-results).

### 1. Automated test (1 minute)

The "autotest" is the game playing itself and checking the results.

```powershell
.\build.ps1 test      # Windows
```

```sh
./build.sh test       # Linux / macOS
```

**Pass:** you see a line starting `AUTOTEST PASS`, and no `AUTOTEST FAIL`
lines. Look for the `AUTOTEST PASS` line itself; don't rely only on the
script's closing "Autotest passed." message.

### 2. Play Day 1 (6 minutes)

Do the clean start from "Before you start" first.

| # | Do this | You should see |
|---|---|---|
| S1 | Start the game | A "Postmark Valley" title card with **Start new game**. No **Continue** button. Music plays (in a browser, only after your first click or key press) |
| S2 | Click **Start new game** | Top left: Day 1, a time just after 08:00, Spring, Delivered 0/3, Trust 0. Top middle: an arrow and "Pick up 3 parcels at the post office". Top toast names Mabel by the green. Bottom left: the Day 1 tutorial hint. No sorting panel yet (sorting starts on Day 3) |
| S3 | Ride around: W, A, D, then Space, then S | The bike speeds up to about 50 km/h, turns and leans, brakes to a stop, and reverses slowly. The camera stays behind you |
| S4 | Ride to the post office door and press E | The prompt "E — Pick up today's parcels", then parcels appear in the basket |
| S5 | Follow the arrow to the nearest house and press E | "Delivered to ..." and Delivered 1/3. Mabel's garden gate (east of the village green) is now open |
| S6 | Deliver the other two (Day 1 is Rose, Brook and Hilltop Cottages) | Delivered 3/3, and the arrow points back to the post office |
| S7 | Ride to the post office and press E | A "Round Complete" card with 3 parcels, round time, trust and tomorrow's houses |
| S8 | Click **Start next day** | Day 2, the clock back at 08:00, 0/3 delivered, the bike at the post office. Trust is still 3 |

### 3. Menus, saving and sound (2 minutes)

| # | Do this | You should see |
|---|---|---|
| S9 | Press B next to a villager | A bell sound and "... waves at you." |
| S10 | Press E next to a villager, then E again | A speech box opens, then closes. You can't ride while it is open |
| S11 | Press Esc, then click **Resume** | The pause card opens and closes. The bike doesn't move while paused |
| S12 | Press M twice | "Sound off", then "Sound on" |
| S13 | Press F5, close the game, open it again, click **Continue** | "Welcome back — day 2, Spring." and the bike where you saved |

### Extra minute for the web build

Build it and serve it on your own computer:

```powershell
.\build.ps1 web
python -m http.server -d builds/web 8000
```

(Linux / macOS: `./build.sh web`, then `python3 -m http.server -d builds/web 8000`.)

Open <http://localhost:8000> in a desktop browser and run S1–S8. Check that F5
saves the game and does **not** reload the page. Reload the page yourself and
check that **Continue** is offered.

## Full checklist (each milestone)

Run the smoke test first, then everything below. The pause menu has two test
shortcuts that save a lot of waiting: **Change season (test)** and **Advance
time 2 hours**.

### A. Builds

- [ ] `.\build.ps1` (or `./build.sh`) finishes and makes
      `builds/windows/postmark-valley.exe` and
      `builds/linux/postmark-valley.x86_64`
- [ ] The Windows `.exe`, copied alone into an empty folder, starts and plays
- [ ] The Linux build starts and plays (if you have Linux to hand)
- [ ] The web build passes the web check above

If you can't test a platform, write "not tested", not "pass".

### B. Title screen and menus

- [ ] With no save: only **Start new game** is shown
- [ ] With a save: **Continue** is shown too
- [ ] **Continue** restores the day, time, season, parcels, trust, gate and
      bike position
- [ ] **Start new game** starts at Day 1, Spring, Trust 0, gate closed
- [ ] Pause menu **Quit to title** returns to the title card

Good to know: pressing E or Enter on the title screen starts playing **without
loading your save**. Use the **Continue** button to resume a saved game.

### C. Riding

- [ ] Riding into buildings, lamps, benches, villagers and hedges stops you;
      you don't pass through
- [ ] While pressed against a wall, pedalling and steering gets you off it
- [ ] The camera doesn't go through walls when you back up to a building
- [ ] You can ride up the hill to the summit bench and back down, without
      falling through
- [ ] In Summer, you can ride over Brook Bridge to the picnic spot and back
- [ ] R puts you back at the post office from anywhere
- [ ] The hedge around the village keeps you in

### D. Delivery rounds

Play at least four days in a row. The houses are always these:

| Day | Season | Houses |
|---|---|---|
| 1 | Spring | Rose, Brook, Hilltop |
| 2 | Spring | Hilltop, Orchard, Pond |
| 3 | Spring | Pond, Rose, Brook |
| 4 | Summer | Brook, Hilltop, Orchard |

- [ ] Each day's houses match the table and the summary's "Tomorrow" line
- [ ] Only houses still waiting show a floating parcel marker
- [ ] You can't deliver before picking up, or twice to the same house
- [ ] The arrow and distance point at a sensible next stop
- [ ] Trust goes up by 1 for each delivery and carries over between days
- [ ] The garden gate is closed before your first delivery ever, then stays open
- [ ] The season changes on Day 4 (and again on Days 7 and 10)

### E. Villagers

- [ ] Mabel (village green), Old Tom (by the farm) and Priya (outside the shop)
      can all be chatted to
- [ ] Pressing E again on later chats shows different lines
- [ ] After the gate opens, each villager's lines eventually mention it
- [ ] Villagers turn to look at you; Old Tom and Priya stroll a little

### F. Seasons

Use **Change season (test)** to go Spring → Summer → Autumn → Winter.

| Season | Check |
|---|---|
| Spring | [ ] Water covers the riverside path west of Rose Cottage and you can't ride through it<br>[ ] You can still get onto Brook Bridge from the village side<br>[ ] You can't ride onto Mill Pond<br>[ ] Falling petals |
| Summer | [ ] Riverside path is open<br>[ ] Green trees, flowers showing<br>[ ] You can't ride onto Mill Pond |
| Autumn | [ ] Orange trees and falling leaves<br>[ ] Riverside path is open |
| Winter | [ ] Snow on roofs and ground, snowfall, no flowers or grass tufts<br>[ ] You can ride across the frozen Mill Pond<br>[ ] The bike is about half speed (about 25 km/h) on the hill |

The bridge check in Spring matters: from reading the code, the invisible flood
wall may block the bridge's village end. This has not been confirmed by
playing. If you can't get on, report it.

In Winter the river looks icy but you still can't ride on it. That is expected.

### G. Day and night

One real minute is one game hour.

- [ ] Start at 08:00 and press **Advance time 2 hours** five times: it is about
      18:00, the sky is darker, lamps and windows glow and the headlamp is on
- [ ] Press it once more with the round unfinished, then **Resume**: "Evening is
      drawing in" appears
- [ ] Fireflies appear after dark (not in Winter)
- [ ] You can still finish the round late at night; a day never "fails"

Known quirk: advancing past midnight adds 1 to the day number without giving
new parcels.

### H. Pause menu

- [ ] **Resume** closes the menu
- [ ] **Save game** says "Game saved."
- [ ] **Load game** returns you to the last save and says "Game loaded."
- [ ] **Restart today** resets today's parcels, puts you at the post office at
      08:00 (trust you already earned stays)
- [ ] **Change season (test)** and **Advance time 2 hours** work
- [ ] The **Volume** slider changes loudness and **Mute** silences everything
- [ ] Volume and mute are remembered after closing and reopening

### I. Saving and loading

- [ ] F5 saves and F9 loads, restoring your position and progress
- [ ] With no save file, F9 says "No save file yet." and nothing breaks
- [ ] The game saves by itself at the round summary and when the next day
      starts (close the game at each point and use **Continue**)
- [ ] Damaged save: close the game, replace the contents of `savegame.json` with
      the word `broken`, open it and click **Continue**. A new Day 1 starts and
      nothing crashes. Restore your backup afterwards

### J. Sound, screen and stability

- [ ] You hear music, bell, pickup, delivery, round-complete, gate and button
      sounds
- [ ] Resize the window and make it full screen: text and cards stay readable
      and on screen
- [ ] Switch to another program and back: the game still works
- [ ] 15 minutes of play with no crash, freeze or steadily worsening stutter

### K. Live website (only after a deploy)

Deploying is a separate, deliberate step (see [AGENTS.md](../AGENTS.md)). Never
deploy just to test. After a deploy that Humza asked for:

- [ ] The Deploy run on GitHub is green
- [ ] <https://postmark.humza.website> loads and you can do S1–S8

## Milestone sign-off

At the end of a milestone, run the **whole** checklist: a change in one place
can break another. Pay extra attention as shown, and add new checks here for
whatever the milestone added.

| Milestone | Pay extra attention to |
|---|---|
| 1. Core feel & controls | C |
| 2. Build pipeline & CI | Automated test, A, K |
| 3. Core loop & systems | D, I |
| 4. Content & story | D, E, F |
| 5. Art, animation & world polish | C, F, G |
| 6. Audio & music | H, J |
| 7. UI/UX, settings & accessibility | B, H |
| 8. Performance & platforms | A, J |
| 9. Steam integration | A, I |
| 10. Store page & marketing | A, K |
| 11. QA & playtesting | Everything |
| 12. Release & post-launch | Everything, on every platform being released |

## What the autotest does and doesn't cover

It covers the basics of one round: starting, pickup, three deliveries, the
summary and next day, the gate, chat, pause, respawn, save and load, some
season effects, and riding (speed, steering, camera, hill, bridge in Summer,
hitting the post office).

It does **not** check what you see or hear, clicking the menu buttons,
**Continue**, **Restart today**, volume and mute, the bell, speed of the
computer, the built Windows/Linux/web files, or the bridge in Spring. That is
why the manual tests above exist.

## Reporting results

Copy this into a comment on the relevant GitHub issue:

```text
Test: smoke / full
Commit:
Build: Windows / Linux / web
Computer and browser:
Date and tester:
Result: PASS / FAIL
Failed checks (number or section):
Not tested:
Notes:
```

For each bug, open a GitHub issue with: the steps to make it happen, what you
expected, what happened, the commit and build, and a screenshot if it helps.
