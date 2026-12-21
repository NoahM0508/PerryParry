extends CanvasLayer

const Style = preload("res://PerryParry/scripts/upgrade_skin.gd")
const MapView = preload("res://PerryParry/scripts/maze_map.gd")
@onready var actions := $ColorRect/VBoxContainer
@onready var loadout := VBoxContainer.new()
@onready var loadout_scroll := ScrollContainer.new()
@onready var map_view := MapView.new()
@onready var options := Button.new()
@onready var panel := preload("res://PerryParry/scripts/options_panel.gd").new()
@onready var save_button := Button.new()
var leave_button: Button
var save_hint: Label
var verifying_save := false
var _feedback_callback: JavaScriptObject

# Fixed storage during gameplay. Sort a copy only when opening the pause menu.
const FRAME_WINDOW := 300
var frame_times := PackedInt64Array()
var frame_index := 0
var last_frame_us := 0

func _process(_delta: float) -> void:
	if get_tree().paused or not get_window().has_focus():
		last_frame_us = 0
		return
	var now := Time.get_ticks_usec()
	if last_frame_us:
		if frame_times.size() < FRAME_WINDOW:
			frame_times.append(now - last_frame_us)
		else:
			frame_times[frame_index] = now - last_frame_us
		frame_index = (frame_index + 1) % FRAME_WINDOW
	last_frame_us = now

func frame_summary() -> String:
	if frame_times.size() < 30: return ""
	var samples := frame_times.duplicate()
	samples.sort()
	var total := 0
	for sample in samples: total += sample
	return "%.0f FPS avg   /   %.1f ms p95   /   %.1f ms worst" % [
		1000000.0 * samples.size() / max(1,total),
		samples[ceili(0.95 * samples.size()) - 1] / 1000.0, samples[-1] / 1000.0]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if OS.has_feature("web"):
		_feedback_callback = JavaScriptBridge.create_callback(_on_web_feedback)
		JavaScriptBridge.get_interface("window").addEventListener("perry-feedback", _feedback_callback)

	layer = 24
	Style.theme_for($ColorRect)
	$ColorRect.color = Color("100e1af5")
	var center := CenterContainer.new()
	$ColorRect.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	center.add_child(content)
	var heading := _label(content, "PAUSED", Color("ffdb89"), 34)
	var status := _label(content, "", Color("d5c9e2"), 19)
	status.name = "RunStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	content.add_child(columns)
	var atlas := VBoxContainer.new()
	columns.add_child(atlas)
	map_view.custom_minimum_size = Vector2(432, 358)
	atlas.add_child(map_view)
	_label(atlas,"YOU   /   Cyan      Open   /   Green      Boss   /   Skull",Style.CYAN,15)
	loadout.custom_minimum_size.x = 462
	loadout_scroll.custom_minimum_size = Vector2(528, 390)
	loadout_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	loadout_scroll.follow_focus = true
	var frame := PanelContainer.new()
	Style.plate(frame)
	columns.add_child(frame)
	frame.add_child(loadout_scroll)
	loadout_scroll.focus_mode = Control.FOCUS_ALL
	Style.focus_ring(loadout_scroll)
	loadout_scroll.add_child(loadout)
	save_hint = _label(content, "", Color("ffdb89"), 15)
	save_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.reparent(content, false)
	save_button.text = "Save & Quit"
	save_button.pressed.connect(_save_quit)
	actions.add_child(save_button)
	actions.move_child(save_button,1)
	for button in actions.get_children():
		if button != save_button and button != actions.get_child(0):
			leave_button = button
			button.text = "Abandon Run"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	options.text = "Settings"
	add_child(panel)
	options.pressed.connect(panel.open)
	actions.add_child(options)
	actions.move_child(options, 1)
	for button in actions.get_children():
		button.custom_minimum_size = Vector2(175, 42)
		Style.action(button, button == actions.get_child(0))

func _label(parent: Control, caption: String, tint := Color.WHITE, pixels := 17) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", pixels)
	parent.add_child(label)
	return label

func _item(parent: Control, icon: Texture2D, caption: String, tint: Color) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 28
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var frame := TextureRect.new()
	frame.texture = icon
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.custom_minimum_size = Vector2(28,28)
	row.add_child(frame)
	_label(row, caption, tint, 15)

