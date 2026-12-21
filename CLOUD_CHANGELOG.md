# Perry Parry cloud fixes

Work started from `origin/main` at `95073d2` on the separate branch `codex/cloud-stability-fixes`. No changes were pushed or deployed. The existing untracked top-level `website/` directory was left alone. The work preserves the save format, card definitions, combat tuning and artwork.

## Fixes in review order

| Commit | Classification | Priority | Change and evidence |
| --- | --- | --- | --- |
| `e835ce9` | OBSERVED_GAMEPLAY | Blocker | Web Save & Quit used to leave the run before browser storage was confirmed. The pause menu now blocks repeat actions while checking the exact saved checkpoint against Godot 4.8's IndexedDB record. A failed check or timeout keeps the run paused and offers a validated backup. Browser integration still needs verification. |
| `173bd3c` | OBSERVED_GAMEPLAY | Blocker | A lethal hit and a level-up on the same frame could leave Restart behind the upgrade picker. Death cancels pending choices without applying rewards. A pickup that arrives after death gives no XP or coins. Both callback orders now pass the keyboard restart regression and record one death. |
| `8dec1b1` | AUTOMATED_REGRESSION | Major | BUG-001. The navigation fixture loads the destructible wall after autoload initialization. The intact barrier, opened route and enemy traversal checks now execute without a script error. |
| `5dced6b` | AUTOMATED_REGRESSION | Major | The stability test checks 45 unique cards across the 21/15/9 pools. It measures issued XP before consolidation and compares it with collected plus loose XP. The long fixture includes Guardian Return. Only distant stacks count toward the limit of 64. |
| `8e88148` | AUTOMATED_REGRESSION | Major | The upgrade autoload uses a project path available on first import. Settings apply the existing pixel font and crosshair at startup after asset import. A clean import and all 46 interface checks passed. |
| `c1df9f0` | AUTOMATED_REGRESSION | Major | The checked Godot command rejects engine errors, failed checks and leak reports even with exit code zero. Deployment uses it for both import and export. A simulated zero-exit script error and captured leak logs produced nonzero results. |
| `a48e138` | AUTOMATED_REGRESSION | Minor | BUG-004. Six HUD, ammo and pause controls now allocate when their owners enter the scene tree. Navigation and environment fixtures that previously leaked controls exited cleanly under verbose logging. |
| `8149dda` | OBSERVED_GAMEPLAY | Minor | BUG-006 and BUG-007. The minimap hint hides where an enemy health bar overlaps it. A merchant or shrine prompt moves below the site while Perry's health bar is in the way. Both checks failed before the fix and passed at 960×540, 1152×648 and 1920×1080. The prompts return when clear. |
| `3f56a4e` | AUTOMATED_REGRESSION | Major | Added coverage for repeat quit, resume during verification, the recovery prompt and canceling without losing the live run or changing its checkpoint. The native test exercises the dialog without downloading a file. |

## Verification in the cloud

Godot 4.8 stable (`6b1d9928d`) ran from an archived copy of the branch with temporary profiles. The clean import logged one warning about Godot ignoring the nested sample project under `PerryParry/assets/UI/godot-ui-theme-default`. The sample was left intact.

- **AUTOMATED_REGRESSION** — Save/continue passed 124 checks, upgrade flow 70 and interface 46. Respawn, run balance, navigation, environment, playtest tuning and stability each reported zero failures. Doorway passed tiers 1, 2, 3 and 10 plus the shots scenario.
- **AUTOMATED_REGRESSION** — One five-minute simulated overtime run counted 240 defeats, including one returning guardian with no XP shard. The 239 eligible drops issued 4,780 XP. Perry collected 60 and 4,720 remained loose. A separate instrumented run merged 3,460 of 4,780 issued XP and reconciled 40 collected plus 4,740 loose. Merged XP is already included in those totals.
- **AUTOMATED_REGRESSION** — Additional temporary fixtures checked all seven rank-three synergy pairs across save, restore and trial entry. Two consecutive saves and continues succeeded. The save boundary rejected 2.99 seconds of quiet and enemies at 640 units. It allowed 3 seconds and 641 units when other checks passed.
- **OBSERVED_GAMEPLAY** — Short bot runs covered normal play, AFK, parrying, shooting, kiting, speedrunning, exploration, hoarding, buying, synergy selection, Glass Cannon, swapping, save stress and daily play. The aggressive shooter died at frame 2,614. The swap bot sent 144 swap and 145 reload inputs. These were smoke tests. Overtime used scripted defeats and God Mode. A full unassisted three-depth clear was not verified.
- **BALANCE_HYPOTHESIS** — Short samples with all three classes and alternate starters are insufficient to justify class or weapon tuning. A boss probe observed protection against immediate repeated stuns on Ooze, Mage and Demon. Longer matched runs are needed to compare damage, control uptime and clear times.

