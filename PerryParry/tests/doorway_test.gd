extends "res://PerryParry/tests/navigation_test.gd"

func _run() -> void:
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	var arguments := OS.get_cmdline_user_args()
	var scenario := arguments[0] if not arguments.is_empty() else "tier1"
	if scenario == "shots":
		await awareness_and_shots()
		check(checks == 11, "All firing checks executed")
	elif scenario in ["tier1", "tier2", "tier3", "tier10"]:
		await doorway_group(scenario.trim_prefix("tier").to_int())
		check(checks == 3, "All doorway checks executed")
	else:
		check(false, "Unknown test scenario: " + scenario)
	print("Doorway tests finished: %d failure(s)" % failures)
	quit(1 if failures else 0)

func add_ally(point: Vector2) -> CharacterBody2D:
	var ally: CharacterBody2D = enemy_scene.instantiate()
	ally.position = point
	ally.can_attack = false
	world.add_child(ally)
	ally.set_physics_process(false)
	return ally

func wait_for_bake(previous: int = 0) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		await physics_frame
		if nav.revision > previous and NavigationServer2D.map_get_iteration_id(nav.get_navigation_map()) > 0 and NavigationServer2D.map_get_closest_point_owner(nav.get_navigation_map(), nav.global_position) == nav.get_rid():
			return
	check(false, "Navigation bake and server synchronization completed")

func awareness_and_shots() -> void:
	make_world()
	enemy.position = Vector2(80, 192)
	player.position = Vector2(560, 192)
	var ally := add_ally(Vector2(220, 192))
	await wait_for_bake()
	enemy.weapon.stats = load("res://PerryParry/resources/weapons/Common/starter_pistol.tres").duplicate()
	enemy.weapon.can_shoot = true
	enemy.weapon.current_ammo = 8
	enemy.can_attack = true
	check(enemy.can_see_player(), "Allied bodies do not hide Perry from awareness")
	var reinforcement := add_ally(Vector2(300, 192))
	check(enemy.can_see_player() and reinforcement.can_see_player(), "New allies share awareness in the same tick")
	ally.has_firing_position = true
	ally.firing_position = Vector2(125, 255)
	var occupied: PackedVector2Array = enemy._occupied_points()
	check(not enemy.firing_position_is_free(ally.firing_position, occupied), "An ally reserves its destination")
	check(not enemy.firing_position_is_free(ally.position, occupied), "An ally occupies its current position")
	ally.has_firing_position = false
	check(enemy.firing_position_is_free(ally.firing_position, enemy._occupied_points()), "Released positions are usable immediately")
	reinforcement.free()
	check(not enemy.has_clear_firing_line(), "An ally in the firing line blocks a shot")
	enemy.fire_weapon()
	check(enemy.weapon.current_ammo == 8 and enemy.can_attack, "Blocked shot spends neither ammunition nor attack cooldown")
	ally.position = Vector2(220, 280)
	await physics_frame
	await physics_frame
	check(enemy.has_clear_firing_line(), "A clear firing lane is allowed")
	enemy.fire_weapon()
	check(enemy.weapon.current_ammo == 7, "Unobstructed enemy still fires normally")
	enemy.weapon.stats.fire_pattern = WeaponStats.FirePattern.SHOTGUN
	enemy.weapon.stats.number_of_projectiles = 3
	enemy.weapon.stats.spread_angle = 30.0
	ally.position = Vector2(220, 225)
	await physics_frame
	await physics_frame
	check(not enemy.has_clear_firing_line(), "Off-center shotgun pellet also respects teammates")
	add_wall(Vector2(320, 192), Vector2(32, 448))
	await physics_frame
	await physics_frame
	check(not enemy.can_see_player(), "Walls still block awareness")
	await create_timer(1.1).timeout
	await clear_world()

func doorway_group(tier: int) -> void:
	make_world()
	add_wall(Vector2(320, 80), Vector2(32, 160))
	add_wall(Vector2(320, 336), Vector2(32, 224))
	player.position = Vector2(560, 192)
	enemy.position = Vector2(304, 192)
	var group: Array[CharacterBody2D] = [enemy]
	for x in [272.0, 240.0, 208.0]:
		group.append(add_ally(Vector2(x, 192)))
	await wait_for_bake()
	check(enemy.is_in_doorway(enemy.global_position), "Tier %d recognizes the doorway" % tier)
	for unit in group:
		unit.ai_level = tier
		unit.attack_range = 350.0
		unit.change_state(unit.State.CHASE)
		unit.set_physics_process(true)
	var crossed := false
	for frame in range(900):
		await physics_frame
		var all_clear := true
		for unit in group:
			if unit.position.x <= 365.0 or unit.is_in_doorway(unit.global_position):
				all_clear = false
		if all_clear:
			crossed = true
			break
	for frame in range(90):
		await physics_frame
	var cleared := crossed
	var spaced := true
	for unit in group:
		cleared = cleared and not unit.is_in_doorway(unit.global_position)
		for other in group:
			if other != unit and unit.position.distance_to(other.position) < 30.0:
				spaced = false
	check(cleared, "Tier %d group physically passes through the doorway" % tier)
	check(spaced, "Tier %d group spreads into separate positions" % tier)
	await clear_world()
