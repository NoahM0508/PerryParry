extends CharacterBody2D

const PixelFX := preload("res://PerryParry/scripts/pixel_fx.gd")

const CombatEffects = preload("res://PerryParry/scripts/combat_effects.gd")

@export_category("Debug")
## Debug builds only: invulnerable, unlimited upgrade slots and repeatable ranks, Mythic cards.
@export var god_mode := false:
	set(value):
		god_mode = value and OS.is_debug_build()
		if is_node_ready() and upgrades:
			upgrades.debug_unlimited = god_mode
			if god_mode:
				UpgradeManager.records.mark_practice()

@export_category("Weapon System")
@export var starting_weapon_stats: Resource 

@export_category("Movement Stats")
@export var move_speed: float = 180.0
@export var dash_speed: float = 420.0
@export var dash_duration: float = 0.2
@export var dash_cooldown: float = 1.0

@export_category("Combat Stats")
@export var max_health: int = 100
@export var invincibility_duration: float = 0.35
@export var fire_action: String = "shoot"
@export var reload_action: String = "reload"

@export_category("Spawners")
@export var floor_weapon_scene: PackedScene 

@export_category("Parry Settings")
@export var parry_duration: float = 0.22
@export var parry_whiff_cooldown: float = 0.55
@export var parry_xp_reward: int = 5
@export var parries_for_level_two: int = 8
@export var parries_required_increase: int = 6

@export_category("Parry Cone & Aiming")
@export var base_parry_cone_angle: float = 60.0   ## Full cone width in degrees before upgrades
@export var max_parry_cone_angle: float = 160.0
@export var cone_angle_per_window_extension_level: float = 8.0
@export var window_extension_level_size: float = 0.08
@export var parry_range: float = 80.0              ## Pixel reach of the cone
@export var sweet_spot_angle: float = 20.0         ## Center wedge for Perfect Parry
@export var sweet_spot_window: float = 0.08        ## Seconds at start for Perfect Parry

@export_category("Parry Effects")
## Changes only ring artwork, not the damage or stun radius.
@export_range(0.2, 1.0, 0.05) var parry_fx_scale := 0.65
@export var parry_duplicate_spread_degrees: float = 24.0
@export var shockwave_push_distance: float = 32.0
@export var perfect_parry_damage_multiplier: float = 2.5

@export_category("Parry Combo")
@export var combo_timeout: float = 1.5           ## Seconds before combo resets
@export var combo_max_stacks: int = 5
@export var combo_damage_per_stack: float = 0.15  ## +15% deflection damage per stack
@export var combo_speed_per_stack: float = 0.05   ## +5% move speed per stack

@export var upgrades: PlayerUpgrades
@export var hud: CanvasLayer

@onready var parry_hitbox: Area2D = $ParryHitbox
@onready var parry_arc_visual: Node2D = $ParryArcVisual
@onready var dash_particles: GPUParticles2D = $DashParticles2D
@onready var combat_stats: CombatStats = $Combat_stats

@onready var weapon_inventory: WeaponInventory = $WeaponInventory
@onready var weapon_holder: WeaponHolder = $WeaponHolder

# --- ANIMATION & AUDIO NODES ---
@onready var anim = $AnimatedSprite2D
@onready var audio_dash = $Audio/DashAudio
@onready var audio_parry = $Audio/ParryAudio
@onready var audio_whiff = $Audio/ParryWhiff
@onready var audio_flinch = $Audio/FlinchAudio
@onready var audio_die = $Audio/DieAudio

const upgrade_screen = preload("res://PerryParry/scenes/upgrade_screen.tscn")

signal health_changed(current: int, max: int)
signal ammo_changed(current: int, max: int)
signal weapon_reloaded(slot_index: int)
signal xp_changed(current, required, level)
signal parry_xp_changed(current, required, level)
signal dash_started(time: float)
signal parry_started(time: float)

var health: int = max_health
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var invincibility_timer: float = 0.0
var is_dashing: bool = false
var last_direction: Vector2 = Vector2.RIGHT
var player_level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 100
var parry_level: int = 1
var current_parry_xp: int = 0
var parry_xp_to_next: int = 8
var is_parrying: bool = false
var parry_cooldown_timer: float = 0.0
var pending_upgrade_queue: Array[String] = []
var upgrade_in_progress: bool = false
var active_upgrade_screen: CanvasLayer
var passive_regen_bank: float = 0.0
var crit_overload_timer: float = 0.0
const ECHO_COOLDOWN := 0.6
var echo_timer := 0.0
var temp_shield := 0
var riposte_ready := false
var quick_timer := 0.0
var wind_timer := 0.0
var momentum_timer := 0.0
var horizon_timer := 0.0
var horizon_center := Vector2.ZERO
var wakes: Array[Dictionary] = []
var shield := 0
var surge_timer := 0.0

# --- DIRECTIONAL PARRY STATE ---
var parry_aim_direction: Vector2 = Vector2.RIGHT
@onready var touch := preload("res://PerryParry/scripts/touch_controls.gd").new()
var stick_aim := Vector2.ZERO
var _stick_axes := Vector2.ZERO
var _aim_device := -1

func aim_point() -> Vector2:
	if touch.active:
		return touch.target if touch.firing else global_position + last_direction * 128.0
	if stick_aim.is_zero_approx():
		return get_global_mouse_position()
	return global_position + stick_aim * 128.0

# Keep the pad reticle nearby, but converge the offset muzzle farther down
# the same line so barrel compensation does not amplify over long shots.
func weapon_target() -> Vector2:
	if touch.active or stick_aim.is_zero_approx(): return aim_point()
	return global_position + stick_aim * 640.0

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		if event.device != _aim_device:
			if absf(event.axis_value) < 0.24:
				return
			_aim_device = event.device
			_stick_axes = Vector2.ZERO
		if event.axis == JOY_AXIS_RIGHT_X:
			_stick_axes.x = event.axis_value
		else:
			_stick_axes.y = event.axis_value
		# Keep the last intentional direction when the stick returns to center.
		if _stick_axes.length_squared() >= 0.24 * 0.24:
			stick_aim = _stick_axes.normalized()
	elif event is InputEventMouseButton or (event is InputEventMouseMotion and not event.relative.is_zero_approx()):
		_clear_pad_aim()

func _clear_pad_aim() -> void:
	stick_aim = Vector2.ZERO
	_stick_axes = Vector2.ZERO
	_aim_device = -1

