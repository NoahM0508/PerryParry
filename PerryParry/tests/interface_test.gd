extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",reason)

func finish() -> void:
	print("Interface: %d checks / %d failures" % [checks,failures])
	quit(1 if failures else 0)

func run() -> void:
	create_timer(20).timeout.connect(func():
		check(false,"timeout")
		finish())
	var m = root.get_node("UpgradeManager")
	if not m.saves.dir.is_empty() or not m.records.path.is_empty():
		check(false,"temporary profiles only")
		finish()
		return
	root.content_scale_size = Vector2i(1152,648)
	root.size = Vector2i(1152,648)
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	await settle()
	var menu = current_scene
	var footer = menu.get_node("Footer")
	var challenges = menu.get_node("Challenges")
	challenges.daily.button_pressed = true
	challenges.modified.button_pressed = true
	await settle()
	for column in challenges.sides:
		fits(column,"dropdown")
		check(column.get_global_rect().end.y < footer.global_position.y,"clears footer")
	fits(footer,"footer")
	check(menu.get_node("VBoxContainer").get_global_rect().end.y < footer.global_position.y,"footer clears quit")
	footer.get_child(0).pressed.emit()
	await settle()
	var credits = menu.get_child(-1)
	check(credits is AcceptDialog and credits.visible,"credits")
	credits.hide()
	var backup = menu.get_node("VBoxContainer").get_children().filter(func(b): return b.text == "Save backups").front()
	backup.pressed.emit()
	await settle()
	var dialog = menu.get_children().filter(func(n): return n is ConfirmationDialog).front()
	check(dialog.visible and dialog.include_run.button_pressed,"backup dialog")
	dialog.hide()
	var build = menu.build_panel
	build.open()
	for pool in 4:
		build._show_pool(pool)
		await settle()
		fits(build.cards.get_parent().get_parent(),"build %d" % pool)
		check(build.cards.size.x <= build.cards.get_parent().size.x,"deck width %d" % pool)
	build.hide()
	var settings = menu.options_panel
	settings.open()
	await settle()
	fits(settings.content.get_parent(),"settings")
	root.content_scale_size = Vector2i(960,540)
	root.size = root.content_scale_size
	await settle()
	fits(settings.content.get_parent(),"settings small")
	settings._select_tab(settings.Tab.ACCESSIBILITY)
	await settle()
	fits(settings.content.get_parent(),"accessibility small")
	var manager = root.get_node("SettingsManager")
	for key in ["ReducedImpacts","ClearWarnings"]:
		var choice = settings.content.find_child(key, true, false)
		check(choice != null and choice.selected == 0, key + " default")
		choice.item_selected.emit(1)
		check(manager.values[key] == 1,key + " selectable")
	settings._confirm_reset()
	await settle()
	check(root.gui_get_focus_owner().text == "Cancel", "Reset defaults to cancel")
	root.gui_get_focus_owner().pressed.emit()
	check(manager.values.ClearWarnings == 1 and not settings.confirming_reset, "Cancel retains preferences")
	settings._confirm_reset()
	settings.content.get_child(-1).pressed.emit()
	check(manager.values.ReducedImpacts == 0 and manager.values.ClearWarnings == 0,"accessibility defaults restored")
	settings._select_tab(settings.Tab.CONTROLS)
	await settle()
	fits(settings.content.get_parent(),"controls")
	settings._listen("Space")
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	settings._input(cancel)
	await settle()
	check(settings.waiting.is_empty() and settings.binding_buttons.Space.has_focus(),"cancel remap")
	settings._listen("Space")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_START
	pad.pressed = true
	settings._input(pad)
	await settle()
	check(settings.waiting.is_empty() and not manager.pad_bindings.has("Space") and settings.message.text != "Already bound to Pause","Controller cancels remap")
	manager.values.VSync = 1 - manager.values.VSync
	settings._apply()
	settings.rollback.start(5.0)
	await settle()
	check("5 s" in settings.message.text,"Display countdown updates")
	settings._input(cancel)
	check(manager.values.VSync == settings.previous.VSync and settings.rollback.is_stopped() and not settings.is_processing(),"Cancel reverts display and stops countdown")
	settings.hide()
	root.content_scale_size = Vector2i(1152,648)
	root.size = root.content_scale_size
	m.start_mode("Standard",[],12345)
	await scene_changed
	await process_frame
	await process_frame
	var player = current_scene.perry
	var hud = player.hud
	var prefs = root.get_node("SettingsManager")
	hud.show_banner_message("Guardian Return   /   Defeat the guardian before time runs out",Color.WHITE,10)
	for pair in CombatStats.SYNERGIES.values():
		for id in pair: player.combat_stats.ranks[id] = 3
	player.temp_shield = 12
	player.riposte_ready = true
	m.rules.mode = "Modified"
	m.rules.mods = m.Rules.MODS.keys().slice(0,4)
	hud._refresh_badge()
	for scale in [75,100,130]:
		prefs.values.GUI = scale
		prefs.apply_live()
		await settle()
		var score = hud.get_node("Control/RunScore")
		var tier = hud.get_node("%DifficultyBar")
		check(not hud.vitals.get_global_rect().intersects(tier.get_global_rect()),"left HUD margin")
		check(not score.get_global_rect().intersects(tier.get_global_rect()),"score margin")
		check(not hud.banner_label.get_global_rect().intersects(score.get_global_rect()) and not hud.banner_label.get_global_rect().intersects(hud.vitals.get_global_rect()),"banner fits")
		check(hud.vitals.get_global_rect().end.y < hud.inventory_panel.global_position.y,"inventory margin")
		check(hud.cooldown_panel.synergies.size() == 7 and hud.cooldown_panel.badge.visible,"synergy badge")
		check("Shield 12" in hud.class_label.text and "Riposte" in hud.cooldown_panel.effects.text,"status")
		check("pts" in hud.points_label.text and "4 mods" in hud.mode_label.text,"score and modifier count")
	var gun = player.weapon_holder.get_weapon()
	gun.current_ammo = 1
	gun.reload()
	await settle()
	check("Reload" in hud.ammo_panel.ammo_label.text and hud.ammo_panel.rounds.visible,"reload feedback")
	var pause = player.get_node("Camera2D/PauseMenu")
	pause.frame_times.clear()
	check(pause.frame_summary().is_empty(),"No estimates before warm-up")
	for i in 100:
		pause.frame_times.append(10000 if i < 95 else 30000)
	check(pause.frame_summary() == "91 FPS avg   /   10.0 ms p95   /   30.0 ms worst","Frame timing units and percentile")
	pause.toggle_pause()
	await settle()
	check(pause.frame_times.size() == 100 and pause.last_frame_us == 0,"Pause excluded from frame timing")
	fits(pause.actions.get_parent(),"pause")
	check(pause.loadout.size.y > pause.loadout_scroll.size.y,"expanded loadout")
	pause.toggle_pause()
	m.total_kills = 2000
	m.records.finish(m,player,true)
	var screen = load("res://PerryParry/scripts/game_over_screen.gd").new()
	current_scene.add_child(screen)
	await settle()
	var restart = current_scene.find_child("RestartButton",true,false)
	fits(restart.get_parent().get_parent(),"death summary")
	restart.get_parent().get_child(1).pressed.emit()
	await settle()
	fits(restart.get_parent().get_parent(),"breakdown")
	paused = false
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_changed
	var results = current_scene.records_panel
	results.open()
	results._show_tab(results.HISTORY)
	await settle()
	fits(results.body.get_parent().get_parent(),"history")
	finish()

func settle() -> void:
	for i in 4: await process_frame

func fits(control: Control, label: String) -> void:
	var rect := control.get_global_rect()
	print("Layout ",label," ",rect)
	check(root.get_visible_rect().encloses(rect),label + " fits")
