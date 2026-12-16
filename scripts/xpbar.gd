extends PanelContainer

@onready var title = $MarginContainer/HBoxContainer/VBoxContainer/TopRow/Title
@onready var level = $MarginContainer/HBoxContainer/VBoxContainer/TopRow/Level
@onready var progress = $MarginContainer/HBoxContainer/VBoxContainer/Progress

func _ready() -> void:
	var style = preload("res://PerryParry/scripts/upgrade_skin.gd")
	var parry := name == "ParryXPBar"
	style.meter(progress, style.PURPLE if parry else style.BLUE, 188)
	for label in [title, level]:
		label.label_settings = null
		label.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level.modulate = Color("e9b4ff") if parry else Color("92e4ff")

func setup(
	bar_title:String,
	bar_level:int,
	current_xp:int,
	required_xp:int,
):
	title.text = bar_title + "   %d%%" % clampi(floori(100.0 * current_xp / maxf(required_xp,1)),0,100)
	level.text = "Lv.%d" % bar_level

	progress.max_value = required_xp
	progress.value = current_xp
