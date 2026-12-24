extends Node2D

const Layout := preload("res://PerryParry/scripts/dungeon_layout.gd")
const Enemy := preload("res://PerryParry/scenes/Enemy.tscn")
const Breakable := preload("res://PerryParry/scenes/destructible_wall.tscn")
const Shard := preload("res://PerryParry/scenes/xp_shard.tscn")
const Treasure := preload("res://PerryParry/scenes/treasure.tscn")
const Site := preload("res://PerryParry/scripts/dungeon_site.gd")
const Door := preload("res://PerryParry/scripts/arena_door.gd")
const ATLAS := preload("res://PerryParry/assets/tiles/Dungeon/free D.png")
const TEMPLATES := Layout.TEMPLATES + [
	preload("res://PerryParry/resources/rooms/ossuary.tres"),
	preload("res://PerryParry/resources/rooms/archive.tres"),
	preload("res://PerryParry/resources/rooms/furnace.tres"),
]
var pools := {}
var vaults := {}
var guarded_chests := {}
var sites := {}
var encounters := {}
var rewards := []
var landmark_pos: Vector2i

@export var layout_seed: int = 0
@export_category("Hallway patrols")
@export_range(0, 12) var base_patrols := 9
@export_range(1, 6) var patrol_limit := 4
var patrol_routes := {}
var patrols := {}
@export_category("Backtracking")
@export_range(1.0, 120.0, 1.0) var return_delay := 30.0
@export_range(1, 4) var return_count := 2
@export_range(1, 16) var nearby_limit := 7
@export_range(1, 16) var reinforcement_limit := 6
const APPROACH := 15
const DEPART := 19
const MIN_SPAWN_DISTANCE := 160.0
var visited_here := {}
var reinforcements: Dictionary = {}
var last_cell := Vector2i.MAX
var used_seed: int
var rooms: Dictionary
var floor_cells := {}
var gates := {}
var dormant := {}
@onready var map_panel := preload("res://PerryParry/scripts/maze_map.gd").new()
@onready var map_hint := Label.new()
var wall_cells := {}
var shortcut_cells: Array[Vector2i] = []
var run: Dictionary
@onready var tiles: TileMapLayer = $Geometry/Tiles
@onready var perry = $Perry

