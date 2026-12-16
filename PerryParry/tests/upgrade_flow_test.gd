extends SceneTree

var failures := 0
var checks := 0
var manager: Node
var screen_scene: PackedScene
var world: Node2D
var completed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + message)

func _run() -> void:
	create_timer(45.0).timeout.connect(func():
		push_error("Upgrade tests timed out")
		quit(1))
	manager = root.get_node("UpgradeManager")
	Input.use_accumulated_input = false
	root.get_node("SettingsManager").reset_defaults()
	screen_scene = load("res://PerryParry/scenes/upgrade_screen.tscn")
	world = Node2D.new()
	root.add_child(world)
	current_scene = world
	root.size = Vector2i(1152, 720)
	var original_player: Array[UpgradeData] = manager.player_upgrades.duplicate()
	var original_parry: Array[UpgradeData] = manager.parry_upgrades.duplicate()
	var original_core: Array[UpgradeData] = manager.core_upgrades.duplicate()
	test_live_parry_deck()
	test_decks()
	await test_screen()
	await test_empty_deck()
	manager.player_upgrades = original_player
	manager.parry_upgrades = original_parry
	manager.core_upgrades = original_core
	await test_player_queue()
	check(checks >= 30, "All test sections completed")
	paused = false
	world.queue_free()
	await process_frame
	print("Upgrade tests finished: %d failure(s), %d checks" % [failures, checks])
	quit(1 if failures else 0)

func test_live_parry_deck() -> void:
	var upgrades := PlayerUpgrades.new()
	var parry := UpgradeData.UpgradeType.PARRY
	var ids := ["bullet_vortex", "chronoshift"]
	var available: Array = manager.get_candidate_pool(parry, upgrades)
	var count: int = available.size() + manager.get_candidate_pool(UpgradeData.UpgradeType.CORE, upgrades).size()
	var shown := {}
	var hand: Array[UpgradeCardData] = manager.generate_parry_cards(upgrades)
	manager.rerolls_remaining = 11
	for i in ceili(count / 3.0):
		if i > 0:
			hand = manager.reroll_cards(upgrades, "parry", hand, shown)
		for card in hand:
			shown[card.upgrade.id] = card
	check(shown.size() == count, "Rerolls cover the eligible parry deck")
	for id in ids:
		check(shown.has(id) and manager.apply_card(shown[id], upgrades), id + " available in parry deck")
	var eligible: Array = manager.remove_maxed(manager.get_candidate_pool(parry, upgrades), upgrades)
	for id in ids:
		var data: UpgradeData = manager.get_upgrade_by_id(id)
		check(data in eligible and data.max_level == 5, id + " can be upgraded again")
		for i in range(4):
			check(manager.apply_card(manager.build_card(data, upgrades), upgrades), id + " gains rank")
		check(not manager.apply_card(manager.build_card(data, upgrades), upgrades), id + " stops at rank five")
		check(manager.get_upgrade_by_id(id) in manager.get_candidate_pool(parry, PlayerUpgrades.new()), id + " returns next run")
	manager.reset_run_state()

func make_upgrade(id: String, type: UpgradeData.UpgradeType = UpgradeData.UpgradeType.PLAYER) -> UpgradeData:
	var upgrade := UpgradeData.new()
	upgrade.id = id
	upgrade.title = id.capitalize()
	upgrade.description = "Test upgrade"
	upgrade.type = type
	upgrade.stat_name = "damage"
	upgrade.max_level = 2
	return upgrade

