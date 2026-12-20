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
