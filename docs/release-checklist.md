# Release checklist — release candidate to day after launch

Draft plan; Steam steps only happen once Humza authorises the page/fee.
Nothing here authorises spending, posting or deploying by itself.

## Release candidate (T-14 to T-7 days)
- [ ] Follow `docs/release-candidate.md` for the `v1.0.0-rc` tag, the manual Release candidate workflow, smoke checks, freeze rules, and the go/no-go gate
- [ ] Feature freeze; only bug fixes merge, each with autotest green
- [ ] `./build.sh test` PASS on a fresh clone; note the check count
- [ ] Human playtest: full week, save/quit/reload, ending, free roam (MUD-2)
- [ ] Accessibility settings wired (#263–#266) and sanity-checked
- [ ] Names/roster approved (MUD-201), story spine locked (MUD-199),
      placeholder flags removed from data
- [ ] Store copy honesty checklist (`docs/store-copy.md`) re-verified
- [ ] Privacy policy signed off (#133) and matches shipped build (#132)
- [ ] Version number set; changelog drafted from merged PRs
- [ ] That commit tagged `v…` and the Windows and Linux zips attached to a draft GitHub Release (`docs/release-archive.md`)
- [ ] Exports built: Windows, Linux, web; each smoke-tested title → Day 1
- [ ] Save compatibility: old saves load or migrate cleanly

## Store page (T-7 to T-1)
- [ ] Capsule art, screenshots (real gameplay), trailer (#116) uploaded
- [ ] Tags (#112) final check against shipped build
- [ ] Achievements (#94) configured and tested with a test account
- [ ] Price decided by Humza; regional pricing reviewed
- [ ] Curator keys sent via Curator Connect (#127), embargo agreed
- [ ] Launch devlog drafted (#122), social cutdowns ready (#123)
- [ ] Support route decided (where bug reports go) and written down

## Launch day (see docs/launch-day.md)
- [ ] Final build uploaded and set live by Humza
- [ ] Store page checked logged-out; purchase/download tested
- [ ] Announcement posted (Humza), devlog published
- [ ] Watch: reviews, crash/bug reports, wishlist/sales dashboard (`docs/post-launch-monitoring.md` for the read-only digest)

## Day after
- [ ] Triage every bug report; hotfix only for game-breaking issues
- [ ] Thank-you post with first-day numbers if Humza wants them shared
- [ ] Known-issues list published if needed; patch 1.1 list started
      (`docs/post-launch.md`)
- [ ] Retrospective notes while it's fresh: what surprised us
