extends StaticBody2D
class_name DestructibleWall

signal destroyed(wall: DestructibleWall)

@export var max_health: int = 35
@export var destroy_on_player_touch: bool = false
@export var destroy_delay: float = 0.2

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

var current_health: int
var is_broken: bool = false
var _demolition_xp := 0

func receive_damage(amount: int, source: Node) -> void:
	if is_broken:
		return
	var stats = source.get("combat_stats") if is_instance_valid(source) else null
	var demolition: bool = stats != null and stats.has_demolitionist
	var final_damage: int = amount * (2 + stats.rank("demolitionist") if demolition else 1)
	_demolition_xp = stats.demolition_xp if demolition and final_damage >= current_health else 0
	take_damage(final_damage)
	if _demolition_xp > 0:
		var power := clampf((_demolition_xp - 15.0) / 160.0, 0, 1)
		source.damage_nearby_enemies(global_position, 48 + 48 * power, roundi(15 + 30 * power), false, "Debris")

func _ready() -> void:
	var scene := get_tree().current_scene
	if scene:
		var key := scene.scene_file_path.get_file().get_basename()
		if key in ["arena_room_1","arena_room_2","boss_arena"]:
			var point := [global_position.x,global_position.y]
			var spent: Array = UpgradeManager.arena_broken.get_or_add(key,[])
			if spent.has(point):
				is_broken = true
				queue_free()
				return
			destroyed.connect(func(_wall): spent.append(point), CONNECT_ONE_SHOT)
	current_health = max_health
	add_to_group("DestructibleWalls")
	update_frame()

func take_damage(amount: int) -> void:
	if is_broken:
		return

	current_health -= amount
	update_frame()

	if current_health <= 0:
		destroy()

func update_frame() -> void:
	if animated_sprite == null or max_health <= 0:
		return

	var ratio: float = float(current_health) / float(max_health)
	if ratio > 0.66:
		animated_sprite.frame = 0
	elif ratio > 0.33:
		animated_sprite.frame = 1
	elif ratio > 0.0:
		animated_sprite.frame = 2
	else:
		animated_sprite.frame = 3

func destroy() -> void:
	if is_broken:
		return
	is_broken = true
	var fx := preload("res://PerryParry/scripts/pixel_fx.gd")
	fx.burst(self, global_position, fx.BREAK, 48, Color("ffd5ad"))
	if _demolition_xp > 0 and get_tree().current_scene != null:
		var shard = load("res://PerryParry/scenes/xp_shard.tscn").instantiate()
		shard.xp_amount = _demolition_xp
		var parent := get_tree().current_scene
		shard.position = parent.to_local(global_position) if parent is Node2D else global_position
		parent.call_deferred("add_child", shard)
	# Exclude the broken body from navigation geometry during its death delay.
	set_deferred("collision_layer", 0)

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	if animated_sprite:
		animated_sprite.frame = 3

	destroyed.emit(self)
	for region in get_tree().get_nodes_in_group("LevelNavigation"):
		if region.contains_geometry(self):
			region.call_deferred("request_rebake")

	if destroy_delay > 0.0:
		await get_tree().create_timer(destroy_delay).timeout

	queue_free()

func _on_body_entered(body: Node) -> void:
	if destroy_on_player_touch and body.is_in_group("Player"):
		destroy()
