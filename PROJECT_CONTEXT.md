# Perry Parry | Project context and roadmap

Updated 2026-12-14. Start here when resuming development. This is the shared backlog for the game, not a list of features to implement all at once. The order below is a recommendation. The latest playtest decisions supersede older blueprint defaults.

Dash Strike adds 25% reach via speed and 0.10s dash protection. Game Over > Restart replays dungeon music from zero (tests/respawn_test.gd).

Perry's world HP meter shows only when injured. The minimap hint follows the current binding when the map is closed. Low-HP healers in COVER have a 1.5x attack rate while exposed, still requiring the normal warning and clear line of fire. Healing requires cover. See tests/COMBAT_UPGRADES.md for all nine rarity-scaled one-time upgrades.

**Next playtest:** play a fresh three-depth run with God Mode off. Watch the time to clear each trial, tier-10 crowding, the four-guardian fight, Mage target readability, the Demon finish and overtime performance.

## Current run and decisions to preserve

- Open the parent directory containing `project.godot` in Godot 4. Paths below are relative to `res://PerryParry/`. Start and restart use [generated_dungeon.tscn](scenes/generated_dungeon.tscn). Keep [lvl_1.tscn](scenes/lvl_1.tscn) as the reference for the maze feel and visual density.
- One continuous seeded tilemap, currently 16 chambers plus two concealed vaults and fifteen editable [room resources](resources/rooms/), not 16 separate scenes. Bent corridors, loops, cover, a breakable shortcut and an XP cache. Use the printed seed and the root's Layout Seed to reproduce a map.
- Exploration is free-moving. Both arena doors are unnumbered. First entry loads [trial 1](scenes/arena_room_1.tscn); the other door loads [trial 2](scenes/arena_room_2.tscn). Each trial grants one seal once. Return beside the same gate with the same seed, build, ammo, health, broken walls and defeated original spawns. Both seals unlock the [boss arena](scenes/boss_arena.tscn) on this depth. Only the third boss starts overtime.
- Backtracking reinforcements are **new encounters**, not a reset of defeated original spawns, seals, loot or the maze. Each depth is a full explorable dungeon.
- Guard coverage and outgoing accuracy are separate. The 60-degree guard widens with Window Extension up to 160 degrees. Focus Beam tightens reflected spread, not the guard. Keep current progression tuning unless deliberately rebalanced; older 90-degree and XP examples are historical.
- Gameplay and clarity come first. The developer is open to Codex doing UI work with the supplied assets and can help paint collision or source art. Reserve speculative effects and decoration for later. Record playtest results and update this file when work lands.

## Already in the project

These are implemented baselines, not claims that all edge cases or balance are finished.

- [x] Directional active parry, moving cursor arc, whiff cooldown, successful reset, perfect catches, combo buffs and separate XP. Success sound on first catch; miss currently uses a quieter pitched whoosh. Shrapnel's subpixel range cleanup has a regression test.
- [x] Adaptive navigation, reachable cover, destructible rebakes, doorway clearance at all tiers, awareness past allies, separate firing-line checks and firing-position spacing. See [navigation](tests/NAVIGATION.md) and [doorway behavior](tests/DOORWAY_BEHAVIOR.md).
- [x] Player, parry and core decks: 31 resources, including Kinetic Battery, Bullet Vortex, Chronoshift, Ricochet, Shrapnel Rounds, Dash Strike, Heavy Caliber, Berserker, Overclocked Chamber and Demolitionist. Focus, stun and fire-rate/magazine synergy included. See [combat details](tests/COMBAT_UPGRADES.md).
- [x] Upgrade selection, Confirm button, double-click, keyboard/gamepad, limited reroll, skip for 25 HP, filtering and queued screens. First pixel-art card pass with moving outline. See [upgrade flow](tests/UPGRADE_FLOW.md).
- [x] Generated maze, separate arena round trips, seals, three depth bosses and overtime. Cleared combat rooms can repopulate on return.

## 1. Combat feedback

