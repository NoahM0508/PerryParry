extends Area2D

const Loadouts = preload("res://PerryParry/scripts/enemy_loadouts.gd")
const Drop = preload("res://PerryParry/scenes/floor_weapon.tscn")
var room_id: Vector2i
var grants_item := false
var guarded := false
var premium := false

func _ready() -> void:
	add_to_group("Treasure")
	if UpgradeManager.dungeon.opened.has(room_id):
		$Lid.position.y = -12
		modulate = Color("938da1")
	else:
		if guarded:
			modulate = Color("ff8275")
		elif premium:
			modulate = Color("ffda72")
		body_entered.connect(_open)

func unlock() -> void:
	guarded = false
	if UpgradeManager.dungeon.opened.has(room_id):
		return
	modulate = Color("ffda72")
	for body in get_overlapping_bodies():
		_open(body)

func _open(body: Node) -> void:
	if not body.is_in_group("Player") or UpgradeManager.dungeon.opened.has(room_id):
		return
	if guarded:
		body.hud.show_banner_message("DEFEAT THE GUARDS", Color("ff9985"), 1.4)
		return
	UpgradeManager.dungeon.opened[room_id] = true
	var fx := preload("res://PerryParry/scripts/pixel_fx.gd")
	fx.burst(self, global_position + Vector2.UP * 4, fx.SPARK, 30, Color("ffeaa8"), 0.32)
	create_tween().tween_property($Lid, "position:y", -12.0, 0.18).set_trans(Tween.TRANS_BACK)
	if grants_item:
		var drop = Drop.instantiate()
		var tier := UpgradeManager.get_current_ai_level()
		drop.stats = Loadouts.pick(maxi(9, tier) if premium else tier)
		drop.position = position
		get_parent().call_deferred("add_child", drop)
	else:
		body.gain_xp(75)
		body.hud.show_banner_message("+75 XP", Color.GOLD, 1.0)
