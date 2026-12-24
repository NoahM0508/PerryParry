extends SceneTree

const NAV = preload("res://PerryParry/scripts/level_navigation.gd")
var enemy_scene: PackedScene

var failures: int = 0
var checks: int = 0
var world: Node2D
var nav: NavigationRegion2D
var player: CharacterBody2D
var enemy: CharacterBody2D

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _run() -> void:
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	await corner_and_cover()
	await destructible_opening()
	await transformed_room()
	await existing_scenes()
	check(checks == 15, "All navigation checks executed")
	print("Navigation tests finished: %d failure(s)" % failures)
	quit(1 if failures else 0)

func make_world() -> void:
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	var floor_tiles := TileMapLayer.new()
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(32, 32)
	var atlas := TileSetAtlasSource.new()
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	atlas.texture = ImageTexture.create_from_image(image)
	atlas.texture_region_size = Vector2i(32, 32)
	atlas.create_tile(Vector2i.ZERO)
	tiles.add_source(atlas, 0)
	floor_tiles.tile_set = tiles
	for x in range(20):
		for y in range(14):
			floor_tiles.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	world.add_child(floor_tiles)
	player = CharacterBody2D.new()
	player.collision_layer = 4
	player.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	player.add_child(shape)
	player.add_to_group("Player")
	world.add_child(player)
	enemy = enemy_scene.instantiate()
	enemy.can_attack = false
	enemy.attack_range = 30.0
	world.add_child(enemy)
	enemy.set_physics_process(false)
	nav = NAV.new()
	world.add_child(nav)

func add_wall(center: Vector2, size: Vector2) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.position = center
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	wall.add_child(shape)
	world.add_child(wall)
	return wall

func wait_for_bake(previous: int = 0) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	var map: RID = nav.get_navigation_map()
	var iteration := NavigationServer2D.map_get_iteration_id(map)
	while Time.get_ticks_msec() < deadline:
		await physics_frame
		# A finished bake may not yet be published. Wait for a new server
		# iteration AND the actual region, not an empty or previous map.
		if nav.revision <= previous or NavigationServer2D.map_get_iteration_id(map) == iteration:
			continue
		if NavigationServer2D.map_get_closest_point_owner(map, nav.global_position) == nav.get_rid():
			return
	check(false, "Navigation bake completed within timeout")

func clear_world() -> void:
	world.queue_free()
	await process_frame
	await physics_frame

func corner_and_cover() -> void:
	make_world()
	add_wall(Vector2(320, 160), Vector2(32, 320))
	player.position = Vector2(560, 128)
	enemy.position = Vector2(80, 128)
	await wait_for_bake()
	var path: PackedVector2Array = enemy.path_to_position(player.global_position)
	check(path.size() > 2, "A wall forces a route around its corner")
	enemy.change_state(enemy.State.CHASE)
	enemy.set_physics_process(true)
	var went_around := false
	for frame in range(900):
		await physics_frame
		went_around = went_around or enemy.position.y > 330.0
		if enemy.global_position.distance_to(player.global_position) < 40.0:
			break
	check(went_around and enemy.global_position.distance_to(player.global_position) < 40.0, "Enemy physically follows the corner route to Perry")
	enemy.set_physics_process(false)
	enemy.position = Vector2(400, 300)
	enemy.ai_level = 5
	enemy.current_health = 10
	# The nearer marked shelter is enclosed and cannot be reached.
	add_wall(Vector2(432, 210), Vector2(80, 12))
	add_wall(Vector2(432, 270), Vector2(80, 12))
	add_wall(Vector2(398, 240), Vector2(12, 60))
	add_wall(Vector2(466, 240), Vector2(12, 60))
	var unreachable := Marker2D.new()
	unreachable.position = Vector2(432, 240)
	unreachable.add_to_group("Cover")
	world.add_child(unreachable)
	var previous: int = nav.revision
	nav.request_rebake()
	await wait_for_bake(previous)
	check(enemy.path_to_position(unreachable.global_position).is_empty(), "Enclosed cover is recognized as unreachable")
	enemy.choose_reachable_cover()
	check(enemy.has_cover_position and enemy.cover_position.distance_to(unreachable.global_position) > 20.0, "Enemy selects reachable cover instead of the nearest enclosed marker")
	check(enemy.has_cover_position and enemy.is_hidden_from_player(enemy.cover_position), "Chosen cover blocks Perry's line of sight")
	enemy.change_state(enemy.State.COVER)
	enemy.set_physics_process(true)
	for frame in range(900):
		await physics_frame
		if enemy.current_state == enemy.State.HEAL:
			break
	check(enemy.current_state == enemy.State.HEAL and enemy.is_hidden_from_player(enemy.global_position), "Enemy reaches cover before starting to heal")
	await clear_world()

