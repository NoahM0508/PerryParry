extends Control
## Screen-space overlay. A finger keeps its initial role until it lifts.
const LABELS := {"Space":"PARRY","L_Shift":"DASH","E":"USE","Swap_Weapon":"SWAP",
	"Reload":"LOAD","Q":"DROP","map":"MAP","pause":"II"}
signal mode_changed
var player
var active := false
var direction := Vector2.ZERO
var pending_dash := Vector2.ZERO
var firing := false
var target := Vector2.ZERO
var centers := {}
var unit := 1.0
var fingers := {}
var manual := Vector2.ZERO
var knob := Vector2.ZERO
var focused := true
var cooling := Vector2i.ZERO
var orientation_hint := Label.new()
var hint_timer := Timer.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	orientation_hint.text = "Rotate for larger controls"
	orientation_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	orientation_hint.mouse_filter = MOUSE_FILTER_IGNORE
	orientation_hint.add_theme_font_size_override("font_size", 42)
	orientation_hint.add_theme_constant_override("outline_size", 8)
	orientation_hint.add_theme_color_override("font_outline_color", Color("100f1d"))
	orientation_hint.hide()
	add_child(orientation_hint)
	hint_timer.one_shot = true
	hint_timer.timeout.connect(orientation_hint.hide)
	add_child(hint_timer)
	resized.connect(layout)
	layout()
	refresh()

func layout() -> void:
	reset()
	unit = minf(size.x / 960.0, size.y / 540.0)
	var left := Vector2(0, size.y)
	var right := size
	centers = {"move":left + Vector2(110,-193)*unit,
		"Space":right - Vector2(105,112)*unit, "L_Shift":right - Vector2(219,95)*unit,
		"E":right - Vector2(94,207)*unit, "Swap_Weapon":right - Vector2(185,193)*unit,
		"Reload":right - Vector2(271,185)*unit, "Q":right - Vector2(356,185)*unit,
		"map":Vector2(size.x/2, size.y-58*unit), "pause":Vector2(size.x/2 + 89*unit, size.y-58*unit)}
	update_orientation_hint()

func update_orientation_hint() -> void:
	if not active or size.y <= size.x:
		hint_timer.stop()
		orientation_hint.hide()
		return
	orientation_hint.size = Vector2(size.x, 64)
	orientation_hint.position = Vector2(0, size.y - 340 * unit)
	orientation_hint.show()
	hint_timer.start(4.0)

func radius(action: String) -> float:
	return float({"move":64,"Space":55,"L_Shift":48}.get(action,37)) * unit

func refresh() -> void:
	var mode: int = SettingsManager.values.Touch
	var enabled: bool = mode == 1 or (mode == 0 and SettingsManager.touch_detected)
	enabled = enabled and focused
	if enabled != active:
		reset()
		active = enabled
		update_orientation_hint()
		mode_changed.emit()
	if active:
		var timers := Vector2i(ceili(player.parry_cooldown_timer * 10),ceili(player.dash_cooldown_timer * 10))
		if timers != cooling:
			cooling = timers
			queue_redraw()
	visible = active and not get_tree().paused and player.health > 0

