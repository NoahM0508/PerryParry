# Combat upgrades | Phase 18

The catalog contains 21 Player, 15 Parry and 9 Core cards. All support at least five ranks. Each pick adds exactly one rank. UpgradeData.bonus_for supplies the separate rarity-weighted amount. The 25 cards below use five equal steps from Common to Mythic. Secondary effects use the same interpolation before caps. Fractional ammo, pierce and bounce totals roll their remainder once per event.

## Revised five-rank cards

| Card | Common to Mythic per pick | Rules |
| --- | --- | --- |
| Bullet Vortex | 24-48px | 96px base, 240px cap. Speed starts at 480px/s for one Common and caps at 720. Walls block the pull. |
| Chronoshift | 0.25-0.50s | Up to 1.8s. Slow grows from 40% to 65% within 240px. Only the stronger of Wake and Chronoshift applies during overlap. |
| Crit Overload | 0.4-0.8s and 25-50 percentage points | Caps at 4s and 100% chance. |
| Explosive Retaliation | 20-45 damage | Shooter-centered radius of 72px plus 12 per rank, capped at 140. |
| Shockwave | 10-25 damage | 80px plus 10 per rank, capped at 135. Push and 1.5s stun. Bosses resist further stuns and freezes for two seconds after stun. |
| Dash Strike | 12-30 damage and 5-10% exposure | 20% base exposure for 3s, capped at 50%. Rank one grants 25% more reach and 0.10s extra protection once. |
| Berserker | 15-35% fire rate | Below 40% HP, fire rate caps at +120%. Movement gains 20% plus 5% per rank and reload speed gains 30% plus 10% per rank. |
| Overclocked Chamber | 0.5-1.2x extra crit and 8-15% reload cut | Last-round crit bonus caps at 4x. Empty reload reduction starts at 25% and caps at 75%. |
| Demolitionist | 15-35 XP | Wall damage multiplier is 2 plus rank. Debris scales with accumulated XP from 15 damage in 48px to 45 in 96px. |
| Kinetic Battery | 0.5-1.5 rounds | Caps at magazine capacity. Restored rounds cancel reload. Deflections cut remaining firing cooldown by 5% per rank once per firing cycle. |
| Ricochet | 0.5-1.5 bounces and 10-20% damage | Five bounces total. Damage gains add up to 60% of original damage. Shards cannot bounce or split again. |

## New five-rank cards

| Deck | Card | Primary gain and cap | Secondary effect |
| --- | --- | --- | --- |
| Player | Slipstream Wake | 10-22% enemy slow, max 60 | Trail lasts 0.6s plus 0.15s per rank. Shots slow 8-16%, max 45%. |
| Player | Volatile Mag | 18-40 damage, max 200 | Empty blast radius is 56px plus 8 per rank. Reload movement gains 12-25%, max 50%. |
| Player | Quickdraw | 12-24% reload speed, max 75 | Completed reloads grant 10-20% fire rate for 1.2s, max 60%. |
| Player | Velocity Rounds | 12-25% projectile speed, max 80 | Range gains 10-20%, max 60%. |
| Player | Steady Aim | 10-20% spread cut, max 60 | Crit gains 4-9 percentage points, max 30. |
| Player | Second Wind | 6-12% dash cooldown cut, max 35 | Mitigate 10-20% for 0.8s after dash, max 45%. |
| Player | Scavenger | 45-90px pickup reach, max 300 | 5-12% chance of double XP and a bonus dungeon coin on the shard, max 35%. Ordinary kill coins remain automatic. |
| Parry | Riposte Capacitor | 30-70% damage, max 250 | A catch charges the entire next trigger. Add 0.5-1.5 pierce, max 3. |
| Parry | Aegis Feedback | 12-28 damage, max 140 | Perfect catches interrupt warnings within 64px plus 8 per rank. |
| Parry | Counterforce | 18-40% damage, max 140 | Reflections push 8-16px, max 48px. |
| Parry | Hair-Trigger Guard | 8-16% recovery cut, max 45 | Shortens missed parry recovery. Successful catches already reset cooldown. |
| Parry | Momentum Guard | 12-25% speed, max 60 | Speed lasts 1.5s. Refund 0.15-0.35s of dash cooldown, max 1s. |
| Parry | Ironclad Guard | 10-20% mitigation, max 60 | Mitigation applies during guard. Bank 2-5 shield per catch, max 25 until spent. |
| Parry | Shatter Guard | 6-14% vulnerability, max 35 | Reflections refresh the mark for 2s plus 0.2s per rank. |

## Automatic synergies

Both named cards must reach rank three. Active names appear beside the cooldowns and use no slots.

| Synergy | Pair | Effect |
| --- | --- | --- |
| Prism Ricochet | Ricochet + Focus Beam | One extra reflected bounce within cap. Steer up to 12 degrees toward the nearest enemy after bouncing. |
| Event Horizon | Bullet Vortex + Chronoshift | Slow on entry and pull within 120px for 0.3s after success. |
| Supercharged Round | Riposte Capacitor + Overclocked Chamber | All charged last-round pellets crit. |
| Tempest Dash | Dash Strike + Slipstream Wake | 20% wider trail and 1.5x strike damage against wake-slowed enemies. |
| Flash Reload | Volatile Mag + Quickdraw | The blast clears hostile shots in range. |
| Bastion Pulse | Aegis Feedback + Shockwave | Perfect catches combine damage in the larger radius plus 24px. Interrupts grant Guardian 3 shield or others 4 HP. |
| Siphon Rounds | Kinetic Battery + Shatter Guard | Restored ammo fires first and deals 15% extra against marked targets. |

