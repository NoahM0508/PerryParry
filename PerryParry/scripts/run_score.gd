extends RefCounted

const Rules := preload("res://PerryParry/scripts/run_rules.gd")
const Daily := preload("res://PerryParry/scripts/daily_challenge.gd")
const BEST_KEYS := ["score","clear","survival","multiplier","overtime","events"]

static func base(run: Dictionary, rules, synergies: int) -> int:
	var points := mini(12000,10*run.kills) + mini(6000,15*run.catches) + mini(5000,25*run.perfect)
	points += mini(6,run.seals)*1500 + mini(3,run.splits.size())*4000
	points += 500 * (mini(6,rules.vaults) + mini(3,rules.traps) + mini(7,synergies))
	points += 1500 * mini(3,rules.flawless) + 200 * mini(5,run.combo)
	if run.wins:
		points += 10000 + clampi(5 * floori(2700.0-run.clear_time),0,5000)
		points += maxi(0,3000-10*run.received)
	return points

static func overtime(seconds: float, kills: int, events: int) -> int:
	return 10*floori(seconds) + 15*kills + 750*events + 1000*floori(seconds/60.0)

static func count_synergies(player) -> int:
	var count := 0
	if player and player.get("combat_stats"):
		for key in CombatStats.SYNERGIES:
			count += int(player.combat_stats.active(key))
	return count

static func live(m, player) -> int:
	var rules = m.rules
	var run: Dictionary = m.records.current.duplicate()
	if run.is_empty() or rules.legacy: return 0
	if run.wins:
		var bonus := overtime(m.current_survival_time,maxi(0,m.total_kills-rules.frozen.campaign_kills),rules.events)
		return roundi(rules.frozen.base_score*rules.percent()/100.0) + roundi(bonus*rules.percent()/100.0)
	run.kills = m.total_kills
	run.seals = 2*(m.depth-1) + m.cleared_arena_rooms_count
	return roundi(base(run,rules,count_synergies(player))*rules.percent()/100.0)

static func attach(run: Dictionary, rules, player) -> void:
	run.mode = rules.mode
	run.mods = rules.mods.duplicate()
	run.day = rules.day
	run.legacy = rules.legacy
	run.percent = rules.percent()
	run.clear_time = run.splits.back().end if run.wins and not run.splits.is_empty() else 0.0
	var combos := count_synergies(player)
	var campaign := {"base_score":base(run,rules,combos),"campaign_kills":run.kills,
		"synergies":combos,"vaults":rules.vaults,"traps":rules.traps,"flawless":rules.flawless}
	if run.wins and rules.frozen.is_empty():
		rules.frozen = campaign
	run.merge(rules.frozen if run.wins else campaign)
	run.events = rules.events
	run.overtime_kills = maxi(0,run.kills-run.campaign_kills)
	run.campaign_score = roundi(run.base_score * run.percent / 100.0)
	run.overtime_score = roundi(overtime(run.overtime,run.overtime_kills,run.events) * run.percent / 100.0)
	run.score = run.campaign_score + run.overtime_score
	run.score_gain = 0

static func eligible(run: Dictionary) -> bool:
	return not run.practice and not run.legacy and run.outcome != "Retired" and run.mode in ["Standard","Daily","Modified"]

static func commit(profile: Dictionary, run: Dictionary) -> void:
	if not run.has("mode"): return
	if run.mode == "Daily":
		Daily.commit(profile,run)
	if not eligible(run): return
	var boards: Dictionary = profile.get_or_add("personal_bests",{})
	var categories := [run.mode]
	if run.mode == "Standard": categories.append(run.hero)
	for category in categories:
		var board: Dictionary = boards.get_or_add(category,{})
		var candidates := {"score":run.score,"survival":run.overtime,"overtime":run.overtime_score,"events":run.events}
		if run.clear_time > 0:
			candidates["clear"] = run.clear_time
			if category == "Modified": candidates.multiplier = run.percent
		for key in candidates:
			var old = board.get(key,0)
			var value = candidates[key]
			if (key == "clear" and (old == 0 or value < old)) or (key != "clear" and value > old):
				board[key] = value
				if category == run.mode:
					run.bests.append({"clear":"fastest clear","overtime":"OT points","survival":"OT time","multiplier":"clear multiplier"}.get(key,key))
					if key == "score": run.score_gain = value-old

