extends Node2D
class_name WeaponHolder

signal weapon_changed(new_weapon: Node2D)

@export var weapon_socket: NodePath = NodePath(".")
@export var master_weapon_scene: PackedScene

@onready var inventory: WeaponInventory = $"../WeaponInventory"

var current_weapon: Node2D
var owner_character

func initialize(character) -> void:
	owner_character = character
	inventory.before_swap.connect(_store_active_runtime)
	inventory.equipped_weapon_changed.connect(_on_equipped_weapon_changed)
	_on_equipped_weapon_changed() # Instantly spawn starting weapon

func _store_active_runtime() -> void:
	if current_weapon:
		inventory.runtime_states[inventory.equipped_slot] = current_weapon.snapshot_runtime()

func snapshot_runtime() -> Array:
	_store_active_runtime()
	return inventory.runtime_states.duplicate(true)

func _on_equipped_weapon_changed() -> void:
	var slot := inventory.equipped_slot
	update_weapon(inventory.slots[slot], inventory.runtime_states[slot])

func update_weapon(stats: Resource, runtime: Dictionary = {}) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	current_weapon = null

	if stats == null:
		weapon_changed.emit(null)
		return
		
	if master_weapon_scene:
		current_weapon = master_weapon_scene.instantiate()
		current_weapon.stats = stats 
		current_weapon.wielder = owner_character
		add_child(current_weapon)
		current_weapon.restore_runtime(runtime)
		
		current_weapon.position = Vector2.ZERO
		current_weapon.rotation = 0
		
		weapon_changed.emit(current_weapon)

func fire() -> void:
	if current_weapon and current_weapon.has_method("fire_weapon"):
		if current_weapon.aim_at_cursor:
			current_weapon.aim_at_point(current_weapon.cursor_target())
		current_weapon.fire_weapon(current_weapon.aim_direction, owner_character)

func reload() -> void:
	if current_weapon and current_weapon.has_method("reload"):
		current_weapon.reload()

func get_weapon() -> Node2D:
	return current_weapon
