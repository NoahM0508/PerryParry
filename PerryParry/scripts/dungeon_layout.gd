extends RefCounted
## A spanning tree keeps every destination reachable without breaking a wall.
## Extra edges create loops. The final, optional edge is a shortcut.
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const BOUNDS := Rect2i(0, 0, 4, 4)
const TEMPLATES := [
	preload("res://PerryParry/resources/rooms/pillars.tres"),
	preload("res://PerryParry/resources/rooms/crossfire.tres"),
	preload("res://PerryParry/resources/rooms/barricade.tres"),
	preload("res://PerryParry/resources/rooms/gallery.tres"),
	preload("res://PerryParry/resources/rooms/vault.tres"),
	preload("res://PerryParry/resources/rooms/terraces.tres"),
	preload("res://PerryParry/resources/rooms/rotunda.tres"),
	preload("res://PerryParry/resources/rooms/cloister.tres"),
	preload("res://PerryParry/resources/rooms/hourglass.tres"),
	preload("res://PerryParry/resources/rooms/switchback.tres"),
	preload("res://PerryParry/resources/rooms/trident.tres"),
	preload("res://PerryParry/resources/rooms/twin_courts.tres"),
	preload("res://PerryParry/resources/rooms/pinwheel.tres"),
	preload("res://PerryParry/resources/rooms/causeway.tres"),
	preload("res://PerryParry/resources/rooms/sunken_steps.tres")
]

static func generate(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rooms := {}
	var start := Vector2i.ZERO
	var stack := [start]
	rooms[start] = _room(start, rng)
	while not stack.is_empty():
		var here: Vector2i = stack.back()
		var choices := []
		for dir: Vector2i in DIRS:
			var next := here + dir
			if BOUNDS.has_point(next) and not rooms.has(next):
				choices.append(next)
		if choices.is_empty():
			stack.pop_back()
			continue
		var dest: Vector2i = choices[rng.randi_range(0, choices.size()-1)]
		rooms[dest] = _room(dest, rng)
		_connect(rooms, here, dest)
		stack.append(dest)

	var unused := []
	for pos: Vector2i in rooms:
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var other := pos + dir
			if rooms.has(other) and not rooms[pos].links.has(other):
				unused.append([pos, other])
	for i in range(3):
		var pair: Array = unused.pop_at(rng.randi_range(0, unused.size()-1))
		_connect(rooms, pair[0], pair[1])
	var depth := distances(rooms, start)
	var far := depth.keys()
	far.sort_custom(func(a,b): return depth[a] > depth[b])
	rooms[start].kind = "start"
	rooms[far[0]].kind = "boss"
	var first: Vector2i = far[1]
	var from_first := distances(rooms, first)
	var second: Vector2i = far[2]
	for pos: Vector2i in far.slice(3):
		if depth[pos] >= 3 and from_first[pos] > from_first[second]:
			second = pos
	rooms[first].kind = "arena"
	rooms[first].id = 2
	rooms[second].kind = "arena"
	rooms[second].id = 1
	# Keep the longest bypass that doesn't put a trial one wall from spawn.
	var longest := 0
	var shortcut: Array
	for pair in unused:
		if start in pair and (first in pair or second in pair):
			continue
		var distance: int = distances(rooms, pair[0])[pair[1]]
		if distance > longest:
			longest = distance
			shortcut = pair
	rooms[shortcut[0]].shortcut = shortcut[1]
	for pos: Vector2i in far:
		if rooms[pos].kind == "combat":
			rooms[pos].kind = "cache"
			break
	# Deal the combat footprints without replacement, independent of route RNG.
	var variants := range(TEMPLATES.size())
	for pos: Vector2i in rooms:
		if rooms[pos].kind == "combat":
			if variants.is_empty():
				variants = range(TEMPLATES.size())
			rooms[pos].variant = variants.pop_at(rng.randi_range(0, variants.size()-1))
	return rooms

static func _room(pos: Vector2i, rng: RandomNumberGenerator) -> Dictionary:
	return {"kind":"combat", "id":0, "links":[], "variant":rng.randi_range(0, 6),
		"center":pos * Vector2i(30, 26) + Vector2i(14+rng.randi_range(-2,2), 12+rng.randi_range(-2,2))}

static func _connect(rooms: Dictionary, a: Vector2i, b: Vector2i) -> void:
	rooms[a].links.append(b)
	rooms[b].links.append(a)

static func distances(rooms: Dictionary, start: Vector2i) -> Dictionary:
	var depth := {start:0}
	var queue := [start]
	while not queue.is_empty():
		var pos: Vector2i = queue.pop_front()
		for next: Vector2i in rooms[pos].links:
			if not depth.has(next):
				depth[next] = depth[pos] + 1
				queue.append(next)
	return depth
