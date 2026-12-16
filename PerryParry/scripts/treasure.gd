extends Area2D

const Loadouts = preload("res://PerryParry/scripts/enemy_loadouts.gd")
const Drop = preload("res://PerryParry/scenes/floor_weapon.tscn")
enum Reward { WEAPON, PLAYER, PARRY, PURSE }
const VAULT_WEIGHTS := [[60,20,10,10], [40,30,20,10], [25,30,35,10]]
var is_vault := false
var room_id: Vector2i
var grants_item := false
var guarded := false
var premium := false
var frames := preload("res://PerryParry/scripts/dungeon_pack.gd").sheet("animations chest")

func _ready() -> void:
	# A guarded chest is also premium, even after unlock() clears its guard flag.
	is_vault = premium and not guarded
	add_to_group("Treasure")
	if frames:
		$Lid.hide()
		$Base.texture = frames
		$Base.position = Vector2.ZERO
		$Base.region_rect = Rect2(0,64 if is_vault else (0 if guarded else 32),32,32)
	if UpgradeManager.dungeon.opened.has(room_id):
		$Lid.position.y = -12
		if frames:
			$Base.region_rect.position.x = 96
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
	if frames:
		var opening := create_tween()
		for step in range(1,4):
			opening.tween_interval(0.07)
			opening.tween_callback(func(): $Base.region_rect.position.x = step * 32)
	else:
		create_tween().tween_property($Lid, "position:y", -12.0, 0.18).set_trans(Tween.TRANS_BACK)
	if is_vault:
		UpgradeManager.rules.vaults += 1
		_grant_vault(body)
	elif grants_item:
		var tier := UpgradeManager.get_current_ai_level()
		_drop(Loadouts.pick(maxi(9, tier) if premium else tier, UpgradeManager.rules.stream("treasure")))
	else:
		body.gain_xp(75)
		body.hud.show_banner_message("+75 XP", Color.GOLD, 1.0)

func _drop(stats: WeaponStats) -> void:
	var drop = Drop.instantiate()
	drop.stats = stats
	drop.position = position
	get_parent().call_deferred("add_child", drop)

func _weighted_index(weights: Array, roll: int) -> int:
	for i in weights.size():
		roll -= weights[i]
		if roll < 0:
			return i
	return weights.size() - 1

func _grant_vault(body: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([UpgradeManager.dungeon.seed, room_id, "vault"])
	var depth := UpgradeManager.depth
	var reward := _weighted_index(VAULT_WEIGHTS[depth - 1], rng.randi_range(0, 99))
	match reward:
		Reward.WEAPON:
			var weights: Array = Loadouts.WEIGHTS[8 if depth == 1 else 9]
			var pool: Array = Loadouts.pools[_weighted_index(weights, rng.randi_range(0, 999))]
			_drop(pool[rng.randi_range(0, pool.size() - 1)])
		Reward.PLAYER, Reward.PARRY:
			body.grant_free_level(reward == Reward.PARRY)
		Reward.PURSE:
			var coins := 10 * depth
			UpgradeManager.coins += coins
			UpgradeManager.rerolls_remaining += 2
			body.hud.show_banner_message("+%d coins   /   +2 rerolls" % coins, Color.GOLD, 2.0)
