extends CanvasLayer
class_name GameOverScreen

const Style = preload("res://PerryParry/scripts/upgrade_skin.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	get_tree().paused = true
	var player = get_tree().get_first_node_in_group("Player")
	var veil := ColorRect.new()
	veil.color = Color("0e0a18ed")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	var icon := TextureRect.new()
	icon.texture = preload("res://PerryParry/scripts/descent_frames.gd").hero(UpgradeManager.build_index).get_frame_texture("Die",7)
	icon.self_modulate = UpgradeManager.player_tint()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(160,80)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(icon)
	var records = UpgradeManager.records
	records.finish(UpgradeManager, player, true)
	var run: Dictionary = records.last
	var cleared: bool = run.get("wins", 0) > 0
	_line(column, "OVERTIME ENDED" if cleared else "GAME OVER", 46, Color("ff9081"))
	var panel := PanelContainer.new()
	var frame_style := Style.box(Style.PANEL, Color.WHITE)
	frame_style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", frame_style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	column.add_child(panel)
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 8)
	panel.add_child(summary)
	if not run.is_empty():
		_line(summary, "%s   /   Level %d   /   Parry %d   /   Tier %d" % [run.hero, run.level, run.parry_level, run.tier], 23, Color("ffe09a"))
		_line(summary, "Seed %s   /   Depth %d   /   %d of 6 seals   /   %s" % [run.seed, run.depth, run.seals, "Demon slain" if cleared else "Descent ended"], 17, Color("c5bcd9"))
		preload("res://PerryParry/scripts/records_panel.gd").run_grid(summary, run)
		if run.practice:
			_line(summary, "PRACTICE   /   Records unchanged", 18, Color("ffcc83"))
		elif records.save_error:
			_line(summary, "Could not save records", 18, Color("ff9081"))
		elif not run.bests.is_empty():
			_line(summary, "NEW BEST   /   " + ", ".join(run.bests).capitalize(), 18, Color("ffda86"))
		if not run.practice and run.has("mastery_xp"):
			_line(summary, "%s mastery   +%d XP     /     %s" % [run.hero, run.mastery_gain, records.Mastery.progress(run.mastery_xp)], 19, Color("ffda86"))
			if not run.rewards.is_empty():
				_line(summary, "Unlocked: " + "   /   ".join(run.rewards), 17, Color("85f3bd"))
	else:
		_line(summary, "Practice   /   Level %d" % player.player_level, 21, Color.WHITE)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	for retry in [true, false]:
		var button := Button.new()
		button.name = "RestartButton" if retry else "MainMenuButton"
		button.text = "Restart" if retry else "Main menu"
		button.custom_minimum_size = Vector2(194,46)
		Style.action(button, retry)
		buttons.add_child(button)
		button.pressed.connect(_on_restart_pressed if retry else _on_main_menu_pressed)
	buttons.get_child(0).grab_focus()

func _line(parent: Control, caption: String, pixels: int, tint: Color) -> void:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.modulate = tint
	parent.add_child(label)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	var players = get_tree().get_nodes_in_group("Player")
	var player_node: Node = players[0] if players.size() > 0 else null
	if UpgradeManager != null:
		UpgradeManager.reset_run_state(player_node)
	if get_tree().change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn") == OK:
		MusicManager.stop_music()
		MusicManager.play_main_theme()
	queue_free()

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	var players = get_tree().get_nodes_in_group("Player")
	var player_node: Node = players[0] if players.size() > 0 else null
	if UpgradeManager != null:
		UpgradeManager.reset_run_state(player_node)
	get_tree().change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	queue_free()
