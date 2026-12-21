extends SceneTree

const Store := preload("res://PerryParry/scripts/save_store.gd")
const Codec := preload("res://PerryParry/scripts/save_codec.gd")
const Backup := preload("res://PerryParry/scripts/save_backup.gd")
var failures := 0
var checks := 0
var m
var saves
var player
var dir: String
var backup
var original_id: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label)

func scene_ready() -> void:
	await scene_changed
	player = current_scene.get_node_or_null("Perry")
	await process_frame
	await process_frame

func grant(id: String) -> void:
	var card: UpgradeData = m.get_upgrade_by_id(id)
	for tier in [0,2,5]:
		var pick: UpgradeCardData = m.build_card(card,player.upgrades)
		pick.rarity = tier
		pick.bonus_amount = card.bonus_for(tier,m.RARITY_MULTIPLIERS[tier])
		check(m.apply_card(pick,player.upgrades),id + " applied")

func finish() -> void:
	print("Save and continue: %d failures, %d checks" % [failures,checks])
	quit(1 if failures else 0)

func run() -> void:
	create_timer(32).timeout.connect(func():
		check(false,"Timeout")
		finish())
	m = root.get_node("UpgradeManager")
	saves = m.saves
	dir = OS.get_temp_dir().path_join("perry-run-" + Crypto.new().generate_random_bytes(8).hex_encode())
	if DirAccess.make_dir_recursive_absolute(dir) != OK or not saves.dir.is_empty() or not m.records.path.is_empty():
		check(false,"Temporary storage required")
		finish()
		return
	saves.dir = dir
	m.records.load_profile(dir.path_join("records.json"))
	var settings = root.get_node("SettingsManager")
	backup = Backup.new(m,settings)
	m.reset_run_state()
	m.replay_seed = 124815
	m.build_index = 1
	change_scene_to_file(Codec.scene_path("generated_dungeon"))
	await scene_ready()
	var maze = current_scene
	original_id = m.records.current.run_id
	check(not saves.reason(player).is_empty(),"Initial safety delay")
	saves.quiet = 4
	check(saves.reason(player).is_empty(),"Starting chamber is safe " + saves.reason(player))
	player.upgrade_in_progress = true
	check(not saves.save(player),"Blocked during upgrade")
	player.upgrade_in_progress = false
	var shot = load("res://PerryParry/scenes/Pistol_Projectile.tscn").instantiate()
	maze.add_child(shot)
	check(not saves.save(player),"Blocked by hostile projectile")
	shot.queue_free()
	await process_frame
	for id in ["ricochet","parry_accuracy","bullet_vortex","chronoshift","riposte_capacitor","overclocked_chamber","dash_strike","slipstream_wake","volatile_mag","quickdraw","aegis_feedback","shockwave","ironclad_guard"]:
		grant(id)
	player.rebuild_stats()
	var value: float = player.upgrades.player_bonus_values.ricochet
	player.health = 63
	player.shield = 11
	player.temp_shield = 9
	player.riposte_ready = true
	player.passive_regen_bank = 0.75
	player.weapon_inventory.equip_weapon(Codec.Weapons.CATALOG[1],1)
	var gun = player.weapon_holder.get_weapon()
	gun.current_ammo = 2
	gun.battery_rounds = 1
	gun.reload()
	var shard = load("res://PerryParry/scenes/xp_shard.tscn").instantiate()
	shard.position = player.position + Vector2(180,0)
	shard.bonus_coin = true
	maze.add_child(shard)
	var drop = load("res://PerryParry/scenes/floor_weapon.tscn").instantiate()
	drop.stats = Codec.Weapons.CATALOG[3]
	drop.runtime_state = gun.snapshot_runtime()
	drop.position = player.position + Vector2(110,0)
	maze.add_child(drop)
	var d: Dictionary = m.dungeon
	var vault: Vector2i = maze.vaults.keys()[0]
	d.broken[vault] = true
	d.opened[maze.vaults[vault]] = true
	var pos: Vector2i = maze.landmark_pos
	var room: Dictionary = maze.rooms[pos]
	var template = maze.TEMPLATES[room.variant]
	d.broken[room.center + template.plate] = true
	d.disarmed[pos] = true
	var defenders: Array = maze._defender_cells(pos,template)
	for offset in defenders:
		d.dead[room.center+offset] = true
	d.ambush_visits[pos] = 3
	d.return_at[pos] = 44.0
	var route: Vector2i = maze.patrol_routes.keys()[0]
	d.patrol_dead[route] = true
	d.sold.heal = true
	d.blessings.stone = "armor"
	m.coins = 45
	m.band_kills = 12
	m.total_kills = 12
	m._refresh_difficulty()
	m.rerolls_remaining = 4
	m.records.current.parries = 12
	var saved: bool = saves.save(player)
	check(saved,"Write checkpoint " + saves.error)
	if not saved:
		finish()
		return
	var raw: String = Store.read_file(saves.checkpoint_path)
	var state: Dictionary = saves.read_checkpoint()
	check(state.player.weapon_runtime[0].reload_left > 0 and state.player.weapon_runtime[0].battery_rounds == 1,"Reload and Battery saved")
	check(state.player.passive_regen_bank == 0.75,"Fractional regen")
	check(state.world.patrol_dead.has(route) and state.world.return_at[pos] == 44 and state.world.ambush_visits[pos] == 3,"Patrol and reinforcement state")
	m.reset_run_state()
	m.build_index = 2
	check(saves.continue_run(),"Continue from disk")
	await scene_ready()
	check(m.records.current.run_id == original_id and m.records.current.parries == 12 and m.records.profile.history.is_empty(),"Record identity and progress")
	check(m.build_index == 1 and m.rerolls_remaining == 4 and m.coins == 45 and m.band_kills == 12,"Run counters and class")
	check(player.health == 63 and player.shield == 11 and player.temp_shield == 9 and player.riposte_ready,"Health and charge")
	check(player.upgrades.player_levels.ricochet == 3 and is_equal_approx(value,player.upgrades.player_bonus_values.ricochet),"Rarity separate from ranks")
	for key in CombatStats.SYNERGIES:
		if key != "Siphon Rounds":
			check(player.combat_stats.active(key),key + " rebuilt")
	check(player.weapon_inventory.slots[1] == Codec.Weapons.CATALOG[1] and player.weapon_holder.get_weapon().current_ammo == 2,"Equipped and reserve weapons")
	check(m.dungeon.opened.has(current_scene.vaults[vault]) and not current_scene.wall_cells.has(vault),"Vault remains open and spent")
	check(current_scene.get_node("TrapRoom").phase == 4 and m.dungeon.defenders[pos] == defenders,"Disarmed plate and defender roster")
	check(m.dungeon.sold.heal and m.dungeon.blessings.stone == "armor","Shop and shrine")
	check(get_nodes_in_group("LooseXP").any(func(x): return x.extra_coins == 1),"Loose XP and bonus coins")
	check(get_nodes_in_group("FloorWeapons").any(func(x): return x.stats == Codec.Weapons.CATALOG[3] and x.runtime_state.ammo == 2),"Floor weapon runtime")
	saves.quiet = 4
	var pause = player.get_node("Camera2D/PauseMenu")
	pause.toggle_pause()
	# Exercise the recovery UI without requiring a browser or starting a download.
	check(saves.save(player), "Live checkpoint for browser recovery")
	var checkpoint := Store.read_file(saves.checkpoint_path)
	pause.verifying_save = true
	pause.toggle_pause()
	pause._save_quit()
	check(paused and pause.visible and current_scene == player.get_parent(), "Pending verification blocks resume and repeat quit")
	pause.verifying_save = false
	pause._offer_backup()
	await process_frame
	var recovery: Array[Node] = pause.find_children("*", "ConfirmationDialog", false, false)
	check(recovery.size() == 1 and recovery[0].visible and recovery[0].ok_button_text == "Download backup", "Offer active run backup")
	if not recovery.is_empty():
		recovery[0].get_cancel_button().pressed.emit()
		await process_frame
	check(paused and pause.visible and m.records.current.run_id == original_id and Store.read_file(saves.checkpoint_path) == checkpoint, "Cancel keeps the run paused and checkpoint intact")
	check(pause.find_children("*", "ConfirmationDialog", false, false).is_empty(), "Recovery dialog cleaned up")
	pause._save_quit()
	await scene_ready()
	check(not current_scene.get_node("VBoxContainer/Continue").disabled and m.records.profile.history.is_empty(),"Save and quit does not retire")
	settings.values.GUI = 105
	settings.values.ClearWarnings = 1
	settings.values.ReducedImpacts = 1
	settings.bindings.Space = ["key",KEY_J]
	settings.pad_bindings.Space = JOY_BUTTON_RIGHT_STICK
	m.disabled_cards.armor = true
	var text: String = backup.export_json()
	check(not text.is_empty(),"Full backup " + backup.error)
	var before: String = Store.read_file(saves.checkpoint_path)
	var invalid: Dictionary = JSON.parse_string(text)
	var legacy: Dictionary = invalid.settings.duplicate(true)
	legacy.options.erase("ClearWarnings")
	legacy.options.erase("ReducedImpacts")
	check(not backup.preferences_config(legacy).is_empty(),"Pre-accessibility settings accepted")
	legacy.options.erase("Zoom")
	check(backup.preferences_config(legacy).is_empty(),"Required settings still validated")
	invalid.active_run.player.upgrades.player_levels.ricochet = 300
	var bad_rank := JSON.stringify(invalid)
	invalid.active_run.player.upgrades.player_levels.ricochet = 3
	invalid.active_run.player.inventory_slots[0] = "../bad"
	for bad in ["{","[]",text.replace('"version":1','"version":999'),bad_rank,JSON.stringify(invalid)]:
		check(not backup.restore(bad) and Store.read_file(saves.checkpoint_path) == before,"Malformed restore leaves disk untouched")
	invalid = JSON.parse_string(text)
	invalid.settings.options.GUI = 999
	check(not backup.restore(JSON.stringify(invalid)), "Reject out-of-range settings")
	invalid = JSON.parse_string(text)
	invalid.active_run.world.broken.append([[150,150],true])
	check(not backup.restore(JSON.stringify(invalid)), "Reject off-layout walls")
	invalid = JSON.parse_string(text)
	invalid.active_run.player.weapon_runtime[0].ammo = 9999999
	check(not backup.restore(JSON.stringify(invalid)), "Reject impossible magazine")
	var no_run: String = backup.export_json(false)
	check(backup.restore(no_run) and not saves.exists(),"Optional run excluded")
	settings.reset_defaults()
	m.disabled_cards.clear()
	check(backup.restore(text) and saves.exists(),"Full profile restore")
	check(settings.values.ClearWarnings == 1 and settings.values.ReducedImpacts == 1,"Accessibility preferences restored")
	check(settings.values.GUI == 105 and settings.bindings.Space[1] == KEY_J and settings.pad_bindings.Space == JOY_BUTTON_RIGHT_STICK,"Keyboard, controller and HUD scale restored")
	check(m.disabled_cards.has("armor"),"Build preferences restored")
	check(FileAccess.file_exists(dir.path_join("settings.cfg.previous")),"Rollback retained")
	var test_dir := dir.path_join("rollback")
	DirAccess.make_dir_absolute(test_dir)
	var old_path := test_dir.path_join("records.json")
	Store.write_file(old_path + ".previous","original")
	Store.write_file(old_path,"partial")
	Store.write_file(test_dir.path_join("restore.pending"),"1000")
	check(Store.recover(test_dir) and Store.read_file(old_path) == "original","Recover interrupted import")
	check(not Store.write_file(dir.path_join("missing/run_save.json"),"x"),"Failed write reported")
	m.records.begin("Perry",0,true)
	m.reset_run_state()
	check(saves.exists() and m.records.profile.history.is_empty(),"Practice reset preserves checkpoint")
	check(saves.continue_run(),"Continue imported backup")
	await scene_ready()
	check(not m.disabled_cards.has("armor"),"Saved deck independent from menu preferences")
	current_scene.gates[2]._on_body_entered(player)
	await scene_ready()
	var director = current_scene.get_node("RunDirector")
	check(not saves.save(player),"Cannot save mid-wave")
	# Expiring these on the last combat tick used to poison the next autosave.
	for key in ["dash_cooldown_timer","parry_cooldown_timer","crit_overload_timer","combo_timer"]:
		player.set(key,0.001)
	await physics_frame
	await physics_frame
	director.on_all_waves_completed()
	await physics_frame
	await physics_frame
	state = saves.read_checkpoint()
	check(state.get("scene") == "arena_room_1" and state.world.seals.has(2),"First trial autowrite preserves physical door 2")
	saves.quiet = 3
	m.dungeon.shop_sales.arena1.hp = true
	check(saves.save(player),"Save cleared trial")
	m.reset_run_state()
	check(saves.continue_run(),"Resume cleared trial")
	await scene_ready()
	director = current_scene.get_node("RunDirector")
	await create_timer(1.1).timeout
	check(director.arena_completed and not director.is_spawning and current_scene.get_node("ArenaDoor").is_unlocked,"No arena restart")
	check(get_nodes_in_group("DungeonSites").size() == 1 and get_first_node_in_group("DungeonSites").sold.has("hp"),"Merchant stock restored")
	current_scene.get_node("ArenaDoor")._on_body_entered(player)
	await scene_ready()
	check(m.cleared_arena_rooms_count == 1 and m.dungeon.seals.has(2),"Return preserves single seal")
	check(player.global_position == current_scene.gates[2].global_position + Vector2.DOWN * 64,"Return uses regenerated physical entrance")
	current_scene.gates[1]._on_body_entered(player)
	await scene_ready()
	current_scene.get_node("RunDirector").on_all_waves_completed()
	await physics_frame
	await physics_frame
	current_scene.get_node("ArenaDoor")._on_body_entered(player)
	await scene_ready()
	check(m.dungeon.seals.size() == 2,"Both seals restored")
	current_scene.gates[0]._on_body_entered(player)
	await scene_ready()
	check(not saves.save(player),"Mid-boss blocked")
	current_scene.get_node("RunDirector").on_all_waves_completed()
	await physics_frame
	await physics_frame
	state = saves.read_checkpoint()
	check(state.get("scene") == "boss_arena" and state.current.splits.size() == 1,"Boss checkpoint and split")
	m.reset_run_state()
	check(saves.continue_run(),"Resume boss merchant")
	await scene_ready()
	check(current_scene.get_node("ArenaDoor").descent_gate and current_scene.get_node("ArenaDoor").is_unlocked and m.records.current.splits.size() == 1,"Boss descent restored without duplicate split")
	current_scene.get_node("ArenaDoor")._on_body_entered(player)
	await scene_ready()
	await physics_frame
	await physics_frame
	state = saves.read_checkpoint()
	check(state.get("depth") == 2 and state.world.seals.is_empty() and state.previous_pacts.stone == 1,"New depth autosave with carried pact")
	m.reset_run_state()
	check(saves.continue_run(),"Resume after descent")
	await scene_ready()
	check(m.depth == 2 and m.pact_count("stone") == 1 and m.records.current.splits.size() == 1,"Depth seed and split restored")
	m.records.finish(m,player,true)
	m.records.finish(m,player,true)
	check(not saves.exists() and m.records.profile.totals.runs == 1 and m.records.profile.totals.deaths == 1,"Death commits once")
	Store.write_file(saves.checkpoint_path,raw)
	check(saves.read_checkpoint().is_empty() and not backup.restore(text),"Stale finalized run rejected")
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_ready()
	current_scene._on_start_button_pressed()
	var dialog = current_scene.get_child(-1)
	check(dialog is ConfirmationDialog and saves.exists(),"New run requires confirmation")
	dialog.confirmed.emit()
	await scene_ready()
	check(not saves.exists() and m.records.current.run_id != original_id,"New run invalidates previous checkpoint")
	saves.quiet = 4
	check(saves.save(player),"Create active checkpoint for retirement")
	var retired: String = Store.read_file(saves.checkpoint_path)
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_ready()
	current_scene._on_start_button_pressed()
	current_scene.get_child(-1).confirmed.emit()
	await scene_ready()
	check(not saves.exists() and Codec.decode(m,Store.parse(retired),m.records.profile.finalized).is_empty(),"New Run rejects older copy of discarded run")
	saves.quiet = 4
	grant("kinetic_battery")
	grant("shatter_guard")
	player.rebuild_stats()
	check(saves.save(player),"Second checkpoint")
	m.reset_run_state()
	check(saves.continue_run(),"Restore second build")
	await scene_ready()
	check(player.combat_stats.active("Siphon Rounds"),"Siphon restored independently of six-slot limit")
	m.records.clear_boss(m,player)
	check(not saves.exists() and not saves.save(player),"Victory invalidates and blocks overtime saves")
	m.records.finish(m,player,false)
	check(m.records.profile.totals.runs == 2 and m.records.profile.totals.wins == 1,"Victory and overtime commit once")
	var history_text: String = backup.export_json()
	check(not backup.restore(history_text),"Cannot replace profile while dungeon is loaded")
	m.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/main_menu.tscn")
	await scene_ready()
	check(not history_text.is_empty() and backup.restore(history_text) and m.records.profile.history.size() == 2, "Records, milestones and ledger round trip")
	finish()
