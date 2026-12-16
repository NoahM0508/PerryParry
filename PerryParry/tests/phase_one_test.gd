extends "res://PerryParry/tests/combat_upgrade_test.gd"

func _run() -> void:
	create_timer(45.0).timeout.connect(func():
		push_error("Phase one tests timed out")
		quit(1))
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	world.add_child(player)
	for audio in player.get_node("Audio").get_children():
		audio.stream = null
	player.hud.hide()
	player.position = Vector2(140,120)
	if "capture" in OS.get_cmdline_user_args():
		await preview()
	else:
		await test_player_feedback()
		await test_retreat()
		await test_warnings()
		await test_breakable_cover()
	world.queue_free()
	await process_frame
	print("Phase one finished: %d failure(s), %d checks" % [failures, checks])
	quit(1 if failures else 0)

func test_player_feedback() -> void:
	player.execute_parry()
	check(player.anim.modulate.g < 0.5 and player.modulate.g == 1.0 and player.dash_particles.modulate.g == 1.0, "Active parry flashes red")
	player.start_dash(Vector2.RIGHT)
	await create_timer(0.26).timeout
	check(not player.is_parrying and player.anim.modulate.g == 1.0 and player.invincibility_timer > 0, "Dash overlap clears red without ending protection")
	await create_timer(0.6).timeout
	player.execute_parry()
	player.pending_upgrade_queue.assign(["player", "parry"])
	player.process_upgrade_queue()
	for i in range(2):
		var screen = get_first_node_in_group("UpgradeScreen")
		while screen.state != screen.State.CHOOSING:
			await process_frame
		check(paused and player.is_parrying, "Upgrade screen pauses the active window")
		if i == 0:
			screen.select_card(screen.offered_cards[0])
			screen.confirm_upgrade()
		else:
			screen.skip_upgrade()
		await screen.upgrade_finished
		await process_frame
	await create_timer(0.3).timeout
	check(not paused and not player.is_parrying and player.anim.modulate.g == 1.0 and player.invincibility_timer > 0, "Confirm and skip clear the parry tint after resuming")
	for i in range(8):
		var dir := Vector2.RIGHT.rotated(i * PI / 4.0)
		player.start_dash(dir)
		await physics_frame
		await physics_frame
		var trail: GPUParticles2D = player.dash_particles
		check(trail.emitting and not trail.local_coords and Vector2.RIGHT.rotated(trail.rotation).dot(dir) > 0.999 and (trail.position - Vector2(-3,-2)).dot(dir) < 0, "Trail follows dash direction %d" % i)
	await create_timer(0.25).timeout
	check(not player.dash_particles.emitting, "Trail stops emitting when the dash ends")

func make_attacker() -> CharacterBody2D:
	var foe := enemy_at(Vector2(280,120))
	# These collision fixtures require a center-line shot.
	foe.aim_error_limit = 0.0
	foe.weapon.stats = load("res://PerryParry/resources/weapons/Common/starter_pistol.tres").duplicate()
	foe.weapon.stats.fire_sound = null
	foe.weapon.current_ammo = 8
	foe.weapon.can_shoot = true
	foe.can_attack = true
	foe.change_state(foe.State.ATTACK)
	return foe

func test_retreat() -> void:
	player.position = Vector2(140,120)
	var foe := make_attacker()
	foe.ai_level = 5
	foe.current_health = 10
	foe.change_state(foe.State.COVER)
	await physics_frame
	foe._physics_process(0.01)
	check(foe.velocity.x > 0 and foe.attack_warning.visible and foe.weapon.current_ammo == 8, "Retreating enemy moves and warns")
	foe._physics_process(foe.warning_duration + 0.01)
	check(foe.weapon.current_ammo == 7 and foe.attack_cooldown_remaining < foe.attack_cooldown, "Faster return fire while fleeing")
	await clear_projectiles()
	foe.can_attack = true
	foe.weapon.can_shoot = true
	foe._physics_process(0.01)
	var barrier := wall_at(Vector2(210,120), Vector2(16,180))
	await physics_frame
	await physics_frame
	foe._physics_process(0.4)
	check(not foe.attack_warning.visible and foe.weapon.current_ammo == 7 and foe.current_state == foe.State.HEAL, "Cover cancels a retreat shot")
	foe._on_state_timer_timeout()
	check(foe.current_health > 10, "Heals while sheltered")
	barrier.queue_free()
	await physics_frame
	await physics_frame
	foe._physics_process(0.01)
	foe._physics_process(0.01)
	check(foe.current_state == foe.State.COVER and foe.attack_warning.visible, "Pursuit interrupts healing and restarts warning")
	foe.queue_free()
	await physics_frame

