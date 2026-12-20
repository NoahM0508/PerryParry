extends Area2D

@export var xp_amount: int = 20
@export var magnet_range: float = 50.0
@export var move_speed: float = 400.0

var bonus_coin := false
var extra_coins := 0
var target: Node2D = null
const OVERTIME_LIMIT := 64

func _ready() -> void:
	add_to_group("LooseXP")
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
			nearest.extra_coins += extra_coins + int(bonus_coin)
			queue_free()
			return
	body_entered.connect(_on_body_entered)

func _in_range() -> bool:
	if not is_instance_valid(target):
		return false
	var radius := magnet_range
	if target.get("combat_stats"):
		radius += target.combat_stats.pickup_bonus
	return global_position.distance_squared_to(target.global_position) <= radius * radius

func _physics_process(delta: float) -> void:
	if _in_range():
		global_position = global_position.move_toward(target.global_position, move_speed * delta)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("Player") and not is_queued_for_deletion() and body.health > 0:
		if bonus_coin or extra_coins > 0:
			UpgradeManager.coins += extra_coins + int(bonus_coin)
		if body.has_method("gain_xp"):
			body.call("gain_xp", xp_amount)
		queue_free()
