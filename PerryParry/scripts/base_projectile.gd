extends Area2D
class_name Projectile

const CombatEffects = preload("res://PerryParry/scripts/combat_effects.gd")
const FX = preload("res://PerryParry/scripts/pixel_fx.gd")

@export var damage: int = 10
@export var speed: float = 100.0
@export var max_range: float = 1000.0

var direction: Vector2 = Vector2.RIGHT
var shooter: Node = null
var source_label := "Projectile"
var shot_record: RefCounted
var start_pos: Vector2
var piercing_remaining: int = 0
var ricochet_remaining: int = 0
var shrapnel_count: int = 0
var shrapnel_fraction: float = 0.15
var is_parried: bool = false
var critical := false
var is_duplicate: bool = false
var is_echo := false
var is_shrapnel: bool = false
var hit_effect := WeaponStats.HitEffect.NONE
var distance_travelled: float = 0.0
var slow_fraction := 0.5
var wake_timer := 0.0
var wake_fraction := 0.0
var prism := false
var siphon := false
var push_distance := 0.0
var shatter_bonus := 0.0
var shatter_duration := 0.0
var bounce_bonus := 0.0
var bounce_base := 0
var bounce_gain := 0.0
var slow_timer: float = 0.0
var _finished: bool = false
var _friendly: bool = false
var _split_done: bool = false
var _hit_ids: Dictionary = {}
var _hit_bodies: Array[RID] = []
var _sweep := PhysicsRayQueryParameters2D.new()
var _edge_sweep: PhysicsShapeQueryParameters2D
var _overlap: PhysicsShapeQueryParameters2D
var _shape_node: CollisionShape2D
static var _templates := {}

func _ready() -> void:
	start_pos = global_position
	_shape_node = get_node_or_null("CollisionShape2D")
	_sweep.hit_from_inside = true
	_friendly = is_parried or (is_instance_valid(shooter) and shooter.is_in_group("Player"))
	# Friendly shots still monitor targets, but no other area needs to
	# detect them. In particular, duplicates start at the exact same point.
	if _friendly:
		collision_layer = 0
		monitorable = false
		# Query the same shape on demand for dense secondary volleys. Registering
		# hundreds of overlapping Area2Ds creates a quadratic number of pairs.
		if is_duplicate:
			if _shape_node and _shape_node.shape and not _shape_node.disabled:
				_overlap = PhysicsShapeQueryParameters2D.new()
				_overlap.shape = _shape_node.shape
				_overlap.collision_mask = collision_mask
				_overlap.collide_with_areas = true
				_shape_node.disabled = true
				monitoring = false
	add_to_group("Projectiles")
	if _overlap:
		return
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func apply_chronoshift(duration: float, fraction := 0.5) -> void:
	if not _friendly:
		slow_fraction = fraction
		slow_timer = maxf(slow_timer, duration)

func is_hostile_to(player: Node) -> bool:
	return not _friendly and not is_parried and shooter != player and not _finished