func _on_pad_changed(device: int, connected: bool) -> void:
	if not connected and device == _aim_device:
		_clear_pad_aim()
var parried_in_current_window: bool = false
var parry_active_timer: float = 0.0   ## Counts UP from 0 during active parry window
var is_perfect_parry: bool = false

# --- PARRY COMBO STATE ---
var combo_count: int = 0
var parry_streak := 0
var combo_timer: float = 0.0
var _dash_targets: Dictionary = {}
var _dash_exceptions: Array[PhysicsBody2D] = []


@onready var world_health := TextureProgressBar.new()

func _update_world_health(current: int, maximum: int) -> void:
	world_health.max_value = maximum
	world_health.value = current
	world_health.visible = current > 0 and current < maximum

func get_guard_recovery() -> float:
	var penalty := 1.4 if "Fragile Guard" in UpgradeManager.rules.mods else 1.0
	return parry_whiff_cooldown * (1.0 - combat_stats.guard_cut / 100.0) * penalty

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	touch.player = self
	layer.add_child(touch)
	Input.joy_connection_changed.connect(_on_pad_changed)
	add_to_group("Player")
	var style := preload("res://PerryParry/scripts/upgrade_skin.gd")
	world_health.name = "PlayerHealth"
	world_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_health.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	style.meter(world_health, style.RED, 26)
	world_health.custom_minimum_size = Vector2(26, 5)
	world_health.position = Vector2(-16, 14)
	world_health.size = Vector2(26, 5)
	world_health.z_index = 55
	add_child(world_health)
	health_changed.connect(_update_world_health)
	PixelFX.shadow(self, Vector2(-3,10), 11)
	anim.sprite_frames = preload("res://PerryParry/scripts/descent_frames.gd").hero(UpgradeManager.build_index)
	anim.texture_filter = TEXTURE_FILTER_NEAREST
	anim.position = Vector2(-3,-6)
	anim.scale = Vector2.ONE
	anim.play("Idle")
	anim.self_modulate = UpgradeManager.player_tint()
	upgrades = upgrades.duplicate(true) if upgrades != null else PlayerUpgrades.new()
	if combat_stats:
		combat_stats.base_max_health = max_health
		combat_stats.base_move_speed = move_speed
	parry_xp_to_next = parries_for_level_two
	rebuild_stats()
	health = max_health

	# Restore state if returning from an Arena scene transition!
	if UpgradeManager.has_saved_data:
		UpgradeManager.restore_player_state(self)
		UpgradeManager.restore_current_scene_state(get_tree().current_scene)
		god_mode = upgrades.debug_unlimited
	upgrades.debug_unlimited = god_mode

	# 1. If returning to maze level from an Arena exit door
	if UpgradeManager.is_returning_to_maze and UpgradeManager.return_spawn_position != Vector2.ZERO:
		global_position = UpgradeManager.return_spawn_position + Vector2(0, 32)
		UpgradeManager.return_spawn_position = Vector2.ZERO
		UpgradeManager.is_returning_to_maze = false
	# 2. Otherwise, if entering an Arena room, position player right in front of the Arena door in the new scene
	elif not UpgradeManager.is_returning_to_maze:
		var doors = get_tree().get_nodes_in_group("Doors")
		var matched_door: Node2D = null
		for d in doors:
			if d is Node2D:
				if d.get("is_exit_door") == true or d.get("door_id") == UpgradeManager.target_door_id:
					matched_door = d
					break
		if matched_door != null:
			global_position = matched_door.global_position + Vector2(0, 48)
		UpgradeManager.target_door_id = 0

	# Listen for new physical weapons to hook up their UI signals
	weapon_holder.weapon_changed.connect(_on_weapon_changed)

	weapon_holder.initialize(self)
	if UpgradeManager.has_saved_data and UpgradeManager.saved_player_data.has("ammo") and not UpgradeManager.saved_player_data.has("weapon_runtime"):
		var equipped = weapon_holder.get_weapon()
		if equipped:
			equipped.current_ammo = mini(UpgradeManager.saved_player_data.ammo, equipped.get_magazine_size())
			if equipped.current_ammo == 0:
				equipped.reload()

	# Only equip starting weapon on a fresh run when no saved data exists!
	if not UpgradeManager.has_saved_data and starting_weapon_stats and weapon_inventory.slots[0] == null:
		weapon_inventory.equip_weapon(UpgradeManager.starter(starting_weapon_stats), 0)

	# Initialize the HUD if we linked it in the editor!
	if hud:
		hud.initialize(self)
		hud.visible = true
	emit_signal("health_changed", health, max_health)
