extends Node2D
## Rasterize the actual guard sector in local pixel blocks. The guard and its
## preview share one lifetime; only impact sparks outlive a successful catch.
const STEP := 2
var is_active := false
var arc_direction := Vector2.RIGHT
var cone_angle_rad := 0.0
var sweet_spot_angle_rad := 0.0
var arc_range := 0.0

func activate(direction: Vector2, degrees: float, reach: float, sweet: float) -> void:
	is_active = true
	update_cone(direction, degrees, reach, sweet)
	queue_redraw()

func update_cone(direction: Vector2, degrees: float, reach: float, sweet: float) -> void:
	var aim := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	if aim.is_equal_approx(arc_direction) and deg_to_rad(degrees) == cone_angle_rad and reach == arc_range and deg_to_rad(sweet) == sweet_spot_angle_rad:
		return
	arc_direction = aim
	cone_angle_rad = deg_to_rad(degrees)
	sweet_spot_angle_rad = deg_to_rad(sweet)
	arc_range = reach
	queue_redraw()

func deactivate() -> void:
	is_active = false
	queue_redraw()

func _draw() -> void:
	if not is_active:
		return
	var radius := ceili(arc_range / STEP)
	var limit := cos(cone_angle_rad * 0.5)
	var perfect := cos(sweet_spot_angle_rad * 0.5)
	var slope := tan(cone_angle_rad * 0.5)
	var block := Vector2.ONE * STEP
	for y in range(-radius, radius):
		for x in range(-radius, radius):
			var point := Vector2(x,y) * STEP
			var center := point + block * 0.5
			var along := center.dot(arc_direction)
			if along <= 0.0 or center.length_squared() > arc_range * arc_range:
				continue
			var distance := center.length()
			if along < distance * limit:
				continue
			var gold := along >= distance * perfect
			var ink := Color("ffcf5464") if gold else Color("39c6e440")
			var rim := arc_range - distance
			if rim < STEP:
				ink = Color("fff5bc") if gold else Color("b8ffff")
			elif rim < STEP * 2 or (along * slope - absf(center.cross(arc_direction))) * limit < STEP:
				ink = Color("ffad40df") if gold else Color("24c5ecce")
			elif rim < STEP * 4 and (x+y) % 2 == 0:
				ink = Color("ffdb757c") if gold else Color("69eafb71")
			draw_rect(Rect2(point, block), ink)
