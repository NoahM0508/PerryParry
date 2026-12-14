extends Node2D

# --- SIGNALS ---
signal ammo_changed(current: int, max: int)
signal reload_started()
signal reload_finished()

# --- MODULAR DATA ---
@export_category("Weapon Configuration")
@export var stats: WeaponStats

# --- NODES ---
@export_category("Node References")
@export var muzzle_node_path: NodePath = NodePath("Muzzle")
@export var fire_timer_node_path: NodePath = NodePath("FireTimer")
@export var reload_timer_node_path: NodePath = NodePath("ReloadTimer")
@export var sprite_node_path: NodePath = NodePath("Sprite2D")

# --- VISUALS ---
@export_category("Visuals & Settings")
@export var aim_at_cursor: bool = true
@export var reload_texture: Texture2D 
@export var reload_icon_scale: float = 1.0

var wielder : CharacterBody2D

var current_ammo: int
var is_reloading: bool = false
var can_shoot: bool = true
var aim_direction: Vector2 = Vector2.RIGHT
var reload_reduction_pending := 0.0

@onready var muzzle := get_node_or_null(muzzle_node_path)
@onready var fire_timer := get_node_or_null(fire_timer_node_path) as Timer
@onready var reload_timer := get_node_or_null(reload_timer_node_path) as Timer
@onready var sprite := get_node_or_null(sprite_node_path) as Sprite2D

var reload_sprite: Sprite2D
var reload_crosshair: Sprite2D
var owns_cursor := false

func _ready() -> void:
	var legacy_revolver = get_node_or_null("Revolver")
	if legacy_revolver:
		legacy_revolver.queue_free()

	if stats == null:
		printerr("Weapon Error: No WeaponStats resource assigned!")
		return
		
	current_ammo = get_magazine_size()
	
	if sprite:
		if stats.weapon_texture:
			sprite.texture = stats.weapon_texture
		if stats.rarity >= WeaponStats.Rarity.RARE and wielder and wielder.is_in_group("Player"):
			var sparks := CPUParticles2D.new()
			sparks.amount = 2 * stats.rarity
			sparks.lifetime = 0.55
			sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
			sparks.emission_sphere_radius = 6
			sparks.gravity = Vector2(0,-28)
			sparks.color = stats.rarity_color.lightened(0.3)
			sparks.scale_amount_min = 0.6
			sparks.scale_amount_max = 1.2
			sparks.z_index = -1
			sprite.add_child(sparks)
		
	if muzzle:
		muzzle.position = stats.muzzle_position
	
	if fire_timer:
		fire_timer.one_shot = true
		if not fire_timer.timeout.is_connected(_on_fire_timer_timeout):
			fire_timer.timeout.connect(_on_fire_timer_timeout)
		update_fire_rate()
		
	if reload_timer:
		reload_timer.one_shot = true
		if not reload_timer.timeout.is_connected(_on_reload_complete):
			reload_timer.timeout.connect(_on_reload_complete)
		update_reload_speed()

	if reload_texture and aim_at_cursor:
		var cursor_layer := CanvasLayer.new()
		cursor_layer.layer = 12
		add_child(cursor_layer)
		reload_crosshair = Sprite2D.new()
		reload_crosshair.texture = preload("res://PerryParry/assets/Extra/Crosshair.png")
		reload_crosshair.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		reload_crosshair.hide()
		cursor_layer.add_child(reload_crosshair)
		reload_sprite = Sprite2D.new()
		reload_sprite.texture = reload_texture
		reload_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		reload_sprite.visible = false
		reload_crosshair.add_child(reload_sprite)
		get_window().focus_exited.connect(_hide_reload_cursor)
		get_window().mouse_exited.connect(_hide_reload_cursor)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_hide_reload_cursor()

func _hide_reload_cursor() -> void:
	if is_instance_valid(reload_crosshair):
		reload_crosshair.hide()
		reload_sprite.hide()
	if owns_cursor:
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		owns_cursor = false

func _update_reload_cursor(delta: float, cursor: Vector2) -> void:
	var viewport := get_viewport()
	if not viewport.get_visible_rect().has_point(cursor) or (not get_window().has_focus() and DisplayServer.get_name() != "headless"):
		_hide_reload_cursor()
		return
	# Draw both layers in the same frame; a hardware cursor can lead a rendered ring.
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		owns_cursor = true
	reload_crosshair.position = cursor
	reload_crosshair.scale = Vector2.ONE / viewport.get_screen_transform().get_scale()
	reload_crosshair.show()
	reload_sprite.scale = Vector2.ONE * reload_icon_scale
	reload_sprite.rotation += 10.0 * delta
	reload_sprite.visible = true

func cursor_target() -> Vector2:
	if is_instance_valid(wielder) and wielder.has_method("aim_point"):
		return wielder.aim_point()
	return get_global_mouse_position()

