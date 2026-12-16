extends SceneTree

const Rules := preload("res://PerryParry/scripts/run_rules.gd")
const Score := preload("res://PerryParry/scripts/run_score.gd")
const Daily := preload("res://PerryParry/scripts/daily_challenge.gd")
const Backup := preload("res://PerryParry/scripts/save_backup.gd")
const Codec := preload("res://PerryParry/scripts/save_codec.gd")
var checks := 0
var failures := 0
var m
var p
var records
var backup

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)

func finish() -> void:
	print("Endgame: %d failures, %d checks" % [failures,checks])
	quit(1 if failures else 0)

func ready_scene() -> void:
	await scene_changed
	p = current_scene.get_node_or_null("Perry")
	await process_frame
	await process_frame

func numbers() -> void:
	var rules := Rules.new()
	for mask in 256:
		var ids := []
		var expected := 100
		for i in 8:
			if mask & (1 << i):
				var id = Rules.MODS.keys()[i]
				ids.append(id)
				expected += Rules.MODS[id][0]
		check(Rules.valid_mods(ids) == (ids.size() <= 4) and Rules.multiplier(ids) == mini(190,expected),"modifier set %d" % mask)
	check(not Rules.valid_mods(["Fake"]) and not Rules.valid_mods(["Iron Horde","Iron Horde"]),"unknown and duplicate rules")
	var row := {"kills":1500,"catches":900,"perfect":700,"seals":6,"splits":[1,2,3],"combo":6,"wins":1,"clear_time":1200,"received":0}
	rules.vaults = 6
	rules.traps = 3
	rules.flawless = 3
	check(Score.base(row,rules,7) == 75500,"campaign caps")
	row.clear_time = 2701
	row.received = 301
	check(Score.base(row,rules,7) == 67500,"no negative bonuses")
	check(Score.overtime(61.7,10,2) == 3260,"full seconds and minute thresholds")
	check(Daily.valid_date("2024-02-29") and not Daily.valid_date("2025-02-29"),"UTC validation")
	check(Daily.config("2026-12-15") == Daily.config("2026-12-15") and Daily.config("2026-12-15").hero != Daily.config("2026-12-16").hero,"UTC class rotation")
	check(Daily.streak({"last":"2026-12-15","streak":3},"2026-12-17") == 0,"missed day breaks streak")

