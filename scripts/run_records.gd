extends RefCounted

# This object lives on UpgradeManager, not the player that gets replaced at each door.
signal run_saved(summary: Dictionary, milestones: Array)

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
	if not data is Dictionary or data.get("version") != 1:
		return false
	if not data.get("history") is Array or not data.get("classes") is Dictionary or not data.get("milestones") is Array:
		return false
	for stats in [data.get("totals")] + data.classes.values():
		if not stats is Dictionary:
			return false
		for value in stats.values():
			if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
				return false
	for run in data.history:
		if not run is Dictionary or not run.get("weapons") is Array or not run.get("upgrades") is Array:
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
	current = {"hero":hero, "seed":str(layout_seed), "date":Time.get_date_string_from_system(),
		"parries":0, "perfect":0, "damage":0, "blocked":0, "combo":0, "wins":0}

func mark_practice() -> void:
	if not current.is_empty():
		practice = true

func parry(perfect: bool, combo: int) -> void:
	if current.is_empty():
		return
	current.parries += 1
	current.perfect += int(perfect)
	current.combo = maxi(combo, current.combo)

func add_damage(amount: int) -> void:
	if not current.is_empty():
		current.damage += amount

func block(amount: int) -> void:
	if not current.is_empty():
		current.blocked += amount

func _snapshot(manager, player, died: bool) -> Dictionary:
	var run := current.duplicate()
	run.merge({"kills":manager.total_kills, "tier":manager.ai_level, "seconds":manager.dungeon_time,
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
	return run

func _accumulate(stats: Dictionary, run: Dictionary) -> void:
	for key in TOTALS:
		stats[key] = stats.get(key, 0) + run[key]
	for key in BESTS:
		stats["best_" + key] = max(stats.get("best_" + key, 0), run[key])

func clear_boss(manager, player) -> void:
	if current.is_empty() or current.wins:
		return
	current.wins = 1
	_commit(_snapshot(manager, player, false))

func finish(manager, player, died: bool) -> void:
	if current.is_empty():
		return
	last = _snapshot(manager, player, died)
	current = {}
	_commit(last)
	before = {}

func _commit(run: Dictionary) -> void:
	if practice:
		return
	# Victory is a checkpoint. Rebuild from the pre-run totals at the end of
	# overtime, so a win, its kills and its history entry are counted only once.
	var already_earned: Array = profile.milestones
	profile = before.duplicate(true)
	var totals: Dictionary = profile.totals
	for key in BESTS:
		if run[key] > totals.get("best_" + key, 0) and (totals.has("runs") or key == "overtime"):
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
	profile.history.push_front(run)
	if profile.history.size() > LIMIT:
		profile.history.pop_back()
	_save()
	if not save_error:
		run_saved.emit(run, run.milestones.filter(func(key): return key not in already_earned))

static func clock(seconds: float) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), int(seconds) % 60]
