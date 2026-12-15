# Crash reporting options (research only)

Written 15 December 2026. Nothing here was signed up for, installed, or
paid for. The game on `main` still collects nothing: see
[the privacy policy draft](privacy-policy.md). Turning any of this on is
Humza's decision in GitHub issue **#132**. If he says yes, that policy has
to be updated, and the game has to ask first (opt-in, off by default),
before a single report is sent.

This note compares free options only. Prices below are the published
free-tier limits, so a later paid upgrade is visible. No paid plan is
recommended.

## What we have today

Players can already tell us about a crash by hand: the bug report template
asks for steps, expected, actual, build version, and logs. Godot writes a
log on the player's own machine. Nothing is sent to us unless they paste it.

That is the privacy-friendly baseline. Automatic reporting is only worth
adding if #132 says the lost reports (people who never file an issue) matter
more than "the game never phones home."

## Comparison

Figures checked on 15 December 2026.

| | Sentry Developer (hosted) | GlitchTip Hobby (hosted) | GlitchTip on a machine we already have | Sentry self-hosted | "On Cloudflare" |
|---|---|---|---|---|---|
| Cost to start | $0 | $0 | $0 if the machine and Postgres are already there | $0 software, a large machine | No free fit (see below) |
| What you get | 5,000 errors / month, 1 user, 30-day lookback. Extra events are not billed on the free plan; they are dropped. | 1,000 events / month, 30-day retention. The free plan has no uptime promise. | No monthly event cap from a vendor. Disk and care are ours. | Same product as hosted Sentry, community-supported, no SLA. | — |
| Godot | Official addon, current stable **2.6.0**. Captures native crashes and GDScript errors on Windows, Linux, and web. | Speaks the Sentry protocol, so the same addon can point at a GlitchTip DSN. Native minidump symbolication is not the same as Sentry's. | Same addon, our DSN. | Same addon. | The addon has nowhere free to send a crash on Workers. |
| Privacy | Reports go to Sentry (a US company). Session replay and tracing exist; we would leave them off. | Hosted plans include an EU instance (data in Germany). Their terms say they don't sell customer data. Events on the free plan are still on their servers. | Stays on hardware we control. | Stays on hardware we control, if we can run it. | — |
| Care | An account and a DSN. No server. | An account and a DSN. No server. | Upgrades, Postgres backups, and a public HTTPS address. | Their install asks for 4 CPU cores, 16 GB RAM plus 16 GB swap, and 20 GB disk. A poor fit for a solo project. | — |

Sources:

- Sentry pricing: https://sentry.io/pricing/ (Developer plan: 5,000 errors, 1 user, no overage on the free plan)
- Sentry for Godot: https://docs.sentry.io/platforms/godot/ (addon 2.6.0, updated 3 December 2026)
- GlitchTip pricing: https://glitchtip.com/pricing/ (Hobby: 1,000 events/month, 30 days; EU hosting called out for all plans)
- GlitchTip terms: https://glitchtip.com/legal/tos/ (free plan is as-is; updated 20 October 2026)
- Self-hosted Sentry hardware: the comparison above uses the figures published with self-hosted 26.10.0 (16 October 2026): 4 cores, 16 GB RAM, 16 GB swap, 20 GB disk
- GlitchTip self-host size: about 512 MB RAM plus PostgreSQL 14, from GlitchTip's install notes as summarised against that same 26.10.0 release

"Events" and "errors" are not identical meters. GlitchTip counts an error
and a performance transaction as one event each. Sending only crash events,
with tracing off, is what keeps a small game inside 1,000.

## Why not Cloudflare

The web demo already runs on a Cloudflare Worker. That Worker cannot host
GlitchTip or Sentry. Both want a long-running app and PostgreSQL. Workers
are short requests, and Cloudflare's free database (D1) is not Postgres.
There is no free always-on virtual machine in this account to put them on.
Pointing the game at a crash service hosted on Cloudflare would be a new
paid service, which this note does not choose.

## Recommendation

**Do not enable crash reporting until #132 is a yes.**

If it is a yes, use **GlitchTip's free Hobby plan on the EU instance**, with
the official Godot Sentry addon pointed at that DSN:

- Opt-in, off by default, matching the privacy policy.
- No session replay, no performance tracing, no log-of-everything. Crashes
  only. That is what fits in 1,000 events a month and collects the least.
- EU hosting is the more privacy-friendly of the two $0 hosted options.
- The same addon can move to a self-hosted GlitchTip later, without a
  rewrite, if Humza already has a machine he wants to use. Do not rent one
  for this.
- Sentry's Developer plan is the fallback if the GlitchTip UI gets in the
  way: more errors included (5,000), still $0, still one user, but the
  reports sit with Sentry in the US. Still opt-in, still crashes only.

Self-hosting full Sentry is not recommended. The machine it wants is larger
than this project has a reason to run.

No DSN, addon, or account belongs in the repo until #132 and a privacy-policy
update. The DSN is a secret and would live in GitHub or Cloudflare's secret
store, not in a commit.
