extends Area2D

# The data file containing all our modular stats and visuals
@export var stats: WeaponStats
var runtime_state: Dictionary = {}

@onready var weapon_sprite: Sprite2D = $WeaponSprite
@onready var rarity_label: Label = $RarityLabel
@onready var glow_particles: GPUParticles2D = $GlowParticles

var is_player_near: bool = false
var player_ref: Node = null

func _ready() -> void:
	set_process(false)
	add_to_group("FloorWeapons")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# Double-check that we actually received a weapon data file before trying to read it
	if stats != null:
		setup_visuals()
	else:
		printerr("Floor Weapon Error: Spawned without WeaponStats!")

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("E"):
		try_pickup(player_ref)

func try_pickup(player: Node) -> bool:
	if not is_player_near or not is_instance_valid(player) or player != player_ref or is_queued_for_deletion():
		return false
	if not player.pick_up_weapon(stats, runtime_state): return false
	queue_free()
	return true

func setup_visuals() -> void:
	if stats.weapon_texture:
		weapon_sprite.texture = stats.weapon_texture
		
	rarity_label.text = stats.weapon_name
	rarity_label.add_theme_color_override("font_color", stats.rarity_color)
	
	glow_particles.amount = 4 + 5 * stats.rarity
	glow_particles.modulate = stats.rarity_color.lightened(0.18)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("Player"):
		set_process(true)
		is_player_near = true
		rarity_label.show()
		player_ref = body

func _on_body_exited(body: Node) -> void:
	if body == player_ref:
		set_process(false)
		is_player_near = false
		rarity_label.hide()
		player_ref = null
