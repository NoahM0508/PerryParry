extends SceneTree

const MAZE := "res://PerryParry/scenes/generated_dungeon.tscn"
const Roles := preload("res://PerryParry/scripts/enemy_roles.gd")
const Art := preload("res://PerryParry/scripts/descent_frames.gd")
var failures := 0
var manager
var player
var director

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",message)

func capture(title: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		for i in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-"+title+".png")

func take_gate(gate) -> void:
	if gate.descent_gate:
		player.position = gate.position + Vector2.DOWN * 52
		for step in range(42):
			await physics_frame
			if gate.transitioning:
				break
			player.move_and_collide(Vector2.UP * 3)
	else:
		gate._on_body_entered(player)
	check(gate.transitioning,"gate unlocked")
	if not gate.transitioning:
		quit(1)
		return
	await scene_changed
	player = current_scene.get_node("Perry")
	player.set_physics_process(false)
	director = current_scene.get_node_or_null("RunDirector")
	if not director:
		current_scene.set_physics_process(false)

func check_shop(id: String) -> void:
	var shops := get_nodes_in_group("DungeonSites")
	check(shops.size() == 1, "one clear merchant")
	if shops.size() != 1:
		return
	var shop = shops[0]
	var gate = current_scene.get_node("ArenaDoor")
	check(shop.shop_id == id and not shop.guarded and shop.kind == "merchant", "independent clear stock " + id)
	check(shop.position.distance_to(gate.position) > 124, "merchant clear of gate")
	var before = player.position
	player.position = shop.position
	check(not player.test_move(player.global_transform,Vector2.ZERO,null,0.08,true) and shop._in_reach(), "merchant on open floor " + id)
	player.position = before

func trial(depth: int, number: int) -> void:
	var maze = current_scene
	var previous = maze.used_seed
	var waves_before: int = manager.band_waves
	var door := 2 if number == 1 else 1
	await take_gate(maze.gates[door])
	check(director.wave_enemy_counts.size() == [3,5][number-1]+depth-1, "regular wave count")
	check(not current_scene.get_node("ArenaDoor").is_unlocked, "locked at start")
	director.wave_enemy_counts.fill(1)
	await create_timer(1.05).timeout
	for i in range(director.wave_enemy_counts.size()):
		director._on_spawn_timer_timeout()
		await process_frame
		await process_frame
		for enemy in director.active_wave_enemies.duplicate():
			check(not enemy.is_in_group("Boss") and enemy.role == Roles.select(i,depth),"trial roster")
			enemy.queue_free()
		for j in range(4):
			await process_frame
	var exit_gate = current_scene.get_node("ArenaDoor")
	var bosses := get_nodes_in_group("Boss")
	var expected := (depth - 1)*number
	check(bosses.size() == expected,"guardian count %d-%d" % [depth,number])
	if expected:
		check(not exit_gate.is_unlocked and director.finale, "guardians block exit")
		check(bosses.filter(func(b):return b.kind == b.Kind.OOZE).size() == number,"oozes")
		check(bosses.filter(func(b):return b.kind == b.Kind.MAGE).size() == (number if depth == 3 else 0),"mages")
		for foe in bosses:
			check(foe.trial and foe.health_bar.visible, "trial health bar")
			check(not foe.test_move(foe.global_transform,Vector2.ZERO,null,0.08,true),"open spawn %s" % foe.position)
			foe.set_physics_process(false)
		for i in range(bosses.size()):
			bosses[i].die()
			await process_frame
			await process_frame
			check(exit_gate.is_unlocked == (i == bosses.size()-1),"only final guardian opens exit")
	check(exit_gate.is_unlocked and manager.cleared_arena_rooms_count == number, "one seal")
	check(manager.band_waves == waves_before + director.wave_enemy_counts.size(), "ordinary waves only, including pre-guardian wave")
	check_shop("arena%d" % number)
	check(not player.hud.is_overtime and manager.records.current.wins == 0,"arena is not victory")
	await take_gate(exit_gate)
	check(current_scene.used_seed == previous and manager.dungeon.seals.has(door),"trial return")

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	for depth in [1,2,3]:
		var pool := {}
		for i in range(24):
			pool[Roles.select(i,depth)] = true
		check(pool.has(Roles.Kind.IMP) == (depth >= 2) and pool.has(Roles.Kind.BRUTE) == (depth == 3), "demon arrival")
		check(pool.size() == [3,4,2][depth-1], "stage lineup")
	for index in range(3):
		manager.build_index = index
		change_scene_to_file(MAZE)
		await scene_changed
		player = current_scene.perry
		current_scene.set_physics_process(false)
		player.set_physics_process(false)
		check(player.anim.sprite_frames == Art.hero(index), "class sheet")
		for anim in ["Idle","Walk","Dash","Parry","Flinch","Die"]:
			check(player.anim.sprite_frames.has_animation(anim),"class animation")
		for i in range(2):
			var foe = current_scene.Enemy.instantiate()
			foe.role = Roles.Kind.IMP if i == 0 else Roles.Kind.BRUTE
			foe.position = player.position + Vector2(64+i*64,0)
			current_scene.add_child(foe)
			foe.set_physics_process(false)
			foe.update_animation()
		await capture("class%d" % index)
		manager.reset_run_state()
	manager.build_index = 0
	var start = load(MAZE).instantiate()
	start.layout_seed = 42
	change_scene_to_node(start)
	await scene_changed
	player = current_scene.perry
	player.set_physics_process(false)
	current_scene.set_physics_process(false)
	player.health = 67
	player.player_level = 11
	player.upgrades.player_levels["armor"] = 2
	player.weapon_holder.get_weapon().current_ammo = 3
	var seeds := []
	for depth in [1,2,3]:
		check(manager.depth == depth and manager.dungeon.seals.is_empty(),"fresh seals")
		check(not seeds.has(current_scene.used_seed),"different dungeon")
		seeds.append(current_scene.used_seed)
		check(manager.records.current.seed == "42" and player.health == mini(67, 100 - 20 * (depth - 1)) and player.player_level == 11, "campaign continuity with Ember cap")
		check(player.weapon_holder.get_weapon().current_ammo == 3 and player.upgrades.player_levels.armor == 2,"ammo and upgrades")
		check(manager.dungeon.sold.is_empty() and manager.dungeon.blessings.is_empty() and manager.dungeon.dead.is_empty(),"fresh encounters")
		check(manager.pact_count("ember") == depth-1,"persistent pacts")
		manager.dungeon.blessings.ember = "power"
		manager.dungeon.sold.heal = true
		await trial(depth,1)
		await trial(depth,2)
		await take_gate(current_scene.gates[0])
		var gate = current_scene.get_node("ArenaDoor")
		check(not gate.is_unlocked, "no early descent")
		await create_timer(1.05).timeout
		director._on_spawn_timer_timeout()
		await process_frame
		await process_frame
		var boss = get_first_node_in_group("Boss")
		for step in range(360):
			if boss.can_see_player():
				break
			await physics_frame
		check(boss.can_see_player(),"boss reaches sight from spawn: %s at %s" % [boss.title(),boss.position])
		boss.set_physics_process(false)
		boss.cancel_warning()
		boss.throw_elapsed = 0.0
		boss.casting_ice = false
		check(boss.kind == depth-1 and not boss.trial, "correct solo boss")
		player.position = boss.position + Vector2(-98,0)
		player.get_node("Camera2D").reset_smoothing()
		boss.update_animation()
		await physics_frame
		await physics_frame
		await capture("boss%d" % depth)
		if depth == 2:
			check(player.health == 60 and player.max_health == 60, "two Ember pacts cap restored HP")
			boss.process_special_attacks(0.8)
			check(boss.casting_ice and boss.attack_warning.visible,"marked ice")
			await capture("icecast")
			player.position.y += 48
			boss.process_special_attacks(0.85)
			check(player.health == 60 and not boss.casting_ice,"sidestep ice")
			boss.process_special_attacks(0.76)
			boss.process_special_attacks(0.35)
			await process_frame
			check(get_node_count_in_group("Projectiles") >= 5,"mage volley")
		if depth == 3:
			boss.volley = 1
			boss.process_special_attacks(0.72)
			boss.process_special_attacks(0.35)
			await process_frame
			check(get_node_count_in_group("Projectiles") == 12,"demon ring")
		var coins = manager.coins
		boss.die()
		boss.die()
		await process_frame
		await process_frame
		check(manager.coins == coins+1, "one kill")
		check_shop("boss")
		check(manager.band_waves == manager.ARENA_WAVES[depth-1], "boss does not credit a wave")
		if depth < 3:
			check(gate.is_unlocked and not director.is_overtime_active and manager.records.current.wins == 0, "gate not win")
			await capture("exit%d" % depth)
			await take_gate(gate)
			check(manager.coins == coins+1 and manager.cleared_arena_rooms_count == 0,"wallet and seal reset")
			check(player.position == current_scene.tiles.map_to_local(current_scene.rooms[Vector2i.ZERO].center),"start room")
		else:
			await create_timer(2.6).timeout
			check(gate.overtime_ready and not director.is_overtime_active and not manager.overtime_scaling, "shopping window before overtime")
			player.position = gate.position + Vector2.DOWN * 48
			var interact := InputEventAction.new()
			interact.action = "E"
			interact.pressed = true
			gate._unhandled_input(interact)
			check(manager.overtime_scaling and manager.difficulty_tier() == 16, "overtime band begins on interact")
			check(not gate.is_unlocked and director.is_overtime_active and manager.records.current.wins == 1, "final victory")
			director._on_overtime_timer_timeout()
			await process_frame
			await process_frame
			for enemy in get_nodes_in_group("Enemies"):
				check(enemy.role in [Roles.Kind.IMP,Roles.Kind.BRUTE], "demon overtime")
	manager.records.finish(manager,player,true)
	check(manager.records.last.seals == 6 and manager.records.profile.totals.wins == 1, "six seals, one win")
	manager.reset_run_state()
	check(manager.depth == 1 and manager.pact_count("ember") == 0,"new run")
	print("Descent failures: ",failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
