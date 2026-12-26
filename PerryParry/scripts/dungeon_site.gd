extends Node2D

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const Catalog := preload("res://PerryParry/scripts/enemy_loadouts.gd")
const Atlas := preload("res://PerryParry/assets/tiles/Dungeon/free D.png")
const Coin := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/coin.png")
const Heart := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/heart.png")
const Star := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/star.png")
const TITLES := {"merchant":"Merchant", "ember":"Ember shrine", "stone":"Stone shrine"}
const COLORS := {"merchant":Color("ffdb70"), "ember":Color("ff985b"), "stone":Color("81e9fc")}
const COST := {"heal":3, "full":15, "intro":3, "reroll":10, "parry":25, "player":30, "hp":35, "item":20}
const STOCK := [WeaponStats.Rarity.RARE, WeaponStats.Rarity.EPIC, WeaponStats.Rarity.LEGENDARY]
const REACH := 58.0
const PROMPT_HOME := Vector2(-112, -50)

var kind: String
var room_id: Vector2i
var shop_id := ""
var sold: Dictionary
var item: WeaponStats
var player
var nearby := false
var guarded := true
var dialog: CanvasLayer
var status: Label
var comparison: Label
var choices := {}
@onready var prompt := Label.new()

func _ready() -> void:
	add_to_group("DungeonSites")
	texture_filter = TEXTURE_FILTER_NEAREST
	player = get_tree().get_first_node_in_group("Player")
	var color: Color = COLORS[kind]
	var items := preload("res://PerryParry/scripts/dungeon_pack.gd").sheet("items")
	if kind == "merchant":
		var run := UpgradeManager.dungeon
		sold = run.get_or_add("sold", {}) if shop_id.is_empty() else run.get_or_add("shop_sales", {}).get_or_add(shop_id, {})
		var pool: Array = Catalog.pools[STOCK[UpgradeManager.depth - 1]]
		var key := hash([run.get("seed", 0), room_id if shop_id.is_empty() else shop_id])
		item = pool[posmod(key, pool.size())]
		_sprite(preload("res://PerryParry/assets/Extra/Bever.png"), Vector2(0,-9))
		if items:
			_tile(Rect2(32,128,64,32), Vector2(0,10), items)
			_tile(Rect2(192,64,32,32), Vector2(-17,1), items)
			_tile(Rect2(96,64,32,32), Vector2(14,0), items)
		else:
			_tile(Rect2(288,256,32,32), Vector2(-8,5))
			_tile(Rect2(320,192,32,32), Vector2(13,4))
	elif items:
		_tile(Rect2(0,64,64,32), Vector2(0,4), items)
		_tile(Rect2(128 if kind == "stone" else 160,64,32,32), Vector2(0,-5), items)
		for side in [-1,1]:
			_tile(Rect2(128,160,32,32), Vector2(19*side,-8), items)
	else:
		_tile(Rect2(224,256,32,32), Vector2.ZERO)
		_tile(Rect2(320,256,32,32), Vector2(-19,2))
		_tile(Rect2(320,256,32,32), Vector2(19,2))
	var emblem := _sprite(Coin if kind == "merchant" else Star, Vector2(0,-25))
	emblem.modulate = color
	var bob := create_tween().set_loops()
	bob.tween_property(emblem,"position:y",-29,0.65)
	bob.tween_property(emblem,"position:y",-25,0.65)
	prompt.position = PROMPT_HOME
	prompt.size.x = 224
	prompt.z_index = 6
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 11)
	prompt.add_theme_constant_override("outline_size", 3)
	prompt.modulate = color
	add_child(prompt)
	SettingsManager.bindings_changed.connect(refresh)
	if player and player.touch: player.touch.mode_changed.connect(refresh)
	refresh()

func _sprite(texture: Texture2D, point: Vector2) -> Sprite2D:
	var icon := Sprite2D.new()
	icon.texture = texture
	icon.position = point
	add_child(icon)
	return icon

func _tile(rect: Rect2, point: Vector2, texture: Texture2D = Atlas) -> void:
	var icon := _sprite(texture, point)
	icon.region_enabled = true
	icon.region_rect = rect

func spent() -> bool:
	return sold.size() == COST.size() if kind == "merchant" else UpgradeManager.dungeon.blessings.has(kind)

func _price(id: String) -> int:
	var price: int = COST[id] * UpgradeManager.depth if id == "item" else COST[id]
	return ceili(price * 1.5) if "Expensive Supplies" in UpgradeManager.rules.mods else price

