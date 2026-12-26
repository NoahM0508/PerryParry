extends Control
## Screen-space overlay. A finger keeps its initial role until it lifts.
const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const ICONS := {
	"Space": preload("res://PerryParry/assets/Icons/ParryIcon.png"),
	"L_Shift": preload("res://PerryParry/assets/Icons/Speed.png"),
}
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
var stick_origin := Vector2.ZERO
var knob := Vector2.ZERO
var focused := true
var cooling := Vector2i.ZERO
# Reuse the HUD frames across redraws while the stick moves.
var slot := Style.box(Style.SLOT, Color("ffffffdf"))
var ready_slot := Style.box(Style.SELECTED, Color.WHITE)
var pressed_slot := Style.box(Style.SELECTED, Color("8cffed"))
var orientation_hint := Label.new()
var hint_timer := Timer.new()

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	orientation_hint.add_theme_font_override("font", Style.FONT)
	orientation_hint.add_theme_color_override("font_color", Style.GOLD)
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
	var right := size
	centers = {"Space":right - Vector2(105,112)*unit, "L_Shift":right - Vector2(219,95)*unit,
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
	knob = (point - stick_origin).limit_length(radius("move"))
	# Beyond full travel, slide the base along with the thumb.
	stick_origin = point - knob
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
		if fingers.get(id,"") == "move": move_pad(stick_origin)
		fingers.erase(id)
		queue_redraw()
		return
	var action := "manual"
	if point.x < size.x * 0.5 and point.y > size.y * 0.35 and not fingers.values().has("move"):
		action = "move"
	for key in centers:
		if point.distance_to(centers[key]) <= radius(key):
			action = key
			break
	if fingers.has(id) or fingers.values().has(action): return
	fingers[id] = action
	queue_redraw()
	match action:
		"move":
			stick_origin = point
			move_pad(point)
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

# Inscribe the square HUD slots in the existing circular touch targets.
func slot_rect(key: String) -> Rect2:
	var side := floorf(radius(key) * sqrt(2.0))
	return Rect2(centers[key] - Vector2.ONE * side * 0.5, Vector2.ONE * side)

func caption_size(key: String) -> int:
	return roundi((20 if ICONS.has(key) else 18) * unit)

func _draw() -> void:
	if not active: return
	var held := fingers.values()
	for key in centers:
		var rect := slot_rect(key)
		# Keep the icon legible over flashes even where the slot is transparent.
		draw_rect(rect.grow(-3), Color("100f1db0"))
		_draw_action(key, rect, held.has(key))
	if held.has("move"):
		_draw_stick()

func _draw_stick() -> void:
	var half := Vector2.ONE * floorf(radius("move") / sqrt(2.0))
	var rect := Rect2(stick_origin - half, half * 2)
	draw_rect(rect.grow(-3), Color("100f1db0"))
	draw_style_box(slot, rect)
	var center := rect.get_center()
	var side := rect.size.x
	for i in 4:
		draw_set_transform(center, i * PI / 2)
		draw_texture_rect(Style.UP, Rect2(-side * 0.09, -side * 0.43, side * 0.18, side * 0.18), false, Style.CYAN)
	draw_set_transform(Vector2.ZERO)
	var thumb := center + knob * 0.5
	var size := Vector2.ONE * roundf(side * 0.38)
	draw_style_box(pressed_slot, Rect2(thumb - size * 0.5, size))

func _draw_action(key: String, rect: Rect2, pressed: bool) -> void:
	var remaining := cooling.x if key == "Space" else (cooling.y if key == "L_Shift" else 0)
	var primary := ICONS.has(key)
	var frame := ready_slot if primary and remaining == 0 else slot
	draw_style_box(pressed_slot if pressed else frame, rect)
	var center := rect.get_center()
	if pressed: center.y += roundf(2 * unit)
	if primary:
		var side := roundf(rect.size.x * 0.51)
		var icon_rect := Rect2(center - Vector2(side * 0.5, rect.size.y * 0.39), Vector2.ONE * side)
		draw_texture_rect(ICONS[key], icon_rect, false, Color("716b86") if remaining else Color.WHITE)
		center.y += rect.size.y * 0.26
	var caption: String = "%.1fs" % (remaining / 10.0) if remaining else LABELS[key]
	var color := Style.GOLD if primary else Color.WHITE
	if pressed or remaining: color = Style.CYAN
	var font_size := caption_size(key)
	var width := rect.size.x - 6 * unit
	var baseline := (Style.FONT.get_ascent(font_size) - Style.FONT.get_descent(font_size)) * 0.5
	var pos := (center + Vector2(-width * 0.5, baseline)).round()
	draw_string_outline(Style.FONT, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, width,
		font_size, roundi(4 * unit), Color("100f1d"))
	draw_string(Style.FONT, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
