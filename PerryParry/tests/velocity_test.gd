extends "res://PerryParry/tests/combat_upgrade_test.gd"

func _run() -> void:
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	reset_player()
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	var weapon = player.weapon_holder.get_weapon()
	bullet_scene = weapon.stats.projectile_scene
	var speeds := [weapon.get_projectile_speed()]
	var data = manager.get_upgrade_by_id("velocity_rounds")
	for rarity in [0, 2, 5]:
		var card = manager.build_card(data, player.upgrades)
		card.rarity = rarity
		card.bonus_amount = data.bonus_for(rarity, manager.RARITY_MULTIPLIERS[rarity])
		check(manager.apply_card(card, player.upgrades), "Velocity Rounds rank applied")
		player.rebuild_stats()
		speeds.append(weapon.get_projectile_speed())
	check(is_equal_approx(speeds[-1], 1233.6), "Matched rank-three Luger speed")
	speeds.append(22000.0)
	for speed in speeds:
		for distance in [32, 97, 237, 531, 897]:
			for motion in [Vector2.ZERO, Vector2(-120,0), Vector2(0,120)]:
				await fire(speed, distance, motion, 0, true)
			# Seven-pixel enemy radius and two-pixel projectile half-height.
			await fire(speed, distance, Vector2.ZERO, 8, true)
			await fire(speed, distance, Vector2.ZERO, 11, false)
	for i in 16:
		for gap in [-12,-8,8,12]:
			await fire(22000,100,Vector2.ZERO,gap,absi(gap) == 8,i * PI / 8)
	var first := enemy_at(Vector2(38,306))
	var second := enemy_at(Vector2(90,298))
	await physics_frame
	await physics_frame
	var piercer := bullet_at(Vector2(0,300), player)
	piercer.damage = 10
	piercer.speed = 22000
	piercer.piercing_remaining = 1
	piercer._physics_process(1.0 / 60)
	check(first.current_health == 90 and second.current_health == 90, "Edge hit before direct pierce, once each")
	first.queue_free()
	second.queue_free()
	await clear_projectiles()
	var wall := wall_at(Vector2(60,300), Vector2(8,80))
	await fire(22000, 100, Vector2.ZERO, 8, false)
	wall.queue_free()
	world.queue_free()
	await process_frame
	print("Velocity: %d failures, %d checks" % [failures, checks])
	quit(1 if failures else 0)

func fire(speed: float, distance: int, motion: Vector2, offset: int, expected: bool, angle := 0.0) -> void:
	var origin := Vector2(0,300) if angle == 0 else Vector2(1000,1000)
	var center := origin + Vector2(distance,offset).rotated(angle)
	if motion.y != 0:
		center.y -= motion.y * distance / speed
	var enemy := enemy_at(center)
	enemy.position -= enemy.get_node("CollisionShape2D").position
	await physics_frame
	await physics_frame
	var shot := bullet_at(origin, player)
	shot.damage = 10
	shot.speed = speed
	shot.max_range = 1000
	shot.direction = Vector2.RIGHT.rotated(angle)
	shot.rotation = angle
	for tick in ceili(1000.0 * 60 / speed) + 2:
		if not is_instance_valid(shot) or shot._finished: break
		shot._physics_process(1.0 / 60)
		enemy.position += motion / 60
		await physics_frame
	check(enemy.current_health == (90 if expected else 100),
		"speed %.1f range %d motion %s offset %d angle %.3f expected hit %s" % [speed,distance,motion,offset,angle,expected])
	enemy.queue_free()
	await clear_projectiles()