func run() -> void:
	create_timer(40).timeout.connect(func():
		check(false,"timeout")
		finish())
	m = root.get_node("UpgradeManager")
	records = m.records
	var dir := OS.get_temp_dir().path_join("perry-endgame-" + Crypto.new().generate_random_bytes(8).hex_encode())
	if not m.saves.dir.is_empty() or not records.path.is_empty() or DirAccess.make_dir_recursive_absolute(dir) != OK:
		check(false,"isolated storage required")
		finish()
		return
	m.saves.dir = dir
	records.load_profile(dir.path_join("records.json"))
	backup = Backup.new(m,root.get_node("SettingsManager"))
	numbers()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await ready_scene()
	var menu = current_scene.get_node("Challenges")
	menu.daily.button_pressed = true
	check("Daily Challenge" in menu.daily.text,"menu status")
	menu.modified.button_pressed = true
	await process_frame
	await process_frame
	var stack = current_scene.get_node("VBoxContainer")
	var area = root.get_visible_rect().size
	var title = current_scene.get_node("Label")
	check(stack.global_position.y >= title.get_global_rect().end.y + 20 and stack.get_global_rect().end.y <= 648,"center clears title and fits")
	for side in menu.sides:
		check(side.get_global_rect().end.y <= 648 and side.get_global_rect().position.x >= 0 and side.get_global_rect().end.x <= area.x and not side.get_global_rect().intersects(stack.get_global_rect()),"side fits")
	check(menu.details.is_visible_in_tree() and menu.start.is_visible_in_tree(),"both dropdowns open")
	for i in 4: menu.choices.values()[i].button_pressed = true
	check(menu.choices.values()[4].disabled,"lock fifth choice")
	menu.daily.button_pressed = false
	menu.modified.button_pressed = false
	check(not menu.details.is_visible_in_tree() and not menu.start.is_visible_in_tree(),"dropdowns collapse")
	m.start_mode("Standard",[],1345)
	await ready_scene()
	m.saves.quiet = 4
	check(m.saves.save(p),"standard checkpoint")
	var original: String = records.current.run_id
	var old: Dictionary = JSON.parse_string(backup.export_json())
	old.game_version = "19"
	old.active_run.version = 1
	old.active_run.erase("rules")
	var text := JSON.stringify(old,"",true,true)
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await ready_scene()
	check(backup.restore(text) and m.saves.read_checkpoint().rules.legacy,"import version 19 active run")
	var day := Daily.today()
	var cfg := Daily.config(day)
	m.start_daily(day)
	await ready_scene()
	check(current_scene.used_seed == cfg.seed and m.build_index == cfg.hero and m.rules.mods == cfg.mods,"daily configuration")
	check(m.rules.mode == "Daily" and not records.practice and not m.saves.save(p),"daily is scored and unsavable")
	var offer = m.generate_player_cards(p.upgrades)[0]
	var disk = m.records.Score.Daily.results(JSON.parse_string(FileAccess.get_file_as_string(records.path)))
	check(disk.has(day),"attempt persisted before combat")
	m.total_kills = 9
	m.dungeon_time = 120
	records.split(m,p)
	records.clear_boss(m,p)
	var locked: int = records.profile.history.front().campaign_score
	m.total_kills += 10
	m.current_survival_time = 61.7
	m.rules.events = 2
	records.hurt(200,"Test",145)
	records.finish(m,p,true)
	var row: Dictionary = records.last
	check(row.campaign_score == locked and row.score == locked + roundi(3260*row.percent/100.0),"campaign frozen in overtime")
	check(records.profile.daily.completed == 1 and records.profile.daily.streak == 1 and records.profile.daily.days[day].score == row.score,"daily completion and score once")
	check(records.profile.totals.runs == 1 and records.profile.history.size() == 1 and records.profile.personal_bests.Daily.score == row.score,"one victory commit")
	check(m.saves.read_checkpoint().current.run_id == original,"daily preserves unrelated checkpoint")
	var saved: Dictionary = records.profile.duplicate(true)
	m.start_daily(day)
	await ready_scene()
	var retry = m.generate_player_cards(p.upgrades)[0]
	check(retry.upgrade.id == offer.upgrade.id and retry.rarity == offer.rarity,"repeatable offers")
	check(m.rules.mode == "Replay" and records.practice and not m.saves.save(p),"daily retry unranked")
	records.finish(m,p,true)
	check(records.profile == saved,"no retry awards")
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await ready_scene()
	var exported: String = backup.export_json()
	check(not exported.is_empty(),"daily backup export")
	var invalid = JSON.parse_string(exported)
	invalid.records.history.front().percent += 1
	check(backup.prepare(JSON.stringify(invalid)).is_empty(),"reject falsified multiplier")
	invalid = JSON.parse_string(exported)
	invalid.records.daily.longest = -1
	check(backup.prepare(JSON.stringify(invalid)).is_empty(),"reject invalid streak")
	invalid = JSON.parse_string(exported)
	invalid.records.history.front().mods = ["Iron Horde","Iron Horde"]
	check(backup.prepare(JSON.stringify(invalid)).is_empty(),"reject duplicate modifiers in history")
	check(backup.restore(text) and Daily.results(records.profile).has(day),"older backup cannot grant a second attempt")
	check(backup.restore(exported),"restore scored profile")
	check(m.saves.continue_run(),"legacy resume")
	await ready_scene()
	records.finish(m,p,true)
	check(records.last.legacy and not records.profile.personal_bests.has("Standard"),"legacy has progression without PB")
	await modified()
	await events()
	finish()

