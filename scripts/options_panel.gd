extends CanvasLayer

const Style = preload("res://PerryParry/scripts/upgrade_skin.gd")
@onready var content := VBoxContainer.new()
var message: Label
var waiting := ""
var previous := {}
@onready var rollback := Timer.new()
var origin: Control
var bindings_tab := false
var binding_buttons := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	layer = 50
	var curtain := ColorRect.new()
	curtain.color = Color("100e1afc")
	add_child(curtain)
	Style.theme_for(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	curtain.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	Style.plate(frame,16)
	center.add_child(frame)
	frame.add_child(content)
	content.add_theme_constant_override("separation", 12)
	rollback.one_shot = true
	rollback.ignore_time_scale = true
	rollback.timeout.connect(_revert)
	add_child(rollback)
	hide()

func open() -> void:
	origin = get_viewport().gui_get_focus_owner()
	previous = SettingsManager.values.duplicate()
	show()
	_build()

func _clear() -> void:
	for node in content.get_children():
		content.remove_child(node)
		node.queue_free()

func _label(parent: Node, caption: String, tint := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_color_override("font_color", tint)
	l.add_theme_font_size_override("font_size", 18)
	parent.add_child(l)
	return l

func _button(parent: Node, caption: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(178,36)
	Style.action(b, primary)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _binding_label(action: String) -> String:
	var names := PackedStringArray()
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			names.append("LS")
		elif event is InputEventJoypadButton:
			var buttons := ["A","B","X","Y","Back","Guide","Start","LS click","RS click","LB","RB","D-up","D-down","D-left","D-right"]
			names.append(buttons[event.button_index] if event.button_index < buttons.size() else "Pad %d" % event.button_index)
		elif names.is_empty():
			names.append(event.as_text().replace(" - Physical","").replace(" (Physical)","").replace("Left Mouse Button","LMB"))
	return " / ".join(names) if not names.is_empty() else "Unbound"

func _build() -> void:
	_clear()
	var title := _label(content, "SETTINGS", Color("ffda86"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(tabs)
	var general := _button(tabs,"Audio & Display",_select_tab.bind(false),not bindings_tab)
	var controls := _button(tabs,"Controls",_select_tab.bind(true),bindings_tab)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 42)
	content.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	columns.add_child(left)
	left.visible = not bindings_tab
	_label(left, "AUDIO & WORLD", Color("91ecd3"))
	for key in ["Master","Music","SFX","Zoom","GUI","Shake","Lighting"]:
		var row := _row(left, {"Zoom":"Camera zoom","GUI":"HUD scale","Shake":"Screen shake"}.get(key, key))
		var slider := HSlider.new()
		Style.slider(slider)
		slider.custom_minimum_size = Vector2(164,28)
		slider.min_value = SettingsManager.bounded(key, -1)
		slider.max_value = SettingsManager.bounded(key, 9999)
		slider.step = 5
		slider.value = SettingsManager.values[key]
		row.add_child(slider)
		var readout := _label(row, "%d%%" % slider.value)
		readout.custom_minimum_size.x = 54
		slider.value_changed.connect(func(value):
			SettingsManager.values[key] = int(value)
			readout.text = "%d%%" % value
			SettingsManager.apply_live())
	_choices(left, "Effects", ["Steady light", "Dynamic light"])
	_label(left, "DISPLAY", Color("91ecd3"))
	if not OS.has_feature("web"):
		_choices(left, "Mode", ["Windowed", "Borderless", "Exclusive fullscreen"])
		_choices(left, "Size", SettingsManager.SIZES.map(func(s): return "%d x %d" % [s.x,s.y]))
		_choices(left, "VSync", ["Off","On"])
	_choices(left, "FPS", ["Unlimited","60","90","120","144","165","240"])
	var right := VBoxContainer.new()
	columns.add_child(right)
	right.visible = bindings_tab
	binding_buttons.clear()
	_label(right, "CONTROLS", Color("91ecd3"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for action in SettingsManager.ACTIONS:
		var item := VBoxContainer.new()
		grid.add_child(item)
		_label(item, SettingsManager.ACTIONS[action])
		var key_name := _binding_label(action)
		var b := _button(item, key_name, _listen.bind(action))
		binding_buttons[action] = b
		b.clip_text = true
		b.tooltip_text = key_name
		b.custom_minimum_size.y = 30
	message = _label(content, "Select a binding to change it" if bindings_tab else "", Color("ffdb89"))
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(footer)
	Style.action(_button(footer, "Reset defaults", _reset),false,true)
	_button(footer, "Apply & back", _apply, true)
	(controls if bindings_tab else general).grab_focus()

func _select_tab(bindings: bool) -> void:
	if bindings_tab != bindings:
		bindings_tab = bindings
		_build()

func _row(parent: Node, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_label(row, caption).custom_minimum_size.x = 146
	return row

func _choices(parent: Node, key: String, items: Array) -> void:
	var row := _row(parent, key)
	var menu := OptionButton.new()
	Style.action(menu, false)
	menu.get_popup().add_theme_stylebox_override("panel",Style.box(Style.PANEL,Color.WHITE))
	menu.get_popup().add_theme_font_override("font",Style.FONT)
	menu.add_theme_icon_override("arrow", preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/arrow_down.png"))
	for item in items:
		menu.add_item(item)
	menu.select(SettingsManager.values[key])
	menu.custom_minimum_size = Vector2(224,30)
	row.add_child(menu)
	menu.item_selected.connect(func(index):
		SettingsManager.values[key] = index
		if key == "Effects":
			SettingsManager.lighting_changed.emit())

func _listen(action: String) -> void:
	waiting = action
	binding_buttons[action].text = "Press a key..."
	Style.action(binding_buttons[action],true)
	message.text = "Binding " + SettingsManager.ACTIONS[action] + "   /   Esc cancels"

func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var cancel: bool = event is InputEventKey and event.keycode == KEY_ESCAPE
	if not waiting.is_empty():
		if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
			return
		get_viewport().set_input_as_handled()
		var conflict := "" if cancel else SettingsManager.bind(waiting, event)
		var edited := waiting
		waiting = ""
		_build()
		binding_buttons[edited].grab_focus()
		if not conflict.is_empty():
			message.text = "Already bound to " + conflict
	elif cancel or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if rollback.is_stopped():
			_apply()
		else:
			_revert()

func _reset() -> void:
	SettingsManager.reset_defaults()
	_build()

func _apply() -> void:
	SettingsManager.apply_live()
	for key in ["Mode","Size","VSync"]:
		if previous[key] != SettingsManager.values[key]:
			_clear()
			_label(content, "Keep display changes? Reverting in 12 seconds.")
			_button(content, "Keep", _close, true).grab_focus()
			_button(content, "Revert", _revert)
			rollback.start(12)
			SettingsManager.apply_display()
			return
	_close()

func _revert() -> void:
	rollback.stop()
	for key in ["Mode","Size","VSync"]:
		SettingsManager.values[key] = previous[key]
	SettingsManager.apply_display()
	_build()

func _close() -> void:
	rollback.stop()
	SettingsManager.save()
	hide()
	if is_instance_valid(origin):
		origin.grab_focus()
