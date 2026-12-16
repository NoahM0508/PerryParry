extends Control

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")

@onready var options_panel := preload("res://PerryParry/scripts/options_panel.gd").new()
@onready var build_panel := preload("res://PerryParry/scripts/build_panel.gd").new()
@onready var records_panel := preload("res://PerryParry/scripts/records_panel.gd").new()

func _ready() -> void:
	$VBoxContainer/QuitButton.visible = not OS.has_feature("web")
	add_child(options_panel)
	var saves = UpgradeManager.saves
	if not saves.dir.is_empty():
		UpgradeManager.load_build(saves.dir.path_join("build.cfg"))
	var checkpoint: Dictionary = saves.read_checkpoint()
	var resume := Button.new()
	resume.name = "Continue"
	resume.disabled = checkpoint.is_empty()
	resume.text = "Continue"
	if not checkpoint.is_empty():
		resume.text = "Continue   %s   D%d   %s" % [checkpoint.current.hero,checkpoint.depth,UpgradeManager.records.clock(checkpoint.dungeon_time)]
		if checkpoint.rules.mode == "Modified": resume.text += "  MOD"
		resume.tooltip_text = "Resume " + checkpoint.rules.mode + " run"
	elif saves.exists():
		resume.text = "Continue unavailable"
		resume.tooltip_text = saves.error
	$VBoxContainer.add_child(resume)
	$VBoxContainer.move_child(resume,0)
	resume.pressed.connect(func():
		if not saves.continue_run():
			resume.disabled = true
			resume.text = "Continue unavailable"
			resume.tooltip_text = saves.error)
	var backups := preload("res://PerryParry/scripts/backup_panel.gd").new()
	add_child(backups)
	var backup_button := Button.new()
	backup_button.text = "Save backups"
	backup_button.pressed.connect(backups.open)
	$VBoxContainer.add_child(backup_button)
	$VBoxContainer.move_child(backup_button,3)
	var challenges := preload("res://PerryParry/scripts/challenge_menu.gd").new()
	challenges.name = "Challenges"
	add_child(challenges)
	add_child(build_panel)
	add_child(records_panel)
	var records := Button.new()
	records.name = "Records"
	records.text = "Records"
	$VBoxContainer.add_child(records)
	$VBoxContainer.move_child(records, 2)
	records.pressed.connect(records_panel.open)
	var practice := Button.new()
	practice.name = "Practice"
	practice.text = "Practice"
	$VBoxContainer.add_child(practice)
	$VBoxContainer.move_child(practice, 2)
	practice.pressed.connect(func():
		UpgradeManager.reset_run_state()
		get_tree().change_scene_to_file("res://PerryParry/scenes/practice.tscn"))
	$VBoxContainer/Build.pressed.connect(build_panel.open)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_update_class()
	build_panel.visibility_changed.connect(_update_class)
	var blink := create_tween().set_loops()
	for i in range(4):
		blink.tween_callback(_idle_frame.bind(i))
		blink.tween_interval(0.18)
	for button in $VBoxContainer.get_children():
		if button is Button:
			button.custom_minimum_size.y = 36
			Style.action(button, button == ($VBoxContainer/StartButton if resume.disabled else resume))
	if not resume.disabled: resume.add_theme_font_size_override("font_size",16)
	var stack := $VBoxContainer as VBoxContainer
	stack.add_theme_constant_override("separation", 8 if OS.has_feature("web") else 4)
	stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	stack.grow_vertical = Control.GROW_DIRECTION_END
	stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stack.custom_minimum_size.x = 340
	stack.reset_size()
	var arrange := func():
		var area := get_viewport_rect().size
		stack.position = Vector2((area.x - stack.size.x) * 0.5, $Label.get_rect().end.y + 24).round()
		challenges.arrange(area)
	get_viewport().size_changed.connect(arrange)
	arrange.call()
	for button in stack.get_children():
		if button is Button:
			button.focus_neighbor_left = button.get_path_to(challenges.daily)
			button.focus_neighbor_right = button.get_path_to(challenges.modified)
	($VBoxContainer/StartButton if resume.disabled else resume).grab_focus()
	_footer()
	if UpgradeManager.best_survival_time > 0.0:
		var best_lbl = Label.new()
		var mins: int = int(UpgradeManager.best_survival_time / 60.0)
		var secs: float = fmod(UpgradeManager.best_survival_time, 60.0)
		best_lbl.text = "  OVERTIME PB   /   %02d:%04.1f  " % [mins, secs]
		best_lbl.add_theme_color_override("font_color", Color(0.2, 0.8, 1.0))
		best_lbl.add_theme_font_override("font",Style.FONT)
		best_lbl.add_theme_font_size_override("font_size", 17)
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel",Style.box(preload(Style.STONE + "nameplate.png"),Color("ffffffcc")))
		plate.position = Vector2(16,16)
		add_child(plate)
		plate.add_child(best_lbl)

