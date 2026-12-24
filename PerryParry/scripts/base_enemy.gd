extends CharacterBody2D

signal defeated

var overtime_spawn := false
var elite := ""
var patrol_path := PackedVector2Array()
var patrol_index := 0
var patrol_step := 1
var enraged := false

const AttackWarning := preload("res://PerryParry/scripts/attack_warning.gd")

enum State { IDLE, CHASE, ATTACK, COVER, HEAL, DEAD }

@export_category("Enemy Stats")
@export var max_health: int = 50
@export var move_speed: float = 120.0
@export var attack_range: float = 350.0
@export var low_health_percent: float = 0.30
@export_range(1, 10, 1) var ai_level: int = 1
@onready var health_bar: ProgressBar = $EnemyHealth

@export_category("Combat & Healing")
@export_range(0.1, 1.0, 0.01) var warning_duration: float = 0.32
@export var warning_offset := Vector2(2, -21)
@export var attack_cooldown: float = 1.0 
@export var heal_amount: int = 5
@export_range(1.0, 3.0, 0.05) var retreat_fire_rate := 1.5
@export var heal_interval: float = 0.5
@export var minimum_range: float = 110.0
@export var strafe_speed_multiplier: float = 0.8

@export_category("Firing Positions")
@export var firing_position_spacing: float = 44.0
@export var doorway_half_width: float = 44.0
@export var firing_position_interval: float = 0.4
var firing_position: Vector2
var has_firing_position: bool = false
var _position_timer: float = 0.0
var _position_stall_time: float = 0.0
var _position_last_location: Vector2

@export_category("Navigation")
@export var path_refresh_interval: float = 0.2
@export var cover_search_radius: float = 320.0
@export_flags_2d_physics var wall_collision_mask: int = 1
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")
var nav_refresh_timer: float = 0.0
var cover_refresh_timer: float = 0.0
var cover_position: Vector2
var has_cover_position: bool = false
var _nav_iteration := 0
var _nav_target: Vector2
var _has_nav_target: bool = false
# The environment filter is identical for all enemies targeting the same player.
# Keep only physics handles here, never references to actors or their scene.
static var _cover_ray_frame := -1
static var _cover_player := RID()
static var _cover_query := PhysicsRayQueryParameters2D.new()


@export_category("Drops")
@export var xp_shard_scene: PackedScene
@export var floor_weapon_scene: PackedScene
@export var drop_chance: float = .10 # 10% chance to drop a weapon

const Loadouts := preload("res://PerryParry/scripts/enemy_loadouts.gd")
const Roles := preload("res://PerryParry/scripts/enemy_roles.gd")
@export var role: Roles.Kind = Roles.Kind.SLIME
var drop_stats: WeaponStats

@onready var player_detector: RayCast2D = $PlayerDetector
@onready var state_timer: Timer = $StateTimer
@onready var weapon = get_node_or_null("Weapon")
@onready var animated_sprite: Node2D = get_node_or_null("AnimatedSprite2D") if has_node("AnimatedSprite2D") else get_node_or_null("Sprite2D")


var current_state: State = State.IDLE
var current_health: int
var can_attack: bool = true 
var player_ref: CharacterBody2D = null
var damage_multiplier: float = 1.0
var health_multiplier: float = 1.0
var strafe_direction: int = 1
const BURST_RECOVERY := 0.9
var burst_shots_remaining: int = 0
var stun_timer: float = 0.0
var freeze_timer := 0.0
var thaw_protection := 0.0
var _pre_freeze_tint := Color.WHITE
var frost: Node2D
var slow_fraction := 0.5
var wake_timer := 0.0
var wake_fraction := 0.0
var shatter_timer := 0.0
var shatter_bonus := 0.0
var exposure := 0.3
var slow_timer: float = 0.0
var vulnerable_timer: float = 0.0
var attack_cooldown_remaining: float = 0.0
@onready var attack_warning := AttackWarning.new()
var _warning_elapsed := 0.0
var aim_error_limit := 0.0
var _aim_error := 0.0
var _damage_source: Node = null

func apply_stun(duration: float) -> void:
	cancel_warning()
	stun_timer = maxf(stun_timer, duration)
	state_timer.paused = true

func freeze() -> void:
	if current_state == State.DEAD or thaw_protection > 0.0:
		return
	if freeze_timer <= 0.0 and animated_sprite:
		_pre_freeze_tint = animated_sprite.self_modulate
		animated_sprite.self_modulate = Color("69e9ff")
		if not frost:
			frost = Node2D.new()
			frost.z_index = 5
			frost.position = Vector2(2, 0)
			frost.draw.connect(_draw_frost)
			add_child(frost)
		frost.show()
		if animated_sprite is AnimatedSprite2D:
			animated_sprite.pause()
	freeze_timer = 1.0
	if is_in_group("Boss"):
		# Give the boss a chance to telegraph an attack between full freezes.
		thaw_protection = 3.0
	velocity = Vector2.ZERO
	apply_stun(freeze_timer)

func _thaw() -> void:
	freeze_timer = 0.0
	if frost:
		frost.hide()
	if animated_sprite:
		animated_sprite.self_modulate = _pre_freeze_tint
		if animated_sprite is AnimatedSprite2D:
			animated_sprite.play()

