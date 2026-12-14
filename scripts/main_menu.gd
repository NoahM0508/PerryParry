extends Control

@onready var options_panel := preload("res://PerryParry/scripts/options_panel.gd").new()
@onready var build_panel := preload("res://PerryParry/scripts/build_panel.gd").new()
@onready var records_panel := preload("res://PerryParry/scripts/records_panel.gd").new()

func _ready() -> void:
	$VBoxContainer/QuitButton.visible = not OS.has_feature("web")
	add_child(options_panel)
	UpgradeManager.load_build()
	add_child(build_panel)
	add_child(records_panel)
	var records := Button.new()
	records.name = "Records"
	records.text = "Records"
	$VBoxContainer.add_child(records)
	$VBoxContainer.move_child(records, 2)
	records.pressed.connect(records_panel.open)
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
			button.custom_minimum_size.y = 48
			preload("res://PerryParry/scripts/upgrade_skin.gd").action(button, button == $VBoxContainer/StartButton)
	$VBoxContainer/StartButton.grab_focus()
	if UpgradeManager != null and UpgradeManager.best_survival_time > 0.0:
		var best_lbl = Label.new()
		var mins: int = int(UpgradeManager.best_survival_time / 60.0)
		var secs: float = fmod(UpgradeManager.best_survival_time, 60.0)
		best_lbl.text = "BEST SURVIVAL TIME: %02d:%04.1f" % [mins, secs]
		best_lbl.add_theme_color_override("font_color", Color(0.2, 0.8, 1.0))
		best_lbl.add_theme_font_size_override("font_size", 20)
		best_lbl.position = Vector2(20, 20)
		add_child(best_lbl)

func _idle_frame(frame: int) -> void:
	$TextureRect2.texture = preload("res://PerryParry/scripts/descent_frames.gd").hero(UpgradeManager.build_index).get_frame_texture("Idle",frame)

func _update_class() -> void:
	var index := UpgradeManager.build_index
	_idle_frame(0)
	$TextureRect2.self_modulate = UpgradeManager.player_tint()
	$VBoxContainer/StartButton.text = "Play as " + UpgradeManager.BUILDS[index]

# Connected from StartButton
func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")

# Connected from OptionsButton
func _on_options_button_pressed() -> void:
	options_panel.open()

# Connected from QuitButton
func _on_quit_button_pressed() -> void:
	MusicManager.request_quit()