func modified() -> void:
	var mods := ["Glass Cannon","Fragile Guard","Limited Choices","Relentless Pursuit"]
	m.start_mode("Modified",mods,7845)
	await ready_scene()
	check(p.max_health == 70 and is_equal_approx(p.combat_stats.damage_multiplier,1.15),"glass stats")
	check(is_equal_approx(p.get_guard_recovery(),p.parry_whiff_cooldown * 1.4),"miss penalty")
	check(m.generate_player_cards(p.upgrades).size() == 2 and current_scene.patrol_limit == 6 and current_scene.return_delay == 20,"draft and patrol rules")
	m.saves.quiet = 4
	var maze = current_scene
	var room = maze.rooms[maze.landmark_pos]
	m.dungeon.broken[room.center + maze.TEMPLATES[room.variant].plate] = true
	m.dungeon.disarmed[maze.landmark_pos] = true
	for entry in maze.vaults:
		m.dungeon.broken[entry] = true
		m.dungeon.opened[maze.vaults[entry]] = true
	m.rules.traps = 1
	m.rules.vaults = maze.vaults.size()
	check(Score.live(m,p) == 2625,"live score matches summary")
	check(m.saves.save(p),"modified checkpoint " + m.saves.error)
	var raw = JSON.parse_string(backup.export_json())
	raw.active_run.rules.mode = "Daily"
	check(backup.prepare(JSON.stringify(raw)).is_empty(),"reject daily checkpoint")
	raw.active_run.rules.mode = "Modified"
	raw.active_run.rules.mods.append("Fake")
	check(backup.prepare(JSON.stringify(raw)).is_empty(),"reject invalid saved modifiers")
	check(m.saves.continue_run(),"modified resume")
	await ready_scene()
	check(m.rules.mods == mods and m.rules.traps == 1 and m.rules.vaults == 2 and p.max_health == 70,"restore rules once")
	records.finish(m,p,true)
	check(records.last.score == 2625 and records.profile.personal_bests.Modified.score == 2625,"modified PB")
	m.start_mode("Standard",[],22334)
	await ready_scene()
	var profile: Dictionary = records.profile.duplicate(true)
	p.god_mode = true
	p.god_mode = false
	records.finish(m,p,true)
	check(records.profile == profile,"debug is permanently unranked")
	m.start_mode("Standard",[],22334)
	await ready_scene()
	m.total_kills = 12
	records.finish(m,p,false)
	check(not records.profile.personal_bests.has("Standard"),"retirement has no PB")
	m.start_mode("Standard",[],22334)
	await ready_scene()
	m.total_kills = 10
	records.finish(m,p,true)
	check(records.profile.personal_bests.Standard.score == 100 and records.profile.personal_bests.Perry.score == 100,"standard and class PB")
	check(not backup.export_json(false).is_empty(),"mixed history validates")

func events() -> void:
	m.reset_run_state()
	m.depth = 3
	m.rules.mods = ["Iron Horde","Rapid Assault","Deadly Arsenal","Expensive Supplies"]
	m.rules.mode = "Modified"
	change_scene_to_file(Codec.scene_path("boss_arena"))
	await ready_scene()
	var shop = load("res://PerryParry/scripts/dungeon_site.gd").new()
	check(shop._price("heal") == 5 and shop._price("item") == 90,"price scaling and rounding")
	shop.free()
	var d = current_scene.get_node("RunDirector")
	d.arena_completed = true
	d.start_overtime()
	d.set_process(false)
	var e = d.events
	e.tick(d,25.0)
	check(e.pending in ["Swarm","Crossfire","Brute Force"] and e.active == "","five second warning")
	for name in e.LENGTH:
		e.pending = name
		e.tick(d,e.next-e.elapsed)
		await process_frame
		check(e.active == name,"event " + name)
		if name == "Furnace Surge":
			check(e.vents.surge and e.vents.room.hazards.size() == 3,"three vents")
		elif name == "Guardian Return":
			check(is_instance_valid(e.guardian) and e.guardian.overtime_spawn and e.guardian.trial,"guardian return")
			check(e.guardian.max_health == roundi(e.guardian.boss_base_hp * [1.0,1.6][e.guardian.kind] * 0.2 * 1.15),"guardian scaling")
			check(e.guardian._attack_damage(20) == 19,"guardian damage scaling")
			e.guardian.defeated.emit()
		else:
			check(not d.active_wave_enemies.is_empty(),"event spawns")
			for enemy in d.active_wave_enemies:
				check(not enemy.has_method("_attack_damage") and  enemy.overtime_spawn and enemy.global_position.distance_to(p.global_position) >= 224,"regular spawn safety")
				check(enemy.health_multiplier > 1.0 and enemy.damage_multiplier > 1.0,"enemy scaling")
		e.tick(d,e.until-e.elapsed)
		check(e.active == "" and e.choose(m.rules) != name,"cleanup and no repeat")
		for enemy in d.active_wave_enemies: enemy.queue_free()
		await process_frame
	check(m.rules.events == 6 and e.guardian_ready == 300,"event bonuses and guardian cooldown")
	e.next = 300
	e.elapsed = 295
	e.pending = "Guardian Return"
	e.tick(d,5.0)
	await process_frame
	e.tick(d,20.0)
	check(m.rules.events == 6,"no guardian bonus without a defeat")