func _draw_frost() -> void:
	var height := 24 if is_in_group("Boss") else 10
	for y in range(-height, height, 2):
		var width := 12 - maxi(0, absi(y+1) - height + 5)
		frost.draw_rect(Rect2(-width, y, width * 2, 2), Color("47d6ff72"))
		for x in [-width, width - 2]:
			frost.draw_rect(Rect2(x, y, 2, 2), Color("9ff4ff"))
	for i in range(3):
		frost.draw_rect(Rect2(-6+i*2, -height+6-i*2, 2, 2), Color.WHITE)
	frost.draw_rect(Rect2(-8, height-2, 16, 2), Color("65bcff"))
	frost.draw_rect(Rect2(-8, -height, 16, 2), Color("ebffff"))

func apply_chronoshift(duration: float, fraction := 0.5) -> void:
	slow_fraction = fraction
	slow_timer = maxf(slow_timer, duration)

func apply_vulnerable(duration: float, bonus := 0.3) -> void:
	exposure = bonus
	vulnerable_timer = maxf(vulnerable_timer, duration)

func get_action_speed_multiplier() -> float:
	return 1.0 - maxf(slow_fraction if slow_timer > 0 else 0.0, wake_fraction if wake_timer > 0 else 0.0)

func process_special_attacks(_delta: float) -> void:
	pass

const AI_DAMAGE_MULTIPLIERS := [0.0, 1.0, 1.0, 1.1, 1.15, 1.2, 1.25, 1.35, 1.45, 1.6, 1.8]
const AI_HEALTH_MULTIPLIERS := [0.0, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 2.0]

func _enter_tree() -> void:
	if is_node_ready():
		return
	# Set the loadout before the child initializes its magazine and timers.
	ai_level = UpgradeManager.get_current_ai_level()
	var equipped = get_node_or_null("Weapon")
	if equipped:
		Roles.configure(self, role)
		if role in [Roles.Kind.IMP, Roles.Kind.BRUTE]:
			equipped.scale = Vector2.ONE * (0.6 if role == Roles.Kind.IMP else 0.72)
			equipped.position.y = 5
		if UpgradeManager.depth > 1:
			max_health = roundi(max_health * (1.0 + 0.12 * (UpgradeManager.depth - 1)))
		if not elite.is_empty():
			max_health = roundi(max_health * 2.0)
			drop_chance = 1.0
			warning_offset.y -= 6
		drop_stats = Loadouts.pick(ai_level if elite.is_empty() else maxi(9, ai_level), UpgradeManager.rules.stream("equipment"))
		equipped.stats = drop_stats
		# Opening grace and role-specific changes must not modify the loot.
		var grace := clampf((5 - UpgradeManager.difficulty_tier()) / 4.0, 0.0, 1.0) if elite.is_empty() else 0.0
		if drop_stats and (Roles.heavy(role) or grace > 0):
			equipped.stats = drop_stats.duplicate()
			equipped.stats.projectile_speed *= 1.0 - 0.25 * grace
		aim_error_limit = deg_to_rad(12.0 * grace)
		warning_duration = maxf(warning_duration, 0.32 + 0.18 * grace)
		if Roles.heavy(role) and drop_stats:
			equipped.stats.fire_pattern = WeaponStats.FirePattern.SHOTGUN
			equipped.stats.number_of_projectiles = 5 if elite == "warden" else 3
			equipped.stats.spread_angle = 42.0 if elite == "warden" else 22.0
			equipped.stats.damage *= 0.58
		equipped.wielder = self
		if "Rapid Assault" in UpgradeManager.rules.mods: attack_cooldown *= 0.85

func _ready() -> void:
	if animated_sprite:
		preload("res://PerryParry/scripts/pixel_fx.gd").shadow(self, Vector2(2,8), 11)
		if not elite.is_empty():
			animated_sprite.scale *= 1.2
			animated_sprite.self_modulate = Color("ffbb70") if elite == "warden" else Color("ee91ff")
			var tag := Label.new()
			tag.name = "EliteName"
			tag.text = elite.to_upper()
			tag.position = Vector2(-48, 19)
			tag.size.x = 96
			tag.z_index = 54
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.add_theme_font_size_override("font_size", 10)
			tag.add_theme_constant_override("outline_size", 3)
			tag.modulate = animated_sprite.self_modulate
			add_child(tag)
		var style = preload("res://PerryParry/scripts/upgrade_skin.gd")
		health_bar.add_theme_stylebox_override("background", style.box(style.TRACK, Color.WHITE))
		health_bar.add_theme_stylebox_override("fill", style.box(style.RED, Color.WHITE))
	attack_warning.name = "AttackWarning"
	attack_warning.position = warning_offset
	attack_warning.z_index = 55
	attack_warning.hide()
	add_child(attack_warning)
	add_to_group("Enemies")
	_cover_ray_frame = -1
	apply_ai_scaling()
	current_health = max_health
	
	if health_bar:
		# Draw all health meters above actors, before attack warnings.
		health_bar.z_index = 50
		health_bar.max_value = max_health
		health_bar.value = current_health

	var players = get_tree().get_nodes_in_group("Player")
	if players.size() > 0:
		player_ref = players[0]

	state_timer.wait_time = heal_interval
	state_timer.timeout.connect(_on_state_timer_timeout)
	if player_detector:
		# Only the mask is used; awareness has its own wall-only query.
		player_detector.enabled = false
	
	change_state(State.IDLE)