func _ready() -> void:
	if "Relentless Pursuit" in UpgradeManager.rules.mods:
		patrol_limit = 6
		return_delay = 20.0
	run = UpgradeManager.dungeon
	var first_visit := run.is_empty()
	if first_visit:
		if UpgradeManager.depth == 1:
			UpgradeManager.run_seed = layout_seed if layout_seed != 0 else randi()
			if UpgradeManager.replay_seed >= 0:
				UpgradeManager.run_seed = UpgradeManager.replay_seed
				UpgradeManager.replay_seed = -1
		var seed_value := UpgradeManager.run_seed
		if UpgradeManager.depth > 1:
			seed_value = hash([seed_value, "depth", UpgradeManager.depth])
		run.merge({"seed":seed_value, "dead":{},
			"broken":{}, "seals":{}, "cache":false})
	used_seed = run.seed
	if first_visit and UpgradeManager.depth == 1:
		UpgradeManager.begin_records(used_seed, perry.god_mode)
	var backdrop := preload("res://PerryParry/scripts/dungeon_backdrop.gd").new()
	backdrop.layout_seed = used_seed
	add_child(backdrop)
	run.merge({"opened":{}, "explored":{}, "landmarks":{}, "defenders":{}})
	run.merge({"sold":{}, "blessings":{}, "places":{}, "elite_dead":{}})
	if not run.has("return_at"):
		run.return_at = {}
	run.get_or_add("ambush_visits", {})
	run.get_or_add("patrol_dead", {})
	rooms = Layout.generate(used_seed)
	print("Dungeon layout seed: ", used_seed)
	_plan_encounters(UpgradeManager.depth)
	_plan_floor()
	for cell in shortcut_cells:
		_place_wall(cell, false)
	for entry in vaults:
		floor_cells[entry] = true
		if run.broken.has(entry):
			_reveal_vault(entry)
		else:
			_place_wall(entry, false, true)
	_paint()
	for pos: Vector2i in rooms:
		var room: Dictionary = rooms[pos]
		match room.kind:
			"start":
				if first_visit:
					perry.position = tiles.map_to_local(room.center)
			"arena", "boss":
				_gate(room)
			"cache":
				if not run.cache:
					var shard = Shard.instantiate()
					shard.add_to_group("CacheXP")
					shard.xp_amount = 50
					shard.position = tiles.map_to_local(room.center)
					shard.body_entered.connect(func(body):
						if body == perry:
							run.cache = true)
					add_child(shard)
			"combat":
				dormant[pos] = room.center
				if encounters.get(pos) in ["merchant", "ember", "stone"]:
					var site := Site.new()
					site.kind = encounters[pos]
					site.room_id = pos
					site.position = tiles.map_to_local(room.center)
					sites[pos] = site
					add_child(site)
				if pos in rewards:
					var chest = Treasure.instantiate()
					chest.room_id = pos
					chest.grants_item = pos != rewards[0]
					if pos == rewards[2]:
						chest.guarded = true
						chest.premium = true
						guarded_chests[pos] = chest
					chest.position = tiles.map_to_local(room.center)
					add_child(chest)
				for offset: Vector2i in TEMPLATES[room.variant].breakable_cells:
					_place_wall(room.center + offset, true)
	var landmark: Dictionary = rooms[landmark_pos]
	var landmark_template = TEMPLATES[landmark.variant]
	var plate_cell: Vector2i = landmark.center + landmark_template.plate
	_place_wall(plate_cell, true)
	_plan_patrols()
	var details := preload("res://PerryParry/scripts/dungeon_details.gd").new()
	details.pools = pools
	for room in rooms.values():
		details.reserved[room.center] = true
		var template = TEMPLATES[room.variant]
		for offset: Vector2i in template.spawn_cells + template.hazards:
			details.reserved[room.center + offset] = true
		details.reserved[room.center + template.plate] = true
	details.setup(tiles, floor_cells, used_seed)
	var traps := preload("res://PerryParry/scripts/trap_room.gd").new()
	traps.position = tiles.map_to_local(landmark.center)
	traps.covered = wall_cells.has(plate_cell)
	traps.setup(perry, landmark_template, run.get_or_add("disarmed", {}), landmark_pos, UpgradeManager.depth)
	add_child(traps)
	var saves = UpgradeManager.saves
	if saves.resume_scene == scene_file_path:
		perry.position = tiles.map_to_local(run.location)
		saves.resume_scene = ""
	elif not first_visit and UpgradeManager.return_door_id in [1,2] and UpgradeManager.is_returning_to_maze:
		perry.global_position = gates[UpgradeManager.return_door_id].global_position + Vector2.DOWN * 64
		UpgradeManager.is_returning_to_maze = false
	elif first_visit and UpgradeManager.depth > 1:
		saves.quiet = 3.0
		saves.schedule(self)
	$Perry/Camera2D.reset_smoothing()
	map_panel.mini = true
	$Perry/HUD/Control.add_child(map_panel)
	perry.touch.mode_changed.connect(_place_map)
	_place_map()
	map_panel.visible = run.get("map_visible", false)
	map_hint.name = "MinimapHint"
	map_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	map_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	map_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_hint.add_theme_font_size_override("font_size", 16)
	map_hint.add_theme_constant_override("outline_size", 4)
	map_hint.add_theme_color_override("font_outline_color", Color("100f1d"))
	map_hint.add_theme_color_override("font_color", Color("ffe09a"))
	$Perry/HUD/Control.add_child(map_hint)
	map_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	map_hint.offset_left = -252
	map_hint.offset_right = -20
	map_hint.offset_top = -74
	map_hint.offset_bottom = -20
	SettingsManager.bindings_changed.connect(_update_map_hint)
	_update_map_hint()
	if first_visit:
		$Perry/HUD.show_banner_message("%d/3   %s   /   Find two seals" % [UpgradeManager.depth, UpgradeManager.DEPTH_NAMES[UpgradeManager.depth-1]], Color.WHITE, 2.5)