## Remaining release checks

- **Web Save & Quit** remains the highest priority. No Web export was run at the user's request. The JavaScript verifier was checked separately in Chromium with a real existing Godot save, stale data, blocked IndexedDB and a quota failure. Only matching data passed. The patched Godot-to-browser flow, actual download, backup import and restart persistence remain unverified. The check depends on Godot 4.8's `/userfs` and `FILE_DATA` layout.
- In a future authorized Web build, reopen a saved run in the same browser profile and compare its seed, HP, inventory, ammo and upgrades. Repeat with storage denied and quota exhausted. Confirm the pause menu stays open, download and import the backup in a fresh profile, then retry normally.
- **ROADMAP_UNFINISHED** — Phase 21.2 art and audio work and Phase 22 release review remain open. Hardware frame pacing, audio peaks, visual cursor alignment, Windows and physical controller behavior were unobserved. Headless timings cannot establish hardware performance.

## Reproduce a targeted check

Use a fresh copy with Godot 4.8 on PATH. These Linux commands isolate user data and run the two highest-priority regressions. The extended stability fixture is optional.

```bash
tools/godot-checked.sh --import
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --script res://PerryParry/tests/save_continue_test.gd
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --script res://PerryParry/tests/respawn_test.gd
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --fixed-fps 60 --script res://PerryParry/tests/stability_test.gd -- long
```

## Roll back safely

For one fix, start with a clean working tree and run `git revert <commit>` using the table above. Revert the recovery test before removing the browser save changes. Reverting the import fix while keeping the stricter workflow can block deployment.

To roll back the entire fix set while retaining this log, create a review branch at the tip of the cloud branch and run the commands below. The range ends at the last test commit so later work stays outside the revert. Use `git revert --abort` if a conflict occurs and you need to cancel.

```bash
git switch -c review/cloud-rollback codex/cloud-stability-fixes
git revert --no-commit 95073d2..3f56a4e
git diff --cached --stat
git diff --exit-code 95073d2 -- . ':(exclude)CLOUD_CHANGELOG.md'
git commit -m "Revert cloud fixes and retain the work log"
```

The original tree is also available for direct comparison with `git worktree add --detach ../PerryParry-baseline 95073d2`.

## Second cloud pass — accessibility and performance

Branch `codex/cloud-accessibility` starts at `5e1942e` and includes the earlier cloud fixes. Gameplay tuning, damage, warning timing and asset files are unchanged.

| Commit | Classification | Result |
| --- | --- | --- |
| `6dd8b7b` | AUTOMATED_REGRESSION | Settings previously needed 632 pixels of height. At 960×540 the three tabs now need 470, 468 and 508 pixels. Accessibility groups zoom, HUD scale, shake, lighting, impact effects and attack warnings. Old backups default the two new options to off. |
| `24ae5b9` | AUTOMATED_REGRESSION | The bottom of the pause loadout shows average FPS, 95th percentile and worst frame interval over up to 300 recent gameplay frames. Sampling skips paused and unfocused time. The stability test supports an optional profile report. |
| `e2cc135` | AUTOMATED_REGRESSION | Resetting settings and bindings requires confirmation with Cancel focused first. The pad Pause binding cancels remapping. Display rollback shows the remaining time. |

**High contrast** adds a black backing to enemy warnings, side bars at the urgent threshold and an outline around trap warnings. **Reduced impacts** suppresses hit sparks and impact light flashes while preserving area effects. Steady light and zero shake are separate choices. These settings do not remove every animation or flash.

### Performance measurements

Godot 4.8 stable ran on an AMD EPYC 9V74 cloud VM with five visible logical CPUs and a four-CPU quota. Three headless five-minute overtime simulations ran at a fixed 60 simulation ticks per second. Each sampled 18,034 wall-clock intervals between process callbacks. The accelerated simulation excludes rendering, and the numbers below cannot predict displayed FPS.

| Run | Median ms | p95 ms | p99 ms | Worst ms | Peak Godot static memory, bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 0.770 | 1.185 | 1.892 | 23.941 | 219135270 |
| 2 | 0.735 | 1.101 | 1.786 | 12.744 | 218784118 |
| 3 | 0.724 | 1.096 | 1.726 | 16.795 | 218784118 |

All three runs reached 18 enemies, reconciled all 4,780 issued XP and passed cleanup. The longest interval has no attributed cause. There was no GPU device. Hardware rendering, audio peaks, physical controls, Windows, Web and visual review remain open. On a graphics device, play a busy encounter, pause and scroll to Performance. Record the resolution, hardware, FPS limit, VSync and recent timings. Repeat with reduced impacts and steady lighting.

