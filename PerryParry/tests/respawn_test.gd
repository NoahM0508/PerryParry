extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func run() -> void:
	var music = root.get_node("MusicManager")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	await process_frame
	for track in ["main", "boss"]:
		music.call("play_" + track + "_theme")
		var audio: AudioStreamPlayer = music.audio_player
		if music.can_play():
			audio.play(6.0)
			await create_timer(0.15).timeout
			check(audio.get_playback_position() > 5.0, "Playback advanced before restart")
		var player = current_scene.get_node("Perry")
		player.show_game_over_screen()
		current_scene.find_child("RestartButton", true, false).pressed.emit()
		await scene_changed
		await process_frame
		check(not paused and music.current_track_name == "main" and audio.stream == music.main_theme, "Restart from " + track + " selects dungeon theme")
		if music.can_play():
			check(audio.playing and audio.get_playback_position() < 3.0, "Restart rewinds " + track)
	for lethal_first in [true, false]:
		await death_on_level_up(lethal_first)
	print("Respawn failures: ", failures, " / audio driver: ", AudioServer.get_driver_name())
	if failures:
		quit(1)
	else:
		music.request_quit()

func death_on_level_up(lethal_first: bool) -> void:
	var manager = root.get_node("UpgradeManager")
	manager.start_mode("Standard", [], 4086074219)
	await scene_changed
	var player = current_scene.get_node("Perry")
	await create_timer(1.0).timeout
	player.gain_xp(80)
	var coins: int = manager.coins
	var history: int = manager.records.profile.history.size()
	var shard = load("res://PerryParry/scenes/xp_shard.tscn").instantiate()
	shard.position = player.position
	shard.xp_amount = 20
	shard.extra_coins = 1
	var lethal_hit := func(body):
		if body == player: player.take_damage(999)
	# The shard connects its pickup handler in _ready. Exercise both orders
	# in the same body_entered signal while physics queries are flushing.
	if lethal_first: shard.body_entered.connect(lethal_hit)
	current_scene.add_child(shard)
	if not lethal_first: shard.body_entered.connect(lethal_hit)
	await create_timer(1.0).timeout
	check(player.health == 0 and paused, "Game Over pauses the run")
	check(not has_group("UpgradeScreen") and not player.upgrade_in_progress and player.pending_upgrade_queue.is_empty(), "Game Over owns the only modal")
	check(manager.coins == coins + int(not lethal_first), "No posthumous coins")
	check(player.player_level == (1 if lethal_first else 2), "Only live pickups grant XP")
	check(manager.records.profile.history.size() == history + 1, "One finalized run")
	var restart := current_scene.find_child("RestartButton", true, false)
	check(restart != null and root.gui_get_focus_owner() == restart, "Restart owns keyboard focus")
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
	await create_timer(0.8).timeout
	check(current_scene != null and current_scene.get_node("Perry").health > 0 and not paused, "Enter restarts a playable run")
	check(manager.records.profile.history.size() == history + 1, "Retry did not double-count death")
	paused = false
