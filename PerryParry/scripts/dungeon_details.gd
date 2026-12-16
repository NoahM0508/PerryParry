extends Node2D
## Draw-only layers never change tile collisions or navigation geometry.
const ATLAS := preload("res://PerryParry/assets/tiles/Dungeon/free D.png")
const FLOOR_COLORS := [Color("211c3338"), Color("17122a29"), Color("1c1a3331"), Color("2f19332a")]
const CAP := Rect2(32,10,32,16)
const BANNER := Rect2(320,224,32,32)
const TORCH := Rect2(320,256,32,32)
const BARREL := Rect2(320,192,32,32)
const POT := Rect2(256,224,32,32)
const SKULL := Rect2(288,224,32,32)
const BONES := Rect2(288,192,32,32)
const CHUNK_SIDE := 8
const Pack := preload("res://PerryParry/scripts/dungeon_pack.gd")
const DRESSING := [
	[Vector2i(3,0),Vector2i(4,0),Vector2i(5,0),Vector2i(8,0),Vector2i(5,1),Vector2i(1,7)],
	[Vector2i(4,2),Vector2i(3,2),Vector2i(7,7),Vector2i(8,2),Vector2i(10,4),Vector2i(4,1)],
	[Vector2i(9,0),Vector2i(7,0),Vector2i(5,5),Vector2i(6,5),Vector2i(8,5),Vector2i(3,0)]
]
var depth := 1
var masonry: Texture2D
var items := Pack.sheet("items")
var water := Pack.sheet("water")
var pools := {}
var trim := Node2D.new()
var floors: Dictionary
var walls := {}
var layout_seed: int
var props := {}
var reserved := {}
var arena := false
var torches: Array[Vector2] = []

func _place_torches() -> void:
	torches.clear()
	for cell: Vector2i in walls:
		if not pools.has(cell) and not _pillar(cell) and floors.has(cell + Vector2i.DOWN) and _torch_cell(cell):
			torches.append(Vector2(cell) * 32 + Vector2(16,13))

func _pillar(cell: Vector2i) -> bool:
	return masonry != null and floors.has(cell + Vector2i.UP) and floors.has(cell + Vector2i.DOWN) \
		and floors.has(cell + Vector2i.LEFT) and floors.has(cell + Vector2i.RIGHT)

func _torch_cell(cell: Vector2i) -> bool:
	# Stagger the sconces without making clusters on long walls.
	return posmod(cell.x + hash([layout_seed, cell.y, "sconces"]), 6) == 0

func setup(layer: TileMapLayer, cells: Dictionary, value: int) -> void:
	floors = cells
	refresh_walls(layer)
	_prepare(layer, value)

func refresh_walls(layer: TileMapLayer) -> void:
	walls.clear()
	for cell in layer.get_used_cells():
		if not floors.has(cell):
			walls[cell] = true
	_place_torches()
	if is_inside_tree():
		$DungeonLighting.refresh()
		_rebuild_trim()

func setup_arena(layer: TileMap, value: int) -> void:
	arena = true
	# Authored arenas: backdrop, walkable stone, masonry, then door assembly.
	for cell in layer.get_used_cells(1):
		floors[cell] = true
	for cell in layer.get_used_cells(2):
		floors.erase(cell)
		walls[cell] = true
	for cell in layer.get_used_cells(3):
		floors.erase(cell)
		walls.erase(cell)
		reserved[cell] = true
	_prepare(layer, value)

