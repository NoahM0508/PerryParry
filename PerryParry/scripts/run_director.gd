extends Node
class_name RunDirector

signal wave_started(wave_index: int, total_waves: int)
signal wave_cleared(wave_index: int, total_waves: int)
signal all_waves_cleared()
signal overtime_started()

@export_category("Scene References")
@export var enemy_scene: PackedScene
@export var auto_start: bool = true
@export var spawn_points_path: NodePath = NodePath("SpawnPoints")
@export var exit_door_path: NodePath

@export_category("Wave Configuration")
## List of enemy counts for each wave in this arena.
## e.g., [10, 20, 30] for 3 waves in Arena 1
## e.g., [10, 20, 25, 30, 35, 45] for 6 waves in Arena 2
@export var wave_enemy_counts: Array[int] = [10, 20, 30]

## Time in seconds between individual enemy spawns during a wave
@export var spawn_interval: float = 1.0

@export_category("Overtime Settings")
@export var overtime_wave_delay: float = 4.0

var current_wave_index: int = 0
var enemies_spawned_in_wave: int = 0
var active_wave_enemies: Array[Node] = []
var is_spawning: bool = false
var arena_completed: bool = false
var is_overtime_active: bool = false
var boss_room := false
var finale := false
var finale_roster: Array[int] = []
const BOSS := preload("res://PerryParry/scenes/boss_enemy.tscn")
const Site := preload("res://PerryParry/scripts/dungeon_site.gd")
const XP_SHARD := preload("res://PerryParry/scripts/xp_shard.gd")

var spawn_timer: Timer
var overtime_timer: Timer
var events := preload("res://PerryParry/scripts/overtime_events.gd").new()
@onready var spawn_points_node: Node = get_node_or_null(spawn_points_path)

func _ready() -> void:
	add_to_group("RunDirector")
	var path := get_parent().scene_file_path
	boss_room = path.ends_with("/boss_arena.tscn")
	var depth := UpgradeManager.depth
	if boss_room:
		var exit = get_node(exit_door_path)
		exit.descent_gate = depth < 3
	elif depth > 1 and (path.ends_with("/arena_room_1.tscn") or path.ends_with("/arena_room_2.tscn")):
		var pairs := 2 if path.ends_with("/arena_room_2.tscn") else 1
		for extra in range(depth-1):
			wave_enemy_counts.append(20 + 5 * (extra+pairs))
		for pair in range(pairs):
			finale_roster.append(BossEnemy.Kind.OOZE)
			if depth == 3:
				finale_roster.append(BossEnemy.Kind.MAGE)
	var terrain = get_parent().get_node_or_null("TileMap")
	if terrain is TileMap and terrain.get_layers_count() >= 4:
		var variant := hash([UpgradeManager.dungeon.get("seed", 0), get_parent().scene_file_path])
		var details := preload("res://PerryParry/scripts/dungeon_details.gd").new()
		details.setup_arena(terrain, variant)
		var backdrop := preload("res://PerryParry/scripts/dungeon_backdrop.gd").new()
		backdrop.layout_seed = variant
		add_child(backdrop)

	spawn_timer = Timer.new()
	spawn_timer.one_shot = true
	spawn_timer.wait_time = max(0.2, spawn_interval)
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	add_child(spawn_timer)

	overtime_timer = Timer.new()
	overtime_timer.one_shot = false
	overtime_timer.wait_time = overtime_wave_delay
	overtime_timer.timeout.connect(_on_overtime_timer_timeout)
	add_child(overtime_timer)

	if not auto_start:
		return
	if UpgradeManager.saves.resume_scene == path:
		UpgradeManager.saves.resume_scene = ""
		arena_completed = true
		_restore_clear.call_deferred()
		return
	lock_exit_door()

	await get_tree().create_timer(1.0, false).timeout
	start_wave(0)

func _restore_clear() -> void:
	_open_shop()
	unlock_exit_door()
	var player = get_tree().get_first_node_in_group("Player")
	player.global_position = get_node(exit_door_path).global_position + Vector2(128,80)
	if boss_room:
		player.hud.on_boss_defeated(false)

func lock_exit_door() -> void:
	var door = get_node_or_null(exit_door_path)
	if door == null:
		var doors = get_tree().get_nodes_in_group("Doors")
		for d in doors:
			if d.get("is_exit_door") == true:
				door = d
				break
	if door and door.has_method("update_door_visuals"):
		door.is_unlocked = false
		door.update_door_visuals()

func unlock_exit_door() -> void:
	var doors = get_tree().get_nodes_in_group("Doors")
	for d in doors:
		if d.get("is_exit_door") == true and d.has_method("unlock"):
			d.unlock()

func start_wave(wave_index: int) -> void:
	if wave_index >= wave_enemy_counts.size():
		on_all_waves_completed()
		return

	current_wave_index = wave_index
	enemies_spawned_in_wave = 0
	active_wave_enemies.clear()
	is_spawning = true
	wave_started.emit(current_wave_index + 1, wave_enemy_counts.size())
	print("--- STARTING WAVE ", current_wave_index + 1, "/", wave_enemy_counts.size(), " (Target: ", wave_enemy_counts[current_wave_index], " enemies) ---")
	spawn_timer.start(maxf(0.2, spawn_interval))

