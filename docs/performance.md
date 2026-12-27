# Performance baseline and budget

The benchmark runs the real game with the HUD, lighting, scenery, and seasonal effects. It visits the same three views in spring, summer, autumn, and winter. It does not change the game or its save file.

## Run it yourself

Use the Godot **4.7.2 Standard** executable on a machine with a real desktop display. From the repository root:

```sh
# First run on a fresh checkout: import the game's assets.
godot --headless --path . --import
# The timed run needs a visible window. Do not add --headless here.
godot --path . --audio-driver Dummy --rendering-method gl_compatibility --resolution 1280x720 res://tools/performance_benchmark.tscn -- --benchmark
```

On Windows, replace the leading `godot` with `& $env:GODOT` in PowerShell if the executable is not on your PATH. Set `$env:GODOT` to the full path to the **console** executable. No export templates are needed.

Keep the window visible and don't play or resize it during the run. Close other demanding apps where practical. The benchmark fixes game time at noon, parks the bike, and keeps the normal game updates running. It uses three fixed camera positions: the post office, the cottage lane, and the riverside path. It warms each view for 1.5 seconds and measures for 3 seconds, so a full run takes about a minute plus startup. VSync and the engine frame cap are off. Read the `BENCHMARK META` line to check which GPU and renderer actually ran,
and both the actual client window size (`window_size`) and the logical
viewport rectangle (`viewport_rect_size`). These can differ with project
stretch settings; neither alone proves internal 3D render resolution.
Look for `BENCHMARK DONE (12 views)` before comparing results. Save the `BENCHMARK CSV` lines if you want to compare runs.

To measure a graphics preset instead of the default Medium, append
`--quality=Low` (or `High`) after `--benchmark`; the `BENCHMARK META`
line records the preset and its shadow/MSAA/render-scale/particle
settings, and the player's saved quality choice is left untouched.
See [quality-presets.md](quality-presets.md).

- **FPS** is completed frames divided by elapsed real time. **Mean frame time** is the average interval between completed frames, not GPU time in isolation.
- **P95 frame time** is the time that 95% of frames took no longer than. It helps spot slow frames hidden by a good average.
- **Draw calls** are the engine's average draw calls per frame for each view.
- **Static memory** is peak Godot-tracked static allocation in the sample, not whole-process RAM. **Video memory** is peak engine-reported video allocation, not total system GPU memory. Unsupported counters show `n/a`, not zero.

## Performance budget

| Target hardware | Test settings | Frame budget |
|---|---|---|
| Mid-range desktop PC | 1920×1080, default graphics, visible window | 60 FPS; 16.67 ms per frame at P95 as the smoothness target |
| Steam Deck | 1280×800, default graphics, on-device | 30 FPS floor (33.33 ms at P95); 60 FPS stretch (16.67 ms at P95) |

These are targets, not claims about hardware we haven't tested. Validate them on a release build on each target device. The benchmark is a repeating scene check; add a handheld playthrough to catch loading, riding, battery-mode, and thermal issues that a parked bike won't expose.

For same-machine code review, investigate repeatable increases of more than 10% in each view's draw calls or tracked memory, or repeatable P95 regressions greater than 10%. Re-run both versions with the same executable and settings before treating a difference as a regression. These review thresholds don't replace the frame budgets above.

## Measured baseline


December 13, 2026. One complete windowed run on the game scene from commit `6eab40c`, using Windows 11 Home (build 26300), a Ryzen 7 5800H, 13.86 GiB of visible system RAM, and the RTX 3070 Laptop GPU. Godot 4.7.2 Standard, Compatibility renderer (OpenGL 3.3, NVIDIA 616.56), 1280×720, default project graphics, VSync off, no FPS cap. Desktop background load and laptop power mode were not controlled.

