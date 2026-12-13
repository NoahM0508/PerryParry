extends RefCounted

# The room and its neck need an unbroken border of rock. No optional
# passage should punch through to a neighboring room or shortcut.
static func plan(rooms: Dictionary, floor_cells: Dictionary, value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([value, "vaults"])
	var sites := {}
	var hosts := rooms.keys()
	while not hosts.is_empty() and sites.size() < 2:
		var room: Dictionary = rooms[hosts.pop_at(rng.randi_range(0,hosts.size()-1))]
		if room.kind != "combat":
			continue
		var candidates := []
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var side := Vector2i(-dir.y,dir.x)
			for shift in [-4,-2,0,2,4]:
				var lip: Vector2i = room.center + side * shift
				if not floor_cells.has(lip):
					continue
				while floor_cells.has(lip + dir):
					lip += dir
				var entry := lip + dir
				var center := entry + dir * 4
				if lip.distance_to(room.center) > 12 or floor_cells.has(entry + side) or floor_cells.has(entry - side):
					continue
				if sites.values().any(func(other): return other.distance_to(center) < 12):
					continue
				if _clear(floor_cells, center):
					candidates.append([entry, center])
		if not candidates.is_empty():
			var site: Array = candidates[rng.randi_range(0, candidates.size()-1)]
			sites[site[0]] = site[1]
	return sites

static func _clear(floors: Dictionary, center: Vector2i) -> bool:
	if not Rect2i(3,3,114,98).has_point(center):
		return false
	for x in range(-3,4):
		for y in range(-3,4):
			if floors.has(center + Vector2i(x,y)):
				return false
	return true
