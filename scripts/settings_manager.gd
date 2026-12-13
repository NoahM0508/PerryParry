extends Node

const PATH := "user://settings.cfg"
const SIZES := [Vector2i(960,540), Vector2i(1152,648), Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440)]
const MODES := [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
const FPS := [0, 60, 90, 120, 144, 165, 240]
const ACTIONS := {"Left":"Left", "Right":"Right", "Up":"Up", "Down":"Down", "Space":"Parry", "L_Shift":"Dash", "Left Click":"Shoot", "Reload":"Reload", "Swap_Weapon":"Swap", "Q":"Drop", "E":"Pick up", "map":"Map", "pause":"Pause", "ui_accept":"Confirm"}
const DEFAULTS := {"Master":100, "Music":100, "SFX":100, "Zoom":100, "GUI":120, "Shake":60, "Mode":0, "Size":1, "VSync":1, "FPS":0}
var values := DEFAULTS.duplicate()
var defaults := {}
var bindings := {}
var config := ConfigFile.new()

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	get_tree().node_added.connect(_route)
	# Godot includes Space in ui_accept. Keep the gameplay binding independent.
	for event in InputMap.action_get_events("ui_accept"):
		if event is InputEventKey and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE):
			InputMap.action_erase_event("ui_accept", event)
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", accept):
		InputMap.action_add_event("ui_accept", accept)
	for action in ACTIONS:
		defaults[action] = InputMap.action_get_events(action)
	load_preferences()

func load_preferences(path := PATH) -> void:
	reset_defaults()
	config.clear()
	if config.load(path) == OK:
		for key in DEFAULTS:
			var v = config.get_value("options", key, DEFAULTS[key])
			if typeof(v) == TYPE_INT:
				values[key] = bounded(key, v)
		for key in ACTIONS:
			var data = config.get_value("bindings", key, [])
			if data is Array and data.size() == 2 and typeof(data[1]) == TYPE_INT and data[1] > 0:
				if (data[0] == "mouse" and data[1] > MOUSE_BUTTON_XBUTTON2) or (data[0] == "pad" and data[1] > JOY_BUTTON_MAX) or data[1] > 0x1ffffff:
					continue
				var event: InputEvent
				match data[0]:
					"key":
						event = InputEventKey.new()
						event.physical_keycode = data[1]
					"mouse":
						event = InputEventMouseButton.new()
						event.button_index = data[1]
					"pad":
						event = InputEventJoypadButton.new()
						event.button_index = data[1] - 1
				if event:
					# Restore the complete saved mapping, including swapped keys.
					_set_binding(key, event, data)
		if path == PATH:
			apply_display()
	apply_live()

func bounded(key: String, value: int) -> int:
	match key:
		"Mode": return clampi(value, 0, MODES.size()-1)
		"Size": return clampi(value, 0, SIZES.size()-1)
		"FPS": return clampi(value, 0, FPS.size()-1)
		"VSync": return clampi(value, 0, 1)
		"Zoom": return clampi(value, 65, 150)
		"GUI": return clampi(value, 75, 130)
		"Shake": return clampi(value, 0, 150)
	return clampi(value, 0, 100)

func _route(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D:
		node.add_to_group("GameAudio")
		if node.bus == &"Master":
			node.bus = &"SFX"
	elif node is Camera2D:
		node.set_meta("base_zoom", node.zoom)
		_zoom(node)
	elif node is CanvasLayer and node.name == "HUD":
		_scale_hud(node)

func _zoom(camera: Camera2D) -> void:
	camera.zoom = camera.get_meta("base_zoom", camera.zoom) * (values.Zoom / 100.0)

func _scale_hud(hud: CanvasLayer) -> void:
	var factor: float = values.GUI / 100.0
	hud.scale = Vector2.ONE * factor
	var control := hud.get_node_or_null("Control") as Control
	if control:
		control.anchor_right = 1.0 / factor
		control.anchor_bottom = 1.0 / factor

func apply_live() -> void:
	for name_key in ["Master","SFX","Music"]:
		var index := AudioServer.get_bus_index(name_key)
		AudioServer.set_bus_mute(index, values[name_key] == 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, values[name_key] / 100.0)))
	Engine.max_fps = FPS[values.FPS]
	var camera := get_viewport().get_camera_2d()
	if camera:
		_zoom(camera)
	for hud in get_tree().get_nodes_in_group("HUD"):
		_scale_hud(hud)

func apply_display() -> void:
	if DisplayServer.get_name() == "headless" or get_window().is_embedded():
		return
	var window := get_window()
	window.mode = MODES[values.Mode]
	if values.Mode == 0:
		var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
		window.size = SIZES[values.Size].min(usable.size)
		window.position = usable.position + (usable.size-window.size)/2
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.VSync else DisplayServer.VSYNC_DISABLED)

func bind(action: String, event: InputEvent) -> String:
	for key in ACTIONS:
		if key != action and InputMap.event_is_action(event, key):
			return ACTIONS[key]
	var data: Array
	if event is InputEventKey:
		data = ["key", event.physical_keycode]
	elif event is InputEventMouseButton:
		data = ["mouse", event.button_index]
	elif event is InputEventJoypadButton:
		data = ["pad", event.button_index + 1]
	else:
		return "Unsupported"
	_set_binding(action, event, data)
	return ""

func _set_binding(action: String, event: InputEvent, data: Array) -> void:
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	bindings[action] = data

func reset_defaults() -> void:
	values = DEFAULTS.duplicate()
	bindings.clear()
	for action in ACTIONS:
		InputMap.action_erase_events(action)
		for event in defaults[action]:
			InputMap.action_add_event(action, event)
	apply_live()

func save(path := PATH) -> void:
	for key in values:
		config.set_value("options", key, values[key])
	for key in ACTIONS:
		config.set_value("bindings", key, bindings.get(key, []))
	if config.save(path) != OK:
		push_warning("Could not save settings")