func test_decks() -> void:
	manager.player_upgrades.clear()
	manager.parry_upgrades.clear()
	manager.core_upgrades.clear()
	for i in range(8):
		manager.player_upgrades.append(make_upgrade("upgrade_%d" % i))
	var capped: UpgradeData = manager.player_upgrades[0]
	var once: UpgradeData = manager.player_upgrades[1]
	once.repeatable = false
	var upgrades := PlayerUpgrades.new()
	upgrades.player_levels[capped.id] = 2
	upgrades.player_levels[once.id] = 1
	var eligible: Array[UpgradeData] = manager.remove_maxed(manager.get_candidate_pool(0, upgrades), upgrades)
	check(capped not in eligible and once not in eligible, "Maxed and non-repeatable upgrades are excluded")
	upgrades.max_upgrade_slots = 2
	check(manager.generate_player_cards(upgrades).is_empty(), "Configured slot limit blocks new upgrades")
	upgrades.player_levels.clear()
	upgrades.player_levels[capped.id] = 0
	check(manager.get_used_slots(0, upgrades) == 0 and capped in manager.get_available_upgrades(0, upgrades), "Zero-level dictionary entries do not consume slots")
	manager.player_upgrades.append(capped)
	var cards: Array[UpgradeCardData] = manager.generate_player_cards(upgrades)
	var ids: Array[String] = []
	for card in cards:
		ids.append(card.upgrade.id)
	check(cards.size() == 3 and ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2], "Offers contain three distinct upgrades")
	manager.reset_run_state()
	var rerolled: Array[UpgradeCardData] = manager.reroll_cards(upgrades, "player", cards)
	var fresh := true
	for card in rerolled:
		fresh = fresh and card.upgrade.id not in ids
	check(fresh and rerolled.size() == 3 and manager.rerolls_remaining == 0, "Reroll prefers unseen cards and spends one token")
	check(manager.reroll_cards(upgrades, "player", rerolled).is_empty(), "No reroll is possible without a token")
	manager.reset_run_state()
	check(manager.rerolls_remaining == 1, "New run restores the reroll budget")
	var chosen: UpgradeCardData = cards[0]
	chosen.bonus_amount = 16.0
	check(manager.apply_card(chosen, upgrades), "Valid card applies")
	check(upgrades.get_upgrade_level(chosen.upgrade.id, 0) == 1 and upgrades.player_bonus_values[chosen.upgrade.id] == 16.0, "Rarity changes power, not number of levels")
	check(not manager.apply_card(chosen, upgrades), "Stale or double-applied card is rejected")
	var core := make_upgrade("core", UpgradeData.UpgradeType.CORE)
	core.uncapped = true
	manager.core_upgrades.append(core)
	upgrades.core_levels[core.id] = 20
	check(core in manager.remove_maxed(manager.core_upgrades, upgrades), "Explicit uncapped progression remains available")
	core.uncapped = false
	check(manager.remove_maxed(manager.core_upgrades, upgrades).is_empty(), "Finite core upgrades obey their limits")
	manager.core_upgrades.clear()

func new_screen(upgrades: PlayerUpgrades, pool: String = "player") -> Node:
	var screen = screen_scene.instantiate()
	world.add_child(screen)
	screen.upgrade_finished.connect(func(_skipped: bool): completed += 1)
	screen.open_upgrade_screen(upgrades, pool)
	return screen

func wait_choosing(screen: Node) -> void:
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if screen.state == screen.State.CHOOSING:
			return
	check(false, "Upgrade screen reached choosing state")

