extends RefCounted

enum Kind { SLIME, SKIRMISHER, SENTRY, IMP, BRUTE }
const FROG := preload("res://PerryParry/assets/Extra/Frog_Sheet.png")
const BEAVER := preload("res://PerryParry/assets/Extra/Beaver_Sheet.png")
static var animations := {}

static func select(index: int, depth := 1) -> Kind:
	if depth == 3:
		return Kind.BRUTE if posmod(index,3) == 1 else Kind.IMP
	if depth == 2 and posmod(index,3) == 0:
		return Kind.IMP
	return [Kind.SLIME, Kind.SKIRMISHER, Kind.SLIME, Kind.SENTRY][posmod(index, 4)]

static func heavy(kind: Kind) -> bool:
	return kind == Kind.SENTRY or kind == Kind.BRUTE

static func configure(foe, kind: Kind) -> void:
	if kind == Kind.SLIME:
		return
	if kind in [Kind.IMP, Kind.BRUTE]:
		var large := kind == Kind.BRUTE
		foe.max_health = 105 if large else 48
		foe.move_speed = 88 if large else 176
		foe.attack_range = 310 if large else 205
		foe.minimum_range = 125 if large else 74
		foe.attack_cooldown = 1.65 if large else 0.9
		foe.warning_duration = 0.52 if large else 0.34
		var actor: AnimatedSprite2D = foe.get_node("AnimatedSprite2D")
		actor.autoplay = ""
		actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		actor.sprite_frames = preload("res://PerryParry/scripts/descent_frames.gd").demon(large)
		actor.scale = Vector2.ONE * (1.55 if large else 1.0)
		actor.position = Vector2(0,-1)
		actor.play("Idle")
		return
	var fast := kind == Kind.SKIRMISHER
	foe.max_health = 34 if fast else 78
	foe.move_speed = 162 if fast else 82
	foe.attack_range = 195 if fast else 380
	foe.minimum_range = 70 if fast else 140
	foe.attack_cooldown = 0.95 if fast else 1.75
	foe.warning_duration = 0.32 if fast else 0.56
	var sprite: AnimatedSprite2D = foe.get_node("AnimatedSprite2D")
	sprite.autoplay = ""
	if not animations.has(kind):
		var frames := SpriteFrames.new()
		frames.remove_animation("default")
		_add(frames, fast, "Idle", 0, 3, 4)
		_add(frames, fast, "Walk", 1, 5 if fast else 7, 10)
		_add(frames, fast, "Hurt", 6 if fast else 4, 3, 12)
		_add(frames, fast, "Death", 7 if fast else 5, 5, 12)
		animations[kind] = frames
	sprite.sprite_frames = animations[kind]
	sprite.scale = Vector2.ONE * (0.92 if fast else 0.83)
	sprite.play("Idle")

static func _add(frames: SpriteFrames, fast: bool, anim: StringName, row: int, count: int, fps: int) -> void:
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, anim in [&"Idle", &"Walk"])
	for column in range(count):
		var frame := AtlasTexture.new()
		frame.atlas = FROG if fast else BEAVER
		frame.region = Rect2(column * 128 + 10, row * 64 + 38, 44, 26)
		frames.add_frame(anim, frame)
