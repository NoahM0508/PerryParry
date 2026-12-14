extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func capture(label: String) -> void:
	for i in range(4):
		await process_frame
	if "capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + label + ".png")

func run() -> void:
	var settings = root.get_node("SettingsManager")
	settings.reset_defaults()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	var options = current_scene.options_panel
	await capture("home")
	var manager = root.get_node("UpgradeManager")
	var deck = current_scene.build_panel
	deck.open()
	deck._reset()
	await capture("build")
	deck._choose(1)
	for item in manager.player_upgrades:
		manager.set_card_enabled(item, false)
	var profile := OS.get_temp_dir().path_join("perry-build-%s.cfg" % OS.get_process_id())
	check(manager.save_build(profile) == OK, "save build")
	deck._reset()
	manager.load_build(profile)
	DirAccess.remove_absolute(profile)
	check(manager.build_index == 1 and manager.disabled_cards.size() == manager.player_upgrades.size() - 6, "profile round trip and deck floor")
	for card in manager.generate_player_cards(PlayerUpgrades.new()):
		check(not manager.disabled_cards.has(card.upgrade.id), "draw respects deck")
	deck._reset()
	deck.hide()
	options.open()
	await capture("options")
	check(options.content.size.y <= root.get_visible_rect().size.y, "settings fit")
	check(root.get_node("MusicManager").audio_player.bus == &"Music", "music bus")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	check(settings.bind("map",key) == "" and settings.bind("Space",key) == "Map", "rebinding and conflict")
	var prefs := OS.get_temp_dir().path_join("perry-settings-%s.cfg" % OS.get_process_id())
	settings.values.Music = 0
	settings.values.Zoom = 125
	settings.save(prefs)
	settings.reset_defaults()
	settings.load_preferences(prefs)
	check(InputMap.event_is_action(key,"map") and settings.values.Zoom == 125, "remap and zoom persisted")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music mute restored")
	var invalid := ConfigFile.new()
	invalid.set_value("options", "Size", 999)
	invalid.set_value("options", "Master", "oops")
	invalid.save(prefs)
	settings.load_preferences(prefs)
	check(settings.values.Size == settings.SIZES.size() - 1 and settings.values.Master == 100, "invalid config recovery")
	DirAccess.remove_absolute(prefs)
	settings.reset_defaults()
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	var maze = current_scene
	var player = maze.perry
	var hp: int = player.max_health
	var speed: float = player.move_speed
	manager.build_index = 1
	player.rebuild_stats()
	player.rebuild_stats()
	check(player.max_health == hp+20 and player.move_speed == speed-15, "Guardian rebuild")
	manager.build_index = 2
	player.rebuild_stats()
	check(player.max_health == hp-15 and player.move_speed == speed+25, "Runner rebuild")
	manager.build_index = 0
	player.rebuild_stats()
	player.health = hp
	player.health_changed.emit(hp,hp)
	await physics_frame
	await physics_frame
	var event := InputEventKey.new()
	event.physical_keycode = KEY_M
	event.pressed = true
	root.push_input(event)
	check(maze.map_panel.visible and not maze.run.explored.is_empty(), "map discovery")
	for index in [0,1,3]:
		var enemy = maze.Enemy.instantiate()
		enemy.role = enemy.Roles.select(index)
		enemy.position = player.position + Vector2((index-1)*54,-54)
		maze.add_child(enemy)
		enemy.set_physics_process(false)
		check(enemy.get_node("AnimatedSprite2D").sprite_frames.has_animation("Walk"), "animation")
		if index == 3:
			check(enemy.weapon.stats != enemy.drop_stats, "sentry does not change loot")
	await capture("roles")
	for factor in [75,110,130]:
		settings.values.GUI = factor
		settings.apply_live()
		await capture("scale%d" % factor)
		check(is_equal_approx(player.hud.scale.x, factor/100.0), "HUD scale")
		for panel in [player.hud.health_panel, player.hud.inventory_panel, player.hud.ammo_panel, maze.map_panel]:
			var area: Rect2 = panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
			check(root.get_visible_rect().grow(1).encloses(area), "%s in bounds at %d%%" % [panel.name, factor])
	settings.reset_defaults()
	var gun = player.weapon_holder.get_weapon()
	gun.current_ammo = 0
	gun.reload()
	await process_frame
	await process_frame
	var overlay = player.hud.inventory_panel.slot1.reload_overlay
	check(overlay.visible, "active slot reload")
	gun.restore_ammo(100)
	await process_frame
	await process_frame
	check(not overlay.visible, "reload clears")
	preload("res://PerryParry/scripts/combat_effects.gd").hitstop(self)
	check(Engine.time_scale < 1.0, "brief hitstop")
	var pause = maze.get_node("Perry/Camera2D/PauseMenu")
	pause.toggle_pause()
	await create_timer(0.1, true, false, true).timeout
	check(Engine.time_scale == 1 and paused, "hitstop resets during pause")
	await capture("pause")
	check(pause.map_view.visible and pause.loadout.get_child_count() >= 5, "map and loadout")
	pause.toggle_pause()
	for item in maze.get_children():
		if item.scene_file_path.ends_with("/treasure.tscn"):
			item._open(player)
			item._open(player)
	check(maze.run.opened.size() == 2, "both treasures")
	await process_frame
	print("Expansion failures: ", failures)
	quit(int(failures > 0))
