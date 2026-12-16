extends RefCounted

# This object lives on UpgradeManager, not the player that gets replaced at each door.
signal run_saved(summary: Dictionary, milestones: Array)

const Score := preload("res://PerryParry/scripts/run_score.gd")
const LIMIT := 20
const Mastery := preload("res://PerryParry/scripts/mastery.gd")
const TOTALS := ["runs", "deaths", "wins", "kills", "parries", "perfect", "damage", "blocked", "seals", "seconds"]
const BESTS := ["combo", "kills", "perfect", "seconds", "overtime", "level"]
const MILESTONES := {"first_clear":"Dungeon cleared", "perfect_ten":"10 perfect parries", "full_chain":"5x combo", "overtime_minute":"1 minute overtime"}

var path := ""
var profile := {"version":1, "totals":{}, "classes":{}, "history":[], "milestones":[]}
var current := {}
var last := {}
var before := {}
var practice := false
var save_error := false

func load_profile(file: String) -> void:
	path = file
	if file.is_empty() or not FileAccess.file_exists(file):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not _valid(data):
		# Never overwrite a damaged or newer profile with an empty one.
		path = ""
		save_error = true
		return
	profile = data

func _valid(data) -> bool:
	if not data is Dictionary or data.get("version") != 1 or not data.get("finalized",{}) is Dictionary:
		return false
	if not data.get("history") is Array or not data.get("classes") is Dictionary or not data.get("milestones") is Array:
		return false
	if not Score.valid_profile(data): return false
	for stats in [data.get("totals")] + data.classes.values():
		if not stats is Dictionary:
			return false
		for value in stats.values():
			if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
				return false
	for run in data.history:
		if not run is Dictionary or not Score.valid_history(run) or not run.get("weapons") is Array or not run.get("upgrades") is Array:
			return false
		for field in ["hero", "date", "outcome", "seed"]:
			if not run.get(field) is String:
				return false
		for field in ["kills","seconds","overtime","level","parry_level","damage","blocked","combo","parries","perfect","seals","tier"]:
			if typeof(run.get(field)) not in [TYPE_FLOAT, TYPE_INT]:
				return false
		for item in run.weapons + run.upgrades:
			if not item is String:
				return false
		if run.has("attempts") and not _valid_details(run):
			return false
	return true

func _valid_details(run: Dictionary) -> bool:
	if not run.get("sources") is Dictionary or not run.get("splits") is Array or not run.get("recent_hits") is Array:
		return false
	for key in ["shots","hits","attempts","catches","received"]:
		if typeof(run.get(key)) not in [TYPE_FLOAT, TYPE_INT]:
			return false
	for amount in run.sources.values():
		if typeof(amount) not in [TYPE_FLOAT, TYPE_INT]:
			return false
	for hit in run.recent_hits:
		if not hit is Dictionary or not hit.get("source") is String:
			return false
		if typeof(hit.get("amount")) not in [TYPE_FLOAT, TYPE_INT] or typeof(hit.get("time")) not in [TYPE_FLOAT, TYPE_INT]:
			return false
	for split in run.splits:
		if not split is Dictionary:
			return false
		for key in ["depth","seconds","level","parry","tier","coins"]:
			if typeof(split.get(key)) not in [TYPE_FLOAT, TYPE_INT]:
				return false
		if split.depth < 1 or split.depth > 3:
			return false
	return true

func _save() -> void:
	if path.is_empty():
		return
	save_error = true
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return
	file.store_string(JSON.stringify(profile))
	file.flush()
	var status := file.get_error()
	file.close()
	if status == OK:
		save_error = DirAccess.rename_absolute(temp, path) != OK

func reset() -> void:
	current = {}
	last = {}
	before = {}
	practice = false

func begin(hero: String, layout_seed: int, debug: bool) -> void:
	reset()
	practice = debug
	before = profile
	current = {"run_id":Crypto.new().generate_random_bytes(16).hex_encode(), "hero":hero, "seed":str(layout_seed), "date":Time.get_date_string_from_system(),
		"parries":0, "perfect":0, "damage":0, "blocked":0, "combo":0, "wins":0,
		"attempts":0, "catches":0, "shots":0, "hits":0, "received":0,
		"recent_hits":[], "sources":{}, "splits":[]}

func count(key: String) -> void:
	if not current.is_empty():
		current[key] += 1

func hurt(amount: int, source: String, seconds: float) -> void:
	if current.is_empty() or amount <= 0:
		return
	current.received += amount
	current.recent_hits.push_front({"source":source, "amount":amount, "time":seconds})
	if current.recent_hits.size() > 3:
		current.recent_hits.pop_back()

func split(manager, player) -> void:
	if current.is_empty() or current.splits.size() >= manager.depth:
		return
	var previous: float = 0.0 if current.splits.is_empty() else current.splits.back().end
	if manager.rules.boss_start >= 0 and current.received == manager.rules.boss_start:
		manager.rules.flawless += 1
	manager.rules.boss_start = -1
	current.splits.append({"depth":manager.depth, "end":manager.dungeon_time,
		"seconds":manager.dungeon_time - previous, "tier":manager.difficulty_tier(),
		"level":player.player_level, "parry":player.parry_level, "coins":manager.coins})