func safe_chamber(cell: Vector2i, state: Dictionary) -> bool:
	for pos in rooms:
		var room: Dictionary = rooms[pos]
		var template = TEMPLATES[room.variant]
		for rect: Rect2i in template.floors:
			if not rect.has_point(cell - room.center): continue
			if pos == landmark_pos and not state.disarmed.has(pos): return false
			if room.kind != "combat": return true
			if not state.defenders.has(pos): return false
			for offset in state.defenders[pos]:
				if not state.dead.has(room.center + offset): return false
			return true
	return false

func _plan_encounters(level: int) -> void:
	encounters.clear()
	rewards.clear()
	var combat_rooms := rooms.keys().filter(func(key): return rooms[key].kind == "combat")
	var loot_rng := RandomNumberGenerator.new()
	loot_rng.seed = hash([used_seed, "treasure"])
	for i in range(3):
		rewards.append(combat_rooms.pop_at(loot_rng.randi_range(0, combat_rooms.size()-1)))
	# Keep encounters and treasure disjoint, independent of the order rooms are visited.
	var depth := Layout.distances(rooms, Vector2i.ZERO)
	combat_rooms.sort_custom(func(a,b): return depth[a] < depth[b])
	encounters[combat_rooms.pop_front()] = "merchant"
	for kind in ["ember", "stone", "warden", "tempest"]:
		encounters[combat_rooms.pop_at(loot_rng.randi_range(0, combat_rooms.size()-1))] = kind
	# Only replace an unclaimed combat footprint, never an entry, shop or reward room.
	landmark_pos = combat_rooms.back()
	rooms[landmark_pos].variant = Layout.TEMPLATES.size() + level - 1

func _plan_floor() -> void:
	pools.clear()
	for pos: Vector2i in rooms:
		var room: Dictionary = rooms[pos]
		var template = TEMPLATES[room.variant]
		for rect: Rect2i in template.floors:
			_fill(Rect2i(room.center + rect.position, rect.size))
		for next: Vector2i in room.links:
			if pos < next:
				_corridor(room.center, rooms[next].center, false)
		if room.has("shortcut"):
			_corridor(room.center, rooms[room.shortcut].center, true)
	for room: Dictionary in rooms.values():
		for offset: Vector2i in TEMPLATES[room.variant].cover_cells:
			floor_cells.erase(room.center + offset)
		for pool: Rect2i in TEMPLATES[room.variant].pools:
			for x in range(pool.position.x, pool.end.x):
				for y in range(pool.position.y, pool.end.y):
					var cell: Vector2i = room.center + Vector2i(x,y)
					pools[cell] = true
					floor_cells.erase(cell)
	vaults = preload("res://PerryParry/scripts/vault_layout.gd").plan(rooms, floor_cells, used_seed)

func _reveal_vault(entry: Vector2i) -> void:
	var center: Vector2i = vaults[entry]
	_fill(Rect2i(center - Vector2i(2,2), Vector2i(5,5)))
	floor_cells[entry + (center-entry).sign()] = true
	var chest = Treasure.instantiate()
	chest.room_id = center
	chest.grants_item = true
	chest.premium = true
	chest.position = tiles.map_to_local(center)
	add_child(chest)

