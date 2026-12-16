extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ", message)
		failures += 1

func run() -> void:
	var site_script = load("res://PerryParry/scripts/dungeon_site.gd")
	var manager = root.get_node("UpgradeManager")
	var cheap := 0
	var bought := 0
	for value in range(1,51):
		manager.reset_run_state()
		manager.dungeon = {"seed":value, "dead":{}, "broken":{}, "seals":{}, "cache":false}
		change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
		await scene_changed
		var maze = current_scene
		maze.set_physics_process(false)
		var hero = maze.perry
		hero.set_physics_process(false)
		var pos = maze.encounters.find_key("merchant")
		var route := [pos]
		var dist = maze.Layout.distances(maze.rooms, Vector2i.ZERO)
		while dist[route.front()] > 1:
			for neighbor in maze.rooms[route.front()].links:
				if dist[neighbor] < dist[route.front()]:
					route.push_front(neighbor)
					break
		for room in route:
			hero.position = maze.tiles.map_to_local(maze.rooms[room].center) + Vector2.DOWN * 40
			maze._physics_process(0.01)
			for enemy in get_nodes_in_group("Enemies"):
				enemy.xp_shard_scene = null
				enemy.floor_weapon_scene = null
				enemy.die()
			await physics_frame
		var shop = maze.sites[pos]
		var coins = manager.coins
		if coins < 6:
			cheap += 1
		check(hero.health == hero.max_health and not shop.guarded, "full HP shop %d" % value)
		var before = manager.rerolls_remaining
		shop.open()
		check(paused and shop.choices.intro.has_focus(), "affordable initial focus %d" % value)
		shop.choose("intro")
		shop.choose("intro")
		if manager.coins == coins - 3 and manager.rerolls_remaining == before + 1:
			bought += 1
		shop.close_menu()
	check(bought == 50, "discount once per seed")
	print("First shop: ", cheap, "/50 below 6 coins, ", bought, "/50 bought a reroll")
	var host := Node2D.new()
	current_scene.add_child(host)
	var hero = current_scene.perry
	manager.coins = 200
	for depth in range(1,4):
		manager.depth = depth
		manager.dungeon = {"seed":42, "sold":{"intro":true}}
		for id in ["arena1","arena2","boss","arena1"]:
			var shop = site_script.new()
			shop.kind = "merchant"
			shop.guarded = false
			shop.shop_id = id
			shop.position = hero.position
			host.add_child(shop)
			check(shop.item.rarity == WeaponStats.Rarity.RARE + depth - 1, "depth stock")
			check(shop._price("item") == 20 * depth, "depth price")
			shop.open()
			check(paused, "arena shop opens")
			shop.choose("intro")
			shop.close_menu()
			shop.queue_free()
			await process_frame
		check(manager.coins == 200 - 9 * depth and manager.dungeon.sold == {"intro":true}, "three independent stores with no restock")
	print("Merchant failures: ", failures)
	quit(1 if failures else 0)