func _physics_process(delta: float) -> void:
	thaw_protection = maxf(0.0, thaw_protection - delta)
	if freeze_timer > 0.0:
		freeze_timer -= delta
		if freeze_timer <= 0.0:
			_thaw()
	wake_timer = maxf(0, wake_timer - delta)
	shatter_timer = maxf(0, shatter_timer - delta)
	var was_stunned := stun_timer > 0.0
	var action_speed := get_action_speed_multiplier()
	stun_timer = maxf(0.0, stun_timer - delta)
	slow_timer = maxf(0.0, slow_timer - delta)
	vulnerable_timer = maxf(0.0, vulnerable_timer - delta)
	state_timer.paused = was_stunned
	if was_stunned or current_state == State.DEAD:
		cancel_warning()
		velocity = Vector2.ZERO
		if freeze_timer <= 0.0:
			update_animation()
		return
	delta *= action_speed
	if attack_cooldown_remaining > 0.0:
		attack_cooldown_remaining = maxf(0.0, attack_cooldown_remaining - delta)
		if attack_cooldown_remaining <= 0.0:
			can_attack = true
	nav_refresh_timer = maxf(0.0, nav_refresh_timer - delta)
	cover_refresh_timer = maxf(0.0, cover_refresh_timer - delta)
	_position_timer = maxf(0.0, _position_timer - delta)
	match current_state:
		State.IDLE:
			process_idle(delta)
		State.CHASE:
			process_chase(delta)
		State.ATTACK:
			process_attack(delta)
		State.COVER:
			process_cover(delta)
		State.HEAL:
			process_heal(delta)
		State.DEAD:
			velocity = Vector2.ZERO
	
	update_animation()
	velocity *= action_speed
	move_and_slide()
	process_special_attacks(delta)


func process_idle(_delta: float) -> void:
	velocity = Vector2.ZERO
	if not patrol_path.is_empty():
		if distance_to_player() <= 380 and can_see_player():
			change_state(State.CHASE)
			return
		if position.distance_to(patrol_path[patrol_index]) < 6:
			if patrol_index == 0 or patrol_index == patrol_path.size() - 1:
				patrol_step *= -1
			patrol_index += patrol_step
		velocity = position.direction_to(patrol_path[patrol_index]) * move_speed * 0.55
		return
	if can_see_player() or (player_exists() and get_tree().current_scene and ("arena" in get_tree().current_scene.name.to_lower() or "arena" in get_tree().current_scene.scene_file_path.to_lower())):
		change_state(State.CHASE)

func process_chase(_delta: float) -> void:
	if !player_exists():
		change_state(State.IDLE)
		return

	if is_low_health():
		change_state(State.COVER)
		return

	if try_dodge_projectile():
		return

	var in_range := distance_to_player() <= attack_range
	if in_range and can_see_player():
		change_state(State.ATTACK)
		return

	var direction = get_chase_direction(in_range)
	velocity = direction * move_speed

func process_attack(delta: float) -> void:
	if !player_exists():
		change_state(State.IDLE)
		return

	if is_low_health():
		change_state(State.COVER)
		return

	if try_dodge_projectile():
		cancel_warning()
		return

	if distance_to_player() > attack_range or not _can_continue_attack():
		change_state(State.CHASE)
		return

	if move_to_firing_position(delta):
		cancel_warning()
		return

	velocity = Vector2.ZERO
	if role in [Roles.Kind.SKIRMISHER, Roles.Kind.IMP] or (ai_level >= 3 and not Roles.heavy(role)):
		strafe_around_player()
	if ai_level >= 4 and distance_to_player() < minimum_range:
		var back_away = player_ref.global_position.direction_to(global_position)
		velocity = back_away * move_speed
	if nav_agent != null and velocity.length_squared() > 0.0:
		var step := velocity.normalized() * 24.0
		if is_in_doorway(global_position + step) or test_move(global_transform, step):
			velocity = Vector2.ZERO
			strafe_direction *= -1
	if weapon != null:
		prepare_shot(delta)

func process_cover(delta: float) -> void:
	if !player_exists():
		change_state(State.IDLE)
		return

	var direction = get_cover_direction()
	velocity = direction * move_speed
	if not can_see_player():
		cancel_warning()
		if not has_cover_position or global_position.distance_to(cover_position) <= 12.0:
			velocity = Vector2.ZERO
			change_state(State.HEAL)
	elif weapon and distance_to_player() <= attack_range:
		prepare_shot(delta)
	else:
		cancel_warning()

func process_heal(_delta: float) -> void:
	velocity = Vector2.ZERO
	if not is_hidden_from_player(global_position):
		if is_low_health():
			change_state(State.COVER)
		else:
			change_state(State.CHASE)


