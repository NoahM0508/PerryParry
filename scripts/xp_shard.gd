extends Area2D

@export var xp_amount: int = 20
@export var magnet_range: float = 50.0
@export var move_speed: float = 400.0

var target: Node2D = null
const OVERTIME_LIMIT := 64

func _ready() -> void:
	target = get_tree().get_first_node_in_group("Player")
	# Only consolidate distant overtime drops. Keep the full XP and leave
	# pickups inside the player's magnet range alone.
	if is_in_group("OvertimeXP") and get_tree().get_node_count_in_group("OvertimeXP") > OVERTIME_LIMIT and not _in_range():
		var nearest: Area2D
		var distance := INF
		for shard in get_tree().get_nodes_in_group("OvertimeXP"):
			if shard == self or shard.is_queued_for_deletion() or shard._in_range():
				continue
			var d := global_position.distance_squared_to(shard.global_position)
			if d < distance:
				distance = d
				nearest = shard
		if nearest:
			nearest.xp_amount += xp_amount
			queue_free()
			return
	body_entered.connect(_on_body_entered)

func _in_range() -> bool:
	return is_instance_valid(target) and global_position.distance_squared_to(target.global_position) <= magnet_range * magnet_range

func _physics_process(delta: float) -> void:
	if _in_range():
		global_position = global_position.move_toward(target.global_position, move_speed * delta)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("Player"):
		if body.has_method("gain_xp"):
			body.call("gain_xp", xp_amount)
		queue_free()
