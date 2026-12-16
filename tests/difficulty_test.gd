extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	var catalog = load("res://PerryParry/scripts/enemy_loadouts.gd")
	var enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	manager.reset_run_state()
	var perry = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	world.add_child(perry)
	perry.position = Vector2(540, 320)
	var bar = perry.hud.get_node("%DifficultyBar")
	check(catalog.WEIGHTS.size() == manager.MAX_TIER, "all AI tiers have weights")
	check(catalog.pools.size() == 6, "every rarity has eligible equipment")
	var previous := -1
	for tier in range(1, manager.MAX_TIER + 1):
		var weights: Array = catalog.WEIGHTS[tier-1]
		var counts := [0,0,0,0,0,0]
		var score := 0
		for roll in range(1000):
			var stats: WeaponStats = catalog.resolve(weights, catalog.pools, roll)
			if not stats:
				check(false, "no equipment at tier %d roll %d" % [tier,roll])
				break
			counts[stats.rarity] += 1
			score += stats.rarity
		check(counts == weights and score > previous, "exact odds improve at tier %d" % tier)
		previous = score
		check(tier < 6 or counts[0] == 0, "no Common from tier 6")
		check(tier < 9 or counts[1] == 0, "no Uncommon from tier 9")
		check(tier > 3 or counts[4] + counts[5] == 0, "no early legendary or mythic equipment")
		manager.ai_level = tier
		var foe = enemy_scene.instantiate()
		world.add_child(foe)
		check(foe.ai_level == tier and weights[foe.weapon.stats.rarity] > 0, "spawn follows HUD tier")
		check(foe.weapon.can_fire() and foe.weapon.current_ammo == foe.weapon.get_magazine_size(), "spawn initializes full equipment")
		var initial = foe.weapon.stats
		if tier == 1:
			check(foe.warning_duration >= 0.5 and is_equal_approx(foe.aim_error_limit, deg_to_rad(12)), "entry grace")
			check(is_equal_approx(initial.projectile_speed, foe.drop_stats.projectile_speed * 0.75), "grace does not affect loot")
		manager.ai_level = mini(tier + 1, 10)
		check(foe.ai_level == tier and foe.weapon.stats == initial, "no mid-fight rerolls")
		foe.free()
	var attacker = enemy_scene.instantiate()
	world.add_child(attacker)
	attacker.set_physics_process(false)
	attacker.position = perry.position + Vector2.LEFT * 210
	attacker.player_ref = perry
	attacker.ai_level = 1
	var gun = attacker.weapon
	gun.stats = catalog.CATALOG[9]
	gun.current_ammo = 8
	attacker.prepare_shot(0.01)
	check(attacker.attack_warning.visible and gun.current_ammo == 8, "burst warns first")
	attacker.prepare_shot(attacker.warning_duration)
	attacker.prepare_shot(0.01)
	check(gun.current_ammo == 7 and not gun.can_fire(), "weapon timer gates follow-ups")
	for i in 2:
		await create_timer(0.12).timeout
		attacker.prepare_shot(0.12)
	check(gun.current_ammo == 5 and attacker.burst_shots_remaining == 0, "three shots from one tell")
	attacker.prepare_shot(1.0)
	check(not attacker.can_attack and attacker.attack_cooldown_remaining >= 0.9 and not attacker.attack_warning.visible, "recovery after last shot")
	await create_timer(0.12).timeout
	attacker.can_attack = true
	attacker.ai_level = 10
	attacker.fire_weapon()
	check(attacker.burst_shots_remaining == 4, "late burst capped at five")
	attacker.apply_stun(0.2)
	check(attacker.burst_shots_remaining == 0 and not attacker.can_attack, "stun ends burst")
	gun.stats = catalog.CATALOG[0]
	check(not attacker._rapid_fire(), "starter stays single")
	attacker.free()
	var scarce: Dictionary = catalog.pools.duplicate()
	for rarity in [1,2,3,4]:
		scarce.erase(rarity)
	check(catalog.resolve(catalog.WEIGHTS[9], scarce, 0).rarity == WeaponStats.Rarity.MYTHIC, "missing pools cannot reintroduce Common")
	manager.reset_run_state()
	perry.upgrade_in_progress = true
	var last_luck := -1.0
	for i in 3:
		var base := 1 + 5 * i
		check(bar.tier == base and bar.progress == 0, "fresh difficulty band")
		var boss = load("res://PerryParry/scenes/boss_enemy.tscn").instantiate()
		boss.kind = i
		world.add_child(boss)
		check(boss.max_health == [15000,24000,38000][i] and boss.current_health == boss.max_health, "boss HP independent of AI")
		boss.free()
		for k in manager.ARENA_KILLS[i]:
			manager.record_kill()
			perry.gain_xp(manager.enemy_xp(manager.ai_level))
			if k == 53:
				check(bar.tier == base and bar.progress > 0, "54 kills do not exhaust a dungeon")
		check(perry.player_level == [17,28,38][i], "arena XP pacing")
		check(bar.tier == base + 2, "kills cannot consume the wave budget")
		for w in manager.ARENA_WAVES[i]:
			manager.record_wave_cleared()
			var total := 0.0
			for rarity in 6:
				total += manager.rarity_weight(rarity)
			check(is_equal_approx(total, 100.0) and manager.rarity_weight(5) >= last_luck, "loot odds")
			last_luck = manager.rarity_weight(5)
		manager.record_kill()
		check(bar.tier == base + 4 and bar.progress == 0, "depth cap")
		if i < 2:
			manager.descend()
	manager.start_overtime_scaling()
	check(bar.tier == 16, "overtime unlocks final band")
	for k in 170:
		manager.record_kill()
	check(bar.tier == 20 and manager.ai_level == 10 and manager.rarity_weight(5) == 3.0, "difficulty capped")
	perry.parried_in_current_window = true
	for k in 10:
		perry.increment_combo()
		perry._reward_parry(null, perry)
	check(perry.parry_level == 2 and perry.current_parry_xp == 4 and perry.parry_xp_to_next == 14, "every fifth parry counts past combo cap")
	perry.combo_timer = 0.0
	perry.increment_combo()
	check(perry.parry_streak == 1, "expired parry streak resets")
	perry.grant_free_level(true)
	check(perry.parry_xp_to_next == 20 and perry.current_parry_xp == 4, "constant parry cost increase")
	perry.pending_upgrade_queue.clear()
	perry.upgrade_in_progress = false
	var elite = enemy_scene.instantiate()
	elite.position = Vector2(180, 250)
	elite.xp_shard_scene = null
	elite.death_sound = null
	elite.drop_chance = 1.0
	world.add_child(elite)
	var equipped: WeaponStats = elite.weapon.stats
	elite.die()
	await create_timer(0.6).timeout
	var drop := get_first_node_in_group("FloorWeapons")
	check(drop != null and drop.stats == equipped and equipped.rarity >= WeaponStats.Rarity.RARE, "tier 10 drop matches spawned equipment")
	var hud = load("res://PerryParry/scenes/hud.tscn").instantiate()
	world.add_child(hud)
	check(hud.get_node("%DifficultyBar").tier == 20, "new HUD inherits run difficulty")
	hud.free()
	manager.reset_run_state()
	check(bar.tier == 1 and bar.progress == 0, "new run resets HUD")
	if "capture" in OS.get_cmdline_user_args():
		await preview(manager, perry.hud)
	world.queue_free()
	await process_frame
	print("Difficulty finished: %d failure(s), 10000 rolls" % failures)
	quit(1 if failures else 0)

func preview(manager, hud) -> void:
	root.size = Vector2i(1152,648)
	for i in range(4):
		if i == 1:
			hud.wave_label.show()
			hud.wave_label.text = "WAVE 3/5 - ENEMIES: 12"
		elif i == 2:
			hud.wave_label.hide()
			hud.boss_box.show()
		elif i == 3:
			hud.boss_box.hide()
			hud.survival_label.show()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("perry-tier-%d.png" % i))
		for k in range(19):
			manager.record_kill()