| Season | Spot | Frames | FPS | Mean frame (ms) | P95 frame (ms) | Draw calls/frame | Peak static (MiB) | Peak video (MiB) |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Spring | Post office | 194 | 64.46 | 15.51 | 18.65 | 2045.0 | 66.66 | 63.30 |
| Spring | Cottage lane | 241 | 80.07 | 12.49 | 15.30 | 974.0 | 66.77 | 63.30 |
| Spring | Riverside path | 222 | 73.70 | 13.57 | 16.60 | 1635.9 | 66.80 | 63.30 |
| Summer | Post office | 191 | 63.50 | 15.75 | 19.91 | 2041.8 | 66.81 | 63.30 |
| Summer | Cottage lane | 212 | 70.58 | 14.17 | 17.22 | 973.0 | 66.81 | 63.30 |
| Summer | Riverside path | 163 | 54.09 | 18.49 | 23.16 | 1633.9 | 66.81 | 63.30 |
| Autumn | Post office | 154 | 51.17 | 19.54 | 24.05 | 2042.8 | 66.82 | 63.30 |
| Autumn | Cottage lane | 214 | 70.99 | 14.09 | 16.55 | 973.0 | 66.82 | 63.30 |
| Autumn | Riverside path | 160 | 53.24 | 18.78 | 22.04 | 1635.2 | 66.82 | 63.30 |
| Winter | Post office | 164 | 54.63 | 18.30 | 21.15 | 1867.4 | 66.91 | 63.30 |
| Winter | Cottage lane | 213 | 70.76 | 14.13 | 16.04 | 891.0 | 66.90 | 63.30 |
| Winter | Riverside path | 181 | 60.04 | 16.66 | 20.26 | 1493.9 | 66.90 | 63.30 |

This run ranged from 51.17 to 80.07 FPS across the twelve views, with P95 frame times from 15.30 to 24.05 ms. The post office had the highest draw call count in every season, and its autumn view had the lowest FPS and slowest P95 in this run. That makes it the first scene to investigate, not proof that draw calls are the bottleneck.

No mid-range desktop at 1080p or Steam Deck was measured. This is a development baseline, not an on-device performance guarantee.

## Proposed PC requirements (#81)

These are evidence placeholders for review, **not Steam store requirements**. Confidence
describes the measurement behind each row, not confidence that the machine meets
the intended performance target. Leave the store fields unset until the missing
release-build runs are recorded.

| Candidate tier | CPU | GPU | RAM | OS | Resolution and quality | Measured evidence | Confidence and gap |
|---|---|---|---|---|---|---|---|
| Minimum | Undetermined | Undetermined | Undetermined | Undetermined | 1280×720, Low target | No lower-end PC or integrated-GPU release-build result | None. Measure a lower-end PC across all 12 benchmark views, record worst-view P95 frame time, then ride briefly on that build. |
| Recommended | Undetermined | Undetermined | Undetermined | Undetermined | 1920×1080, default graphics target | No representative mid PC release-build result at 1080p | None. Measure a representative PC across all 12 views, record worst-view P95 frame time, then ride briefly on that build. |
| Measured reference only | Ryzen 7 5800H | RTX 3070 Laptop GPU | 13.86 GiB visible | Windows 11 Home, build 26300 | 1280×720, default project graphics | One windowed development run at `6eab40c`: 51.17–80.07 FPS and 15.30–24.05 ms P95 across 12 views | High confidence in the recorded configuration and result; no evidence that it is a minimum or a 1080p recommendation. No release-build ride was recorded. |

The reference run predates later rendering changes and does not isolate Low
quality. Its tracked static and video memory counters do not establish whole
process RAM or required VRAM. For each candidate tier, record the exact release
build revision, CPU, GPU, installed RAM, OS, renderer, resolution, quality,
worst-view P95, and short-ride result before replacing “Undetermined” with a
store-facing requirement. The Low/Medium/High presets from PR #189 (#59)
were restored in #330 (`scripts/quality_presets.gd`,
`docs/quality-presets.md`, benchmark `--quality=Low`), so that run can
now measure the intended Low configuration. Its integrated graphics
60 FPS target was not verified by the reference run and is still not
claimed without physical-hardware measurements.

### Current development reference (December 24, 2026)