func key(code: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := InputEventKey.new()
	release.keycode = code
	release.physical_keycode = code
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func test_screen() -> void:
	var upgrades := PlayerUpgrades.new()
	var screen = new_screen(upgrades)
	screen.confirm_upgrade()
	screen.skip_upgrade()
	check(screen.state == screen.State.OPENING, "Opening blocks accidental confirmation and skip")
	await wait_choosing(screen)
	check(paused and screen.selected_card_data == null and screen.confirm_button.disabled, "Screen opens paused without a selection")
	for i in 6:
		key(KEY_SPACE)
	check(screen.state == screen.State.CHOOSING and screen.selected_card_data == null, "Mashing parry cannot select or accept a reward")
	key(KEY_DOWN)
	check(screen.reroll_button.has_focus(), "Down enters the action row")
	key(KEY_RIGHT)
	check(screen.skip_button.has_focus() and screen.selected_card_data == null, "Right skips disabled Confirm without selecting a card")
	key(KEY_SPACE)
	check(screen.state == screen.State.CHOOSING, "Parry cannot activate Skip")
	key(KEY_LEFT)
	check(screen.reroll_button.has_focus(), "Left stays on the action row")
	key(KEY_SPACE)
	check(manager.rerolls_remaining == 1, "Parry cannot spend a reroll")
	key(KEY_UP)
	check(screen.card_container.get_child(0).click_button.has_focus(), "Up returns to the first card")
	var first: UpgradeCardData = screen.offered_cards[0]
	screen.card_container.get_child(0).click_button.pressed.emit()
	check(screen.selected_card_data == first and upgrades.player_levels.is_empty(), "Click selects without granting an upgrade")
	check(screen.card_container.get_child(0).is_selected and screen.card_container.get_child(1).modulate.r < 1.0, "Selection highlights one card and dims the others")
	key(KEY_DOWN)
	key(KEY_RIGHT)
	check(screen.confirm_button.has_focus() and screen.selected_card_data == first, "Enabled Confirm receives focus without changing selection")
	key(KEY_LEFT)
	key(KEY_UP)
	key(KEY_RIGHT)
	check(screen.selected_card_data == screen.offered_cards[1], "Keyboard navigation changes selection")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	pad.pressed = true
	Input.parse_input_event(pad)
	Input.flush_buffered_events()
	pad = pad.duplicate()
	pad.pressed = false
	Input.parse_input_event(pad)
	Input.flush_buffered_events()
	check(screen.selected_card_data == screen.offered_cards[2], "Gamepad navigation changes selection")
	screen.reroll_cards()
	check(screen.selected_card_data == null and screen.confirm_button.disabled and screen.reroll_button.disabled, "Reroll clears selection and disables exhausted budget")
	check(screen.card_container.get_child_count() == 3, "Reroll replaces rather than accumulates cards")
	screen.select_card(first)
	check(screen.selected_card_data == null, "An old offer cannot be selected after reroll")
	key(KEY_ENTER)
	check(screen.selected_card_data != null and upgrades.player_levels.is_empty(), "First accept selects the focused card")
	key(KEY_ENTER, true)
	check(screen.state == screen.State.CHOOSING, "Held-key echo cannot confirm")
	if "capture" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("perry-upgrade-selection.png"))
	var chosen: UpgradeCardData = screen.selected_card_data
	key(KEY_SPACE, true)
	key(KEY_SPACE)
	check(screen.state == screen.State.CHOOSING and upgrades.player_levels.is_empty(), "Parry cannot confirm even after deliberate selection")
	key(KEY_ENTER)
	check(screen.state == screen.State.CLOSING, "Default Confirm starts confirmation")
	screen.confirm_upgrade()
	screen.skip_upgrade()
	await screen.upgrade_finished
	check(completed == 1 and upgrades.get_upgrade_level(chosen.upgrade.id, chosen.upgrade.type) == 1, "Enter confirms once; repeated confirm/skip cannot double-apply")
	check(not paused and not screen.visible, "Standalone completion restores pause and hides screen")
	screen.queue_free()
	await process_frame
	paused = true
	screen = new_screen(upgrades)
	await wait_choosing(screen)
	screen.skip_upgrade()
	await screen.upgrade_finished
	check(paused and completed == 2, "Previously paused callers stay paused after skipping")
	screen.queue_free()
	await process_frame
	screen = new_screen(upgrades)
	await wait_choosing(screen)
	var card = screen.card_container.get_child(1)
	var data: UpgradeCardData = card.card_data
	var level := upgrades.get_upgrade_level(data.upgrade.id, data.upgrade.type)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.double_click = true
	card.click_button.pressed.emit()
	card.click_button.gui_input.emit(click)
	card.click_button.gui_input.emit(click)
	screen.confirm_upgrade()
	check(screen.state == screen.State.CLOSING, "Double-click confirms selection")
	await screen.upgrade_finished
	check(completed == 3 and upgrades.get_upgrade_level(data.upgrade.id, data.upgrade.type) == level + 1, "Double-click applies exactly once")
	screen.queue_free()
	await process_frame
	paused = false

