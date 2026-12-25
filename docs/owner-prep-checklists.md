# Owner prep checklists (`agent:humza`)

This page collects owner-only checklists for the open `agent:humza` issues that do **not** yet have a dedicated prep doc. It does **not** authorise spending, Steam submissions, legal sign-off, or closing any issue — every box stays unticked until Humza completes it.

> **Deferred Steam note (`MUD-4` / `PRJ-236`):** Do not pay the \$100 Steam Direct fee or open Steamworks until after the first content loop and internal playtesting are signed off.

## Index of all 15 `agent:humza` issues

| Issue | Topic | Prep doc |
| --- | --- | --- |
| `#84` | Windows build check (clean folder) | Below |
| `#89` | Friends playtest round 1 | [`docs/playtest-form.md`](playtest-form.md) |
| `#90` | Decide when to pay \$100 Steam Direct fee | [`docs/steam-cozy-game-decision-aid.md`](steam-cozy-game-decision-aid.md) |
| `#91` | Steamworks partner signup, tax & bank details | Below |
| `#92` | Create the app and share the App ID | Below |
| `#98` | Enable Steam Auto-Cloud | [`docs/steam-cloud.md`](steam-cloud.md) |
| `#108` | Submit Steam Deck compatibility review | Below |
| `#110` | Final name and trademark check | [`docs/name-clash-research.md`](name-clash-research.md) |
| `#119` | Build & publish Coming Soon store page | [`docs/store-copy.md`](store-copy.md), [`docs/release-checklist.md`](release-checklist.md) |
| `#135` | Full playthrough timing run | Below (plus [`docs/pacing.md`](pacing.md)) |
| `#140` | Controller-only playthrough of Day 1–2 | Below |
| `#145` | Content survey & age rating questionnaire | [`docs/steam-content-survey.md`](steam-content-survey.md) |
| `#146` | EULA and legal sign-off | Below (plus [`docs/privacy-policy.md`](privacy-policy.md)) |
| `#149` | Submit build for Steam review | [`docs/release-candidate.md`](release-candidate.md), [`docs/release-checklist.md`](release-checklist.md) |
| `#155` | UK tax and business setup for Steam income | Below |

---

## `#84` — Windows build check on a clean folder

- [ ] Download the latest CI Windows build zip (from Actions → CI → `Windows and Linux builds`).
- [ ] Extract to a fresh folder with **no** Godot editor files nearby.
- [ ] Launch the executable; confirm title screen, audio, and no missing-asset or SmartScreen crash.
- [ ] Play 15 minutes (pick up parcels, deliver at least 2–3, save, quit, relaunch and load the slot).
- [ ] Record the commit SHA, Windows version, and either "works" or any bugs found on `#84`.

## `#91` — Steamworks partner signup, tax interview and bank details

*(Only after `#90` approves paying the \$100 Steam Direct fee.)*

- [ ] Enable 2FA (Steam Guard Mobile Authenticator) on the partner account.
- [ ] Complete identity verification with legal name/entity details matching bank & tax records.
- [ ] Complete the US W-8BEN / W-8BEN-E tax interview (UK–US treaty rate where applicable; ask an accountant if unsure).
- [ ] Enter bank details for payouts (keep all account numbers out of GitHub/docs).
- [ ] Wait for Valve partner verification approval before expecting the store page to unlock.

## `#92` — Create the app and share the App ID

*(Depends on `#91`.)*

- [ ] Pay the \$100 Steam Direct fee and create the new app entry for Postmark Valley.
- [ ] Record **only** the public numeric `App ID` on `#92` (never API keys or publisher tokens).
- [ ] Create Windows and Linux depots (match `docs/steam-branches.md` and `docs/steam-cloud.md`).
- [ ] Confirm `STEAM_APP_ID` / depot IDs so an agent can wire build scripts without guessing.

## `#108` — Submit Steam Deck compatibility review

*(Only after `#92` and Linux/Proton build check.)*

- [ ] Verify the game launches cleanly on Steam Deck (native Linux or Proton) at `1280×800` / `1280×720`.
- [ ] Confirm controller-only navigation from title → Day 1 → pause → save → quit.
- [ ] Check on-screen text legibility at Deck viewing distance (no tiny UI labels).
- [ ] Check default controller glyphs match the connected Deck controls.
- [ ] Submit the compatibility review checklist in Steamworks once the build is uploaded.

## `#135` — Full playthrough timing run

*(Use the built-in local timer documented in [`docs/pacing.md`](pacing.md).)*

- [ ] Start a fresh save slot (Day 1) in a debug build so **Playtest timing (local)** is visible on Pause.
- [ ] Play Days 1–7 through to the Sunday ending without skipping rounds.
- [ ] After each day (or at the ending), record the per-day elapsed minutes/seconds from **Playtest timing (local)**.
- [ ] Note any day that feels too short, too slow, or repetitive, and post the summary on `#135` and `#288`.

## `#140` — Controller-only playthrough of Day 1–2

- [ ] Unplug or ignore mouse and keyboard from launch onward.
- [ ] Navigate Title → New Game (slot select) → Day 1 pick-up → deliver all 3 stops → end-of-day summary → Day 2.
- [ ] Open Pause, Journal, and Settings with controller buttons; confirm focus never gets lost or trapped.
- [ ] Confirm steering, braking, bell, and interact prompt glyphs are accurate and comfortable.
- [ ] File any dead-ends or awkward bindings on `#140` (or separate bug issues).

## `#146` — EULA and legal sign-off

*(Checklist only — not legal advice. Review with a solicitor if needed.)*

- [ ] Decide whether to use Valve's standard Steam Subscriber Agreement alone or add a custom EULA in Steamworks.
- [ ] Confirm every asset, font, sound effect, and music track is original or properly licensed ([`docs/credits.md`](credits.md)).
- [ ] Verify [`docs/privacy-policy.md`](privacy-policy.md) matches what the shipped build actually collects (opt-in only; local saves).
- [ ] Verify the refund/support contact email Humza approves for public display (do not invent one).
- [ ] Record your explicit sign-off date on `#146` before submitting for Steam review (`#149`).

## `#155` — UK tax and business setup for Steam income

*(Questions to take to a UK accountant or HMRC guidance — not tax advice.)*

- [ ] Confirm whether income will be declared as a sole trader (Self Assessment) or through a limited company.
- [ ] Check the UK trading allowance threshold (£1,000 gross/year) and Self Assessment registration deadline.
- [ ] Ask how to record USD Steam payouts, FX conversion, platform fee, and VAT/reverse-charge treatment (if VAT-registered or approaching threshold).
- [ ] Check whether the \$100 Steam Direct fee and software/hardware costs are deductible expenses.
- [ ] Record your chosen setup/next review date on `#155` (never commit personal tax/bank details to git).
