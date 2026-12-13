extends PanelContainer

@onready var ammo_icon = $MarginContainer/HBoxContainer/AmmoIcon
@onready var ammo_label = $MarginContainer/HBoxContainer/VBoxContainer/AmmoLabel
@onready var weapon_label = $MarginContainer/HBoxContainer/VBoxContainer/WeaponLabel
@onready var reload_indicator = $MarginContainer/HBoxContainer/ReloadingIndicator

var current_weapon = null

func _ready() -> void:
	preload("res://PerryParry/scripts/upgrade_skin.gd").panel(self)
	$MarginContainer.add_theme_constant_override("margin_left", 10)
	$MarginContainer.add_theme_constant_override("margin_right", 12)
	$MarginContainer.add_theme_constant_override("margin_top", 8)
	$MarginContainer.add_theme_constant_override("margin_bottom", 8)
	$MarginContainer/HBoxContainer.add_theme_constant_override("separation", 8)
	ammo_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ammo_icon.custom_minimum_size = Vector2(34,34)
	ammo_label.add_theme_font_size_override("font_size", 24)
	weapon_label.custom_minimum_size.x = 134

func set_weapon(weapon):
	
	if current_weapon and current_weapon.ammo_changed.is_connected(update_ammo):
		current_weapon.ammo_changed.disconnect(update_ammo)
		
	current_weapon = weapon

	if weapon == null:
		ammo_icon.texture = null
		weapon_label.text = "Unarmed"
		ammo_label.text = "--"
		return

	weapon_label.text = weapon.stats.weapon_name
	weapon_label.modulate = weapon.stats.rarity_color.lightened(0.6)
	ammo_icon.texture = weapon.stats.ammo_icon
	update_ammo(weapon.current_ammo, weapon.get_magazine_size())
	
	weapon.ammo_changed.connect(update_ammo)

func update_ammo(current:int, max_ammo:int):
	ammo_label.text = "%d / %d" % [current, max_ammo]
