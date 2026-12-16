extends RefCounted

static func assist(shot: Node2D, heading: Vector2, normal: Vector2) -> Vector2:
	var nearest := INF
	var result := heading
	for enemy in shot.get_tree().get_nodes_in_group("Enemies"):
		var offset: Vector2 = enemy.global_position - shot.global_position
		if offset.length_squared() < nearest:
			nearest = offset.length_squared()
			result = heading.rotated(clampf(heading.angle_to(offset), -PI / 15, PI / 15))
	return result if result.dot(normal) > 0 else heading

static var stopping := false

static func hitstop(tree: SceneTree) -> void:
	if stopping or tree.paused or not is_equal_approx(Engine.time_scale, 1.0):
		return
	stopping = true
	Engine.time_scale = 0.08
	# Ignore slowdown and pause so upgrades or scene changes cannot strand the clock.
	await tree.create_timer(0.05, true, false, true).timeout
	if is_equal_approx(Engine.time_scale, 0.08):
		Engine.time_scale = 1.0
	stopping = false

static func deal_damage(target: Node, amount: float, source: Node, label := "Other") -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	var damage := maxi(0, roundi(amount))
	if target.has_method("receive_combat_hit"):
		target.receive_combat_hit(damage, source, label)
	elif target.has_method("receive_damage"):
		target.receive_damage(damage, source)
	elif target.has_method("take_damage"):
		target.take_damage(damage)

static func spawn_projectile(projectile: Node2D, parent: Node, point: Vector2) -> void:
	# Physics callbacks cannot add collision objects while queries are flushing.
	projectile.position = parent.to_local(point) if parent is Node2D else point
	parent.call_deferred("add_child", projectile)