- [x] **Parry tint.** Window cleanup resets RGB independently from dash and upgrade invulnerability, preserving alpha.
- [x] **Directional dash particles.** World-space dust follows actual movement, including diagonals and slides.
- [x] **Enemy wind-up.** A pixel exclamation mark warns before each shot or volley and boss throw. Default warning_duration is 0.32s, orange for the last 30%. Interruptions reset the warning; Chronoshift slows it. See [phase one tests](tests/phase_one_test.gd).

## 2. Exploration, pressure and rewards

- [x] **More initial enemies.** Each combat template has one more spawn (3-4 total). On first approach, add up to one more defender at each of tiers 4, 7 and 10. Remember that roster across arena trips.
- [x] **Backtracking.** Once Perry visits and moves over 19 tiles from the center, an 18-second unpaused timer starts. Reapproach within 15 tiles after it expires to encounter two to five reinforcements depending on tier if the original defenders are dead. Requires offscreen positions at least 160px away. Spawns respect nearby and reinforcement caps. Distant reinforcements retire. Tune Backtracking on the generated dungeon root. See [backtracking tests](tests/backtrack_test.gd).
- [x] **Breakable combat cover.** Combat rooms add 2-6 breakable tiles with 40 HP each. They block sight but alerted attackers can shoot them. Destroyed blocks stay gone after arena trips. Shortcut barricades remain separate.
- [ ] Profile longer runs and check XP pacing, crowding, warning visibility and cover durability before increasing density further.
- [x] **Difficulty and equipment.** The top-center bar reflects the run's AI tier, not Perry's level. Six kills per tier, capped at 10 (54 kills). New spawns exclude Common from tier 6 (30 kills) and Uncommon from tier 9 (48 kills). Existing enemies retain their original gear and drop it as before. Add new resources to CATALOG in [enemy_loadouts.gd](scripts/enemy_loadouts.gd); WEIGHTS sets odds per 1,000 in rarity order. See [difficulty tests](tests/difficulty_test.gd).
- [x] **Enemy variety.** Slime baseline, frog skirmisher (34 HP, fast strafing and direction changes), beaver sentry (78 HP, slower 3-shot spread, longer warning). Existing Extra sprite sheets; no additional assets required. See [roles](scripts/enemy_roles.gd). Maze uses seed and spawn cell; arena and overtime use a rotating sequence.
- [x] Combat rooms draw 11 distinct templates from 15 per run, including Cloister, Hourglass, Trident and Switchback. Routes, props, loot positions and vault locations are seeded. Optional vaults occupy unused rock and reveal their floor only on breach.
- [x] Three visible chests (75 XP, tier-scaled item, guarded Rare+ item), plus a Rare+ item inside each hidden vault. Break a star-marked wall to reveal one. The red chest turns gold when its original defenders die. Opened chests, broken entrances and unclaimed equipment persist through trials.

## 3. Map, pause and HUD

- [x] Add a dedicated remappable map action (M by default). Toggle a live minimap showing only explored space and Perry's current position; show a full-size explored map while paused. Share discovery data between views, remember discovered doors, seals and shortcuts across arena trips, and clear discovery on a fresh run.
- [x] Pause should show occupied and empty upgrade slots, icons, names and actual pick levels by player/parry/core pool, plus both weapon slots, equipped state and rarity. Distinguish pick count from rarity-scaled power. Give the full map room without obscuring the loadout.
- [x] Add a compact reload progress indicator to the relevant weapon slot. Clear it on completion, interrupted reload, ammo restoration, swap or drop.
- [x] Difficulty bar fits alongside wave, boss and overtime displays at 1152x648. Recheck other window sizes and GUI scales with the settings pass.
- [ ] Finish the pixel-art pass for remaining default Godot controls, HUD, pause, settings, death/restart and home. Reuse the upgrade screen's fonts, frames, selection and focus behavior. Check mouse, keyboard and controller navigation.

## 4. Settings and accessibility

