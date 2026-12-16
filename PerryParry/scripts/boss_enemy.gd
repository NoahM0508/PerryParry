extends "res://PerryParry/scripts/base_enemy.gd"
class_name BossEnemy

@export_category("Boss Settings")
enum Kind { OOZE, MAGE, DEMON }
@export var kind: Kind = Kind.OOZE
var trial := false
var frost_point := Vector2.ZERO
var casting_ice := false
const ICE := preload("res://PerryParry/assets/EnemySprite/1 Mage/Attack1_IceBlock.png")
const FIRE := preload("res://PerryParry/assets/EnemySprite/1 Mage/Attack2_3_FireBall.png")
const VENOM := preload("res://PerryParry/assets/EnemySprite/3 Ooze/Attack3_orb_of_venom.png")
@export var boss_base_hp: int = 15000

@export_category("Boss Attacks")
@export var boulder_scene: PackedScene
@export var throw_interval: float = 2.0

var throw_elapsed: float = 0.0

func combat_name() -> String:
	return Kind.keys()[kind].capitalize() + (" guardian" if trial else "")

func apply_ai_scaling() -> void:
	# Each encounter has its own health budget, independent of route or kill count.
	current_health = max_health

func _ready() -> void:
	var depth := UpgradeManager.depth
	var factor: float = [1.0, 1.6, 38.0 / 15.0][kind]
	if overtime_spawn:
		factor *= 0.20
	elif trial:
		factor = (0.14 if depth == 2 else 0.18) if kind == Kind.OOZE else 3.5 / 15.0
		throw_interval *= 1.85 if depth == 2 else 1.65
	if "Iron Horde" in UpgradeManager.rules.mods: factor *= 1.15
	if not trial:
		UpgradeManager.rules.boss_start = UpgradeManager.records.current.get("received",0)
	max_health = roundi(boss_base_hp * factor)
	move_speed = [132,150,178][kind]
	var actor := $AnimatedSprite2D
	actor.sprite_frames = preload("res://PerryParry/scripts/descent_frames.gd").boss(kind)
	actor.scale = Vector2.ONE * (0.78 if trial else (1.45 if kind == Kind.DEMON else 1.15))
	actor.offset = [Vector2(-19,-26),Vector2(-6,-1),Vector2(-14,-23)][kind]
	actor.play("Idle")
	var body_size: Vector2 = [Vector2(34,32),Vector2(28,44),Vector2(32,42)][kind]
	var shape := RectangleShape2D.new()
	shape.size = body_size * actor.scale
	$CollisionShape2D.shape = shape
	warning_offset = Vector2(0,-shape.size.y * 0.5 - 16)
	health_bar.visible = trial
	health_bar.position.y = shape.size.y * 0.5 + 10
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

func title() -> String:
	return ["OOZE","MAGE","DEMON"][kind]

func phase_title() -> String:
	return [["VENOM","CHARGE","VORTEX"],["FROST","WILDFIRE","TEMPEST"],["HELLFIRE","RAMPAGE","INFERNO"]][kind][phase]

func _next_is_charge() -> bool:
	if kind == Kind.MAGE:
		return false
	return (phase == Phase.CHARGE and volley % 2 == 0) or (kind == Kind.DEMON and phase == Phase.STORM and volley % 3 == 2)

func _ice_turn() -> bool:
	return kind == Kind.MAGE and volley % 2 == 0

# Use shared movement to regain sight, but never flee and heal in the final phase.
func is_low_health() -> bool:
	return false

func process_attack(_delta: float) -> void:
	velocity = Vector2.ZERO
	if not charging and not can_see_player():
		change_state(State.CHASE)

var stun_protection := 0.0

func _physics_process(delta: float) -> void:
	stun_protection = maxf(0, stun_protection - delta)
	super(delta)

func freeze() -> void:
	if stun_protection <= 0:
		super()

func apply_stun(duration: float) -> void:
	if stun_protection > 0:
		return
	stun_protection = duration + 2.0
	super(duration)
	casting_ice = false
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
		casting_ice = false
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
		interval = throw_interval * (0.85 if trial else 0.765)
	if kind == Kind.DEMON:
		interval *= 0.92
	if "Rapid Assault" in UpgradeManager.rules.mods: interval *= 0.85
	if trial and phase != Phase.BARRAGE:
		interval += 0.55
	if _ice_turn():
		interval = maxf(interval,1.4)
	if wave_left <= 0:
		throw_elapsed = minf(throw_elapsed + delta, interval)
	if not player_exists() or not can_see_player():
		wave_left = 0
		casting_ice = false
		cancel_warning()
		queue_redraw()
		return
	if wave_left > 0:
		wave_delay -= delta
		if wave_delay <= 0:
			_wave()
		return
	warning_duration = 0.8 if _ice_turn() else (0.62 if _next_is_charge() else 0.32)
	if throw_elapsed < interval - warning_duration:
		return
	if not attack_warning.visible:
		casting_ice = _ice_turn()
		frost_point = player_ref.global_position
		animated_sprite.play("Cast%d" % (volley % 4 + 1))
		aim = global_position.direction_to(player_ref.global_position)
		queue_redraw()
	if casting_ice:
		queue_redraw()
	if warning_complete(delta) and throw_elapsed >= interval:
		cancel_warning()
		queue_redraw()
		throw_elapsed = 0.0
		if kind == Kind.MAGE:
			_cast_spell()
		elif kind == Kind.DEMON and not _next_is_charge():
			_hellfire()
		elif kind == Kind.DEMON:
			charging = true
			repelled = false
			travel_left = 780.0
		else:
			_ooze_attack()
		volley += 1