func _fill(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			floor_cells[Vector2i(x,y)] = true

func _bends(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var horizontal := absi(a.x-b.x) > absi(a.y-b.y)
	var mid := (a+b)/2
	var turn := Vector2i(mid.x, a.y) if horizontal else Vector2i(a.x, mid.y)
	var turn2 := Vector2i(mid.x, b.y) if horizontal else Vector2i(b.x, mid.y)
	return [turn, turn2, b]

func _corridor(a: Vector2i, b: Vector2i, shortcut: bool) -> void:
	var bends := _bends(a, b)
	var prev := a
	for point: Vector2i in bends:
		_fill(Rect2i(prev.min(point) - Vector2i.ONE, (prev-point).abs() + Vector2i(3,3)))
		prev = point
	if shortcut:
		var horizontal := absi(a.x-b.x) > absi(a.y-b.y)
		var turn := bends[0]
		var lateral := Vector2i.DOWN if horizontal else Vector2i.RIGHT
		for k in range(-1,2):
			var cell := turn - (turn - a).sign() * 2 + lateral*k
			shortcut_cells.append(cell)

func _place_wall(cell: Vector2i, combat_cover: bool, secret := false) -> void:
	if not combat_cover and not secret:
		run.get_or_add("shortcuts", {})[cell] = true
	if run.broken.has(cell):
		return
	var wall = Breakable.instantiate()
	wall_cells[cell] = true
	wall.position = tiles.map_to_local(cell)
	if secret:
		wall.add_to_group("SecretWalls")
		wall.max_health = 30
		var hint := Sprite2D.new()
		hint.texture = preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/star.png")
		hint.scale = Vector2.ONE * 0.55
		hint.modulate = Color("ffdb86")
		hint.z_index = 1
		wall.add_child(hint)
	if combat_cover:
		wall.max_health = 40
		wall.add_to_group("CombatCover")
		wall.modulate = [Color("f6edff"),Color("c0f7e8"),Color("ffbc8d")][UpgradeManager.depth-1]
	wall.destroyed.connect(_remember_wall.bind(cell))
	$Geometry.add_child(wall)

func _remember_wall(_wall: Node, cell: Vector2i) -> void:
	run.broken[cell] = true
	wall_cells.erase(cell)
	var landmark: Dictionary = rooms[landmark_pos]
	if cell == landmark.center + TEMPLATES[landmark.variant].plate:
		$TrapRoom.reveal_plate()
	if vaults.has(cell):
		_open_vault.call_deferred(cell)
	last_cell = Vector2i.MAX

func _open_vault(cell: Vector2i) -> void:
	_reveal_vault(cell)
	_paint()
	tiles.get_node("DungeonDetails").refresh_walls(tiles)
	last_cell = Vector2i.MAX
	$LevelNavigation.request_rebake()
	perry.hud.show_banner_message("SECRET VAULT", Color("ffdb86"), 1.6)

func _paint() -> void:
	for cell: Vector2i in floor_cells:
		tiles.set_cell(cell, 0, Vector2i(1 + posmod(cell.x,2), 2))
		for x in range(-1,2):
			for y in range(-1,2):
				var edge := cell + Vector2i(x,y)
				if not floor_cells.has(edge):
					tiles.set_cell(edge, 0, Vector2i(6,3))

func _gate(room: Dictionary) -> void:
	var gate := Door.new()
	gate.door_id = room.id
	gate.is_boss_door = room.kind == "boss"
	# Door IDs track physical entrances. The next trial follows completion order.
	var trial := mini(2, run.seals.size() + 1)
	gate.target_scene_path = "res://PerryParry/scenes/boss_arena.tscn" if gate.is_boss_door else "res://PerryParry/scenes/arena_room_%d.tscn" % trial
	gate.position = tiles.map_to_local(room.center + Vector2i.UP)
	gates[room.id] = gate
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(38, 24)
	gate.add_child(shape)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_rect = Rect2(192,160,64,64)
	sprite.position.y = -15
	gate.add_child(sprite)
	var label := Label.new()
	label.name = "Label"
	label.position = Vector2(-92,14)
	label.z_index = 3
	label.size.x = 184
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_constant_override("outline_size", 3)
	gate.add_child(label)
	var emblem := Sprite2D.new()
	emblem.texture = preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/star.png")
	emblem.position = Vector2(0,-16)
	emblem.modulate = Color("ff7352") if gate.is_boss_door else Color("ffdd78")
	emblem.visible = not run.seals.has(room.id)
	gate.add_child(emblem)
	add_child(gate)

func _place_map() -> void:
	# Reserve the lower right for dash and parry, including at 130% HUD.
	var mobile: bool = perry.touch.active
	map_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT if mobile else Control.PRESET_BOTTOM_RIGHT)
	map_panel.offset_left = -178 if mobile else -226
	map_panel.offset_right = -20
	map_panel.offset_top = 116 if mobile else -202
	map_panel.offset_bottom = 255 if mobile else -20
	_update_map_hint()

func _update_map_hint() -> void:
	var events := InputMap.action_get_events("map")
	if perry.touch.active or events.is_empty():
		map_hint.text = ""
		map_hint.hide()
		return
	var binding := events[0].as_text().replace(" - Physical", "").replace(" (Physical)", "")
	if events[0] is InputEventJoypadButton:
		binding = "Pad " + str(events[0].button_index)
	map_hint.text = "Press '%s' for minimap" % binding
	map_hint.visible = not map_panel.visible

func _process(_delta: float) -> void:
	if map_panel.visible or map_hint.text.is_empty(): return
	# The hint lives on the scaled HUD while health bars move with the camera.
	var hint_rect := map_hint.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, map_hint.size)
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		var bar: Control = enemy.get("health_bar")
		if not bar or not bar.is_visible_in_tree(): continue
		var rect := bar.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, bar.size)
		if hint_rect.intersects(rect):
			map_hint.hide()
			return
	map_hint.show()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		map_panel.visible = not map_panel.visible
		run.map_visible = map_panel.visible
		_update_map_hint()
		get_viewport().set_input_as_handled()

