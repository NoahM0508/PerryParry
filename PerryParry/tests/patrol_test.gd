extends "res://PerryParry/tests/dungeon_test.gd"

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	manager.dungeon = {"seed":42, "dead":{}, "broken":{}, "seals":{}, "cache":false}
	change_scene_to_file(MAZE)
	await scene_changed
	var d = current_scene
	d.set_physics_process(false)
	var hero = d.perry
	hero.set_physics_process(false)
	var start: Vector2i = d.rooms[Vector2i.ZERO].center
	d._update_patrols(start)
	check(d.patrols.is_empty(), "spawn is quiet")
	var routes: Dictionary = d.patrol_routes.duplicate(true)
	check(routes.size() > 9, "nine routes with extra sentries in long halls")
	for key in routes:
		for point in routes[key]:
			var tile: Vector2i = d.tiles.local_to_map(point)
			check(d.floor_cells.has(tile) and not d.wall_cells.has(tile), "walkable patrol route")
			for room in d.rooms.values():
				for rect in d.TEMPLATES[room.variant].floors:
					check(not rect.has_point(tile - room.center), "route outside chamber")
	var spot: Vector2i = routes.keys().back()
	d.patrol_routes = {spot:routes[spot]}
	hero.position = d.tiles.map_to_local(spot)
	d._update_patrols(spot)
	check(d.patrols.is_empty(), "no ambush on top of player")
	var approach := spot + Vector2i.RIGHT * 18
	hero.position = d.tiles.map_to_local(approach)
	hero.get_node("Camera2D").force_update_scroll()
	d._update_patrols(approach)
	check(d.patrols.has(spot), "approach starts a patrol")
	if d.patrols.has(spot):
		var foe = d.patrols[spot]
		var origin: Vector2 = foe.position
		await create_timer(0.25).timeout
		check(foe.position.distance_to(origin) > 4, "patrol walks before contact")
		foe.die()
		d._update_patrols(approach)
		check(d.patrols.is_empty() and manager.dungeon.dead.is_empty(), "not a room defender")
		change_scene_to_file(MAZE)
		await scene_changed
		d = current_scene
		check(routes == d.patrol_routes, "routes stable on return")
		check(d.run.patrol_dead.has(spot), "clears persist across scene changes")
	print("Patrol failures: ", failures)
	quit(1 if failures else 0)
