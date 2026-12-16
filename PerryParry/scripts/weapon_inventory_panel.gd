extends PanelContainer

@onready var slot1 = $MarginContainer/HBoxContainer/Slot1
@onready var slot2 = $MarginContainer/HBoxContainer/Slot2

var inventory : WeaponInventory
var holder: WeaponHolder

func _process(_delta: float) -> void:
	if not is_instance_valid(holder):
		return
	var gun = holder.get_weapon()
	var progress := -1.0
	if is_instance_valid(gun) and gun.is_reloading and gun.reload_timer:
		progress = 1.0 - gun.reload_timer.time_left / gun.reload_timer.wait_time
	slot1.show_reload(progress if inventory.equipped_slot == 0 else -1.0)
	slot2.show_reload(progress if inventory.equipped_slot == 1 else -1.0)

func set_inventory(inv : WeaponInventory):
	$MarginContainer/HBoxContainer.add_theme_constant_override("separation", 6)

	inventory = inv

	update_slots()

	inventory.inventory_changed.connect(update_slots)
	inventory.equipped_weapon_changed.connect(update_slots)

func update_slots():

	slot1.setup(
		inventory.slots[0],
		inventory.equipped_slot == 0
	)

	slot2.setup(
		inventory.slots[1],
		inventory.equipped_slot == 1
	)