- [x] Share one options menu between home and pause. Add a SettingsManager autoload backed by ConfigFile at `user://settings.cfg`. Load at startup, apply changes, persist across restarts, support reset to defaults and recover safely from invalid values.
- [x] Independent Master, Music and SFX controls with mute, correct bus routing and linear-to-decibel conversion. Music runs on a separate bus.
- [x] Window size/resolution, windowed, borderless and exclusive fullscreen, V-Sync and frame cap. Offer a safe revert for unusable display modes.
- [x] Independent HUD scale, gameplay camera zoom and screen-shake strength (blueprint proposal: 0-150%). Apply across maze, arena and boss scenes. Keep menus accessible and parry geometry accurate at every zoom.
- [x] Persistent keyboard, mouse and controller rebinding through InputMap, including map, pause and confirm. Handle conflicts, cancel and restore defaults.

Settings panel is shared by home and pause. Display rollback: 12 seconds. Input remaps replace the binding for that device family, Reset restores project defaults. HUD scale is 75-130% (default 120%, saved preferences preserved), camera zoom 65-150%.

## 5. Boss, combat depth and release checks

- [x] Build a parry-led boss state machine. Proposed tuning: 100-65% HP alternating sweeping arcs and boulders with highlighted parryable cores that interrupt barrages; 65-30% faster charges with floor warnings and a 2.5s vulnerability window after a parried wall crash; below 30% spiral storms whose deflections chain explosions and clear hazards. Preserve the win banner, overtime, survival timer and best record. Test no duplicate boss or victory rewards.
- [x] Try brief hitstop (about 0.05s) on successful parries and lethal critical hits. Check pause, upgrades, Chronoshift and recovery of normal game speed.
- [x] Nine new equipment resources, seven animated projectile scenes, seventeen weapons total. Ice Pistol keeps the original EnergyPistol.tres path and UID.
- [ ] Revisit optional upgrade resources for projectile speed, magazine size, reload speed and piercing without duplicating Heavy Caliber or fire-rate synergy. Older standalone Perfect Parry, Quickdraw, Emergency Discharge and Bounty Hunter ideas need design approval, not automatic inclusion.
- [x] Phase 11: tested the exported PCK with an external test harness and smoke-tested the packaged Windows executable separately. Keep a full manual release playthrough on the checklist.
- [x] Checked Windows release startup and reran all 16 navigation checks. See Phase 11 for the remaining editor-only warning.

## 6. Art, effects and sound

See [ART_AND_AUDIO_BACKLOG.md](ART_AND_AUDIO_BACKLOG.md) for per-ability triggers and assets. Keep visuals subordinate to timing, projectile readability and collision.

- [ ] Improve tile depth and edges with the existing dungeon atlas. Audit decorative props and collision before placement; distinguish decoration, solid cover and breakable cover. The developer can paint collision if needed.
- [ ] The maze now uses a low-contrast, seeded ASCII background that subtly reacts to gameplay on tier increases. Compare with a static alternative for legibility and performance.
- [x] Rarity-scaled pickup particles, equipped-item highlights and inventory glints. More rare means more pronounced, not more distracting. Avoid masking reload progress.
- [ ] Pixel-art impacts, firing, dash, damage, shockwave, explosive retaliation and other abilities; enemy attack/heal/death animation; flashes, trails, floating damage/status text, subtle shake and shaders.
- [ ] Distinct ability, parry outcome, enemy, equipment, rarity and UI sounds, and music across exploration, arenas, boss and menus. Audit existing assets before requesting more.

## 7. Long-term roguelite build system

