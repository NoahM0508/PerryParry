extends Node2D
## One clock and hit budget for the room. No per-tile physics bodies or timers.
enum Phase { REST, WARNING, ACTIVE, RECOVERY, DISARMED }
const DURATIONS := [0.0, 0.9, 0.46, 1.85, 0.0]
const Pack := preload("res://PerryParry/scripts/dungeon_pack.gd")
var phase := Phase.REST
var remaining := 0.0
var player
var room
var surge := false
var room_id: Vector2i
var disarmed: Dictionary
var depth: int
var hit := false
var frame := 0
var animations := Pack.sheet("animations")
var announced := false
var covered := false

func setup_surge(actor, cells: Array) -> void:
	player = actor
	surge = true
	covered = true
	announced = true
	depth = 3
	room = {"floors":[],"hazards":cells}
	texture_filter = TEXTURE_FILTER_NEAREST

func reveal_plate() -> void:
	covered = false
	queue_redraw()

func setup(actor, template: Resource, state: Dictionary, key: Vector2i, level: int) -> void:
	name = "TrapRoom"
	z_index = -1
	texture_filter = TEXTURE_FILTER_NEAREST
	player = actor
	room = template
	room_id = key
	disarmed = state
	depth = level
	if disarmed.has(key):
		_set_phase(Phase.DISARMED)

func _ready() -> void:
	set_physics_process(phase != Phase.DISARMED)

func _set_phase(next: Phase) -> void:
	phase = next
	remaining = DURATIONS[next]
	frame = 0
	hit = false
	set_physics_process(next != Phase.DISARMED)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if phase == Phase.DISARMED or player.health <= 0:
		return
	var local := to_local(player.global_position)
	var cell := Vector2i(((local + Vector2(16,16)) / 32.0).floor())
	var inside := surge
	for rect: Rect2i in room.floors:
		if rect.has_point(cell):
			inside = true
			break
	if not inside:
		if phase != Phase.REST:
			_set_phase(Phase.REST)
		return
	if not covered and cell == room.plate:
		disarmed[room_id] = true
		UpgradeManager.rules.traps += 1
		_set_phase(Phase.DISARMED)
		player.hud.show_banner_message("TRAPS DISARMED", Color("9dffcf"), 1.5)
		return
	if not announced:
		announced = true
		player.hud.show_banner_message(room.landmark, Color("ffe3a1"), 1.6)
	remaining -= delta
	if remaining <= 0.0:
		match phase:
			Phase.WARNING: _set_phase(Phase.ACTIVE)
			Phase.ACTIVE: _set_phase(Phase.RECOVERY)
			_: _set_phase(Phase.WARNING)
	if phase == Phase.WARNING or phase == Phase.ACTIVE:
		var next_frame := int((DURATIONS[phase] - remaining) * 10)
		if next_frame != frame:
			frame = next_frame
			queue_redraw()
	if phase != Phase.ACTIVE or hit or player.is_dashing or player.invincibility_timer > 0:
		return
	# Perry's origin is near his feet. Test a small footprint, including tile seams.
	var feet := Rect2(local - Vector2(6,5), Vector2(12,10))
	for tile: Vector2i in room.hazards:
		if feet.intersects(Rect2(Vector2(tile)*32 - Vector2(16,16), Vector2(32,32))):
			hit = true
			player.take_damage(6 + 2 * depth, "Fire vent" if depth == 3 else "Spikes")
			break

func _draw_plate(off: bool) -> void:
	var plate := Vector2(room.plate) * 32
	if animations:
		draw_texture_rect_region(animations, Rect2(plate - Vector2(16,16),Vector2(32,32)), Rect2(192 if off else 160,128,32,32))
	else:
		draw_rect(Rect2(plate-Vector2(9,9), Vector2(18,18)), Color("837a7a"))
		draw_rect(Rect2(plate-Vector2(6,6), Vector2(12,12)), Color("423848"), false, 2)

func _draw() -> void:
	var off := phase == Phase.DISARMED
	if not covered:
		_draw_plate(off)
	for cell: Vector2i in room.hazards:
		var center := Vector2(cell) * 32
		var bounds := Rect2(center - Vector2(14,14), Vector2(28,28))
		draw_rect(bounds, Color("2d1c2d99") if not off else Color("2d1c2d40"))
		if off:
			continue
		var active := phase == Phase.ACTIVE
		var warning := phase == Phase.WARNING
		if warning or active:
			draw_rect(bounds, Color("ce281f99") if active else Color("e639395c"))
		if animations:
			var source := Rect2(160,256,32,32)
			if depth == 3:
				source.position = Vector2(32*(5 + mini(frame,3)) if active else 128,96)
			elif active:
				source.position.x = 224
			elif warning and frame >= 5:
				source.position.x = 192
			draw_texture_rect_region(animations, Rect2(center - Vector2(16,16),Vector2(32,32)), source)
		elif active:
			draw_line(center - Vector2(8,8), center + Vector2(8,8), Color.WHITE, 3)
			draw_line(center - Vector2(-8,8), center + Vector2(-8,8), Color.WHITE, 3)
		if warning:
			if SettingsManager.values.ClearWarnings:
				draw_rect(bounds, Color.YELLOW, false, 2)
				draw_rect(Rect2(center - Vector2(5,11), Vector2(10,21)), Color.BLACK)
			draw_rect(Rect2(center + Vector2(-2,-9), Vector2(4,10)), Color.WHITE)
			draw_rect(Rect2(center + Vector2(-2,4), Vector2(4,4)), Color.WHITE)
