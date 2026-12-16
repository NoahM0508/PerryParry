extends SceneTree

const Catalog = preload("res://PerryParry/scripts/enemy_loadouts.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	for id in ["heavy_caliber", "ricochet", "shrapnel_rounds", "kinetic_battery"]:
		var data = manager.get_upgrade_by_id(id)
		var bonuses = manager.get_bonus_dictionary(data.type, player.upgrades)
		bonuses[id] = 3.5
	player.rebuild_stats()
	var stats = player.combat_stats
	check(stats.ricochet_bonus == 3.5 and stats.piercing_bonus == 3.5 and stats.kinetic_battery == 3.5, "Fractional counts survive rebuild")
	check(is_equal_approx(stats.get_shrapnel_fraction(), 0.275), "Fractional shard damage")
	check(CombatStats.roll_count(1.5 + 1.5) == 3, "Two halves give a guaranteed point")
	player.upgrades.reset_upgrades()
	player.upgrades.player_bonus_values["shrapnel_rounds"] = 1.0
	player.rebuild_stats()
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(24, 800)
	wall.add_child(shape)
	wall.position = Vector2(155,0)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	for data in Catalog.CATALOG:
		player.weapon_holder.update_weapon(data)
		var gun = player.weapon_holder.get_weapon()
		gun.aim_at_cursor = false
		for side in [-1.0, 1.0]:
			var target: Vector2 = gun.global_position + Vector2(side * 200, 90)
			gun.aim_at_point(target)
			var offset: Vector2 = data.muzzle_position * Vector2(1, side)
			check(gun.sprite.flip_v == (side < 0) and gun.muzzle.position.is_equal_approx(offset), data.weapon_name + " mirrored origin")
			check(gun.muzzle.global_position.direction_to(target).is_equal_approx(gun.aim_direction), data.weapon_name + " aimed from muzzle")
		gun.fire_weapon(Vector2.LEFT, player)
		for bullet in get_nodes_in_group("Projectiles"):
			check(bullet.global_position.is_equal_approx(gun.global_position - data.muzzle_position * Vector2(1,-1)), data.weapon_name + " left shot")
			bullet.free()
		player.weapon_holder.update_weapon(data)
		gun = player.weapon_holder.get_weapon()
		gun.aim_at_cursor = false
		gun.fire_weapon(Vector2.RIGHT, player)
		var shots := get_nodes_in_group("Projectiles")
		check(shots.size() == data.number_of_projectiles, data.weapon_name + " fires")
		for shot in shots:
			check(shot.shrapnel_count == 2, data.weapon_name + " inherits shards")
		var fragments := {}
		for tick in range(42):
			await physics_frame
			for bullet in get_nodes_in_group("Projectiles"):
				if bullet.is_shrapnel and bullet.distance_travelled > 20:
					fragments[bullet.get_instance_id()] = true
		print("SHARDS ",data.weapon_name, " ", fragments.size(), " / ", shots.size()*2)
		check(fragments.size() == shots.size()*2, data.weapon_name + " fragments travel")
		if data.ricochet_count > 0:
			for bullet in get_nodes_in_group("Projectiles"):
				check(not bullet.is_shrapnel, data.weapon_name + " no lingering shards")
			for i in range(ceili(data.max_range / data.projectile_speed * 60)):
				if get_nodes_in_group("Projectiles").is_empty():
					break
				await physics_frame
		check(get_nodes_in_group("Projectiles").is_empty(), data.weapon_name + " cleanup")
		for shot in get_nodes_in_group("Projectiles"):
			shot.finish()
		await process_frame
	await squad_test(manager)
	manager.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/boss_arena.tscn")
	await scene_changed
	var director = current_scene.get_node("RunDirector")
	var ring = current_scene.get_node("OvertimePoints")
	var perry = current_scene.get_node("Perry")
	perry.position = ring.get_child(0).position
	manager.ai_level = 10
	director.enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	director.start_overtime()
	director._on_overtime_timer_timeout()
	await process_frame
	await process_frame
	var positions := {}
	for enemy in director.active_wave_enemies:
		check(enemy.position.distance_to(perry.position) > 200, "no overtime spawn near Perry")
		check(enemy.position.distance_to(Vector2(873,463)) > 160, "no overtime spawn at boss origin")
		positions[enemy.position] = true
	check(positions.size() == 6, "six distinct tier ten overtime sites")
	print("Balance failures: ",failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()

func squad_test(manager) -> void:
	manager.reset_run_state()
	manager.dungeon = {"seed":8, "seals":{}}
	manager.return_door_id = 1
	change_scene_to_file("res://PerryParry/scenes/arena_room_1.tscn")
	await scene_changed
	var director = current_scene.get_node("RunDirector")
	var gate = current_scene.get_node("ArenaDoor")
	var player = current_scene.get_node("Perry")
	director.wave_enemy_counts.assign([5])
	await create_timer(1.1).timeout
	check(director.active_wave_enemies.is_empty(), "no initial pileup")
	check(director._spawn_delay(0) < director._spawn_delay(1), "an empty arena refills fastest")
	for i in 5:
		director._on_spawn_timer_timeout()
		await process_frame
		await process_frame
		if i == 0:
			check(director.spawn_timer.wait_time < director.spawn_interval, "sparse wave accelerates")
		if i == 2:
			check(director.spawn_timer.wait_time > director.spawn_interval, "crowded wave slows")
	check(director.active_wave_enemies.size() == 4 and director.enemies_spawned_in_wave == 4, "cap does not consume spawn budget")
	for foe in director.active_wave_enemies.duplicate():
		foe.die()
	director._on_spawn_timer_timeout()
	await process_frame
	await process_frame
	director.active_wave_enemies.back().die()
	var shard = load("res://PerryParry/scenes/xp_shard.tscn").instantiate()
	shard.position = Vector2(900,500)
	shard.xp_amount = 7
	current_scene.add_child(shard)
	await create_timer(0.2).timeout
	check(not gate.is_unlocked and not director.arena_completed, "wait for delayed drops")
	await create_timer(0.45).timeout
	check(player.player_level == 2 and player.current_xp == 7, "all five delayed drops and loose XP collected once")
	check(player.upgrade_in_progress and not gate.is_unlocked, "upgrade before exit")
	var screen = get_first_node_in_group("UpgradeScreen")
	if screen:
		for i in 120:
			if screen.state == screen.State.CHOOSING:
				break
			await process_frame
		screen.skip_button.pressed.emit()
		for i in 120:
			if gate.is_unlocked:
				break
			await process_frame
	check(gate.is_unlocked and manager.band_waves == 1, "upgrade resolved before single clear")
	manager.reset_run_state()
	manager.dungeon = {"seed":8, "seals":{}}
	manager.return_door_id = 2
	change_scene_to_file("res://PerryParry/scenes/arena_room_1.tscn")
	await scene_changed
	director = current_scene.get_node("RunDirector")
	player = current_scene.get_node("Perry")
	player.take_damage(999)
	director.on_all_waves_completed()
	check(not director.arena_completed and manager.dungeon.seals.is_empty() and get_nodes_in_group("DungeonSites").is_empty(), "no posthumous rewards")