Main revision `b226206`, same Ryzen 7 5800H / RTX 3070 Laptop Windows PC,
Godot 4.7.2 Standard / Compatibility / OpenGL 3.3 NVIDIA 616.56. One complete
windowed benchmark in a disposable profile, default project settings,
VSync and FPS cap off, 1.5-second warmup and 3-second sample for every view.
The launch requested a 1920×1080 window, but the then-existing metadata
reported `resolution=(1280.0, 720.0)` (the logical viewport). It did not log
the actual window size or internal render resolution. This is therefore a
**1280×720 logical-viewport development reference, not proof of 1080p
performance**, and not an exported release benchmark.

| Season | View | FPS | P95 frame (ms) |
|---|---|---:|---:|
| Spring | Post office | 128.98 | 10.85 |
| Spring | Cottage lane | 141.24 | 8.82 |
| Spring | Riverside path | 129.28 | 10.44 |
| Summer | Post office | 136.88 | 9.28 |
| Summer | Cottage lane | 139.23 | 9.62 |
| Summer | Riverside path | 141.06 | 8.46 |
| Autumn | Post office | 130.22 | 10.02 |
| Autumn | Cottage lane | 150.78 | 7.95 |
| Autumn | Riverside path | 115.88 | 13.19 |
| Winter | Post office | 105.47 | 18.38 |
| Winter | Cottage lane | 111.65 | 13.46 |
| Winter | Riverside path | 119.14 | 11.07 |

All 12 views completed; worst P95 18.38 ms (winter post office), peak
engine-tracked static memory 108.77 MiB and video memory 75.71 MiB.
The benchmark doesn't measure a human ride, low-end hardware, or the
release export. The store minimum and recommended tiers remain
undetermined. Future benchmark output records both window and logical
viewport sizes to prevent mistaking a requested resolution for observed
rendering conditions.

### Observed 1920×1080 window and release-export check (December 25, 2026)

Main revision `f59cdd6`, same Windows 11 / Ryzen 7 5800H / RTX 3070 Laptop
GPU PC, Godot 4.7.2 Standard / Compatibility / OpenGL 3.3 NVIDIA 616.56.
With `--resolution 1920x1080`, the updated metadata reported
`window_size=(1920, 1080)` and `viewport_rect_size=(1280.0, 720.0)`. The
project's `canvas_items`/`expand` stretch keeps the logical viewport at
1280×720 while the operating-system window is 1920×1080. These are
uncontrolled runs: desktop background load, laptop power mode and thermal
state were not controlled.

| Season | View | Development FPS | Development P95 (ms) |
|---|---|---:|---:|
| Spring | Post office | 110.28 | 12.26 |
| Spring | Cottage lane | 101.68 | 13.43 |
| Spring | Riverside path | 83.89 | 18.56 |
| Summer | Post office | 111.15 | 14.09 |
| Summer | Cottage lane | 73.33 | 19.73 |
| Summer | Riverside path | 76.13 | 20.68 |
| Autumn | Post office | 69.11 | 22.13 |
| Autumn | Cottage lane | 90.79 | 15.71 |
| Autumn | Riverside path | 86.82 | 16.62 |
| Winter | Post office | 99.74 | 12.84 |
| Winter | Cottage lane | 87.37 | 19.95 |
| Winter | Riverside path | 87.90 | 24.65 |

All 12 development views completed: lowest FPS 69.11 (Autumn post office),
worst P95 24.65 ms (Winter riverside path), peak static memory 108.84 MiB
and peak video memory 75.72 MiB. This was the editor executable using the
benchmark scene directly, not a release export.

Two runs of a Windows Desktop release export from the same revision also
completed all 12 views with the same reported window and logical viewport.
Release templates reject editor `--scene` path overrides, so the export used
a temporary local `run/main_scene` pointing at the benchmark scene; the
working tree was restored afterwards and no committed setting changed.

| Release-export run | FPS range | Worst P95 (ms) | Peak video (MiB) |
|---|---:|---:|---:|
| 1 | 48.63–124.38 | 30.24 (Spring post office) | 81.82 |
| 2 | 37.29–65.47 | 36.44 (Summer post office) | 73.69 |

