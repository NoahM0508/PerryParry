# Perry Parry | Active Project Context & Roadmap

Updated 2026-12-15 (post-Phase 21.1). Active working context for resuming development. Latest playtest decisions supersede older blueprint defaults.
For completed Phases 1–14 specs, baseline mechanics, and older verification logs, see [ARCHIVE_NOTES.md](ARCHIVE_NOTES.md).

## Current Priorities & Approval Rules
- **Every new upgrade needs individual approval:** Present idea, effect, scaling, tradeoffs, and interactions. Ask yes/no, then ask what changes are wanted before creating any resource, implementation, or unlock. Older brainstorms are not approval.
- **Human-made art and music only:** Kao's full dungeon pack is installed locally. No generated art or music. Track sources in [ART_AND_AUDIO_BACKLOG.md](ART_AND_AUDIO_BACKLOG.md).
- **Phase 21.1 implemented.** Phase 21.2 combat feedback and animation is next. Browser persistence, UI and overtime balance still need interactive QA.
- **Phase 21:** Final creative pass (human-made art, animation, UI, sound, music). Do not delay functional clarity or accessibility fixes until then.
- **Phase 22:** Release checks, credits/license audit, save compatibility, browser & Windows QA, distribution, patch notes. (Mobile is post-release only.)

## Phase 21.1 | Main menu and UI

- **A — Main menu.** Keep the title gap, animated mascot and independently expandable Daily and Modifiers panels. Pixel arrows and checkboxes, a short fade, Continue details, the overtime nameplate and the footer use the existing UI style. Credits list known assets. The v0.5 label follows the site.
- **B — Shared controls.** scripts/upgrade_skin.gd provides pixel typography, stone frames, gold focus rings, cyan information, green actions and red destructive confirmations. Keep native file selection and browser backup handling separate.
- **C — HUD.** Class, shield, health, XP, cooldowns and rotating synergy icons sit on the left. Coins, score and mode sit on the right. The existing segmented difficulty meter shows progress. Equipped slots, low ammo and reload progress have distinct cues.
- **D — Secondary screens.** Pause includes a map key, equipment, active synergy descriptions, modifiers and ranks. Build cards scroll with focus. Settings separates general controls from rebinding. Results emphasize score and bests. Shops compare base equipment stats and show coin shortfalls. The damage pact checks current max HP against its scaled cost, including Glass Cannon.
- **Verified** in Godot 4.8 headless with isolated profiles. All 12 targeted suites passed with zero failures or script errors. Interface covered 46 checks at 1152 x 648 including 75%, 100% and 130% HUD scales. Endgame passed 340 checks, save and continue 119, upgrade flow 70 and difficulty 10,000 rolls. Controller, encounters, mastery, records, run insights, polish and respawn passed. Windows logged the root certificate store error. Respawn used dummy audio.
- **Pending** interactive Windows and browser review of pixel alignment, focus, contrast, busy combat and remapped controls. Confirm full creator credits and licenses in Phase 22. No capture, Web export or deployment was run for 21.1.

## Phase 20 | Endgame, replayability and Daily Challenges

- **20.1** Main Menu > Daily Challenge previews a UTC date, rotating class, default starter and deck, two fixed modifiers and a date-derived seed. scripts/daily_challenge.gd reserves the first scored attempt when the dungeon starts. Retries are unranked. Track 90 days locally plus lifetime clears, best score and streaks. Separate random streams cover offers, loot, spawns and events. This is a seeded challenge, not a frame-perfect input replay.
- **20.2** Main Menu > Modifiers locks one to four choices. scripts/run_rules.gd defines Glass Cannon, Iron Horde, Deadly Arsenal, Rapid Assault, Expensive Supplies, Limited Choices, Fragile Guard and Relentless Pursuit. Bonuses add up to a 1.90x cap. HUD shows live points and multiplier. Pause lists effects. Breakdown and history show score components.
- **20.3** scripts/run_score.gd awards capped kills, successful parry windows, perfect catches, combo, seals, bosses, flawless bosses, vaults, disarms and synergies. Victory adds clear, speed and HP-loss bonuses and freezes campaign points. Overtime adds 10 per full second, 15 per kill, 750 per event and 1,000 per full minute. Multiply and round each part separately. Every 30s the director announces an event five seconds ahead. Swarm, Brute Force and Crossfire start available. Elite Hunt and Furnace Surge join at 90s. Guardian Return joins at 180s with a 120s cooldown and requires a defeat within 20s.
- **Eligibility** Standard, Modified and first Daily attempts earn lifetime progression with separate personal bests and Standard class bests. Retirement and legacy checkpoints give no scored bests. Practice, God mode, seeded replays and retries give no progression. Only Standard and Modified support Continue. Daily, Practice and Replay preserve an unrelated checkpoint. Victory and overtime share one history entry.
- **20.4** Version 20 backups accept version 19 profiles and v1 checkpoints. Checkpoint v2 validates mode, modifiers and score counters. Restore retains locally spent Daily attempts and finalized run IDs. Local dates and storage cannot prevent deliberate clock or profile manipulation.
- **Verified** Godot 4.8 headless with fresh temporary profiles. endgame_test.gd passed 335 checks, save_continue_test.gd passed 119 checks and difficulty_test.gd exercised 10,000 rolls. Records, mastery, run insights and descent also passed. Zero failures or script errors across all seven suites. Windows logged a root certificate store error.
- **Manual QA pending** Check menu and HUD sizing, controller focus, browser persistence across reloads and UTC rollover, plus event pacing and hazard visibility. No Web export or captures were run.

