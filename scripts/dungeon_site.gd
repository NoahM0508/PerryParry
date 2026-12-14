extends Node2D

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const Catalog := preload("res://PerryParry/scripts/enemy_loadouts.gd")
const Atlas := preload("res://PerryParry/assets/tiles/Dungeon/free D.png")
const Coin := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/coin.png")
const Heart := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/heart.png")
const Star := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/star.png")
const TITLES := {"merchant":"Merchant", "ember":"Ember shrine", "stone":"Stone shrine"}
const COLORS := {"merchant":Color("ffdb70"), "ember":Color("ff985b"), "stone":Color("81e9fc")}
const COST := {"heal":6, "reroll":10, "item":18}
const REACH := 58.0

var kind: String
var room_id: Vector2i
var item: WeaponStats
var player
var nearby := false
var guarded := true
var dialog: CanvasLayer
var status: Label
var choices := {}
@onready var prompt := Label.new()

func _ready() -> void:
	add_to_group("DungeonSites")
	texture_filter = TEXTURE_FILTER_NEAREST
	player = get_parent().perry
	var color: Color = COLORS[kind]
	if kind == "merchant":
		var pool: Array = Catalog.pools[WeaponStats.Rarity.RARE]
		item = pool[posmod(hash([UpgradeManager.dungeon.seed, room_id]), pool.size())]
		_sprite(preload("res://PerryParry/assets/Extra/Bever.png"), Vector2(0,-9))
		_tile(Rect2(288,256,32,32), Vector2(-8,5))
		_tile(Rect2(320,192,32,32), Vector2(13,4))
	else:
		_tile(Rect2(224,256,32,32), Vector2.ZERO)
		_tile(Rect2(320,256,32,32), Vector2(-19,2))
		_tile(Rect2(320,256,32,32), Vector2(19,2))
	var emblem := _sprite(Coin if kind == "merchant" else Star, Vector2(0,-25))
	emblem.modulate = color
	var bob := create_tween().set_loops()
	bob.tween_property(emblem,"position:y",-29,0.65)
	bob.tween_property(emblem,"position:y",-25,0.65)
	prompt.position = Vector2(-112,-50)
	prompt.size.x = 224
	prompt.z_index = 6
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 11)
	prompt.add_theme_constant_override("outline_size", 3)
	prompt.modulate = color
	add_child(prompt)
	SettingsManager.bindings_changed.connect(refresh)
	refresh()

func _sprite(texture: Texture2D, point: Vector2) -> Sprite2D:
	var icon := Sprite2D.new()
	icon.texture = texture
	icon.position = point
	add_child(icon)
	return icon

func _tile(rect: Rect2, point: Vector2) -> void:
	var icon := _sprite(Atlas, point)
	icon.region_enabled = true
	icon.region_rect = rect

func spent() -> bool:
	var run := UpgradeManager.dungeon
	return run.sold.size() == COST.size() if kind == "merchant" else run.blessings.has(kind)

func refresh() -> void:
	prompt.text = TITLES[kind].to_upper()
	if spent():
		prompt.text += "   /   " + ("SOLD OUT" if kind == "merchant" else "USED")
		modulate = Color("9692a9")
	elif guarded:
		prompt.text += "   /   GUARDED"
	elif nearby:
		var keys := InputMap.action_get_events("E")
		if not keys.is_empty():
			var key := keys[0].as_text().replace(" - Physical","").replace(" (Physical)","")
			prompt.text = "[%s]  %s" % [key, prompt.text]

func _in_reach() -> bool:
	if not is_instance_valid(player) or player.health <= 0 or player.global_position.distance_to(global_position) > REACH:
		return false
	return player.parry_path_is_clear(player.global_position, global_position)

func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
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
	if guarded or spent() or get_tree().paused or is_instance_valid(dialog) or not _in_reach():
		return
	dialog = CanvasLayer.new()
	dialog.layer = 40
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(dialog)
	var veil := ColorRect.new()
	veil.color = Color("100c1bdd")
	dialog.add_child(veil)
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
			_offer(column,"heal","Recover 30 HP",Heart)
			_offer(column,"reroll","One upgrade reroll",Star)
			_offer(column,"item","Rare   /   " + item.weapon_name,item.weapon_texture)
		"ember":
			_offer(column,"power","+20% damage this run   /   Pay 20 HP",preload("res://PerryParry/assets/Icons/AttackDmg.png"))
			_offer(column,"mend","Recover 40 HP",Heart)
		"stone":
			_offer(column,"armor","+4 armor   /   -10% speed this run",preload("res://PerryParry/assets/Icons/armor.png"))
			_offer(column,"fortune","Receive 12 coins",Coin)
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
	leave.grab_focus()

func _offer(column: Control, id: String, title: String, icon: Texture2D) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(496,54)
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 34)
	button.text = title
	if id in COST:
		button.text += "     /     %d coins" % COST[id]
	button.pressed.connect(choose.bind(id))
	column.add_child(button)
	choices[id] = button

func _reason(id: String) -> String:
	if id in COST:
		if UpgradeManager.dungeon.sold.has(id):
			return "Sold"
		if UpgradeManager.coins < COST[id]:
			return "Not enough coins"
	if id in ["heal","mend"] and player.health >= player.max_health:
		return "Full health"
	if id == "power" and player.health <= 20:
		return "Need over 20 HP"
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
		button.disabled = not reason.is_empty()
		button.tooltip_text = reason
		if reason == "Sold":
			button.text = "Sold"
		elif reason == "Inventory full":
			button.text = item.weapon_name + "   /   Free a slot first"
		elif reason == "Full health":
			button.text = "Full health"
		elif reason == "Need over 20 HP":
			button.text = "Damage pact   /   Need over 20 HP"

func choose(id: String) -> void:
	if not is_instance_valid(dialog) or not dialog.visible or guarded or spent() or id not in choices or not _in_reach() or not _reason(id).is_empty():
		return
	var run := UpgradeManager.dungeon
	if id == "item" and not player.pick_up_weapon(item):
		return
	if kind == "merchant":
		run.sold[id] = true
		UpgradeManager.coins -= COST[id]
	else:
		run.blessings[kind] = id
	match id:
		"heal": player.heal(30)
		"reroll": UpgradeManager.rerolls_remaining += 1
		"mend": player.heal(40)
		"fortune": UpgradeManager.coins += 12
		"power":
			player.health -= 20
			player.rebuild_stats()
		"armor": player.rebuild_stats()
	refresh()
	get_parent().map_panel.queue_redraw()
	if spent():
		close_menu()
	else:
		_update_offers()
		dialog.find_child("Leave",true,false).grab_focus()

func close_menu() -> void:
	if not is_instance_valid(dialog) or not dialog.visible:
		return
	dialog.hide()
	dialog.queue_free()
	process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false
