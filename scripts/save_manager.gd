extends RefCounted

const Codec := preload("res://PerryParry/scripts/save_codec.gd")
const Store := preload("res://PerryParry/scripts/save_store.gd")
var manager
var dir := ""
var resume_scene := ""
var pending_scene := ""
var quiet := 0.0
var error := ""
var checkpoint_path: String:
	get: return dir.path_join("run_save.json")

func _init(owner) -> void:
	manager = owner

func reset() -> void:
	resume_scene = ""
	pending_scene = ""
	quiet = 0

func exists() -> bool:
	return not dir.is_empty() and FileAccess.file_exists(checkpoint_path)

func read_checkpoint() -> Dictionary:
	error = ""
	if not exists(): return {}
	if manager.records.save_error or FileAccess.file_exists(dir.path_join(Store.MARKER)):
		error = "Profile recovery required."
		return {}
	var data = Store.parse(Store.read_file(checkpoint_path))
	var state := Codec.decode(manager,data,manager.records.profile.get("finalized",{}))
	if state.is_empty():
		error = "Checkpoint damaged, completed or incompatible."
	return state

func invalidate_run(id: String) -> void:
	if not manager.rules.can_save() or not exists(): return
	var raw = Store.parse(Store.read_file(checkpoint_path))
	if raw is Dictionary and raw.get("current") is Dictionary and raw.current.get("run_id") == id:
		invalidate()

func invalidate() -> bool:
	pending_scene = ""
	if not exists(): return true
	if FileAccess.file_exists(dir.path_join(Store.MARKER)):
		error = "Profile recovery required."
		return false
	if not Store.remove(checkpoint_path):
		error = "Could not remove checkpoint."
		return false
	Store.sync()
	return true

func schedule(scene: Node) -> void:
	if not dir.is_empty() and manager.rules.can_save() and not manager.records.practice:
		pending_scene = scene.scene_file_path

func tick(delta: float) -> void:
	if dir.is_empty() or manager.dungeon.is_empty() or manager.records.current.is_empty():
		return
	quiet += delta
	if pending_scene.is_empty(): return
	var scene = manager.get_tree().current_scene
	if not scene or pending_scene != scene.scene_file_path:
		pending_scene = ""
		return
	var player = manager.get_tree().get_first_node_in_group("Player")
	if reason(player).is_empty():
		if not save(player):
			player.hud.show_banner_message(error, Color.ORANGE, 4.0)
		pending_scene = ""

func reason(player) -> String:
	var m = manager
	if not m.rules.can_save(): return "Daily, Replay and Practice runs cannot be saved"
	if dir.is_empty() or m.records.save_error or FileAccess.file_exists(dir.path_join(Store.MARKER)):
		return "Profile storage unavailable"
	if not player or player.health <= 0 or m.dungeon.is_empty() or m.records.current.is_empty() or m.records.practice or player.god_mode:
		return "Only live Standard and Modified runs can be saved"
	if m.records.current.wins or m.overtime_scaling:
		return "Victory recorded. Overtime cannot be saved"
	if player.upgrade_in_progress or not player.pending_upgrade_queue.is_empty():
		return "Finish choosing upgrades"
	if player.is_parrying or player.is_dashing or player.horizon_timer > 0 or not player.wakes.is_empty():
		return "Wait for active abilities to end"
	var tree = player.get_tree()
	var scene = tree.current_scene
	if not scene or not resume_scene.is_empty(): return "Wait for travel to finish"
	for door in tree.get_nodes_in_group("Doors"):
		if door.transitioning: return "Wait for travel to finish"
	var director = tree.get_first_node_in_group("RunDirector")
	if director:
		if not director.arena_completed or director.is_overtime_active or director.is_spawning:
			return "Clear the entire arena first"
	elif not scene.has_method("safe_chamber") or not scene.safe_chamber(scene.tiles.local_to_map(player.position),m.dungeon):
		return "Return to a cleared chamber or disarm the trap"
	for enemy in tree.get_nodes_in_group("Enemies"):
		if enemy.global_position.distance_to(player.global_position) <= 640:
			return "Enemies nearby"
	for shot in tree.get_nodes_in_group("Projectiles"):
		if not shot.is_queued_for_deletion() and shot.has_method("is_hostile_to") and shot.is_hostile_to(player):
			return "Hostile projectiles active"
	if tree.has_group("PendingLoot"):
		return "Waiting for rewards"
	if quiet < 3.0 and pending_scene.is_empty():
		return "Wait three seconds after combat"
	return ""