func _physics_process(delta: float) -> void:
	touch.refresh()
	quick_timer = maxf(0, quick_timer - delta)
	wind_timer = maxf(0, wind_timer - delta)
	momentum_timer = maxf(0, momentum_timer - delta)
	if horizon_timer > 0:
		pull_vortex_projectiles(minf(delta, horizon_timer), true)
		horizon_timer -= delta
	echo_timer = maxf(0.0, echo_timer - delta)
	surge_timer = maxf(0.0, surge_timer - delta)
	# Dash Timer Logic
	if dash_timer > 0.0:
		dash_timer -= delta
		if dash_timer <= 0.0:
			is_dashing = false
			if combat_stats.wind_guard > 0:
				wind_timer = 0.8
			if UpgradeManager.build_index == UpgradeManager.Build.RUNNER:
				surge_timer = combat_stats.surge_duration
				PixelFX.burst(self, global_position, PixelFX.HIT, 32, Color("ffc158"))
			clear_dash_exceptions()
			modulate.a = 1.0

	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)

	if invincibility_timer > 0.0:
		invincibility_timer -= delta
		if invincibility_timer <= 0.0:
			modulate.a = 1.0

	if parry_cooldown_timer > 0.0:
		parry_cooldown_timer = maxf(0.0, parry_cooldown_timer - delta)
	if crit_overload_timer > 0.0:
		crit_overload_timer = maxf(0.0, crit_overload_timer - delta)

	# Track how long parry has been active (for sweet spot window detection)
	if is_parrying:
		parry_active_timer += delta
		update_parry_aim_direction()
		pull_vortex_projectiles(delta)
		check_active_parry_cone()

	# Combo timer decay
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer <= 0.0:
			combo_count = 0

	process_passive_regen(delta)

	# Movement Logic
	var input_direction := touch.direction if touch.active else Input.get_vector("Left", "Right", "Up", "Down", 0.22).normalized()

	if input_direction.length_squared() > 0.0:
		last_direction = input_direction

	# Dash Input
	var dash_direction := touch.pending_dash
	touch.pending_dash = Vector2.ZERO
	if dash_direction.is_zero_approx() and Input.is_action_just_pressed("L_Shift"):
		dash_direction = last_direction
	# Parry starts on the input event, so it wins a same-tick tie without spending dash.
	if not dash_direction.is_zero_approx() and not is_parrying and not is_dashing and dash_cooldown_timer <= 0.0:
		start_dash(dash_direction)

	if is_dashing:
		velocity = last_direction * get_dash_speed()
	else:
		var speed_bonus: float = 1.0 + (combo_count * combo_speed_per_stack)
		if surge_timer > 0.0:
			speed_bonus *= 1.25
		if combat_stats.is_berserking(health, max_health):
			speed_bonus *= 1.2 + 0.05 * combat_stats.rank("berserker")
		if momentum_timer > 0:
			speed_bonus *= 1.0 + combat_stats.momentum_speed / 100.0
		if combat_stats.reload_move > 0:
			var gun = weapon_holder.get_weapon()
			if gun and gun.is_reloading:
				speed_bonus *= 1.0 + combat_stats.reload_move / 100.0
		velocity = input_direction * combat_stats.get_move_speed() * speed_bonus

	var previous_position := global_position
	if is_dashing and combat_stats.has_dash_strike:
		ignore_dash_enemies()
	move_and_slide()
	var displacement := global_position - previous_position
	dash_particles.emitting = is_dashing and not displacement.is_zero_approx()
	if dash_particles.emitting:
		# Follow the actual slide, including steering and glancing off walls.
		var trail := displacement.normalized()
		dash_particles.position = Vector2(-3, -2) - trail * 10.0
		dash_particles.rotation = trail.angle()
		# World-space particles inherit emission direction, not texture rotation.
		var dust := dash_particles.process_material as ParticleProcessMaterial
		var angle := -dash_particles.global_rotation_degrees
		dust.angle_min = angle
		dust.angle_max = angle
	if not wakes.is_empty():
		tick_wakes(delta)
	if is_dashing and combat_stats.has_dash_strike:
		process_dash_strike(previous_position, global_position)

	if touch.active: touch.acquire()
	# --- ANIMATION & FACING LOGIC ---
	var aim := aim_point() - global_position
	anim.flip_h = aim.x < 0.0
	# Keep the grip ahead of Perry without passing the cursor at close range.
	weapon_holder.position = Vector2(anim.position.x, 1) + (aim * 0.6).limit_length(10.0)
	if not is_dashing:
		if not is_parrying:
			if velocity.length_squared() > 0:
				anim.play("Walk")
			else:
				anim.play("Idle")


	var shoot := touch.firing if touch.active else Input.is_action_pressed("Left Click")
	if shoot and not (is_in_group("PracticePlayer") and get_viewport().gui_get_hovered_control() is BaseButton):
		weapon_holder.fire()
	if Input.is_action_just_pressed("Reload"):
		weapon_holder.reload()

func get_dash_speed() -> float:
	return dash_speed * (1.25 if combat_stats.has_dash_strike else 1.0)

func start_dash(direction: Vector2) -> void:
	_dash_targets.clear()
	is_dashing = true
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown * (1.0 - combat_stats.dash_cut / 100.0)
	if combat_stats.wake_slow > 0:
		wakes.append({"start": global_position, "end": global_position, "time": 0.6 + 0.15 * combat_stats.rank("slipstream_wake")})
	var protection := invincibility_duration + (0.1 if combat_stats.has_dash_strike else 0.0)
	invincibility_timer = maxf(invincibility_timer, protection)
	last_direction = direction.normalized() if direction.length_squared() > 0.0 else last_direction
	modulate.a = 0.6
	velocity = last_direction * get_dash_speed()

	anim.play("Dash")
	if MusicManager.can_play() and audio_dash.stream: audio_dash.play()

	emit_signal("dash_started", dash_cooldown_timer)

func take_damage(amount: int, source := "Hazard") -> void:
	UpgradeManager.saves.quiet = 0
	if god_mode or is_in_group("PracticePlayer") or invincibility_timer > 0.0 or health <= 0:
		return

	var effective_evasion: float = combat_stats.get_effective_evasion_chance()
	if effective_evasion > 0.0 and randf() < effective_evasion:
		_show_evasion()
		return

	var protection := combat_stats.guard_defense if is_parrying else 0.0
	if wind_timer > 0:
		protection = maxf(protection, combat_stats.wind_guard)
	var final_damage := roundi(maxi(0, amount - combat_stats.armor_rating) * (1.0 - protection / 100.0))
	var absorbed := mini(final_damage, temp_shield)
	temp_shield -= absorbed
	final_damage -= absorbed
	UpgradeManager.records.block(maxi(0, amount - final_damage))
	if final_damage <= 0:
		return
	if shield > 0:
		var blocked := mini(shield, final_damage)
		UpgradeManager.records.block(blocked)
		shield -= blocked
		final_damage -= blocked
		PixelFX.burst(self, global_position, PixelFX.SHOCK, 48, Color("80edff"))
		if final_damage == 0:
			invincibility_timer = invincibility_duration
			return

	PixelFX.burst(self, global_position, PixelFX.HIT, 44, Color("ff837e"))
	UpgradeManager.records.hurt(mini(health, final_damage), source, UpgradeManager.dungeon_time)
	health = max(0, health - final_damage)
	invincibility_timer = invincibility_duration
	modulate.a = 0.6

	if health > 0:
		anim.play("Flinch")
		if MusicManager.can_play() and audio_flinch.stream: audio_flinch.play()
	else:
		die()
	
	emit_signal("health_changed", health, max_health)

func _show_evasion() -> void:
	var popup := Label.new()
	popup.name = "Evaded"
	popup.text = "EVADE!"
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_theme_font_size_override("font_size", 12)
	popup.add_theme_constant_override("outline_size", 3)
	popup.add_theme_color_override("font_color", Color("84ffdc"))
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.size.x = 64
	popup.z_index = 200
	get_tree().current_scene.add_child(popup)
	popup.global_position = global_position + Vector2(-32, -35)
	var tween := popup.create_tween().set_parallel()
	tween.tween_property(popup, "position:y", popup.position.y - 16, 0.48)
	tween.tween_property(popup, "modulate:a", 0.0, 0.25).set_delay(0.23)
	tween.chain().tween_callback(popup.queue_free)

