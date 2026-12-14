extends SceneTree

const MAZE := "res://PerryParry/scenes/generated_dungeon.tscn"
var failures := 0
var maze
var player
var manager

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ", message)
		failures += 1

func capture(title: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		for i in range(5):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-" + title + ".png")

func enter(kind: String):
	var pos = maze.encounters.find_key(kind)
	player.position = maze.tiles.map_to_local(maze.rooms[pos].center) + Vector2(0,40)
	player.get_node("Camera2D").reset_smoothing()
	maze._physics_process(0.01)
	for enemy in get_nodes_in_group("Enemies"):
		enemy.set_physics_process(false)
		enemy.xp_shard_scene = null
		if enemy.elite.is_empty():
			enemy.floor_weapon_scene = null
	await physics_frame
	return maze.sites.get(pos)

func clear_room() -> void:
	for enemy in get_nodes_in_group("Enemies"):
		enemy.die()

func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	manager.dungeon = {"seed":42, "dead":{}, "broken":{}, "seals":{}, "cache":false}
	change_scene_to_file(MAZE)
	await scene_changed
	maze = current_scene
	maze.set_physics_process(false)
	player = maze.perry
	player.god_mode = true
	player.set_physics_process(false)
	check(maze.encounters.size() == 5 and maze.sites.size() == 3, "distinct encounters")
	check(maze.run.places.is_empty(), "no map spoilers")
	var shop = await enter("merchant")
	shop.open()
	check(not paused and shop.guarded, "guards lock shop")
	var count := get_nodes_in_group("Enemies").size()
	clear_room()
	check(manager.coins == count and not shop.guarded, "coins and unlock")
	await create_timer(0.55).timeout
	await capture("storefront")
	press("E")
	check(paused, "interact opens shop")
	press("pause")
	check(not paused, "cancel leaves shop")
	await process_frame
	player.health = 40
	manager.coins = 0
	shop.open()
	shop.choose("heal")
	check(player.health == 40 and maze.run.sold.is_empty(), "no overdraft")
	var item = shop.item
	check(item.rarity == WeaponStats.Rarity.RARE, "seeded rare stock")
	manager.coins = 34
	shop._update_offers()
	await capture("merchant")
	var slots = player.weapon_inventory.slots
	var original = slots.duplicate()
	slots.fill(item)
	shop.choose("item")
	check(manager.coins == 34 and not maze.run.sold.has("item"), "full inventory spends nothing")
	slots.assign(original)
	shop.choices.heal.pressed.emit()
	shop.choose("heal")
	check(player.health == 70 and manager.coins == 28, "one heal")
	var before = manager.rerolls_remaining
	shop.choose("reroll")
	check(manager.rerolls_remaining == before + 1 and manager.coins == 18, "one reroll")
	shop.choose("item")
	check(not paused and shop.spent() and manager.coins == 0 and slots.has(item), "purchase and sold out")
	var ember = await enter("ember")
	clear_room()
	player.health = 20
	ember.open()
	ember.choose("power")
	check(player.health == 20 and not ember.spent(), "no lethal pact")
	ember.close_menu()
	await process_frame
	player.health = 60
	var stats = player.combat_stats
	var damage = stats.damage_multiplier
	var armor = stats.armor_rating
	var speed = stats.move_speed_multiplier
	ember.open()
	await capture("shrine")
	ember.choose("power")
	ember.choose("mend")
	check(player.health == 40 and not paused and ember.spent(), "only one pact")
	var stone = await enter("stone")
	clear_room()
	stone.open()
	stone.choose("armor")
	player.rebuild_stats()
	check(is_equal_approx(stats.damage_multiplier, damage*1.2) and stats.armor_rating == armor+4 and is_equal_approx(stats.move_speed_multiplier, speed*0.9), "pacts rebuild once")
	for kind in ["warden", "tempest"]:
		await enter(kind)
		var found := false
		for enemy in get_nodes_in_group("Enemies"):
			if enemy.elite != kind:
				continue
			found = true
			check(enemy.drop_chance == 1.0 and enemy.drop_stats.rarity >= WeaponStats.Rarity.RARE, "elite drop")
			if kind == "warden":
				check(enemy.weapon.stats.number_of_projectiles == 5, "warden volley")
				player.position = enemy.position + Vector2(112, 0)
				player.get_node("Camera2D").reset_smoothing()
				enemy.attack_warning.show_progress(0.6)
				await capture("elite")
			else:
				var initial = enemy.move_speed
				enemy.take_damage(ceili(enemy.max_health * 0.5))
				enemy.take_damage(1)
				check(enemy.enraged and is_equal_approx(enemy.move_speed,initial*1.25), "enrage once")
			var previous = manager.coins
			enemy.die()
			enemy.die()
			check(manager.coins == previous + 9, "one elite bonus")
		check(found, "spawned " + kind)
		clear_room()
		await create_timer(0.55).timeout
	check(get_nodes_in_group("FloorWeapons").size() == 2, "two elite drops")
	check(maze.run.places.size() == 5, "all discovered")
	press("pause")
	await capture("places")
	press("pause")
	var wallet = manager.coins
	var layout = maze.encounters.duplicate()
	manager.save_player_state(player)
	change_scene_to_file(MAZE)
	await scene_changed
	maze = current_scene
	maze.set_physics_process(false)
	player = maze.perry
	player.set_physics_process(false)
	check(maze.encounters == layout and manager.coins == wallet and player.weapon_inventory.slots.has(item), "persistent wallet, layout, purchases")
	check(player.combat_stats.armor_rating == armor+4 and is_equal_approx(player.combat_stats.damage_multiplier,damage*1.2), "pacts persist")
	shop = await enter("merchant")
	check(shop.spent() and shop.item == item and not shop.guarded, "shop stays sold out")
	for kind in ["warden","tempest"]:
		await enter(kind)
		check(not get_nodes_in_group("Enemies").any(func(enemy): return not enemy.elite.is_empty()), "elite stays dead")
	manager.reset_run_state()
	check(manager.coins == 0 and manager.dungeon.is_empty(), "fresh economy")
	print("Encounter failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
