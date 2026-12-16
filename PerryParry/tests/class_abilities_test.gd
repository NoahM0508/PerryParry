extends SceneTree

var failures := 0
var manager
var world: Node2D
var player
const CORE := UpgradeData.UpgradeType.CORE

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func capture(label: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		for i in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + label + ".png")

func spawn() -> void:
	player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	player.god_mode = false
	world.add_child(player)
	player.position = Vector2(550,330)
	player.set_physics_process(false)
	player.parry_xp_to_next = 1000

func catch_shot(perfect: bool = true) -> Projectile:
	player.is_parrying = true
	player.parry_aim_direction = Vector2.RIGHT
	player.parry_active_timer = 0.18
	var bullet = load("res://PerryParry/scenes/Pistol_Projectile.tscn").instantiate()
	bullet.position = player.position + Vector2(50,0 if perfect else 22)
	world.add_child(bullet)
	bullet.set_physics_process(false)
	check(player.try_parry_projectile(bullet), "valid catch")
	player.is_parrying = false
	return bullet

func grant(id: String) -> void:
	var data = manager.get_upgrade_by_id(id)
	var card = manager.build_card(data, player.upgrades)
	card.bonus_amount = data.increase_amount
	check(manager.apply_card(card,player.upgrades), "apply " + id)
	player.rebuild_stats()
	player.rebuild_stats()

func run() -> void:
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var menu = current_scene.build_panel
	menu.open()
	menu._show_pool(CORE)
	for index in range(3):
		menu._choose(index)
		var deck = manager.get_pool(CORE)
		check(deck.size() == 5 and menu.cards.get_child_count() == 5, "five visible cores")
		var full := PlayerUpgrades.new()
		full.max_upgrade_slots = 0
		for id in ["damage_buff", "window_extension", "parry_accuracy"]:
			var shared = manager.get_upgrade_by_id(id)
			check(shared in deck and shared.class_index == -1 and not manager.set_card_enabled(shared, false), "always enabled: " + id)
			check(manager.apply_card(manager.build_card(shared, full), full) and full.core_levels.has(id), "slot-free: " + id)
		check(full.player_levels.is_empty() and full.parry_levels.is_empty(), "no regular slots used")
		for card in deck:
			check(card.class_index in [-1,index], "class filters preview")
		await capture("class-" + str(index))
	menu.hide()
	await capture("class-home")
	current_scene.queue_free()
	await process_frame
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	for index in range(3):
		manager.build_index = index
		spawn()
		for pool in ["player","parry"]:
			for attempt in range(20):
				for card in manager.generate_cards(player.upgrades,pool):
					check(card.upgrade.class_index in [-1,index], "no foreign class offers")
		for data in manager.core_upgrades:
			if data.class_index not in [-1,index]:
				check(not manager.apply_card(manager.build_card(data,player.upgrades),player.upgrades), "reject foreign core")
		match index:
			0:
				grant("resonance")
				grant("golden_eye")
				check(player.get_perfect_angle() == 22 and player.get_current_cone_angle() == 60, "sweet spot only")
				catch_shot(false)
				check(player.echo_timer == 0, "normal catch does not echo")
				var first := catch_shot()
				catch_shot()
				await process_frame
				var echoes := get_nodes_in_group("Projectiles").filter(func(b): return b.is_echo)
				check(echoes.size() == 1 and echoes[0].damage == roundi(first.damage * 0.5) and echoes[0].shooter == player, "one upgraded echo during cooldown")
			1:
				grant("rampart")
				grant("reforge")
				for i in range(4):
					catch_shot()
				check(player.shield == 25, "shield clamps at upgraded capacity")
				player.combat_stats.armor_rating = 2
				player.invincibility_timer = 0
				player.take_damage(12)
				check(player.health == player.max_health and player.shield == 15, "armor then shield")
				await capture("guard-shield")
				manager.save_player_state(player)
				player.free()
				spawn()
				check(player.shield == 15 and player.combat_stats.shield_capacity == 25, "shield restored after travel")
				player.invincibility_timer = 0
				player.take_damage(20)
				check(player.health == player.max_health - 5 and player.shield == 0, "only excess damages health")
			2:
				grant("long_stride")
				grant("tailwind")
				var gun = player.weapon_holder.get_weapon()
				var rate: float = gun.get_fire_rate()
				player.start_dash(Vector2.RIGHT)
				catch_shot()
				check(is_equal_approx(player.dash_cooldown_timer,player.dash_cooldown - 0.35), "parry refunds dash")
				player._physics_process(player.dash_duration + 0.01)
				check(is_equal_approx(player.surge_timer,1.2) and is_equal_approx(gun.get_fire_rate(),rate*1.1), "dash surge and fire synergy")
				player._physics_process(1.21)
				check(player.surge_timer == 0 and is_equal_approx(gun.get_fire_rate(),rate), "surge expires")
		manager.reset_run_state(player)
		check(player.shield == 0 and player.echo_timer == 0 and player.surge_timer == 0 and player.upgrades.core_levels.is_empty(), "fresh run")
		player.free()
		for shot in get_nodes_in_group("Projectiles"):
			shot.queue_free()
		await process_frame
	print("Class failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