func test_empty_deck() -> void:
	manager.player_upgrades.clear()
	manager.parry_upgrades.clear()
	manager.reset_run_state()
	var upgrades := PlayerUpgrades.new()
	var no_cards: Array[UpgradeCardData] = []
	check(manager.reroll_cards(upgrades, "parry", no_cards).is_empty() and manager.rerolls_remaining == 1, "Empty reroll does not consume a token")
	var screen = new_screen(upgrades, "parry")
	await wait_choosing(screen)
	check(screen.offered_cards.is_empty() and screen.confirm_button.disabled and screen.reroll_button.disabled and not screen.skip_button.disabled, "Empty deck offers skip without trapping the player")
	screen.skip_upgrade()
	await screen.upgrade_finished
	screen.queue_free()
	await process_frame

func test_player_queue() -> void:
	manager.reset_run_state()
	var player = load("res://PerryParry/scenes/Perry.tscn").instantiate()
	player.god_mode = false
	player.upgrades = PlayerUpgrades.new()
	world.add_child(player)
	player.set_physics_process(false)
	player.health = 50
	player.pending_upgrade_queue.assign(["player", "parry"])
	player.process_upgrade_queue()
	var screen = get_first_node_in_group("UpgradeScreen")
	check(not player.hud.visible, "HUD is hidden while choosing queued upgrades")
	await wait_choosing(screen)
	screen.reroll_cards()
	screen.skip_upgrade()
	await screen.upgrade_finished
	await process_frame
	check(player.health == 75 and player.upgrade_in_progress and paused, "Skip heals exactly 25 HP and next queued reward stays paused")
	var screens := get_nodes_in_group("UpgradeScreen")
	check(screens.size() == 1, "Completed screens are freed between queued rewards")
	screen = screens[0]
	await wait_choosing(screen)
	check(screen.pool_type == "parry" and screen.reroll_button.disabled, "Next queue item uses the parry pool and shared run budget")
	screen.select_card(screen.offered_cards[0])
	var chosen: UpgradeCardData = screen.selected_card_data
	if "capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(1152, 648)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("perry-upgrade-real-cards.png"))
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.pressed = true
	Input.parse_input_event(accept)
	Input.flush_buffered_events()
	accept = accept.duplicate()
	accept.pressed = false
	Input.parse_input_event(accept)
	Input.flush_buffered_events()
	check(screen.state == screen.State.CLOSING, "Gamepad accept confirms a selected card")
	await screen.upgrade_finished
	await process_frame
	check(not paused and not player.upgrade_in_progress and player.pending_upgrade_queue.is_empty(), "Confirm completes the queue and resumes gameplay")
	check(player.hud.visible, "HUD visibility is restored after the queue")
	check(player.upgrades.get_upgrade_level(chosen.upgrade.id, chosen.upgrade.type) == 1, "Queued confirmation updates the actual player's resource")
	check(get_nodes_in_group("UpgradeScreen").is_empty(), "No hidden upgrade screens remain")
	player.health = player.max_health - 5
	player.pending_upgrade_queue.append("player")
	player.process_upgrade_queue()
	screen = get_first_node_in_group("UpgradeScreen")
	await wait_choosing(screen)
	screen.skip_upgrade()
	await screen.upgrade_finished
	check(player.health == player.max_health, "Skip healing cannot exceed max HP")
	manager.save_player_state(player)
	manager.restore_player_state(player)
	check(manager.rerolls_remaining == 0, "Scene save/restore does not refill rerolls")
	manager.reset_run_state(player)
	check(manager.rerolls_remaining == 1, "Restart refills rerolls after a completed queue")
	player.queue_free()
	await process_frame
