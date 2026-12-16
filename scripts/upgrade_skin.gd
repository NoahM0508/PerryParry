extends RefCounted

const STONE := "res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/stone/"
const VERSION := "v0.5"
const ICONS := "res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/"
const DOWN := preload(ICONS + "arrow_down.png")
const UP := preload(ICONS + "arrow_up.png")
const GOLD := Color("ffe092")
const CYAN := Color("91ebef")
const PANEL := preload(STONE + "panel.png")
const SLOT := preload(STONE + "slot.png")
const SELECTED := preload(STONE + "slot_selected.png")
const RED := preload(STONE + "bar_fill_red.png")
const BLUE := preload(STONE + "bar_fill_blue.png")
const PURPLE := preload(STONE + "bar_fill_purple.png")
const TRACK := preload(STONE + "bar_frame.png")
const FONT := preload("res://PerryParry/assets/Extra/BoldPixels.ttf")

static func box(texture: Texture2D, tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_texture_margin(side, 7 if texture == PANEL else 4)
		style.set_content_margin(side, 4)
	return style

static func action(button: Button, primary: bool, danger := false) -> void:
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 19)
	var color := "red" if danger else ("green" if primary else "gray")
	for state in ["normal", "pressed", "disabled", "hover"]:
		var texture := load(STONE + "button_" + color + "_" + state + ".png") as Texture2D
		var tint := Color.WHITE if primary or danger else Color("c6c6ed")
		button.add_theme_stylebox_override(state, box(texture, tint))
	focus_ring(button)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key, Color("171429"))
	button.add_theme_color_override("font_disabled_color", Color("e2dbef"))

static func focus_ring(button: Control) -> void:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = GOLD
	button.add_theme_stylebox_override("focus", focus)

static func checkbox(button: CheckBox) -> void:
	focus_ring(button)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_icon_override("checked",preload(STONE + "checkbox_on.png"))
	button.add_theme_icon_override("unchecked",preload(STONE + "checkbox_off.png"))
	button.add_theme_icon_override("unchecked_disabled",preload(STONE + "checkbox_off.png"))
	button.add_theme_font_override("font",FONT)
	button.add_theme_constant_override("h_separation",8)
	for key in ["font_hover_color","font_focus_color"]:
		button.add_theme_color_override(key,GOLD)
	for key in ["font_pressed_color","font_hover_pressed_color"]:
		button.add_theme_color_override(key,CYAN)
	button.add_theme_color_override("font_disabled_color",Color("908ba3"))

static func theme_for(root: Control) -> void:
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pixel := Theme.new()
	pixel.default_font = FONT
	pixel.default_font_size = 18
	root.theme = pixel

static func dialog(window: AcceptDialog, destructive := false) -> void:
	var pixel := Theme.new()
	pixel.default_font = FONT
	pixel.default_font_size = 19
	var frame := box(PANEL,Color.WHITE)
	frame.set_content_margin_all(18)
	pixel.set_stylebox("panel","AcceptDialog",frame)
	pixel.set_stylebox("embedded_border","Window",box(SLOT,Color.WHITE))
	pixel.set_stylebox("embedded_unfocused_border","Window",box(SLOT,Color.WHITE))
	pixel.set_color("title_color","Window",GOLD)
	pixel.set_font("title_font","Window",FONT)
	pixel.set_font_size("title_font_size","Window",20)
	pixel.set_constant("buttons_separation","AcceptDialog",12)
	window.theme = pixel
	window.get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action(window.get_ok_button(),not destructive,destructive)
	window.get_ok_button().custom_minimum_size = Vector2(154,38)
	if window is ConfirmationDialog:
		action(window.get_cancel_button(),false)
		window.get_cancel_button().custom_minimum_size = Vector2(154,38)
		if destructive:
			window.visibility_changed.connect(func():
				if window.visible and window.is_inside_tree(): window.get_cancel_button().grab_focus())

static func plate(node: Control, margin := 10) -> void:
	var frame := box(PANEL,Color("ffffffef"))
	frame.set_content_margin_all(margin)
	node.add_theme_stylebox_override("panel",frame)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

static func meter(bar: TextureProgressBar, fill: Texture2D, width: int) -> void:
	bar.custom_minimum_size = Vector2(width, 16)
	bar.texture_under = TRACK
	bar.texture_over = null
	bar.texture_progress = fill
	bar.texture_progress_offset = Vector2(0, 0)
	bar.tint_under = Color.WHITE
	bar.tint_progress = Color.WHITE
	bar.nine_patch_stretch = true
	bar.stretch_margin_left = 2
	bar.stretch_margin_right = 2

static func panel(node: Control) -> void:
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.add_theme_stylebox_override("panel", box(PANEL, Color.WHITE))

static func slider(node: HSlider) -> void:
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_ring(node)
	node.add_theme_stylebox_override("slider", box(preload(STONE + "slider_track.png"), Color.WHITE))
	node.add_theme_stylebox_override("grabber_area", box(BLUE, Color.WHITE))
	node.add_theme_stylebox_override("grabber_area_highlight", box(PURPLE, Color.WHITE))
	node.add_theme_icon_override("grabber", preload(STONE + "slider_knob_normal.png"))
	node.add_theme_icon_override("grabber_highlight", preload(STONE + "slider_knob_hover.png"))
