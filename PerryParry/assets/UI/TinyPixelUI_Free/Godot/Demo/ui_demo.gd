extends Control
## Tiny Pixel UI demo. Press 1-4 to switch themes (stone, wood, parchment, dark, as far as they are in your copy).

var THEMES: Array = []
var current := 0
var base := ""

func _ready() -> void:
	base = get_script().resource_path.get_base_dir().get_base_dir()  # .../TinyPixelUI/Godot
	for n in ["stone", "wood", "parchment", "dark"]:
		if ResourceLoader.exists(base + "/%s_theme.tres" % n): THEMES.append(n)
	build()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode >= KEY_1 and e.keycode <= KEY_4:
		show_theme(min(e.keycode - KEY_1, THEMES.size() - 1))

func show_theme(i: int) -> void:
	current = i
	for c in get_children(): c.queue_free()
	await get_tree().process_frame
	build()

func btn_style(color: String, state: String) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(base.get_base_dir() + "/PNG/4x/%s/button_%s_%s.png" % [THEMES[current], color, state])
	s.texture_margin_left = 16; s.texture_margin_right = 16; s.texture_margin_top = 16; s.texture_margin_bottom = 24
	s.content_margin_left = 24; s.content_margin_right = 24
	s.content_margin_top = 14 if state == "pressed" else 8
	s.content_margin_bottom = 8 if state == "pressed" else 14
	return s

func color_button(text: String, color: String) -> Button:
	var b := Button.new()
	b.text = text
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, btn_style(color, st))
	return b

func icon(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(base.get_base_dir() + "/PNG/4x/icons/%s.png" % name)
	t.stretch_mode = TextureRect.STRETCH_KEEP
	return t

func build() -> void:
	theme = load(base + "/%s_theme.tres" % THEMES[current])
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.09, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	center.add_child(row)

	var menu := PanelContainer.new()
	menu.custom_minimum_size = Vector2(420, 0)
	row.add_child(menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	menu.add_child(v)
	var title := Label.new()
	title.text = "TINY PIXEL UI · " + THEMES[current].to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	v.add_child(title)
	v.add_child(color_button("Play", "green"))
	v.add_child(color_button("Options", "blue"))
	var b := Button.new(); b.text = "Credits"; v.add_child(b)
	v.add_child(color_button("Quit", "red"))
	var off := Button.new(); off.text = "Locked"; off.disabled = true; v.add_child(off)

	var opts := TabContainer.new()
	opts.custom_minimum_size = Vector2(460, 400)
	row.add_child(opts)
	var o := VBoxContainer.new(); o.name = "Settings"
	o.add_theme_constant_override("separation", 8)
	opts.add_child(o)
	var hb := VBoxContainer.new(); hb.name = "Hero"; opts.add_child(hb)
	var cb := CheckBox.new(); cb.text = "Fullscreen"; cb.button_pressed = true; o.add_child(cb)
	var cb2 := CheckBox.new(); cb2.text = "Show damage numbers"; o.add_child(cb2)
	var tg := CheckButton.new(); tg.text = "Music"; tg.button_pressed = true; o.add_child(tg)
	var sl := HSlider.new(); sl.value = 65; o.add_child(sl)
	var pb := ProgressBar.new(); pb.value = 70; pb.custom_minimum_size = Vector2(0, 40); o.add_child(pb)
	var icons := HBoxContainer.new(); icons.add_theme_constant_override("separation", 10); o.add_child(icons)
	for n in ["heart", "coin", "star", "settings", "sound_on"]:
		if ResourceLoader.exists(base.get_base_dir() + "/PNG/4x/icons/%s.png" % n): icons.add_child(icon(n))
	var le := LineEdit.new(); le.text = "Sir Pixel"; hb.add_child(le)
