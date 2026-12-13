extends PanelContainer

@onready var bar: TextureProgressBar = $MarginContainer/HBoxContainer/VBoxContainer/HealthBar
@onready var label: Label = $MarginContainer/HBoxContainer/VBoxContainer/Label

func _ready() -> void:
	var style = preload("res://PerryParry/scripts/upgrade_skin.gd")
	style.panel(self)
	style.meter(bar, style.RED, 146)
	var heart := $MarginContainer/HBoxContainer/HeartIcon
	heart.texture = preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/heart.png")
	heart.custom_minimum_size = Vector2(36,36)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	$MarginContainer/HBoxContainer/VBoxContainer.add_theme_constant_override("separation", 3)
	label.add_theme_font_size_override("font_size", 19)

func set_health(current:int, maximum:int):

	bar.max_value = maximum
	bar.value = current

	label.text = "%d / %d" % [current, maximum]