func save(player) -> bool:
	error = reason(player)
	if not error.is_empty(): return false
	var scene = player.get_tree().current_scene
	var m = manager
	if scene.has_method("safe_chamber"):
		m.dungeon.location = scene.tiles.local_to_map(player.position)
	m.save_player_state(player)
	m.save_current_scene_state(scene)
	var data := Codec.capture(m,player,scene.scene_file_path.get_file().get_basename())
	var text := JSON.stringify(data,"",true,true)
	if text.to_utf8_buffer().size() > Store.LIMIT or Codec.decode(m,JSON.parse_string(text),m.records.profile.get("finalized",{})).is_empty():
		error = "Checkpoint validation failed. Previous save kept."
		return false
	if not Store.write_file(checkpoint_path,text):
		error = "Checkpoint write failed. Previous save kept."
		return false
	Store.sync()
	return true

func continue_run() -> bool:
	var state := read_checkpoint()
	if state.is_empty(): return false
	var m = manager
	var previous_class: int = m.build_index
	var previous_cards: Dictionary = m.disabled_cards.duplicate()
	m.reset_run_state()
	m.rules.restore(state.rules)
	for key in Codec.RUN:
		m.set(key,state[key])
	m.disabled_cards.clear()
	for id in state.disabled:
		m.disabled_cards[id] = true
	m.run_seed = int(state.run_seed)
	m.dungeon = state.world
	m.cleared_arena_rooms_count = m.dungeon.seals.size()
	m._refresh_difficulty()
	# The dungeon computes the safe return position from its regenerated gate.
	m.return_spawn_position = Vector2.ZERO
	m.scene_dropped_weapons = state.drops
	m.scene_shards = state.shards
	m.arena_broken = state.arena_broken
	m.saved_player_data = state.player
	m.has_saved_data = true
	m.records.current = state.current
	m.records.before = m.records.profile
	resume_scene = Codec.scene_path(state.scene)
	if m.get_tree().change_scene_to_file(resume_scene) != OK:
		m.reset_run_state()
		m.build_index = previous_class
		m.disabled_cards = previous_cards
		error = "Scene unavailable. Checkpoint kept."
		return false
	return true

func discard() -> bool:
	var state := read_checkpoint()
	if not state.is_empty():
		var records = manager.records
		records.profile.get_or_add("finalized",{})[state.current.run_id] = true
		records._save()
		if records.save_error:
			records.profile.finalized.erase(state.current.run_id)
			error = "Could not retire the checkpoint."
			return false
	return invalidate()

func confirm_new(parent: Node, start: Callable) -> void:
	if not exists():
		start.call()
		return
	var dialog := ConfirmationDialog.new()
	parent.add_child(dialog)
	dialog.title = "Replace saved run?"
	dialog.dialog_text = "Starting a new run will permanently discard your checkpoint."
	dialog.ok_button_text = "Replace run"
	dialog.confirmed.connect(func():
		if discard():
			start.call()
		else:
			var warning := AcceptDialog.new()
			parent.add_child(warning)
			warning.dialog_text = error
			preload("res://PerryParry/scripts/upgrade_skin.gd").dialog(warning)
			warning.popup_centered())
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free())
	preload("res://PerryParry/scripts/upgrade_skin.gd").dialog(dialog,true)
	dialog.popup_centered()
