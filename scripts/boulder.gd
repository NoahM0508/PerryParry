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

func get_parried(new_shooter: Node) -> void:
	if not _parry_applied:
		damage *= 2
		_parry_applied = true
		if core and is_instance_valid(shooter) and shooter.has_method("apply_stun"):
			shooter.apply_stun(1.1)
			queue_redraw()
		if storm:
			_clear_storm(new_shooter)
	super(new_shooter)
	modulate = Color(0.3, 0.8, 1.0)

func _clear_storm(player: Node) -> void:
	# Chain through nearby hostile rocks only, never erase returned projectiles.
	var pending := [global_position]
	while not pending.is_empty():
		var center: Vector2 = pending.pop_back()
		player.spawn_vfx_ring(center, 96, Color("72dfffb0"))
		player.damage_nearby_enemies(center, 96, 15, false)
		for other in get_tree().get_nodes_in_group("Projectiles"):
			if other == self or not other is Boulder or not other.storm or not other.is_hostile_to(player):
				continue
			if center.distance_to(other.global_position) <= 96:
				pending.append(other.global_position)
				other.finish()
