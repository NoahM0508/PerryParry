extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func shot(title: String) -> void:
	for i in range(3):
		await process_frame
	if "capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + title + ".png")

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	return event

func check_props(details) -> void:
	check(details.z_index > 0 and details.get_node("FloorProps").z_index > 0, "Draw details above terrain")
	check(details.get_node("FloorProps").get_class() == "Node2D", "Draw-only prop layer")
	check(not details.props.is_empty(), "Floor props in " + current_scene.name)
	for cell in details.props:
		check(details.floors.has(cell) and not details.walls.has(cell) and not details.reserved.has(cell), "Walkable unreserved prop placement")

func check_cards(manager, upgrades) -> void:
	var offers = manager.generate_player_cards(upgrades)
	manager.rerolls_remaining = 0
	var next = manager.reroll_cards(upgrades, "parry", offers)
	check(offers.size() == 3 and next.size() == 3 and manager.rerolls_remaining == 0, "Debug rerolls")
	for card in offers + next:
		check(card.rarity == UpgradeData.Rarity.MYTHIC, "Mythic offers")
	for data in manager.player_upgrades:
		check(manager.apply_card(manager.build_card(data, upgrades), upgrades), "Debug pick " + data.id)
	check(upgrades.player_levels.size() > upgrades.max_upgrade_slots, "Bypass slot cap")
	for data in manager.player_upgrades:
		if data.repeatable and not data.uncapped:
			upgrades.player_levels[data.id] = data.max_level
			check(manager.apply_card(manager.build_card(data, upgrades), upgrades), "Beyond rank cap")
			break

