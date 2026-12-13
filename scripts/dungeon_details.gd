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
var floors: Dictionary
var walls := {}
var layout_seed: int
var props := {}
var reserved := {}
var arena := false

func setup(layer: TileMapLayer, cells: Dictionary, value: int) -> void:
	floors = cells
	refresh_walls(layer)
	_prepare(layer, value)

func refresh_walls(layer: TileMapLayer) -> void:
	walls.clear()
	for cell in layer.get_used_cells():
		if not floors.has(cell):
			walls[cell] = true
	queue_redraw()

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
	texture_filter = TEXTURE_FILTER_NEAREST
	# Relative to terrain: tiles -4, trim -3, props -2, actors 0.
	z_index = 1
	layer.z_index = -4
	layer.modulate = Color("c4bcde")
	layer.add_child(self)
	var decorations := Node2D.new()
	decorations.name = "FloorProps"
	decorations.draw.connect(_draw_props.bind(decorations))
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
		if roll % (7 if edge else 50) != 0:
			continue
		if props.has(cell + Vector2i.LEFT) or props.has(cell + Vector2i.UP) or props.has(cell + Vector2i.RIGHT) or props.has(cell + Vector2i.DOWN):
			continue
		props[cell] = [BARREL, POT, SKULL, BONES][(roll >> 8) % 4]

func _draw_props(canvas: Node2D) -> void:
	for cell: Vector2i in props:
		var center := Vector2(cell) * 32 + Vector2(16,16)
		var region: Rect2 = props[cell]
		var half := 15 if region == BARREL else 13
		if region != BONES:
			var base := 11 if region == BARREL else 6
			canvas.draw_rect(Rect2(center + Vector2(-7,base),Vector2(14,3)),Color("24193170"))
		canvas.draw_texture_rect_region(ATLAS, Rect2(center - Vector2.ONE * half, Vector2.ONE * half * 2), region, Color("dfd6e5"))

func _draw() -> void:
	for cell: Vector2i in floors:
		var at := Vector2(cell) * 32
		var roll := hash([layout_seed, cell, "stone"])
		draw_rect(Rect2(at,Vector2(32,32)), FLOOR_COLORS[roll % 4])
		if not floors.has(cell + Vector2i.UP):
			draw_rect(Rect2(at,Vector2(32,7)),Color("18122b55"))
			draw_rect(Rect2(at,Vector2(32,3)),Color("140d2244"))
		if not floors.has(cell + Vector2i.LEFT):
			draw_rect(Rect2(at,Vector2(3,32)),Color("19132640"))
	for cell: Vector2i in walls:
		var at := Vector2(cell) * 32
		var roll := hash([layout_seed, cell, "wall"])
		var north := floors.has(cell + Vector2i.UP)
		var south := floors.has(cell + Vector2i.DOWN)
		if south or north:
			draw_texture_rect_region(ATLAS,Rect2(at,Vector2(32,9)),CAP,Color("d6cce7"))
			draw_rect(Rect2(at+Vector2(0,9),Vector2(32,2)),Color("21183191"))
		if south:
			if roll % 7 == 0:
				draw_texture_rect_region(ATLAS,Rect2(at,Vector2(32,32)),BANNER)
			elif roll % 7 == 1:
				draw_texture_rect_region(ATLAS,Rect2(at+Vector2(0,2),Vector2(32,32)),TORCH)
				draw_rect(Rect2(at+Vector2(14,10),Vector2(3,5)),Color("ffab43"))
				draw_rect(Rect2(at+Vector2(15,12),Vector2(2,3)),Color("fff6ac"))
		elif not north and not arena:
			draw_texture_rect_region(ATLAS, Rect2(at,Vector2(32,32)),Rect2(160,192,32,32),Color("c3b9d7"))
