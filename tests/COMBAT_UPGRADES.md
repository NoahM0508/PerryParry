# Combat Upgrades and Audit

Implemented against the latest game-design blueprint: 10 new resources, plus Focus Beam in Parry Accuracy, stun in Shockwave, and magazine capacity in Attack Speed. No art, audio, or menu redesign is required to use them.

## New Upgrades

| Upgrade | Pool / ranks | Implemented behavior |
| --- | --- | --- |
| Kinetic Battery | Parry / 2 | Each successful deflection restores 1 round per point, capped at magazine capacity. Restored ammunition cancels an in-progress reload; the ordinary firing cooldown still applies. |
| Bullet Vortex | Parry / unlock | During the active window, pulls hostile projectiles within 120px toward the aimed guard at 480px/s. Wall checks prevent pulling through solid geometry. Pulling alone awards no parry rewards. |
| Chronoshift | Parry / unlock | Successful deflections slow enemies and hostile projectiles within 240px by 50% for 0.5s. Refreshes rather than stacking multiplicatively. Slows movement, attack cooldowns and boss throws; no global time-scale changes. Animation/audio and ordinary heal/reload timers are not globally slowed. |
| Ricochet | Player / 2 | Adds one wall bounce per point to fired and reflected projectiles. Uses collision normals; total traveled distance still limits range. |
| Shrapnel Rounds | Player / 6 | First impact emits two shards dealing 15% of that projectile's damage. Each point beyond the first adds 5 percentage points, capped at 100%; 4 points add a third shard. Shards cannot split, pierce or ricochet again and do not re-hit the original target. |
| Dash Strike | Player / unlock | Dashes travel 25% farther in the same time and grant 0.10s more invulnerability. They pass through enemies but still collide with walls. Hits each enemy at most once per dash for 15 base damage and 32px collision-aware knockback, then applies +30% incoming damage for 3s. |
| Heavy Caliber | Player / 20 | Adds one additional enemy pierce per point to shots and reflections. Walls do not count as pierceable enemies. |
| Berserker | Player / unlock | Strictly below 40% HP: +35% move speed, +25% fire rate and +50% reload speed. Uses current health; healing removes the bonus. Reload duration is sampled when reloading starts. |
| Overclocked Chamber | Player / unlock | Last round adds 1.0 to the critical damage multiplier if it crits; it does not guarantee a critical hit. A 2x critical becomes 3x. Emptying the magazine also reduces that upcoming reload's duration by 40%, once. All pellets from the last shotgun round qualify. |
| Demolitionist | Player / unlock | Player-attributed attacks deal 3x damage to destructible walls. A lethal player demolition hit creates exactly one bonus 20-XP shard. Walls do not count as enemy kills. |

Battery, Ricochet, Heavy Caliber and Shrapnel grant +1 / +1.5 / +2 / +2.5 / +3 / +3.5 points by rarity. Pick limits count cards, not points. Half points stack; a remaining half gives a 50% chance of one extra bounce, pierce or restored round per projectile or deflection. Shrapnel uses fractional damage directly before final rounding. Each one-time unlock stays at level 1, but its effect improves with rarity. The behavior tables describe Common values. Each rarity above Common adds one step, up to five steps at Mythic:

| Upgrade | Scaled effect | Common | Step | Mythic |
| --- | --- | ---: | ---: | ---: |
| Crit Overload | Crit duration | 1s | 0.2s | 2s |
| Explosive Retaliation | Blast damage | 30 | 6 | 60 |
| Shockwave | Wave damage | 12 | 3 | 27 |
| Bullet Vortex | Pull range | 120px | 12px | 180px |
| Chronoshift | Slow duration | 0.5s | 0.1s | 1s |
| Dash Strike | Hit damage | 15 | 5 | 40 |
| Berserker | Fire rate bonus | 25% | 5 points | 50% |
| Overclocked Chamber | Final-round reload time reduction | 40% | 5 points | 65% |
| Demolitionist | XP per destroyed wall | 20 | 5 | 45 |

The combat suite checks all 31 cards at all six rarities for increasing stat power and one pick per level. Caps, random fractional procs and rounding can still limit individual outcomes.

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
| Crit Overload | Successful deflection grants +50 percentage points of critical chance for 1s; total chance clamps to 100%. Expiration removes it. |
| Bullet Duplication | Fixed lost non-exported runtime state from `Node.duplicate()`. Copies preserve damage, speed, owner, piercing and ricochet. Copies cannot grant additional parry rewards. Spread remains bounded. |
| Explosive Retaliation | Explosion remains centered on the original shooter when available, otherwise the parried projectile. Damages enemies within 80px for 30 base damage and now credits kills correctly. |
| Heal on Deflect | Flat heal on successful deflection only, once per projectile, capped at max health. |
| Shockwave | Existing 90px radius, 12 base damage and 32px push retained; now stuns for 1.5s, including preventing boss throws. |
| Window Extension (shared Core) | +0.08s and +8 degrees of guard width per effective power rank, capped at 160 degrees of coverage. Active windows now freeze during upgrade pauses. |
| Parry Accuracy / Focus Beam | Narrows reflected-shot spread by 6 degrees per effective rank to straight shots at 10. Fixed the old 60-degree spread being sampled as +/-60 (120 total). Adds +25% reflected speed and +20% reflected damage per effective rank, capped at rank 10 for these combat bonuses. Existing bonus parry XP beyond rank 10 remains. Never narrows the catching cone. |

The 25 non-class resources have apply/rebuild/reset checks. See class_abilities_test.gd for the six class-specific cores. Rank counts and rarity-weighted bonus dictionaries remain separate. New effects reset with CombatStats and flow through the existing run-state persistence; fresh player resources are duplicated to prevent accidental resource sharing.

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
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/navigation_test.gd
```

Combat suite: 124 assertions using actual player, enemy, weapon, projectile, wall and boss scenes. Existing upgrade-flow, doorway/firing-line and navigation suites are regression coverage. For a rendered card preview, omit `--headless`, add `--rendering-method gl_compatibility` and append `-- capture`; it writes `perry-combat-cards.png` in the system temp directory.

Environment certificate warnings and the pre-existing enemy weapon initialization message can appear in headless runs. Neither indicates a failed assertion; script errors and failed checks must still be investigated.

## Your Playtest / Art Pass

- Try Battery while reloading, and verify restored rounds feel useful without removing the firing cooldown.
- Pair Focus Beam, Duplication and Shrapnel in an arena; tune damage, projectile counts and performance in an extended run. Existing rarity multipliers can produce very strong builds and are not claimed balanced by unit tests.
- Dash through a pack, shoot a vulnerable target, then dash at a wall to verify the intended collision feel.
- Break a destructible with Demolitionist, and check the bonus XP pickup.
- Replace reused icons and add preferred sound/VFX cues. No new audio or animation assets were generated.

The procedural-room, multi-phase boss and settings milestones remain future work. This change does not implement the older superseded upgrade proposals (such as Quickdraw or Emergency Discharge) outside the latest blueprint.