func run() -> void:
	var settings = root.get_node("SettingsManager")
	settings.reset_defaults()
	check(settings.bind("Space", key(KEY_J)) == "", "Move Parry off Space")
	check(settings.bind("Space", key(KEY_SPACE)) == "", "Reclaim Space without changing Confirm")
	check(key(KEY_ENTER).is_action("ui_accept") and not key(KEY_SPACE).is_action("ui_accept"), "Separate Confirm and Parry")
	settings.reset_defaults()
	var manager = root.get_node("UpgradeManager")
	var maze = load("res://PerryParry/scenes/generated_dungeon.tscn").instantiate()
	maze.layout_seed = 42
	var player = maze.get_node("Perry")
	check(not PlayerUpgrades.new().debug_unlimited, "New upgrade data starts in normal mode")
	player.god_mode = true
	root.add_child(maze)
	current_scene = maze
	await physics_frame
	check_props(maze.tiles.get_node("DungeonDetails"))
	check(maze.map_hint.visible and maze.map_hint.text == "Press 'M' for minimap", "Default minimap hint")
	maze._unhandled_input(key(KEY_M))
	check(maze.map_panel.visible and not maze.map_hint.visible, "Map replaces hint")
	maze._unhandled_input(key(KEY_M))
	check(settings.bind("map", key(KEY_J)) == "" and maze.map_hint.text == "Press 'J' for minimap", "Hint follows remap")
	settings.reset_defaults()
	check(maze.map_hint.visible and maze.map_hint.text == "Press 'M' for minimap", "Hint follows reset")
	check(not player.world_health.visible, "No health bar at full HP")
	player.god_mode = false
	player.invincibility_timer = 0
	player.take_damage(36)
	check(player.world_health.visible and player.world_health.value == player.max_health - 36, "World bar shows missing health")
	await shot("player-health")
	await check_health_prompts(maze, player)
	player.heal(10)
	check(player.world_health.value == player.health and player.world_health.visible, "Partial healing updates bar")
	player.heal(999)
	check(not player.world_health.visible, "Full healing hides bar")
	player.invincibility_timer = 0
	player.god_mode = true
	check(player.hud.scale.is_equal_approx(Vector2(1.2,1.2)), "Larger HUD by default")
	player.invincibility_timer = 0
	player.take_damage(999)
	check(player.health == player.max_health and player.upgrades.debug_unlimited, "God mode invulnerability")
	player.god_mode = false
	check(not player.upgrades.debug_unlimited, "Live debug toggle")
	player.combat_stats.evasion_chance = 1e20
	player.take_damage(5)
	check(maze.has_node("Evaded") and player.health == player.max_health, "Evasion feedback")
	player.god_mode = true
	var gun = player.weapon_holder.get_weapon()
	gun.current_ammo = 0
	gun.reload()
	await shot("dodge")
	for zoom in [65,150]:
		settings.values.Zoom = zoom
		settings.apply_live()
		await process_frame
		# Use a single sample rather than comparing two reads of a moving OS cursor.
		var mouse := Vector2(zoom * 6, 215)
		gun._update_reload_cursor(0.016, mouse)
		var center: Vector2 = gun.reload_sprite.get_global_transform_with_canvas().origin
		check(gun.reload_crosshair.is_visible_in_tree() and gun.reload_crosshair.get_global_transform_with_canvas().origin.is_equal_approx(center), "Spinner tracks rendered crosshair")
		check(gun.reload_sprite.visible and center.is_equal_approx(mouse), "Reload at zoom %d: %s vs cursor %s" % [zoom, center, mouse])
	settings.reset_defaults()
	var pause = player.get_node("Camera2D/PauseMenu")
	check_cards(manager, player.upgrades)
	pause.toggle_pause()
	await shot("debug")
	check(not gun.reload_sprite.visible, "No stuck spinner during pause")
	check(not gun.owns_cursor and not gun.reload_crosshair.visible, "Pause returns cursor ownership")
	pause.toggle_pause()
	gun._update_reload_cursor(0.02, Vector2(400,200))
	gun.restore_ammo(1)
	check(not gun.owns_cursor and not gun.reload_crosshair.visible, "Ammo restoration returns cursor")
	gun.current_ammo = 0
	gun.reload()
	gun._update_reload_cursor(0.02, Vector2(400,200))
	player.weapon_holder.update_weapon(gun.stats)
	await process_frame
	await process_frame
	check(not is_instance_valid(gun) and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Swapping mid-reload releases cursor")
	await create_timer(0.55).timeout
	check(not maze.has_node("Evaded"), "Evasion text freed")
	var directions := {}
	for i in range(5):
		var bullet = load("res://PerryParry/scenes/Pistol_Projectile.tscn").instantiate()
		bullet.shooter = player
		bullet.position = player.position
		bullet.shrapnel_count = 3
		maze.add_child(bullet)
		bullet._split()
		bullet.finish()
	await process_frame
	await process_frame
	for shard in get_nodes_in_group("Projectiles"):
		if shard is Projectile and shard.is_shrapnel:
			directions[shard.direction] = true
	check(directions.size() > 3, "Repeated impacts vary shrapnel angles")
	for arena in ["arena_room_1","arena_room_2","boss_arena"]:
		manager.save_player_state(current_scene.get_node("Perry"))
		change_scene_to_file("res://PerryParry/scenes/" + arena + ".tscn")
		await scene_changed
		await physics_frame
		check(current_scene.get_node("Perry").god_mode, "Debug state enters " + arena)
		check_props(current_scene.get_node("TileMap/DungeonDetails"))
		if arena == "boss_arena":
			settings.values.GUI = 130
			settings.apply_live()
		await shot(arena)
	print("Playtest failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()

func bounds(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)

func check_health_prompts(maze, player) -> void:
	var foe = maze.Enemy.instantiate()
	maze.add_child(foe)
	foe.set_physics_process(false)
	foe.can_attack = false
	var bar: Control = foe.health_bar
	var hint: Label = maze.map_hint
	var merchant = maze.Site.new()
	merchant.kind = "merchant"
	maze.add_child(merchant)
	var home: Vector2 = merchant.prompt.position
	var old_size := root.size
	var old_scale := root.content_scale_size
	for size in [Vector2i(960,540), Vector2i(1152,648), Vector2i(1920,1080)]:
		root.content_scale_size = size
		root.size = size
		await process_frame
		await process_frame
		var inverse := bar.get_canvas_transform().affine_inverse()
		foe.global_position += inverse.basis_xform(bounds(hint).get_center() - bounds(bar).get_center())
		merchant.global_position += player.world_health.get_global_rect().get_center() - merchant.prompt.get_global_rect().get_center()
		await physics_frame
		await process_frame
		await process_frame
		check(bounds(bar).intersects(bounds(hint)) and bar.is_visible_in_tree() and not hint.visible, "Enemy HP takes priority at %s" % size)
		check(merchant.prompt.visible and merchant.prompt.text.contains("GUARDED") and not bounds(merchant.prompt).intersects(bounds(player.world_health)), "Guarded prompt clears HP at %s" % size)
		foe.position = player.position + Vector2.LEFT * 120
		merchant.position = player.position + Vector2.RIGHT * 220
		await physics_frame
		await process_frame
		await process_frame
		check(hint.visible and merchant.prompt.position == home, "Prompts reset at %s" % size)
	foe.free()
	merchant.free()
	root.content_scale_size = old_scale
	root.size = old_size
