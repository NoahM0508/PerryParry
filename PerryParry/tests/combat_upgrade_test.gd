extends SceneTree

const Effects = preload("res://PerryParry/scripts/combat_effects.gd")
var failures := 0
var checks := 0
var manager: Node
var world: Node2D
var player: CharacterBody2D
var enemy_scene: PackedScene
var bullet_scene: PackedScene

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + message)

func close(a: float, b: float) -> bool:
	return absf(a - b) < 0.001

func _run() -> void:
	create_timer(90.0).timeout.connect(func():
		push_error("Combat tests timed out")
		quit(1))
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	bullet_scene = load("res://PerryParry/scenes/Pistol_Projectile.tscn")
	player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	player.god_mode = false
	player.upgrades = PlayerUpgrades.new()
	world.add_child(player)
	for audio in player.get_node("Audio").get_children():
		if audio is AudioStreamPlayer or audio is AudioStreamPlayer2D:
			audio.stream = null
	player.position = Vector2.ZERO
	player.set_physics_process(false)
	player.set_process(false)
	player.parry_xp_to_next = 100000
	player.xp_to_next_level = 100000
	test_catalog()
	test_defenses()
	await test_weapons()
	await test_parries()
	await test_hits()
	await test_status_and_dash()
	await test_swept_projectiles()
	await test_dense_projectiles()
	await test_combinations()
	await create_timer(0.6).timeout
	check(not paused, "Combat tests did not accidentally open an upgrade screen")
	check(checks == 607, "All combat test sections executed")
	if "capture" in OS.get_cmdline_user_args():
		await preview_cards()
	world.queue_free()
	await process_frame
	print("Combat upgrade tests finished: %d failure(s), %d checks" % [failures, checks])
	quit(1 if failures else 0)

func reset_player() -> void:
	player.is_parrying = false
	player.is_dashing = false
	player.clear_dash_exceptions()
	player.upgrades = PlayerUpgrades.new()
	player.combat_stats.reset()
	player.max_health = 100
	player.health = 100
	player.invincibility_timer = 0.0
	player.crit_overload_timer = 0.0
	player.combo_count = 0
	player.position = Vector2.ZERO
	player.parry_xp_to_next = 100000

func grant(id: String, amount: float = -1.0) -> void:
	var upgrade: UpgradeData = manager.get_upgrade_by_id(id)
	var levels: Dictionary = manager.get_dictionary(upgrade.type, player.upgrades)
	var bonuses: Dictionary = manager.get_bonus_dictionary(upgrade.type, player.upgrades)
	levels[id] = int(levels.get(id, 0)) + 1
	bonuses[id] = float(bonuses.get(id, 0.0)) + (upgrade.increase_amount if amount < 0.0 else amount)
	player.rebuild_stats()

func enemy_at(point: Vector2, hp: int = 100) -> CharacterBody2D:
	var enemy = enemy_scene.instantiate()
	enemy.position = point
	enemy.xp_shard_scene = null
	enemy.floor_weapon_scene = null
	enemy.can_attack = false
	enemy.hit_sound = null
	enemy.death_sound = null
	world.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.max_health = hp
	enemy.current_health = hp
	return enemy

func bullet_at(point: Vector2, source: Node = null) -> Projectile:
	var bullet: Projectile = bullet_scene.instantiate()
	bullet.position = point
	bullet.shooter = source
	world.add_child(bullet)
	bullet.set_physics_process(false)
	return bullet

func wall_at(point: Vector2, size: Vector2, destructible: bool = false) -> StaticBody2D:
	var wall: StaticBody2D = load("res://PerryParry/scripts/destructible_wall.gd").new() if destructible else StaticBody2D.new()
	wall.position = point
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	shape.name = "CollisionShape2D"
	wall.add_child(shape)
	world.add_child(wall)
	return wall

func clear_projectiles() -> void:
	for bullet in get_nodes_in_group("Projectiles"):
		bullet.queue_free()
	await physics_frame
	await physics_frame