- [ ] Home now has Play, Classes & upgrades, Settings, Quit and a moving mascot. Finish credits and background art. Original scope: expand home into Play, Classes, Codex/Upgrades, Settings, Credits and Quit, with an animated Perry mascot and pixel-art background.
- [x] Browse all upgrades outside a run. Enable or disable eligible cards for preferred builds. Save choices separately from temporary run stats; validate that decks remain playable and never strand an upgrade screen.
- [x] Classes & upgrades: preview each ability and its Core deck. Choice persists in user://build.cfg; minimum six enabled cards per non-core deck. Class abilities are automatic. Each class has two exclusive 5-pick cores plus shared Damage Buff, Window Extension and Parry Accuracy, available from either XP track without consuming player/parry slots. Resource type determines the pool, not the folder. Third HUD icon reports ability state.
- Perry / Echo: perfect projectile catches send a 40% echo (0.6s recovery). Resonance increases its damage; Golden Eye widens the perfect center, not the guard.
- Guardian / Aegis (+20 HP, -15 speed): catches grant 6 shield up to 20, absorbed after armor. Rampart increases capacity; Reforge increases gain.
- Runner / Slipstream (-15 HP, +25 speed): catches refund 0.35s dash recovery; after dashing, +25% movement for 1s. Long Stride extends it; Tailwind boosts fire rate during it.
- Guardian and Runner still get +2 HP or +2 speed respectively per Parry Accuracy power rank up to 10. Test with tests/class_abilities_test.gd. Check survivability, echo damage and dash uptime with God Mode off.
- [x] Pink Monster (Perry), Dude Monster (Guardian), Owlet Monster (Runner) with class animation sets and mastery tints.

## 8. Player profile and run records

- [x] Home > Records shows lifetime and per-class stats, milestone progress and the last 20 runs. History stores the seed, outcome, levels, time, overtime, seals, final weapons and upgrade pick levels. Totals do not roll off. The death screen shows the run, new bests and earned milestones.
- [x] UpgradeManager.records persists to user://records.json independently of build.cfg and settings.cfg. Starts on first maze visit. Boss victory checkpoints a clear; overtime updates the same entry. Death, pause > main menu and orderly window close finish the run. Leaving early is a retirement, not a death. God Mode marks a run as practice (keeps any earlier clean boss checkpoint). This is not mid-run resume.
- [x] Damage dealt counts actual player-inflicted enemy HP loss, excluding overkill. Blocked damage counts armor and shield, not dodge or invulnerability. Perfect parries are a subset of all catches and successful counters. The four milestone IDs in scripts/run_records.gd are available for future rewards through run_saved. No permanent combat bonuses.
- [x] tests/records_test.gd uses a temporary profile. Standalone test SceneTrees do not load the real profile. Verify commit on boss death, no double credit, restart, retirement, practice mode, invalid save protection, history cap and disk reload.
- [ ] Playtest record readability and milestone balance.

## 9. Achievement rewards and class mastery

- [x] Classes & upgrades > Mastery: preview locked colors, see goals and save one color and one starter per class. Reset changes build preferences only. Rank 1 keeps all original abilities, the default starter and both upgrade decks. No permanent stat bonuses.
- [x] Derive mastery from each class's existing records: +1 per kill, +2 per catch, an additional +3 per perfect, +40 per seal and +100 per clear. Thresholds for ranks 1-5 are 0, 100, 350, 900 and 1800 XP. Normal runs count even on retirement. Practice adds nothing. Counters come from class totals, so old runs count and overtime doesn't duplicate a clear.
- [x] Ranks 2, 4 and 5 earn class colors. Rank 3 enables an optional Copper Pop (Perry), Trench Shotgun (Guardian) or Pulse SMG (Runner) on fresh starts, with normal equipment drops unchanged. First clear unlocks Crown, 10 lifetime perfect parries Jade, a 5x combo Orchid and 60s overtime Inferno for all classes.
- [x] Rewards and XP on results, progress in Records, per-class selections in build.cfg, eligibility from records.json. Rules in scripts/mastery.gd. tests/mastery_test.gd exercises old profiles, rank boundaries, locked choices, loading, scene travel, practice and overtime. No new sprite sheets required.
- [ ] Tune XP pacing and alternate starters with normal runs. Consider additional mastery challenges after playtesting.

## Pixel art and shutdown pass

