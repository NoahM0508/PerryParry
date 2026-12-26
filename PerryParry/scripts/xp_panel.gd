extends PanelContainer

@onready var player_bar = $MarginContainer/VBoxContainer/PlayerXPBar
@onready var parry_bar = $MarginContainer/VBoxContainer/ParryXPBar

var player
@onready var summary := Label.new()

func _ready() -> void:
	preload("res://PerryParry/scripts/upgrade_skin.gd").panel(self)

	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.custom_minimum_size.y = 34
	summary.add_theme_font_size_override("font_size", 18)
	summary.mouse_filter = MOUSE_FILTER_IGNORE
	summary.hide()
	add_child(summary)

func set_compact(compact: bool) -> void:
	$MarginContainer.visible = not compact
	summary.visible = compact

func update_summary() -> void:
	summary.text = "XP  Lv.%d   Parry  Lv.%d   +" % [player.player_level, player.parry_level]

func set_player(p):
	player = p

	update_player_xp()
	update_parry_xp()

	if not player.xp_changed.is_connected(update_player_xp):
		player.xp_changed.connect(update_player_xp.unbind(3))
		
	if player.has_signal("parry_xp_changed") and not player.parry_xp_changed.is_connected(update_parry_xp):
		player.parry_xp_changed.connect(update_parry_xp.unbind(3)) 

func update_player_xp():
	update_summary()
	player_bar.setup(
		"Player XP",
		player.player_level, 
		player.current_xp,
		player.xp_to_next_level,
	)

func update_parry_xp():
	update_summary()
	parry_bar.setup(
		"Parry XP",
		player.parry_level, 
		player.current_parry_xp,
		player.parry_xp_to_next,
	)