func change_state(new_state: State) -> void:
	if current_state == new_state:
		return

	current_state = new_state
	state_timer.stop()
	nav_refresh_timer = 0.0
	_has_nav_target = false
	if new_state != State.ATTACK:
		if weapon != null or new_state == State.DEAD:
			cancel_warning()
		has_firing_position = false
	_position_timer = 0.0
	_position_stall_time = 0.0
	if new_state == State.COVER:
		has_cover_position = false
		cover_refresh_timer = 0.0
		if not can_attack and attack_cooldown_remaining > 0.0:
			attack_cooldown_remaining /= retreat_fire_rate
			if _rapid_fire():
				attack_cooldown_remaining = maxf(BURST_RECOVERY, attack_cooldown_remaining)

	if current_state == State.HEAL:
		state_timer.start()

func apply_ai_scaling() -> void:
	ai_level = clampi(ai_level, 1, UpgradeManager.MAX_TIER)
	var hp_mult: float = AI_HEALTH_MULTIPLIERS[ai_level] if ai_level < AI_HEALTH_MULTIPLIERS.size() else 1.5
	var dmg_mult: float = AI_DAMAGE_MULTIPLIERS[ai_level] if ai_level < AI_DAMAGE_MULTIPLIERS.size() else 1.5

	var pressure := maxi(0, UpgradeManager.difficulty_tier() - 10)
	hp_mult += 0.12 * pressure
	dmg_mult += 0.04 * pressure
	if "Iron Horde" in UpgradeManager.rules.mods: hp_mult *= 1.30
	if "Deadly Arsenal" in UpgradeManager.rules.mods: dmg_mult *= 1.25
	health_multiplier = hp_mult
	damage_multiplier = dmg_mult
	max_health = int(round(max_health * hp_mult))
	current_health = max_health
	if ai_level >= 10:
		heal_amount = int(round(heal_amount * 1.5))


func player_exists() -> bool:
	return player_ref != null and is_instance_valid(player_ref)

func distance_to_player() -> float:
	if !player_exists():
		return INF
	return global_position.distance_to(player_ref.global_position)

func is_low_health() -> bool:
	if ai_level < 10:
		return ai_level >= 5 and current_health <= max_health * low_health_percent
	return current_health <= max_health * low_health_percent

func get_chase_direction(sight_blocked := false) -> Vector2:
	if nav_agent == null and ai_level >= 9:
		return get_flank_direction()
	if not sight_blocked and ai_level >= 9 and navigation_is_ready() and can_see_player():
		var flank_direction := get_flank_direction()
		var step := flank_direction * 24.0
		var next_position := global_position + step
		var on_mesh := NavigationServer2D.map_get_closest_point(nav_agent.get_navigation_map(), next_position)
		if on_mesh.distance_to(next_position) < 1.0 and not test_move(global_transform, step):
			_has_nav_target = false
			return flank_direction
	return navigate_toward(player_ref.global_position)

func get_flank_direction() -> Vector2:
	var to_player = global_position.direction_to(player_ref.global_position)
	var side = Vector2(-to_player.y, to_player.x) * strafe_direction
	var desired = (to_player + side * 0.7).normalized()
	return desired

func strafe_around_player() -> void:
	var to_player = global_position.direction_to(player_ref.global_position)
	var strafe = Vector2(-to_player.y, to_player.x) * strafe_direction
	velocity = strafe * move_speed * strafe_speed_multiplier
	if randf() < 0.01:
		strafe_direction *= -1

func get_cover_direction() -> Vector2:
	if nav_agent == null:
		return player_ref.global_position.direction_to(global_position)
	if cover_refresh_timer <= 0.0:
		cover_refresh_timer = 1.0
		choose_reachable_cover()
	if has_cover_position:
		return navigate_toward(cover_position)
	# No shelter: backpedal or sidestep without pushing into a wall.
	var away := player_ref.global_position.direction_to(global_position)
	if distance_to_player() < attack_range * 0.85:
		for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
			var step := away.rotated(angle * strafe_direction)
			if not test_move(global_transform, step * 20.0):
				return step
	return Vector2.ZERO

func navigation_is_ready() -> bool:
	return nav_agent != null and NavigationServer2D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0

func navigate_toward(destination: Vector2) -> Vector2:
	if nav_agent == null:
		return global_position.direction_to(destination)
	var iteration := NavigationServer2D.map_get_iteration_id(nav_agent.get_navigation_map())
	if iteration == 0:
		return Vector2.ZERO
	# An agent can finish a partial path against a barricade. Reissue even a
	# stationary target once the server publishes the newly opened route.
	var map_changed := iteration != _nav_iteration
	if map_changed or not _has_nav_target or nav_refresh_timer <= 0.0:
		var first_target := not _has_nav_target
		if map_changed or first_target or _nav_target.distance_to(destination) > 8.0:
			_nav_iteration = iteration
			nav_agent.target_position = destination
			_nav_target = destination
			_has_nav_target = true
		# Offset subsequent refreshes for enemies activated in the same frame.
		nav_refresh_timer = randf_range(path_refresh_interval * 0.5, path_refresh_interval) if first_target else path_refresh_interval
	var next_point := nav_agent.get_next_path_position()
	if nav_agent.is_navigation_finished():
		return Vector2.ZERO
	return global_position.direction_to(next_point)