- TinyPixel stone frames, meters, sliders, and controls now style the HUD, upgrade cards, pause map and menus. Cooldowns use the actual active and recovery timers. The title uses Perry Idle and dungeon props; Game Over uses the death sheet, run statistics and a focused restart button.
- The generated maze, trials and boss share seeded trim, shadows, torches and a draw-only FloorProps layer. Barrels, skulls, bones and pots belong on walkable floor, not walls. Authored arena TileMap layers are backdrop, floor, walls, entrance. Keep this order. No collision painting needed.
- Leak fixes: create child nodes at ready time so discarded, never-entered scenes own no orphan controls. The settings status label is created only inside its container. Dummy audio runs skip playback; menu Quit and window close stop registered audio players before mixer shutdown.
- Run tests/polish_test.gd with --verbose for parry recovery, level-up, death, restart, trial entrance, menu and quit. Optional -- capture on a rendered run writes perry-*.png previews into the test project root, so capture in a scratch copy. Check for leaked instances, RID allocations and resources still in use, in addition to the failure count. A rendered Windows audio run exited without resource warnings. The sandboxed headless engine separately reports Windows certificate-store access at startup.
- Still playtest dense fights, controller focus and different display modes. Force-killing a process is not equivalent to testing menu Quit or window close.

## Playtest tuning

- Perry.tscn > Perry > Debug > God Mode is off by default and debug builds only. Invulnerability, Mythic offers, unlimited slots, repeatable ranks and rerolls follow the run through doors. One-time cards remain one-time and individual effect safety caps still apply. Does not edit the saved deck.
- Enter confirms; Space is independent for Parry. The default upgrade screen shortcut also accepts Space until Confirm or Parry is reassigned. The reload ring and crosshair share a viewport transform during reload; pause, focus loss, swap or completion restore the native cursor. Weapon sprite and muzzle mirror together.
- Evasion flashes EVADE! on a successful dodge. Retaliation and Shockwave art use Perry's Parry FX Scale (65%); damage and stun reach are unchanged. Shrapnel scatters around impacts or out from walls.
- Run tests/playtest_tuning_test.gd for these regressions and decoration checks. Optional -- capture in a scratch copy as above.
- [x] Phase 12: shared pixel lighting below actors, telegraphs and HUD. See lighting notes below.

## Run balance pass

- Arena identity is physical for return placement and seals only. Both gate orders tested (tests/dungeon_test.gd, with and without -- forward). Trial spawn interval falls 4% per tier beyond 1. In the maze, nearby refill cap grows from 7 to 13, reinforcement cap from 6 to 12.
- Boss alternates core, sweep and seven-way fan; charges alternate with three aimed volleys; final spiral reverses halfway. Overtime uses eight perimeter sites, 224px minimum separation from Perry, up to six spawns per pulse with 18 active at tier 10.
- See tests/COMBAT_UPGRADES.md for half-step bonuses. tests/run_balance_test.gd checks fractional values, wall splits on all eight weapons, fragment cleanup and tier 10 overtime. Wide shards ignore the initial overlap with the wall they are leaving, not the swept collision check.
- Active guard uses 2px blocks, hard stop and separate contact flash. Parry red is confined to the character sprite. Smaller lid motion and chest flash. Remember the cursor once across a queue; skip warping in unfocused or headless sessions. Rendered guard, perfect catch, chest and upgrade flow verified with tests/polish_test.gd -- capture.
- Remaining priorities: tune normal runs, test exported resource discovery and controller navigation, tune shrine tradeoffs and merchant prices, tune classes and finish their artwork, then UI, sound and credits.

## Vaults and mythics

- Use tests/vault_loot_test.gd for guarded loot, secret discovery and persistence, freeze, boss immunity and arc damage. Run tests/dungeon_test.gd for 256 floor plans, and tests/run_balance_test.gd for the 17-weapon roster.
- Added Copper Pop, Pulse SMG, Thistle, Split Star, Gemspark, Sun Lance, Dragonforge, Prism and Raygun to the tiered drop catalog. Each Mythic must set WeaponStats.hit_effect. Player-owned and reflected main shots trigger it, not secondary shrapnel.
- Ice Pistol applies a 1s freeze. See its resource for current base damage and cadence. Boss thaws for at least 2s before another freeze can stick. Raygun arcs 50% damage to one visible neighbor within 132px. Balance both in late-game encounters. Perry's existing starting resource is unchanged, so a configured Energy Pistol starter becomes the Ice Pistol.