func refresh() -> void:
	prompt.text = TITLES[kind].to_upper()
	if spent():
		prompt.text += "   /   " + ("SOLD OUT" if kind == "merchant" else "USED")
		modulate = Color("9692a9")
	elif guarded:
		prompt.text += "   /   GUARDED"
	elif nearby:
		var keys := InputMap.action_get_events("E")
		if player.touch.active:
			prompt.text = "[USE]  " + prompt.text
		elif not keys.is_empty():
			var key := keys[0].as_text().replace(" - Physical","").replace(" (Physical)","")
			prompt.text = "[%s]  %s" % [key, prompt.text]

func _in_reach() -> bool:
	if not is_instance_valid(player) or player.health <= 0 or player.global_position.distance_to(global_position) > REACH:
		return false
	return player.parry_path_is_clear(player.global_position, global_position)

func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	# Always test the original position so the label stays put until clear.
	var home := Rect2(PROMPT_HOME, prompt.size)
	var bar: Control = player.world_health if is_instance_valid(player) else null
	var obstructed := bar != null and bar.visible and (global_transform * home).grow(3).intersects(bar.get_global_rect())
	prompt.position.y = 26.0 if obstructed else PROMPT_HOME.y
	var close := _in_reach()
	if nearby != close:
		nearby = close
		refresh()

func _input(event: InputEvent) -> void:
	if is_instance_valid(dialog) and dialog.visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close_menu()

func _unhandled_input(event: InputEvent) -> void:
	if not get_tree().paused and event.is_action_pressed("E") and not guarded and not spent() and _in_reach():
		if player.weapon_inventory.slots.has(null):
			for pickup in get_tree().get_nodes_in_group("FloorWeapons"):
				if pickup.is_player_near:
					return
		get_viewport().set_input_as_handled()
		open()

func _label(parent: Node, text: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = tint
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label

func open() -> void:
	if guarded or spent() or get_tree().paused or is_instance_valid(dialog) or not _in_reach() or player.upgrade_in_progress:
		return
	dialog = CanvasLayer.new()
	dialog.layer = 40
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(dialog)
	var veil := ColorRect.new()
	veil.color = Color("100c1bdd")
	dialog.add_child(veil)
	Style.theme_for(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var frame := Style.box(Style.PANEL, Color.WHITE)
	frame.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", frame)
	panel.texture_filter = TEXTURE_FILTER_NEAREST
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_label(column, TITLES[kind].to_upper(), 32, COLORS[kind])
	status = _label(column, "", 19, Color("ffe19a"))
	choices.clear()
	match kind:
		"merchant":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 10)
			column.add_child(grid)
			_offer(grid,"heal","Recover 15 HP",Heart)
			_offer(grid,"full","Full heal",Heart)
			_offer(grid,"intro","First reroll",Star)
			_offer(grid,"reroll","Extra reroll",Star)
			_offer(grid,"parry","Parry level",Star)
			_offer(grid,"player","Player level",Star)
			_offer(grid,"hp","+10 max HP",Heart)
			var rarity: String = WeaponStats.Rarity.keys()[item.rarity].capitalize()
			_offer(grid,"item",rarity + "   /   " + item.weapon_name,item.weapon_texture)
		"ember":
			_offer(column,"power","+20%% damage   /   -%d max HP this run" % _pact_cost(),preload("res://PerryParry/assets/Icons/AttackDmg.png"))
			_offer(column,"mend","Recover 40 HP",Heart)
		"stone":
			_offer(column,"armor","+4 armor   /   -10% speed this run",preload("res://PerryParry/assets/Icons/armor.png"))
			_offer(column,"fortune","Receive 12 coins",Coin)
	comparison = _label(column,"",16,Style.CYAN)
	comparison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comparison.custom_minimum_size.y = 40
	var leave := Button.new()
	leave.name = "Leave"
	leave.text = "Leave"
	leave.custom_minimum_size.y = 42
	Style.action(leave,false)
	leave.pressed.connect(close_menu)
	column.add_child(leave)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_update_offers()
	get_tree().paused = true
	_focus_available(leave)

func _focus_available(leave: Button) -> void:
	comparison.text = ""
	for button: Button in choices.values():
		if not button.disabled:
			button.grab_focus()
			_describe(choices.find_key(button))
			return
	leave.grab_focus()

func _offer(column: Control, id: String, title: String, icon: Texture2D) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(370 if kind == "merchant" else 496,54)
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 34)
	button.text = title
	if id in COST:
		button.text += "   /   %d coins" % _price(id)
	button.set_meta("caption",button.text)
	button.mouse_entered.connect(_describe.bind(id))
	button.focus_entered.connect(_describe.bind(id))
	button.pressed.connect(choose.bind(id))
	column.add_child(button)
	choices[id] = button