Reproduce the CPU test in an imported, isolated copy with Godot 4.8 on PATH.

```bash
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --fixed-fps 60 --script res://PerryParry/tests/stability_test.gd -- long profile
```

### Balance study

**BALANCE_HYPOTHESIS** — The baseline branch at `5e1942e` ran Perry with a Luger, God Mode off, on seeds 4086074219, 42 and 12345. Each seed had one baseline run and four runs with a single card granted at rank three using rarity indices 0, 2 and 5. The bot then made ordinary upgrade choices. Every run reached Arena 2 in Catacombs within 18,000 physics frames. Arena 1 time counts from entry through return to the dungeon, including menus and travel. Values are medians across three seeds.

| Starting grant | Arena 1 seconds | Kills after 5 simulated minutes | Level |
| --- | ---: | ---: | ---: |
| None | 119.5 | 114 | 13 |
| Quickdraw | 127.2 | 145 | 14 |
| Attack Speed | 115.9 | 141 | 13 |
| Velocity Rounds | 132.3 | 111 | 12 |
| Heavy Caliber | 128.2 | 120 | 14 |

Attack Speed produced the shortest median Arena 1 time and Quickdraw the highest median kill count. The baseline beat all four grants on one seed. Later card draws, pathing and encounters varied. Keep tuning unchanged pending more seeds and deeper runs. The experiment did not establish a full campaign clear or late-game class balance.

### Verification and rollback

The targeted checks covered interface layout and input, lighting, controller mappings, settings, backup compatibility, trap rooms, HUD overlap and overtime. An isolated clean import retains the known warning about the ignored nested UI sample. No Web export or deployment was run.

To reverse only this pass on a clean review branch, use `git revert --no-commit 5e1942e..e2cc135`, review the staged files and commit. The range excludes this log. The first rollback section above applies to the earlier stability branch.

## Velocity and campaign audit

Branch `codex/cloud-velocity-and-campaign-audit` starts at `bb8102c` on `codex/cloud-accessibility`.

**AUTOMATED_REGRESSION — Velocity Rounds.** The matched rank-three Luger moves at 1,233.6 px/s, or 20.56 px per 60 Hz tick. Its center ray catches direct crossings. Area2D endpoint checks could miss an enemy along the edge of its roughly four-pixel-high footprint. The original code missed three of five stationary grazing shots at rank three and five of five at 22,000 px/s. All centered shots registered. The fix sweeps the existing shape for friendly hits up to the first ray contact and preserves wall normals, hit exclusions and combat values. The bot aims at current enemy positions without leading and redirects toward incoming shots to parry. A missed aim is distinct from a missed collision.

**DOCUMENTED_INTENTIONAL — Attack Speed.** The old 115.9 and 119.5 seconds measured median Arena 1 entry to dungeon return, including upgrades and exit travel. All 15 observations reached the 18,000-frame limit alive. There was no early-death pattern. Quickdraw had the highest median kills (145), followed by Attack Speed (141). In run_director.gd the pending spawn timer shortens to 0.14 s with no live enemies or half the normal delay with one (minimum 0.3 s). Near capacity, delay rises to 1.5 times normal. Kills and cleared waves advance difficulty within separate caps. The next wave follows reward collection. The bot approaches the nearest foe and strafes inside 215 px with a 145 px preferred distance. Faster kills can change targets and accelerate replenishment. No rule increases risk specifically for Attack Speed. Neither the previous times nor the code establishes an increase in mortality.

### Collision and bot verification

**AUTOMATED_REGRESSION — 275 checks passed.** The new fixture covers five speeds from 800 through 22,000 px/s, five distances, stationary and moving enemies, 16 angles, piercing, wall occlusion and misses. All 132 expected single-target hits and all 58 negative controls behaved as expected. The two-target pierce registered once per enemy. These are bounded tests of the current Godot 4.8 physics setup.

**OBSERVED_GAMEPLAY — Aim and navigation.** A second probe in the fixture fired the rank-three Luger through the weapon code at five distances and eight angles. Direct aim hit 40/40. Stick aim hit 21/40. All 21 paths that crossed the hitbox registered. The bot points the stick toward the enemy, while Perry aims the offset barrel through a reticle 128 px away. The other 19 shots passed outside the target at longer distances. This affects interpretation of bot hit rates. Controller behavior is unchanged.

On seed 24680 all five grants stalled in Catacombs. The baseline replay sampled a valid ten-point route to the seal while the bot repeatedly strafed a foe behind cover. An isolated replay using `respect-cover` reached both trials and the Ooze boss. It is excluded from the study. Other stalls have no confirmed cause.

### Matched campaign study

