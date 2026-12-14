extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL: ", message)
		failures += 1

func stick(axis: JoyAxis, value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func press(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	var manager = root.get_node("UpgradeManager")
	manager.dungeon = {"seed":42, "dead":{}, "broken":{}, "seals":{}, "cache":false}
	var settings = root.get_node("SettingsManager")
	settings.reset_defaults()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	check(settings.bind("Space",key) == "", "keyboard rebind")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	check(settings.bind("Space",pad) == "", "pad rebind")
	var prefs := OS.get_temp_dir().path_join("perry-controller-%s.cfg" % OS.get_process_id())
	settings.save(prefs)
	settings.load_preferences(prefs)
	DirAccess.remove_absolute(prefs)
	check(key.is_action("Space") and pad.is_action("Space"), "independent bindings persist")
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	check(settings.bind("Space",pad) == "" and key.is_action("Space"), "switch back without losing key")
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	var player = current_scene.perry
	var weapon = player.weapon_holder.get_weapon()
	await physics_frame
	stick(JOY_AXIS_RIGHT_X,0.11)
	check(player.stick_aim == Vector2.ZERO, "ignore stick drift")
	stick(JOY_AXIS_RIGHT_X,-0.97)
	stick(JOY_AXIS_RIGHT_X,0.0)
	await process_frame
	check(player.stick_aim == Vector2.LEFT, "hold last stick aim")
	weapon._process(0.01)
	check(weapon.aim_direction.x < -0.95, "face left")
	var cursor: Vector2 = player.get_canvas_transform() * player.aim_point()
	check(weapon.reload_crosshair.visible and weapon.reload_crosshair.position.is_equal_approx(cursor), "stick crosshair")
	player.weapon_holder.fire()
	var shot = get_first_node_in_group("Projectiles")
	check(shot != null and shot.direction.x < -0.9, "firing uses stick")
	weapon.reload()
	weapon._process(0.01)
	check(weapon.reload_sprite.visible and weapon.reload_crosshair.position.is_equal_approx(cursor), "reload stays aligned")
	press(JOY_BUTTON_LEFT_SHOULDER)
	check(player.is_parrying and player.parry_aim_direction == Vector2.LEFT, "pad parry after keyboard remap")
	press(JOY_BUTTON_START)
	check(paused and not weapon.reload_crosshair.visible, "pause hides cursor")
	press(JOY_BUTTON_START)
	check(not paused, "resume via pad")
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(3,1)
	root.push_input(mouse)
	check(player.stick_aim == Vector2.ZERO, "mouse takes over")
	stick(JOY_AXIS_RIGHT_Y,0.9)
	player._on_pad_changed(0,false)
	check(player.stick_aim == Vector2.ZERO, "disconnect clears aim")
	var slot = player.weapon_inventory.equipped_slot
	press(JOY_BUTTON_Y)
	check(slot != player.weapon_inventory.equipped_slot, "one swap per press")
	stick(JOY_AXIS_LEFT_X,1.0)
	await physics_frame
	await physics_frame
	check(player.velocity.x > 0, "left stick movement")
	stick(JOY_AXIS_LEFT_X,0.0)
	print("Controller failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
