# Privacy: analytics & crash reporting (#134)

⚠️ **Decision needed**: #132 (Humza: analytics yes or no) and #133
(privacy policy draft) are not done. Until both are, the game collects
and sends **nothing**: the opt-in machinery exists, defaults to off,
queues locally only if a player explicitly consents, and has no
endpoint configured, so nothing can leave the machine.

## If Humza says yes
Consent screen text (Settings → Privacy, exact wording in
`scripts/analytics_opt_in.gd`):

- **Collected**: game version, OS name, session length (minutes),
  days played, parcels delivered, crash log tail (on crash only).
- **Never collected**: name or account, email, IP-based location,
  save contents, anything typed, other apps or files.
- Off by default; turning it off deletes anything queued locally.
- The privacy policy (#133) must list the same table before any
  endpoint is configured in `AnalyticsOptIn.ENDPOINT`.