func path_to_position(destination: Vector2) -> PackedVector2Array:
	if not navigation_is_ready():
		return PackedVector2Array()
	var map := nav_agent.get_navigation_map()
	var closest := NavigationServer2D.map_get_closest_point(map, destination)
	if closest.distance_to(destination) > 8.0:
		return PackedVector2Array()
	var path := NavigationServer2D.map_get_path(map, global_position, closest, true, nav_agent.navigation_layers)
	if path.is_empty() or path[path.size() - 1].distance_to(closest) > 4.0:
		return PackedVector2Array()
	return path

func choose_reachable_cover() -> void:
	if has_cover_position and is_hidden_from_player(cover_position) and not path_to_position(cover_position).is_empty():
		return
	has_cover_position = false
	if not navigation_is_ready() or not player_exists():
		return
	var candidates: Array[Vector2] = []
	for cover in get_tree().get_nodes_in_group("Cover"):
		if cover is Node2D and global_position.distance_to(cover.global_position) <= cover_search_radius:
			candidates.append(cover.global_position)
	# Existing levels have no cover markers. Sample sheltered walkable positions.
	for radius_fraction in [0.3, 0.6, 1.0]:
		for index in range(16):
			var sample: Vector2 = global_position + Vector2.RIGHT.rotated(TAU * index / 16.0) * cover_search_radius * radius_fraction
			var point := NavigationServer2D.map_get_closest_point(nav_agent.get_navigation_map(), sample)
			if point.distance_to(sample) < 32.0:
				candidates.append(point)
	var best_length := INF
	for candidate in candidates:
		if not is_hidden_from_player(candidate):
			continue
		var path := path_to_position(candidate)
		if path.is_empty():
			continue
		var length := 0.0
		for index in range(1, path.size()):
			length += path[index - 1].distance_to(path[index])
		if length < best_length:
			best_length = length
			cover_position = candidate
			has_cover_position = true

func is_hidden_from_player(point: Vector2) -> bool:
	if not player_exists():
		return false
	return not environment_ray(player_ref.global_position, point).is_empty()

func environment_ray(start: Vector2, end: Vector2) -> Dictionary:
	var frame := Engine.get_physics_frames()
	var player_id := player_ref.get_rid()
	if _cover_ray_frame != frame or _cover_player != player_id:
		_cover_ray_frame = frame
		_cover_player = player_id
		var excluded: Array[RID] = [player_id]
		for enemy in get_tree().get_nodes_in_group("Enemies"):
			if enemy is CollisionObject2D:
				excluded.append(enemy.get_rid())
		_cover_query.exclude = excluded
		_cover_query.hit_from_inside = true
	_cover_query.from = start
	_cover_query.to = end
	_cover_query.collision_mask = wall_collision_mask
	return get_world_2d().direct_space_state.intersect_ray(_cover_query)

func is_in_doorway(point: Vector2) -> bool:
	var forward := point.direction_to(player_ref.global_position)
	var side := forward.orthogonal() * doorway_half_width
	# Probe ahead and behind too, so stopping just past a jamb still counts.
	for offset in [-24.0, 0.0, 24.0]:
		var center: Vector2 = point + forward * offset
		if not environment_ray(center, center + side).is_empty() and not environment_ray(center, center - side).is_empty():
			return true
	return false

func _occupied_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for ally in get_tree().get_nodes_in_group("Enemies"):
		if ally == self or not ally is Node2D or ally.is_queued_for_deletion():
			continue
		points.append(ally.global_position)
		if ally.get("has_firing_position") == true:
			points.append(ally.firing_position)
	return points

func firing_position_is_free(point: Vector2, occupied: PackedVector2Array) -> bool:
	var spacing_squared := firing_position_spacing * firing_position_spacing
	for other in occupied:
		if point.distance_squared_to(other) < spacing_squared:
			return false
	return true

func _can_continue_attack() -> bool:
	# Only an already-alert attacker can keep firing into flimsy cover.
	# Ordinary detection, retreat and navigation still treat it as solid.
	var hit := environment_ray(global_position, player_ref.global_position)
	return hit.is_empty() or (weapon != null and hit.collider.is_in_group("CombatCover"))

func shot_segment_is_clear(start: Vector2, end: Vector2, allow_cover := false) -> bool:
	var mask := wall_collision_mask | collision_mask | player_detector.collision_mask
	var query := PhysicsRayQueryParameters2D.create(start, end, mask, [get_rid(), player_ref.get_rid()])
	query.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (allow_cover and hit.collider.is_in_group("CombatCover"))

func has_clear_firing_line() -> bool:
	if not player_exists() or weapon == null:
		return false
	var direction := get_aim_direction()
	var origin: Vector2 = weapon.global_position
	if weapon.muzzle:
		origin += (weapon.muzzle_offset(direction) * weapon.global_scale).rotated(direction.angle())
	if not shot_segment_is_clear(global_position, origin):
		return false
	var count := 1
	var spread := 0.0
	if weapon.stats and weapon.stats.fire_pattern == WeaponStats.FirePattern.SHOTGUN:
		count = maxi(1, weapon.stats.number_of_projectiles)
		spread = deg_to_rad(weapon.stats.spread_angle)
	# Check each actual pellet direction, with a small projectile-width margin.
	for index in range(count):
		var angle := 0.0 if count == 1 else -spread * 0.5 + spread * index / (count - 1)
		var shot := direction.rotated(angle)
		for margin in [-4.0, 0.0, 4.0]:
			var start: Vector2 = origin + shot.orthogonal() * margin
			if not shot_segment_is_clear(start, start + shot * origin.distance_to(player_ref.global_position), true):
				return false
	return true

