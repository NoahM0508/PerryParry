extends Control

const Rules := preload("res://PerryParry/scripts/run_rules.gd")
const Daily := preload("res://PerryParry/scripts/daily_challenge.gd")
const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const GOLD := Color("ffe193")
const CYAN := Color("91ebef")
var daily := Button.new()
var modified := Button.new()
var day := ""
var selected := []
var choices := {}
var details := Label.new()
var hint := Label.new()
var launch := Button.new()
var start := Button.new()
var sides := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var left := _side(daily, GOLD)
	var right := _side(modified, CYAN)
	_label(left,details)
	left.add_child(launch)
	Style.action(launch,true)
	launch.pressed.connect(func():
		if day != Daily.today(): refresh()
		else: UpgradeManager.start_daily(day))
	for id in Rules.MODS:
		var option := CheckBox.new()
		Style.checkbox(option)
		option.text = "%s   +%d%%" % [id,Rules.MODS[id][0]]
		option.tooltip_text = Rules.MODS[id][1]
		option.add_theme_font_override("font",Style.FONT)
		option.add_theme_font_size_override("font_size",17)
		option.add_theme_color_override("font_pressed_color",CYAN)
		right.add_child(option)
		choices[id] = option
		option.toggled.connect(_choose.bind(id))
		option.mouse_entered.connect(_explain.bind(id))
		option.focus_entered.connect(_explain.bind(id))
	_label(right,hint)
	hint.custom_minimum_size.y = 45
	hint.text = "Choose up to four. Locked for the run."
	right.add_child(start)
	start.disabled = true
	start.text = "Choose modifiers"
	Style.action(start,true)
	start.pressed.connect(func():
		UpgradeManager.saves.confirm_new(self,UpgradeManager.start_mode.bind("Modified",selected.duplicate())))
	refresh()
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(func():
		if Daily.today() != day: refresh())
	timer.start(1.0)

func arrange(area: Vector2) -> void:
	for i in sides.size():
		var column: VBoxContainer = sides[i]
		column.size.x = 300
		column.position = Vector2(area.x * (0.16 if i == 0 else 0.84) - 150,123).round()

func _side(header: Button, tint: Color) -> VBoxContainer:
	var column := VBoxContainer.new()
	add_child(column)
	sides.append(column)
	column.add_theme_constant_override("separation",4)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(header)
	header.toggle_mode = true
	header.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.expand_icon = true
	header.add_theme_constant_override("icon_max_width",16)
	header.custom_minimum_size = Vector2(300,44)
	Style.action(header,false)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("19162db5" if state == "normal" else "302949e8")
		style.set_border_width_all(2)
		style.content_margin_right = 12
		style.content_margin_left = 12
		style.border_color = Color(tint,0.48 if state == "normal" else 0.92)
		header.add_theme_stylebox_override(state,style)
		header.add_theme_color_override("font_" + state + "_color",tint)
	header.add_theme_color_override("font_color",tint)
	header.add_theme_color_override("font_focus_color",Color.WHITE)
	var panel := PanelContainer.new()
	column.add_child(panel)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("141123df")
	frame.set_content_margin_all(12)
	frame.set_border_width_all(2)
	frame.border_color = Color(tint,0.36)
	panel.add_theme_stylebox_override("panel",frame)
	panel.hide()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",5)
	panel.add_child(body)
	header.toggled.connect(func(open):
		panel.visible = open
		if open:
			panel.modulate.a = 0.35
			panel.create_tween().tween_property(panel,"modulate:a",1.0,0.12)
		refresh())
	return body

func _label(parent: Control, label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",Style.FONT)
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_color_override("font_color",Color("eeeaf9"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)

func _explain(id: String) -> void:
	hint.text = Rules.MODS[id][1]

func _choose(enabled: bool, id: String) -> void:
	if enabled: selected.append(id)
	else: selected.erase(id)
	for key in choices:
		choices[key].disabled = selected.size() >= 4 and key not in selected
	start.disabled = selected.is_empty()
	start.text = "Choose modifiers" if start.disabled else "Start run   /   x%.2f" % (Rules.multiplier(selected)/100.0)
	_explain(id)
	refresh()

func refresh() -> void:
	day = Daily.today()
	var cfg := Daily.config(day)
	var profile := UpgradeManager.records.profile
	var stats: Dictionary = profile.get("daily",{})
	var entry: Dictionary = Daily.results(profile).get(day,{})
	var status := "Ready" if entry.is_empty() else ("Cleared" if entry.cleared else "Retry")
	daily.text = "Daily Challenge  /  " + status
	modified.text = "Modifiers  /  %d of 4" % selected.size()
	for header in [daily,modified]:
		header.icon = Style.UP if header.button_pressed else Style.DOWN
	var lines := [day + " UTC   /   " + UpgradeManager.BUILDS[cfg.hero],
		"Default deck and gear   x%.2f" % (Rules.multiplier(cfg.mods)/100.0),"Seed %d" % cfg.seed]
	for id in cfg.mods: lines.append(id + "\n" + Rules.MODS[id][1])
	lines.append("Clears %d   /   Best %d\nStreak %d   /   Longest %d" % [
		stats.get("completed",0),stats.get("best",0),Daily.streak(stats,day),stats.get("longest",0)])
	if UpgradeManager.records.save_error:
		lines.append("Records unavailable. Unranked only.")
	elif entry.is_empty():
		lines.append("Starting uses today's scored attempt. No Continue.")
	else:
		lines.append("Today   /   %d pts   /   %s\nRetries give no progression." % [
			entry.score,UpgradeManager.records.clock(entry.time) if entry.cleared else "Not cleared"])
	lines.append("Your saved run stays available.")
	details.text = "\n\n".join(lines.slice(0,5)) + "\n" + "\n".join(lines.slice(5))
	launch.text = "Start Daily" if entry.is_empty() and not UpgradeManager.records.save_error else "Replay unranked"