func _physics_process(delta: float) -> void:
	if _finished:
		return
	var slowed_time := minf(delta, slow_timer)
	slow_timer = maxf(0.0, slow_timer - delta)
	var wake_time := minf(delta, wake_timer)
	wake_timer = maxf(0, wake_timer - delta)
	# Use the stronger slow during overlap.
	var lost := slowed_time * slow_fraction + wake_time * wake_fraction
	lost -= minf(slowed_time, wake_time) * minf(slow_fraction, wake_fraction)
	var remaining := minf(speed * (delta - lost), max_range - distance_travelled)
	var excludes := _hit_bodies
	var space := get_world_2d().direct_space_state
	if _overlap:
		_overlap.transform = _shape_node.global_transform
		for contact in space.intersect_shape(_overlap, 64):
			if not is_instance_valid(contact.collider):
				continue
			if contact.collider is Area2D:
				_on_area_entered(contact.collider)
			else:
				_on_body_entered(contact.collider)
			if _finished:
				return
	var query := _sweep
	query.collision_mask = collision_mask
	# Swept rays prevent fast bullets tunneling through walls and piercing targets.
	for iteration in range(16):
		if remaining <= 0.001 or _finished:
			break
		var from := global_position
		var destination := from + direction.normalized() * remaining
		query.from = from
		query.to = destination
		query.exclude = excludes
		var hit := space.intersect_ray(query)
		# Skip only allies on this segment. They must not consume piercing or
		# the bounce budget, or hide the wall immediately behind a crowd.
		while not hit.is_empty() and _ignores(hit.collider):
			# Only the current sweep should ignore an ally it crossed.
			if is_same(excludes, _hit_bodies):
				excludes = _hit_bodies.duplicate()
			excludes.append(hit.rid)
			query.exclude = excludes
			hit = space.intersect_ray(query)
		var end: Vector2 = hit.position if not hit.is_empty() else destination
		if _friendly and _shape_node and _shape_node.shape and (_overlap or not _shape_node.disabled):
			var edge := _edge_target(space, end - from, excludes, hit.get("collider"))
			if edge:
				end = edge.position
				hit = edge
		if not _friendly:
			var player := get_tree().get_first_node_in_group("Player")
			if is_instance_valid(player) and player.has_method("try_parry_projectile_sweep"):
				if player.try_parry_projectile_sweep(self, from, end):
					return
		var travelled := from.distance_to(end)
		global_position = end
		distance_travelled += travelled
		remaining -= travelled
		if hit.is_empty():
			break
		var body: Node = hit.collider
		var wall := not body.has_method("take_damage") or body.is_in_group("DestructibleWalls")
		if wall:
			FX.burst(self, end, FX.HIT, 16, Color("edcb93c0"), 0.14)
			if body.has_method("take_damage"):
				_damage_target(body)
			var normal: Vector2 = hit.normal
			_split(normal * 2.0)
			if ricochet_remaining > 0 and normal.length_squared() > 0.0:
				ricochet_remaining -= 1
				if bounce_bonus > 0:
					if bounce_gain == 0:
						bounce_base = damage
					bounce_gain = minf(0.6, bounce_gain + bounce_bonus)
					damage = roundi(bounce_base * (1.0 + bounce_gain))
				direction = direction.bounce(normal).normalized()
				if prism:
					direction = CombatEffects.assist(self, direction, normal)
				global_position += normal * 0.5
				rotation = direction.angle()
			else:
				finish()
		else:
			_hit_target(body)
			if not is_same(excludes, _hit_bodies) or not body is CollisionObject2D:
				excludes.append(hit.rid)
	# Match the sweep's stopping tolerance, including subpixel roundoff.
	if max_range - distance_travelled <= 0.001:
		finish()

# Area2D samples only the endpoints. Sweep the actual footprint up to the
# first ray contact, preserving the center ray for walls and bounce normals.
func _edge_target(space: PhysicsDirectSpaceState2D, motion: Vector2, excludes: Array[RID], direct: Node) -> Dictionary:
	if not _edge_sweep:
		_edge_sweep = PhysicsShapeQueryParameters2D.new()
		_edge_sweep.shape = _shape_node.shape
	_edge_sweep.transform = _shape_node.global_transform
	_edge_sweep.motion = motion
	_edge_sweep.collision_mask = collision_mask
	_edge_sweep.exclude = excludes
	var nearest := motion.length()
	var axis := motion.normalized()
	var result := {}
	for contact in space.intersect_shape(_edge_sweep):
		var body: Node2D = contact.collider
		if body == direct or _ignores(body) or not body.is_in_group("Enemies") or not body.has_method("take_damage"):
			continue
		var along := (body.global_position - global_position).dot(axis)
		if along >= 0 and along < nearest:
			nearest = along
			result = contact
			result.position = global_position + axis * along
	return result