func _weapon_line(stats: WeaponStats) -> String:
	if not stats: return "Empty"
	return "%s   /   %d x %d damage   /   %.1f per sec   /   %d rounds" % [
		stats.weapon_name,stats.damage,stats.number_of_projectiles,stats.fire_rate,stats.magazine_size]

func _describe(id: String) -> void:
	if not is_instance_valid(comparison): return
	var reason := _reason(id)
	comparison.modulate = Style.CYAN if reason.is_empty() else Color("ffad8f")
	if id == "item" and reason != "Sold":
		var inv = player.weapon_inventory
		comparison.text = "Shop   " + _weapon_line(item) + "\nEquipped   " + _weapon_line(inv.slots[inv.equipped_slot])
	elif not reason.is_empty():
		comparison.text = reason
	elif kind == "merchant":
		comparison.text = "After purchase   /   %d coins left" % (UpgradeManager.coins - _price(id))
	else:
		comparison.text = "This pact lasts for the run." if id in ["power","armor"] else "Immediate reward. The shrine closes after your choice."

func _pact_cost() -> int:
	return roundi(20 * player.combat_stats.max_health_multiplier)

func _reason(id: String) -> String:
	if id in COST:
		if sold.has(id):
			return "Sold"
		if id == "reroll" and not sold.has("intro"):
			return "Buy the first reroll first"
		if UpgradeManager.coins < _price(id):
			return "Not enough coins"
	if id in ["heal","full","mend"] and player.health >= player.max_health:
		return "Full health"
	if id == "power" and player.max_health <= _pact_cost():
		return "Need over %d max HP" % _pact_cost()
	if id == "item" and not player.weapon_inventory.slots.has(null):
		return "Inventory full"
	return ""

func _update_offers() -> void:
	status.text = "%d coins     /     %d of %d HP" % [UpgradeManager.coins, player.health, player.max_health]
	if kind != "merchant":
		status.text += "     /     Choose one"
	for id in choices:
		var button: Button = choices[id]
		var reason := _reason(id)
		Style.action(button, reason.is_empty())
		button.text = button.get_meta("caption")
		button.disabled = not reason.is_empty()
		button.tooltip_text = reason
		if reason == "Sold":
			button.text = "Sold   /   " + str(button.get_meta("caption")).get_slice("   /   ",0)
		elif reason == "Not enough coins":
			button.text += "   /   %d short" % (_price(id) - UpgradeManager.coins)
			button.add_theme_font_size_override("font_size",16)
			button.add_theme_color_override("font_disabled_color",Color("ffb09f"))
		elif reason == "Full health":
			button.text = "Full health"
		elif reason == "Buy the first reroll first":
			button.text = "Requires first reroll"
		elif reason == "Inventory full":
			button.text = item.weapon_name + "   /   Free a slot first"
		elif reason.begins_with("Need over"):
			button.text = "Damage pact   /   " + reason

func choose(id: String) -> void:
	if not is_instance_valid(dialog) or not dialog.visible or guarded or spent() or id not in choices or not _in_reach() or not _reason(id).is_empty():
		return
	var run := UpgradeManager.dungeon
	if id == "item" and not player.pick_up_weapon(item):
		return
	if kind == "merchant":
		sold[id] = true
		UpgradeManager.coins -= _price(id)
	else:
		run.blessings[kind] = id
	match id:
		"heal": player.heal(15)
		"full": player.heal(player.max_health)
		"intro", "reroll": UpgradeManager.rerolls_remaining += 1
		"hp":
			UpgradeManager.purchased_hp += 10
			player.rebuild_stats()
		"mend": player.heal(40)
		"fortune": UpgradeManager.coins += 12
		"power", "armor": player.rebuild_stats()
	refresh()
	if shop_id.is_empty():
		get_parent().map_panel.queue_redraw()
	if id in ["player", "parry"]:
		close_menu()
		player.grant_free_level(id == "parry")
	elif spent():
		close_menu()
	else:
		_update_offers()
		_focus_available(dialog.find_child("Leave",true,false))

func close_menu() -> void:
	if not is_instance_valid(dialog) or not dialog.visible:
		return
	dialog.hide()
	dialog.queue_free()
	process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false
