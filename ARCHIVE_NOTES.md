# Perry Parry | Completed Phases & Historical Reference (Phases 1–14)

Archived on 2026-12-15 from `PROJECT_CONTEXT.md` to keep active context lean. All items below are implemented baselines unless noted in `PROJECT_CONTEXT.md`.

## Implemented Baselines
- [x] Directional active parry, moving cursor arc, whiff cooldown, successful reset, perfect catches, combo buffs, and separate XP. Success sound on first catch; miss uses quieter pitched whoosh. Shrapnel subpixel range cleanup has a regression test.
- [x] Adaptive navigation, reachable cover, destructible rebakes, doorway clearance at all tiers, awareness past allies, separate firing-line checks, and firing-position spacing. See [tests/NAVIGATION.md](tests/NAVIGATION.md) and [tests/DOORWAY_BEHAVIOR.md](tests/DOORWAY_BEHAVIOR.md).
- [x] Player, parry, and core decks: 31 resources (Kinetic Battery, Bullet Vortex, Chronoshift, Ricochet, Shrapnel Rounds, Dash Strike, Heavy Caliber, Berserker, Overclocked Chamber, Demolitionist, etc.). See [tests/COMBAT_UPGRADES.md](tests/COMBAT_UPGRADES.md).
- [x] Upgrade selection, Confirm button, double-click, keyboard/gamepad, limited reroll, skip for 25 HP, filtering, and queued screens. See [tests/UPGRADE_FLOW.md](tests/UPGRADE_FLOW.md).
- [x] Generated maze, separate arena round trips, seals, three depth bosses, and overtime.

## 1. Combat Feedback
- [x] **Parry tint:** Window cleanup resets RGB independently from dash and upgrade invulnerability, preserving alpha.
- [x] **Directional dash particles:** World-space dust follows actual movement, including diagonals and slides.
- [x] **Enemy wind-up:** Pixel exclamation mark warns before each shot/volley and boss throw (`0.32s` default `warning_duration`, orange for last 30%). Interruptions reset warning; Chronoshift slows it. See [tests/phase_one_test.gd](tests/phase_one_test.gd).

## 2. Exploration, Pressure & Rewards
- [x] **Initial enemies & scaling:** Each combat template has 3–4 spawns; adds up to 1 more defender at tiers 4, 7, and 10 (persists across arena trips).
- [x] **Backtracking:** Staggered ambush every third eligible return to a cleared room (+2 bonus coins per ambusher), respecting offscreen placement, distance, and local caps. See [tests/backtrack_test.gd](tests/backtrack_test.gd).
- [x] **Breakable combat cover:** Combat rooms add 2–6 breakable tiles (40 HP each) that block sight and can be shot by alerted attackers; destroyed blocks persist across arena trips.
- [x] **Difficulty & equipment:** HUD shows difficulty, not AI level. Ordinary enemies exclude Legendary/Mythic at AI 1–3, Common from AI 6, and Uncommon from AI 9. See [scripts/enemy_loadouts.gd](scripts/enemy_loadouts.gd) and [tests/difficulty_test.gd](tests/difficulty_test.gd).
- [x] **Enemy variety:** Slime baseline, frog skirmisher (34 HP, fast strafing), beaver sentry (78 HP, slower 3-shot spread, longer warning). See [scripts/enemy_roles.gd](scripts/enemy_roles.gd).
- [x] **Rooms & chests:** 11 distinct combat templates drawn from 15 per run (Cloister, Hourglass, Trident, Switchback, etc.) plus 2 concealed star-marked vaults in unused rock. Three visible chests per floor (75 XP, tier-scaled item, guarded Rare+ chest turning gold when defenders die) plus Rare+ item in each vault.

## 3. Map, Pause & HUD
- [x] Remappable map action (`M` default) toggling live explored minimap; full-size explored map while paused; discovery persists across arena trips and resets on fresh runs.
- [x] Pause displays occupied/empty upgrade slots, icons, names, pick levels by pool, both weapon slots, equipped state, and rarity.
- [x] Compact reload progress indicator on active weapon slot (clears on completion, interrupt, swap, or drop).
- [x] Difficulty bar fits alongside wave, boss, and overtime displays at 1152x648.

## 4. Settings & Accessibility
- [x] Shared options menu (home & pause) backed by `SettingsManager` autoload (`user://settings.cfg`) with invalid-value recovery.
- [x] Independent Master, Music, and SFX sliders/mutes with linear-to-dB bus routing.
- [x] Resolution, windowed/borderless/fullscreen, V-Sync, frame cap, and 12s display rollback.
- [x] Independent HUD scale (75–130%, default 120%), gameplay camera zoom (65–150%), and screen-shake strength (0–150%).
- [x] Persistent keyboard, mouse, and controller rebinding via `InputMap`.

## 5. Boss, Combat Depth & Release Checks
- [x] Parry-led boss state machine: 100–65% HP sweeping arcs/boulders with parryable cores; 65–30% faster charges with floor warnings and 2.5s wall-crash vulnerability; <30% spiral storms with chain-explosion deflections.
- [x] Brief hitstop (~0.05s) on successful parries and lethal critical hits.
- [x] 17 weapons total (Ice Pistol preserves original `EnergyPistol.tres` path and UID).
- [x] Exported PCK tested with external test harness and packaged Windows EXE smoke-tested separately.

## 6. Art, Effects & Sound (Completed Items)
- [x] Rarity-scaled pickup particles, equipped-item highlights, and inventory glints.