func squad_cap() -> int:
	return 4 + floori((UpgradeManager.difficulty_tier() - 1) / 4.0)

func _alive_count() -> int:
	var count := 0
	for enemy in active_wave_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.current_state != enemy.State.DEAD:
			count += 1
	return count

func _spawn_delay(alive: int) -> float:
	var normal := spawn_interval * (1.0 - 0.02 * (UpgradeManager.difficulty_tier() - 1))
	if alive == 0:
		return 0.14
	if alive == 1:
		return maxf(0.3, normal * 0.5)
	if alive >= squad_cap() - 1:
		return normal * 1.5
	return normal

func _on_spawn_timer_timeout() -> void:
	var player = get_tree().get_first_node_in_group("Player")
	if not is_spawning or not player or player.health <= 0 or current_wave_index >= wave_enemy_counts.size():
		spawn_timer.stop()
		return
	var alive := _alive_count()
	if not boss_room and alive >= squad_cap():
		spawn_timer.start(0.25)
		return

	var target_count: int = wave_enemy_counts[current_wave_index]
	if enemies_spawned_in_wave < target_count:
		spawn_single_enemy()
		enemies_spawned_in_wave += 1
		print("RunDirector: Spawned enemy ", enemies_spawned_in_wave, "/", target_count, " for Wave ", current_wave_index + 1)

	if enemies_spawned_in_wave >= target_count:
		is_spawning = false
		spawn_timer.stop()
		print("RunDirector: All ", target_count, " enemies spawned for Wave ", current_wave_index + 1)
	else:
		spawn_timer.start(_spawn_delay(alive + 1))

func spawn_single_enemy(at_marker: Node2D = null, trial_boss := -1, forced_role := -1, elite := ""):
	var scene_to_spawn = BOSS if trial_boss >= 0 else enemy_scene
	if scene_to_spawn == null:
		scene_to_spawn = load("res://PerryParry/scenes/Enemy.tscn")
	if scene_to_spawn == null:
		printerr("RunDirector Error: Could not load enemy scene!")
		return null

	var instance = scene_to_spawn.instantiate()
	if instance is BossEnemy:
		instance.kind = trial_boss if trial_boss >= 0 else UpgradeManager.depth - 1
		instance.trial = trial_boss >= 0
		instance.overtime_spawn = is_overtime_active
		instance.throw_elapsed = -0.47 * active_wave_enemies.size()
	if instance.has_node("Weapon") and "role" in instance:
		instance.overtime_spawn = is_overtime_active
		instance.elite = elite
		instance.role = forced_role if forced_role >= 0 else instance.Roles.select(enemies_spawned_in_wave + current_wave_index, UpgradeManager.depth)
	var points = get_spawn_points()
	var rng := UpgradeManager.rules.stream("spawns")
	var offset := Vector2(UpgradeManager.rules.roll("spawns"),UpgradeManager.rules.roll("spawns")) * 40.0 - Vector2(20,20)
	if at_marker:
		instance.global_position = at_marker.global_position
	elif boss_room and not is_overtime_active:
		instance.global_position = points[0].global_position
	elif points.size() > 0:
		var pt = points[(rng.randi() if rng else randi()) % points.size()]
		instance.global_position = pt.global_position + offset
	else:
		instance.global_position = Vector2(500, 300) + offset

	active_wave_enemies.append(instance)
	instance.tree_exiting.connect(func():
		active_wave_enemies.erase(instance)
	)

	get_tree().current_scene.call_deferred("add_child", instance)

	if instance.has_method("change_state") and "State" in instance:
		instance.call_deferred("change_state", instance.State.CHASE)
	return instance

func get_spawn_points() -> Array[Node2D]:
	var points: Array[Node2D] = []
	var p_node = spawn_points_node if spawn_points_node else get_node_or_null(spawn_points_path)
	if p_node == null:
		p_node = get_tree().current_scene.find_child("SpawnPoints", true, false)
	if p_node:
		for child in p_node.get_children():
			if child is Node2D:
				points.append(child)
	return points

func _collect_rewards(player) -> bool:
	# Enemy death animations enqueue their shard before leaving the tree.
	for enemy in active_wave_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.xp_shard_scene:
			return false
	var amount := 0
	for child in get_parent().get_children():
		if child is XP_SHARD and not child.is_queued_for_deletion():
			amount += child.xp_amount
			if child.get("bonus_coin") or child.get("extra_coins"):
				UpgradeManager.coins += int(child.bonus_coin) + child.extra_coins
			child.queue_free()
	if amount > 0:
		player.gain_xp(amount)
	return not player.upgrade_in_progress and not get_tree().paused and player.health > 0