func mark_practice() -> void:
	if not current.is_empty():
		practice = true

func parry(perfect: bool, combo: int) -> void:
	if current.is_empty():
		return
	current.parries += 1
	current.perfect += int(perfect)
	current.combo = maxi(combo, current.combo)

func add_damage(amount: int, source := "Other") -> void:
	if not current.is_empty():
		current.damage += amount
		current.sources[source] = current.sources.get(source, 0) + amount

func block(amount: int) -> void:
	if not current.is_empty():
		current.blocked += amount

func _snapshot(manager, player, died: bool) -> Dictionary:
	var run := current.duplicate(true)
	run.merge({"kills":manager.total_kills, "tier":manager.difficulty_tier(), "seconds":manager.dungeon_time,
		"overtime":manager.current_survival_time, "depth":manager.depth,
		"seals":2 * (manager.depth-1) + manager.cleared_arena_rooms_count,
		"level":player.player_level, "parry_level":player.parry_level, "runs":1, "deaths":int(died),
		"weapons":[], "upgrades":[], "bests":[], "milestones":[], "practice":practice})
	run.outcome = "Cleared" if run.wins else ("Defeated" if died else "Retired")
	var inventory = player.weapon_inventory
	for i in range(inventory.slots.size()):
		var item = inventory.slots[i]
		if item:
			run.weapons.append(("Active: " if i == inventory.equipped_slot else "Reserve: ") + item.weapon_name)
	for levels in [player.upgrades.player_levels, player.upgrades.parry_levels, player.upgrades.core_levels]:
		for id in levels:
			var card = manager.get_upgrade_by_id(id)
			run.upgrades.append("%s Lv %d" % [card.title.strip_edges() if card else id, levels[id]])
	Score.attach(run,manager.rules,player)
	return run

func _accumulate(stats: Dictionary, run: Dictionary) -> void:
	for key in TOTALS:
		stats[key] = stats.get(key, 0) + run[key]
	if run.has("mode") and (run.mode != "Standard" or not Score.eligible(run)): return
	for key in BESTS:
		stats["best_" + key] = max(stats.get("best_" + key, 0), run[key])

func clear_boss(manager, player) -> void:
	if current.is_empty() or current.wins:
		return
	current.wins = 1
	_commit(_snapshot(manager, player, false))
	if not practice:
		manager.saves.invalidate_run(current.run_id)

func finish(manager, player, died: bool) -> void:
	if current.is_empty():
		return
	last = _snapshot(manager, player, died)
	current = {}
	_commit(last)
	if not practice:
		manager.saves.invalidate_run(last.run_id)
	before = {}

func _commit(run: Dictionary) -> void:
	# A duplicate terminal event never awards totals. Overtime is the sole
	# replacement and always recalculates from the original pre-victory profile.
	if run.has("run_id") and before.get("finalized",{}).has(run.run_id):
		return
	if practice or run.get("mode","") in ["Practice","Replay"]:
		return
	if run.get("mode","") == "Daily":
		var entry: Dictionary = Score.Daily.results(before).get(run.day,{})
		if entry.get("id") != run.run_id: return
	# Victory is a checkpoint. Rebuild from the pre-run totals at the end of
	# overtime, so a win, its kills and its history entry are counted only once.
	var already_earned: Array = profile.milestones
	profile = before.duplicate(true)
	# Keep the ledger beyond history eviction. Overtime rebuilds from before.
	if run.has("run_id"):
		profile.get_or_add("finalized",{})[run.run_id] = true
	var totals: Dictionary = profile.totals
	for key in BESTS:
		if key != "overtime" and run.get("mode","Standard") == "Standard" and not run.get("legacy",false) and run.outcome != "Retired" and run[key] > totals.get("best_" + key, 0) and (totals.has("runs") or key == "overtime"):
			run.bests.append(key)
	_accumulate(totals, run)
	if not profile.classes.has(run.hero):
		profile.classes[run.hero] = {}
	var previous_xp := Mastery.points(profile.classes[run.hero])
	_accumulate(profile.classes[run.hero], run)
	run.mastery_xp = Mastery.points(profile.classes[run.hero])
	run.mastery_gain = run.mastery_xp - previous_xp
	run.rewards = []
	for rank in range(Mastery.rank(previous_xp) + 1, Mastery.rank(run.mastery_xp) + 1):
		run.rewards.append(Mastery.reward(run.hero, rank))
	var earned := {"first_clear":run.wins > 0, "perfect_ten":totals.perfect >= 10,
		"full_chain":run.combo >= 5, "overtime_minute":run.overtime >= 60}
	for key in earned:
		if earned[key] and key not in profile.milestones:
			profile.milestones.append(key)
			run.milestones.append(key)
			run.rewards.append(Mastery.ACHIEVEMENTS[key][0])
	Score.commit(profile,run)
	profile.history.push_front(run)
	if profile.history.size() > LIMIT:
		profile.history.pop_back()
	_save()
	preload("res://PerryParry/scripts/save_store.gd").sync()
	if not save_error:
		run_saved.emit(run, run.milestones.filter(func(key): return key not in already_earned))

static func clock(seconds: float) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), int(seconds) % 60]
