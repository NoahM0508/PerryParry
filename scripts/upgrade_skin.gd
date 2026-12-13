extends RefCounted

const STONE := "res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/stone/"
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

static func action(button: Button, primary: bool) -> void:
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 19)
	var color := "green" if primary else "gray"
	for state in ["normal", "pressed", "disabled", "hover"]:
		var texture := load(STONE + "button_" + color + "_" + state + ".png") as Texture2D
		var tint := Color.WHITE if primary else Color("c6c6ed")
		button.add_theme_stylebox_override(state, box(texture, tint))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = Color("ffe092")
	button.add_theme_stylebox_override("focus", focus)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key, Color("171429"))
	button.add_theme_color_override("font_disabled_color", Color("454052"))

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
	node.add_theme_stylebox_override("slider", box(preload(STONE + "slider_track.png"), Color.WHITE))
	node.add_theme_stylebox_override("grabber_area", box(BLUE, Color.WHITE))
	node.add_theme_stylebox_override("grabber_area_highlight", box(PURPLE, Color.WHITE))
	node.add_theme_icon_override("grabber", preload(STONE + "slider_knob_normal.png"))
	node.add_theme_icon_override("grabber_highlight", preload(STONE + "slider_knob_hover.png"))
