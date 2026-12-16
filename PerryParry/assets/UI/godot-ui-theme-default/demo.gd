extends Control

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.position = Vector2(40, 40)
	panel.size = Vector2(560, 320)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Gen XIA UI Theme"
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Panel, buttons, input, progress bar - one .tres, no setup."
	box.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for label in ["Start", "Options", "Quit"]:
		var b := Button.new()
		b.text = label
		row.add_child(b)

	var entry := LineEdit.new()
	entry.placeholder_text = "type here"
	box.add_child(entry)

	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.value = 72
	bar.custom_minimum_size = Vector2(0, 24)
	box.add_child(bar)

	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 8)
	box.add_child(icons)
	for icon in ["icon-coin", "icon-gem", "icon-key", "icon-potion", "icon-shield"]:
		var tr := TextureRect.new()
		tr.texture = load("res://ui/%s.png" % icon)
		icons.add_child(tr)