func _ignores(target: Node) -> bool:
	return target == shooter or (_friendly and target.is_in_group("Player")) or (not _friendly and target.is_in_group("Enemies"))

func _on_area_entered(area: Area2D) -> void:
	if not _finished and not _ignores(area) and area.has_method("take_damage"):
		_hit_target(area)

func _on_body_entered(body: Node) -> void:
	if _finished or _ignores(body):
		return
	if body.is_in_group("Player") and body.has_method("try_parry_projectile") and body.try_parry_projectile(self):
		return
	if body.has_method("take_damage") and not body.is_in_group("DestructibleWalls"):
		_hit_target(body)
	else:
		# Wall impacts are resolved by the sweep, which supplies the bounce normal.
		# A projectile spawned inside geometry has no safe reflection direction.
		# A wide shard can overlap the wall it is leaving. Its first swept ray
		# still detects solid geometry at or ahead of its center.
		if distance_travelled <= 0.0 and not is_shrapnel:
			if body.has_method("take_damage"):
				_damage_target(body)
			_split()
			finish()

func _damage_target(target: Node) -> bool:
	var id := target.get_instance_id()
	if _hit_ids.has(id):
		return false
	_hit_ids[id] = true
	if target is CollisionObject2D and not target.is_in_group("DestructibleWalls"):
		_hit_bodies.append(target.get_rid())
	var was_enemy := critical and _friendly and target.is_in_group("Enemies")
	if target.is_in_group("Enemies"):
		if _friendly and not is_shrapnel and hit_effect == WeaponStats.HitEffect.FREEZE and target.has_method("freeze"):
			target.freeze()
		FX.burst(self, global_position, FX.SPARK if critical else FX.HIT, 32 if critical else 20, Color("ffe9b4"), 0.16)
	if target.is_in_group("Player") and target.has_method("execute_parry"):
		# Keep attribution even when the original shooter has already despawned.
		target.take_damage(damage, source_label)
	else:
		if shot_record and target.is_in_group("Enemies"):
			shot_record.count("hits")
			shot_record = null
		var label := source_label
		if is_shrapnel:
			label = "Shrapnel"
		elif is_echo:
			label = "Echo"
		elif is_parried:
			label = "Bullet Duplication" if is_duplicate else "Parry"
		var enemy := target.has_method("apply_vulnerable")
		var boosted: bool = enemy and siphon and target.shatter_timer > 0
		CombatEffects.deal_damage(target, damage * (1.15 if boosted else 1.0), shooter if is_instance_valid(shooter) else null, label)
		if enemy and is_parried and not is_shrapnel:
			if shatter_bonus > 0:
				target.shatter_bonus = shatter_bonus
				target.shatter_timer = shatter_duration
			if push_distance > 0:
				target.move_and_collide(direction * push_distance)
	if _friendly and not is_shrapnel and hit_effect == WeaponStats.HitEffect.CHAIN and target is CharacterBody2D:
		_arc_to_neighbor(target)
	if was_enemy and (not is_instance_valid(target) or not target.is_in_group("Enemies")):
		CombatEffects.hitstop(get_tree())
	return true

func _arc_to_neighbor(target: CharacterBody2D) -> void:
	var nearest: CharacterBody2D
	var reach := 132.0
	var start := target.global_position
	for other in get_tree().get_nodes_in_group("Enemies"):
		if not other is CharacterBody2D or _hit_ids.has(other.get_instance_id()):
			continue
		var distance := start.distance_to(other.global_position)
		if distance > reach:
			continue
		var ray := PhysicsRayQueryParameters2D.create(start, other.global_position, 1, [target.get_rid()])
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider != other:
			continue
		nearest = other
		reach = distance
	if not nearest:
		return
	var end := nearest.global_position
	var arc := Line2D.new()
	arc.width = 2
	arc.z_index = 7
	arc.default_color = Color("82f7ff")
	arc.top_level = true
	for i in range(7):
		var jitter := Vector2.ZERO if i in [0,6] else Vector2(randf_range(-5,5),randf_range(-5,5))
		arc.add_point(start.lerp(end, i / 6.0) + jitter)
	get_tree().current_scene.add_child(arc)
	var fade := arc.create_tween()
	fade.tween_property(arc, "modulate:a", 0.0, 0.15)
	fade.tween_callback(arc.queue_free)
	CombatEffects.deal_damage(nearest, maxf(1.0, damage * 0.5), shooter if is_instance_valid(shooter) else null, "Chain lightning")

