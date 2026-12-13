# Upgrade Selection Flow

## Implemented

- Clicking a card selects it without applying it. The chosen card is outlined; alternatives dim.
- Confirm Upgrade is disabled until a card is selected. Selection can be changed freely.
- Left/right arrows or the gamepad D-pad select cards. Enter, Space, or gamepad accept selects a focused card first, then confirms it on a separate press. Tab/up/down can move focus to the action buttons.
- Reroll redraws up to three cards and clears selection. The run starts with one reroll, shared between player and parry rewards and retained through arena transitions. A new run resets it.
- A reroll prefers cards not shown in the previous offer. Smaller eligible decks may repeat cards; a truly empty deck never spends a token.
- Skip consumes the pending reward and heals Perry by 25 HP, capped at max HP. It does not grant XP or an upgrade. Empty decks still allow skipping.
- Opening/closing and held-key repeats cannot apply a reward twice. Pending player/parry rewards stay paused until the queue completes. Completed screens are freed.
- Offers respect `PlayerUpgrades.max_upgrade_slots`, contain distinct IDs, and exclude maxed or already-owned non-repeatable cards. Confirmation revalidates eligibility and current level.
- Crit Overload, Explosive Retaliation and Shockwave are now marked non-repeatable because their current effects are boolean unlocks. Existing saved bonuses are preserved.
- Parry Accuracy's existing unlimited progression is preserved via `UpgradeData.uncapped`; its extra parry-XP benefit above accuracy 10 is unchanged. Finite cards obey `max_level`; rarity still increases bonus strength rather than the pick count.
- Upgrade screens render above the HUD and block clicks through the modal background. Perry hides the HUD for the reward queue and restores its prior visibility afterward. No art/audio redesign was done.

## Tuning and Integration

`UpgradeManager.starting_rerolls` defaults to 1. `skip_heal_amount` defaults to 25 (flat HP, not a percentage). These are exported on the existing autoload script.

New action nodes are in `scenes/upgrade_screen.tscn` under `ColorRect/CenterContainer/VBoxContainer/Actions`: `Reroll`, `Confirm`, and `Skip`. They can be skinned in the editor without changing the logic. No manual node wiring is required.

`upgrade_selected(card_data)` remains confirmation-only. `upgrade_finished(skipped)` resolves both confirmation and skip; Perry awaits it and handles healing/stat rebuilds. The screen restores the pause state it inherited; Perry owns the pause across a multi-reward queue.

Future boolean unlocks should set `repeatable = false`. Only deliberately unlimited progression should set `uncapped = true`.

## Verification

Run from the directory containing `project.godot`:

```powershell
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/upgrade_flow_test.gd
```

The tests exercise deck limits, duplicate IDs, rarity, stale cards, reroll spending/reset, real keyboard/gamepad events, screen states, empty decks, and the actual Perry scene's mixed player/parry queue, health cap and scene persistence. Success ends with `Upgrade tests finished: 0 failure(s)`.

For rendered snapshots, omit `--headless`, add `--rendering-method gl_compatibility`, and append `-- capture`. Images are written to the system temp directory as `perry-upgrade-selection.png` and `perry-upgrade-real-cards.png`.

In gameplay, earn an upgrade, switch your selection, reroll, and confirm. On another reward, skip while injured. Earn multiple levels at once and check that combat remains paused between screens.

## Still on the Roadmap

The upgrade-selection/backend portion and the new combat upgrades are implemented. See `COMBAT_UPGRADES.md` for the effect catalog, existing-upgrade audit and playtest checklist. Procedural rooms, the multi-phase boss rework, settings and the art/audio pass remain on the roadmap.