func test_catalog() -> void:
	check(manager.player_upgrades.size() == 21 and manager.parry_upgrades.size() == 15 and manager.core_upgrades.size() == 9, "Catalog loads all shared and class resources")
	var fields := {
		"armor": "armor_rating", "evasion": "evasion_chance", "damage_buff": "bonus_damage",
		"fire_rate": "fire_rate_multiplier", "life_steal": "life_steal", "max_hp": "bonus_max_health",
		"movement_speed": "bonus_move_speed", "Passive Regen": "passive_regen",
		"crit_overload": "crit_duration", "bullet_dup": "duplication_count", "explosive_ret": "retaliation_damage",
		"heal_deflect": "heal_on_deflect", "shockwave": "wave_damage", "window_extension": "window_extension",
		"parry_accuracy": "parry_accuracy_level", "kinetic_battery": "kinetic_battery", "bullet_vortex": "vortex_reach",
		"chronoshift": "slow_duration", "ricochet": "ricochet_bonus", "shrapnel_rounds": "shrapnel_rank",
		"dash_strike": "dash_damage", "heavy_caliber": "piercing_bonus", "berserker": "berserk_rate",
		"overclocked_chamber": "chamber_reduction", "demolitionist": "demolition_xp"
	}
	for id in fields:
		reset_player()
		var baseline = player.combat_stats.get(fields[id])
		grant(id)
		var value = player.combat_stats.get(fields[id])
		player.rebuild_stats()
		check(value != baseline and player.combat_stats.get(fields[id]) == value, "%s applies and rebuild is idempotent" % id)
		player.upgrades.reset_upgrades()
		player.rebuild_stats()
		check(player.combat_stats.get(fields[id]) == baseline, "%s resets without leaving a permanent buff" % id)
	fields.merge({"golden_eye":"perfect_angle_bonus", "resonance":"echo_fraction",
		"rampart":"shield_capacity", "reforge":"shield_gain",
		"long_stride":"surge_duration", "tailwind":"surge_fire_bonus"})
	var catalog: Array = manager.player_upgrades + manager.parry_upgrades + manager.core_upgrades
	fields.merge({
		"slipstream_wake": "wake_slow",
		"volatile_mag": "volatile_damage",
		"quickdraw": "reload_boost",
		"velocity_rounds": "velocity_bonus",
		"steady_aim": "spread_cut",
		"second_wind": "dash_cut",
		"scavenger": "pickup_bonus",
		"riposte_capacitor": "riposte_damage",
		"aegis_feedback": "feedback_damage",
		"counterforce": "counter_damage",
		"hair_trigger_guard": "guard_cut",
		"momentum_guard": "momentum_speed",
		"ironclad_guard": "guard_defense",
		"shatter_guard": "shatter_bonus",
	})
	check(catalog.size() == 45 and catalog.size() == fields.size(), "Every upgrade has a rarity check")
	var saved_class: int = manager.build_index
	var exclusions: Dictionary = manager.disabled_cards.duplicate()
	manager.disabled_cards.clear()
	for data in catalog:
		check(data.max_level >= 5 and data.repeatable, data.id + " supports five ranks")
		manager.build_index = maxi(0, data.class_index)
		var previous := 0.0
		var previous_five := 0.0
		var monotone := true
		for tier in UpgradeData.Rarity.values():
			reset_player()
			var offer: UpgradeCardData = manager.build_card(data, player.upgrades)
			offer.rarity = tier
			offer.bonus_amount = data.bonus_for(tier, manager.RARITY_MULTIPLIERS[tier])
			var applied: bool = manager.apply_card(offer, player.upgrades)
			player.rebuild_stats()
			var power := float(player.combat_stats.get(fields[data.id]))
			check(applied and power > previous and player.upgrades.get_upgrade_level(data.id, data.type) == 1, "%s scales at rarity %d" % [data.id,tier])
			previous = power
			var last := power
			for pick in range(2, 6):
				grant(data.id, offer.bonus_amount)
				var current := float(player.combat_stats.get(fields[data.id]))
				monotone = monotone and current >= last
				last = current
			monotone = monotone and last >= previous_five
			previous_five = last
		check(monotone, data.id + " scales through five picks across rarities")
	reset_player()
	for data in catalog:
		if data.type != UpgradeData.UpgradeType.CORE:
			for i in 5:
				grant(data.id, data.bonus_for(UpgradeData.Rarity.MYTHIC, 16))
	var limits := {
		"wake_slow": 60,
		"wake_shots": 45,
		"volatile_damage": 200,
		"reload_move": 50,
		"reload_boost": 75,
		"quick_fire": 60,
		"velocity_bonus": 80,
		"range_bonus": 60,
		"spread_cut": 60,
		"aim_crit": 30,
		"dash_cut": 35,
		"wind_guard": 45,
		"pickup_bonus": 300,
		"loot_chance": 35,
		"riposte_damage": 250,
		"riposte_pierce": 3,
		"feedback_damage": 140,
		"counter_damage": 140,
		"counter_push": 48,
		"guard_cut": 45,
		"momentum_speed": 60,
		"dash_refund": 1,
		"guard_defense": 60,
		"temp_gain": 25,
		"shatter_bonus": 35,
		"vortex_reach": 240,
		"vortex_speed": 720,
		"slow_duration": 1.8,
		"slow_fraction": 0.65,
		"crit_duration": 4,
		"crit_bonus": 1,
		"blast_radius": 132,
		"wave_radius": 130,
		"dash_exposure": 0.5,
		"berserk_rate": 120,
		"chamber_crit": 4,
		"chamber_reduction": 75,
		"ricochet_bonus": 5,
		"bounce_bonus": 0.6,
	}
	for field in limits:
		check(close(player.combat_stats.get(field), limits[field]), field + " reaches expected five-Mythic limit")
	check(CombatStats.SYNERGIES.size() == 7, "Seven automatic synergies")
	for key in CombatStats.SYNERGIES:
		var pair: Array = CombatStats.SYNERGIES[key]
		reset_player()
		for id in pair:
			var data: UpgradeData = manager.get_upgrade_by_id(id)
			for i in 2:
				grant(id, data.bonus_for(UpgradeData.Rarity.MYTHIC, 16))
		check(not player.combat_stats.active(key), key + " inactive at 2+2")
		grant(pair[0])
		check(not player.combat_stats.active(key), key + " inactive at 3+2")
		grant(pair[1])
		check(player.combat_stats.active(key), key + " active at 3+3")
		reset_player()
		check(not player.combat_stats.active(key), key + " clears on reset")
		for i in 3:
			grant(pair[1])
			if i < 2:
				grant(pair[0])
		check(not player.combat_stats.active(key), key + " inactive at 2+3")
	manager.build_index = saved_class
	manager.disabled_cards = exclusions
	reset_player()
	for id in ["kinetic_battery", "ricochet", "heavy_caliber", "shrapnel_rounds"]:
		var card: UpgradeCardData = manager.build_card(manager.get_upgrade_by_id(id), player.upgrades)
		var small: bool = id in ["kinetic_battery", "ricochet"]
		var base := 0.5 if small else 1.0
		var step := 0.2 if small else 0.5
		check(close(card.bonus_amount, base + card.rarity * step), "%s bonus matches rolled rarity" % id)
		for rarity in UpgradeData.Rarity.values():
			check(close(card.upgrade.bonus_for(rarity, manager.RARITY_MULTIPLIERS[rarity]), base + rarity * step), "%s rarity step %d" % [id, rarity])