func destructible_opening() -> void:
	make_world()
	add_wall(Vector2(320, 80), Vector2(32, 160))
	add_wall(Vector2(320, 336), Vector2(32, 224))
	# Load after autoloads are registered by the SceneTree script runner.
	var wall = load("res://PerryParry/scenes/destructible_wall.tscn").instantiate()
	wall.position = Vector2(320, 192)
	wall.scale = Vector2(1, 2)
	wall.destroy_delay = 0.5
	world.add_child(wall)
	player.position = Vector2(560, 192)
	enemy.position = Vector2(80, 192)
	await wait_for_bake()
	check(enemy.path_to_position(player.global_position).is_empty(), "Intact barricade seals the route")
	enemy.change_state(enemy.State.CHASE)
	enemy.set_physics_process(true)
	# Let the agent finish its old partial route before the map changes.
	for frame in range(150):
		await physics_frame
	var previous: int = nav.revision
	wall.take_damage(10000)
	await wait_for_bake(previous)
	check(not enemy.path_to_position(player.global_position).is_empty(), "Breaking the wall opens a navigable route")
	for frame in range(600):
		await physics_frame
		if enemy.position.x > 420:
			break
	check(enemy.position.x > 420, "Waiting enemy discovers and traverses the new opening")
	await clear_world()

func transformed_room() -> void:
	make_world()
	world.position = Vector2(1300, -600)
	world.rotation = 0.25
	nav.position = Vector2(17, -23)
	add_wall(Vector2(320, 160), Vector2(32, 320))
	enemy.position = Vector2(80, 128)
	player.position = Vector2(560, 128)
	await wait_for_bake()
	var path: PackedVector2Array = enemy.path_to_position(player.global_position)
	check(path.size() > 2 and path[path.size() - 1].distance_to(player.global_position) < 8.0, "Translated and rotated room geometry produces a correct world-space route")
	await clear_world()

func existing_scenes() -> void:
	for file in ["lvl_1", "arena_room_1", "arena_room_2", "boss_arena"]:
		var packed: PackedScene = load("res://PerryParry/scenes/%s.tscn" % file)
		world = packed.instantiate()
		var spawn_positions: Array[Vector2] = []
		if file == "lvl_1":
			for spawn in world.get_node("Enemies").get_children():
				spawn_positions.append(spawn.position)
		# Keep only real terrain and navigation; isolate this smoke test from combat/UI.
		for child in world.get_children():
			if not (child is TileMap or child is NavigationRegion2D or child is StaticBody2D):
				child.free()
		root.add_child(world)
		current_scene = world
		nav = world.get_node("LevelNavigation")
		await wait_for_bake()
		check(nav.navigation_polygon != null and nav.navigation_polygon.get_polygon_count() > 0, file + " bakes its real tile geometry")
		if file == "lvl_1":
			check(real_level_route_is_clear(spawn_positions), "Existing dungeon has a multi-corner route that does not cross wall colliders")
		await clear_world()

func real_level_route_is_clear(positions: Array[Vector2]) -> bool:
	for destination in positions:
		var path := NavigationServer2D.map_get_path(nav.get_navigation_map(), positions[0], destination, true)
		if path.size() < 4 or path[path.size() - 1].distance_to(destination) > 8.0:
			continue
		var clear := true
		for index in range(1, path.size()):
			var query := PhysicsRayQueryParameters2D.create(path[index - 1], path[index], 1)
			if not world.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
				clear = false
				break
		if clear:
			return true
	return false