func heal(amount: int) -> void:
	if amount <= 0 or health <= 0:
		return
	health = min(max_health, health + amount)
	emit_signal("health_changed", health, max_health)

func process_passive_regen(delta: float) -> void:
	if combat_stats.passive_regen <= 0.0 or health <= 0 or health >= max_health:
		passive_regen_bank = 0.0
		return

	passive_regen_bank += combat_stats.passive_regen * delta
	var whole_heal := int(passive_regen_bank)
	if whole_heal <= 0:
		return

	passive_regen_bank -= whole_heal
	heal(whole_heal)

func on_enemy_killed(_enemy: Node) -> void:
	if combat_stats.life_steal <= 0.0:
		return
	heal(int(combat_stats.life_steal))

func has_crit_overload_bonus() -> bool:
	return combat_stats.has_crit_overload and crit_overload_timer > 0.0

func get_crit_overload_bonus() -> float:
	return combat_stats.crit_bonus if has_crit_overload_bonus() else 0.0

func die() -> void:
	touch.reset()
	touch.hide()
	# A shard can open the picker earlier in the same physics callback.
	# Cancel without emitting upgrade_finished, which would heal or rebuild.
	pending_upgrade_queue.clear()
	if is_instance_valid(active_upgrade_screen):
		active_upgrade_screen.hide()
		active_upgrade_screen.queue_free()
		active_upgrade_screen = null
		get_tree().paused = false
	upgrade_in_progress = false
	UpgradeManager.records.finish(UpgradeManager, self, true)
	print("Player died")
	clear_dash_exceptions()
	is_parrying = false
	anim.modulate = Color.WHITE
	parry_arc_visual.deactivate()
	dash_particles.emitting = false
	if parry_hitbox:
		parry_hitbox.set_deferred("monitoring", false)
	set_physics_process(false)
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)

	if anim:
		anim.play("Die")
	if MusicManager.can_play() and audio_die.stream: audio_die.play()

	await get_tree().create_timer(0.5).timeout
	show_game_over_screen()

func show_game_over_screen() -> void:
	var screen := preload("res://PerryParry/scripts/game_over_screen.gd").new()
	get_tree().current_scene.add_child(screen)

func pick_up_weapon(weapon_stats: Resource, runtime: Dictionary = {}) -> bool:
	var slot := weapon_inventory.equipped_slot
	if weapon_inventory.slots[slot] != null:
		slot = weapon_inventory.slots.find(null)
	if slot < 0 or not weapon_stats:
		return false
	weapon_inventory.equip_weapon(weapon_stats, slot, runtime)
	return true

# Hooks up the new weapon's signals dynamically when WeaponHolder creates it
func _on_weapon_changed(new_weapon: Node2D) -> void:
	if new_weapon:
		if new_weapon.has_signal("ammo_changed") and not new_weapon.ammo_changed.is_connected(_on_weapon_ammo_changed):
			new_weapon.ammo_changed.connect(_on_weapon_ammo_changed)
		if new_weapon.has_signal("reload_finished") and not new_weapon.reload_finished.is_connected(_on_weapon_reload_finished):
			new_weapon.reload_finished.connect(_on_weapon_reload_finished)

		# Force an immediate UI update for the newly held weapon
		if new_weapon.has_method("get_ammo"):
			var a = new_weapon.call("get_ammo")
			if typeof(a) == TYPE_DICTIONARY and a.has("current") and a.has("max"):
				emit_signal("ammo_changed", a["current"], a["max"])

func _on_weapon_ammo_changed(current: int, max: int) -> void:
	emit_signal("ammo_changed", current, max)

func _on_weapon_reload_finished() -> void:
	emit_signal("weapon_reloaded", weapon_inventory.equipped_slot)

func try_parry() -> void:
	if parry_cooldown_timer <= 0.0 and not is_parrying and not is_dashing and health > 0:
		execute_parry()

func _unhandled_input(_event: InputEvent) -> void:
	if _event.is_action_pressed("Space"): try_parry()
	if _event.is_action_pressed("Q"):
		drop_active_weapon()
	elif _event.is_action_pressed("Swap_Weapon"):
		weapon_inventory.swap()

func drop_active_weapon() -> void:
	drop_weapon(weapon_inventory.equipped_slot)

func drop_weapon(slot: int) -> void:
	var stats := weapon_inventory.slots[slot]
	if stats == null: return
	var drop = floor_weapon_scene.instantiate()
	drop.global_position = global_position
	drop.stats = stats
	# A stowed weapon already has its runtime saved by WeaponHolder.before_swap.
	if slot == weapon_inventory.equipped_slot:
		drop.runtime_state = weapon_holder.get_weapon().snapshot_runtime()
	else:
		drop.runtime_state = weapon_inventory.runtime_states[slot].duplicate(true)
	get_tree().current_scene.add_child(drop)
	weapon_inventory.equip_weapon(null, slot)

func execute_parry() -> void:
	UpgradeManager.records.count("attempts")
	is_parrying = true
	parried_in_current_window = false
	parry_active_timer = 0.0
	is_perfect_parry = false

	update_parry_aim_direction()

	parry_hitbox.set_deferred("monitoring", true)

	anim.modulate = Color(1.0, 0.45, 0.45)
	emit_signal("parry_started", get_guard_recovery())

	# Activate the procedural arc visual
	if parry_arc_visual and parry_arc_visual.has_method("activate"):
		parry_arc_visual.activate(
			parry_aim_direction,
			get_current_cone_angle(),
			parry_range,
			get_perfect_angle()
		)

	anim.play("Parry")

	check_active_parry_cone()

	await get_tree().create_timer(get_parry_window(), false).timeout

	# --- Parry window expired ---
	parry_hitbox.set_deferred("monitoring", false)
	is_parrying = false

	# Deactivate the arc visual
	if parry_arc_visual and parry_arc_visual.has_method("deactivate"):
		parry_arc_visual.deactivate()

	# Keep the class tint in self_modulate and the dash trail independent.
	anim.modulate = Color.WHITE

	# --- WHIFF PENALTY: If nothing was parried, apply the long cooldown ---
	if not parried_in_current_window:
		parry_cooldown_timer = get_guard_recovery()
		if health > 0 and MusicManager.can_play() and audio_whiff.stream:
			audio_whiff.play()
	# If something WAS parried, cooldown was already reset to 0.0 inside the
	# deflection handler, so the player can immediately parry again.

