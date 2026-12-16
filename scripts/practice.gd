extends Node2D

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const Gear := preload("res://PerryParry/scripts/enemy_loadouts.gd")
const SHOT := preload("res://PerryParry/scenes/Pistol_Projectile.tscn")
const INTERVALS := [1.8, 1.0, 0.6, 0.0]
const TEMPOS := ["Slow", "Steady", "Fast", "Off"]
@onready var hero = $Perry
@onready var tiles: TileMapLayer = $Geometry/Tiles
@onready var dummy := preload("res://PerryParry/scenes/test_dummy.tscn").instantiate()
var tempo := 0
var elapsed := 0.0
var controls := GridContainer.new()

func _ready() -> void:
	UpgradeManager.rules.mode = "Practice"
	UpgradeManager.records.begin(UpgradeManager.BUILDS[UpgradeManager.build_index], 0, true)
	UpgradeManager.rerolls_remaining = 99
	for x in range(-1, 19):
		for y in range(-1, 13):
			var tile := Vector2i(6,3) if x in [-1,18] or y in [-1,12] else Vector2i(1 + posmod(x,2),2)
			tiles.set_cell(Vector2i(x,y), 0, tile)
	hero.position = Vector2(196, 192)
	hero.add_to_group("PracticePlayer")
	var camera := hero.get_node("Camera2D") as Camera2D
	camera.set_meta("base_zoom", Vector2.ONE * 1.8)
	camera.zoom = Vector2.ONE * 1.8 * SettingsManager.values.Zoom / 100.0
	camera.reset_smoothing()
	dummy.position = Vector2(396,192)
	dummy.scale = Vector2.ONE * 0.62
	add_child(dummy)
	var label := dummy.get_node("DamageLabel") as Label
	label.position = Vector2(-100, -96)
	label.size.x = 200
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Style.FONT)
	label.add_theme_constant_override("outline_size", 4)
	hero.hud.get_node("%DifficultyBar").hide()
	var tools := CanvasLayer.new()
	tools.layer = 8
	add_child(tools)
	hero.hud.visibility_changed.connect(func(): tools.visible = hero.hud.visible)
	var center := CenterContainer.new()
	tools.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 12
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.columns = 3
	center.add_child(controls)
	var gear := MenuButton.new()
	gear.flat = false
	gear.custom_minimum_size = Vector2(112, 36)
	gear.focus_mode = Control.FOCUS_NONE
	gear.text = "Equipment"
	Style.action(gear, false)
	controls.add_child(gear)
	for item in Gear.CATALOG:
		gear.get_popup().add_item(item.weapon_name)
	gear.get_popup().index_pressed.connect(equip)
	gear.get_popup().about_to_popup.connect(func(): hero.set_physics_process(false))
	gear.get_popup().popup_hide.connect(func(): hero.set_physics_process(true))
	var pace := _action("Shots: Slow")
	pace.pressed.connect(func():
		tempo = (tempo + 1) % TEMPOS.size()
		pace.text = "Shots: " + TEMPOS[tempo]
		elapsed = 0.0)
	_action("+ Player").pressed.connect(hero.grant_free_level.bind(false))
	_action("+ Parry").pressed.connect(hero.grant_free_level.bind(true))
	_action("Reset").pressed.connect(reset)
	_action("Leave").pressed.connect($Perry/Camera2D/PauseMenu._on_quit_to_menu_button_pressed)

func _action(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(112, 36)
	button.focus_mode = Control.FOCUS_NONE
	Style.action(button, false)
	controls.add_child(button)
	return button

func equip(index: int) -> void:
	hero.weapon_inventory.equip_weapon(Gear.CATALOG[index], hero.weapon_inventory.equipped_slot)

func reset() -> void:
	UpgradeManager.reset_run_state()
	get_tree().reload_current_scene()

func _physics_process(delta: float) -> void:
	if INTERVALS[tempo] == 0.0:
		return
	elapsed += delta
	if elapsed < INTERVALS[tempo]:
		return
	elapsed = 0.0
	var shot := SHOT.instantiate()
	shot.position = dummy.position
	shot.direction = dummy.position.direction_to(hero.position)
	shot.rotation = shot.direction.angle()
	shot.shooter = dummy
	shot.damage = 10
	shot.speed = 175.0
	add_child(shot)
