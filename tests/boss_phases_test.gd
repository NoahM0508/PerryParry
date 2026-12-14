extends "res://PerryParry/tests/combat_upgrade_test.gd"

func _run() -> void:
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(140,120)
	player.set_physics_process(false)
	var boss = load("res://PerryParry/scenes/boss_enemy.tscn").instantiate()
	boss.position = Vector2(320,120)
	world.add_child(boss)
	boss.set_physics_process(false)
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.shape.size = Vector2(10,200)
	wall.position = Vector2(410,120)
	wall.add_child(collision)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	boss.process_special_attacks(0.7)
	boss.process_special_attacks(0.35)
	await process_frame
	var core = get_first_node_in_group("Projectiles")
	check(core != null and core.core, "glowing core")
	player.parry_xp_to_next = 100
	player.execute_parry()
	player.parry_aim_direction = Vector2.RIGHT
	core.position = player.position + Vector2(45,0)
	check(player.try_parry_projectile(core) and core.shooter == player, "Perry reflects core")
	check(boss.stun_timer > 0, "core interrupts boss")
	core.finish()
	await process_frame
	boss.stun_timer = 0
	boss.volley = 2
	boss.process_special_attacks(0.7)
	boss.process_special_attacks(0.35)
	await process_frame
	var fan := get_nodes_in_group("Projectiles").filter(func(shot): return shot.is_hostile_to(player))
	check(fan.size() == 7 and fan[3].core, "wide fan has one central counter")
	await clear_projectiles()
	boss.stun_timer = 0
	boss.current_health = int(boss.max_health * 0.5)
	boss.process_special_attacks(1.1)
	check(boss.attack_warning.visible and not boss.charging, "charge warning")
	boss.process_special_attacks(0.65)
	check(boss.charging, "charge begins")
	for i in range(45):
		if not boss.charging:
			break
		boss.process_special_attacks(1.0/60)
	check(boss.repelled and player.parried_in_current_window, "charge counter")
	check(close(boss.vulnerable_timer, 2.5) and close(boss.stun_timer, 2.5), "wall crash")
	boss.stun_timer = 0
	boss.process_special_attacks(0.7)
	boss.process_special_attacks(0.35)
	boss.process_special_attacks(0.29)
	boss.process_special_attacks(0.29)
	await process_frame
	var followup := get_nodes_in_group("Projectiles")
	check(not boss.charging and followup.size() == 9 and followup[7].core, "three volleys between charges")
	await clear_projectiles()
	boss.stun_timer = 0
	boss.current_health = int(boss.max_health * 0.2)
	boss.process_special_attacks(0.71)
	boss.process_special_attacks(0.35)
	await process_frame
	var storm := get_nodes_in_group("Projectiles")
	check(storm.size() == 4 and storm[0].storm, "spiral burst")
	var initial_step: float = boss.storm_step
	for i in range(4):
		boss.process_special_attacks(0.14)
	check(boss.storm_step == -initial_step, "spiral changes direction at midpoint")
	await process_frame
	for rock in storm:
		rock.position = player.position + Vector2(48,0)
	check(player.try_parry_projectile(storm[0]), "Perry reflects storm")
	check(storm[1].is_queued_for_deletion() and not storm[0].is_queued_for_deletion(), "chain clears hostile rocks only")
	boss.die()
	boss.die()
	check(not player.hud.is_overtime and not get_first_node_in_group("Boss"), "isolated boss death cannot award a clear")
	world.queue_free()
	await process_frame
	print("Boss finished: %d failure(s), %d checks" % [failures, checks])
	quit(int(failures > 0))
