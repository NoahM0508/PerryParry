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
	print("Respawn failures: ", failures, " / audio driver: ", AudioServer.get_driver_name())
	if failures:
		quit(1)
	else:
		music.request_quit()