func test_warnings() -> void:
	player.position = Vector2(140,120)
	var foe := make_attacker()
	await physics_frame
	foe._physics_process(0.01)
	check(foe.attack_warning.visible and foe.weapon.current_ammo == 8, "Enemy warns before spending ammunition")
	foe.apply_chronoshift(1.0)
	foe._physics_process(0.4)
	check(foe.attack_warning.visible and foe.weapon.current_ammo == 8, "Chronoshift slows the wind-up")
	foe.apply_stun(0.2)
	check(not foe.attack_warning.visible, "Stun immediately removes the warning")
	foe._physics_process(0.25)
	foe.slow_timer = 0
	foe._physics_process(0.01)
	foe._physics_process(0.15)
	check(foe.weapon.current_ammo == 8 and foe.attack_warning.visible, "Fresh wind-up after stun")
	var ally := enemy_at(Vector2(210,120))
	await physics_frame
	foe._physics_process(0.2)
	check(not foe.attack_warning.visible and foe.weapon.current_ammo == 8, "Crossing ally cancels shot")
	ally.queue_free()
	await physics_frame
	await physics_frame
	foe._physics_process(0.01)
	player.position.x = 800
	foe._physics_process(0.35)
	check(not foe.attack_warning.visible and foe.weapon.current_ammo == 8, "Out-of-range target cancels shot")
	player.position.x = 140
	foe.change_state(foe.State.ATTACK)
	foe._physics_process(0.01)
	foe._physics_process(foe.warning_duration * 0.75)
	check(foe.attack_warning.urgent and foe.weapon.current_ammo == 8, "Warning changes color before release")
	foe._physics_process(foe.warning_duration * 0.26)
	check(not foe.attack_warning.visible and foe.weapon.current_ammo == 7, "One shot after warning")
	foe.weapon.can_shoot = true
	foe._physics_process(0.7)
	check(foe.attack_warning.visible, "Next warning overlaps cooldown")
	foe.die()
	check(not foe.attack_warning.visible, "Death cancels warning")
	await clear_projectiles()
	var boss = load("res://PerryParry/scenes/boss_enemy.tscn").instantiate()
	boss.position = Vector2(320,120)
	world.add_child(boss)
	boss.set_physics_process(false)
	await physics_frame
	boss.process_special_attacks(0.7)
	check(boss.attack_warning.visible, "Boss warns before throwing")
	boss.process_special_attacks(0.35)
	await process_frame
	check(not boss.attack_warning.visible and not get_nodes_in_group("Projectiles").is_empty(), "Boss releases a boulder after the warning")

func test_breakable_cover() -> void:
	await clear_projectiles()
	var foe := make_attacker()
	var block = load("res://PerryParry/scenes/destructible_wall.tscn").instantiate()
	block.position = Vector2(210,120)
	block.max_health = 40
	world.add_child(block)
	await physics_frame
	await physics_frame
	check(not foe.has_clear_firing_line(), "Secret barricades still block fire")
	block.add_to_group("CombatCover")
	check(not foe.can_see_player(), "Combat cover hides Perry from unaware enemies")
	foe._physics_process(0.01)
	check(foe.attack_warning.visible, "Alert attacker warns before firing at combat cover")
	var hp: int = player.health
	foe._physics_process(foe.warning_duration + 0.01)
	await create_timer(0.25).timeout
	check(block.current_health < 40 and player.health == hp, "Enemy projectile damages cover and stops before Perry")
	foe.queue_free()
	block.queue_free()

func preview() -> void:
	root.size = Vector2i(800,480)
	world.scale = Vector2(2.5,2.5)
	var foe := make_attacker()
	foe.position = Vector2(220,100)
	foe.prepare_shot(0.01)
	var other := make_attacker()
	other.position = Vector2(230,155)
	other.prepare_shot(0.01)
	other.prepare_shot(0.25)
	for i in range(3):
		player.position = Vector2(105,100)
		player.start_dash(Vector2.RIGHT.rotated(i*PI/4.0))
		await create_timer(0.15).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("perry-feedback-%d.png" % i))
		await create_timer(0.7).timeout
