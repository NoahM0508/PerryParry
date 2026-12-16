extends RefCounted

# Weight per 1000 spawns, in WeaponStats.Rarity order. A zero excludes the
# entire rarity, even if another pool is unavailable.
const WEIGHTS := [
	# Common, Uncommon, Rare, Epic, Legendary, Mythic
	[650, 270,  80,   0,   0,   0],
	[480, 320, 160,  40,   0,   0],
	[350, 350, 210,  90,   0,   0],
	[200, 370, 255, 115,  50,  10],
	[100, 370, 300, 145,  70,  15],
	[  0, 350, 350, 185,  90,  25],
	[  0, 240, 375, 225, 120,  40],
	[  0, 120, 395, 265, 160,  60],
	[  0,   0, 390, 310, 215,  85],
	[  0,   0, 280, 340, 260, 120],
]

const CATALOG := [
	preload("res://PerryParry/resources/weapons/Common/starter_pistol.tres"),
	preload("res://PerryParry/resources/weapons/Uncommon/UncommonShotgun.tres"),
	preload("res://PerryParry/resources/weapons/Uncommon/UncommonSniper.tres"),
	preload("res://PerryParry/resources/weapons/Rare/RarePistol.tres"),
	preload("res://PerryParry/resources/weapons/Rare/RareRifle.tres"),
	preload("res://PerryParry/resources/weapons/Epic/Epic Revolver.tres"),
	preload("res://PerryParry/resources/weapons/Legendary/LegendaryAK.tres"),
	preload("res://PerryParry/resources/weapons/Mythic/IcePistol.tres"),
	preload("res://PerryParry/resources/weapons/Common/CopperPop.tres"),
	preload("res://PerryParry/resources/weapons/Uncommon/PulseSMG.tres"),
	preload("res://PerryParry/resources/weapons/Rare/Thistle.tres"),
	preload("res://PerryParry/resources/weapons/Rare/SplitStar.tres"),
	preload("res://PerryParry/resources/weapons/Epic/Gemspark.tres"),
	preload("res://PerryParry/resources/weapons/Epic/SunLance.tres"),
	preload("res://PerryParry/resources/weapons/Legendary/Dragonforge.tres"),
	preload("res://PerryParry/resources/weapons/Legendary/Prism.tres"),
	preload("res://PerryParry/resources/weapons/Mythic/Raygun.tres"),
]

static func build_pools(catalog: Array) -> Dictionary:
	var pools := {}
	for stats: WeaponStats in catalog:
		if not stats or not stats.projectile_scene:
			continue
		if not pools.has(stats.rarity):
			pools[stats.rarity] = []
		pools[stats.rarity].append(stats)
	return pools

static var pools := build_pools(CATALOG)

static func pick(tier: int, rng: RandomNumberGenerator = null) -> WeaponStats:
	var weights: Array = WEIGHTS[clampi(tier, 1, WEIGHTS.size()) - 1]
	var total := 0
	for rarity in pools:
		total += weights[rarity]
	if total == 0:
		push_error("No eligible equipment for enemy difficulty %d" % tier)
		return null
	return resolve(weights, pools, rng.randi_range(0,total-1) if rng else randi_range(0,total-1), rng)

static func resolve(weights: Array, available: Dictionary, roll: int, rng: RandomNumberGenerator = null) -> WeaponStats:
	for rarity in available:
		roll -= weights[rarity]
		if roll < 0:
			if rng: return available[rarity][rng.randi_range(0,available[rarity].size()-1)]
			return available[rarity].pick_random()
	return null
