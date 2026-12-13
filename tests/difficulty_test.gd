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
		check(bar.tier == tier and bar.progress == 0, "tier boundary on HUD")
		var foe = enemy_scene.instantiate()
		world.add_child(foe)
		check(foe.ai_level == tier and weights[foe.weapon.stats.rarity] > 0, "spawn follows HUD tier")
		check(foe.weapon.can_fire() and foe.weapon.current_ammo == foe.weapon.get_magazine_size(), "spawn initializes full equipment")
		var initial = foe.weapon.stats
		for k in range(6):
			manager.record_kill()
			check(bar.progress == (0 if tier == 10 else (k+1)%6), "partial and capped progress")
		check(foe.ai_level == tier and foe.weapon.stats == initial, "no mid-fight rerolls")
		foe.free()
	var scarce: Dictionary = catalog.pools.duplicate()
	for rarity in [1,2,3,4]:
		scarce.erase(rarity)
	check(catalog.resolve(catalog.WEIGHTS[9], scarce, 0).rarity == WeaponStats.Rarity.MYTHIC, "missing pools cannot reintroduce Common")
	check(bar.tier == 10 and manager.total_kills == 60, "difficulty capped")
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
	check(hud.get_node("%DifficultyBar").tier == 10, "new HUD inherits run difficulty")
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
