extends RefCounted

const MODS := {
	"Glass Cannon":[25,"-30% max HP, +15% damage"],
	"Iron Horde":[20,"Enemies +30% HP, bosses +15%"],
	"Deadly Arsenal":[25,"Enemy attacks deal +25% damage"],
	"Rapid Assault":[20,"Enemy cooldowns -15%, full warnings"],
	"Expensive Supplies":[20,"Merchant prices +50%, rounded up"],
	"Limited Choices":[20,"Two cards per offer"],
	"Fragile Guard":[15,"Missed parry cooldown +40%"],
	"Relentless Pursuit":[15,"Six patrols, 20s return cooldown"]
}
const MODES := ["Standard","Modified","Daily","Replay","Practice"]
var mode := "Standard"
var mods := []
var day := ""
var legacy := false
var streams := {}
var vaults := 0
var traps := 0
var flawless := 0
var boss_start := -1
var events := 0
var frozen := {}
var original_build := {}

func can_save() -> bool:
	return mode in ["Standard","Modified"]

func percent() -> int:
	return multiplier(mods)

static func multiplier(ids: Array) -> int:
	var result := 100
	for id in ids:
		result += MODS[id][0]
	return mini(190,result)

static func valid_mods(ids) -> bool:
	if not ids is Array or ids.size() > 4: return false
	for id in ids:
		if not id is String or not MODS.has(id) or ids.count(id) != 1: return false
	return true

func caption() -> String:
	var label := mode.to_upper()
	if mode in ["Practice","Replay"]: label += " / NO PROGRESSION"
	if legacy: label = "LEGACY / UNRANKED"
	if not mods.is_empty(): label += "  x%.2f" % (percent()/100.0)
	return label

func stream(key: String) -> RandomNumberGenerator:
	if day.is_empty(): return null
	if not streams.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = ("perry-20/" + day + "/" + key).sha256_text().left(8).hex_to_int()
		streams[key] = rng
	return streams[key]

func roll(key: String) -> float:
	var rng := stream(key)
	return rng.randf() if rng else randf()

func shuffle(items: Array, key: String) -> void:
	var rng := stream(key)
	if not rng:
		items.shuffle()
		return
	for i in range(items.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var swap = items[i]
		items[i] = items[j]
		items[j] = swap

func snapshot() -> Dictionary:
	return {"version":1,"mode":mode,"mods":mods.duplicate(),"legacy":legacy,
		"vaults":vaults,"traps":traps,"flawless":flawless}

static func valid_checkpoint(data, depth: int, splits: int) -> bool:
	if not data is Dictionary or data.size() != 7 or data.get("version") != 1 or not data.get("legacy") is bool:
		return false
	if not valid_mods(data.get("mods")) or data.get("mode") != ("Standard" if data.mods.is_empty() else "Modified"):
		return false
	if data.legacy and not data.mods.is_empty(): return false
	for key in ["vaults","traps","flawless"]:
		var n = data.get(key)
		if not (n is int or n is float) or not is_finite(n) or n < 0 or n > 6 or int(n) != n: return false
	return data.vaults <= depth*2 and data.traps <= depth and data.flawless <= splits

func restore(data: Dictionary) -> void:
	mode = data.mode
	mods = data.mods.duplicate()
	legacy = data.legacy
	vaults = int(data.vaults)
	traps = int(data.traps)
	flawless = int(data.flawless)