Release exports reported peak static memory as `n/a`. The wide difference
between the two runs shows the uncontrolled machine state; it is not stable
release evidence, a lower-end PC result, or proof of a recommended tier.
Neither release run included a short manual ride. The store minimum and
recommended rows remain **Undetermined**.

## Startup: village construction (#79)

The village now shares primitive mesh resources with identical dimensions.
Each visible instance keeps its own transform and material, and collision
geometry is built as before. Procedural layout and seasonal behaviour are
unchanged.

Use Godot 4.7.2 and a disposable profile. Run the asset import before collecting
samples; it is intentionally excluded. Run the same commands for both revisions
(with the startup probe applied to the baseline) on the same machine:

```sh
profile=$(mktemp -d)
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
godot --headless --import
for run in {1..12}; do
  godot --headless -- --startup-benchmark | grep '^STARTUP '
done
```

Each sample launches a fresh process. The probe reports time spent in
`VillageBuilder.build` and the Godot tick when the title UI and game setup are
ready. On the Linux cloud runner (12 samples per revision, assets already
imported, headless):

| Measurement | Before, median (range) | After, median (range) |
| --- | ---: | ---: |
| Village build | 127.7 ms (103.0–193.9) | 89.3 ms (68.0–122.5) |
| Title UI ready | 1,996.9 ms (1,681.7–2,783.6) | 1,779.9 ms (1,556.4–2,810.8) |

Village construction was 30% faster by the median. Title readiness fluctuated
more than village construction. This is not a first-render measurement or
verification of the three-second target on a mid-range PC. That still needs a
normal graphical launch on representative hardware with assets already imported.

## Startup: title music synthesis (#79, PRJ-225)

The prior graphical launch on the Legion reported 3.82 s to title ready,
4.38 s to first rendered frame, and 150 ms for village construction. A new
headless probe on Linux isolated another cost: adding `AudioManager` took
roughly 750 ms, mainly the 32-second music loop's chord synthesis (about
580 ms). The loop is now stored as a 22,050 Hz mono 16-bit WAV generated by
the previous `_music_loop` code. Godot loads those same PCM samples; the
32-second forward loop and the existing title music start call remain.

Godot 4.7.2 Standard, Linux cloud runner (3 vCPUs, Intel Xeon Platinum 8573C),
assets imported before timing. Each revision was launched 12 times with
`godot --headless --path . --audio-driver Dummy -- --startup-benchmark`.
The before and after runs used the same checkout and machine, changing only
the music patch between samples.

| Measurement | Before, median (range) | After, median (range) |
| --- | ---: | ---: |
| Title setup ready, headless | 1,229.0 ms (1,198.8–1,678.5) | 714.5 ms (529.2–1,169.4) |

`./build.sh test` passed all 255 checks, including title-to-game flow. The
headless timer stops after setup and does not measure the first rendered frame.
The headless result alone did not establish a sub-three-second title or first
frame on that machine.

### Rendered follow-up, December 24, 2026

Main revision `b226206` (including the music and earlier mesh work), Windows
Ryzen 7 5800H and NVIDIA RTX 3070 Laptop GPU, Godot 4.7.2 Standard,
Compatibility/OpenGL 3.3 NVIDIA 616.56, requested 1920×1080 window with the
project's 1280×720 viewport. The standard title scene was launched six times
with assets already imported, Dummy audio driver, and a disposable profile.
The only temporary instrumentation was to extend `--startup-benchmark` until
`RenderingServer.frame_post_draw`; that signal now has the same support in the
probe itself. It measures a completed engine-rendered frame from Godot's tick
origin, not the OS process launch or monitor scan-out. No sample was discarded.

```sh
godot --path . --audio-driver Dummy --rendering-method gl_compatibility --resolution 1920x1080 -- --startup-benchmark
```

Run on a real desktop (not `--headless`). Use a disposable project/profile;
on Windows the measured copy had a separate temporary project name, so it
could not load a player's existing save. The headless command still reports
only village construction and title setup, not a rendered frame.