func _ooze_attack() -> void:
	match phase:
		Phase.BARRAGE:
			if volley % 3 == 0:
				_launch(aim, true)
			elif volley % 3 == 1:
				wave_left = 7
				_wave()
			else:
				_fan(aim, 2 if trial else 3, true)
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
			wave_left = 5 if trial else 10
			_wave()

func _cast_spell() -> void:
	if casting_ice:
		casting_ice = false
		var ice := Sprite2D.new()
		ice.texture = ICE
		ice.hframes = 6
		ice.frame = 5
		ice.scale = Vector2.ONE * 1.7
		ice.top_level = true
		ice.position = frost_point - Vector2(8,14)*1.7
		ice.texture_filter = TEXTURE_FILTER_NEAREST
		add_child(ice)
		var fade := ice.create_tween()
		fade.tween_property(ice,"modulate:a",0.0,0.38)
		fade.tween_callback(ice.queue_free)
		if player_ref.global_position.distance_to(frost_point) <= 34.0:
			player_ref.take_damage(_attack_damage(14 if trial and not overtime_spawn else 20), combat_name() + " / ice")
		if phase != Phase.BARRAGE:
			_fan(aim,1,true)
	else:
		_fan(aim,2 if trial else 3,true)
		if phase == Phase.STORM:
			for i in range(8):
				_launch(aim.rotated(TAU * (i+0.5)/8),false,true)

func _hellfire() -> void:
	if phase == Phase.BARRAGE and volley % 2 == 0:
		_fan(aim,4,true)
		return
	var spokes := 16 if phase == Phase.STORM else 12
	for i in range(spokes):
		_launch(aim.rotated(TAU*i/spokes),i==0,phase == Phase.STORM)
	if phase == Phase.STORM:
		storm_angle = aim.angle() + PI/spokes
		storm_step = 0.32
		wave_left = 5
		wave_delay = 0.24

func _draw() -> void:
	if casting_ice and attack_warning.visible:
		var point := to_local(frost_point)
		draw_circle(point,34,Color("65c6ff54"))
		draw_arc(point,34,0,TAU,28,Color("a5f4ff"),2)
		draw_arc(point,34 * minf(_warning_elapsed/warning_duration,1.0),0,TAU,28,Color.WHITE,1)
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
	rock.source_label = combat_name() + (" / storm" if storm else " / volley")
	rock.core = core
	rock.storm = storm
	var icon := rock.get_node("Sprite2D") as Sprite2D
	icon.texture = VENOM if kind == Kind.OOZE else FIRE
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.scale = Vector2.ONE * (27.0 / icon.texture.get_width())
	if core:
		rock.modulate = Color.WHITE
		rock.damage = 18 if trial and not overtime_spawn else 25
	else:
		rock.scale *= 0.46
		rock.damage = 10 if trial and not overtime_spawn else 12 + 2 * kind
		rock.speed = 210 if storm else 270
		rock.modulate = Color("ff7e99") if storm else Color("d0bbff")
	rock.damage = _attack_damage(rock.damage)
	preload("res://PerryParry/scripts/combat_effects.gd").spawn_projectile(rock, parent, global_position)

func _attack_damage(raw: int) -> int:
	var scale_damage := 0.75 if overtime_spawn else 1.0
	if "Deadly Arsenal" in UpgradeManager.rules.mods: scale_damage *= 1.25
	return roundi(raw * scale_damage)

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
		player_ref.take_damage(_attack_damage(25), combat_name() + " / charge")
	else:
		apply_stun(0.45)

func update_animation() -> void:
	if current_state == State.DEAD or freeze_timer > 0:
		return
	if player_exists():
		animated_sprite.flip_h = player_ref.global_position.x > global_position.x
	if attack_warning.visible or (animated_sprite.animation == &"Hurt" and animated_sprite.is_playing()):
		return
	animated_sprite.play("Run" if charging or velocity.length_squared() > 1 else "Idle")

func play_hurt_animation() -> void:
	if not attack_warning.visible and not charging:
		animated_sprite.play("Hurt")

func die() -> void:
	if current_state == State.DEAD:
		return
	casting_ice = false
	queue_redraw()
	remove_from_group("Boss")
	for rock in get_tree().get_nodes_in_group("Projectiles"):
		if rock.get("shooter") == self:
			rock.finish()
	super()