func test_combinations() -> void:
	reset_player()
	player.reset_class_ability()
	for id in ["riposte_capacitor", "overclocked_chamber", "volatile_mag", "quickdraw", "shatter_guard", "kinetic_battery"]:
		for i in 3:
			grant(id)
	var data: WeaponStats = load("res://PerryParry/resources/weapons/Common/starter_pistol.tres").duplicate()
	data.damage = 10
	data.critical_chance = 0
	data.critical_damage = 2
	data.number_of_projectiles = 3
	data.fire_pattern = WeaponStats.FirePattern.SHOTGUN
	data.fire_sound = null
	player.weapon_holder.update_weapon(data)
	var gun = player.weapon_holder.get_weapon()
	var caught := bullet_at(Vector2(30, 0))
	player.deflect_projectile(caught)
	caught.get_parried(player)
	gun.current_ammo = 0
	player.apply_parry_success_effects(caught, null)
	check(player.riposte_ready and gun.battery_rounds > 0, "Catch banks charge and actual restored rounds")
	var target := enemy_at(Vector2(200, 0), 500)
	caught._damage_target(target)
	check(close(target.shatter_timer, 2.6) and close(target.shatter_bonus, 0.18), "Reflection applies Shatter")
	var threat := bullet_at(Vector2(50, 0))
	var distant := bullet_at(Vector2(140, 0))
	gun.current_ammo = 1
	gun.fire_weapon(Vector2.RIGHT, player)
	check(threat.is_queued_for_deletion() and not distant.is_queued_for_deletion(), "Flash Reload clears only nearby threats")
	check(not player.riposte_ready and gun.is_reloading, "One trigger spends charge")
	var pellets := 0
	var valid := true
	for shot in get_nodes_in_group("Projectiles"):
		if shot.shooter != player or shot == caught:
			continue
		pellets += 1
		valid = valid and shot.critical and shot.damage == 67 and shot.piercing_remaining >= 1 and shot.siphon
		if pellets == 1:
			var before: int = target.current_health
			shot._damage_target(target)
			check(before - target.current_health == roundi(roundi(shot.damage * 1.15) * 1.18), "Siphon applies only to marked targets")
	check(pellets == 3 and valid, "All three last-round pellets inherit charge, pierce and guaranteed crit")
	target.queue_free()
	await clear_projectiles()
	reset_player()
	for id in ["bullet_vortex", "chronoshift", "ricochet", "parry_accuracy", "aegis_feedback", "shockwave", "slipstream_wake", "dash_strike"]:
		for i in 3:
			grant(id)
	var incoming := bullet_at(Vector2(100, 0))
	player.pull_vortex_projectiles(0.01)
	check(incoming.slow_timer > 0, "Event Horizon slows before a catch")
	player.is_perfect_parry = true
	player.deflect_projectile(incoming)
	incoming.get_parried(player)
	check(incoming.prism and incoming.ricochet_remaining in [2, 3], "Prism adds one reflected bounce")
	target = enemy_at(Vector2(125, 0), 500)
	target.attack_warning.show()
	player.health = 50
	player.apply_parry_success_effects(incoming, target)
	check(target.current_health == 434 and player.health == 54 and not target.attack_warning.visible, "Bastion combines both waves and rewards an interrupt")
	target.position = Vector2(20, 0)
	player.start_dash(Vector2.RIGHT)
	player.tick_wakes(0.01)
	player.process_dash_strike(Vector2.ZERO, Vector2(40, 0))
	check(target.current_health == 380, "Tempest amplifies a hit inside the wake")
	var plain := Node2D.new()
	world.add_child(plain)
	plain.add_to_group("Enemies")
	plain.position = Vector2(10, 0)
	player.process_dash_strike(Vector2.ZERO, Vector2(40, 0))
	check(player._dash_targets.has(plain.get_instance_id()), "Tempest accepts enemies without wake_timer")
	plain.free()
	target.queue_free()
	await clear_projectiles()

