extends PanelContainer

@onready var weapon_sprite = $MarginContainer/VBoxContainer/WeaponFrame/WeaponSprite
@onready var weapon_name = $MarginContainer/VBoxContainer/WeaponLabel
@onready var ammo_label = $MarginContainer/VBoxContainer/AmmoLabel
@onready var equipped_border = $MarginContainer/VBoxContainer/WeaponFrame/EquippedGlow
@onready var reload_overlay = $MarginContainer/VBoxContainer/WeaponFrame/ReloadOverlay

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
var sparkle := 0.0
var grade := 0
var tint := Color.WHITE

func _ready() -> void:
	weapon_name.hide()
	ammo_label.hide()
	weapon_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	weapon_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	weapon_sprite.get_parent().custom_minimum_size = Vector2(68,68)
	weapon_sprite.get_parent().add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	equipped_border.draw.connect(_glints)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("72ffe2")
	reload_overlay.add_theme_stylebox_override("fill", fill)

func _process(delta: float) -> void:
	if equipped_border.visible and grade >= 2:
		sparkle = fmod(sparkle + delta * (0.38 + grade * 0.07), 1.0)
		equipped_border.queue_redraw()

func _glints() -> void:
	var bounds: Vector2 = equipped_border.size
	equipped_border.draw_rect(Rect2(4, bounds.y - 6, bounds.x - 8, 3), Style.GOLD)
	equipped_border.draw_rect(Rect2(Vector2.ONE, bounds - Vector2(2,2)), tint, false, 2)
	for i in range(grade - 1):
		var phase := fmod(sparkle + i * 0.39, 1.0)
		var pos := Vector2(8 + (i*29) % int(maxf(1,bounds.x-16)), 14 if i%2 == 0 else bounds.y - 16)
		var radius := roundf(4.0 * sin(phase * PI))
		if radius > 0:
			for axis in [Vector2.RIGHT,Vector2.DOWN]:
				equipped_border.draw_line(pos-axis*radius, pos+axis*radius, tint, 2)

func show_reload(progress: float) -> void:
	reload_overlay.visible = progress >= 0
	if reload_overlay.visible:
		reload_overlay.value = progress

func set_empty():
	show_reload(-1)
	if weapon_sprite:
		weapon_sprite.texture = null
		weapon_sprite.visible = false
	if weapon_name:
		weapon_name.text = "Empty"
	if ammo_label:
		ammo_label.text = "--"
	if equipped_border:
		equipped_border.visible = false
	add_theme_stylebox_override("panel", Style.box(Style.SLOT, Color("aca5bd")))

func setup(stats: WeaponStats, equipped: bool):
	if stats == null:
		set_empty()
		return

	if weapon_sprite:
		weapon_sprite.texture = stats.weapon_texture
		weapon_sprite.visible = true

	if weapon_name:
		weapon_name.text = stats.weapon_name

	if equipped_border:
		grade = stats.rarity
		tint = stats.rarity_color.lightened(0.5)
		equipped_border.visible = equipped
		equipped_border.queue_redraw()

	var frame := Style.SELECTED if equipped else Style.SLOT
	add_theme_stylebox_override("panel", Style.box(frame, Color.WHITE if equipped else tint.darkened(0.18)))