func _discover(cell: Vector2i) -> void:
	# Flood along connected floor only, never straight through walls.
	run.location = cell
	var frontier := [cell]
	var seen := {cell:true}
	for depth in range(8):
		var next := []
		for tile: Vector2i in frontier:
			run.explored[tile] = true
			for dir: Vector2i in Layout.DIRS:
				var neighbor := tile + dir
				if floor_cells.has(neighbor) and not wall_cells.has(neighbor) and not seen.has(neighbor):
					seen[neighbor] = true
					next.append(neighbor)
		frontier = next
	for id in gates:
		var point := tiles.local_to_map(gates[id].position)
		if run.explored.has(point):
			run.landmarks[point] = id
	for point: Vector2i in run.get("shortcuts", {}):
		for dir: Vector2i in Layout.DIRS:
			if run.explored.has(point + dir):
				run.landmarks[point] = -1
				break
	for pos in encounters:
		var point: Vector2i = rooms[pos].center
		if run.explored.has(point):
			run.places[point] = encounters[pos]
	map_panel.queue_redraw()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(perry) or perry.health <= 0:
		return
	var cell := tiles.local_to_map(perry.position)
	if cell == last_cell:
		return
	last_cell = cell
	_discover(cell)
	for foe in reinforcements.keys():
		if foe.position.distance_squared_to(perry.position) > 1024.0 * 1024.0:
			reinforcements.erase(foe)
			foe.queue_free()
	for pos: Vector2i in rooms:
		var room: Dictionary = rooms[pos]
		if room.kind != "combat":
			continue
		var distance := cell.distance_squared_to(room.center)
		var template = TEMPLATES[room.variant]
		if distance > DEPART * DEPART and visited_here.erase(pos):
			run.return_at[pos] = UpgradeManager.dungeon_time + return_delay
		if distance > APPROACH * APPROACH:
			continue
		if dormant.erase(pos):
			for offset: Vector2i in _defender_cells(pos, template):
				var spot: Vector2i = room.center + offset
				if not run.dead.has(spot):
					var elite := ""
					if offset == template.spawn_cells[0] and encounters.get(pos) in ["warden", "tempest"]:
						elite = encounters[pos]
					var foe := _spawn(spot, elite)
					foe.defeated.connect(_remember_kill.bind(spot, pos, elite))
			_check_guards(pos)
		# Merely passing a nearby corridor does not count as visiting the room.
		if not visited_here.has(pos):
			for rect: Rect2i in template.floors:
				if rect.has_point(cell - room.center):
					visited_here[pos] = true
					break
		if run.return_at.has(pos):
			# Consume this approach even if the room is on cooldown or crowded.
			var ready_at: float = run.return_at[pos]
			run.return_at.erase(pos)
			if UpgradeManager.dungeon_time >= ready_at:
				_repopulate(pos, template)
	_update_patrols(cell)