func _prepare(layer: Node2D, value: int) -> void:
	name = "DungeonDetails"
	layout_seed = value
	_place_torches()
	texture_filter = TEXTURE_FILTER_NEAREST
	# Relative to terrain: tiles -4, trim -3, props -2, actors 0.
	z_index = 1
	layer.z_index = -4
	layer.modulate = Color("c4bcde")
	depth = layer.get_node("/root/UpgradeManager").depth
	masonry = Pack.sheet("D walls color variation" if depth == 3 else "D walls")
	if masonry:
		layer.modulate = [Color("ded9f3"),Color("b8e1d8"),Color("ffbe99")][depth-1]
	layer.add_child(self)
	add_child(preload("res://PerryParry/scripts/dungeon_lighting.gd").new())
	var decorations := Node2D.new()
	decorations.name = "FloorProps"
	add_child(trim)
	decorations.z_index = 1
	add_child(decorations)
	var groups := ["Doors", "DestructibleWalls", "Treasure"]
	if arena:
		groups.append("Player")
	for group in groups:
		for item in get_tree().get_nodes_in_group(group):
			var cell: Vector2i = layer.local_to_map(layer.to_local(item.global_position))
			for x in range(-1,2):
				for y in range(-1,2):
					reserved[cell + Vector2i(x,y)] = true
	for cell: Vector2i in floors:
		if reserved.has(cell):
			continue
		var roll := hash([layout_seed, cell, "props"])
		var edge := not floors.has(cell + Vector2i.UP) or not floors.has(cell + Vector2i.LEFT) or not floors.has(cell + Vector2i.RIGHT)
		if roll % (5 if edge else 60) != 0:
			continue
		if props.has(cell + Vector2i.LEFT) or props.has(cell + Vector2i.UP) or props.has(cell + Vector2i.RIGHT) or props.has(cell + Vector2i.DOWN):
			continue
		if items:
			var options: Array = DRESSING[depth-1]
			var tile: Vector2i = options[(roll >> 8) % options.size()]
			props[cell] = Rect2(Vector2(tile)*32,Vector2(32,32))
		else:
			props[cell] = [BARREL, POT, SKULL, BONES][(roll >> 8) % 4]
	_rebuild_trim()
	_add_chunks(decorations, props, _draw_props)

# Godot culls entire CanvasItems, not individual draw commands. Retain small
# draw lists so walking the maze never requires repainting the whole map.
func _rebuild_trim() -> void:
	for child in trim.get_children():
		child.hide()
		child.queue_free()
	_add_chunks(trim, floors, _draw_floor)
	_add_chunks(trim, walls, _draw_walls)

func _add_chunks(layer: Node2D, cells: Dictionary, paint: Callable) -> void:
	var groups := {}
	for cell: Vector2i in cells:
		var key := Vector2i((Vector2(cell) / CHUNK_SIDE).floor())
		if not groups.has(key):
			groups[key] = []
		groups[key].append(cell)
	for chunk_cells in groups.values():
		var chunk := Node2D.new()
		chunk.draw.connect(paint.bind(chunk, chunk_cells))
		layer.add_child(chunk)

func _draw_props(canvas: Node2D, cells: Array) -> void:
	for cell: Vector2i in cells:
		var center := Vector2(cell) * 32 + Vector2(16,16)
		var region: Rect2 = props[cell]
		if items:
			canvas.draw_texture_rect_region(items, Rect2(center - Vector2(16,16),Vector2(32,32)), region)
			continue
		var half := 15 if region == BARREL else 13
		if region != BONES:
			var base := 11 if region == BARREL else 6
			canvas.draw_rect(Rect2(center + Vector2(-7,base),Vector2(14,3)),Color("24193170"))
		canvas.draw_texture_rect_region(ATLAS, Rect2(center - Vector2.ONE * half, Vector2.ONE * half * 2), region, Color("dfd6e5"))

func _draw_floor(canvas: Node2D, cells: Array) -> void:
	for cell: Vector2i in cells:
		var at := Vector2(cell) * 32
		var roll := hash([layout_seed, cell, "stone"])
		if masonry:
			var tile := Vector2i(1 + roll % 3, 3)
			if roll % 11 == 0:
				tile = Vector2i(10 + (roll >> 8) % 3, 11)
			elif roll % 17 == 0:
				tile = Vector2i(12,10)
			canvas.draw_texture_rect_region(masonry,Rect2(at,Vector2(32,32)),Rect2(Vector2(tile)*32,Vector2(32,32)))
			if not floors.has(cell + Vector2i.UP):
				canvas.draw_rect(Rect2(at,Vector2(32,6)),Color("21193266"))
			continue
		canvas.draw_rect(Rect2(at,Vector2(32,32)), FLOOR_COLORS[roll % 4])
		if roll % 9 == 0:
			var chip := at + Vector2(6 + (roll >> 5) % 18, 7 + (roll >> 9) % 16)
			canvas.draw_rect(Rect2(chip,Vector2(4,2)),Color("352c4c52"))
			canvas.draw_rect(Rect2(chip + Vector2(2,2),Vector2(3,1)),Color("cbbadc44"))
			canvas.draw_rect(Rect2(chip + Vector2(-4,4),Vector2(2,2)),Color("38243a55"))
		if not floors.has(cell + Vector2i.UP):
			canvas.draw_rect(Rect2(at,Vector2(32,7)),Color("18122b55"))
			canvas.draw_rect(Rect2(at,Vector2(32,3)),Color("140d2244"))
		if not floors.has(cell + Vector2i.LEFT):
			canvas.draw_rect(Rect2(at,Vector2(3,32)),Color("19132640"))