func test_defenses() -> void:
	reset_player()
	grant("armor")
	player.take_damage(10)
	check(player.health == 92, "Armor reduces incoming damage by its flat value")
	player.invincibility_timer = 0
	player.take_damage(1)
	check(player.health == 92, "Armor cannot turn weak attacks into healing")
	grant("evasion")
	check(close(player.combat_stats.get_effective_evasion_chance(), 2.5 / 52.5), "Evasion uses consistent units in the existing diminishing-returns curve")
	player.combat_stats.evasion_chance = 1000000.0
	seed(123)
	player.take_damage(80)
	check(player.health == 92 and player.combat_stats.get_effective_evasion_chance() < 1.0, "A successful dodge prevents damage; finite rating never guarantees invulnerability")
	grant("max_hp")
	check(player.max_health == 110 and player.health == 102, "Max HP adds capacity and the matching health delta once")
	player.health = 50
	grant("Passive Regen", 1.5)
	player.process_passive_regen(0.5)
	check(player.health == 50, "Regen keeps fractional healing until a full point accrues")
	player.process_passive_regen(0.5)
	check(player.health == 51, "Regen restores the accumulated whole amount")
	player.upgrades.reset_upgrades()
	player.health = 110
	player.rebuild_stats()
	check(player.max_health == 100 and player.health == 100, "Removing max HP clamps health to the new maximum")

func test_weapons() -> void:
	reset_player()
	grant("fire_rate")
	grant("damage_buff")
	var stats: WeaponStats = load("res://PerryParry/resources/weapons/Common/starter_pistol.tres").duplicate()
	stats.damage = 10
	stats.critical_chance = 0
	stats.magazine_size = 8
	stats.fire_rate = 5
	stats.reload_time = 1.5
	stats.fire_sound = null
	player.weapon_holder.update_weapon(stats)
	var weapon = player.weapon_holder.get_weapon()
	check(weapon.current_ammo == 10 and weapon.get_magazine_size() == 10, "Newly equipped weapon initializes with upgraded magazine capacity")
	check(close(weapon.get_fire_rate(), 6.0) and close(weapon.get_damage(), 12.0), "Fire rate and flat damage modify the equipped weapon")
	grant("berserker")
	player.health = 40
	check(not player.combat_stats.is_berserking(player.health, player.max_health), "Berserker is inactive at exactly 40% health")
	player.health = 39
	check(close(weapon.get_fire_rate(), 6.9) and close(weapon.get_reload_time(), 1.5 / 1.4), "Berserker grants fire-rate and reload-speed bonuses below 40%")
	check(player.combat_stats.is_berserking(player.health, player.max_health), "Berserker movement condition uses live health")
	Input.action_press("Right")
	player._physics_process(0.01)
	Input.action_release("Right")
	check(close(player.velocity.x, 225.0), "Berserker increases actual player movement speed by 25%")
	player.position = Vector2.ZERO
	player.health = 100
	check(close(weapon.get_fire_rate(), 6.0) and close(weapon.get_reload_time(), 1.5), "Healing removes Berserker without changing permanent stats")
	grant("overclocked_chamber")
	stats.critical_chance = 1.0
	stats.critical_damage = 2.0
	check(close(weapon.get_damage(true), 30.0) and close(weapon.get_damage(false), 24.0), "Overclock adds 0.5 critical multiplier only to the last round")
	weapon.current_ammo = 1
	weapon.fire_weapon(Vector2.RIGHT, player)
	check(weapon.is_reloading and close(weapon.reload_timer.wait_time, 1.005), "Last round shortens the upcoming reload by 33%")
	weapon.restore_ammo(2)
	check(weapon.current_ammo == 2 and not weapon.is_reloading and weapon.reload_timer.is_stopped(), "Battery-style restoration cancels reload and makes restored rounds available")
	weapon.restore_ammo(100)
	check(weapon.current_ammo == weapon.get_magazine_size(), "Ammo restoration cannot overfill a magazine")
	weapon.current_ammo = 3
	weapon.reload()
	check(close(weapon.reload_timer.wait_time, 1.5), "Fast reload bonus is consumed, not permanent")
	weapon._on_reload_complete()
	await clear_projectiles()