static func description(run: Dictionary) -> String:
	if not run.has("score"): return "Legacy history / Score unavailable"
	var headline := "%s  x%.2f   /   %d points" % [run.mode,run.percent/100.0,run.score]
	if run.legacy: return "Legacy checkpoint / Unranked"
	if run.practice: headline += "   /   No progression"
	elif run.get("outcome") == "Retired": headline += "   /   Retired, no PB"
	if run.clear_time > 0: headline += "   /   Clear %02d:%02d" % [floori(run.clear_time/60.0),int(run.clear_time)%60]
	if run.day != "": headline += "   /   " + run.day
	if not run.mods.is_empty(): headline += "\n" + ", ".join(run.mods)
	return headline + "\nBase %d   /   Campaign %d   /   Overtime %d   /   Events %d\nVaults %d   /   Traps %d   /   Synergies %d   /   Flawless bosses %d" % [
		run.base_score,run.campaign_score,run.overtime_score,run.events,run.vaults,run.traps,run.synergies,run.flawless]

static func valid_history(run: Dictionary) -> bool:
	if not run.has("mode"):
		for field in ["score","day","mods","percent","legacy","base_score","overtime_score","campaign_score"]:
			if run.has(field): return false
		return true
	if run.get("legacy") == true and run.mode != "Standard": return false
	if run.mode not in ["Standard","Modified","Daily"] or not Rules.valid_mods(run.get("mods")): return false
	if not run.get("bests") is Array or run.bests.size() > 20: return false
	for label in run.bests:
		if not label is String or label.length() > 64: return false
	if not run.get("legacy") is bool or run.get("practice") != false or not run.get("day") is String: return false
	if (run.mode == "Standard") != run.mods.is_empty() or run.get("percent") != Rules.multiplier(run.mods): return false
	if run.mode == "Daily":
		if not Daily.valid_date(run.day) or run.get("date") != run.day: return false
		var cfg := Daily.config(run.day)
		if run.mods != cfg.mods or run.get("seed") != str(cfg.seed) or run.get("hero") != ["Perry","Guardian","Runner"][cfg.hero]: return false
	elif not run.day.is_empty(): return false
	for key in ["base_score","campaign_score","overtime_score","score","campaign_kills","overtime_kills","events","synergies","traps","vaults","flawless","score_gain"]:
		if not valid_value(run.get(key)): return false
	if not valid_value(run.get("clear_time"),false) or not valid_value(run.get("overtime"),false): return false
	if not valid_value(run.get("kills")) or run.kills != run.campaign_kills + run.overtime_kills: return false
	if run.synergies > 7 or run.traps > 3 or run.vaults > 6 or run.flawless > 3 or run.base_score > 75500: return false
	return run.campaign_score == roundi(run.base_score*run.percent/100.0) and run.overtime_score == roundi(overtime(run.overtime,run.overtime_kills,run.events)*run.percent/100.0) and run.score == run.campaign_score + run.overtime_score

static func valid_value(n, integer := true) -> bool:
	return (n is float or n is int) and is_finite(n) and n >= 0 and n <= 1.0e12 and (not integer or n == int(n))

static func valid_profile(data: Dictionary) -> bool:
	var boards = data.get("personal_bests",{})
	if not boards is Dictionary: return false
	for key in boards:
		if key not in ["Standard","Modified","Daily","Perry","Guardian","Runner"] or not boards[key] is Dictionary: return false
		for stat in boards[key]:
			if stat not in BEST_KEYS or not valid_value(boards[key][stat],stat not in ["clear","survival"]): return false
			if stat == "multiplier" and (key != "Modified" or boards[key][stat] < 115 or boards[key][stat] > 190): return false
	if not data.has("daily"): return true
	var d = data.daily
	if not d is Dictionary or not d.get("days") is Dictionary or d.days.size() > Daily.KEEP: return false
	for key in ["completed","streak","longest","best"]:
		if not valid_value(d.get(key)): return false
	if d.streak > d.longest or d.longest > d.completed: return false
	if d.get("last") != "" and not Daily.valid_date(d.get("last")): return false
	for day in d.days:
		var entry = d.days[day]
		if not Daily.valid_date(day) or not entry is Dictionary or not entry.get("cleared") is bool: return false
		if not entry.get("id") is String or entry.id.length() != 32 or not entry.id.is_valid_hex_number(false): return false
		if not valid_value(entry.get("score")) or not valid_value(entry.get("time"),false): return false
	return true