func _draw_walls(canvas: Node2D, cells: Array) -> void:
	for cell: Vector2i in cells:
		var at := Vector2(cell) * 32
		var roll := hash([layout_seed, cell, "wall"])
		var north := floors.has(cell + Vector2i.UP)
		var south := floors.has(cell + Vector2i.DOWN)
		if water and pools.has(cell):
			_draw_pool(canvas, at, cell)
			continue
		if masonry:
			var target := Rect2(at,Vector2(32,32))
			if _pillar(cell):
				canvas.draw_texture_rect_region(masonry,target,Rect2(256,160,32,32))
				continue
			# Use only the brick face, not the double-sided shaft or pre-capped tile.
			var face := Rect2(32*(1 + roll%3),62,32,32)
			if south and roll % 4 == 0:
				face = Rect2(32*(5 + (roll >> 8)%5),252,32,32)
			canvas.draw_texture_rect_region(masonry,target,face)
			if not walls.has(cell + Vector2i.UP) or pools.has(cell + Vector2i.UP):
				canvas.draw_texture_rect_region(masonry,Rect2(at,Vector2(32,10)),Rect2(32,42,32,10))
			if floors.has(cell + Vector2i.LEFT):
				canvas.draw_texture_rect_region(masonry,Rect2(at,Vector2(6,32)),Rect2(20,64,6,32))
			if floors.has(cell + Vector2i.RIGHT):
				canvas.draw_texture_rect_region(masonry,Rect2(at+Vector2(26,0),Vector2(6,32)),Rect2(134,64,6,32))
			if south and items and (_torch_cell(cell) or roll % 4 == 1):
				var prop: Vector2i = [Vector2i(11,0),Vector2i(0,1),Vector2i(2,0)][depth-1]
				if _torch_cell(cell):
					prop = Vector2i(2,1)
				elif roll % 3 == 0:
					prop = Vector2i(3,1)
				canvas.draw_texture_rect_region(items,target,Rect2(Vector2(prop)*32,Vector2(32,32)))
			continue
		if south or north:
			canvas.draw_texture_rect_region(ATLAS,Rect2(at,Vector2(32,9)),CAP,Color("d6cce7"))
			canvas.draw_rect(Rect2(at+Vector2(0,9),Vector2(32,2)),Color("21183191"))
		if south:
			canvas.draw_rect(Rect2(at + Vector2(0,28),Vector2(32,4)),Color("1d122c84"))
			if _torch_cell(cell):
				canvas.draw_texture_rect_region(ATLAS,Rect2(at+Vector2(0,2),Vector2(32,32)),TORCH)
				canvas.draw_rect(Rect2(at+Vector2(14,10),Vector2(3,5)),Color("ffab43"))
				canvas.draw_rect(Rect2(at+Vector2(15,12),Vector2(2,3)),Color("fff6ac"))
			elif roll % 7 == 0:
				canvas.draw_texture_rect_region(ATLAS,Rect2(at,Vector2(32,32)),BANNER)
		elif not north and not arena:
			canvas.draw_texture_rect_region(ATLAS, Rect2(at,Vector2(32,32)),Rect2(160,192,32,32),Color("c3b9d7"))

func _draw_pool(canvas: Node2D, at: Vector2, cell: Vector2i) -> void:
	canvas.draw_texture_rect_region(water, Rect2(at,Vector2(32,32)),Rect2(448,160,32,32),Color(1.15,1.55,1.4))
	for direction: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		if pools.has(cell + direction):
			continue
		var normal := Vector2(direction)
		var size := Vector2(32,32) - normal.abs()*28
		var edge := at + Vector2(16,16) + normal*14 - size/2
		canvas.draw_rect(Rect2(edge,size),Color("332b46"))
		canvas.draw_rect(Rect2(edge+normal*2,size),Color("afa69e"))
