extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		printerr("FAIL: ", description)
		failures += 1

func shot(title: String) -> void:
	for i in range(4):
		await process_frame
	if "capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + title + ".png")

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	var music = root.get_node("MusicManager")
	var maze = load("res://PerryParry/scenes/generated_dungeon.tscn").instantiate()
	maze.layout_seed = 42
	maze.get_node("Perry").god_mode = false
	current_scene = null
	root.add_child(maze)
	current_scene = maze
	var player = maze.perry
	player.invincibility_timer = 200
	var camera = player.get_node("Camera2D")
	await physics_frame
	await shot("start")
	var bar = player.hud.cooldown_panel.parry
	player.execute_parry()
	if "capture" in OS.get_cmdline_user_args():
		player.set_physics_process(false)
		player.parry_arc_visual.update_cone(Vector2(1,-0.3), player.get_current_cone_angle(), player.parry_range, player.sweet_spot_angle)
		await shot("guard")
		player.set_physics_process(true)
	await create_timer(0.32, false).timeout
	check(player.parry_cooldown_timer > 0 and not bar.timer_label.text.is_empty(),"Whiff indicator")
	await create_timer(0.6,false).timeout
	check(bar.timer_label.text.is_empty(),"Whiff ended")
	if "capture" in OS.get_cmdline_user_args():
		player.set_physics_process(false)
		player.execute_parry()
		player.parry_aim_direction = Vector2.RIGHT
		player.parry_arc_visual.update_cone(Vector2.RIGHT, player.get_current_cone_angle(), player.parry_range, player.sweet_spot_angle)
		var projectile = load("res://PerryParry/scenes/rifle_ammo.tscn").instantiate()
		projectile.position = player.position + Vector2.RIGHT * 66
		maze.add_child(projectile)
		check(player.try_parry_projectile(projectile), "Rendered deflection")
		await create_timer(0.045, false).timeout
		await shot("impact")
		player.set_physics_process(true)
		await create_timer(0.3, false).timeout
	player.position = maze.gates[1].position + Vector2(0,60)
	camera.reset_smoothing()
	await physics_frame
	await shot("gate")
	var pause = player.get_node("Camera2D/PauseMenu")
	pause.toggle_pause()
	await shot("discovery")
	pause.toggle_pause()
	for item in maze.get_children():
		if item.scene_file_path.ends_with("/treasure.tscn"):
			player.position = item.position + Vector2(0,60)
			break
	camera.reset_smoothing()
	await physics_frame
	await shot("treasure")
	if "capture" in OS.get_cmdline_user_args():
		var chest = get_first_node_in_group("Treasure")
		player.position = chest.position + Vector2(0,60)
		camera.reset_smoothing()
		chest._open(player)
		await create_timer(0.04, false).timeout
		await shot("lid")
	player.spawn_vfx_ring(player.position, 70.0, Color.CYAN)
	await create_timer(0.09,false).timeout
	await shot("effect")
	player.pending_upgrade_queue.append("player")
	player.process_upgrade_queue()
	var screen = get_first_node_in_group("UpgradeScreen")
	while screen.state != screen.State.CHOOSING:
		await process_frame
	screen.select_card(screen.offered_cards[0])
	await shot("upgrade")
	screen.skip_upgrade()
	await screen.upgrade_finished
	player.invincibility_timer = 0
	player.take_damage(9999)
	await create_timer(0.65).timeout
	await shot("over")
	check(paused, "Death pauses combat")
	var retry = maze.find_child("RestartButton",true,false)
	check(retry != null and retry.has_focus(), "Restart is focused")
	retry.pressed.emit()
	await scene_changed
	check(not paused and current_scene.perry.health == current_scene.perry.max_health,"Restart into healthy run")
	current_scene.perry.position = current_scene.gates[1].position
	await scene_changed
	await shot("arena")
	check(current_scene.get_node("ArenaDoor").label.text == "LOCKED","Trial gate shows lock")
	var arena_player = current_scene.get_node("Perry")
	arena_player.show_game_over_screen()
	current_scene.find_child("MainMenuButton", true, false).pressed.emit()
	await scene_changed
	check(not paused and current_scene.has_node("VBoxContainer/StartButton"),"Return home")
	await shot("home2")
	check(get_nodes_in_group("GameAudio").size() >= 2, "Audio players registered for shutdown")
	print("Polish failures: ",failures)
	if failures:
		quit(1)
	else:
		music.request_quit()
