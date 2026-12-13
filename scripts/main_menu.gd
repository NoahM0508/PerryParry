extends Control

@onready var options_panel := preload("res://PerryParry/scripts/options_panel.gd").new()
@onready var build_panel := preload("res://PerryParry/scripts/build_panel.gd").new()

func _ready() -> void:
	add_child(options_panel)
	UpgradeManager.load_build()
	add_child(build_panel)
	$VBoxContainer/Build.pressed.connect(build_panel.open)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var idle := preload("res://PerryParry/assets/Perry/Perry_Idle.png")
	var frame := AtlasTexture.new()
	frame.atlas = idle
	frame.region = Rect2(0, 0, 128, idle.get_height())
	$TextureRect2.texture = frame
	_update_class()
	build_panel.visibility_changed.connect(_update_class)
	var blink := create_tween().set_loops()
	for i in range(4):
		blink.tween_callback(func(): frame.region = Rect2(i*128, 0, 128, idle.get_height()))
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

func _update_class() -> void:
	var index := UpgradeManager.build_index
	$TextureRect2.self_modulate = UpgradeManager.BUILD_TINTS[index]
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
