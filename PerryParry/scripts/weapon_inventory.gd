extends Node
class_name WeaponInventory

signal inventory_changed
signal before_swap
signal equipped_weapon_changed

const MAX_SLOTS: int = 2

var slots: Array[Resource] = [null, null]
var runtime_states: Array[Dictionary] = [{}, {}]
var equipped_slot: int = 0

func restore_runtime(states: Array) -> void:
	for i in MAX_SLOTS:
		runtime_states[i] = states[i].duplicate() if slots[i] and i < states.size() else {}

func equip_weapon(stats: Resource, slot: int, runtime: Dictionary = {}) -> void:
	if slot < 0 or slot >= MAX_SLOTS:
		return
		
	slots[slot] = stats
	runtime_states[slot] = runtime.duplicate() if stats else {}
	inventory_changed.emit()
	
	if slot == equipped_slot:
		equipped_weapon_changed.emit()

func swap() -> void:
	before_swap.emit()
	equipped_slot = 1 - equipped_slot
	equipped_weapon_changed.emit()