## 7. Long-Term Roguelite Build System
- [x] Out-of-run upgrade browser/deck builder persisted to `user://build.cfg` (minimum 6 enabled cards per non-core deck).
- [x] **Classes & Cores:** Each class has 2 exclusive 5-pick cores + shared Damage Buff, Window Extension, and Parry Accuracy (available from either XP track without consuming player/parry slots). Third HUD icon shows ability state:
  - **Perry / Echo** (Pink Monster): Perfect catches send a 40% echo (`0.6s` recovery). Cores: Resonance, Golden Eye.
  - **Guardian / Aegis** (Dude Monster, `+20 HP`, `-15 speed`): Catches grant 6 shield up to 20 (absorbed after armor). Cores: Rampart, Reforge. +2 HP per Parry Accuracy rank up to 10.
  - **Runner / Slipstream** (Owlet Monster, `-15 HP`, `+25 speed`): Catches refund `0.35s` dash recovery; dashing grants `+25%` speed for `1s`. Cores: Long Stride, Tailwind. +2 speed per Parry Accuracy rank up to 10.

## 8. Player Profile & Run Records
- [x] Home > Records shows lifetime/per-class stats, milestones, and last 20 runs (`UpgradeManager.records` at `user://records.json`).
- [x] Tracks actual inflicted damage (excluding overkill), armor/shield blocked damage, and perfect parries. God Mode marks runs as practice (does not overwrite clean boss checkpoints).
- [x] Verified via `tests/records_test.gd` using isolated temporary profiles.

## 9. Achievement Rewards & Class Mastery
- [x] Classes & upgrades > Mastery (`scripts/mastery.gd`, tested via `tests/mastery_test.gd`): Ranks 1–5 at `0, 100, 350, 900, 1800` XP (+1 kill, +2 catch, +3 extra per perfect, +40 seal, +100 clear; normal runs only).
- [x] Ranks 2, 4, 5 unlock class colors; Rank 3 unlocks optional alternate starters (Copper Pop for Perry, Trench Shotgun for Guardian, Pulse SMG for Runner). Global tints: Crown (1st clear), Jade (10 perfects), Orchid (5x combo), Inferno (60s overtime).

## Pixel Art, Shutdown & Playtest Tuning Notes
- TinyPixel stone frames/meters/sliders style HUD, upgrade cards, pause map, and menus.
- Leak fixes: child nodes created at `_ready()`, dummy audio skips playback, menu Quit and window close stop registered audio players before mixer shutdown. Verified with `tests/polish_test.gd`.
- Debug God Mode (`Perry.tscn > Perry > Debug > God Mode`, off by default, debug builds only) grants invulnerability, Mythic offers, unlimited slots, repeatable ranks, and rerolls without editing `build.cfg`.
- Enter confirms; Space is independent for Parry (also accepted on upgrade screen until reassigned). Reload ring and crosshair share viewport transform during reload. Verified with `tests/playtest_tuning_test.gd`.
- **Run Balance & Mythics:** Verified via `tests/run_balance_test.gd` and `tests/vault_loot_test.gd`. Roster includes Copper Pop, Pulse SMG, Thistle, Split Star, Gemspark, Sun Lance, Dragonforge, Prism, and Raygun. Mythics require `WeaponStats.hit_effect` (Ice Pistol: 1s freeze, 2s boss thaw immunity; Raygun: 50% arc to 1 visible neighbor within 132px).

## Phase 10. Dungeon Encounters
- 11 combat rooms split into 3 chest rooms, 5 special encounters, and 3 ordinary fights. Nearest non-chest combat room has the merchant (1 coin/kill; sells 2 heals, 2 rerolls starting at 3 coins, 1 player level, 1 parry level, +10 max HP, depth-scaled gear).
- Shrines: **Ember** (-20 max HP for +20% damage, or heal 40 HP) and **Stone** (+4 armor at -10% speed, or +12 coins).
- Elites: **Warden** (2x HP, 5-shot spread) and **Tempest** (at 50% HP: +25% speed, 25% faster attacks); drop 8 bonus coins + Rare+ gear. Verified via `tests/encounter_test.gd`.

## Phase 11. Stability & Performance
- Windows x86-64 export: `godot --headless --path . --export-release "Windows Desktop" PATH/PerryParry.exe` (ship EXE + PCK together; `tests/` excluded).
- PCK testing: `godot --headless --main-pack PATH/PerryParry.pck --script ABSOLUTE_PATH_TO_TEST.gd --fixed-fps 60`.
- `tests/stability_test.gd` (`-- bench`, default 1m, or `-- long` 5m): 256-shot/18-ally median ~0.9ms; overtime XP merges into existing stacks past 64.
- Controller defaults verified via `tests/controller_test.gd`; UI scale bounds (75%, 110%, 130% & 960x540) verified via `tests/expansion_test.gd`.

## Phase 12. Dungeon Atmosphere & Lighting
- `scripts/dungeon_details.gd` & `scripts/dungeon_lighting.gd`: shared pixel texture at `z=-1` below actors/telegraphs/HUD. Settings > Lighting (0–100%, default 85%) and Steady vs. Dynamic effects. Budgets: 40 projectile pools (1 per 24px cell), 20 enemy pools, 10 flashes. Verified via `tests/lighting_test.gd`.

## Phase 13. Three-Depth Descent

| Depth | Regular Roster | Arena 1 | Arena 2 | Boss |
|---|---|---|---|---|
| Catacombs | Slime, frog, beaver | 3 waves | 5 waves | Ooze |
| Hollow Keep | Original + imps | 4 waves + Ooze | 6 waves + 2 Oozes | Mage |
| Inferno | Imps & brutes only | 5 waves + Ooze & Mage | 7 waves + 2 Oozes & 2 Mages | Demon |