## Phase 10. Dungeon encounters

- Twin Courts, Pinwheel, Causeway and Sunken Steps join the template pool. The 11 combat rooms split into three chest rooms, five special encounters and three ordinary fights. The arena seals and boss route are unchanged. The nearest non-chest combat room by corridor depth has the merchant. Discover a room center to reveal its marker; a check on the pause map means done.
- Use the pickup binding (default E) near a merchant or shrine after clearing its original guards. Cancel or Leave costs nothing. Earn 1 coin per kill, including in trials. The merchant sells 30 HP (6 coins), one reroll (10) and one seeded Rare item (18, requires a free slot). Each purchase is available once.
- Ember: pay 20 HP for +20% damage or recover 40 HP. Stone: +4 armor at -10% movement speed or take 12 coins. One choice per shrine. Buffs rebuild from dungeon.blessings and appear in pause. Coins, purchases and choices survive arena travel but reset on a fresh run.
- Elite rooms replace one initial defender with a double-health Warden (five-shot spread) or Tempest (at half health, +25% movement speed and 25% shorter attack cooldown). Each pays 8 bonus coins and drops Rare or better gear. Backtracking only respawns normal guards.
- Run tests/encounter_test.gd for rewards, purchases, cancellation and scene restoration. tests/dungeon_test.gd checks floor connectivity to room centers and guards with walls intact across 256 seeds. For balance feedback note seed, class, coin balance at first merchant visit and HP before/after elite rooms.

## Phase 11. Stability and performance

- Windows x86-64 preset: create the output folder first, then run `godot --headless --path . --export-release "Windows Desktop" PATH/PerryParry.exe` from the parent project. Ship the EXE and PCK together. Keep captures and exports outside the project. The tests directory is excluded. The preset belongs beside project.godot, outside the nested PerryParry repo.
- Packaged EXE boot: 14 player, 8 parry, 9 core cards. Use the matching Godot editor binary with `--headless --main-pack PATH/PerryParry.pck --script ABSOLUTE_PATH_TO_TEST.gd --fixed-fps 60` for test coverage against packed resources. Do not run editor and export simultaneously on the same copy. The unused vendor projectile demo .tres files reference the wrong project root; their Godot4 demo directory now has .gdignore. A separate UI theme demo has a nested project.godot and is skipped automatically (editor warning).
- Run tests/stability_test.gd with `-- bench` for the sweep benchmark, no arguments for one simulated minute of tier-10 overtime or `-- long` for five minutes. Allow at least 25000 frames. These are CPU/headless checks, not rendered frame rates. In the 256-shot, 18-ally benchmark the median went from ~2.0 ms to ~0.9 ms. A separate shot crosses the entire crowd to check occlusion. Distant overtime XP merges into existing stacks after 64; ordinary XP and equipment are not discarded. Floor equipment polls for pickup only while in reach. Watch equipment buildup during very long runs.
- Controller defaults: left stick movement, right stick aim, LB parry, RB fire, B dash, X reload, Y swap, D-pad up interact, down drop, Back map, Start pause, A confirm. Moving the mouse returns to mouse aim. Settings store pad overrides separately and read legacy saves. tests/controller_test.gd uses synthetic input. Physical controller feel and menu focus need hands-on testing.
- tests/expansion_test.gd checks panel bounds at 75%, 110% and 130% HUD scale. Rendered settings, map, HUD and pause checks include 960x540. Still playtest fullscreen switching, actual FPS in dense fights, longer overtime, and balance with God Mode off.

## Phase 12. Dungeon atmosphere and lighting

