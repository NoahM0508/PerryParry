extends RefCounted

const Codec := preload("res://PerryParry/scripts/save_codec.gd")
const Store := preload("res://PerryParry/scripts/save_store.gd")
const FORMAT := "perry_parry_backup"
var m
var settings
var error := ""

func _init(manager, preferences) -> void:
	m = manager
	settings = preferences

func export_json(include_run := true) -> String:
	error = ""
	var run = null
	if include_run and m.saves.exists():
		if m.saves.read_checkpoint().is_empty():
			error = "Invalid checkpoint. Export without the run."
			return ""
		run = JSON.parse_string(Store.read_file(m.saves.checkpoint_path))
	if m.records.save_error:
		error = "Records unavailable. Existing files were left alone."
		return ""
	var data := {"format":FORMAT,"version":1,"game_version":"20","exported_at":Time.get_datetime_string_from_system(true),
		"records":m.records.profile,"active_run":run,
		"build":{"class":m.build_index,"disabled":m.disabled_cards.keys(),"looks":m.looks,"alternate":m.alternate_starters},
		"settings":{"options":settings.values,"bindings":settings.bindings,"pad":settings.pad_bindings}}
	var text := JSON.stringify(data,"",true,true)
	if prepare(text).is_empty():
		return ""
	return text

func valid_records(data) -> bool:
	if not m.records._valid(data) or data.history.size() > m.records.LIMIT or data.milestones.size() > m.records.MILESTONES.size():
		return false
	for id in data.get("finalized",{}):
		if not Codec.id_valid(id) or data.finalized[id] != true: return false
	for hero in data.classes:
		if hero not in m.BUILDS: return false
	for key in data.milestones:
		if key not in m.records.MILESTONES: return false
	for stats in [data.totals] + data.classes.values():
		for key in stats:
			if key not in m.records.TOTALS and (not key.begins_with("best_") or key.substr(5) not in m.records.BESTS): return false
			if not Codec.number(stats[key]): return false
	for row in data.history:
		if row.hero not in m.BUILDS or not row.seed.is_valid_int() or row.seed.length() > 10 or not Codec.whole(row.get("depth",1),1,3): return false
		if row.outcome not in ["Cleared","Defeated","Retired"] or row.weapons.size() > 2 or row.upgrades.size() > 45: return false
		if row.has("run_id") and (not Codec.id_valid(row.run_id) or not data.get("finalized",{}).has(row.run_id)): return false
		for key in ["kills","seconds","overtime","level","parry_level","damage","blocked","combo","parries","perfect","seals","tier"]:
			if not Codec.number(row[key]): return false
		for value in row.weapons + row.upgrades + [row.date]:
			if value.length() > 256: return false
		if row.has("attempts") and not Codec.details(row): return false
	return true

func build_config(b, profile: Dictionary) -> String:
	if not b is Dictionary or b.size() != 4 or not Codec.whole(b.get("class"),0,2) or not Codec.valid_disabled(m,b.get("disabled")):
		return ""
	if not b.get("looks") is Dictionary or not b.get("alternate") is Dictionary: return ""
	for hero in b.looks.keys() + b.alternate.keys():
		if hero not in m.BUILDS: return ""
	var cfg := ConfigFile.new()
	cfg.set_value("build","class",int(b["class"]))
	cfg.set_value("build","disabled",b.disabled)
	for hero in m.BUILDS:
		var look = b.looks.get(hero,"default")
		var alt = b.alternate.get(hero,false)
		if not look is String or look == "starter" or not m.Mastery.available(hero,look,profile): return ""
		if not alt is bool or (alt and not m.Mastery.available(hero,"starter",profile)): return ""
		cfg.set_value(hero,"look",look)
		cfg.set_value(hero,"alternate",alt)
	return cfg.encode_to_text()

