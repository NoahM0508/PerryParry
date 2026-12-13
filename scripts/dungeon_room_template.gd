extends Resource
## Union of floor rectangles relative to the central corridor junction (0,0).
## Keep the central three rows and columns clear for connections.
@export var floors: Array[Rect2i]
@export var cover_cells: Array[Vector2i]
## Breakable cover is placed on floor, not cut out of the tilemap.
@export var breakable_cells: Array[Vector2i]
@export var spawn_cells: Array[Vector2i]
