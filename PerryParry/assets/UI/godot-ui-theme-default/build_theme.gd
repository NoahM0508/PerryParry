extends SceneTree

## Builds theme/gen_xia_theme.tres and records what it managed to load.

const MARGIN := 4.0
const UI := "res://ui"

func _stylebox(file: String, margin: float = MARGIN) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load("%s/%s" % [UI, file])
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb

func _init() -> void:
	var log := []
	var theme := Theme.new()

	var panel := _stylebox("panel.png")
	panel.content_margin_left = 16.0
	panel.content_margin_right = 16.0
	panel.content_margin_top = 16.0
	panel.content_margin_bottom = 16.0
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox("panel", "Panel", panel)

	theme.set_stylebox("normal", "Button", _stylebox("button-normal.png"))
	theme.set_stylebox("hover", "Button", _stylebox("button-hover.png"))
	theme.set_stylebox("pressed", "Button", _stylebox("button-pressed.png"))
	theme.set_stylebox("disabled", "Button", _stylebox("button-disabled.png"))
	theme.set_stylebox("focus", "Button", _stylebox("button-hover.png"))
	theme.set_color("font_color", "Button", Color(0.93, 0.91, 0.87))
	theme.set_color("font_hover_color", "Button", Color(1, 1, 1))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.53, 0.58))
	theme.set_font_size("font_size", "Button", 18)

	theme.set_stylebox("normal", "LineEdit", _stylebox("panel-inset.png"))
	theme.set_color("font_color", "LineEdit", Color(0.93, 0.91, 0.87))
	theme.set_font_size("font_size", "LineEdit", 18)

	theme.set_stylebox("background", "ProgressBar", _stylebox("panel-inset.png", 4.0))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.62, 0.20, 0.22)
	theme.set_stylebox("fill", "ProgressBar", fill)
	theme.set_color("font_color", "ProgressBar", Color(0.93, 0.91, 0.87))

	theme.set_color("font_color", "Label", Color(0.93, 0.91, 0.87))
	theme.set_font_size("font_size", "Label", 18)

	for kind in [["slot_normal", "slot-normal.png"], ["slot_empty", "slot-empty.png"],
			["slot_selected", "slot-selected.png"], ["slot_large", "slot-large.png"]]:
		theme.set_stylebox(kind[0], "PanelContainer", _stylebox(kind[1], 4.0))

	DirAccess.make_dir_recursive_absolute("res://theme")
	var err := ResourceSaver.save(theme, "res://theme/gen_xia_theme.tres")
	log.append("save result: %d" % err)
	var t2 = load("res://theme/gen_xia_theme.tres")
	log.append("reload ok: %s" % str(t2 != null))
	if t2 != null:
		var sb = t2.get_stylebox("panel", "PanelContainer")
		log.append("panel stylebox texture: %s" % (sb.texture.resource_path if sb is StyleBoxTexture and sb.texture else "NONE"))
	var f := FileAccess.open("res://_build-result.txt", FileAccess.WRITE)
	for l in log:
		f.store_line(l)
	f.close()
	quit(0)
