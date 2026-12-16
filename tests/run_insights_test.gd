extends "res://PerryParry/tests/records_test.gd"

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	var records = manager.records
	manager.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	await capture("home16")
	current_scene.get_node("VBoxContainer/Practice").pressed.emit()
	await scene_changed
	var room = current_scene
	var hero = room.get_node("Perry")
	if not hero.is_in_group("PracticePlayer"):
		check(false, "practice starts")
		quit(1)
		return
	var hp: int = hero.health
	hero.take_damage(999)
	check(hero.health == hp and records.practice, "practice is safe")
	room.equip(2)
	check(hero.weapon_holder.get_weapon().stats == room.Gear.CATALOG[2], "choose equipment")
	room.elapsed = 1.79
	# The dummy fires on physics ticks, independent of the first rendered frame.
	for i in 10:
		await physics_frame
		if get_node_count_in_group("Projectiles") > 0: break
	check(get_node_count_in_group("Projectiles") > 0, "target launches parryable shots")
	await capture("practice16")
	room.controls.get_child(5).pressed.emit()
	await scene_changed
	check(records.profile.history.is_empty(), "practice cannot change history")
	manager.replay_layout(424242)
	await scene_changed
	var player = current_scene.perry
	check(current_scene.used_seed == 424242, "replayed layout")
	check(records.practice and manager.rules.mode == "Replay", "replay automatically disables progression")
	var rooms: Dictionary = current_scene.rooms.duplicate(true)
	player.execute_parry()
	player.parry_aim_direction = Vector2.RIGHT
	for i in 2:
		var inbound = load("res://PerryParry/scenes/Pistol_Projectile.tscn").instantiate()
		current_scene.add_child(inbound)
		inbound.position = player.position + Vector2(40,0)
		player.try_parry_projectile(inbound)
		inbound.queue_free()
	check(records.current.catches == 1 and records.current.attempts == 1 and records.current.parries == 2, "success per window, total per catch")
	var gun = player.weapon_holder.get_weapon()
	gun.fire_weapon(Vector2.DOWN, player)
	var bullet = get_nodes_in_group("Projectiles").back()
	for i in 2:
		var enemy = load("res://PerryParry/scenes/Enemy.tscn").instantiate()
		current_scene.add_child(enemy)
		enemy.current_health = 2
		bullet._damage_target(enemy)
	check(records.current.hits == 1 and records.current.shots == 1, "piercing counts once")
	check(records.current.sources[gun.stats.weapon_name] == 4, "actual losses by source")
	var report: String = player.get_node("Camera2D/PauseMenu").report_context()
	check("424242" in report and gun.stats.weapon_name in report and "FPS" in report, "feedback includes run context")
	var history = records.profile.history.duplicate(true)
	records.mark_practice()
	manager.dungeon_time = 100
	records.split(manager, player)
	records.split(manager, player)
	manager.depth = 2
	manager.dungeon_time = 250
	records.split(manager, player)
	check(records.current.splits.size() == 2 and records.current.splits[1].seconds == 150, "depth times, not cumulative times")
	player.combat_stats.armor_rating = 1
	player.shield = 0
	for i in 3:
		player.invincibility_timer = 0
		player.take_damage(2, "Sentry")
	player.invincibility_timer = 0
	var final_hp: int = player.health
	player.take_damage(900, "Mage / ice")
	await create_timer(0.65).timeout
	check(records.last.received == final_hp + 3 and records.last.recent_hits.size() == 3, "actual HP and last three hits")
	check(records.last.recent_hits.front().source == "Mage / ice", "final blow")
	var saved = records.profile.duplicate(true)
	saved.history.append(records.last.duplicate(true))
	check(not records._valid(saved), "replays cannot enter scored history")
	# Exercise the same telemetry in an eligible Standard history row.
	saved.history[0].mode = "Standard"
	saved.history[0].practice = false
	check(records._valid(JSON.parse_string(JSON.stringify(saved))), "new history roundtrip")
	saved.history[0].splits[0].depth = 99
	check(not records._valid(saved), "reject invalid depth")
	for key in ["hits","shots","catches","attempts","received","recent_hits","sources","splits","mode","score","mods","percent","day","legacy","clear_time","base_score","campaign_score","overtime_score","campaign_kills","overtime_kills","events","synergies","traps","vaults","flawless","score_gain"]:
		saved.history[0].erase(key)
	check(records._valid(saved), "legacy history loads")
	await capture("death16")
	var buttons = current_scene.find_child("RestartButton",true,false).get_parent()
	buttons.get_child(1).pressed.emit()
	await capture("stats16")
	buttons.get_child(2).pressed.emit()
	await scene_changed
	check(current_scene.rooms == rooms and manager.total_kills == 0 and not paused, "replay starts fresh")
	check(records.profile.history == history, "practice replay leaves profile alone")
	print("Run insights failures: ", failures)
	quit(1 if failures else 0)
