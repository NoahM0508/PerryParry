extends PanelContainer

@onready var ammo_icon = $MarginContainer/HBoxContainer/AmmoIcon
@onready var ammo_label = $MarginContainer/HBoxContainer/VBoxContainer/AmmoLabel
@onready var weapon_label = $MarginContainer/HBoxContainer/VBoxContainer/WeaponLabel
@onready var reload_indicator = $MarginContainer/HBoxContainer/ReloadingIndicator

var current_weapon = null
@onready var rounds := TextureProgressBar.new()
const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")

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
	weapon_label.add_theme_font_size_override("font_size",16)
	Style.meter(rounds,Style.BLUE,134)
	rounds.custom_minimum_size.y = 8
	ammo_label.get_parent().add_child(rounds)
	rounds.max_value = 1.0

func _process(_delta: float) -> void:
	if not is_instance_valid(current_weapon): return
	var gun = current_weapon
	if gun.is_reloading and gun.reload_timer:
		rounds.texture_progress = Style.PURPLE
		rounds.value = 1.0 - gun.reload_timer.time_left / maxf(0.001,gun.reload_timer.wait_time)
		ammo_label.text = "Reload   %d%%" % floori(rounds.value * 100)
		ammo_label.modulate = Color("e9b4ff")
	elif rounds.texture_progress == Style.PURPLE:
		update_ammo(gun.current_ammo,gun.get_magazine_size())

func set_weapon(weapon):
	
	if is_instance_valid(current_weapon) and current_weapon.ammo_changed.is_connected(update_ammo):
		current_weapon.ammo_changed.disconnect(update_ammo)
		
	current_weapon = weapon

	if weapon == null:
		ammo_icon.texture = null
		weapon_label.text = "Unarmed"
		ammo_label.text = "--"
		rounds.value = 0
		return

	weapon_label.text = weapon.stats.weapon_name
	weapon_label.modulate = weapon.stats.rarity_color.lightened(0.6)
	ammo_icon.texture = weapon.stats.ammo_icon
	update_ammo(weapon.current_ammo, weapon.get_magazine_size())
	
	weapon.ammo_changed.connect(update_ammo)

func update_ammo(current:int, max_ammo:int):
	var low := current <= maxi(1,floori(max_ammo * 0.2))
	rounds.texture_progress = Style.RED if low else Style.BLUE
	rounds.value = float(current) / maxi(1,max_ammo)
	ammo_label.modulate = Color("ffad8f") if low else Color.WHITE
	ammo_label.text = "%d / %d" % [current, max_ammo]
