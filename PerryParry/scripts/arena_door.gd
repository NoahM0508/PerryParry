extends Area2D
class_name ArenaDoor

signal door_entered(door: ArenaDoor)

@export var door_id: int = 1
@export var is_boss_door: bool = false
@export var is_exit_door: bool = false
@export var target_scene: PackedScene
@export_file("*.tscn") var target_scene_path: String = ""
@export var is_unlocked: bool = false

@onready var label: Label = get_node_or_null("Label")
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("Doors")
	if is_exit_door and not label:
		label = Label.new()
		label.position = Vector2(-48,0)
		label.size.x = 96
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_constant_override("outline_size", 3)
		add_child(label)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if is_exit_door:
		body_exited.connect(_on_body_exited)
		SettingsManager.bindings_changed.connect(update_door_visuals)
		# The exit can enter the tree before the player's onready controls.
		_connect_touch_prompt.call_deferred()
	update_door_visuals()

func _connect_touch_prompt() -> void:
	var player = get_tree().get_first_node_in_group("Player")
	if player and player.touch:
		player.touch.mode_changed.connect(update_door_visuals)
		update_door_visuals()

var transitioning := false
var descent_gate := false
var awaiting_interact := false
var overtime_ready := false

func update_door_visuals() -> void:
	if not label:
		return
	var seals := UpgradeManager.cleared_arena_rooms_count
	if descent_gate:
		label.position = Vector2(-84,0)
		label.size.x = 168
		label.text = ("DESCEND   /   " + UpgradeManager.DEPTH_NAMES[UpgradeManager.depth]) if is_unlocked else "LOCKED"
		label.modulate = Color("ffcb70") if is_unlocked else Color("ff9887")
	elif is_boss_door:
		is_unlocked = seals >= 2
		label.text = "BOSS  |  OPEN" if is_unlocked else "BOSS  |  %d/2 SEALS" % seals
		if sprite:
			sprite.modulate = Color.GOLD if is_unlocked else Color.INDIAN_RED
	elif is_exit_door:
		label.text = "RETURN" if is_unlocked else "LOCKED"
		label.modulate = Color("98ffce") if is_unlocked else Color("ff9887")
	else:
		var cleared: bool = UpgradeManager.dungeon.get("seals", {}).has(door_id)
		label.text = "ARENA  |  CLEARED" if cleared else "ARENA  |  ENTER"
		if sprite:
			sprite.modulate = Color.GRAY if cleared else Color.AQUAMARINE
	if sprite and not is_exit_door and not descent_gate and sprite.region_enabled:
		var gates := preload("res://PerryParry/scripts/dungeon_pack.gd").sheet("animations")
		if gates:
			var open: bool = is_unlocked if is_boss_door else not UpgradeManager.dungeon.get("seals", {}).has(door_id)
			sprite.texture = gates
			sprite.region_rect = Rect2(256 if open else 0,320 if UpgradeManager.depth == 3 else 0,64,64)
	if awaiting_interact or overtime_ready:
		var keys := InputMap.action_get_events("E")
		var key := keys[0].as_text().replace(" - Physical","").replace(" (Physical)","") if not keys.is_empty() else "Interact"
		var player = get_tree().get_first_node_in_group("Player")
		if player and player.touch and player.touch.active: key = "USE"
		label.text = "[%s]  %s" % [key, "START OVERTIME" if overtime_ready else label.text]
		label.modulate = Color("ffda76")
		label.position.x = -110
		label.size.x = 220

func unlock() -> void:
	is_unlocked = true
	for body in get_overlapping_bodies():
		if body.is_in_group("Player"):
			awaiting_interact = true
	update_door_visuals()
	if descent_gate:
		queue_redraw()
		set_process(true)

func _process(_delta: float) -> void:
	if not descent_gate or not is_unlocked:
		set_process(false)
		return
	queue_redraw()

func _draw() -> void:
	if not descent_gate or not is_unlocked:
		return
	var screen := get_global_transform_with_canvas()
	var center := get_viewport_rect().get_center()
	var target := screen.origin
	var limit := get_viewport_rect().size * Vector2(0.39,0.25)
	var delta := target - center
	var ratio := maxf(absf(delta.x)/limit.x,absf(delta.y)/limit.y)
	var tip := screen.affine_inverse() * (center + delta/maxf(1.0,ratio))
	var direction := (tip.direction_to(Vector2.ZERO) if ratio > 1.0 else Vector2.DOWN)
	if ratio <= 1.0:
		tip.y -= 8
	var back := tip - direction*12
	var side := direction.orthogonal()*7
	draw_colored_polygon(PackedVector2Array([tip,back+side,back-side]),Color("ffe170"))

func _on_body_exited(body: Node) -> void:
	if awaiting_interact and body.is_in_group("Player"):
		awaiting_interact = false
		update_door_visuals()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("E"): return
	if interact(get_tree().get_first_node_in_group("Player")):
		get_viewport().set_input_as_handled()

func can_interact(player) -> bool:
	if not (awaiting_interact or overtime_ready) or not _can_leave(player): return false
	if overtime_ready: return player.global_position.distance_to(global_position) <= 64
	return overlaps_body(player)

func interact(player) -> bool:
	if not can_interact(player): return false
	if overtime_ready:
		overtime_ready = false
		label.visible = false
		player.hud.begin_overtime()
	else:
		awaiting_interact = false
		_on_body_entered(player)
	return true

func _can_leave(player) -> bool:
	return is_instance_valid(player) and player.health > 0 and not player.upgrade_in_progress and not get_tree().paused

func _on_body_entered(body: Node) -> void:
	if transitioning or awaiting_interact or not body.is_in_group("Player") or not _can_leave(body):
		return
	var manager = UpgradeManager
	if is_exit_door:
		if not is_unlocked:
			return
		if descent_gate or not manager.dungeon.is_empty():
			target_scene_path = "res://PerryParry/scenes/generated_dungeon.tscn"
	elif is_boss_door:
		if manager.cleared_arena_rooms_count < 2:
			var hud = get_tree().get_first_node_in_group("HUD")
			if hud:
				hud.show_banner_message("Both arena seals required", Color.INDIAN_RED, 2.0)
			return
	elif manager.dungeon.get("seals", {}).has(door_id):
		return
	transitioning = true
	change_to_target_scene.call_deferred()

func change_to_target_scene() -> void:
	var player = get_tree().get_first_node_in_group("Player")
	if not _can_leave(player):
		transitioning = false
		if is_exit_door and is_instance_valid(player) and overlaps_body(player):
			awaiting_interact = true
			update_door_visuals()
		return
	door_entered.emit(self)
	var manager = UpgradeManager
	if not descent_gate:
		manager.save_current_scene_state(get_tree().current_scene)
	manager.save_player_state(player)
	manager.is_returning_to_maze = is_exit_door
	manager.target_door_id = 0 if is_exit_door else door_id
	if not is_exit_door:
		manager.return_door_id = door_id
		# Perry adds 32px on return. Leave the trigger clear in either direction.
		manager.return_spawn_position = global_position + Vector2.DOWN * 32
	var err := get_tree().change_scene_to_packed(target_scene) if target_scene else get_tree().change_scene_to_file(target_scene_path)
	if err != OK:
		transitioning = false
		push_error("Could not enter " + target_scene_path)
	elif descent_gate:
		manager.descend()