| Launch | Village (ms) | Title UI ready (s) | First rendered frame (s) |
|---|---:|---:|---:|
| 1 | 122.244 | 2.499 | 3.053 |
| 2 | 116.953 | 1.986 | 2.242 |
| 3 | 111.466 | 1.970 | 2.219 |
| 4 | 107.052 | 2.051 | 2.351 |
| 5 | 118.732 | 1.862 | 2.152 |
| 6 | 139.394 | 1.913 | 2.187 |
| Median | 117.843 | 1.978 | 2.230 |

The earlier six interleaved runs on this machine
([#79 graphical comparison](https://github.com/Hum2a/postmark-valley/issues/79#issuecomment-7711673743))
reported median 236.4 → 150.0 ms village, 3.89 → 3.82 s title setup and
4.43 → 4.38 s first drawn frame for the original village mesh change. The
new measurements are on a later main revision, with a separate session and
uncontrolled background load/power mode; they are not an isolated
before/after attribution to the music change.

All six title-ready samples and five of six first-frame samples are under
three seconds. The typical (median) rendered startup target is now met on
this tested PC, but the first launch was **3.053 s**, so this is not a
worst-case/cold-start guarantee. A hardware certification or strict
every-launch requirement would need more controlled cold runs.

## Web render pass (#286)

Two changes target the single-threaded WebGL build:

- Static village geometry that shares a mesh and material is folded into
  `MultiMeshInstance3D` batches during `VillageBuilder.build`. Dynamic and
  referenced nodes (markers, NPCs, trees that sway, gates, season toggles,
  flowers, snow caps, weather particles, stamps) stay as individual nodes.
- Compatibility renderer settings are lighter: 3D MSAA off (was 4x), the
  directional shadow map is 2048 (was 4096), soft shadow filter quality 2
  (was 3), directional shadows use 2 splits (was 4) and cover 110 m (was 175 m).

Same-machine comparison on 20 December 2026 using the benchmark command above:
Windows 11, AMD Ryzen 7 5800H, NVIDIA RTX 3070 Laptop, Godot 4.7.2 Standard,
Compatibility renderer, 1280x720, VSync off.

| Measurement (12 views) | Before | After |
| --- | ---: | ---: |
| Draw calls/frame, Spring post office | 3,338.6 | 1,253.0 |
| Draw calls/frame, Spring cottage lane | 1,886.0 | 954.8 |
| Draw calls/frame, Spring riverside path | 2,680.0 | 1,095.6 |
| Lowest FPS across views | 99.38 | 106.02 |
| Highest P95 frame time | 12.22 ms | 13.23 ms |
| Peak video memory | 82.64 MiB | 54.56 MiB |
| Peak static memory | 109.11 MiB | 104.75 MiB |

The draw-call and video-memory reductions are the useful web result; the desktop
RTX 3070 was not GPU-bound in either run, so its FPS does not predict browser
behaviour. This has not yet been profiled in the live web browser build or
checked with a 10-minute web playtest - that evidence is still needed before
closing #286.

## Per-frame churn pass (#286)

The first web pass cut draw calls and video memory but the issue still needs a
browser profile. This pass removes per-frame work that was repeated although
its inputs change slowly. It is a code-path change checked by the autotest, not
a measured frame-time result.

- The procedural sky, `Environment` (fog, ambient, tonemap, glow) and lamp
  materials were rewritten every frame. One in-game hour is 60 real seconds, so
  they now re-apply only after the clock moves 0.005 h (about 0.3 s), and the
  lamp state only when it changes by 0.002. In the Compatibility renderer a
  changed sky also refreshes its radiance map, so the map is now 64 instead of
  the default 256.
- The HUD rebuilt and re-assigned its labels every frame, and the status label
  was assigned twice when a request was active (two text relayouts). Text now
  refreshes every 0.1 s with a single assignment; only the prompt pulse stays
  per-frame. The prompt search (`_nearest_interactable`, which builds about
  fifteen dictionaries) runs on that cadence too.

The autotest counts both (`sky_update_count`, `hud_refresh_count`). Still
needed to close #286: a browser profile before and after, and a 10 minute web
playtest. Profile in Chrome (Performance tab, `index.html` served over HTTPS)
and look for long tasks that recur every few seconds.
