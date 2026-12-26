extends RefCounted
## One direct tap or hold at a time, independent of movement and combat fingers.
const DROP_SECONDS := 0.65
var origin: Vector2
var slot := -1
var weapon: Resource
var bounds: Rect2
var elapsed := 0.0
var xp: Control
var pickup: Node

static func screen_rect(node: Control) -> Rect2:
	return node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, node.size)

func begin(player, point: Vector2, unit: float) -> bool:
	origin = point
	var hud = player.hud
	if is_instance_valid(hud) and hud.visible:
		var panel = hud.inventory_panel
		if panel.is_visible_in_tree() and screen_rect(panel).has_point(point):
			var slots := [panel.slot1, panel.slot2]
			for i in slots.size():
				bounds = screen_rect(slots[i])
				if bounds.has_point(point):
					slot = i
					weapon = player.weapon_inventory.slots[i]
					break
			return true # Empty slots and gaps must not start a stick or shoot.
		if hud.xp_panel.is_visible_in_tree() and screen_rect(hud.xp_panel).has_point(point):
			xp = hud.xp_panel
			bounds = screen_rect(xp)
			return true
	var closest := INF
	for drop in player.get_tree().get_nodes_in_group("FloorWeapons"):
		if drop.player_ref != player or drop.is_queued_for_deletion() or not drop.is_visible_in_tree(): continue
		var distance := point.distance_to(drop.weapon_sprite.get_global_transform_with_canvas().origin)
		if distance > 36 * unit and not screen_rect(drop.rarity_label).has_point(point): continue
		if distance < closest:
			closest = distance
			pickup = drop
	return pickup != null

func contains(point: Vector2, unit: float) -> bool:
	return point.distance_to(origin) <= 16 * unit and (not bounds.has_area() or bounds.has_point(point))

func advance(player, delta: float) -> bool:
	if not weapon: return false
	elapsed += delta
	if elapsed < DROP_SECONDS: return false
	if player.weapon_inventory.slots[slot] == weapon:
		player.drop_weapon(slot)
	return true

func tap(player) -> void:
	if is_instance_valid(xp):
		SettingsManager.touch_xp_collapsed = not SettingsManager.touch_xp_collapsed
		xp.set_compact(SettingsManager.touch_xp_collapsed)
	elif is_instance_valid(pickup):
		if not pickup.try_pickup(player) and is_instance_valid(player.hud) and not player.weapon_inventory.slots.has(null):
			player.hud.show_banner_message("Inventory full  /  Hold a weapon to drop", Color.GOLD, 1.5)
	elif weapon and player.weapon_inventory.slots[slot] == weapon and slot != player.weapon_inventory.equipped_slot:
		player.weapon_inventory.swap()
