extends CanvasLayer
class_name GameOverScreen

const Style = preload("res://PerryParry/scripts/upgrade_skin.gd")
const DEATH = preload("res://PerryParry/assets/Perry/PerryDeath.png")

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
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)
	var icon := TextureRect.new()
	var frame := AtlasTexture.new()
	frame.atlas = DEATH
	frame.region = Rect2(DEATH.get_width()*0.75,0,DEATH.get_width()*0.25,DEATH.get_height())
	icon.texture = frame
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(180,110)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(icon)
	var overtime := UpgradeManager.current_survival_time
	_line(column, "OVERTIME ENDED" if overtime > 0 else "GAME OVER", 54, Color("ff9081"))
	var panel := PanelContainer.new()
	var frame_style := Style.box(Style.PANEL, Color.WHITE)
	frame_style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", frame_style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	column.add_child(panel)
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 8)
	panel.add_child(summary)
	_line(summary, "%s   /   Level %d   /   Parry %d" % [UpgradeManager.BUILDS[UpgradeManager.build_index], player.player_level, player.parry_level], 23, Color("ffe09a"))
	_line(summary, "%d kills     %d / 2 seals     Tier %d" % [UpgradeManager.total_kills, UpgradeManager.cleared_arena_rooms_count, UpgradeManager.get_current_ai_level()], 19, Color.WHITE)
	var time := overtime if overtime > 0 else UpgradeManager.dungeon_time
	_line(summary, "%s   %02d:%02d" % ["Overtime" if overtime > 0 else "Run time", int(time/60), int(time)%60], 19, Color("89ddf7"))
	var buttons := HBoxContainer.new()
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
	get_tree().change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	queue_free()

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	var players = get_tree().get_nodes_in_group("Player")
	var player_node: Node = players[0] if players.size() > 0 else null
	if UpgradeManager != null:
		UpgradeManager.reset_run_state(player_node)
	get_tree().change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	queue_free()