func update_parry_aim_direction() -> void:
	var new_direction := touch.parry_direction() if touch.active else global_position.direction_to(aim_point())
	if new_direction.length_squared() == 0.0:
		new_direction = parry_aim_direction
	if new_direction.length_squared() == 0.0:
		new_direction = Vector2.RIGHT

	parry_aim_direction = new_direction.normalized()

	if is_parrying and parry_arc_visual and parry_arc_visual.has_method("update_cone"):
		parry_arc_visual.update_cone(
			parry_aim_direction,
			get_current_cone_angle(),
			parry_range,
			get_perfect_angle()
		)

func get_perfect_angle() -> float:
	return minf(get_current_cone_angle(), sweet_spot_angle + combat_stats.perfect_angle_bonus)

func get_parry_window() -> float:
	return parry_duration + combat_stats.window_extension

func get_current_cone_angle() -> float:
	## Returns the active guard cone width. Window Extension adds timing,
	## and now also widens the active cone slightly, up to a hard cap.
	var extension_levels: float = 0.0
	if window_extension_level_size > 0.0:
		extension_levels = combat_stats.window_extension / window_extension_level_size
	var upgraded_angle: float = base_parry_cone_angle + (extension_levels * cone_angle_per_window_extension_level)
	return clamp(upgraded_angle, base_parry_cone_angle, max_parry_cone_angle)

func is_in_parry_cone(target_position: Vector2) -> bool:
	## Check if a target position falls within the current directional parry cone.
	var to_target: Vector2 = global_position.direction_to(target_position)
	var angle_diff: float = abs(parry_aim_direction.angle_to(to_target))
	var half_cone_rad: float = deg_to_rad(get_current_cone_angle() / 2.0)
	var distance: float = global_position.distance_to(target_position)
	return angle_diff <= half_cone_rad and distance <= parry_range

func check_perfect_parry(target_position: Vector2) -> bool:
	## Returns true if this deflection qualifies as a Perfect Parry.
	## Condition 1: Within the first sweet_spot_window seconds of activation.
	## Condition 2: OR target is within the center sweet_spot_angle degrees.
	if parry_active_timer <= sweet_spot_window:
		return true
	var to_target: Vector2 = global_position.direction_to(target_position)
	var angle_diff: float = abs(parry_aim_direction.angle_to(to_target))
	var half_sweet_rad: float = deg_to_rad(get_perfect_angle() / 2.0)
	return angle_diff <= half_sweet_rad

func check_active_parry_cone() -> void:
	## The cone itself is the active parry area. This catches projectiles
	## already inside or passing through the cone even if they never touch
	## the small Area2D backup hitbox.
	var scene_root = get_tree().current_scene
	if scene_root == null:
		return

	for area in get_tree().get_nodes_in_group("Projectiles"):
		if area is Area2D:
			try_parry_projectile(area)

func try_parry_projectile(area: Area2D) -> bool:
	if not is_parrying or area.is_queued_for_deletion():
		return false
	if area == parry_hitbox or (area is Boulder and not area.core):
		return false
	if area.get("is_parried") == true or area.get("is_duplicate") == true:
		return false
	if not area.has_method("get_parried"):
		return false
	if area.get("shooter") == self:
		return false
	if not is_in_parry_cone(area.global_position):
		return false

	area.set("is_parried", true)
	var original_shooter = area.get("shooter")
	is_perfect_parry = check_perfect_parry(area.global_position)
	increment_combo()

	deflect_projectile(area)
	area.get_parried(self)
	spawn_duplicate_parry_bullets(area, area.direction)

	_reward_parry(area, original_shooter)
	return true

func counter_charge(boss: Node2D) -> bool:
	if not is_parrying or not is_in_parry_cone(boss.global_position):
		return false
	is_perfect_parry = check_perfect_parry(boss.global_position)
	increment_combo()
	_reward_parry(null, boss)
	return true

func _reward_parry(area: Area2D, original_shooter) -> void:
	UpgradeManager.saves.quiet = 0
	UpgradeManager.records.parry(is_perfect_parry, combo_count)
	_class_parry(area)
	var contact: Vector2 = area.global_position if area else original_shooter.global_position
	PixelFX.burst(self, contact, PixelFX.SPARK if is_perfect_parry else PixelFX.HIT,
		42 if is_perfect_parry else 32, Color("ffe282") if is_perfect_parry else Color("83faff"), 0.22)
	apply_parry_success_effects(area, original_shooter)
	if not parried_in_current_window:
		UpgradeManager.records.count("catches")
		_shake_camera()
		preload("res://PerryParry/scripts/combat_effects.gd").hitstop(get_tree())

	if not parried_in_current_window and MusicManager.can_play() and audio_parry.stream:
		audio_parry.play()
	parried_in_current_window = true
	parry_cooldown_timer = 0.0

	var parry_xp_gained: int = 1 + max(0, combat_stats.parry_accuracy_level - 10)
	if parry_streak % 5 == 0:
		parry_xp_gained += 1
	if is_perfect_parry:
		parry_xp_gained += 1
	gain_parry_xp(parry_xp_gained)

func _class_parry(area: Area2D) -> void:
	match UpgradeManager.build_index:
		UpgradeManager.Build.PERRY:
			if not is_perfect_parry or echo_timer > 0.0 or not area is Projectile:
				return
			echo_timer = ECHO_COOLDOWN
			# Copy the finished deflection; never duplicate its secondary procs.
			var echo: Projectile = area.make_copy(parry_aim_direction)
			echo.is_echo = true
			echo.damage = maxi(1, roundi(area.damage * combat_stats.echo_fraction))
			echo.shrapnel_count = 0
			echo.hit_effect = WeaponStats.HitEffect.NONE
			echo.modulate = Color("ffce65")
			echo.speed *= 0.8
			CombatEffects.spawn_projectile(echo, get_tree().current_scene, area.global_position)
		UpgradeManager.Build.GUARDIAN:
			shield = mini(combat_stats.shield_capacity, shield + combat_stats.shield_gain)
			PixelFX.burst(self, global_position, PixelFX.SHOCK, 40, Color("85faff"))
		UpgradeManager.Build.RUNNER:
			dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - 0.35)

