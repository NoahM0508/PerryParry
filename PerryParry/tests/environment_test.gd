extends "res://PerryParry/tests/dungeon_test.gd"

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	var planner = load(MAZE).instantiate()
	for value in range(256):
		planner.rooms = Layout.generate(value)
		planner.used_seed = value
		planner.floor_cells.clear()
		planner.shortcut_cells.clear()
		planner._plan_encounters(1 + value % 3)
		planner._plan_floor()
		check_routes(planner, value)
		check(planner.vaults.size() == 2, "two vaults, seed %d" % value)
		check(not planner.encounters.has(planner.landmark_pos) and not planner.rewards.has(planner.landmark_pos), "unclaimed room")
		var room: Dictionary = planner.rooms[planner.landmark_pos]
		var template = planner.TEMPLATES[room.variant]
		for cell: Vector2i in template.hazards + [template.plate]:
			check(not planner.shortcut_cells.has(room.center + cell), "unblocked traps")
	planner.free()
	for depth in range(1,4):
		manager.reset_run_state()
		manager.depth = depth
		manager.dungeon = {"seed":42,"dead":{},"broken":{},"seals":{},"cache":false}
		change_scene_to_file(MAZE)
		await scene_changed
		var d = current_scene
		d.set_physics_process(false)
		var player = d.perry
		player.set_physics_process(false)
		player.god_mode = false
		player.invincibility_timer = 0
		var traps = d.get_node("TrapRoom")
		traps.set_physics_process(false)
		var template = traps.room
		var center: Vector2i = d.rooms[traps.room_id].center
		check_routes(d, 42)
		check(not d.encounters.has(traps.room_id), "landmark does not displace encounters")
		check(d.pools.size() == (32 if depth == 2 else 0), "pool size")
		for cell in d.pools:
			check(not d.floor_cells.has(cell) and d.tiles.get_cell_source_id(cell) >= 0, "solid bank")
		var defenders = d._defender_cells(traps.room_id, template)
		for cell: Vector2i in template.hazards + [template.plate]:
			check(abs(cell.x) > 1 and abs(cell.y) > 1, "clear central paths")
			check(d.floor_cells.has(center+cell) and d.wall_cells.has(center+cell) == (cell == template.plate), "only the plate is covered")
			check(not defenders.has(cell) and not d.tiles.get_node("DungeonDetails").props.has(center+cell), "no spawns or props")
		player.position = traps.position
		await wait_nav(d)
		var map: RID = d.get_world_2d().navigation_map
		var deadline := Time.get_ticks_msec() + 5000
		while NavigationServer2D.map_get_closest_point(map, player.position) == Vector2.ZERO and Time.get_ticks_msec() < deadline:
			await physics_frame
		var goal: Vector2 = d.tiles.map_to_local(center + template.plate)
		check(traps.covered and NavigationServer2D.map_get_closest_point(map,goal).distance_to(goal) > 14, "switch blocked")
		for cell in d.pools:
			var point: Vector2 = d.tiles.map_to_local(cell)
			check(NavigationServer2D.map_get_closest_point(map,point).distance_to(point) >= 14, "pool excluded from navigation")
		traps._physics_process(0.01)
		traps._physics_process(0.6)
		var initial: int = player.health
		if depth == 3:
			traps._physics_process(0.31)
		if "capture" in OS.get_cmdline_user_args():
			player.hud.hide()
			var camera = player.get_node("Camera2D")
			camera.zoom = Vector2.ONE*1.15
			camera.reset_smoothing()
			camera.force_update_scroll()
			for i in range(5):
				await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_png(OS.get_temp_dir().path_join("perry171-%d.png" % depth))
			var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			print("Depth %d draw calls: %d" % [depth,draws])
			check(draws > 0 and draws < 500, "draw budget")
		var first: Vector2 = d.tiles.map_to_local(center + template.hazards[0])
		player.position = first.lerp(d.tiles.map_to_local(center + template.hazards[1]), 0.5)
		if depth != 3:
			traps._physics_process(0.2)
			check(player.health == initial and traps.phase == traps.Phase.WARNING, "warning is harmless")
		player.is_dashing = true
		traps._physics_process(0.12)
		check(player.health == initial and traps.phase == traps.Phase.ACTIVE, "dash through active traps")
		player.is_dashing = false
		traps._physics_process(0.01)
		var damaged: int = player.health
		check(damaged < initial, "active hazard hurts")
		player.invincibility_timer = 0
		traps._physics_process(0.01)
		check(player.health == damaged, "one hit per activation")
		traps._physics_process(0.5)
		check(traps.phase == traps.Phase.RECOVERY, "recovery")
		if depth == 1:
			# Real ticks, without moving or manually advancing the phase clock.
			traps.set_physics_process(true)
			player.set_physics_process(true)
			for i in range(390):
				await physics_frame
			player.set_physics_process(false)
			traps.set_physics_process(false)
			check(player.health == damaged - 16, "stationary seam takes exactly two more spike hits")
		player.position = goal
		traps._physics_process(0.01)
		check(traps.phase != traps.Phase.DISARMED, "covered plate cannot activate")
		player.position = traps.position
		var revision: int = d.get_node("LevelNavigation").revision
		for block in get_nodes_in_group("CombatCover"):
			if block.position == goal:
				block.take_damage(999)
		check(not traps.covered and d.run.broken.has(center + template.plate), "cover reveals switch")
		deadline = Time.get_ticks_msec() + 5000
		while d.get_node("LevelNavigation").revision == revision and Time.get_ticks_msec() < deadline:
			await physics_frame
		await wait_nav(d)
		# NavigationServer may publish the new map several ticks after the region bakes.
		while NavigationServer2D.map_get_closest_point(map, goal).distance_to(goal) > 2 and Time.get_ticks_msec() < deadline:
			await physics_frame
		var path := NavigationServer2D.map_get_path(map, player.position, goal, true)
		check(not path.is_empty() and path[-1].distance_to(goal) < 2, "path to revealed switch")
		player.position = goal
		traps._physics_process(0.01)
		check(traps.phase == traps.Phase.DISARMED, "plate disarms")
		change_scene_to_file(MAZE)
		await scene_changed
		traps = current_scene.get_node("TrapRoom")
		check(not traps.covered and traps.phase == traps.Phase.DISARMED and not traps.is_physics_processing(), "preserved on return")
		await wait_nav(current_scene)
	if "capture" in OS.get_cmdline_user_args():
		for scene in ["arena_room_1","arena_room_2","boss_arena"]:
			change_scene_to_file("res://PerryParry/scenes/" + scene + ".tscn")
			await scene_changed
			var map = current_scene.get_node("TileMap")
			var actor = current_scene.get_node("Perry")
			actor.hud.hide()
			actor.set_physics_process(false)
			actor.position = map.map_to_local(map.get_used_rect().get_center())
			var camera = actor.get_node("Camera2D")
			camera.zoom = Vector2.ONE * 0.6
			camera.reset_smoothing()
			camera.force_update_scroll()
			for i in range(6):
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("perry171-" + scene + ".png"))
	print("Environment failures: ", failures)
	quit(1 if failures else 0)
