extends Control

@onready var icon = $Icon
@onready var overlay = $CooldownOverlay
@onready var timer_label = $TimerLabel
const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")

func _ready() -> void:
	custom_minimum_size = Vector2(44,44)
	icon.scale = Vector2.ONE
	icon.custom_minimum_size = Vector2.ZERO
	icon.position = Vector2(7,7)
	icon.size = Vector2(30,30)
	overlay.nine_patch_stretch = true
	overlay.texture_under = Style.SLOT
	overlay.texture_over = null
	overlay.texture_progress = Style.SELECTED
	overlay.texture_progress_offset = Vector2.ZERO
	overlay.tint_under = Color.WHITE
	overlay.tint_progress = Color.WHITE
	overlay.step = 0.01
	for side in range(4):
		overlay.set_stretch_margin(side, 3)
	timer_label.label_settings = null
	timer_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_label.add_theme_constant_override("outline_size", 4)
	move_child(timer_label, -1)

func set_icon(texture: Texture2D) -> void:
	icon.texture = texture

func refresh(remaining: float, duration: float, active: bool) -> void:
	overlay.value = 1.0 - maxf(0, remaining) / maxf(duration, 0.01)
	overlay.tint_progress = Color("8cffed") if active else Color.WHITE
	icon.modulate = Color("716b86") if remaining > 0 and not active else Color.WHITE
	timer_label.text = "%.1f" % remaining if remaining > 0 and not active else ""