func reset() -> void:
	fingers.clear()
	direction = Vector2.ZERO
	knob = Vector2.ZERO
	pending_dash = Vector2.ZERO
	firing = false
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: focused = false
	if what == NOTIFICATION_APPLICATION_FOCUS_IN: focused = true
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		reset()
		hide()
	elif what in [NOTIFICATION_UNPAUSED, NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready():
		refresh()

func move_pad(point: Vector2) -> void:
	knob = (point - centers.move).limit_length(radius("move"))
	direction = knob.normalized() if knob.length() > radius("move") * 0.22 else Vector2.ZERO
	queue_redraw()

func _input(event: InputEvent) -> void:
	# A physical input can take over on a hybrid device. Ignore synthetic mouse
	# clicks that Godot creates from a touchscreen for menu navigation.
	if active and SettingsManager.values.Touch == 0 and event.device != InputEvent.DEVICE_ID_EMULATION:
		if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
			SettingsManager.touch_detected = false
			refresh()
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	if event is InputEventScreenTouch and event.pressed:
		SettingsManager.touch_detected = true
		refresh()
	if not visible: return
	var id: int = event.index
	var point: Vector2 = event.position
	if player.is_in_group("PracticePlayer") and not fingers.has(id):
		var controls = get_tree().current_scene.get("controls")
		if controls and controls.get_global_rect().has_point(point): return
	get_viewport().set_input_as_handled()
	if event is InputEventScreenDrag:
		match fingers.get(id,""):
			"move": move_pad(point)
			"manual": manual = point
		return
	if not event.pressed or event.canceled:
		if fingers.get(id,"") == "move": move_pad(centers.move)
		fingers.erase(id)
		queue_redraw()
		return
	var action := "manual"
	for key in centers:
		if point.distance_to(centers[key]) <= radius(key):
			action = key
			break
	if fingers.has(id) or fingers.values().has(action): return
	fingers[id] = action
	queue_redraw()
	match action:
		"move": move_pad(point)
		"manual": manual = point
		"L_Shift":
			# Both thumbs can lift before the next physics tick.
			pending_dash = player.last_direction if direction.is_zero_approx() else direction
		"Space": player.try_parry()
		_:
			# Use the same action path as remapped keys for doors and menus.
			for down in [true,false]:
				var tap := InputEventAction.new()
				tap.action = action
				tap.pressed = down
				Input.parse_input_event(tap)

func acquire() -> void:
	firing = false
	if fingers.values().has("manual"):
		target = player.get_canvas_transform().affine_inverse() * manual
		firing = true
		return
	var weapon = player.weapon_holder.get_weapon()
	if not weapon or not weapon.stats: return
	var limit: float = weapon.stats.max_range * (1.0 + player.combat_stats.range_bonus / 100.0)
	var point := nearest_visible_enemy(limit)
	if point.is_finite():
		target = point
		firing = true

func parry_direction() -> Vector2:
	if not direction.is_zero_approx(): return direction
	# A guard targets the enemy independently of weapon range or manual fire.
	var point := nearest_visible_enemy(INF)
	if not point.is_finite(): return player.last_direction
	return player.global_position.direction_to(point)

func nearest_visible_enemy(limit: float) -> Vector2:
	var origin: Vector2 = player.global_position
	var nearest := Vector2.INF
	var best := limit * limit
	var viewport := get_viewport_rect()
	var transform: Transform2D = player.get_canvas_transform()
	var enemies := get_tree().get_nodes_in_group("Enemies")
	var excluded: Array[RID] = [player.get_rid()]
	for enemy in enemies:
		if enemy is CollisionObject2D: excluded.append(enemy.get_rid())
	var query := PhysicsRayQueryParameters2D.create(origin,origin,1,excluded)
	query.hit_from_inside = true
	for enemy in enemies:
		if enemy.is_queued_for_deletion() or not enemy.is_visible_in_tree(): continue
		if enemy.get("current_health") == null or enemy.current_health <= 0: continue
		var shape = enemy.get_node_or_null("CollisionShape2D")
		var point: Vector2 = shape.global_position if shape else enemy.global_position
		var distance := origin.distance_squared_to(point)
		if distance > best or not viewport.has_point(transform * point): continue
		query.to = point
		if not player.get_world_2d().direct_space_state.intersect_ray(query).is_empty(): continue
		best = distance
		nearest = point
	return nearest

func _draw() -> void:
	if not active: return
	for key in centers:
		var center: Vector2 = centers[key]
		var r := radius(key)
		var color := Color("94ebdb") if fingers.values().has(key) else Color("e1ecff")
		draw_circle(center,r,Color(0.03,0.06,0.12,0.52))
		draw_arc(center,r,0,TAU,48,color,2*unit,true)
		if key == "move":
			draw_circle(center + knob * 0.62,r * 0.35,color)
		else:
			var remaining := cooling.x if key == "Space" else (cooling.y if key == "L_Shift" else 0)
			var caption: String = "%.1fs" % (remaining / 10.0) if remaining else LABELS[key]
			draw_string(ThemeDB.fallback_font,center + Vector2(-r,6*unit),caption,
				HORIZONTAL_ALIGNMENT_CENTER,2*r,maxi(12,roundi(17*unit)),color)