func _refresh_run() -> void:
	for child in loadout.get_children():
		loadout.remove_child(child)
		child.queue_free()
	var player = get_tree().get_first_node_in_group("Player")
	if not player:
		return
	map_view.get_parent().visible = UpgradeManager.dungeon.has("explored")
	loadout_scroll.scroll_vertical = 0
	actions.get_parent().get_node("RunStatus").text = "%s   /   Depth %d/3   /   Level %d   /   Parry %d   /   %d/2 seals" % [
		UpgradeManager.BUILDS[UpgradeManager.build_index], UpgradeManager.depth, player.player_level, player.parry_level, UpgradeManager.cleared_arena_rooms_count]
	map_view.queue_redraw()
	actions.get_parent().get_node("RunStatus").text += "     /     %d coins" % UpgradeManager.coins
	var rules := UpgradeManager.rules
	var caption := rules.caption()
	if UpgradeManager.records.practice and rules.can_save(): caption += " / NO PROGRESSION"
	if not rules.legacy and not UpgradeManager.records.current.is_empty():
		caption += "   /   %d points" % UpgradeManager.records.Score.live(UpgradeManager,player)
	_label(loadout,caption,Color("ffda86"),18)
	if not rules.mods.is_empty(): _label(loadout,"MODIFIERS",Style.CYAN,18)
	for id in rules.mods:
		_label(loadout,id + "  /  " + rules.MODS[id][1],Color("8de6da"),15)
	var ember := UpgradeManager.pact_count("ember")
	var stone := UpgradeManager.pact_count("stone")
	if ember:
		_label(loadout, "Ember x%d   /   +20%% damage, -%d max HP each" % [ember,roundi(20 * player.combat_stats.max_health_multiplier)], Color("ffab77"))
	if stone:
		_label(loadout, "Stone x%d   /   +4 armor, -10%% speed each" % stone, Color("8de6da"))
	if player.god_mode:
		actions.get_parent().get_node("RunStatus").text += "     /     GOD MODE"
	var inv = player.weapon_inventory
	_label(loadout, "EQUIPMENT", Color("8de6da"), 21)
	for i in range(inv.slots.size()):
		var stats: WeaponStats = inv.slots[i]
		var prefix := "Active   " if inv.equipped_slot == i else "Reserve  "
		if stats:
			var rarity: String = WeaponStats.Rarity.keys()[stats.rarity].capitalize()
			_item(loadout, stats.weapon_texture, prefix + stats.weapon_name + "   /   " + rarity, stats.rarity_color.lightened(0.45))
		else:
			_item(loadout, null, prefix + "Empty", Color("878299"))
	_synergies(player.combat_stats)
	var upgrades = player.upgrades
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 20)
	loadout.add_child(grid)
	for pool in ["Player", "Parry", "Core"]:
		var levels: Dictionary = upgrades.get(pool.to_lower() + "_levels")
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 221
		if pool == "Core":
			loadout.add_child(col)
		else:
			grid.add_child(col)
		_label(col, "%s   /   %d" % [pool.to_upper(),levels.size()], Color("8de6da"), 19)
		for id in levels:
			var data = UpgradeManager.get_upgrade_by_id(id)
			if data:
				var rank := "Lv %d" % levels[id] if data.repeatable else "MAX"
				_item(col, data.icon, "%s   %s" % [data.title, rank], Color.WHITE)
		var slots: int = UpgradeManager.get_pool(UpgradeData.UpgradeType.CORE).size() if pool == "Core" else upgrades.max_upgrade_slots
		for i in range(levels.size(), slots):
			_item(col, null, "-  Empty", Color("847f98"))

	var summary := frame_summary()
	if not summary.is_empty():
		_label(loadout, "PERFORMANCE   /   Last %d frames" % frame_times.size(), Style.CYAN, 17)
		_label(loadout, summary, Color.WHITE, 16)
		_label(loadout, "95% of frames took the p95 time or less.", Color("b5aec8"), 15)

const EFFECTS := {
	"Prism Ricochet":"Extra bounce and up to 12 degrees of steering.",
	"Event Horizon":"Catch to pull nearby shots for 0.3s. Shots slow on entry.",
	"Supercharged Round":"All charged last-round pellets critically hit.",
	"Tempest Dash":"20% wider wake. Dash Strike deals 1.5x to slowed targets.",
	"Flash Reload":"The empty-magazine blast clears nearby hostile shots.",
	"Bastion Pulse":"Perfect catches combine pulses. Interrupts restore 3 Guardian shield or 4 HP.",
	"Siphon Rounds":"Restored rounds fire first and deal +15% to marked targets."
}

func _synergies(stats: CombatStats) -> void:
	var active := 0
	for key in CombatStats.SYNERGIES:
		if not stats.active(key): continue
		if active == 0: _label(loadout,"ACTIVE SYNERGIES",Style.CYAN,19)
		active += 1
		var pair: Array = CombatStats.SYNERGIES[key]
		var a = UpgradeManager.get_upgrade_by_id(pair[0])
		var b = UpgradeManager.get_upgrade_by_id(pair[1])
		_item(loadout,a.icon,key,Style.GOLD)
		var line := _label(loadout,"%s + %s\n%s" % [a.title.strip_edges(),b.title.strip_edges(),EFFECTS[key]],Color("dcd6ee"),15)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if active == 0: _label(loadout,"Synergies unlock when both cards reach rank 3.",Color("b5aec8"),15)

func _exit_tree() -> void:
	if _feedback_callback:
		JavaScriptBridge.get_interface("window").removeEventListener("perry-feedback", _feedback_callback)

func _on_web_feedback(args: Array) -> void:
	# Don't toggle an existing pause, upgrade selection or shop back into action.
	if not get_tree().paused:
		toggle_pause()
	var detail = args[0].detail
	detail.context = report_context()

