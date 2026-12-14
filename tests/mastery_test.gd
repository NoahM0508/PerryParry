extends SceneTree

const Mastery := preload("res://PerryParry/scripts/mastery.gd")
const Records := preload("res://PerryParry/scripts/run_records.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func capture(label: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://perry-mastery-" + label + ".png")

func run() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	var manager = root.get_node("UpgradeManager")
	var records = manager.records
	var base := OS.get_temp_dir().path_join("mastery-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var profile := base + ".json"
	var build := base + ".cfg"
	check(records.path.is_empty(), "No writes to game profile")
	for i in range(1, Mastery.THRESHOLDS.size()):
		var threshold: int = Mastery.THRESHOLDS[i]
		check(Mastery.rank(threshold-1) == i and Mastery.rank(threshold) == i+1, "Exact rank boundary")
	check(Mastery.rank(100000) == 5, "Mastery cap")
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	var menu = current_scene.build_panel
	menu.open()
	menu._reset()
	menu._show_pool(menu.MASTERY)
	var tab = menu.cards.get_child(0)
	tab.looks["2"].pressed.emit()
	tab.starters[true].pressed.emit()
	check(manager.looks.is_empty() and manager.alternate_starters.is_empty(), "No unearned rewards")
	await capture("fresh")
	# A version-one profile predating mastery already contains everything needed.
	var legacy: Dictionary = records.profile.duplicate(true)
	legacy.classes = {"Guardian":{"kills":100,"seals":2,"parries":100,"perfect":20}, "Runner":{"kills":1800}}
	legacy.milestones = ["perfect_ten", "full_chain"]
	var file := FileAccess.open(profile, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	records.load_profile(profile)
	menu._choose(1)
	tab = menu.cards.get_child(0)
	check(tab.xp == 440 and tab.rank_value == 3, "Existing class totals earn mastery")
	check(not manager.equip_look("Guardian", "4") and not manager.equip_look("Guardian", "first_clear"), "Reject unearned ranks and achievements")
	tab.looks["perfect_ten"].pressed.emit()
	tab.starters[true].pressed.emit()
	check(manager.player_tint() == Mastery.ACHIEVEMENTS.perfect_ten[1] and manager.starter(null) == Mastery.STARTERS.Guardian, "Equipped rewards")
	await capture("guardian")
	menu._choose(2)
	tab = menu.cards.get_child(0)
	tab.looks["5"].pressed.emit()
	tab.starters[true].pressed.emit()
	await capture("runner")
	menu._choose(0)
	check(manager.starter(Mastery.DEFAULT_STARTER) == Mastery.DEFAULT_STARTER, "Class choices do not leak")
	check(manager.equip_look("Perry", "full_chain") and not manager.equip_starter("Perry", true), "Global colors, class-specific starters")
	menu._choose(1)
	check(manager.save_build(build) == OK, "Save loadouts")
	menu._reset()
	manager.load_build(build)
	check(manager.build_index == 1 and manager.looks.Runner == "5" and manager.alternate_starters.Guardian, "Independent saved loadouts")
	menu.hide()
	await capture("home")
	current_scene._on_start_button_pressed()
	await scene_changed
	var hero = current_scene.perry
	check(hero.anim.self_modulate == Mastery.ACHIEVEMENTS.perfect_ten[1], "Player colors")
	check(hero.weapon_inventory.slots[0] == Mastery.STARTERS.Guardian, "Fresh run uses equipped starter")
	hero.weapon_inventory.equip_weapon(Mastery.DEFAULT_STARTER, 0)
	manager.save_player_state(hero)
	change_scene_to_file("res://PerryParry/scenes/arena_room_1.tscn")
	await scene_changed
	hero = current_scene.get_node("Perry")
	check(hero.weapon_inventory.slots[0] == Mastery.DEFAULT_STARTER, "Arena preserves actual inventory")
	manager.total_kills = 400
	records.clear_boss(manager, hero)
	check(records.profile.history[0].mastery_xp == 940 and "Verdigris" in records.profile.history[0].rewards, "Rank up on clear")
	manager.total_kills += 10
	hero.invincibility_timer = 0
	hero.take_damage(9999)
	await create_timer(0.65).timeout
	check(records.last.mastery_gain == 510 and records.last.mastery_xp == 950, "Overtime counts boss checkpoint once")
	await capture("over")
	var disk := Records.new()
	disk.load_profile(profile)
	check(Mastery.points(disk.profile.classes.Guardian) == 950 and disk.profile.history.size() == 1, "Profile persisted")
	check(manager.equip_look("Guardian","first_clear"), "Newly earned achievement")
	records.begin("Guardian", 17, true)
	manager.total_kills = 10000
	records.finish(manager, hero, true)
	check(Mastery.points(records.profile.classes.Guardian) == 950, "No practice points")
	manager.records = Records.new()
	manager.load_build(build)
	check(manager.player_tint() == manager.BUILD_TINTS[1] and manager.starter(null) == null, "Stale choices safely fall back")
	DirAccess.remove_absolute(profile)
	DirAccess.remove_absolute(build)
	print("Mastery failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()
