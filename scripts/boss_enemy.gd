extends "res://PerryParry/scripts/base_enemy.gd"
class_name BossEnemy

@export_category("Boss Settings")
@export var boss_scale: Vector2 = Vector2(2.5, 2.5)
@export var boss_base_hp: int = 5000

@export_category("Boss Attacks")
@export var boulder_scene: PackedScene
@export var throw_interval: float = 2.0

var throw_elapsed: float = 0.0

func _ready() -> void:
	max_health = boss_base_hp
	current_health = boss_base_hp
	scale = boss_scale
	
	super()
	add_to_group("Boss")

	# Fallback boulder scene if none assigned in Inspector
	if boulder_scene == null:
		boulder_scene = load("res://PerryParry/scenes/boulder.tscn")

enum Phase { BARRAGE, CHARGE, STORM }
var phase := Phase.BARRAGE
var volley := 0
var aim := Vector2.RIGHT
var charging := false
var repelled := false
var travel_left := 0.0
var wave_left := 0
var wave_delay := 0.0
var storm_angle := 0.0
var storm_step := 0.0

func _next_is_charge() -> bool:
	return phase == Phase.CHARGE and volley % 2 == 0

# Use shared movement to regain sight, but never flee and heal in the final phase.
func is_low_health() -> bool:
	return false

func process_attack(_delta: float) -> void:
	velocity = Vector2.ZERO
	if not charging and not can_see_player():
		change_state(State.CHASE)

func apply_stun(duration: float) -> void:
	super(duration)
	wave_left = 0
	charging = false
	throw_elapsed = 0.0
	queue_redraw()

func process_special_attacks(delta: float) -> void:
	if current_state == State.DEAD or stun_timer > 0:
		return
	var hp := float(current_health) / max_health
	var next := Phase.STORM if hp < 0.30 else (Phase.CHARGE if hp <= 0.65 else Phase.BARRAGE)
	if phase != next and not charging:
		phase = next
		cancel_warning()
		wave_left = 0
		throw_elapsed = 0
		volley = 0
		queue_redraw()
	if charging and player_exists():
		_charge(delta)
		return
	var interval := throw_interval
	if phase == Phase.CHARGE:
		interval = 1.45 if _next_is_charge() else 0.95
	elif phase == Phase.STORM:
		interval = throw_interval * 0.85
	if wave_left <= 0:
		throw_elapsed = minf(throw_elapsed + delta, interval)
	if not player_exists() or not can_see_player():
		wave_left = 0
		cancel_warning()
		queue_redraw()
		return
	if wave_left > 0:
		wave_delay -= delta
		if wave_delay <= 0:
			_wave()
		return
	warning_duration = 0.62 if _next_is_charge() else 0.32
	if throw_elapsed < interval - warning_duration:
		return
	if not attack_warning.visible:
		aim = global_position.direction_to(player_ref.global_position)
		queue_redraw()
	if warning_complete(delta) and throw_elapsed >= interval:
		cancel_warning()
		queue_redraw()
		throw_elapsed = 0.0
		match phase:
			Phase.BARRAGE:
				if volley % 3 == 0:
					_launch(aim, true)
				elif volley % 3 == 1:
					wave_left = 7
					_wave()
				else:
					_fan(aim, 3, true)
			Phase.CHARGE:
				if _next_is_charge():
					charging = true
					repelled = false
					travel_left = 720.0
				else:
					wave_left = 3
					_wave()
			Phase.STORM:
				storm_angle = aim.angle()
				storm_step = 0.24 if volley % 2 == 0 else -0.24
				wave_left = 10
				_wave()
		volley += 1

func _draw() -> void:
	if _next_is_charge() and attack_warning.visible:
		var end := to_local(global_position + aim * 720.0)
		draw_line(Vector2.ZERO, end, Color("fd684546"), 20)
		draw_line(Vector2.ZERO, end, Color("ffce85"), 1.5)

func _fan(center: Vector2, pairs: int, core: bool) -> void:
	for i in range(-pairs, pairs + 1):
		_launch(center.rotated(i * 0.21), core and i == 0)

func _wave() -> void:
	wave_left -= 1
	if phase == Phase.STORM:
		for i in range(4):
			_launch(Vector2.from_angle(storm_angle + i * PI / 2.0), false, true)
		storm_angle += storm_step
		if wave_left == 5:
			# Stagger the returning lanes instead of retracing the first half.
			storm_angle += signf(storm_step) * 0.12
			storm_step = -storm_step
		wave_delay = 0.13
	elif phase == Phase.CHARGE:
		_fan(aim, 1, wave_left == 0)
		aim = global_position.direction_to(player_ref.global_position)
		wave_delay = 0.28
	else:
		_launch(aim.rotated((wave_left - 3) * 0.17), wave_left == 5)
		wave_delay = 0.1

func _launch(direction: Vector2, core: bool, storm := false) -> void:
	var parent := get_tree().current_scene
	if not parent or not boulder_scene:
		return
	var rock = boulder_scene.instantiate()
	rock.direction = direction
	rock.shooter = self
	rock.core = core
	rock.storm = storm
	if core:
		rock.modulate = Color("ffdd78")
	else:
		rock.scale *= 0.46
		rock.damage = 12
		rock.speed = 210 if storm else 270
		rock.modulate = Color("ff7e99") if storm else Color("d0bbff")
	preload("res://PerryParry/scripts/combat_effects.gd").spawn_projectile(rock, parent, global_position)

func _charge(delta: float) -> void:
	if not repelled and player_ref.has_method("counter_charge") and player_ref.counter_charge(self):
		if current_state == State.DEAD:
			return
		# A shockwave proc must not cancel the knockback it just triggered.
		charging = true
		repelled = true
		aim = -aim
		travel_left = 1200.0
	var step := minf(travel_left, delta * (850 if repelled else 560))
	travel_left -= step
	var hit := move_and_collide(aim * step)
	if not hit and travel_left > 0:
		return
	charging = false
	if hit and repelled:
		apply_stun(2.5)
		apply_vulnerable(2.5)
	elif hit and hit.get_collider() == player_ref:
		player_ref.take_damage(25)
	else:
		apply_stun(0.45)

func update_animation() -> void:
	# Plain Sprite2D boss has no AnimatedSprite2D animations!
	pass

func play_hurt_animation() -> void:
	# Plain Sprite2D boss has no Hurt animation
	pass

func die() -> void:
	if current_state == State.DEAD:
		return

	for rock in get_tree().get_nodes_in_group("Projectiles"):
		if rock.get("shooter") == self:
			rock.finish()
	var hud = get_tree().get_first_node_in_group("HUD")
	if hud and hud.has_method("on_boss_defeated"):
		hud.on_boss_defeated()

	super()
