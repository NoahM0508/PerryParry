# Navigation Milestone

## Setup already included

- `lvl_1`, both trial arenas, and `boss_arena` contain `LevelNavigation`.
- Regular `Enemy.tscn` instances have a `NavigationAgent2D`.
- Navigation is baked from used square tiles and environment colliders on physics layer 1. Empty tile space is excluded. Legacy `TileMap` and `TileMapLayer` are supported.
- The 14-pixel mesh clearance accommodates regular enemies; it is not sized for the enlarged boss.
- Chasing uses waypoints. Existing attack strafing/backing away remains active in visible combat. Elite flanking checks clearance before moving directly.
- Cover selection rejects unreachable or exposed positions. Optional `Marker2D` nodes in the `Cover` group can guide placement; enemies also sample nearby shelter automatically. Enemies heal only after arriving at cover.
- Broken walls queue a debounced asynchronous rebuild after their collision is disabled. The previous mesh remains available during baking. Parsing scene geometry still happens on the main thread.

## Future modular rooms

Place the region under the level root and instance tiled rooms beneath that same root. The default `geometry_root_path = ".."` includes those rooms in a shared bake, including translated/rotated room tiles and colliders. Call `request_rebake()` after adding/removing rooms or changing blocking geometry. This shared-root setup avoids gaps between independently inset room meshes. Separate streamed region seams will need explicit portal/chunk integration when procedural generation is implemented.

For a standalone room, place the same region under its room root. Keep region scale at 1; clearance is expressed in region coordinates. Square tile grids are assumed. `Cover` markers should indicate standing positions, not centers of solid objects.

## Automated checks

After the project has been imported in Godot, run from the project root:

```powershell
& 'G:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --script res://PerryParry/tests/navigation_test.gd
```

Use normal engine timing, not `--fixed-fps`: accelerated frame loops can outrun asynchronous navigation-server synchronization. The test exercises real physics movement around a corner, unreachable-cover rejection, arrival before healing, destructible-wall opening and traversal, transformed room coordinates, and real tile geometry in all four levels. Inspect output for script errors as well as the final failure count.

## Playtest

1. In `lvl_1`, let an enemy see Perry, then move behind a wall/corner. The alerted enemy should follow the corridor.
2. Reach AI tier 5 or higher (24 kills), damage an enemy below 30% HP, and watch it travel to shelter before healing. If no reachable shelter exists within 320 pixels, it stays in place and fires when it can see Perry.
3. Break a barricade on an alerted enemy's route. After the short rebuild delay, it should use the opening.
4. Enter both arenas and confirm enemies still chase, strafe, fire, and clear waves.

Initial idle enemies still need to spot Perry (arenas activate them automatically). This milestone does not make all dungeon enemies aware of Perry through walls, implement crowd avoidance, or change the boss attack design.

Implementation follows Godot's navigation geometry and asynchronous baking APIs: https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationmeshes.html
