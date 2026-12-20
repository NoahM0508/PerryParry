# AGENTS.md — Perry Parry (Godot 4.x / GDScript)

## Token & Execution Rules (Mandatory)
- **Single-agent only:** Do NOT spawn subagents or parallel exploration tasks.
- **No blind directory scans:** Use the Project Map below. Only read files directly relevant to the task.
- **Skip binary/serialized bloat:** NEVER read `.tscn`, `.tres`, `.import`, `.uid`, `.png`, `.wav`, `.ogg`, or `.godot/` files unless the user explicitly names a specific `.tscn`/`.tres` file to inspect.
- **Concise output:** Output minimal code diffs or changed functions only. Do not write long summaries or recap existing architecture unless asked.
- **Targeted testing:** Run only the specific test script(s) for the system modified. Do not run the full test suite, Web export, or `-- capture` unless explicitly requested.

## Repo Layout & Paths
- Repo root contains `project.godot`. All game files live under `PerryParry/` (`res://PerryParry/...`).
- **Start / Restart Scene:** `res://PerryParry/scenes/generated_dungeon.tscn` (Main Menu: `main_menu.tscn`, Trials: `arena_room_1.tscn`, `arena_room_2.tscn`, Boss: `boss_arena.tscn`).
- **TileMap Layer Order (Do Not Reorder):** `backdrop`, `floor`, `walls`, `entrance` (+ draw-only `FloorProps`).
- **Active Roadmap & Rules:** `PerryParry/PROJECT_CONTEXT.md` (read only when checking phase specs or updating completed items).
- **Historical Phases 1–14:** `PerryParry/ARCHIVE_NOTES.md` (do not read unless researching older baseline systems).
- **Art/Audio Specs:** `PerryParry/ART_AND_AUDIO_BACKLOG.md`

## Core Scripts Map (`PerryParry/scripts/`)
- `Perry.gd` — Player controller, movement, dash (0.10s protection, Dash Strike +25% reach), active parry arc (60°–160°), HP/shield/armor.
- `UpgradeManager.gd` — Autoload singleton: player/parry/core decks (45 cards, 21 Player, 15 Parry, 9 Core), `ONE-TIME` offer badges, unseen-card reroll priority, run state, `user://build.cfg`, `user://records.json` persistence.
- `SettingsManager.gd` — Autoload singleton: `user://settings.cfg` (audio buses, display rollback, HUD scale 75–130%, zoom 65–150%, lighting, input remaps).
- `base_enemy.gd` — 6-state enemy FSM, wind-up warnings (`0.32s` default), dodging, shot leading, cover/healing rules (healing requires cover).
- `enemy_roles.gd` & `enemy_loadouts.gd` — Slime, frog skirmisher, beaver sentry, elites (Warden/Tempest), AI tier equipment rules.
- `boss_enemy.gd` — 3-phase boss state machines (Ooze, Mage, Demon); parry reflections preserve boss projectile sprites/textures.
- `run_director.gd` — Depth progression (Catacombs -> Hollow Keep -> Inferno), arena waves, guardians, overtime spawns, corridor patrols (9 routes, max 4 active).
- `trap_room.gd` — Phase 17/17.1 trap rooms (Ossuary spikes, Flooded Archive pools, Furnace vents; 0.9s red warning + `!`, disarm plate hidden under breakable block).
- `weapon.gd` — Firing, recoil, reload timers, 17-weapon roster, Mythic `hit_effect` triggers.
- `dungeon_details.gd` & `dungeon_lighting.gd` — Seeded landmarks, torches, z=-1 pixel lighting layer.
- `mastery.gd` & `run_records.gd` — Class mastery ranks 1–5, milestones, lifetime records.

## Hard Design Constraints (Never Violate)
1. **New Upgrades Require Explicit Approval:** Never create or implement a new upgrade card/resource without presenting idea, effect, scaling, tradeoffs, and interactions, and getting explicit Yes/No + requested tweaks first.
2. **No Generated Art or Music:** Human-made assets only (Kao's dungeon pack / existing `PerryParry/assets/`).
3. **Gameplay & Clarity First:** Keep visuals subordinate to telegraph timing, projectile readability, and collision.
4. **State Persistence:** Never mutate `user://records.json`, `user://build.cfg`, or `user://settings.cfg` during tests (tests must use temporary profiles).

## Verification Command
Run from repo root (`project.godot` directory):
```bash
XDG_DATA_HOME="$(mktemp -d)" tools/godot-checked.sh --script res://PerryParry/tests/<test_name>.gd
```
- **Available Tests (`PerryParry/tests/`):** `combat_upgrade_test.gd`, `upgrade_flow_test.gd`, `dungeon_test.gd`, `navigation_test.gd`, `doorway_test.gd`, `backtrack_test.gd`, `difficulty_test.gd`, `boss_phases_test.gd`, `expansion_test.gd`, `polish_test.gd`, `playtest_tuning_test.gd`, `run_balance_test.gd`, `vault_loot_test.gd`, `encounter_test.gd`, `stability_test.gd`, `controller_test.gd`, `lighting_test.gd`, `descent_test.gd`, `records_test.gd`, `mastery_test.gd`, `class_abilities_test.gd`, `respawn_test.gd`, `environment_test.gd`, `patrol_test.gd`, `run_insights_test.gd`.
- Always check logs for script errors and the final failure count, not just exit code `0`.
