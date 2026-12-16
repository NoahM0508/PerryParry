extends CanvasLayer

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const MASTERY := 3
@onready var cards := GridContainer.new()
@onready var summary := Label.new()
@onready var info := Label.new()
var pool := 0
var origin: Control
@onready var tabs := HBoxContainer.new()
@onready var builds := HBoxContainer.new()

func _ready() -> void:
	layer = 45
	var curtain := ColorRect.new()
	curtain.color = Color("100f1d")
	add_child(curtain)
	Style.theme_for(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	curtain.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	var title := Label.new()
	title.text = "RUN BUILD"
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color("ffda86")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(builds)
	builds.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in range(UpgradeManager.BUILDS.size()):
		var button := _button(builds, UpgradeManager.BUILDS[i], _choose.bind(i))
		button.icon = preload("res://PerryParry/scripts/descent_frames.gd").hero(i).get_frame_texture("Idle",0)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 38)
	column.add_child(summary)
	summary.custom_minimum_size = Vector2(896, 48)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 19)
	column.add_child(tabs)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in range(4):
		_button(tabs, ["Player", "Parry", "Core", "Mastery"][i], _show_pool.bind(i))
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(930,276)
	column.add_child(scroll)
	scroll.add_child(cards)
	cards.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cards.columns = 3
	cards.custom_minimum_size = Vector2(896, 228)
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 7)
	column.add_child(info)
	info.custom_minimum_size = Vector2(896, 66)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 19)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(footer)
	_button(footer, "Reset", _reset)
	Style.action(_button(footer, "Save & back", _close), true)
	hide()

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.custom_minimum_size = Vector2(210, 40)
	Style.action(item, false)
	parent.add_child(item)
	item.pressed.connect(action)
	return item

func open() -> void:
	origin = get_viewport().gui_get_focus_owner()
	show()
	_choose(UpgradeManager.build_index)
	_show_pool(0)
	builds.get_child(UpgradeManager.build_index).grab_focus()

func _choose(index: int) -> void:
	UpgradeManager.build_index = index
	for item in builds.get_children():
		Style.action(item, item.get_index() == index)
	var stats: Dictionary = UpgradeManager.records.profile.classes.get(UpgradeManager.BUILDS[index], {})
	var progress := UpgradeManager.Mastery.progress(UpgradeManager.Mastery.points(stats))
	summary.text = UpgradeManager.ABILITY_NAMES[index].to_upper() + "   /   " + progress + "\n" + UpgradeManager.BUILD_PASSIVES[index]
	summary.modulate = UpgradeManager.BUILD_TINTS[index]
	if pool in [UpgradeData.UpgradeType.CORE, MASTERY]:
		_show_pool(pool)

func _show_pool(index: int) -> void:
	pool = index
	cards.get_parent().scroll_vertical = 0
	for item in tabs.get_children():
		Style.action(item, item.get_index() == pool)
	for item in cards.get_children():
		cards.remove_child(item)
		item.queue_free()
	if index == MASTERY:
		cards.columns = 1
		var mastery := preload("res://PerryParry/scripts/mastery_panel.gd").new()
		cards.add_child(mastery)
		mastery.setup(UpgradeManager.build_index, info)
		return
	var deck := UpgradeManager.get_pool(index)
	cards.columns = deck.size() if index == UpgradeData.UpgradeType.CORE else 3
	if index == UpgradeData.UpgradeType.CORE:
		deck.sort_custom(func(a, b): return a.class_index > b.class_index)
		for data in deck:
			_core_preview(data)
		info.text = "Core upgrades can appear on both player and parry level-ups."
		match UpgradeManager.build_index:
			UpgradeManager.Build.GUARDIAN:
				info.text += "\nEach of the first 10 Parry Accuracy power ranks also grants 2 max HP."
			UpgradeManager.Build.RUNNER:
				info.text += "\nEach of the first 10 Parry Accuracy power ranks also grants 2 speed."
		return
	for data in deck:
		var b := _button(cards, "", _toggle.bind(data))
		b.custom_minimum_size = Vector2(292,36)
		b.add_theme_font_size_override("font_size",17)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 24)
		b.icon = data.icon
		b.focus_entered.connect(_describe.bind(data))
		b.mouse_entered.connect(_describe.bind(data))
	_refresh()
	if not deck.is_empty():
		_describe(deck[0])

func _core_preview(data: UpgradeData) -> void:
	var panel := PanelContainer.new()
	var frame := Style.box(Style.PANEL, Color.WHITE)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		frame.set_content_margin(side, 8)
	panel.add_theme_stylebox_override("panel", frame)
	panel.custom_minimum_size = Vector2(171, 228)
	cards.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	var icon := TextureRect.new()
	icon.texture = data.icon
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size.y = 44
	column.add_child(icon)
	var unit := str({"resonance":"%", "tailwind":"%", "golden_eye":" deg", "long_stride":" s", "window_extension":" s"}.get(data.id, ""))
	var amount := String.num(data.increase_amount, 2).trim_suffix(".0")
	var bonus := ("Shared" if data.class_index == -1 else "Common") + "  +" + amount + unit
	var description := data.description
	if data.id == "parry_accuracy":
		bonus = "Shared  +1 rank"
		description = "-6 deg spread, +25% speed and +20% damage per rank. After 10, gain parry XP."
	for line in [data.title, bonus, description]:
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 18 if line == data.title else 16)
		if line == data.title:
			label.modulate = Color("ffda86")
		elif line == bonus:
			label.modulate = Color("87edff")
		column.add_child(label)

func _refresh() -> void:
	if pool in [UpgradeData.UpgradeType.CORE, MASTERY]:
		return
	var deck := UpgradeManager.get_pool(pool)
	for b in cards.get_children():
		var data := deck[b.get_index()]
		var enabled := not UpgradeManager.disabled_cards.has(data.id)
		b.text = data.title.strip_edges() + ("" if enabled else "  OFF")
		b.modulate = Color.WHITE if enabled else Color("afa6c0")
		b.tooltip_text = "In deck" if enabled else "Excluded from offers"

func _describe(data: UpgradeData) -> void:
	info.text = data.title.strip_edges() + "   /   " + data.description

func _toggle(data: UpgradeData) -> void:
	if not UpgradeManager.set_card_enabled(data, UpgradeManager.disabled_cards.has(data.id)):
		info.text = "Core cards always stay in the deck." if pool == 2 else "Keep at least six cards in each deck."
		return
	_refresh()
	_describe(data)

func _reset() -> void:
	UpgradeManager.disabled_cards.clear()
	UpgradeManager.looks.clear()
	UpgradeManager.alternate_starters.clear()
	_choose(0)
	_refresh()

func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	if UpgradeManager.save_build() != OK:
		info.text = "Unable to save your build."
		return
	hide()
	if is_instance_valid(origin):
		origin.grab_focus()