func preview_cards() -> void:
	root.size = Vector2i(1152, 648)
	player.hud.hide()
	var screen = load("res://PerryParry/scenes/upgrade_screen.tscn").instantiate()
	world.add_child(screen)
	await screen.open_upgrade_screen(PlayerUpgrades.new())
	var cards: Array[UpgradeCardData] = []
	for id in ["parry_accuracy", "shrapnel_rounds", "overclocked_chamber"]:
		cards.append(manager.build_card(manager.get_upgrade_by_id(id), PlayerUpgrades.new()))
	screen._display_cards(cards)
	screen.select_card(cards[0])
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("perry-combat-cards.png"))
	screen.skip_upgrade()
	await screen.upgrade_finished
	screen.queue_free()

func test_parries() -> void:
	reset_player()
	grant("parry_accuracy", 10)
	grant("damage_buff")
	grant("heavy_caliber", 1)
	grant("ricochet", 2)
	grant("shrapnel_rounds", 6)
	grant("bullet_dup", 2)
	grant("kinetic_battery", 2)
	grant("heal_deflect", 5)
	grant("crit_overload")
	var weapon = player.weapon_holder.get_weapon()
	weapon.current_ammo = 0
	player.health = 50
	player.is_parrying = true
	player.parry_aim_direction = Vector2.RIGHT
	player.parry_active_timer = 0
	var bullet := bullet_at(Vector2(40, 0))
	bullet.speed = 100
	bullet.damage = 10
	check(player.try_parry_projectile(bullet), "Active cone accepts an incoming projectile")
	check(bullet.direction.is_equal_approx(Vector2.RIGHT) and close(bullet.speed, 350), "Focus Beam aims straight at rank 10 and boosts reflected speed")
	check(absi(bullet.damage - 104) <= 1, "Reflection combines flat damage, Focus, perfect parry and the current combo (rounded 103.5 damage)")
	check(bullet.piercing_remaining == 3 and bullet.ricochet_remaining == 2 and bullet.shrapnel_count == 3, "Reflected shots inherit piercing, ricochet and shrapnel")
	check(player.health == 55 and weapon.current_ammo == 2 and player.get_crit_overload_bonus() == 0.25, "Parry grants heal, battery ammo and temporary critical chance")
	check(not player.try_parry_projectile(bullet) and player.health == 55, "The same bullet cannot grant parry rewards twice")
	await process_frame
	var copies := 0
	for copy in get_nodes_in_group("Projectiles"):
		copy.set_physics_process(false)
		if copy != bullet:
			if copy.is_echo:
				continue
			copies += 1
			check(copy.damage == bullet.damage and copy.shooter == player and copy.is_duplicate and copy.piercing_remaining == 3, "Duplicate preserves runtime damage, owner and piercing")
	check(copies == 2, "Duplication produces exactly the purchased number of copies")
	player.crit_overload_timer = 0
	check(player.get_crit_overload_bonus() == 0, "Critical overload expires")
	var guard_before: float = player.get_current_cone_angle()
	grant("window_extension", 0.08)
	check(close(player.get_parry_window(), 0.30) and player.get_current_cone_angle() > guard_before, "Window Extension adds time and guard coverage without changing Focus")
	await clear_projectiles()
	var boulder: Projectile = load("res://PerryParry/scenes/boulder.tscn").instantiate()
	boulder.core = true
	boulder.position = Vector2(40, 0)
	world.add_child(boulder)
	boulder.set_physics_process(false)
	check(player.try_parry_projectile(boulder) and boulder.shooter == player and boulder.is_parried, "Boulders use the shared parry and projectile upgrades")
	await clear_projectiles()
	reset_player()
	grant("bullet_vortex")
	player.is_parrying = true
	player.parry_aim_direction = Vector2.RIGHT
	bullet = bullet_at(Vector2(0, 100))
	player.pull_vortex_projectiles(0.1)
	check(bullet.global_position.distance_to(Vector2(52, 0)) < Vector2(0, 100).distance_to(Vector2(52, 0)), "Vortex pulls stray hostile bullets toward the guard")
	bullet.position = Vector2(0, 100)
	var wall := wall_at(Vector2(0, 50), Vector2(160, 16))
	await physics_frame
	await physics_frame
	bullet.position = Vector2(0, 100)
	player.pull_vortex_projectiles(0.1)
	check(bullet.position == Vector2(0, 100), "Vortex cannot pull bullets through walls")
	wall.queue_free()
	await clear_projectiles()

