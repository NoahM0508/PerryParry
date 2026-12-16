extends RefCounted

const Rules := preload("res://PerryParry/scripts/run_rules.gd")
const KEEP := 90

static func today() -> String:
	return Time.get_date_string_from_system(true)

static func valid_date(day) -> bool:
	if not day is String or day.length() != 10: return false
	var pieces: PackedStringArray = day.split("-")
	if pieces.size() != 3 or not pieces[0].is_valid_int() or not pieces[1].is_valid_int() or not pieces[2].is_valid_int(): return false
	var year := int(pieces[0])
	var month := int(pieces[1])
	var date := int(pieces[2])
	if year < 1970 or year > 9999 or month < 1 or month > 12: return false
	var leap := year%4 == 0 and (year%100 != 0 or year%400 == 0)
	return date >= 1 and date <= [31,29 if leap else 28,31,30,31,30,31,31,30,31,30,31][month-1] and day == "%04d-%02d-%02d" % [year,month,date]

static func index(day: String) -> int:
	return floori(Time.get_unix_time_from_datetime_string(day + "T00:00:00")/86400.0)

static func config(day: String) -> Dictionary:
	var rules := Rules.new()
	rules.day = day
	var ids := Rules.MODS.keys()
	ids.sort()
	rules.shuffle(ids,"modifiers")
	return {"day":day,"hero":index(day)%3,"mods":ids.slice(0,2),
		"seed":("perry-20/" + day).sha256_text().left(8).hex_to_int()}

static func results(profile: Dictionary) -> Dictionary:
	return profile.get("daily",{}).get("days",{})

static func reserve(records, day: String) -> bool:
	if records.save_error or records.path.is_empty() or results(records.profile).has(day): return false
	var daily: Dictionary = records.profile.get_or_add("daily",{"days":{},"completed":0,"streak":0,"longest":0,"last":"","best":0})
	var days: Dictionary = daily.days
	days[day] = {"id":records.current.run_id,"score":0,"cleared":false,"time":0.0}
	for key in days.keys():
		if index(key) <= index(day)-KEEP: days.erase(key)
	if days.size() > KEEP:
		var keys := days.keys()
		keys.erase(day)
		keys.sort()
		days.erase(keys.front())
	records._save()
	preload("res://PerryParry/scripts/save_store.gd").sync()
	return not records.save_error

static func streak(daily: Dictionary, day: String) -> int:
	if daily.get("last","").is_empty() or index(day)-index(daily.last) > 1: return 0
	return int(daily.streak)

static func commit(profile: Dictionary, run: Dictionary) -> void:
	var daily: Dictionary = profile.daily
	var result: Dictionary = daily.days[run.day]
	if run.outcome != "Retired":
		result.score = run.score
		daily.best = maxi(daily.best,run.score)
	if run.wins and not result.cleared:
		result.cleared = true
		result.time = run.clear_time
		daily.completed += 1
		if daily.last < run.day:
			daily.streak = streak(daily,run.day) + 1
			daily.longest = maxi(daily.longest,daily.streak)
			daily.last = run.day
