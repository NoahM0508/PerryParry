extends CanvasLayer

const Style = preload("res://PerryParry/scripts/upgrade_skin.gd")
const MapView = preload("res://PerryParry/scripts/maze_map.gd")
@onready var actions := $ColorRect/VBoxContainer
@onready var loadout := VBoxContainer.new()
@onready var loadout_scroll := ScrollContainer.new()
@onready var map_view := MapView.new()
@onready var options := Button.new()
@onready var panel := preload("res://PerryParry/scripts/options_panel.gd").new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	layer = 24
	$ColorRect.color = Color("100e1af5")
	var center := CenterContainer.new()
	$ColorRect.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 20)
	center.add_child(content)
	var heading := _label(content, "PAUSED", Color("ffdb89"), 34)
	var status := _label(content, "", Color("d5c9e2"), 19)
	status.name = "RunStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	content.add_child(columns)
	map_view.custom_minimum_size = Vector2(432, 382)
	columns.add_child(map_view)
	loadout.custom_minimum_size.x = 462
	loadout_scroll.custom_minimum_size = Vector2(528, 390)
	loadout_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	loadout_scroll.follow_focus = true
	columns.add_child(loadout_scroll)
	loadout_scroll.add_child(loadout)
	actions.reparent(content, false)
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
	map_view.visible = UpgradeManager.dungeon.has("explored")
	loadout_scroll.scroll_vertical = 0
	actions.get_parent().get_node("RunStatus").text = "%s   /   Depth %d/3   /   Level %d   /   Parry %d   /   %d/2 seals" % [
		UpgradeManager.BUILDS[UpgradeManager.build_index], UpgradeManager.depth, player.player_level, player.parry_level, UpgradeManager.cleared_arena_rooms_count]
	map_view.queue_redraw()
	actions.get_parent().get_node("RunStatus").text += "     /     %d coins" % UpgradeManager.coins
	var ember := UpgradeManager.pact_count("ember")
	var stone := UpgradeManager.pact_count("stone")
	if ember:
		_label(loadout, "Ember x%d   /   +20%% damage each" % ember, Color("ffab77"))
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
		_label(col, pool.to_upper(), Color("8de6da"), 19)
		for id in levels:
			var data = UpgradeManager.get_upgrade_by_id(id)
			if data:
				_item(col, data.icon, "%s   Lv %d" % [data.title, levels[id]], Color.WHITE)
		var slots: int = UpgradeManager.get_pool(UpgradeData.UpgradeType.CORE).size() if pool == "Core" else upgrades.max_upgrade_slots
		for i in range(levels.size(), slots):
			_item(col, null, "-  Empty", Color("847f98"))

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
	var is_paused = not get_tree().paused
	get_tree().paused = is_paused
	visible = is_paused
	if is_paused:
		_refresh_run()
		actions.get_child(0).grab_focus()

	var hud = get_tree().get_first_node_in_group("HUD")
	if hud:
		hud.visible = not is_paused

func _on_resume_button_pressed() -> void:
	toggle_pause()

func _on_quit_to_menu_button_pressed() -> void:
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