func test_hits() -> void:
	reset_player()
	grant("life_steal", 5)
	player.health = 50
	var enemy := enemy_at(Vector2(600, 200), 10)
	var bullet := bullet_at(Vector2(580, 200), player)
	bullet.piercing_remaining = 5
	bullet._on_body_entered(enemy)
	bullet._on_body_entered(enemy)
	check(enemy.current_health == 0 and player.health == 55 and bullet.piercing_remaining == 4, "One lethal hit awards kill healing once and spends one pierce")
	var second := bullet_at(Vector2(580, 200), player)
	second._on_body_entered(enemy)
	check(player.health == 55, "A second projectile cannot farm healing from an already-dead enemy")
	await clear_projectiles()
	enemy = enemy_at(Vector2(400, 100), 10)
	player.damage_nearby_enemies(Vector2(400, 100), 30, 10, false)
	check(player.health == 60, "Area-effect kills also grant life steal")
	grant("explosive_ret")
	var shooter := enemy_at(Vector2(800, 100), 100)
	var clustered := enemy_at(Vector2(820, 100), 100)
	var far_enemy := enemy_at(Vector2(950, 100), 100)
	bullet = bullet_at(Vector2(20, 0), player)
	player.apply_parry_success_effects(bullet, shooter)
	check(shooter.current_health == 80 and clustered.current_health == 80 and far_enemy.current_health == 100, "Explosive Retaliation centers on the original shooter and respects its radius")
	shooter.queue_free()
	clustered.queue_free()
	far_enemy.queue_free()
	await clear_projectiles()
	var wall := wall_at(Vector2(700, 200), Vector2(16, 64), true)
	wall.current_health = 30
	grant("demolitionist")
	var before_shards := world.get_child_count()
	Effects.deal_damage(wall, 10, player)
	Effects.deal_damage(wall, 10, player)
	await process_frame
	var xp_count := 0
	for child in world.get_children():
		if child.scene_file_path == "res://PerryParry/scenes/xp_shard.tscn":
			xp_count += 1
	check(wall.is_broken and xp_count == 1 and world.get_child_count() >= before_shards, "Demolitionist triples wall damage and drops exactly one bonus XP shard")
	check(player.health == 60, "Destroying a wall never grants enemy-kill healing")
	wall.queue_free()
	await physics_frame

