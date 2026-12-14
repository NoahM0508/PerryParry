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