func _process(delta: float) -> void:
	if is_overtime_active: events.tick(self,delta)
	if arena_completed or current_wave_index >= wave_enemy_counts.size():
		return
	var alive_count := _alive_count()
	if is_spawning:
		if not boss_room and enemies_spawned_in_wave > 0 and alive_count < 2 and spawn_timer.time_left > _spawn_delay(alive_count):
			spawn_timer.start(_spawn_delay(alive_count))
		return
	if alive_count == 0 and enemies_spawned_in_wave >= wave_enemy_counts[current_wave_index]:
		var player = get_tree().get_first_node_in_group("Player")
		if not player or player.health <= 0:
			return
		for shot in get_tree().get_nodes_in_group("Projectiles"):
			shot.finish()
		if not _collect_rewards(player):
			return
		if finale:
			on_all_waves_completed()
			return
		if not boss_room and auto_start:
			UpgradeManager.record_wave_cleared()
		print("--- WAVE ", current_wave_index + 1, " CLEARED! ---")
		wave_cleared.emit(current_wave_index + 1, wave_enemy_counts.size())
		var next_index = current_wave_index + 1
		if next_index < wave_enemy_counts.size():
			start_wave(next_index)
		elif not finale_roster.is_empty():
			_start_finale()
		else:
			on_all_waves_completed()

func _start_finale() -> void:
	finale = true
	active_wave_enemies.clear()
	var points := get_spawn_points()
	var player := get_tree().get_first_node_in_group("Player") as Node2D
	var occupied := [player.global_position]
	for kind in finale_roster:
		# Maximize the minimum separation from Perry and the other champions.
		var best := -1.0
		var chosen: Node2D
		for point in points:
			var gap := INF
			for pos in occupied:
				gap = minf(gap,point.global_position.distance_squared_to(pos))
			if gap > best:
				best = gap
				chosen = point
		occupied.append(chosen.global_position)
		points.erase(chosen)
		spawn_single_enemy(chosen,kind)
	player.hud.show_banner_message("ARENA GUARDIANS", Color("ffb67d"), 1.6)

func _open_shop() -> void:
	if UpgradeManager.dungeon.is_empty():
		return
	var shop := Site.new()
	shop.kind = "merchant"
	shop.shop_id = "boss" if boss_room else ("arena2" if get_parent().scene_file_path.ends_with("arena_room_2.tscn") else "arena1")
	shop.guarded = false
	shop.position = get_node(exit_door_path).position + Vector2(128, 80)
	get_parent().add_child(shop)

func on_all_waves_completed() -> void:
	var player = get_tree().get_first_node_in_group("Player")
	if arena_completed or not player or player.health <= 0 or player.upgrade_in_progress:
		return
	arena_completed = true
	all_waves_cleared.emit()
	if auto_start:
		_open_shop()
		if not boss_room or UpgradeManager.depth < 3:
			UpgradeManager.saves.schedule(get_parent())
	if boss_room:
		UpgradeManager.records.split(UpgradeManager, player)
		if UpgradeManager.depth < 3:
			unlock_exit_door()
			player.hud.on_boss_defeated(false)
		else:
			UpgradeManager.records.clear_boss(UpgradeManager, player)
			player.hud.on_boss_defeated(true)
		return
	if not auto_start:
		return # The modular dungeon owns rewards and gates for this room.
	if UpgradeManager != null:
		UpgradeManager.record_arena_room_cleared()
	unlock_exit_door()

	var hud = get_tree().get_first_node_in_group("HUD")
	if hud and hud.has_method("show_banner_message"):
		var is_boss: bool = hud.get("in_boss_room") == true
		if not is_boss:
			hud.show_banner_message("ARENA CLEARED! EXIT OPEN", Color.GREEN, 4.0)

func start_overtime() -> void:
	if is_overtime_active:
		return
	is_overtime_active = true
	enemy_scene = load("res://PerryParry/scenes/Enemy.tscn")
	UpgradeManager.start_overtime_scaling()
	overtime_started.emit()
	overtime_timer.start()

func open_points(player: Node2D) -> Array:
	var ring := get_parent().get_node_or_null("OvertimePoints")
	if not ring or active_wave_enemies.size() >= 8 + UpgradeManager.get_current_ai_level(): return []
	var points := ring.get_children()
	UpgradeManager.rules.shuffle(points,"ring")
	return points.filter(func(point):
		return point.global_position.distance_to(player.global_position) >= 224.0 and not active_wave_enemies.any(
			func(enemy): return enemy.global_position.distance_to(point.global_position) < 48.0))

func _on_overtime_timer_timeout() -> void:
	if not is_overtime_active: return
	var player := get_tree().get_first_node_in_group("Player") as Node2D
	if not player or player.health <= 0: return
	var count := 3 + floori((UpgradeManager.get_current_ai_level() - 1) / 3.0)
	var swarm := events.active == "Swarm"
	if swarm: count = 3
	for i in count:
		var points := open_points(player)
		if points.is_empty(): break
		spawn_single_enemy(points.front(),-1,events.Roles.Kind.IMP if swarm else -1)
		enemies_spawned_in_wave += 1