func test_status_and_dash() -> void:
	reset_player()
	grant("shockwave")
	grant("chronoshift")
	var enemy := enemy_at(Vector2(60, 0), 100)
	var far_enemy := enemy_at(Vector2(600, 0), 100)
	var hostile := bullet_at(Vector2(110, 0), enemy)
	var friendly := bullet_at(Vector2(120, 0), player)
	player.apply_parry_success_effects(hostile, enemy)
	check(enemy.stun_timer == 1.5 and enemy.current_health == 90, "Shockwave damages and stuns nearby enemies for 1.5 seconds")
	check(enemy.slow_timer == 0.25 and far_enemy.slow_timer == 0 and hostile.slow_timer == 0.25 and friendly.slow_timer == 0, "Chronoshift is local and only slows hostiles")
	hostile.position = Vector2(300, 600)
	hostile.direction = Vector2.RIGHT
	hostile.speed = 100
	hostile._physics_process(0.2)
	check(close(hostile.position.x, 312) and hostile.speed == 100, "Chronoshift reduces actual hostile projectile travel without mutating base speed")
	hostile._physics_process(0.4)
	check(close(hostile.position.x, 350) and hostile.slow_timer == 0, "Projectile slow expires and restores full speed within a frame")
	enemy.can_attack = true
	enemy.fire_weapon()
	check(enemy.can_attack, "Stunned enemies cannot fire or consume attack cooldown")
	enemy._physics_process(0.25)
	check(enemy.velocity == Vector2.ZERO and close(enemy.stun_timer, 1.25), "Stun stops movement while its timer expires in real time")
	enemy.stun_timer = 0
	enemy.slow_timer = 0.5
	enemy.can_attack = false
	enemy.attack_cooldown_remaining = 1
	enemy._physics_process(0.2)
	check(close(enemy.attack_cooldown_remaining, 0.88), "Chronoshift slows enemy attack-cooldown progression")
	enemy.queue_free()
	far_enemy.queue_free()
	await clear_projectiles()
	grant("dash_strike")
	enemy = enemy_at(Vector2(50, 0), 100)
	player.start_dash(Vector2.RIGHT)
	check(close(player.velocity.length(), player.dash_speed * 1.25), "Dash Strike travels farther")
	check(close(player.invincibility_timer, player.invincibility_duration + 0.1), "Dash Strike adds protection")
	player.ignore_dash_enemies()
	check(enemy in player.get_collision_exceptions(), "Dash Strike temporarily permits passing through enemies")
	player.process_dash_strike(Vector2.ZERO, Vector2(80, 0))
	player.process_dash_strike(Vector2.ZERO, Vector2(80, 0))
	check(enemy.current_health == 88 and enemy.vulnerable_timer == 3.0, "Dash Strike hits each enemy once and applies 3-second vulnerability")
	Effects.deal_damage(enemy, 10, player)
	check(enemy.current_health == 75, "Vulnerability increases later damage by 25%")
	player.clear_dash_exceptions()
	check(player.get_collision_exceptions().is_empty(), "Dash completion restores ordinary collision")
	enemy._physics_process(3.1)
	Effects.deal_damage(enemy, 10, player)
	check(enemy.current_health == 65 and enemy.vulnerable_timer == 0, "Vulnerability expires without permanently changing defenses")
	enemy.queue_free()
	var barrier := wall_at(Vector2(50, 0), Vector2(16, 100))
	await physics_frame
	await physics_frame
	player.position = Vector2.ZERO
	player.start_dash(Vector2.RIGHT)
	player.ignore_dash_enemies()
	player.move_and_collide(Vector2(100, 0))
	check(player.position.x < 50, "Dash Strike still collides with walls")
	barrier.queue_free()
	player.clear_dash_exceptions()
	var boss = load("res://PerryParry/scenes/boss_enemy.tscn").instantiate()
	boss.position = Vector2(1000, 1000)
	world.add_child(boss)
	boss.set_physics_process(false)
	boss.apply_stun(1.5)
	boss.apply_stun(2.5)
	check(boss.stun_timer == 1.5, "Repeated stuns cannot lock the boss")
	boss.throw_elapsed = 1.9
	boss._physics_process(0.5)
	check(close(boss.throw_elapsed, 1.9), "Boss special-attack timer also respects stun")
	boss.stun_timer = 0
	boss.slow_timer = 0.5
	boss.throw_elapsed = 0
	boss._physics_process(0.2)
	check(close(boss.throw_elapsed, 0.1), "Boss special-attack timer also respects Chronoshift")
	boss.queue_free()
	await physics_frame

