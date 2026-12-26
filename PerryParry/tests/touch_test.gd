extends "res://PerryParry/tests/combat_upgrade_test.gd"

func finger(id: int, point: Vector2, pressed := true, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = root.get_final_transform() * point
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func slide(id: int, point: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = id
	drag.position = root.get_final_transform() * point
	Input.parse_input_event(drag)
	Input.flush_buffered_events()

func tap_pad(key: String) -> void:
	await tap_point(player.touch.centers[key])

func tap_point(point: Vector2) -> void:
	finger(6,point)
	finger(6,point,false)
	await physics_frame
	await physics_frame
	await process_frame

func _run() -> void:
	manager = root.get_node("UpgradeManager")
	root.content_scale_size = Vector2i(1152,648)
	root.size = Vector2i(1152,648)
	manager.reset_run_state()
	var settings = root.get_node("SettingsManager")
	settings.touch_detected = false
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(450,300)
	var pad = player.touch
	await physics_frame
	await physics_frame
	check(not pad.active, "Desktop starts without assistance")
	var center: Vector2 = pad.size * Vector2(0.2,0.64)
	finger(0,center)
	check(pad.active and pad.visible and pad.direction == Vector2.ZERO, "Automatic first touch and deadzone")
	var travel: float = pad.radius("move")
	slide(0, center + Vector2.LEFT * travel * 0.9)
	check(pad.stick_origin.is_equal_approx(center), "Base stays anchored within stick travel")
	var pull := center + Vector2.LEFT * travel * 1.4
	for i in 12: slide(0, pull)
	check(is_equal_approx(center.x - pad.stick_origin.x, travel * 0.1)
		and is_equal_approx(pad.knob.length(), travel), "Overpull gives slightly without creeping")
	slide(0, center + Vector2.DOWN * travel * 2.5)
	check(is_equal_approx(pad.stick_origin.distance_to(center), travel * 0.2),
		"Base drift never exceeds one fifth of the stick radius")
	slide(0, center)
	check(pad.stick_origin.is_equal_approx(center) and pad.direction.is_zero_approx(),
		"Returning to touchdown restores neutral")
	slide(0, center + Vector2.RIGHT * travel * 3)
	slide(0, center + Vector2.LEFT * travel * 0.5)
	check(pad.direction == Vector2.LEFT and pad.stick_origin.is_equal_approx(center),
		"Quick reversal uses the original center")
	var near := enemy_at(player.position + Vector2(90,0))
	var far := enemy_at(player.position + Vector2(0,-155))
	var weapon = player.weapon_holder.get_weapon()
	var ammo: int = weapon.current_ammo
	await physics_frame
	await physics_frame
	check(player.velocity.x < 0 and pad.firing, "Move left while auto-firing")
	check(player.aim_point().is_equal_approx(near.get_node("CollisionShape2D").global_position), "Nearest target center")
	check(weapon.current_ammo < ammo, "Uses equipped weapon ammo")
	finger(1,pad.centers.Space)
	check(player.is_parrying and player.parry_aim_direction == Vector2.LEFT, "Parry opposite weapon")
	finger(2,pad.centers.L_Shift)
	await physics_frame
	await physics_frame
	check(not player.is_dashing and pad.direction == Vector2.LEFT, "No dash cancel or stick theft")
	finger(1,Vector2.ZERO,false)
	finger(2,Vector2.ZERO,false)
	finger(0,Vector2.ZERO,false,true)
	check(pad.direction == Vector2.ZERO, "Cancel releases movement")
	await physics_frame
	await physics_frame
	var nearest_direction := player.global_position.direction_to(near.get_node("CollisionShape2D").global_position)
	check(player.is_parrying and player.parry_aim_direction.is_equal_approx(nearest_direction),
		"Releasing movement during parry turns toward the nearest enemy")
	check(player.is_in_parry_cone(player.position + Vector2.RIGHT * 40)
		and not player.is_in_parry_cone(player.position + Vector2.LEFT * 40),
		"Stationary guard catches in front and leaves the rear exposed")
	var wall := wall_at(player.position + Vector2(40,0),Vector2(8,80))
	await physics_frame
	await physics_frame
	check(player.aim_point().is_equal_approx(far.get_node("CollisionShape2D").global_position), "Skip nearer target behind wall")
	check(player.parry_aim_direction.y < -0.95, "Parry skips the enemy behind cover")
	for i in 60: await physics_frame
	check(not player.is_parrying, "Standing still never initiates a parry")
	player.weapon_inventory.swap()
	finger(3,pad.size / 2)
	finger(1,pad.centers.Space)
	check(not player.weapon_holder.get_weapon() and player.is_parrying and player.parry_aim_direction.y < -0.95,
		"Stationary tap aims immediately while unarmed despite manual aim")
	finger(1,Vector2.ZERO,false)
	finger(3,Vector2.ZERO,false)
	finger(0,center + Vector2.RIGHT * 90)
	check(pad.stick_origin == center + Vector2.RIGHT * 90 and pad.direction.is_zero_approx(),
		"A new press starts neutral at the thumb")
	slide(0,center)
	await physics_frame
	await physics_frame
	check(player.is_parrying and player.parry_aim_direction.x < -0.99,
		"Moving again restores stick control during the same parry")
	finger(0,Vector2.ZERO,false)
	player.weapon_inventory.swap()
	far.queue_free()
	for i in 20: await physics_frame
	check(not pad.firing and not player.is_dashing, "No stale dash or firing into cover")
	check(player.last_direction == Vector2.LEFT, "Idle remembers movement")
	for i in 40: await physics_frame
	player.stick_aim = Vector2.RIGHT
	await tap_pad("Space")
	check(player.is_parrying and player.parry_aim_direction == Vector2.LEFT, "No visible enemy retains last movement")
	for i in 20: await physics_frame
	finger(0,pad.centers.L_Shift)
	await physics_frame
	await physics_frame
	check(player.is_dashing and player.velocity.x < 0, "Idle dash follows last movement")
	finger(3,center + Vector2.DOWN * 60)
	paused = true
	check(not pad.visible and pad.fingers.is_empty() and pad.direction == Vector2.ZERO, "Pause clears touches")
	paused = false
	await physics_frame
	check(pad.visible and pad.direction == Vector2.ZERO, "Resume neutral")
	finger(4,pad.size / 2)
	await physics_frame
	await physics_frame
	check(pad.firing and (player.get_canvas_transform()*pad.target).distance_to(pad.size/2) < 10, "Hold world to shoot breakables")
	finger(4,pad.size / 2,false)
	var key_event := InputEventKey.new()
	key_event.keycode = KEY_F6
	key_event.pressed = true
	Input.parse_input_event(key_event)
	Input.flush_buffered_events()
	check(not pad.active and not pad.visible,"Physical keyboard reclaims automatic input")
	key_event = key_event.duplicate()
	key_event.pressed = false
	Input.parse_input_event(key_event)
	Input.flush_buffered_events()
	settings.values.Touch = 2
	await physics_frame
	await physics_frame
	finger(5,center)
	check(not pad.active and not pad.visible and pad.fingers.is_empty(), "Explicit Off")
	settings.values.Touch = 1
	settings.touch_detected = false
	await physics_frame
	await physics_frame
	check(pad.visible, "Explicit On")
	finger(2,center + Vector2.LEFT*60)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not pad.visible and pad.fingers.is_empty(),"Focus loss clears held touch")
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(pad.visible and pad.direction == Vector2.ZERO,"Focus regained neutral")
	near.queue_free()
	wall.queue_free()
	manager.start_mode("Standard",[],42)
	await scene_changed
	await process_frame
	player = current_scene.perry
	pad = player.touch
	# MOB-001. Both fingers lift before the physics tick consumes the dash.
	for axis in [Vector2.LEFT, Vector2.RIGHT]:
		var origin := player.position
		var point: Vector2 = center + axis * pad.radius("move") * 0.8
		finger(0,center)
		slide(0,point)
		finger(1,pad.centers.L_Shift)
		finger(1,pad.centers.L_Shift,false)
		finger(0,point,false)
		await physics_frame
		await physics_frame
		check(player.is_dashing and (player.position-origin).dot(axis) > 0,
			"Dash follows a quick flick %s" % axis)
		for i in 72: await physics_frame
	var hud = get_first_node_in_group("HUD")
	for resolution in [Vector2i(844,390), Vector2i(960,540), Vector2i(1920,1080), Vector2i(2340,1080)]:
		root.size = resolution
		await process_frame
		await process_frame
		var fits := true
		var frames_fit := true
		var labels_fit := true
		for key in pad.centers:
			var r: float = pad.radius(key)
			var frame: Rect2 = pad.slot_rect(key)
			if frame.get_center().distance_to(pad.centers[key]) + frame.size.length() / 2 > r:
				frames_fit = false
			var captions := [pad.LABELS[key]]
			if pad.ICONS.has(key): captions.append("1.0s")
			for caption in captions:
				var text_size: Vector2 = pad.Style.FONT.get_string_size(caption,
					HORIZONTAL_ALIGNMENT_LEFT, -1, pad.caption_size(key))
				if text_size.x > frame.size.x - 6 * pad.unit: labels_fit = false
			if not pad.get_rect().grow(-r).has_point(pad.centers[key]): fits = false
			for other in pad.centers:
				if key != other and pad.centers[key].distance_to(pad.centers[other]) < r + pad.radius(other):
					fits = false
		check(frames_fit,"Stone frames stay inside touch circles %s" % resolution)
		check(labels_fit,"Pixel captions and timers fit slots %s" % resolution)
		check(fits,"Controls in bounds without overlap %s" % resolution)
		for scale in [75,120,130]:
			settings.values.GUI = scale
			settings.apply_live()
			await process_frame
			await process_frame
			var clear := true
			for panel in [hud.ammo_panel,hud.inventory_panel,hud.vitals,hud.boss_box,hud.wave_label,hud.banner_label,current_scene.map_panel]:
				var bounds: Rect2 = panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,panel.size)
				for key in pad.centers:
					var closest: Vector2 = pad.centers[key].clamp(bounds.position,bounds.end)
					if closest.distance_to(pad.centers[key]) < pad.radius(key):
						print("Overlap ",panel.name," ",bounds," ",key)
						clear = false
			check(clear,"HUD clear at %s / %d%%" % [resolution,scale])
	check(not pad.centers.has("Q") and not pad.centers.has("Swap_Weapon") and pad.interaction == null,
		"No dedicated weapon buttons or idle Use prompt")
	var xp = hud.xp_panel
	var compact_height: float = xp.size.y
	check(xp.summary.visible, "Mobile XP starts compact")
	await tap_point(pad.Gesture.screen_rect(xp).get_center())
	await process_frame
	check(not xp.summary.visible and xp.size.y > compact_height, "Tap expands both XP bars")
	await tap_point(pad.Gesture.screen_rect(xp).get_center())
	await process_frame
	check(xp.summary.visible and xp.size.y == compact_height, "Tap collapses XP")
	var inv = player.weapon_inventory
	var starter = player.weapon_holder.get_weapon()
	var first: Vector2 = pad.Gesture.screen_rect(hud.inventory_panel.slot1).get_center()
	var second: Vector2 = pad.Gesture.screen_rect(hud.inventory_panel.slot2).get_center()
	await tap_point(second)
	check(inv.equipped_slot == 0, "Empty slot tap never unequips")
	starter.current_ammo = 2
	await tap_pad("Reload")
	check(starter.is_reloading,"Touch reload")
	var spare = inv.slots[0].duplicate()
	inv.equip_weapon(spare,1)
	finger(0,center)
	slide(0,center + Vector2.RIGHT * 60)
	await tap_point(second)
	check(inv.equipped_slot == 1 and pad.direction == Vector2.RIGHT, "Tap equips while moving")
	finger(0,center,false)
	var held = player.weapon_holder.get_weapon()
	finger(6,first)
	slide(6,second)
	slide(6,first)
	await create_timer(0.8).timeout
	finger(6,first,false)
	check(inv.slots[0] != null and inv.equipped_slot == 1, "Sliding off cancels both drop and swap")
	finger(6,second)
	finger(6,second,false,true)
	await create_timer(0.8).timeout
	check(inv.slots[1] == spare, "Canceled hold leaves weapon alone")
	finger(6,second)
	await create_timer(0.15).timeout
	paused = true
	await process_frame
	paused = false
	await create_timer(0.8).timeout
	finger(6,second,false)
	check(inv.slots[1] == spare and pad.gesture == null, "Pause cancels a pending drop")
	finger(6,first)
	await create_timer(0.8).timeout
	check(inv.slots[0] == null and player.weapon_holder.get_weapon() == held,
		"Hold drops a stowed weapon without changing the equipped one")
	finger(6,first,false)
	var floor_items = get_nodes_in_group("FloorWeapons").filter(func(item): return item.is_player_near)
	check(floor_items.size() == 1 and floor_items[0].runtime_state.ammo == 2, "Stowed ammo survives drop")
	held.current_ammo = 3
	finger(6,second)
	await create_timer(0.8).timeout
	finger(6,second,false)
	check(not player.weapon_holder.get_weapon(), "Hold drops the active weapon")
	var active_drop
	for item in get_nodes_in_group("FloorWeapons"):
		if item.is_player_near and item.stats == spare: active_drop = item
	check(is_instance_valid(active_drop), "Dropped weapon is within pickup range")
	if active_drop:
		var point: Vector2 = active_drop.weapon_sprite.get_global_transform_with_canvas().origin
		finger(6,point)
		finger(6,point,false,true)
		check(inv.slots[1] == null, "Cancel doesn't collect an item")
		await tap_point(point)
		check(inv.slots.count(null) == 1, "One tap picks exactly one stacked drop")
		for item in get_nodes_in_group("FloorWeapons"):
			if item.is_player_near:
				await tap_point(item.weapon_sprite.get_global_transform_with_canvas().origin)
		check(not inv.slots.has(null), "Second tap collects remaining weapon")
		var spare_slot: int = inv.slots.find(spare)
		await tap_point(second if spare_slot == 1 else first)
		check(player.weapon_holder.get_weapon().current_ammo == 3, "Pickup preserves active ammo")
	var extra = player.floor_weapon_scene.instantiate()
	extra.stats = spare
	extra.position = player.position
	current_scene.add_child(extra)
	await create_timer(0.15).timeout
	var extra_point: Vector2 = extra.weapon_sprite.get_global_transform_with_canvas().origin
	var original_slots = inv.slots.duplicate()
	await tap_point(extra_point)
	check(is_instance_valid(extra) and inv.slots == original_slots, "Full inventory keeps the drop and both slots")
	extra.queue_free()
	var shop = load("res://PerryParry/scripts/dungeon_site.gd").new()
	shop.kind = "merchant"
	shop.guarded = false
	shop.position = player.position
	current_scene.add_child(shop)
	player.drop_active_weapon()
	await create_timer(0.25).timeout
	check(pad.interaction == shop and "[USE]" in shop.prompt.text, "Use appears by a merchant")
	finger(7,pad.centers.E)
	finger(7,pad.centers.E,false)
	await process_frame
	check(paused and is_instance_valid(shop.dialog) and not player.weapon_holder.get_weapon(),
		"Use opens the merchant without taking a nearby drop")
	shop.close_menu()
	shop.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	check(not is_instance_valid(pad.interaction), "Use disappears beyond interaction range")
	var door = load("res://PerryParry/scripts/arena_door.gd").new()
	door.is_exit_door = true
	door.position = player.position
	door.overtime_ready = true
	current_scene.add_child(door)
	await create_timer(0.25).timeout
	check(pad.interaction == door and "[USE]" in door.label.text, "Overtime door exposes Use in range")
	door.position += Vector2.RIGHT * 128
	await create_timer(0.25).timeout
	check(pad.interaction == null, "Overtime door hides Use out of range")
	door.queue_free()
	settings.values.Touch = 2
	await physics_frame
	await physics_frame
	check(not xp.summary.visible and hud.inventory_panel.get_global_transform_with_canvas().origin.x < 30,
		"Desktop restores expanded XP and bottom-left weapons")
	settings.values.Touch = 1
	await physics_frame
	await physics_frame
	check(xp.summary.visible, "Touch mode remembers compact XP")
	root.size = Vector2i(390,844)
	await process_frame
	await process_frame
	var hint: Label = pad.orientation_hint
	check(hint.is_visible_in_tree() and hint.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Nonblocking portrait recommendation")
	check(pad.get_rect().encloses(hint.get_rect()) and hint.get_rect().end.y < pad.size.y - 270 * pad.unit,
		"Portrait hint fits above joystick")
	await create_timer(4.2).timeout
	check(not hint.visible and pad.visible,"Portrait recommendation expires without hiding controls")
	root.size = Vector2i(844,390)
	await process_frame
	await process_frame
	root.size = Vector2i(390,844)
	await process_frame
	await process_frame
	check(hint.visible,"Hint returns on portrait rotation")
	root.size = Vector2i(844,390)
	await process_frame
	await process_frame
	check(not hint.visible and pad.visible,"Rotate to landscape clears recommendation")
	var was_visible: bool = current_scene.map_panel.visible
	finger(0,pad.centers.map)
	finger(0,pad.centers.map,false)
	await process_frame
	check(current_scene.map_panel.visible != was_visible,"Touch map action")
	finger(0,pad.centers.pause)
	await process_frame
	check(paused and not pad.visible, "Touch pause opens menu")
	paused = false
	await process_frame
	print("Touch: %d failures, %d checks" % [failures, checks])
	quit(1 if failures else 0)