func report_context() -> String:
	var manager = UpgradeManager
	var player = get_tree().get_first_node_in_group("Player")
	var location := get_tree().current_scene.scene_file_path.get_file().get_basename()
	var director = get_tree().get_first_node_in_group("RunDirector")
	if director:
		if director.is_overtime_active:
			location += " / Overtime"
		elif director.finale:
			location += " / Guardians"
		elif not director.boss_room:
			location += " / Wave %d" % (director.current_wave_index + 1)
	var lines := PackedStringArray([Style.VERSION + " / " + location, "%s / Depth %d / Seed %s / Tier %d / %d FPS" % [
		manager.BUILDS[manager.build_index], manager.depth, str(manager.run_seed), manager.difficulty_tier(), Engine.get_frames_per_second()]])
	if player:
		var run: Dictionary = manager.records.last
		if not manager.records.current.is_empty():
			run = manager.records._snapshot(manager, player, false)
		if not run.is_empty():
			lines.append("Level %d / Parry %d / HP %d / %d coins" % [player.player_level, player.parry_level, player.health, manager.coins])
			lines.append(", ".join(run.weapons))
			lines.append(", ".join(run.upgrades))
	return "\n".join(lines)

func _unhandled_input(event: InputEvent) -> void:
	if panel.visible or (get_tree().paused and not visible):
		return
	if event.is_action_pressed("pause"):
		var upgrade_screen = get_tree().get_first_node_in_group("UpgradeScreen")
		if upgrade_screen and upgrade_screen.visible:
			return

		get_viewport().set_input_as_handled()
		toggle_pause()

func toggle_pause() -> void:
	if verifying_save: return
	var is_paused = not get_tree().paused
	get_tree().paused = is_paused
	visible = is_paused
	if is_paused:
		if leave_button:
			leave_button.text = "Quit to Menu" if UpgradeManager.records.practice or UpgradeManager.records.current.get("wins",0) else "Abandon Run"
			Style.action(leave_button,false,leave_button.text == "Abandon Run")
		var reason: String = UpgradeManager.saves.reason(get_tree().get_first_node_in_group("Player"))
		save_hint.text = reason
		save_button.disabled = not reason.is_empty()
		_refresh_run()
		actions.get_child(0).grab_focus()

	var hud = get_tree().get_first_node_in_group("HUD")
	if hud:
		hud.visible = not is_paused

func _on_resume_button_pressed() -> void:
	toggle_pause()

func _save_quit() -> void:
	if verifying_save: return
	var player = get_tree().get_first_node_in_group("Player")
	if not UpgradeManager.saves.save(player):
		save_hint.text = UpgradeManager.saves.error
		return
	if OS.has_feature("web"):
		verifying_save = true
		save_hint.text = "Checking browser storage..."
		for button in actions.get_children():
			button.disabled = true
		var store := preload("res://PerryParry/scripts/save_store.gd")
		if not await store.verify_web_save(get_tree(), UpgradeManager.saves.checkpoint_path):
			verifying_save = false
			for button in actions.get_children():
				button.disabled = false
			save_button.grab_focus()
			_offer_backup()
			return
	get_tree().paused = false
	UpgradeManager.reset_run_state()
	get_tree().change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")

func _offer_backup() -> void:
	save_hint.text = "Browser save unconfirmed. Download a backup before closing this tab."
	var backup := preload("res://PerryParry/scripts/save_backup.gd").new(UpgradeManager, SettingsManager)
	var text := backup.export_json()
	if text.is_empty():
		save_hint.text = "Browser save unconfirmed. " + backup.error
		return
	var dialog := ConfirmationDialog.new()
	add_child(dialog)
	dialog.title = "Browser save unconfirmed"
	dialog.dialog_text = "Your run is still paused. Download a backup to keep this run."
	dialog.ok_button_text = "Download backup"
	dialog.cancel_button_text = "Stay paused"
	dialog.confirmed.connect(func():
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), "perry-parry.json", "application/json")
		save_hint.text = "Check your downloads for perry-parry.json before closing this tab."
	)
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free()
	)
	Style.dialog(dialog)
	dialog.popup_centered()

func _on_quit_to_menu_button_pressed() -> void:
	if not UpgradeManager.records.practice and not UpgradeManager.records.current.is_empty() and not UpgradeManager.records.current.wins:
		var confirm := ConfirmationDialog.new()
		add_child(confirm)
		confirm.title = "Abandon run?"
		confirm.dialog_text = "Retire this run and delete its checkpoint?" if UpgradeManager.rules.can_save() else "End today\u0027s scored attempt?"
		confirm.ok_button_text = "Abandon"
		confirm.confirmed.connect(_retire)
		confirm.canceled.connect(confirm.queue_free)
		Style.dialog(confirm,true)
		confirm.popup_centered()
		return
	_retire()

func _retire() -> void:
	get_tree().paused = false
	var hud = get_tree().get_first_node_in_group("HUD")
	if hud:
		hud.visible = true

	var players = get_tree().get_nodes_in_group("Player")
	var player_node: Node = players[0] if players.size() > 0 else null
	if UpgradeManager != null:
		if player_node:
			UpgradeManager.records.finish(UpgradeManager, player_node, false)
		UpgradeManager.reset_run_state(player_node)
	get_tree().change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