func choose_firing_position(occupied: PackedVector2Array) -> void:
	has_firing_position = false
	if not navigation_is_ready():
		return
	var forward := global_position.direction_to(player_ref.global_position)
	var side := forward.orthogonal()
	var candidates: Array[Vector2] = []
	for advance in [64.0, 112.0, 160.0]:
		for lateral in [0.0, -48.0, 48.0, -96.0, 96.0]:
			candidates.append(global_position + forward * advance + side * lateral)
	for lateral in [-64.0, 64.0, -112.0, 112.0]:
		candidates.append(global_position + side * lateral)
	var best_cost := INF
	for candidate in candidates:
		var distance := candidate.distance_to(player_ref.global_position)
		if distance > attack_range or distance < minf(minimum_range, attack_range * 0.5):
			continue
		if not firing_position_is_free(candidate, occupied) or is_in_doorway(candidate):
			continue
		if not shot_segment_is_clear(candidate, player_ref.global_position):
			continue
		var path := path_to_position(candidate)
		if path.is_empty():
			continue
		var cost := 0.0
		for index in range(1, path.size()):
			cost += path[index - 1].distance_to(path[index])
		if cost < best_cost:
			best_cost = cost
			firing_position = candidate
			has_firing_position = true
	_has_nav_target = false
	_position_stall_time = 0.0
	_position_last_location = global_position

func move_to_firing_position(delta: float) -> bool:
	if nav_agent == null:
		return false
	if has_firing_position and global_position.distance_to(firing_position) <= 10.0:
		has_firing_position = false
	if _position_timer <= 0.0:
		_position_timer = firing_position_interval
		# Reservations cannot change during this synchronous candidate search.
		var occupied := _occupied_points()
		var needs_space := is_in_doorway(global_position) or not firing_position_is_free(global_position, occupied) or not has_clear_firing_line()
		if has_firing_position:
			if not firing_position_is_free(firing_position, occupied) or not shot_segment_is_clear(firing_position, player_ref.global_position) or is_in_doorway(firing_position) or path_to_position(firing_position).is_empty():
				has_firing_position = false
		if needs_space and not has_firing_position:
			choose_firing_position(occupied)
	if has_firing_position:
		if global_position.distance_to(_position_last_location) < 0.25:
			_position_stall_time += delta
		else:
			_position_stall_time = 0.0
		_position_last_location = global_position
		if _position_stall_time > 0.8:
			has_firing_position = false
			_position_timer = 0.0
		velocity = navigate_toward(firing_position) * move_speed
		return true
	if is_in_doorway(global_position) and distance_to_player() > minimum_range:
		velocity = navigate_toward(player_ref.global_position) * move_speed
		return true
	return false

func try_dodge_projectile() -> bool:
	if ai_level < 7 or !player_exists():
		return false

	var threat = find_incoming_projectile()
	if threat == null:
		return false

	var away = threat.global_position.direction_to(global_position)
	if away.length_squared() == 0.0:
		away = global_position.direction_to(player_ref.global_position).orthogonal()
	velocity = away.normalized() * move_speed * 1.25
	return true

# Index each player shot once per tick, in tree order. Only visit the nine
# cells within dodge reach; use the earliest shot, just like the group scan.
const DODGE_REACH := 90.0
static var _dodge_frame := -1
static var _dodge_player := RID()
static var _dodge_grid := {}
static var _threats: Array[Area2D] = []

func find_incoming_projectile() -> Area2D:
	var frame := Engine.get_physics_frames()
	if frame != _dodge_frame or _dodge_player != player_ref.get_rid():
		_dodge_frame = frame
		_dodge_player = player_ref.get_rid()
		_dodge_grid.clear()
		_threats.clear()
		for shot in get_tree().get_nodes_in_group("Projectiles"):
			if not shot is Projectile or shot.shooter != player_ref:
				continue
			var cell := Vector2i((shot.global_position / DODGE_REACH).floor())
			if not _dodge_grid.has(cell):
				_dodge_grid[cell] = []
			_dodge_grid[cell].append(_threats.size())
			_threats.append(shot)
	var at := global_position
	var center := Vector2i((at / DODGE_REACH).floor())
	var best := _threats.size()
	for x in range(center.x - 1, center.x + 2):
		for y in range(center.y - 1, center.y + 2):
			var key := Vector2i(x, y)
			if not _dodge_grid.has(key):
				continue
			for index: int in _dodge_grid[key]:
				if index >= best:
					break
				var shot := _threats[index]
				if is_instance_valid(shot) and shot.global_position.distance_squared_to(at) <= DODGE_REACH * DODGE_REACH:
					best = index
					break
	if best < _threats.size():
		return _threats[best]
	return null

