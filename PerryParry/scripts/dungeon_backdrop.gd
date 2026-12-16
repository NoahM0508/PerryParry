extends CanvasLayer

@onready var field := Control.new()
var layout_seed := 0
var pulse := 0.0

func _ready() -> void:
	layer = -50
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.draw.connect(_paint)
	field.resized.connect(field.queue_redraw)
	UpgradeManager.difficulty_changed.connect(_on_tier)

func _on_tier(_tier: int, progress: int) -> void:
	if progress == 0:
		pulse = 1.0

func _process(delta: float) -> void:
	if pulse > 0:
		pulse = maxf(0.0, pulse - delta * 1.5)
		field.queue_redraw()

func _paint() -> void:
	field.draw_rect(Rect2(Vector2.ZERO, field.size), Color("151320"))
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var font = preload("res://PerryParry/assets/Extra/BoldPixels.ttf")
	for y in range(12, int(field.size.y)+15, 26):
		for x in range(8, int(field.size.x), 32):
			if rng.randf() < 0.55:
				continue
			var glyph: String = ["+",".",":","/","#"][rng.randi_range(0,4)]
			var tint := Color("302941").lerp(Color("518389"), pulse * 0.5)
			field.draw_string(font, Vector2(x,y), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tint)
