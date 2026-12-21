extends SceneTree

const FX := preload("res://PerryParry/scripts/pixel_fx.gd")
var failures := 0
var settings
var player
var lights

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	if not ok:
		printerr("FAIL: ", title)
		failures += 1

func capture(title: String) -> void:
	for i in range(4):
		await process_frame
	if "capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + title + ".png")

func set_mode(value: int, quality: int) -> void:
	settings.values.Lighting = value
	settings.values.Effects = quality
	settings.apply_live()

func move_to(point: Vector2) -> void:
	player.global_position = point
	var camera = player.get_node("Camera2D")
	camera.reset_smoothing()
	camera.force_update_scroll()

func check_detail_budget() -> void:
	var terrain = lights.terrain
	check(terrain.trim.get_child_count() > 1, "trim is spatially partitioned")
	check(terrain.get_node("FloorProps").get_child_count() > 1, "props are spatially partitioned")
	if DisplayServer.get_name() != "headless":
		# One room should never submit the whole maze (formerly >2,000 WebGL calls).
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		check(draws > 0 and draws < 500, "visible room draw budget: %d" % draws)
		print("Room draw calls: ", draws)

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	settings = root.get_node("SettingsManager")
	var manager = root.get_node("UpgradeManager")
	settings.reset_defaults()
	var prefs := OS.get_temp_dir().path_join("perry-light-%s.cfg" % OS.get_process_id())
	set_mode(45,0)
	settings.save(prefs)
	settings.reset_defaults()
	settings.load_preferences(prefs)
	check(settings.values.Lighting == 45 and settings.values.Effects == 0, "settings saved")
	DirAccess.remove_absolute(prefs)
	settings.reset_defaults()
	manager.dungeon = {"seed":42, "dead":{}, "broken":{}, "seals":{}, "cache":false}
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	var maze = current_scene
	maze.set_physics_process(false)
	player = maze.perry
	player.set_physics_process(false)
	player.god_mode = true
	lights = get_first_node_in_group("DungeonLighting")
	check(lights != null and lights.dynamic and lights.visible, "lighting defaults")
	check(lights.terrain.torches.size() > 0, "sconces")
	move_to(maze.tiles.map_to_local(maze.rooms[Vector2i.ZERO].center))
	await capture("start")
	check_detail_budget()
	var point: Vector2 = lights.terrain.torches[0]
	move_to(lights.to_global(point) + Vector2(0,78))
	await capture("lit")
	check(lights.visible_torches.has(point), "torch in view")
	set_mode(0,1)
	await capture("unlit")
	check(not lights.visible and not lights.is_processing(), "off")
	set_mode(85,0)
	var old_time: float = lights.seconds
	await capture("steady")
	check(lights.seconds == old_time and lights.shot_count == 0, "steady light")
	set_mode(85,1)
	var before := get_node_count_in_group("Treasure")
	var wall = get_first_node_in_group("SecretWalls")
	var entry = maze.tiles.local_to_map(wall.position)
	var chest_id = maze.vaults[entry]
	check(before == 3, "no vault markers before breach")
	wall.take_damage(500)
	await process_frame
	await process_frame
	move_to(maze.tiles.map_to_local(chest_id) + Vector2(0,42))
	check(get_node_count_in_group("Treasure") == before + 1, "vault added")
	await capture("treasure")
	check_detail_budget()
	for chest in get_nodes_in_group("Treasure"):
		if chest.room_id == chest_id:
			chest._open(player)
	check(maze.run.opened.has(chest_id), "vault opened")
	await create_timer(0.38).timeout
	await capture("looted")
	await create_timer(1.3).timeout
	for site in maze.sites.values():
		move_to(site.global_position+Vector2(0,48))
		await capture(site.kind)
	for i in range(60):
		var shot = load("res://PerryParry/scenes/energy_projectile.tscn").instantiate()
		# This synthetic grid spans walls. Keep every sample alive for the draw checks.
		shot.monitoring = false
		shot.monitorable = false
		shot.position = player.position + Vector2(36+i,0)
		maze.add_child(shot)
		shot.set_physics_process(false)
	await capture("crowd")
	if DisplayServer.get_name() != "headless":
		check(lights.shot_count in [3,4], "overlapping lights share cells: %d" % lights.shot_count)
		var index := 0
		for shot in get_nodes_in_group("Projectiles"):
			shot.position = player.position + Vector2(index%10-5,floori(index/10.0)-3)*30
			index += 1
		await capture("spread")
		check(lights.shot_count == lights.SHOT_BUDGET, "light budget: %d" % lights.shot_count)
	for shot in get_nodes_in_group("Projectiles"):
		shot.queue_free()
	for i in range(16):
		lights.flash_at(player.global_position + Vector2(i*50,0),48,Color.WHITE,0.16)
	check(lights.flashes.size() == lights.FLASH_BUDGET, "flash budget")
	await create_timer(0.25).timeout
	check(lights.flashes.is_empty(), "expired flashes")
	var foe = maze.Enemy.instantiate()
	foe.elite = "warden"
	foe.role = foe.Roles.Kind.SENTRY
	foe.position = player.position + Vector2(112,0)
	maze.add_child(foe)
	foe.set_physics_process(false)
	settings.values.ClearWarnings = 1
	foe.attack_warning.show_progress(0.69)
	check(foe.attack_warning.contrast and not foe.attack_warning.urgent, "High contrast early warning")
	foe.attack_warning.show_progress(0.70)
	check(foe.attack_warning.urgent, "Urgent cue at existing threshold")
	settings.values.ClearWarnings = 0
	foe.attack_warning.show_progress(0.8)
	check(not foe.attack_warning.contrast and foe.attack_warning.urgent, "Standard cue restored")
	settings.values.ReducedImpacts = 1
	settings.apply_live()
	lights.flash_at(player.global_position,48,Color.WHITE,0.16)
	check(lights.flashes.is_empty() and lights.dynamic, "Reduced impacts preserve dynamic lighting without flashes")
	settings.values.ReducedImpacts = 0
	settings.apply_live()
	player.stick_aim = Vector2.RIGHT
	player.execute_parry()
	FX.burst(player,player.global_position,FX.SHOCK,95,Color.WHITE,0.5)
	await capture("guard")
	paused = true
	var frozen: float = lights.seconds
	await process_frame
	await process_frame
	check(lights.seconds == frozen,"pause freezes FX")
	set_mode(0,1)
	check(not lights.visible,"settings apply in pause")
	paused = false
	set_mode(85,1)
	for scene in ["arena_room_1","arena_room_2","boss_arena"]:
		change_scene_to_file("res://PerryParry/scenes/" + scene + ".tscn")
		await scene_changed
		player = current_scene.get_node("Perry")
		lights = get_first_node_in_group("DungeonLighting")
		check(get_node_count_in_group("DungeonLighting") == 1 and lights.player == player, "new lighting in " + scene)
		check(not lights.terrain.torches.is_empty(),scene + " wall torches")
		await capture(scene)
		if scene == "boss_arena":
			var boss = load("res://PerryParry/scenes/boss_enemy.tscn").instantiate()
			boss.position = player.position + Vector2(108,56)
			current_scene.add_child(boss)
			boss.set_physics_process(false)
			boss._fan(Vector2.LEFT,2,true)
			await create_timer(0.17).timeout
			await capture("bossfight")
			for phase in [boss.Phase.CHARGE,boss.Phase.STORM]:
				boss.phase = phase
				await capture("phase%d" % phase)
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	check(not get_first_node_in_group("DungeonLighting"),"clean return")
	current_scene.options_panel.open()
	await capture("settings")
	print("Lighting failures: ",failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
