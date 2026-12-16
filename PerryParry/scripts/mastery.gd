extends RefCounted

# Derive XP from the same lifetime class totals used by Records. Old saves
# get credit automatically and the boss checkpoint can't award points twice.
const THRESHOLDS := [0, 100, 350, 900, 1800]
const ACHIEVEMENTS := {
	"first_clear": ["Crown", Color("ffb737")],
	"perfect_ten": ["Jade", Color("54e8a1")],
	"full_chain": ["Orchid", Color("e08aff")],
	"overtime_minute": ["Inferno", Color("ff714e")]
}
const PALETTES := {
	"Perry": {2:["Bluebell", Color("90acff")], 4:["Sherbet", Color("ff96a9")], 5:["Aurora", Color("50ffed")]},
	"Guardian": {2:["Steel", Color("a5aed4")], 4:["Verdigris", Color("66c6ac")], 5:["Glacier", Color("48acff")]},
	"Runner": {2:["Peach", Color("ffad94")], 4:["Volt", Color("b5ee50")], 5:["Comet", Color("ff5d9b")]}
}
const DEFAULT_STARTER := preload("res://PerryParry/resources/weapons/Common/starter_pistol.tres")
const STARTERS := {
	"Perry": preload("res://PerryParry/resources/weapons/Common/CopperPop.tres"),
	"Guardian": preload("res://PerryParry/resources/weapons/Uncommon/UncommonShotgun.tres"),
	"Runner": preload("res://PerryParry/resources/weapons/Uncommon/PulseSMG.tres")
}

static func points(stats: Dictionary) -> int:
	return int(stats.get("kills", 0)) + 2 * int(stats.get("parries", 0)) + 3 * int(stats.get("perfect", 0)) + 40 * int(stats.get("seals", 0)) + 100 * int(stats.get("wins", 0))

static func rank(xp: int) -> int:
	return maxi(1, THRESHOLDS.bsearch(xp, false))

static func progress(xp: int) -> String:
	var level := rank(xp)
	if level == THRESHOLDS.size():
		return "Rank %d   /   Mastered   /   %d XP" % [level, xp]
	return "Rank %d   /   %d of %d XP" % [level, xp, THRESHOLDS[level]]

static func reward(hero: String, level: int) -> String:
	if level == 3:
		return STARTERS[hero].weapon_name
	return PALETTES[hero][level][0]

static func available(hero: String, key: String, profile: Dictionary) -> bool:
	if key == "default":
		return true
	if key in ACHIEVEMENTS:
		return key in profile.milestones
	var level := rank(points(profile.classes.get(hero, {})))
	if key == "starter":
		return level >= 3
	for required in PALETTES[hero]:
		if key == str(required):
			return level >= required
	return false

static func color(hero: String, key: String, original: Color) -> Color:
	if key in ACHIEVEMENTS:
		return ACHIEVEMENTS[key][1]
	if key.is_valid_int() and int(key) in PALETTES[hero]:
		return PALETTES[hero][int(key)][1]
	return original