func _process(delta: float) -> void:
	if not aim_at_cursor:
		return
	var target := cursor_target()
	if reload_sprite:
		var pad: bool = is_instance_valid(wielder) and wielder.has_method("aim_point") and not wielder.stick_aim.is_zero_approx()
		if is_reloading or pad:
			_update_reload_cursor(delta, get_canvas_transform() * target)
			reload_sprite.visible = is_reloading and reload_crosshair.visible
		elif reload_crosshair.visible:
			_hide_reload_cursor()
	aim_at_point(target)

func muzzle_offset(direction: Vector2) -> Vector2:
	var offset := stats.muzzle_position
	if direction.x < 0.0:
		offset.y = -offset.y
	return offset

func _face(direction: Vector2) -> void:
	aim_direction = direction
	global_rotation = direction.angle()
	if sprite:
		sprite.flip_v = direction.x < 0.0
	if muzzle:
		muzzle.position = muzzle_offset(direction)

func aim_at_point(target: Vector2) -> void:
	var delta_pos := target - global_position
	if delta_pos.is_zero_approx() or not stats:
		return
	var direction := delta_pos.normalized()
	# Compensate for the off-center barrel without feeding last frame's marker back into aim.
	if muzzle:
		var offset := muzzle_offset(direction) * global_scale
		if delta_pos.length_squared() > offset.length_squared():
			var corrected := direction.rotated(-asin(offset.y / delta_pos.length()))
			if (corrected.x < 0.0) == (direction.x < 0.0):
				direction = corrected
	_face(direction)

func can_fire() -> bool:
	return can_shoot and not is_reloading and current_ammo > 0 and stats != null and stats.projectile_scene != null

func update_fire_rate() -> void:
	if fire_timer:
		fire_timer.wait_time = 1.0 / max(0.001, get_fire_rate())

func update_reload_speed() -> void:
	if reload_timer:
		reload_timer.wait_time = max(0.01, get_reload_time())

func refresh_stats() -> void:
	update_fire_rate()
	if not is_reloading:
		update_reload_speed()
	current_ammo = clampi(current_ammo, 0, get_magazine_size())
	emit_signal("ammo_changed", current_ammo, get_magazine_size())

func fire_weapon(direction: Vector2 = Vector2.RIGHT, shooter = null) -> void:
	if not can_fire():
		return
		
	if aim_at_cursor and (direction == Vector2.RIGHT or direction.length_squared() == 0):
		direction = aim_direction
		
	var base_dir = direction.normalized()
	_face(base_dir)
	var spread_rad = deg_to_rad(stats.spread_angle)
	var owner_stats = wielder.get("combat_stats") if is_instance_valid(wielder) else null
	var final_round: bool = current_ammo == 1 and owner_stats != null and owner_stats.has_overclocked_chamber
	
	for i in range(stats.number_of_projectiles):
		var projectile = stats.projectile_scene.instantiate()
		if not projectile: continue
		
		if muzzle:
			projectile.global_position = muzzle.global_position
			projectile.rotation = muzzle.global_rotation
		else:
			projectile.global_position = global_position
			projectile.rotation = rotation
			
		var final_dir = base_dir
		
		if stats.fire_pattern == WeaponStats.FirePattern.SHOTGUN and stats.number_of_projectiles > 1:
			var step = spread_rad / (stats.number_of_projectiles - 1)
			var start_angle = -spread_rad / 2.0
			var current_angle = start_angle + (step * i)
			final_dir = base_dir.rotated(current_angle)
			
		if "damage" in projectile:
			projectile.damage = roundi(get_damage(final_round, projectile))
		if "speed" in projectile:
			projectile.speed = get_projectile_speed()
		if "piercing_remaining" in projectile:
			projectile.piercing_remaining = get_piercing()
		if "max_range" in projectile:
			projectile.max_range = stats.max_range
		if "ricochet_remaining" in projectile:
			projectile.ricochet_remaining = stats.ricochet_count + (CombatStats.roll_count(owner_stats.ricochet_bonus) if owner_stats else 0)
		if "shrapnel_count" in projectile and owner_stats:
			projectile.shrapnel_count = owner_stats.get_shrapnel_count()
			projectile.shrapnel_fraction = owner_stats.get_shrapnel_fraction()
		if "direction" in projectile:
			projectile.direction = final_dir
			projectile.rotation = final_dir.angle()
		if projectile is Projectile:
			projectile.hit_effect = stats.hit_effect
		if "shooter" in projectile:
			projectile.shooter = shooter if is_instance_valid(shooter) else wielder
			
		var scene_root = get_tree().get_current_scene()
		if scene_root:
			scene_root.add_child(projectile)
		else:
			get_parent().add_child(projectile)
			
	current_ammo -= 1
	if final_round:
		reload_reduction_pending = owner_stats.chamber_reduction / 100.0
	can_shoot = false
	emit_signal("ammo_changed", current_ammo, get_magazine_size())

	if stats and stats.fire_sound and MusicManager.can_play():
		var audio := AudioStreamPlayer2D.new()
		audio.stream = stats.fire_sound
		audio.volume_db = stats.fire_sound_volume_db
		audio.global_position = global_position
		get_tree().current_scene.add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)

	if fire_timer:
		update_fire_rate()
		fire_timer.start()
	
	if current_ammo <= 0:
		reload()

