# Bike feel regression checks (MUD-166)

Run `./build.sh test` (or `./build.ps1 test` on Windows). The game autotest now runs four bike feel checks after the existing delivery round and riding smoke checks. Look for `AUTOTEST OK: bike regression` and the final `AUTOTEST PASS`. An out-of-range result prints the measured value or the problem with the run and exits unsuccessfully.

The autotest exercises saving as well. On a machine with a personal save, run the test with isolated app data. For example, from PowerShell:

```powershell
pwsh -NoProfile -Command '$env:APPDATA = Join-Path ([IO.Path]::GetTempPath()) ("postmark-autotest-" + [guid]::NewGuid()); New-Item -ItemType Directory -Path $env:APPDATA | Out-Null; .\build.ps1 test'
```

## Measured baseline and proposed review ranges

Godot 4.7.2 Standard, headless on Windows, 60 physics ticks per second, summer. These are proposed regression ranges for the current tuning, not new handling settings.

| Check | Current result | Proposed passing range |
|---|---:|---|
| From rest to 12.6 m/s on grass | 1.583 s | 1.35–1.85 s |
| Stop from approximately 12.6 m/s | 5.625 m (0.900 s from 12.667 m/s) | 4.5–6.7 m |
| Full right turn at a controlled pace | 4.934 m radius, 0.226 m closure error, 13.778 m/s | 4.3–5.8 m radius, end within 0.55 m of the start, 13.4-14.1 m/s |
| Four seconds up the south hill | 4.619 m ground-contact rise, 45.312 m forward, minimum Y −0.001 m | 3.9–5.2 m rise, 27–48 m forward, minimum Y at least −0.25 m |

The harness sends normal pedal, brake, and steering actions to the real bike, then reads its movement after each physics tick. It does not calculate a second bike controller. The grass lane at (47, 0, 57) stays clear of buildings and trees. The hill starts at the real south approach (−18, 0, −16). The 12.6 m/s mark is fixed at 90% of the current reviewed 14 m/s cap, so lowering the cap cannot quietly move the test's starting point.

The turning test uses normal pedal input to hold roughly 14 m/s, keeping the steering measurement comparable when speed or downhill tuning changes. The turn radius is the distance the bike actually travels divided by its measured change in heading over one right-hand revolution. The closure check makes sure it also comes back to where it started. The hill check only credits height reached with the wheels on the ground. The ranges give room for small physics differences but flag meaningful changes in the village. If handling is deliberately retuned, review the new feel and measure again before changing the agreed ranges.