func can_see_player() -> bool:
	return player_exists() and not is_hidden_from_player(global_position)

func _rapid_fire() -> bool:
	return weapon != null and weapon.stats != null and weapon.stats.number_of_projectiles == 1 and weapon.stats.fire_rate >= 8.0

func cancel_warning() -> void:
	burst_shots_remaining = 0
	_aim_error = 0.0
	_warning_elapsed = 0.0
	attack_warning.hide()

func warning_complete(delta: float) -> bool:
	if attack_warning.visible:
		_warning_elapsed += delta
	attack_warning.show_progress(_warning_elapsed / warning_duration)
	return _warning_elapsed >= warning_duration

func prepare_shot(delta: float) -> void:
	# A burst shares one tell. The weapon timer paces each follow-up.
	if burst_shots_remaining > 0:
		if weapon.is_reloading or not has_clear_firing_line():
			cancel_warning()
		elif weapon.can_fire():
			fire_weapon()
		return
	# Overlap the cooldown tail, but always give a fresh tell after interruption.
	var waiting := not can_attack and (attack_cooldown_remaining <= 0.0 or attack_cooldown_remaining > warning_duration)
	if not waiting and not attack_warning.visible and aim_error_limit > 0:
		_aim_error = randf_range(-aim_error_limit, aim_error_limit)
	if waiting or not weapon.can_fire() or not has_clear_firing_line():
		cancel_warning()
		return
	if warning_complete(delta) and can_attack:
		fire_weapon()
		_warning_elapsed = 0.0
		attack_warning.hide()

func fire_weapon() -> void:
	if (not can_attack and burst_shots_remaining == 0) or stun_timer > 0.0 or current_state == State.DEAD or not player_exists() or weapon == null:
		return
	if not weapon.can_fire() or not has_clear_firing_line():
		return
		
	can_attack = false
	
	var direction = get_aim_direction()
	
	if weapon.has_method("fire_weapon"):
		weapon.fire_weapon(direction, self)
		if role in [Roles.Kind.SKIRMISHER, Roles.Kind.IMP]:
			strafe_direction *= -1
	# Restart recovery after every shot, including the last shot before an interruption.
	attack_cooldown_remaining = attack_cooldown / retreat_fire_rate if current_state == State.COVER else attack_cooldown
	if _rapid_fire():
		attack_cooldown_remaining = maxf(BURST_RECOVERY, attack_cooldown_remaining)
		if burst_shots_remaining == 0:
			burst_shots_remaining = clampi(3 + (ai_level - 1) / 4, 3, 5)
		burst_shots_remaining = mini(burst_shots_remaining - 1, weapon.current_ammo)
	if burst_shots_remaining == 0:
		_aim_error = 0.0

func get_aim_direction() -> Vector2:
	if player_ref == null:
		return Vector2.ZERO
	if ai_level < 8:
		return global_position.direction_to(player_ref.global_position).rotated(_aim_error)

	var projectile_speed := 450.0
	if weapon and weapon.has_method("get_projectile_speed"):
		projectile_speed = weapon.get_projectile_speed()
	var distance = global_position.distance_to(player_ref.global_position)
	var lead_time = distance / max(1.0, projectile_speed)
	var predicted_position = player_ref.global_position + player_ref.velocity * lead_time
	return global_position.direction_to(predicted_position)


@export_category("Audio SFX")
@export var hit_sound: AudioStream = preload("res://PerryParry/assets/audio/player/hurt.mp3")
@export var death_sound: AudioStream = preload("res://PerryParry/assets/audio/player/die.mp3")

func play_sfx(stream: AudioStream, pitch: float = 1.0) -> void:
	if stream == null or not MusicManager.can_play() or get_tree() == null or get_tree().current_scene == null:
		return
	var sfx_player = AudioStreamPlayer2D.new()
	sfx_player.stream = stream
	sfx_player.volume_db = -4.0
	sfx_player.pitch_scale = pitch
	sfx_player.global_position = global_position
	get_tree().current_scene.add_child(sfx_player)
	sfx_player.play()
	sfx_player.finished.connect(sfx_player.queue_free)

func combat_name() -> String:
	if not elite.is_empty():
		return elite.capitalize() + " elite"
	return ["Slime", "Skirmisher", "Sentry", "Imp", "Brute"][role]

func receive_combat_hit(amount: int, source: Node, label: String) -> void:
	take_damage(amount, source, label)

func receive_damage(amount: int, source: Node) -> void:
	take_damage(amount, source)

var _last_hurt_frame := -1