## Existing Upgrade Audit

| Upgrade | Result |
| --- | --- |
| Armor | Flat reduction applied before health loss, minimum damage zero. Absorption does not heal. |
| Damage Buff (shared Core) | Adds flat damage to weapons, reflected shots, parry area attacks and Dash Strike. Copies inherit the computed damage without applying the bonus again. |
| Evasion | Fixed a unit mismatch while preserving the existing diminishing-returns design. UpgradeManager stores rating / 100, so the curve's denominator uses 0.5 rather than 50. A 2.5-rating pick gives about 4.76% effective dodge chance; 50 rating gives 50%. Finite rating never guarantees invulnerability. The card now explicitly describes rating. |
| Attack Speed | Fire-rate scaling retained; matching magazine scaling added. Capacity rounds upward and grants at least one additional round per purchased rank. New weapons receive their wielder before initialization. |
| Life Steal | Enemy death now awards healing once to the actual killer, including explosion, shockwave, dash, shrapnel and reflected kills. Repeated hits on dead enemies and destroyed walls cannot farm healing. |
| Max HP | Rebuilds add the capacity delta once. Removing upgrades clamps current HP to the new maximum without resurrecting a dead player. |
| Movement Speed | Flat speed bonus retained; normal movement combines it with combo speed and live Berserker state. |
| Passive Regen | Fractional healing accumulates into whole HP. Full/dead players do not accumulate a healing bank. |
| Bullet Duplication | Fixed lost non-exported runtime state from `Node.duplicate()`. Copies preserve damage, speed, owner, piercing and ricochet. Copies cannot grant additional parry rewards. Spread remains bounded. |
| Heal on Deflect | Flat heal on successful deflection only, once per projectile, capped at max health. |
| Window Extension (shared Core) | +0.08s and +8 degrees of guard width per effective power rank, capped at 160 degrees of coverage. Active windows now freeze during upgrade pauses. |
| Parry Accuracy / Focus Beam | Narrows reflected-shot spread by 6 degrees per effective rank to straight shots at 10. Fixed the old 60-degree spread being sampled as +/-60 (120 total). Adds +25% reflected speed and +20% reflected damage per effective rank, capped at rank 10 for these combat bonuses. Existing bonus parry XP beyond rank 10 remains. Never narrows the catching cone. |

All 45 resources have rarity and rank checks. The original 25 non-class resources also have individual rebuild and reset checks. See class_abilities_test.gd for the six class-specific cores. Rank counts and rarity-weighted bonus dictionaries remain separate. New effects reset with CombatStats and flow through the existing run-state persistence; fresh player resources are duplicated to prevent accidental resource sharing.

## Shared Combat Fixes

- Projectiles use swept body collision queries as well as overlap callbacks, with per-target hit tracking. Fast projectiles cannot skip walls/targets; a projectile's simultaneous callbacks cannot apply damage twice.
- Fast hostile segments are checked against the active directional cone before reaching Perry. Rear shots still bypass the guard.
- Normal projectiles and boulders now share damage attribution, piercing, ricochet, duplication and shrapnel behavior. Boulders retain their 2x reflected damage bonus and 5s lifetime without reversing the cursor-aimed direction.
- The current successful parry increments the combo before its damage is calculated, so the first stack actually grants its +15% damage.
- Enemy status timers tick in gameplay time. Stun stops AI movement, firing, healing and boss throws. Chronoshift slows combat actions locally and expires without changing base stats.
- Boss weapon references are optional, matching the existing weaponless boss scene.
- Weapon refreshes clamp ammunition to capacity; repeat initialization cannot connect timer signals twice. Reload boosts are consumed and cannot become permanent.

## Files and Integration

New resources live under `resources/Upgrades/Player/` and `resources/Upgrades/Parry/`. They are discovered by UpgradeManager automatically, including `.tres.remap` entries in exports. Existing icons are temporary placeholders for your art pass.

`scripts/combat_effects.gd` is a small shared damage-attribution/spawn helper. Enemy and destructible `receive_damage(amount, source)` methods accept an explicit attacker; existing `take_damage(amount)` callers remain compatible. Projectiles snapshot their fired/reflected combat properties.

No scene nodes, autoloads or input actions need to be added manually.

## Verification

From the directory containing `project.godot`:

```powershell
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/combat_upgrade_test.gd
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/upgrade_flow_test.gd
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/class_abilities_test.gd
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/navigation_test.gd
```

Combat suite runs 607 checks using actual player, enemy, weapon, projectile, wall and boss scenes. Existing upgrade-flow, doorway/firing-line and navigation suites are regression coverage. For a rendered card preview, omit `--headless`, add `--rendering-method gl_compatibility` and append `-- capture`; it writes `perry-combat-cards.png` in the system temp directory.

Environment certificate warnings and the pre-existing enemy weapon initialization message can appear in headless runs. Neither indicates a failed assertion; script errors and failed checks must still be investigated.

## Your Playtest / Art Pass

- Try Battery while reloading, and verify restored rounds feel useful without removing the firing cooldown.
- Pair Focus Beam, Duplication and Shrapnel in an arena; tune damage, projectile counts and performance in an extended run. Existing rarity multipliers can produce very strong builds and are not claimed balanced by unit tests.
- Dash through a pack, shoot a vulnerable target, then dash at a wall to verify the intended collision feel.
- Break a destructible with Demolitionist, and check the bonus XP pickup.
- Replace reused icons and add preferred sound/VFX cues. No new audio or animation assets were generated.
