extends CanvasLayer
class_name GameOverScreen

const Style = preload("res://PerryParry/scripts/upgrade_skin.gd")
const RecordsPanel = preload("res://PerryParry/scripts/records_panel.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	get_tree().paused = true
	var player = get_tree().get_first_node_in_group("Player")
	var veil := ColorRect.new()
	veil.color = Color("0e0a18ed")
	add_child(veil)
	Style.theme_for(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	var icon := TextureRect.new()
	icon.texture = preload("res://PerryParry/scripts/descent_frames.gd").hero(UpgradeManager.build_index).get_frame_texture("Idle",0)
	icon.self_modulate = UpgradeManager.player_tint()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(160,54)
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
	summary.add_theme_constant_override("separation", 6)
	panel.add_child(summary)
	if not run.is_empty():
		_line(summary, "%s   /   Level %d   /   Parry %d   /   Tier %d" % [run.hero, run.level, run.parry_level, run.tier], 23, Color("ffe09a"))
		_line(summary, "Seed %s   /   Depth %d   /   %d of 6 seals   /   %s" % [run.seed, run.depth, run.seals, "Demon slain" if cleared else "Descent ended"], 17, Color("c5bcd9"))
		if not run.get("recent_hits", []).is_empty():
			var fatal: Dictionary = run.recent_hits.front()
			_line(summary, "Final hit: %s   /   -%d HP" % [fatal.source, fatal.amount], 19, Color("ff9081"))
		if run.has("score"):
			var gain := "  (+%d PB)" % run.score_gain if run.score_gain else ""
			_line(summary,"%s    /    x%.2f    /    %d points%s" % [run.mode,run.percent/100.0,run.score,gain] if not run.legacy else "Legacy run / Unranked",27,Style.GOLD if run.score_gain else Style.CYAN)
			summary.move_child(summary.get_child(-1),0)
		RecordsPanel.run_grid(summary, run)
		if run.practice:
			_line(summary, "NO PROGRESSION   /   Records unchanged", 18, Color("ffcc83"))
		elif records.save_error:
			_line(summary, "Could not save records", 18, Color("ff9081"))
		elif not run.bests.is_empty():
			_line(summary, "NEW BEST   /   " + ", ".join(run.bests.slice(0,4)).capitalize(), 16, Color("ffda86"))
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
	var details := RecordsPanel.detail_scroll(panel, RecordsPanel.details(run), 260)
	details.hide()
	for retry in [true, false]:
		var button := Button.new()
		button.name = "RestartButton" if retry else "MainMenuButton"
		button.text = "Restart" if retry else "Main menu"
		if retry and run.get("mode") in ["Daily","Replay"]: button.text = "Retry unranked"
		button.custom_minimum_size = Vector2(194,46)
		Style.action(button, retry)
		buttons.add_child(button)
		button.pressed.connect(_on_restart_pressed if retry else _on_main_menu_pressed)
	buttons.get_child(0).grab_focus()
	if run.has("attempts"):
		var recap := Button.new()
		recap.text = "Breakdown"
		var replay := Button.new()
		replay.text = "Replay unranked"
		for button in [recap,replay]:
			button.custom_minimum_size = Vector2(172,46)
			Style.action(button, false)
			buttons.add_child(button)
			buttons.move_child(button, buttons.get_child_count()-2)
		panel.custom_minimum_size.x = 712
		recap.pressed.connect(func():
			summary.visible = not summary.visible
			details.visible = not summary.visible
			recap.text = "Summary" if details.visible else "Breakdown"
			if details.visible:
				details.scroll_vertical = 0
				details.grab_focus())
		replay.pressed.connect(func():
			get_tree().paused = false
			UpgradeManager.replay_layout(int(run.seed),run))

func _line(parent: Control, caption: String, pixels: int, tint: Color) -> void:
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 740
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", pixels)
	label.modulate = tint
	parent.add_child(label)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	var run := UpgradeManager.records.last
	if run.get("mode") in ["Daily","Replay"]:
		UpgradeManager.replay_layout(int(run.seed),run)
		return
	if run.get("mode") == "Modified":
		UpgradeManager.saves.confirm_new(self,UpgradeManager.start_mode.bind("Modified",run.mods))
		return
	if UpgradeManager.saves.exists():
		UpgradeManager.saves.confirm_new(self,UpgradeManager.start_mode.bind("Standard",[]))
		return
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