func take_damage(amount: int, source: Node = null, label := "Other") -> void:
	if current_state == State.DEAD:
		return

	if amount <= 0:
		return
	_damage_source = source
	var damage := roundi(amount * (1.0 + (exposure if vulnerable_timer > 0 else 0.0) + (shatter_bonus if shatter_timer > 0 else 0.0)))
	if is_instance_valid(source) and source.is_in_group("Player"):
		UpgradeManager.records.add_damage(mini(current_health, damage), label)
	current_health -= damage
	if elite == "tempest" and not enraged and current_health > 0 and current_health <= max_health * 0.5:
		enraged = true
		move_speed *= 1.25
		attack_cooldown *= 0.75
		$EliteName.text = "TEMPEST  +"
		$EliteName.modulate = Color("ff886b")
	# Simultaneous pellet hits deal full damage but share a hurt cue.
	var pitch := randf_range(1.15, 1.35)
	var frame := Engine.get_physics_frames()
	var first_hit := _last_hurt_frame != frame
	if first_hit:
		_last_hurt_frame = frame
		if freeze_timer <= 0.0:
			play_hurt_animation()
		play_sfx(hit_sound, pitch)

	if health_bar: health_bar.value = current_health
	
	if current_health <= 0:
		die()
		return

	if not first_hit:
		return
	if freeze_timer <= 0.0:
		modulate = Color.RED
		await get_tree().create_timer(0.08, false).timeout
		modulate = Color.WHITE
		if current_state == State.DEAD:
			return

	if is_low_health():
		change_state(State.COVER)
	elif current_state == State.IDLE or current_state == State.HEAL:
		# If we get shot while idling or healing, fight back!
		change_state(State.CHASE)

func die():
	if current_state == State.DEAD:
		return
	if freeze_timer > 0.0:
		_thaw()
	change_state(State.DEAD)
	add_to_group("PendingLoot")
	var bonus_drop := false
	if is_instance_valid(_damage_source) and _damage_source.get("combat_stats"):
		var chance: float = _damage_source.combat_stats.loot_chance
		bonus_drop = chance > 0 and UpgradeManager.rules.roll("scavenger") < chance / 100.0
	defeated.emit()
	if is_instance_valid(_damage_source) and _damage_source.has_method("on_enemy_killed"):
		_damage_source.on_enemy_killed(self)
	remove_from_group("Enemies")
	_cover_ray_frame = -1
	play_sfx(death_sound, randf_range(0.85, 1.05))

	if UpgradeManager != null:
		UpgradeManager.record_kill()

	velocity = Vector2.ZERO

	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)

	if animated_sprite and "sprite_frames" in animated_sprite:
		var frames = animated_sprite.get("sprite_frames")
		if frames and frames.has_method("has_animation") and frames.has_animation("Death"):
			frames.set_animation_loop("Death", false)
			animated_sprite.call("play", "Death")
		var delay := 0.45
		if self is BossEnemy and frames and frames.has_animation("Death"):
			delay = maxf(delay,frames.get_frame_count("Death") / frames.get_animation_speed("Death"))
		await get_tree().create_timer(delay, false).timeout

	if xp_shard_scene:
		var shard = xp_shard_scene.instantiate()
		shard.global_position = global_position
		if overtime_spawn:
			shard.add_to_group("OvertimeXP")
		if "xp_amount" in shard:
			shard.xp_amount = UpgradeManager.enemy_xp(ai_level) * (2 if bonus_drop else 1)
			shard.bonus_coin = bonus_drop and not UpgradeManager.dungeon.is_empty()
		get_tree().current_scene.call_deferred("add_child", shard)

	if floor_weapon_scene and weapon != null:
		if UpgradeManager.rules.roll("drops") <= drop_chance:
			var drop = floor_weapon_scene.instantiate()
			drop.global_position = global_position
			if "stats" in weapon:
				drop.stats = drop_stats if drop_stats else weapon.stats
			get_tree().current_scene.call_deferred("add_child", drop)

	call_deferred("queue_free")

func _on_state_timer_timeout() -> void:
	if current_state != State.HEAL or stun_timer > 0.0 or not is_hidden_from_player(global_position):
		return

	current_health = clamp(current_health + heal_amount, 0, max_health)
	if health_bar: health_bar.value = current_health

	if current_health >= max_health:
		change_state(State.CHASE)


func update_animation() -> void:
	if freeze_timer > 0.0:
		return
	if animated_sprite == null or not animated_sprite.has_method("play"):
		return

	# Dead overrides everything
	if current_state == State.DEAD:
		if animated_sprite.get("animation") != "Death":
			animated_sprite.call("play", "Death")
		return

	if role in [Roles.Kind.IMP, Roles.Kind.BRUTE]:
		if player_exists():
			animated_sprite.flip_h = player_ref.global_position.x < global_position.x
		if animated_sprite.animation == &"Hurt" and animated_sprite.is_playing():
			return
		if attack_warning.visible:
			animated_sprite.play("Attack")
			return
		animated_sprite.play("Walk" if velocity.length() > 5 else "Idle")
		return

	# Flip based on movement
	if velocity.x != 0 and "flip_h" in animated_sprite:
		animated_sprite.flip_h = velocity.x < 0

	# Walk or Idle
	if velocity.length() > 5:
		if animated_sprite.get("animation") != "Walk":
			animated_sprite.call("play", "Walk")
	else:
		if animated_sprite.get("animation") != "Idle":
			animated_sprite.call("play", "Idle")


func play_hurt_animation() -> void:
	if animated_sprite == null or not animated_sprite.has_method("play"):
		return

	animated_sprite.call("play", "Hurt")
	if animated_sprite.has_signal("animation_finished"):
		await animated_sprite.animation_finished

	if current_state != State.DEAD:
		update_animation()