func _plan_patrols() -> void:
	if base_patrols == 0:
		return
	# Use the carved center lines, excluding room footprints and sealed shortcuts.
	var excluded := wall_cells.duplicate()
	for room in rooms.values():
		for rect: Rect2i in TEMPLATES[room.variant].floors:
			for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
					excluded[room.center + Vector2i(x, y)] = true
	var routes := []
	for pos: Vector2i in rooms:
		for next: Vector2i in rooms[pos].links:
			if pos >= next or Vector2i.ZERO in [pos, next]:
				continue
			var path: Array[Vector2i] = []
			var longest: Array[Vector2i] = []
			var prev: Vector2i = rooms[pos].center
			for point: Vector2i in _bends(prev, rooms[next].center):
				var step := (point - prev).sign()
				while prev != point:
					prev += step
					if excluded.has(prev) or not floor_cells.has(prev):
						if path.size() > longest.size():
							longest = path
						path = []
					else:
						path.append(prev)
			if longest.size() >= 4:
				routes.append(longest)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([used_seed, "patrol"])
	for i in mini(routes.size(), base_patrols + UpgradeManager.depth - 1):
		var route: Array = routes.pop_at(rng.randi_range(0, routes.size()-1))
		var center: Vector2i = route[route.size() >> 1]
		var points := PackedVector2Array()
		for tile in route:
			points.append(tiles.map_to_local(tile))
		patrol_routes[center] = points
		# A second sentry starts farther down longer halls. Keep independent death keys.
		if route.size() >= 9 and i % 2 == 0:
			var second: Vector2i = route[1]
			patrol_routes[second] = points

func _update_patrols(cell: Vector2i) -> void:
	for spot in patrols.keys():
		var unit = patrols[spot]
		if not is_instance_valid(unit) or unit.is_queued_for_deletion():
			patrols.erase(spot)
		elif unit.position.distance_to(perry.position) > 1100.0:
			patrols.erase(spot)
			unit.queue_free()
	if patrols.size() >= patrol_limit or cell.distance_squared_to(rooms[Vector2i.ZERO].center) < 225:
		return
	var view := get_viewport_rect().grow(40.0)
	var enemies := get_tree().get_nodes_in_group("Enemies")
	var nearby := 0
	for enemy in enemies:
		if enemy.position.distance_to(perry.position) < 640.0:
			nearby += 1
	if nearby >= nearby_limit:
		return
	for spot: Vector2i in patrol_routes:
		if patrols.has(spot) or run.patrol_dead.has(spot) or cell.distance_squared_to(spot) > 625:
			continue
		var point := tiles.map_to_local(spot)
		if perry.position.distance_to(point) < MIN_SPAWN_DISTANCE or view.has_point(tiles.get_global_transform_with_canvas() * point):
			continue
		if enemies.any(func(foe): return foe.position.distance_to(point) < 64.0):
			continue
		var unit := _spawn(spot)
		patrols[spot] = unit
		unit.patrol_path = patrol_routes[spot]
		unit.patrol_index = unit.patrol_path.find(point) + 1
		unit.defeated.connect(_patrol_defeated.bind(spot), CONNECT_ONE_SHOT)
		return

func _patrol_defeated(spot: Vector2i) -> void:
	patrols.erase(spot)
	run.patrol_dead[spot] = true

func _pressure() -> int:
	return floori((UpgradeManager.get_current_ai_level() - 1) / 3.0)

func _defender_cells(pos: Vector2i, template: Resource) -> Array[Vector2i]:
	# Lock each roster on discovery; a trip to an arena must not refill a room.
	if run.defenders.has(pos):
		return run.defenders[pos]
	var cells: Array[Vector2i] = []
	cells.assign(template.spawn_cells)
	run.defenders[pos] = cells
	var extras := _pressure()
	if extras == 0:
		return cells
	var center: Vector2i = rooms[pos].center
	var candidates: Array[Vector2i] = []
	for rect: Rect2i in template.floors:
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var offset := Vector2i(x,y)
				var spot := center + offset
				if offset == template.plate or offset in template.hazards:
					continue
				if not floor_cells.has(spot) or wall_cells.has(spot) or offset.length_squared() < 4:
					continue
				if tiles.map_to_local(spot).distance_to(perry.position) >= MIN_SPAWN_DISTANCE:
					candidates.append(offset)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([used_seed, pos])
	while extras > 0 and not candidates.is_empty():
		var offset: Vector2i = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		if cells.any(func(other): return other.distance_squared_to(offset) < 4):
			continue
		cells.append(offset)
		extras -= 1
	return cells