## Phase 19 | Safe checkpoints and backups

- **19.1** UpgradeManager owns scripts/save_manager.gd. One versioned user://run_save.json stores an active run separately from profile history. scripts/save_codec.gd reconstructs typed dungeon coordinates, locked enemy rosters, patrol and trap state, vaults, sales, pacts, loose XP, floor drops, weapon runtime and mixed-rarity builds. Rebuild synergies from ranks. Reject incompatible layouts and unknown weapon IDs.
- **19.2** Continue keeps the checkpoint for crash recovery. Automatic checkpoints follow trial clears, nonfinal boss clears and descent. Cleared trials resume at the merchant with the exit open. Manual Save & Quit needs a safe room, three seconds out of combat, no enemies within 640px, no hostile shots and settled rewards. Abandon retires the run. Confirm before replacing a checkpoint. Phase 20 replays leave the slot alone.
- **19.3** Main Menu > Save backups exports versioned JSON with records, build, settings and optionally the active run (included by default). Restore replaces the profile after validation and confirmation. Omitting the run clears the slot. scripts/save_store.gd keeps .previous copies and recovers interrupted replacements using restore.pending. Desktop uses a file dialog and Web uses JavaScriptBridge.
- **19.4** A finalized run ID ledger survives history eviction. Death, retirement, replacement and final victory invalidate the checkpoint. Overtime replaces the victory result once and cannot be resumed. Offline backups cannot prevent deliberate rollback of all local data.
- **Verified** Godot 4.8 headless with isolated profiles. save_continue_test.gd passed 119 checks. Records, mastery, run insights, descent, controller, combat upgrades and upgrade flow passed with zero failures or script errors. Windows emitted a root certificate store error.
- **Manual QA pending** Test native and browser file pickers, download and restore across browser restarts, blocked IndexedDB, and menu spacing at different HUD scales. No Web export or captures were run.

## Phase 18 | Build Variety and Upgrade Synergies

- 45 cards across Player (21), Parry (15) and Core (9). The nine former single picks, Battery and Ricochet now support five ranks. Fourteen approved new cards use existing icons.
- CombatStats checks actual ranks for seven automatic pairs at 3+3. The cooldown HUD lists active pairs, temporary shield and Riposte readiness. See [combat details](tests/COMBAT_UPGRADES.md).
- Godot 4.8 headless verification with temporary profiles passed combat (608 checks), upgrade flow (70 checks), class abilities and navigation. Windows reported a root certificate store error. No script errors.

## Next Playtest Checklist

- Check synergy HUD spacing at both HUD scale limits and compare late-game crowd control against all bosses.
- Play three depths with God Mode off.
- Record: first damage, player/parry level at each gate, empty arena time, coins left after purchases, boss clear times.
- Check the four guardians, Demon, and Phase 17.1 trap rooms with a typical build.

## Phase 17 & 17.1 | Seeded Trap Rooms & Polish (Implemented Baseline)
- **Trap Rooms (`scripts/trap_room.gd`):** One seeded landmark per depth: Ossuary (spikes), Flooded Archive (spikes and solid pools), Furnace (fire vents).
- **Phase 17.1 Fixes:**
  - Trap room walls now connect cleanly into brickwork (no black wall cutouts).
  - Spike hitboxes match visible tiles cleanly without seam gaps; telegraphs use `0.9s` red warning + `!`.
  - Disarm pressure plate is hidden underneath a breakable block in the trap room; stepping on it disarms traps until descent (arena returns preserve the plate state).
  - Reflected boss projectiles now preserve boss projectile sprites/textures on parry copies.
  - Upgrade cards show a `ONE-TIME` label on single-pick upgrades, and rerolls prioritize unseen cards before repeating seen ones.
  - Corridor patrols increased to **9 routes** per depth with **max 4 active** patrols simultaneously (up from 6–8 routes / 2 active).
- **Tests:** `tests/environment_test.gd` (`-- capture` for desktop previews), `tests/patrol_test.gd`, `tests/upgrade_flow_test.gd`, `tests/boss_phases_test.gd`.

