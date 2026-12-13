extends SceneTree

const Catalog = preload("res://PerryParry/scripts/enemy_loadouts.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ", message)
		failures += 1

func capture(label: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		for i in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + label + ".png")

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	var maze = load("res://PerryParry/scenes/generated_dungeon.tscn").instantiate()
	maze.layout_seed = 42
	root.add_child(maze)
	current_scene = maze
	maze.set_physics_process(false)
	var player = maze.perry
	player.god_mode = true
	player.set_physics_process(false)
	await physics_frame
	var camera = player.get_node("Camera2D")
	check(maze.vaults.size() == 2, "two hidden vaults")
	var wall = get_first_node_in_group("SecretWalls")
	var entry = maze.tiles.local_to_map(wall.position)
	var center = maze.vaults[entry]
	check(not maze.floor_cells.has(center), "vault hidden before breach")
	player.position = wall.position - Vector2((center-entry).sign()) * 72
	camera.reset_smoothing()
	await capture("vault-wall")
	wall.take_damage(500)
	await process_frame
	await process_frame
	check(maze.floor_cells.has(center) and maze.run.broken.has(entry), "secret floor revealed")
	player.position = maze.tiles.map_to_local(center) + Vector2(0,48)
	camera.reset_smoothing()
	await capture("vault")
	var reward
	for item in get_nodes_in_group("Treasure"):
		if item.room_id == center:
			reward = item
	reward._open(player)
	reward._open(player)
	await process_frame
	check(get_nodes_in_group("FloorWeapons").size() == 1, "secret grants loot once")
	check(get_first_node_in_group("FloorWeapons").stats.rarity >= WeaponStats.Rarity.RARE, "premium rarity")
	var pos = maze.guarded_chests.keys()[0]
	var chest = maze.guarded_chests[pos]
	player.position = chest.position + Vector2.DOWN * 64
	camera.reset_smoothing()
	maze._physics_process(0.0)
	chest._open(player)
	check(not maze.run.opened.has(pos), "guards lock chest")
	for enemy in get_nodes_in_group("Enemies"):
		enemy.set_physics_process(false)
		enemy.drop_chance = 0
		enemy.xp_shard_scene = null
	await capture("guards")
	for enemy in get_nodes_in_group("Enemies"):
		enemy.die()
	check(not chest.guarded, "last defender opens chest")
	chest._open(player)
	await process_frame
	check(maze.run.opened.has(pos), "guard reward collected")
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	maze = current_scene
	check(maze.floor_cells.has(center) and maze.run.opened.has(center), "vault stays open on return")
	for item in get_nodes_in_group("Treasure"):
		if item.room_id == center:
			item._open(maze.perry)
	await process_frame
	check(get_nodes_in_group("FloorWeapons").is_empty(), "no duplicate vault drop on reload")
	maze.set_physics_process(false)
	player = maze.perry
	player.set_physics_process(false)
	player.god_mode = true
	player.position = maze.tiles.map_to_local(maze.rooms[Vector2i.ZERO].center)
	player.get_node("Camera2D").reset_smoothing()
	var pair := []
	for offset in [Vector2(64,0),Vector2(64,64)]:
		var foe = maze.Enemy.instantiate()
		foe.position = player.position + offset
		maze.add_child(foe)
		foe.set_physics_process(false)
		foe.current_health = 1000
		pair.append(foe)
	await physics_frame
	for data in Catalog.CATALOG:
		if data.rarity != WeaponStats.Rarity.MYTHIC:
			continue
		check(data.hit_effect != WeaponStats.HitEffect.NONE, "every mythic has an effect")
		player.weapon_holder.update_weapon(data)
		var gun = player.weapon_holder.get_weapon()
		gun.aim_at_cursor = false
		gun.fire_weapon(Vector2.RIGHT,player)
		var shot = get_first_node_in_group("Projectiles")
		shot.position = pair[0].position
		shot._hit_target(pair[0])
		if data.hit_effect == WeaponStats.HitEffect.FREEZE:
			check(pair[0].freeze_timer == 1 and pair[0].stun_timer == 1, "full second of freeze")
			await capture("ice")
			pair[0]._physics_process(0.95)
			check(pair[0].freeze_timer > 0 and pair[0].velocity.is_zero_approx(), "immobilized")
			pair[0]._physics_process(0.06)
			check(pair[0].freeze_timer == 0 and pair[0].stun_timer == 0, "enemy thaws")
		else:
			check(pair[1].current_health == 1000 - roundi(shot.damage * 0.5), "one half-damage chain")
			await capture("chain")
		await process_frame
	var boss = load("res://PerryParry/scenes/boss_enemy.tscn").instantiate()
	maze.add_child(boss)
	boss.set_physics_process(false)
	boss.freeze()
	boss._physics_process(1.01)
	boss.freeze()
	check(boss.freeze_timer == 0 and boss.thaw_protection > 0, "boss cannot be permanently frozen")
	print("Vault and loot failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