var shake_tween: Tween
var rest_offset: Vector2

func _shake_camera() -> void:
	var camera := get_node_or_null("Camera2D") as Camera2D
	if not camera:
		return
	if shake_tween and shake_tween.is_valid():
		shake_tween.kill()
		camera.offset = rest_offset
	rest_offset = camera.offset
	var kick := parry_aim_direction * float(SettingsManager.values.Shake) * 0.025
	if not kick.is_zero_approx():
		shake_tween = camera.create_tween()
		shake_tween.tween_property(camera, "offset", rest_offset - kick, 0.025)
		shake_tween.tween_property(camera, "offset", rest_offset + kick * 0.5, 0.035)
		shake_tween.tween_property(camera, "offset", rest_offset, 0.045)

func try_parry_projectile_sweep(bullet: Area2D, from: Vector2, to: Vector2) -> bool:
	if not is_parrying or from.distance_to(global_position) > parry_range + from.distance_to(to):
		return false
	var original_position := bullet.global_position
	var steps := maxi(1, ceili(from.distance_to(to) / 8.0))
	for i in range(steps + 1):
		var point := from.lerp(to, float(i) / float(steps))
		if is_in_parry_cone(point):
			bullet.global_position = point
			if try_parry_projectile(bullet):
				return true
	bullet.global_position = original_position
	return false

func parry_path_is_clear(from: Vector2, to: Vector2) -> bool:
	var excludes: Array[RID] = [get_rid()]
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		if enemy is CollisionObject2D:
			excludes.append(enemy.get_rid())
	var query := PhysicsRayQueryParameters2D.create(from, to, 1, excludes)
	query.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func tick_wakes(delta: float) -> void:
	var width := 30.0 if combat_stats.active("Tempest Dash") else 25.0
	if is_dashing:
		wakes.back().end = global_position
	for i in range(wakes.size() - 1, -1, -1):
		var trail := wakes[i]
		trail.time -= delta
		if trail.time <= 0:
			wakes.remove_at(i)
			continue
		for group in ["Enemies", "Projectiles"]:
			for target in get_tree().get_nodes_in_group(group):
				if target.get("wake_timer") == null or (group == "Projectiles" and not target.is_hostile_to(self)):
					continue
				var point: Vector2 = trail.start
				if trail.start != trail.end:
					point = Geometry2D.get_closest_point_to_segment(target.global_position, trail.start, trail.end)
				if point.distance_to(target.global_position) <= width and parry_path_is_clear(point, target.global_position):
					target.wake_timer = 2.0 * delta
					target.wake_fraction = (combat_stats.wake_slow if group == "Enemies" else combat_stats.wake_shots) / 100.0

func empty_blast() -> void:
	var radius := 56 + 8 * combat_stats.rank("volatile_mag")
	damage_nearby_enemies(global_position, radius, roundi(combat_stats.volatile_damage), false, "Volatile Mag")
	spawn_vfx_ring(global_position, radius * parry_fx_scale, Color.ORANGE)
	if combat_stats.active("Flash Reload"):
		for shot in get_tree().get_nodes_in_group("Projectiles"):
			if shot is Projectile and shot.is_hostile_to(self) and global_position.distance_to(shot.global_position) <= radius:
				shot.finish()

func pull_vortex_projectiles(delta: float, mini_pull := false) -> void:
	if not combat_stats.has_bullet_vortex:
		return
	var origin := horizon_center if mini_pull else global_position
	var destination := origin if mini_pull else origin + parry_aim_direction * parry_range * 0.65
	var reach := 120.0 if mini_pull else combat_stats.vortex_reach
	var speed := 120.0 if mini_pull else combat_stats.vortex_speed
	for bullet in get_tree().get_nodes_in_group("Projectiles"):
		if not bullet.has_method("is_hostile_to") or not bullet.is_hostile_to(self):
			continue
		if bullet is Boulder and not bullet.core:
			continue
		if bullet.global_position.distance_to(origin) > reach:
			continue
		var next: Vector2 = bullet.global_position.move_toward(destination, speed * delta)
		if parry_path_is_clear(origin, bullet.global_position) and parry_path_is_clear(bullet.global_position, next):
			if combat_stats.active("Event Horizon"):
				bullet.apply_chronoshift(combat_stats.slow_duration, combat_stats.slow_fraction)
			bullet.global_position = next

func ignore_dash_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		if enemy is PhysicsBody2D and enemy not in _dash_exceptions:
			add_collision_exception_with(enemy)
			_dash_exceptions.append(enemy)

func clear_dash_exceptions() -> void:
	for enemy in _dash_exceptions:
		if is_instance_valid(enemy):
			remove_collision_exception_with(enemy)
	_dash_exceptions.clear()

func process_dash_strike(from: Vector2, to: Vector2) -> void:
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		var id: int = enemy.get_instance_id()
		if _dash_targets.has(id):
			continue
		var point := Geometry2D.get_closest_point_to_segment(enemy.global_position, from, to)
		if point.distance_to(enemy.global_position) > 30.0 or not parry_path_is_clear(point, enemy.global_position):
			continue
		_dash_targets[id] = true
		var power := combat_stats.scale_damage(combat_stats.dash_damage)
		var wake = enemy.get("wake_timer")
		if combat_stats.active("Tempest Dash") and wake != null and wake > 0:
			power *= 1.5
		CombatEffects.deal_damage(enemy, power, self, "Dash Strike")
		if enemy.has_method("apply_vulnerable"):
			enemy.apply_vulnerable(3.0, combat_stats.dash_exposure)
		if enemy is CharacterBody2D:
			enemy.move_and_collide(last_direction * 32.0)

func increment_combo() -> void:
	parry_streak = parry_streak + 1 if combo_timer > 0.0 else 1
	combo_count = min(combo_count + 1, combo_max_stacks)
	combo_timer = combo_timeout
	spawn_combo_popup()

