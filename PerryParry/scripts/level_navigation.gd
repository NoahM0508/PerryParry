extends NavigationRegion2D
## Put one region under a level or room root, alongside its TileMap(s).

signal navigation_updated

@export var geometry_root_path: NodePath = NodePath("..")
@export var agent_clearance: float = 14.0
@export_flags_2d_physics var wall_collision_mask: int = 1
@export var rebake_delay: float = 0.15

var revision: int = 0
var _baking: bool = false
var _dirty: bool = false
var _timer: Timer

func _ready() -> void:
	add_to_group("LevelNavigation")
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_timer.timeout.connect(_rebuild)
	add_child(_timer)
	request_rebake()

func contains_geometry(node: Node) -> bool:
	var geometry_root := get_node_or_null(geometry_root_path)
	return geometry_root != null and (node == geometry_root or geometry_root.is_ancestor_of(node))

func request_rebake() -> void:
	_dirty = true
	if not _baking:
		_timer.start(maxf(0.01, rebake_delay))

func _rebuild() -> void:
	if _baking or not _dirty:
		return
	var geometry_root := get_node_or_null(geometry_root_path) as Node2D
	if geometry_root == null:
		push_error("LevelNavigation requires a Node2D geometry root.")
		return
	_dirty = false
	_baking = true
	var polygon := NavigationPolygon.new()
	polygon.agent_radius = agent_clearance
	polygon.cell_size = NavigationServer2D.map_get_cell_size(get_navigation_map())
	polygon.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	polygon.parsed_collision_mask = wall_collision_mask
	var source := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(polygon, source, geometry_root)
	# Parsing uses the root's local coordinates; baking belongs to this region.
	var root_to_region := global_transform.affine_inverse() * geometry_root.global_transform
	var obstacles: Array[PackedVector2Array] = []
	for outline in source.get_obstruction_outlines():
		obstacles.append(root_to_region * outline)
	source.set_obstruction_outlines(obstacles)
	source.set_traversable_outlines([])
	_add_tile_surfaces(geometry_root, source)
	if source.get_traversable_outlines().is_empty():
		_on_baked(polygon)
		push_warning("LevelNavigation found no tiled surfaces under its geometry root.")
		return
	NavigationServer2D.bake_from_source_geometry_data_async(
		polygon, source, _on_baked.bind(polygon)
	)

func _add_tile_surfaces(node: Node, source: NavigationMeshSourceGeometryData2D) -> void:
	var cells: Dictionary = {}
	var tile_size := Vector2.ZERO
	if node is TileMap and node.tile_set:
		tile_size = Vector2(node.tile_set.tile_size)
		for layer in range(node.get_layers_count()):
			if node.is_layer_enabled(layer):
				for cell in node.get_used_cells(layer):
					cells[cell] = true
	elif node is TileMapLayer and node.tile_set and node.enabled:
		tile_size = Vector2(node.tile_set.tile_size)
		for cell in node.get_used_cells():
			cells[cell] = true
	if not cells.is_empty():
		# Merge horizontal tile runs. Empty map space never becomes walkable.
		var rows: Dictionary = {}
		for cell: Vector2i in cells:
			if not rows.has(cell.y):
				rows[cell.y] = []
			rows[cell.y].append(cell.x)
		var tile_to_region: Transform2D = global_transform.affine_inverse() * node.global_transform
		for row: int in rows:
			var columns: Array = rows[row]
			columns.sort()
			var first: int = columns[0]
			var last: int = first
			for index in range(1, columns.size() + 1):
				if index < columns.size() and columns[index] == last + 1:
					last = columns[index]
					continue
				var start: Vector2 = node.map_to_local(Vector2i(first, row)) - tile_size * 0.5
				var end := start + Vector2((last - first + 1) * tile_size.x, tile_size.y)
				source.add_traversable_outline(tile_to_region * PackedVector2Array([
					start, Vector2(end.x, start.y), end, Vector2(start.x, end.y)
				]))
				if index < columns.size():
					first = columns[index]
					last = first
	for child in node.get_children():
		_add_tile_surfaces(child, source)

func _on_baked(polygon: NavigationPolygon) -> void:
	if not is_inside_tree():
		return
	navigation_polygon = polygon
	_baking = false
	revision += 1
	navigation_updated.emit()
	if _dirty:
		_timer.start(maxf(0.01, rebake_delay))