func _hit_target(target: Node) -> void:
	if not _damage_target(target):
		return
	_split()
	if piercing_remaining > 0:
		piercing_remaining -= 1
	else:
		finish()

func make_copy(new_direction: Vector2) -> Projectile:
	var copy: Projectile
	if scene_file_path.is_empty():
		copy = duplicate()
	else:
		# A single split volley can instantiate hundreds of the same scene.
		if not _templates.has(scene_file_path):
			_templates[scene_file_path] = load(scene_file_path)
		copy = _templates[scene_file_path].instantiate()
	# Node.duplicate() does not copy non-exported script variables.
	copy.damage = damage
	copy.speed = speed
	copy.max_range = max_range
	copy.direction = new_direction.normalized()
	copy.rotation = copy.direction.angle()
	copy.shooter = shooter if is_instance_valid(shooter) else null
	copy.is_parried = is_parried
	copy.critical = critical
	copy.hit_effect = hit_effect
	copy.is_duplicate = true
	copy.piercing_remaining = piercing_remaining
	copy.ricochet_remaining = ricochet_remaining
	copy.bounce_bonus = bounce_bonus
	copy.prism = prism
	copy.siphon = siphon
	copy.push_distance = push_distance
	copy.shatter_bonus = shatter_bonus
	copy.shatter_duration = shatter_duration
	copy.shrapnel_count = shrapnel_count
	copy.shrapnel_fraction = shrapnel_fraction
	return copy

func _split(offset: Vector2 = Vector2.ZERO) -> void:
	if _split_done or is_shrapnel or shrapnel_count <= 0:
		return
	_split_done = true
	var parent := get_tree().current_scene
	if parent == null:
		return
	# Wall impacts scatter back into open space. Other impacts can burst in any direction.
	var wall_hit := not offset.is_zero_approx()
	var span := PI * 0.92 if wall_hit else TAU
	var start := offset.angle() - span * 0.5 if wall_hit else randf_range(0, TAU)
	for i in range(shrapnel_count):
		var angle := start + span * (i + randf_range(0.08, 0.92)) / shrapnel_count
		var shard := make_copy(Vector2.from_angle(angle))
		shard.damage = maxi(1, roundi(damage * shrapnel_fraction))
		shard.is_shrapnel = true
		shard.shrapnel_count = 0
		shard.piercing_remaining = 0
		shard.ricochet_remaining = 0
		shard.siphon = false
		shard.max_range = minf(max_range, 220.0)
		shard.scale *= 0.5
		shard._hit_ids = _hit_ids.duplicate()
		shard._hit_bodies = _hit_bodies.duplicate()
		CombatEffects.spawn_projectile(shard, parent, global_position + offset)

func get_parried(new_shooter: Node) -> void:
	shooter = new_shooter
	is_parried = true
	_friendly = true
	# A deflection can come from the parry area's physics callback.
	set_deferred("collision_layer", 0)
	set_deferred("monitorable", false)
	wake_timer = 0.0
	slow_timer = 0.0
	distance_travelled = 0.0
	start_pos = global_position
	_hit_ids.clear()
	_hit_bodies.clear()

func finish() -> void:
	if _finished:
		return
	_finished = true
	if monitoring:
		set_deferred("monitoring", false)
	queue_free()