func test_swept_projectiles() -> void:
	reset_player()
	var enemy := enemy_at(Vector2(150, 300), 100)
	var bullet := bullet_at(Vector2(50, 300), player)
	bullet.speed = 1000
	bullet.direction = Vector2.RIGHT
	bullet.piercing_remaining = 1
	var enemy2 := enemy_at(Vector2(230, 300), 100)
	await physics_frame
	await physics_frame
	bullet._physics_process(0.3)
	check(enemy.current_health == 90 and enemy2.current_health == 90 and bullet.is_queued_for_deletion(), "Fast swept projectile hits two enemies with one additional pierce")
	enemy.queue_free()
	enemy2.queue_free()
	await clear_projectiles()
	var wall := wall_at(Vector2(200, 300), Vector2(16, 120))
	bullet = bullet_at(Vector2(150, 300), player)
	bullet.direction = Vector2.RIGHT
	bullet.speed = 1000
	bullet.ricochet_remaining = 1
	bullet.max_range = 500
	await physics_frame
	await physics_frame
	bullet._physics_process(0.1)
	check(bullet.direction.x < 0 and bullet.ricochet_remaining == 0 and not bullet.is_queued_for_deletion(), "Ricochet reflects from the wall normal and spends one bounce")
	bullet.max_range = 101
	bullet._physics_process(0.1)
	check(bullet.is_queued_for_deletion(), "Range counts distance traveled after ricochet, not distance from spawn")
	wall.queue_free()
	await clear_projectiles()
	bullet = bullet_at(Vector2(300, 300), player)
	bullet.damage = 100
	bullet.shrapnel_count = 3
	bullet.shrapnel_fraction = 0.4
	bullet._split()
	bullet._split()
	await process_frame
	var shards := 0
	for shard in get_nodes_in_group("Projectiles"):
		shard.set_physics_process(false)
		if shard != bullet:
			shards += 1
			check(shard.damage == 40 and shard.shrapnel_count == 0 and shard.is_shrapnel, "Shrapnel inherits damage fraction but cannot recursively split")
			shard.distance_travelled = shard.max_range - 0.0001
			shard._physics_process(1.0 / 60.0)
			check(shard.is_queued_for_deletion(), "Shrapnel expires at subpixel range remainder")
	check(shards == 3, "Multiple impacts cannot create unlimited shrapnel bursts")
	await clear_projectiles()
	player.is_parrying = true
	player.parry_aim_direction = Vector2.RIGHT
	bullet = bullet_at(Vector2(160, 0))
	bullet.direction = Vector2.LEFT
	bullet.speed = 1200
	bullet._physics_process(0.15)
	check(bullet.is_parried and player.health == 100, "A fast projectile crossing the cone is caught before player damage")
	await clear_projectiles()
	bullet = bullet_at(Vector2(-100, 0))
	bullet.direction = Vector2.RIGHT
	bullet.speed = 1000
	await physics_frame
	await physics_frame
	bullet._physics_process(0.1)
	check(not bullet.is_parried and player.health == 90, "A rear projectile bypasses the directional guard and damages Perry")
	await clear_projectiles()
	var shooter := enemy_at(Vector2(500, 500), 100)
	bullet = bullet_at(Vector2(800, 800), shooter)
	shooter.queue_free()
	await process_frame
	bullet._physics_process(0.1)
	check(not bullet.is_queued_for_deletion(), "An enemy projectile remains valid after its shooter is freed")
	await clear_projectiles()
	player.is_parrying = false
	player.parry_cooldown_timer = 0
	player.execute_parry()
	paused = true
	await create_timer(0.35, true).timeout
	check(player.is_parrying, "An upgrade pause freezes the active parry timer")
	paused = false
	await create_timer(0.3).timeout
	check(not player.is_parrying, "The parry window resumes and expires after unpausing")

func test_dense_projectiles() -> void:
	reset_player()
	var enemy := enemy_at(Vector2(-92, 300))
	var original := bullet_at(Vector2(-2, 300), player)
	var incoming := bullet_at(Vector2(-140, 300), enemy)
	var second := bullet_at(Vector2(-130, 300), player)
	await physics_frame
	check(enemy.find_incoming_projectile() == original, "Dodge checks include exact range across negative grid cells in tree order")
	original.position.x += 1
	await physics_frame
	check(enemy.find_incoming_projectile() == second, "Dodge grid refreshes and ignores hostile shots")
	check(incoming.monitorable and not original.monitorable, "Only incoming shots need to trigger the parry area")
	incoming.get_parried(player)
	await physics_frame
	check(enemy.find_incoming_projectile() == incoming, "Deflection changes dodge ownership")
	await clear_projectiles()

	# The center ray misses the 7 px body, but the edge of the shot overlaps.
	var source := bullet_at(Vector2(-180, 300), player)
	var fragment := source.make_copy(Vector2.RIGHT)
	fragment.is_shrapnel = true
	fragment.position = enemy.position + Vector2(2, 10)
	fragment.damage = 10
	fragment.piercing_remaining = 1
	world.add_child(fragment)
	fragment.set_physics_process(false)
	await physics_frame
	await physics_frame
	fragment._physics_process(0.001)
	check(enemy.current_health == 90 and fragment.piercing_remaining == 0, "Grazing overlap applies damage even if the center ray misses")
	fragment._physics_process(0.001)
	check(enemy.current_health == 90 and not fragment._finished, "Remaining inside a target does not spend another pierce")
	enemy.take_damage(20, player)
	enemy.take_damage(15, player)
	check(enemy.current_health == 55, "Simultaneous hits share feedback, not damage")
	enemy.queue_free()
	await clear_projectiles()
