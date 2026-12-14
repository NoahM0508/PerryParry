extends CanvasLayer

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const Records := preload("res://PerryParry/scripts/run_records.gd")
const GOLD := Color("ffda86")
const CYAN := Color("8de6da")
const MUTED := Color("c5bcd9")
const HISTORY := 4

@onready var tabs := HBoxContainer.new()
@onready var body := VBoxContainer.new()
@onready var previous := Button.new()
@onready var next := Button.new()
@onready var page := Label.new()
var origin: Control
var index := 0

static func _label(parent: Node, caption: String, pixels := 19, tint := Color.WHITE) -> Label:
	var item := Label.new()
	item.text = caption
	item.add_theme_font_override("font", Style.FONT)
	item.add_theme_font_size_override("font_size", pixels)
	item.modulate = tint
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item

static func _grid(parent: Control, values: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 9)
	parent.add_child(grid)
	for i in range(0, values.size(), 2):
		if i % 4 == 2:
			var gap := Control.new()
			gap.custom_minimum_size.x = 36
			grid.add_child(gap)
		var title := _label(grid, values[i], 19, MUTED)
		title.custom_minimum_size.x = 160
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var value := _label(grid, str(values[i+1]), 20, CYAN)
		value.custom_minimum_size.x = 100
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

static func run_grid(parent: Control, run: Dictionary) -> void:
	_grid(parent, ["Run time", Records.clock(run.seconds), "Overtime", Records.clock(run.overtime),
		"Kills", int(run.kills), "Best combo", "x%d" % run.combo,
		"Parries", int(run.parries), "Perfect", int(run.perfect),
		"Damage dealt", int(run.damage), "Blocked", int(run.blocked)])

func _ready() -> void:
	layer = 46
	var curtain := ColorRect.new()
	curtain.color = Color("100f1d")
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	curtain.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	_label(column, "RUN RECORDS", 34, GOLD)
	column.add_child(tabs)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for title in ["Lifetime"] + UpgradeManager.BUILDS + ["History"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(158,42)
		tabs.add_child(button)
		button.pressed.connect(_show_tab.bind(button.get_index()))
		if button.get_index() in [1,2,3]:
			button.icon = UpgradeManager.ABILITY_ICONS[button.get_index()-1]
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 24)
	var panel := PanelContainer.new()
	var frame := Style.box(Style.PANEL, Color.WHITE)
	frame.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", frame)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.custom_minimum_size = Vector2(824, 376)
	column.add_child(panel)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 14)
	column.add_child(footer)
	previous.text = "Newer"
	previous.pressed.connect(_step.bind(-1))
	next.text = "Older"
	next.pressed.connect(_step.bind(1))
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(_close)
	for button in [previous,next,back]:
		button.custom_minimum_size = Vector2(160, 42)
		Style.action(button, button == back)
		footer.add_child(button)
	footer.add_child(page)
	footer.move_child(page, 1)
	page.custom_minimum_size.x = 90
	page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hide()

func open() -> void:
	origin = get_viewport().gui_get_focus_owner()
	show()
	_show_tab(0)
	tabs.get_child(0).grab_focus()

func _show_tab(tab: int) -> void:
	for item in tabs.get_children():
		Style.action(item, item.get_index() == tab)
	var history: Array = UpgradeManager.records.profile.history
	for control in [previous,next,page]:
		control.visible = tab == HISTORY and history.size() > 1
	if tab == HISTORY and not history.is_empty():
		index = 0
		_step(0)
		return
	_clear()
	if UpgradeManager.records.save_error:
		_label(body, "Records unavailable on disk. Changes may not persist.", 17, Color("ff9081"))
	if tab == HISTORY:
		_label(body, "No runs recorded yet", 23, MUTED)
		return
	var profile: Dictionary = UpgradeManager.records.profile
	var hero: String = UpgradeManager.BUILDS[tab-1] if tab else ""
	var stats: Dictionary = profile.classes.get(hero, {}) if tab else profile.totals
	_label(body, hero.to_upper() if tab else "ALL CLASSES", 24, GOLD)
	_grid(body, ["Runs", int(stats.get("runs",0)), "Dungeon clears", int(stats.get("wins",0)),
		"Deaths", int(stats.get("deaths",0)), "Kills", int(stats.get("kills",0)),
		"Parries", int(stats.get("parries",0)), "Perfect", int(stats.get("perfect",0)),
		"Damage dealt", int(stats.get("damage",0)), "Blocked", int(stats.get("blocked",0)),
		"Highest level", int(stats.get("best_level",0)), "Best combo", "x%d" % stats.get("best_combo",0),
		"Longest run", Records.clock(stats.get("best_seconds",0)), "Best overtime", Records.clock(stats.get("best_overtime",0))])
	if tab == 0:
		_label(body, "MILESTONES    %d / %d" % [profile.milestones.size(), Records.MILESTONES.size()], 18, GOLD)
		var badges := HBoxContainer.new()
		badges.alignment = BoxContainer.ALIGNMENT_CENTER
		badges.add_theme_constant_override("separation", 20)
		body.add_child(badges)
		for id in Records.MILESTONES:
			var earned: bool = id in profile.milestones
			var look: Array = Records.Mastery.ACHIEVEMENTS[id]
			_label(badges, Records.MILESTONES[id] + "\n" + look[0], 17, look[1] if earned else Color("978faa"))
	else:
		_label(body, "Mastery   /   " + Records.Mastery.progress(Records.Mastery.points(stats)), 19, CYAN)
		_label(body, "Personal bests    /    %d kills    /    %d perfect parries" % [stats.get("best_kills",0), stats.get("best_perfect",0)], 18, GOLD)

func _clear() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()

func _step(direction: int) -> void:
	var history: Array = UpgradeManager.records.profile.history
	index = clampi(index + direction, 0, history.size()-1)
	var run: Dictionary = history[index]
	previous.disabled = index == 0
	next.disabled = index == history.size()-1
	page.text = "%d / %d" % [index+1, history.size()]
	if direction and (next.disabled or previous.disabled):
		(previous if next.disabled else next).grab_focus()
	_clear()
	_label(body, "%s   /   %s   /   Level %d   /   %s" % [run.date, run.hero, run.level, run.outcome], 22, GOLD)
	_label(body, "Seed %s   /   Depth %d   /   Parry %d   /   Tier %d   /   %d of %d seals" % [run.seed,run.get("depth",1),run.parry_level,run.tier,run.seals,6 if run.has("depth") else 2], 17, MUTED)
	run_grid(body, run)
	if run.has("mastery_gain") and typeof(run.mastery_gain) in [TYPE_FLOAT, TYPE_INT]:
		_label(body, "%s mastery   +%d XP" % [run.hero, run.mastery_gain], 17, CYAN)
	_label(body, "    /    ".join(run.weapons) if run.weapons else "No equipment", 18, GOLD)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 78
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	body.add_child(scroll)
	var list := _label(scroll, "    /    ".join(run.upgrades) if run.upgrades else "No upgrades", 17)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	hide()
	if is_instance_valid(origin):
		origin.grab_focus()