func reload() -> void:
	if stats == null or is_reloading or current_ammo >= get_magazine_size():
		return
		
	is_reloading = true
	emit_signal("reload_started")
	
	if reload_sprite:
		_update_reload_cursor(0.0, get_canvas_transform() * cursor_target())
		
	if reload_timer:
		reload_timer.start(maxf(0.01, get_reload_time() * (1.0 - reload_reduction_pending)))
		reload_reduction_pending = 0.0

func restore_ammo(amount: int) -> void:
	if amount <= 0 or stats == null:
		return
	current_ammo = mini(get_magazine_size(), current_ammo + amount)
	if is_reloading and current_ammo > 0:
		is_reloading = false
		if reload_timer:
			reload_timer.stop()
		_hide_reload_cursor()
		reload_finished.emit()
	ammo_changed.emit(current_ammo, get_magazine_size())

func _on_reload_complete() -> void:
	current_ammo = get_magazine_size()
	is_reloading = false
	_hide_reload_cursor()
	emit_signal("ammo_changed", current_ammo, get_magazine_size())
	emit_signal("reload_finished")

func _on_fire_timer_timeout() -> void:
	can_shoot = true
	

func get_ammo() -> Dictionary:
	return {"current": current_ammo, "max": get_magazine_size()}

func get_fire_rate() -> float:
	var rate = stats.fire_rate
	if wielder:
		var wielder_stats = wielder.get("combat_stats")
		if wielder_stats:
			rate = (rate + wielder_stats.bonus_attack_speed) * wielder_stats.fire_rate_multiplier
			if wielder_stats.surge_fire_bonus > 0.0 and wielder.surge_timer > 0.0:
				rate *= 1.0 + wielder_stats.surge_fire_bonus
			if wielder_stats.is_berserking(wielder.health, wielder.max_health):
				rate *= 1.0 + wielder_stats.berserk_rate / 100.0
		elif wielder.has_method("get_action_speed_multiplier"):
			rate *= wielder.get_action_speed_multiplier()
	return rate

func get_damage(final_round: bool = false, shot: Node = null) -> float:
	var dmg = stats.damage
	if wielder:
		var wielder_stats = wielder.get("combat_stats")
		if wielder_stats:
			dmg = (dmg + wielder_stats.bonus_damage) * wielder_stats.damage_multiplier
		else:
			var enemy_damage_multiplier = wielder.get("damage_multiplier")
			if enemy_damage_multiplier != null:
				dmg *= enemy_damage_multiplier
	var crit_chance := stats.critical_chance
	if wielder and wielder.has_method("get_crit_overload_bonus"):
		crit_chance += wielder.get_crit_overload_bonus()
	if randf() < clamp(crit_chance, 0.0, 1.0):
		if shot and "critical" in shot:
			shot.critical = true
		dmg *= stats.critical_damage + (1.0 if final_round else 0.0)
	return dmg

func get_projectile_speed() -> float:
	var speed = stats.projectile_speed
	if wielder:
		var wielder_stats = wielder.get("combat_stats")
		if wielder_stats:
			speed = (speed + wielder_stats.projectile_speed_bonus) * wielder_stats.projectile_speed_multiplier
	return speed

func get_magazine_size() -> int:
	var mag = stats.magazine_size
	if wielder:
		var wielder_stats = wielder.get("combat_stats")
		if wielder_stats:
			mag = maxi(ceili((mag + wielder_stats.magazine_size_bonus) * wielder_stats.magazine_size_multiplier), stats.magazine_size + wielder_stats.fire_rate_ranks)
	return maxi(1, mag)

func get_reload_time() -> float:
	var reload = stats.reload_time
	if wielder:
		var wielder_stats = wielder.get("combat_stats")
		if wielder_stats:
			# We subtract bonuses (flat reduction) and divide by the multiplier (2.0 mult = half the time)
			reload = max(0.01, (reload - wielder_stats.reload_speed_bonus) / wielder_stats.reload_speed_multiplier)
			if wielder_stats.is_berserking(wielder.health, wielder.max_health):
				reload /= 1.5
	return reload

func get_piercing() -> int:
	var pierce = stats.piercing
	if wielder:
		var wielder_stats = wielder.get("combat_stats")
		if wielder_stats:
			pierce = CombatStats.roll_count((pierce + wielder_stats.piercing_bonus) * wielder_stats.piercing_multiplier)
	return pierce