- Shared by the generated maze, both trials and the boss arena via scripts/dungeon_details.gd. Sconces, embers, floor chips and dust use world coordinates. Vault breaches refresh torch positions. Lighting is decorative: no changes to collision, pathing, attack timing, or the guard. No additional art needed.
- scripts/dungeon_lighting.gd draws a dark layer and additive pools from one shared pixel texture at z=-1, below Perry, enemies and warnings. This avoids darkening the HUD or actor sprites. No light occlusion or cast shadows. The ambient tint changes by scene; boss light changes with phase. Active shops, shrine choices, gates and revealed premium chests have colored light.
- Settings > Lighting: 0-100% (default 85%, zero disables the lighting layer). Effects > Steady light keeps the ambient, player, torch and landmark lighting without flicker, drifting dust or combat lights. Dynamic light adds the effects, including ability flashes. Settings persist across runs. Default budgets: 40 on-screen projectile pools, one per 24px cell, 20 enemy pools and 10 flashes. Projectiles and effects themselves are never culled by these budgets.
- tests/lighting_test.gd covers settings persistence, steady/off modes, vault discovery, paused animation, effects cleanup, both trials, boss and home transitions. For rendered budget checks append `-- capture` on a scratch copy without --headless. Verified at 960x540 and 1152x648. Playtest tier-10 visual clarity, torch strength and frame time on target hardware before tuning.

## Phase 13. Three-depth descent

| Depth | Regular roster | First arena | Second arena | Boss |
|---|---|---|---|---|
| Catacombs | Slime, frog, beaver | 3 waves | 5 waves | Ooze |
| Hollow Keep | Original roster plus imps | 4 waves + Ooze | 6 waves + 2 Oozes | Mage |
| Inferno | Imps and brutes only | 5 waves + Ooze and Mage | 7 waves + 2 Oozes and 2 Mages | Demon |

- The first two bosses open a marked descent gate. New layout, lighting, encounters, seals, map and loot per depth. Keep the build, class, HP, XP, ammo, coins, shrine pacts, clock, difficulty and records across depths. Only the Demon awards victory and starts demon-only overtime. Six seals across one completed run.
- scripts/run_director.gd adds waves and spawns separated, lower-HP arena guardians with local bars. The last guardian unlocks the exit. scripts/boss_enemy.gd controls three phases per boss: venom sweeps, charges and spirals; marked ice strikes and fire fans; fire rings, charges and rotating storms. scripts/descent_frames.gd caches sprite sets for the three classes, demons and bosses.
- tests/descent_test.gd shortens regular waves and simulates kills to exercise reverse door order, guardian counts, boss sight, ice and ring attacks, physical descent gates, continuity and victory. Append `-- capture` on a rendered scratch copy to inspect the sprites. This is not a full difficulty playtest.

## Handoff and verification

Run tests from the Godot project root using `godot --headless --path . --script res://PerryParry/tests/<name>.gd` with the installed engine executable. Check the log for script errors and the final failure count, not just the process exit code.

| Area | Last reported result before this documentation pass |
| --- | --- |
| Combat and upgrades | `combat_upgrade_test`: 151 checks; `upgrade_flow_test`: 44 checks passed |
| Maze | `dungeon_test`: 256 layout checks plus navigation on a sample map and simulated arena/boss transitions passed; not 256 full playthroughs |
| New features | `boss_phases_test` (14 checks, including Perry reflecting a core and a storm) and `expansion_test` (menu, class stats, profile, settings persistence and invalid config, reload, pause, hitstop, map, chest, role integration). Rendered at 1152x648 including 75% and 110% HUD. See the shutdown and visual verification notes below. |
| Navigation | `navigation_test`: all 16 checks passed including rotated rooms and destructible rebakes. Use the normal bake delay and wait for map publication. All five `doorway_test` scenarios passed. |

For future playtests, record the seed, player level, AI tier, room or scene, equipped upgrades, exact input sequence and expected versus observed result. Mark work complete only after its relevant checks.