func preferences_config(p) -> String:
	if not p is Dictionary or p.size() != 3 or not p.get("options") is Dictionary or not p.get("bindings") is Dictionary or not p.get("pad") is Dictionary:
		return ""
	# Version 1 backups made before the accessibility tab lack these keys.
	for key in p.options:
		if not settings.DEFAULTS.has(key): return ""
	var cfg := ConfigFile.new()
	for key in settings.DEFAULTS:
		var n = p.options.get(key, 0 if key in ["ClearWarnings", "ReducedImpacts", "Touch"] else null)
		if not Codec.whole(n) or settings.bounded(key,int(n)) != n: return ""
		cfg.set_value("options",key,int(n))
	var used := {}
	for action in p.bindings:
		var binding = p.bindings[action]
		if not action in settings.ACTIONS or not binding is Array or binding.size() != 2 or binding[0] not in ["mouse","key"]:
			return ""
		if not Codec.whole(binding[1],1,MOUSE_BUTTON_XBUTTON2 if binding[0] == "mouse" else 0x1ffffff): return ""
		var code := "%s-%d" % binding
		if used.has(code): return ""
		used[code] = true
		cfg.set_value("bindings",action,[binding[0],int(binding[1])])
	for action in p.pad:
		var button = p.pad[action]
		if not action in settings.ACTIONS or not Codec.whole(button,0,JOY_BUTTON_MAX-1) or used.has(int(button)): return ""
		used[int(button)] = true
		cfg.set_value("pad",action,int(button))
	return cfg.encode_to_text()

func prepare(text: String) -> Dictionary:
	error = "Invalid or incompatible backup. No changes made."
	if text.is_empty() or text.to_utf8_buffer().size() > Store.LIMIT: return {}
	var data = Store.parse(text)
	if not data is Dictionary or data.size() != 8 or data.get("game_version") not in ["19","20"] or not data.get("exported_at") is String or data.get("format") != FORMAT or data.get("version") != 1 or not data.has("active_run"):
		return {}
	if not valid_records(data.get("records")): return {}
	var build := build_config(data.get("build"),data.records)
	var prefs := preferences_config(data.get("settings"))
	if build.is_empty() or prefs.is_empty(): return {}
	# A restored older backup must not resurrect a locally finished run.
	# Preserve locally spent attempts across profile replacement.
	if m.records.profile.has("daily"):
		var local: Dictionary = m.records.profile.daily
		var daily: Dictionary = data.records.get_or_add("daily",local.duplicate(true))
		for date in local.days:
			var here: Dictionary = local.days[date]
			var incoming: Dictionary = daily.days.get(date,{})
			if incoming.is_empty() or (here.cleared and not incoming.cleared) or (here.cleared == incoming.cleared and here.score > incoming.score):
				daily.days[date] = here.duplicate(true)
		var dates: Array = daily.days.keys()
		dates.sort()
		while dates.size() > 90: daily.days.erase(dates.pop_front())
		for key in ["completed","longest","best"]:
			daily[key] = maxi(daily[key],local[key])
		if local.last > daily.last:
			daily.last = local.last
			daily.streak = local.streak
	var ledger: Dictionary = data.records.get_or_add("finalized",{})
	ledger.merge(m.records.profile.get("finalized",{}))
	var files := {"records.json":JSON.stringify(data.records),"build.cfg":build,"settings.cfg":prefs}
	if data.active_run != null:
		if data.game_version == "19" and (not data.active_run is Dictionary or data.active_run.get("version") != 1): return {}
		if Codec.decode(m,data.active_run,ledger).is_empty(): return {}
		files["run_save.json"] = JSON.stringify(data.active_run,"",true,true)
	error = ""
	return files

func restore(text: String) -> bool:
	var files := prepare(text)
	if files.is_empty(): return false
	var dir: String = m.saves.dir
	if not m.records.current.is_empty() or not m.dungeon.is_empty():
		error = "Return to the main menu before restoring."
		return false
	if not Store.replace_profile(dir, files):
		error = "Restore failed. Check storage and retry."
		return false
	m.reset_run_state()
	m.records.save_error = false
	m.records.load_profile(dir.path_join("records.json"))
	m.load_build(dir.path_join("build.cfg"))
	settings.load_preferences(dir.path_join("settings.cfg"))
	return true