func spawn_combo_popup() -> void:
	## Spawns a floating combo text above the player.
	if combo_count < 2:
		return

	var popup = Label.new()
	popup.text = "x%d COMBO!" % combo_count
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", 18 + (combo_count * 2))

	# Color escalates with combo count
	var t: float = float(combo_count - 1) / float(max(1, combo_max_stacks - 1))
	popup.add_theme_color_override("font_color", Color(1.0, 1.0 - t * 0.6, 0.2, 1.0))

	popup.global_position = global_position + Vector2(-40, -50)
	popup.z_index = 200

	get_tree().current_scene.add_child(popup)

	# Animate the popup floating up and fading out
	var tween = popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 40, 0.6)
	tween.tween_property(popup, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(popup.queue_free)

func get_combo_damage_multiplier() -> float:
	## Returns the current combo damage bonus as a multiplier (1.0 = no bonus).
	return 1.0 + (combo_count * combo_damage_per_stack)

func grant_free_level(parry: bool) -> void:
	if health <= 0:
		return
	# Award the entire threshold to preserve progress already earned.
	if parry:
		gain_parry_xp(parry_xp_to_next)
	else:
		gain_xp(xp_to_next_level)

func gain_xp(amount: int) -> void:
	if health <= 0: return
	current_xp += amount
	while current_xp >= xp_to_next_level:
		level_up()
	emit_signal("xp_changed", current_xp, xp_to_next_level, player_level)

func level_up() -> void:
	player_level += 1
	current_xp -= xp_to_next_level
	xp_to_next_level = 20 * mini(36, 5 + floori((player_level - 1) * 0.8))

	pending_upgrade_queue.append("player")

	if !upgrade_in_progress:
		process_upgrade_queue()

func process_upgrade_queue() -> void:
	if health <= 0: return
	upgrade_in_progress = true
	var viewport := get_viewport()
	var previous_cursor := viewport.get_mouse_position()
	var restore_cursor := viewport.get_visible_rect().has_point(previous_cursor) and get_window().has_focus()
	var was_paused := get_tree().paused
	var hud_was_visible: bool = is_instance_valid(hud) and hud.visible
	if is_instance_valid(hud):
		hud.hide()
	get_tree().paused = true

	while pending_upgrade_queue.size() > 0:
		var pool_type: String = pending_upgrade_queue.pop_front()

		var screen = upgrade_screen.instantiate()
		active_upgrade_screen = screen
		get_tree().current_scene.add_child(screen)

		screen.open_upgrade_screen(upgrades, pool_type)

		var skipped: bool = await screen.upgrade_finished
		active_upgrade_screen = null
		if skipped:
			heal(UpgradeManager.skip_heal_amount)
		else:
			rebuild_stats()
		screen.queue_free()

	# Restore once per queue, never steal the pointer from another window.
	if not OS.has_feature("web") and stick_aim.is_zero_approx() and restore_cursor and get_window().has_focus() and DisplayServer.get_name() != "headless" and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		viewport.warp_mouse(previous_cursor)
	get_tree().paused = was_paused
	if is_instance_valid(hud):
		hud.visible = hud_was_visible
	upgrade_in_progress = false
	invincibility_timer = max(invincibility_timer, 0.5)

func gain_parry_xp(amount: int) -> void:
	if health <= 0: return
	current_parry_xp += amount
	while current_parry_xp >= parry_xp_to_next:
		parry_level_up()
	emit_signal("parry_xp_changed", current_parry_xp, parry_xp_to_next, parry_level)

func parry_level_up() -> void:
	parry_level += 1
	current_parry_xp -= parry_xp_to_next
	parry_xp_to_next += parries_required_increase

	pending_upgrade_queue.append("parry")

	if !upgrade_in_progress:
		process_upgrade_queue()

func _on_parry_hitbox_area_entered(area: Area2D) -> void:
	try_parry_projectile(area)

func deflect_projectile(bullet: Area2D) -> void:
	if upgrades == null:
		printerr("Parry Math Failed: Upgrades resource not slotted!")
		return

	bullet.set("is_parried", true)

	# --- DEFLECTION DIRECTION: Aim toward the parry cone direction with accuracy spread ---
	var accuracy_level: int = clamp(combat_stats.parry_accuracy_level, 0, 10)
	var current_spread: float = max(0.0, 60.0 - (accuracy_level * 6.0))
	var random_angle_degrees: float = randf_range(-current_spread * 0.5, current_spread * 0.5)
	var random_angle_radians: float = deg_to_rad(random_angle_degrees)

	# Deflect toward where the player is aiming (cursor) instead of just reversing
	bullet.direction = parry_aim_direction.rotated(random_angle_radians)
	# get_parried transfers ownership after the projectile reacts to its source.

	# --- COMBO DAMAGE BONUS ---
	var damage_mult: float = get_combo_damage_multiplier() * (1.0 + accuracy_level * 0.2)
	damage_mult *= 1.0 + combat_stats.counter_damage / 100.0
	if bullet is Projectile:
		bullet.push_distance = combat_stats.counter_push
		bullet.shatter_bonus = combat_stats.shatter_bonus / 100.0
		bullet.shatter_duration = 2.0 + 0.2 * combat_stats.rank("shatter_guard")
		bullet.prism = combat_stats.active("Prism Ricochet")
		if bullet.prism:
			bullet.ricochet_remaining += 1
	if bullet.get("speed") != null:
		bullet.speed *= 1.0 + accuracy_level * 0.25
	if bullet.get("piercing_remaining") != null:
		bullet.piercing_remaining += CombatStats.roll_count(combat_stats.piercing_bonus)
	if bullet.get("ricochet_remaining") != null:
		bullet.ricochet_remaining = mini(5, bullet.ricochet_remaining + CombatStats.roll_count(combat_stats.ricochet_bonus))
		bullet.bounce_bonus = combat_stats.bounce_bonus
	if bullet.get("shrapnel_count") != null:
		bullet.shrapnel_count = combat_stats.get_shrapnel_count()
		bullet.shrapnel_fraction = combat_stats.get_shrapnel_fraction()

	# --- PERFECT PARRY BONUS ---
	if is_perfect_parry:
		damage_mult *= perfect_parry_damage_multiplier
		if "critical" in bullet:
			bullet.critical = true
		# Perfect parries grant piercing
		if bullet.get("piercing_remaining") != null:
			bullet.piercing_remaining += 2

	# Apply damage scaling to the deflected bullet
	if bullet.get("damage") != null:
		bullet.damage = roundi(combat_stats.scale_damage(bullet.damage) * damage_mult)

func apply_parry_success_effects(bullet: Area2D, original_shooter) -> void:
	if bullet and combat_stats.riposte_damage > 0:
		riposte_ready = true
	if combat_stats.active("Event Horizon"):
		horizon_timer = 0.3
		horizon_center = global_position
	if combat_stats.momentum_speed > 0:
		momentum_timer = 1.5
		dash_cooldown_timer = maxf(0, dash_cooldown_timer - combat_stats.dash_refund)
	temp_shield = mini(25, temp_shield + roundi(combat_stats.temp_gain))
	if combat_stats.kinetic_battery > 0:
		var weapon = weapon_holder.get_weapon()
		if is_instance_valid(weapon):
			weapon.restore_ammo(CombatStats.roll_count(combat_stats.kinetic_battery))
			weapon.reduce_fire_cooldown(0.05 * combat_stats.rank("kinetic_battery"))
	if combat_stats.has_chronoshift:
		for enemy in get_tree().get_nodes_in_group("Enemies"):
			if enemy.global_position.distance_to(global_position) <= 240.0:
				enemy.apply_chronoshift(combat_stats.slow_duration, combat_stats.slow_fraction)
		for projectile in get_tree().get_nodes_in_group("Projectiles"):
			if projectile.global_position.distance_to(global_position) <= 240.0 and projectile.has_method("apply_chronoshift"):
				projectile.apply_chronoshift(combat_stats.slow_duration, combat_stats.slow_fraction)
	if combat_stats.has_crit_overload:
		crit_overload_timer = combat_stats.crit_duration
	if combat_stats.heal_on_deflect > 0.0:
		heal(int(combat_stats.heal_on_deflect))
	if combat_stats.has_explosive:
		var origin: Vector2 = bullet.global_position if is_instance_valid(bullet) else global_position
		if is_instance_valid(original_shooter) and original_shooter is Node2D:
			origin = original_shooter.global_position
		damage_nearby_enemies(origin, combat_stats.blast_radius, combat_stats.retaliation_damage, false, "Explosive Retaliation")
		spawn_vfx_ring(origin, combat_stats.blast_radius * parry_fx_scale, Color(1.0, 0.35, 0.1, 0.75))
	var feedback := is_perfect_parry and combat_stats.feedback_damage > 0
	var merged := feedback and combat_stats.active("Bastion Pulse")
	if feedback:
		var radius := 64.0 + 8 * combat_stats.rank("aegis_feedback")
		var power := roundi(combat_stats.feedback_damage)
		if merged:
			radius = maxf(radius, combat_stats.wave_radius) + 24
			power += combat_stats.wave_damage
		var label := "Bastion Pulse" if merged else "Aegis Feedback"
		damage_nearby_enemies(global_position, radius, power, merged, label, true)
		spawn_vfx_ring(global_position, radius * parry_fx_scale, Color.CYAN)
	if combat_stats.has_shockwave and not merged:
		damage_nearby_enemies(global_position, combat_stats.wave_radius, combat_stats.wave_damage, true, "Shockwave")
		spawn_vfx_ring(global_position, combat_stats.wave_radius * parry_fx_scale, Color(0.1, 0.75, 1.0, 0.75))

func spawn_vfx_ring(center_pos: Vector2, target_radius: float, color: Color) -> void:
	var sheet := PixelFX.FIRE if color.r > color.b else PixelFX.SHOCK
	PixelFX.burst(self, center_pos, sheet, target_radius * 2.2, Color(1,1,1,0.54), 0.38)

func spawn_duplicate_parry_bullets(bullet: Area2D, base_direction: Vector2) -> void:
	if combat_stats.duplication_count <= 0:
		return

	var scene_root = get_tree().current_scene
	if scene_root == null:
		return

	var count := CombatStats.roll_count(combat_stats.duplication_count)
	var spread_rad: float = deg_to_rad(parry_duplicate_spread_degrees)
	for i in range(count):
		var angle: float = (float(i + 1) / float(count + 1) - 0.5) * spread_rad
		if count == 1:
			angle = spread_rad * 0.5
		var copy = bullet.make_copy(base_direction.rotated(angle)) if bullet.has_method("make_copy") else null
		if copy == null:
			continue
		copy.set("is_parried", true)
		copy.set("is_duplicate", true)
		copy.shooter = self
		CombatEffects.spawn_projectile(copy, scene_root, bullet.global_position)

func damage_nearby_enemies(origin: Vector2, radius: float, amount: int, push: bool, source := "Parry chain", interrupt := false) -> void:
	var scene_root = get_tree().current_scene
	if scene_root == null:
		return

	for node in get_tree().get_nodes_in_group("Enemies"):
		if node == self or not node.has_method("take_damage"):
			continue
		if node.global_position.distance_to(origin) > radius:
			continue

		var warned: bool = interrupt and node.get("attack_warning") != null and node.attack_warning.visible
		if warned and not push:
			node.apply_stun(0.1)
		CombatEffects.deal_damage(node, combat_stats.scale_damage(amount), self, source)
		if push and node.has_method("apply_stun"):
			node.apply_stun(1.5)
			if warned and not node.attack_warning.visible:
				if UpgradeManager.build_index == UpgradeManager.Build.GUARDIAN:
					shield = mini(combat_stats.shield_capacity, shield + 3)
				else:
					heal(4)
		if push and node is CharacterBody2D:
			var direction: Vector2 = origin.direction_to(node.global_position)
			if direction.length_squared() > 0.0:
				node.move_and_collide(direction.normalized() * shockwave_push_distance)

func reset_class_ability() -> void:
	temp_shield = 0
	riposte_ready = false
	quick_timer = 0
	wind_timer = 0
	momentum_timer = 0
	horizon_timer = 0
	wakes.clear()
	shield = 0
	echo_timer = 0.0
	surge_timer = 0.0

func rebuild_stats():
	var old_max = max_health

	combat_stats.reset()

	if upgrades:
		UpgradeManager.apply_all_upgrades(upgrades, combat_stats)

	if combat_stats.temp_gain <= 0:
		temp_shield = 0
	if combat_stats.riposte_damage <= 0:
		riposte_ready = false
	if combat_stats.wake_slow <= 0:
		wakes.clear()
	max_health = combat_stats.get_max_health()
	move_speed = combat_stats.get_move_speed()

	if health > 0:
		health = clampi(health + maxi(0, max_health - old_max), 0, max_health)

	var current_weapon = weapon_holder.get_weapon()
	if current_weapon:
		current_weapon.refresh_stats()

	health_changed.emit(health, max_health)