func _footer() -> void:
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)
	Style.theme_for(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 22
	footer.offset_right = -22
	footer.offset_top = -43
	footer.offset_bottom = -11
	footer.add_theme_constant_override("separation",12)
	var credits := Button.new()
	credits.text = "Credits"
	credits.custom_minimum_size.x = 102
	Style.action(credits,false)
	footer.add_child(credits)
	credits.pressed.connect(_credits.bind(credits))
	var version := Label.new()
	version.text = Style.VERSION
	version.modulate = Color("c6bed8")
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(version)
	var hint := Label.new()
	hint.add_theme_font_size_override("font_size",16)
	hint.modulate = Style.CYAN
	footer.add_child(hint)
	_update_hint(hint)
	Input.joy_connection_changed.connect(_update_hint.bind(hint).unbind(2))
	SettingsManager.bindings_changed.connect(_update_hint.bind(hint))

func _update_hint(hint: Label) -> void:
	var pad := not Input.get_connected_joypads().is_empty()
	var accept := "A" if pad else "Enter"
	for event in InputMap.action_get_events("ui_accept"):
		if pad and event is InputEventJoypadButton:
			var index: int = event.button_index
			accept = ["A","B","X","Y"][index] if index >= 0 and index < 4 else "Pad %d" % index
			break
		if not pad and (event is InputEventKey or event is InputEventMouseButton):
			accept = event.as_text().replace(" (Physical)","")
			break
	hint.text = ("D-pad" if pad else "Arrows") + "   Move     " + accept + "   Select"

func _credits(origin: Button) -> void:
	var credits := AcceptDialog.new()
	add_child(credits)
	credits.title = "Credits"
	credits.dialog_text = "PERRY PARRY    /    " + Style.VERSION + "\n\nDungeon artwork    /    Kao\nInterface    /    TinyPixelUI and SimplePixelArtUIpack\nType    /    BoldPixels\nEngine    /    Godot"
	credits.ok_button_text = "Back"
	Style.dialog(credits)
	credits.visibility_changed.connect(func():
		if not credits.visible:
			origin.grab_focus()
			credits.queue_free())
	credits.popup_centered()

func _idle_frame(frame: int) -> void:
	$TextureRect2.texture = preload("res://PerryParry/scripts/descent_frames.gd").hero(UpgradeManager.build_index).get_frame_texture("Idle",frame)

func _update_class() -> void:
	var index := UpgradeManager.build_index
	_idle_frame(0)
	$TextureRect2.self_modulate = UpgradeManager.player_tint()
	$VBoxContainer/StartButton.text = "New Run  /  " + UpgradeManager.BUILDS[index]

# Connected from StartButton
func _on_start_button_pressed() -> void:
	UpgradeManager.saves.confirm_new(self, _start_run)

func _start_run() -> void:
	UpgradeManager.reset_run_state()
	get_tree().change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")

# Connected from OptionsButton
func _on_options_button_pressed() -> void:
	options_panel.open()

# Connected from QuitButton
func _on_quit_button_pressed() -> void:
	MusicManager.request_quit()
