# Doorway and Firing Behavior

Regular enemies at every tier now clear narrow passages before settling into combat when an open, reachable firing position is available. Forward/side probes detect the passage; nearby allies' positions and destinations are considered when choosing a spaced destination. No doorway markers or scene changes are required.

Awareness rays ignore allied bodies but respect environment walls. Firing checks include walls and allies, account for the muzzle and each shotgun pellet's direction, and add a small projectile-width margin. A blocked shot consumes no ammunition or attack cooldown. This is a pre-shot check, not a guarantee against an ally walking into a projectile already in flight.

Destination reservations end on arrival or when leaving the attack state. Higher tiers retain their strafing and retreat behavior. Position selection retries periodically when blocked. An enemy in a corridor without an available open firing position continues toward Perry, then may hold its position at close range rather than endlessly walking into the player.

Tuning exports on `base_enemy.gd`:

- `firing_position_spacing`: 44 pixels between chosen positions and allies.
- `doorway_half_width`: 44-pixel side probes, also checked 24 pixels ahead/behind.
- `firing_position_interval`: 0.4-second destination reevaluation.

## Verification

The doorway tests use the real enemy scene, real navigation baking, and physics movement. Run scenarios in separate engine processes to isolate navigation-server state between fixtures:

```powershell
foreach ($scenario in @('tier1', 'tier2', 'tier3', 'tier10', 'shots')) {
    & 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/doorway_test.gd -- $scenario
}
```

Also run `navigation_test.gd` for corner routing, cover and destructible-wall regression coverage. Existing weapon initialization messages may appear in the test fixtures before the enemy equips its weapon.

In gameplay, draw several enemies through a doorway, stand within firing range, and watch the front enemy move through the opening while followers find separate firing positions. Stand behind one enemy relative to another: the second should remain aware of Perry but reposition or withhold fire while its teammate blocks the shot.