func _spawn(spot: Vector2i, elite := "") -> CharacterBody2D:
	var foe = Enemy.instantiate()
	foe.elite = elite
	match elite:
		"warden": foe.role = foe.Roles.Kind.SENTRY
		"tempest": foe.role = foe.Roles.Kind.SKIRMISHER
		_: foe.role = foe.Roles.select(hash([used_seed, spot]), UpgradeManager.depth)
	if not elite.is_empty() and UpgradeManager.depth == 3:
		foe.role = foe.Roles.Kind.BRUTE if elite == "warden" else foe.Roles.Kind.IMP
	foe.position = tiles.map_to_local(spot)
	add_child(foe)
	return foe

func _repopulate(pos: Vector2i, template: Resource) -> void:
	if reinforcements.values().has(pos):
		return
	var center: Vector2i = rooms[pos].center
	var candidates: Array[Vector2i] = []
	var viewport := get_viewport_rect().grow(32.0)
	for offset: Vector2i in _defender_cells(pos, template):
		var spot := center + offset
		if not run.dead.has(spot):
			return # Never stack a reinforcement wave on an unfinished encounter.
		var point := tiles.map_to_local(spot)
		if point.distance_to(perry.position) < MIN_SPAWN_DISTANCE:
			continue
		if viewport.has_point(tiles.get_global_transform_with_canvas() * point):
			continue
		candidates.append(spot)
	if candidates.is_empty():
		return
	var enemies := get_tree().get_nodes_in_group("Enemies")
	var budget := mini(return_count, reinforcement_limit - reinforcements.size())
	var available := nearby_limit
	for enemy in enemies:
		if enemy.position.distance_to(perry.position) < 640.0:
			available -= 1
	budget = mini(budget, available)
	if budget <= 0:
		return
	# Stagger eligible returns across rooms and keep the cadence across trials.
	var visits: int = run.ambush_visits.get(pos, hash([used_seed, pos]) % 3)
	run.ambush_visits[pos] = visits + 1
	if visits % 3 != 0:
		return
	for spot in candidates:
		if budget <= 0:
			break
		var point := tiles.map_to_local(spot)
		if enemies.any(func(other): return other.position.distance_to(point) < 48.0):
			continue
		var foe := _spawn(spot)
		reinforcements[foe] = pos
		foe.defeated.connect(_ambush_reward, CONNECT_ONE_SHOT)
		foe.tree_exiting.connect(func(): reinforcements.erase(foe))
		enemies.append(foe)
		budget -= 1

func _ambush_reward() -> void:
	if perry.health <= 0:
		return
	UpgradeManager.coins += 2
	perry.hud.show_banner_message("AMBUSH   /   +2 bonus coins", Color("ffdb70"), 1.5)

func _remember_kill(spot: Vector2i, pos: Vector2i, elite := "") -> void:
	if run.dead.has(spot):
		return
	run.dead[spot] = true
	if not elite.is_empty():
		run.elite_dead[rooms[pos].center] = true
		UpgradeManager.coins += 8
		map_panel.queue_redraw()
		perry.hud.show_banner_message(elite.to_upper() + "   /   +8 bonus coins", Color("ffdb70"), 1.8)
	_check_guards(pos)

func _check_guards(pos: Vector2i) -> void:
	if not guarded_chests.has(pos) and not sites.has(pos):
		return
	for offset in run.defenders[pos]:
		if not run.dead.has(rooms[pos].center + offset):
			return
	if sites.has(pos):
		sites[pos].guarded = false
		sites[pos].refresh()
		return
	guarded_chests[pos].unlock()
	guarded_chests.erase(pos)