**BALANCE_HYPOTHESIS.** Fourteen seed blocks, five starting grants and 70 Standard campaigns used Perry, the Luger and God Mode off. We retained all observations, including the original ten seed blocks and four additional blocks after stalls. The grant followed the previous study's three rarity indices (0, 2, 5). Subsequent card draws and combat diverged. The bot targeted current positions, sometimes turning toward incoming projectiles, and did not shop. The data describes this bot policy.

- [Campaign workbook](qa/campaign-audit/PerryParry-campaign-audit.xlsx) includes the prior study, per-run data, gate snapshots, paired comparisons and boss encounters. [CSV](qa/campaign-audit/PerryParry-balance.csv) contains one row per run.
- The game clock excludes pauses. Death and victory times are separate. Arena 1 time counts physics frames from entry to return divided by 60. XP combines completed level thresholds with the current remainder, excluding parry XP. Damage taken is cumulative HP lost after mitigation.
- The campaign ends at death or the final boss clear. A 240,000-tick ceiling and a 7,200-tick no-progress guard prevent indefinite runs. A stall means no new scene, kills or recorded damage dealt for over two minutes. These observations are censored. Blank entries mean the event was unobserved.

Across 17.66 unpaused game hours, 24 runs cleared Inferno, 36 ended in death and 10 stalled. Every death was in the first Ooze arena. The table uses medians for five-minute kills and times. Only runs observed at each endpoint contribute to that column. See the workbook for sample sizes and XP, HP and kill totals.

| Starting grant | Clears | Deaths | Stalls | Kills at 5 min | Death time (s) | Clear time (s) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| None | 5 | 6 | 3 | 121 | 494.3 | 1925.7 |
| Quickdraw | 5 | 7 | 2 | 137 | 476.8 | 1524.1 |
| Attack Speed | 3 | 9 | 2 | 151 | 402.3 | 1631.0 |
| Velocity Rounds | 6 | 6 | 2 | 135 | 445.1 | 1587.3 |
| Heavy Caliber | 5 | 8 | 1 | 135 | 454.4 | 1822.9 |

- **Attack Speed** reached Ooze sooner in 12 of 13 matched arrivals, with a median paired lead of 57.4 seconds. It had more five-minute kills on 12 of 13 pairs, lower shot hit rates on all 13, and a smaller share of active frames within 100 px of a foe on 12. The evidence favors earlier boss exposure over more close-range movement. Of four seeds where both builds died, Attack Speed died sooner in all four and spent a median 35.5 fewer seconds fighting Ooze. No causal explanation for the mortality difference was established. The bot parries approaching projectiles but has no dedicated response to a charge.
- **Velocity Rounds** beat baseline five-minute kills in 11 of 13 paired observations and recorded higher shot hit rates in 10. The prior deficit did not recur. Different draws, more layouts and a corrected collision path prevent attributing that change to the fix alone.
- **Outliers.** Attack Speed produced both the earliest death (371.8 s, seed 1001) and fastest clear (1266.0 s, seed 2026). Velocity Rounds had the longest clear (2389.3 s, seed 73) and highest XP (24,336, seed 3121). Heavy Caliber cleared after 819 cumulative HP damage on seed 4086074219. Death-only times exclude clears and stalls. Full-run totals strongly depend on progression. No balance values changed.

### Reproduction and rollback

Clean Godot 4.8 import passed with the known ignored nested sample-project warning. All 30 existing test scripts passed using temporary profiles, plus the new velocity test, extra doorway cases, forward dungeon traversal and the extended overtime fixture. Combat upgrades passed 608 checks, upgrade flow 70, save/continue 127 and interface 61. No engine or script errors or leak reports appeared in the final runs. No Web export, deployment, artwork, audio or combat balance changes were made.

Run from an imported copy with Godot 4.8 stable on PATH. The batch command stores logs and JSONL outside the repository. Standard layout seeds do not guarantee identical combat outcomes.

```bash
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --fixed-fps 60 --script res://PerryParry/tests/velocity_test.gd
tools/campaign-audit.sh
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --fixed-fps 60 --script res://PerryParry/tests/campaign_audit.gd -- 24680 baseline respect-cover
```

For a runtime-only rollback on a clean review branch, restore `PerryParry/scripts/base_projectile.gd` from `bb8102c` and commit that file. The new regression should then expose the missed grazes. For a full rollback from the published audit tip, use the commands below in a clean clone. Review before committing. If conflicts occur, `git revert --abort` cancels the operation.

```bash
git switch -c review/revert-velocity-audit codex/cloud-velocity-and-campaign-audit
git revert --no-commit bb8102c..HEAD
git diff --cached --stat
git diff --exit-code bb8102c --
git commit -m "Revert velocity and campaign audit"
```
