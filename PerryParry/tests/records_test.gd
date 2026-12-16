extends SceneTree

const Records := preload("res://PerryParry/scripts/run_records.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func capture(label: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		for i in range(5):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + label + ".png")

func run() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	var manager = root.get_node("UpgradeManager")
	var records = manager.records
	check(records.path == "", "Tests do not use the real profile")
	var path := OS.get_temp_dir().path_join("perry-records-%s-%s.json" % [OS.get_process_id(), Time.get_ticks_usec()])
	records.load_profile(path)
	var unlocked := []
	records.run_saved.connect(func(_summary, earned): unlocked.append_array(earned))
	manager.reset_run_state()
	manager.build_index = 1
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	var player = current_scene.perry
	check(records.current.seed == str(current_scene.used_seed), "Actual dungeon seed")
	player.combat_stats.armor_rating = 2
	player.shield = 5
	player.take_damage(10)
	check(records.current.blocked == 7, "Armor and shield")
	var foe = load("res://PerryParry/scenes/Enemy.tscn").instantiate()
	current_scene.add_child(foe)
	foe.current_health = 10
	foe.receive_damage(900, player)
	check(records.current.damage == 10 and manager.total_kills == 1, "Overkill excluded")
	player.parry_xp_to_next = 500
	player.is_parrying = true
	player.parry_aim_direction = Vector2.RIGHT
	for i in range(10):
		var bullet = load("res://PerryParry/scenes/Pistol_Projectile.tscn").instantiate()
		current_scene.add_child(bullet)
		bullet.global_position = player.global_position + Vector2(40,0)
		player.try_parry_projectile(bullet)
		player.try_parry_projectile(bullet)
		bullet.queue_free()
	check(records.current.parries == 10 and records.current.perfect == 10 and records.current.combo == 5, "One count per successful projectile")
	player.upgrades.player_levels["armor"] = 3
	manager.save_player_state(player)
	manager.cleared_arena_rooms_count = 2
	manager.depth = 3
	change_scene_to_file("res://PerryParry/scenes/boss_arena.tscn")
	await scene_changed
	player = current_scene.get_node("Perry")
	var director = current_scene.get_node("RunDirector")
	await create_timer(1.1).timeout
	director._on_spawn_timer_timeout()
	await process_frame
	await process_frame
	var boss = get_first_node_in_group("Boss")
	boss.die()
	boss.die()
	await process_frame
	await process_frame
	var disk := Records.new()
	disk.load_profile(path)
	check(disk.profile.totals.get("wins") == 1 and disk.profile.history.size() == 1, "Boss clear saved immediately")
	manager.update_survival_time(87.3)
	manager.dungeon_time = 850
	manager.total_kills = 146
	player.invincibility_timer = 0
	player.take_damage(9999)
	await create_timer(0.65).timeout
	await capture("records-over")
	disk = Records.new()
	disk.load_profile(path)
	check(not disk.save_error and disk.profile.history.size() == 1, "Profile reload")
	var totals: Dictionary = disk.profile.totals
	check(totals.runs == 1 and totals.wins == 1 and totals.deaths == 1 and totals.kills == 146, "Overtime replaces checkpoint")
	check(totals.parries == 10 and totals.perfect == 10 and totals.best_combo == 5, "Parries survive doors")
	check(totals.best_overtime > 87 and disk.profile.classes.Guardian.wins == 1, "Class records")
	check(disk.profile.milestones.size() == 4, "All milestones")
	check(unlocked.size() == 4 and unlocked.count("first_clear") == 1, "No repeated milestone notifications")
	check(disk.profile.history[0].upgrades.size() == 1 and disk.profile.history[0].weapons.size() == 1, "Build snapshot")
	current_scene.find_child("RestartButton",true,false).pressed.emit()
	await scene_changed
	player = current_scene.perry
	check(records.current.parries == 0 and records.last.is_empty(), "Restart resets run only")
	player.god_mode = true
	player.god_mode = false
	records.finish(manager,player,true)
	check(records.last.practice and records.profile.history.size() == 1, "Debug toggle excludes run")
	records.begin("Runner", 7, false)
	manager.dungeon_time = 42
	var pause = player.get_node("Camera2D/PauseMenu")
	pause.toggle_pause()
	pause._on_quit_to_menu_button_pressed()
	var confirm = pause.get_child(-1)
	check(confirm is ConfirmationDialog and not records.current.is_empty(), "Retirement requires confirmation")
	if confirm is ConfirmationDialog:
		confirm.confirmed.emit()
	await scene_changed
	check(records.profile.totals.runs == 2 and records.profile.totals.deaths == 1 and records.profile.history[0].outcome == "Retired", "Retirement is not death")
	await capture("records-home")
	var menu = current_scene.records_panel
	menu.open()
	await capture("records-stats")
	menu._show_tab(2)
	await capture("records-hero")
	menu._show_tab(menu.HISTORY)
	menu._step(1)
	await capture("records-history")
	check(menu.index == 1 and menu.next.disabled, "History navigation")
	menu._close()
	var stub: Dictionary = records.profile.history[0].duplicate(true)
	records.path = ""
	records.before = records.profile
	records._commit(stub.duplicate(true))
	check(records.profile.totals.runs == 2, "Finalized run cannot be committed twice")
	for i in range(25):
		stub.run_id = Crypto.new().generate_random_bytes(16).hex_encode()
		records.before = records.profile
		records._commit(stub.duplicate(true))
	check(records.profile.history.size() == 20 and records.profile.totals.runs == 27, "History cap preserves lifetime totals")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	disk = Records.new()
	disk.load_profile(path)
	check(disk.save_error and disk.path == "", "Invalid file protected")
	DirAccess.remove_absolute(path)
	print("Records failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
