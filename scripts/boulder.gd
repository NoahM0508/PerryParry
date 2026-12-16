extends "res://PerryParry/scripts/base_projectile.gd"
class_name Boulder

@export var lifetime: float = 5.0
@export var rotation_speed: float = 4.0
var _age: float = 0.0
var _parry_applied: bool = false
var core := false
var storm := false

func _draw() -> void:
	if core and not is_parried:
		draw_arc(Vector2.ZERO, 17, 0, TAU, 24, Color("ffbf3e"), 3)
		draw_arc(Vector2.ZERO, 15, 0, TAU, 24, Color("fff7b4"), 1)

func _init() -> void:
	speed = 300.0
	damage = 25
	max_range = 1500.0

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		finish()
		return
	super(delta)
	rotation += rotation_speed * delta

func make_copy(new_direction: Vector2) -> Projectile:
	# Bosses skin and resize the scene at launch. Echoes and splits need that skin too.
	var copy := super.make_copy(new_direction)
	copy.scale = scale
	copy.modulate = modulate
	var icon := get_node_or_null("Sprite2D") as Sprite2D
	if icon:
		var copied_icon := copy.get_node("Sprite2D") as Sprite2D
		copied_icon.texture = icon.texture
		copied_icon.texture_filter = icon.texture_filter
		copied_icon.scale = icon.scale
	return copy

func get_parried(new_shooter: Node) -> void:
	if not core:
		return
	if not _parry_applied:
		damage *= 2
		_parry_applied = true
		if is_instance_valid(shooter) and shooter.has_method("apply_stun"):
			shooter.apply_stun(1.1)
			queue_redraw()
	super(new_shooter)
	modulate = Color(0.3, 0.8, 1.0)