## Phase 16 | Patrols & Run Insights (Implemented Baseline)
- Seeded regular corridors get patrol routes (no starting connections, shortcut, or chamber spawns). Ordinary defenders and backtracking ambushes stay separate; cleared patrols stay cleared across arena travel.
- End screen & history: HP lost after mitigation, latest 3 hits, original projectile accuracy, successful parry windows, average DPS over active play, actual damage by source, and completed boss splits.
- Practice uses current class, equipment, and card pools without awarding progression. Website manual feedback report includes build, seed, area, difficulty, equipment, upgrades, and FPS sample (no auto-upload).
- **Tests:** `tests/patrol_test.gd`, `tests/run_insights_test.gd`.

## Phase 15 | Progression & Playtest Fixes (Implemented Baseline)
- **Difficulty & XP:** Bands 1–5, 6–10, 11–15, and 16–20 (overtime, +1 tier per 40 kills). Half of dungeon progression comes from kills (180/235/300), half from regular waves (8/10/12). AI behavior caps at tier 10; late tiers scale HP/damage. Opening eases in with longer warnings, slower projectiles, and up to 12° aim error.
- **Levels & Odds:** Normal enemy XP = 20. Arena quotas alone grant 16/11/10 player levels. Parry thresholds: 8, 14, 20, 26... (+1 point per 5th uninterrupted streak). Card odds improve with difficulty; Bullet Duplication adds 1–3.5 copies (fractional roll); Attack Speed adds 20%–70%.
- **Arenas, Bosses & Shops:** Independent shop spawns near exit after each arena/boss clear. Interact at entrance after winning to start overtime. Arena XP sweeps automatically before exit. Boss HP: 15k Ooze, 24k Mage, 38k Demon (independent of AI multiplier).
- **Vaults & Controls:** Vault weights (equipment / player lvl / parry lvl / purse): 60/20/10/10, 40/30/20/10, 25/30/35/10 by depth. Swap/drop/travel preserve slot ammo and timers; pickup prioritizes vacant active slot; parry overrides simultaneous dash.

## Core Architecture & Decisions to Preserve
- **Project Root & Scenes:** Open parent directory containing `project.godot` in Godot 4. Paths live under `res://PerryParry/`. Start/restart: [generated_dungeon.tscn](scenes/generated_dungeon.tscn) (maze reference: [lvl_1.tscn](scenes/lvl_1.tscn)).
- **TileMap Layer Order (Do Not Reorder):** `backdrop`, `floor`, `walls`, `entrance` (+ draw-only `FloorProps`).
- **Continuous Seeded Dungeon:** 16 chambers + 2 concealed vaults drawn from 15 [room resources](resources/rooms/). Unnumbered arena doors lead to [trial 1](scenes/arena_room_1.tscn) and [trial 2](scenes/arena_room_2.tscn); each grants 1 seal once. Returning preserves seed, build, ammo, HP, broken walls, and defeated original spawns. Both seals unlock [boss_arena.tscn](scenes/boss_arena.tscn). Backtracking reinforcements are **new encounters**, not resets.
- **Combat & UI Rules:**
  - Dash Strike adds +25% reach via speed and `0.10s` dash protection. Game Over > Restart replays dungeon music from zero (`tests/respawn_test.gd`).
  - Perry's world HP meter shows only when injured; minimap hint follows current binding when closed.
  - Low-HP healers in `COVER` have a 1.5x attack rate while exposed (still requires normal warning and clear line of fire); healing requires cover.
  - Guard coverage (60° base, up to 160° with Window Extension) is separate from Focus Beam's outgoing reflected spread.
  - See [tests/COMBAT_UPGRADES.md](tests/COMBAT_UPGRADES.md) for scaling, limits and synergy triggers.

## Remaining Backlog Checklists
- [ ] Profile longer runs (XP pacing, crowding, warning visibility, cover durability) before increasing density.
- [x] Apply shared pixel controls to the HUD, pause, settings, death/restart and home screens.
- [ ] Review Quickdraw and Velocity Rounds alongside Heavy Caliber and Attack Speed after playtesting.
- [ ] Improve tile depth/edges from existing dungeon atlas; audit decorative props vs. solid/breakable cover; compare subtle reactive ASCII background vs. static alternative.
- [ ] Complete pixel-art VFX (impacts, firing, dash, shockwave, enemy states, floating text) and audio pass (distinct ability/parry/enemy/rarity/UI SFX and music) after auditing existing assets.
- [x] Add home screen credits and retain the animated dungeon background.
- [ ] Playtest record readability, milestone balance, XP pacing, alternate mastery starters, shrine tradeoffs, merchant prices, dense fights, controller focus, and fullscreen switching with God Mode off.
- [ ] Complete manual Windows & browser release playthrough and resource discovery check.

## Verification Command
Run from parent directory (`project.godot`):
```bash
godot --headless --path . --script res://PerryParry/tests/<name>.gd
```
Always inspect logs for script errors and the final failure count, not just exit code `0`.
