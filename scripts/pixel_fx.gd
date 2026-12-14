extends RefCounted

const ROOT := "res://PerryParry/assets/brackeys_vfx_bundle/predrawn/"
const HIT := preload(ROOT + "impact_white_6x4.png")
const BREAK := preload(ROOT + "big_hit_6x5.png")
const SPARK := preload(ROOT + "star_explosion_6x5.png")
const FIRE := preload(ROOT + "fire_ring_6x5.png")
const SHOCK := preload(ROOT + "electric_ring_6x5.png")

static func burst(source: Node2D, at: Vector2, sheet: Texture2D, diameter: float, tint := Color.WHITE, duration := 0.24) -> void:
	if not source.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var scene := source.get_tree().current_scene
	if not scene or not source.get_viewport_rect().grow(100).has_point(source.get_canvas_transform() * at):
		return
	if diameter >= 30:
		var lighting := source.get_tree().get_first_node_in_group("DungeonLighting")
		if lighting:
			var light_color := Color("ff7329") if sheet == FIRE else (Color("52efff") if sheet == SHOCK else tint)
			lighting.flash_at(at, diameter, light_color, duration)
	var fx := Sprite2D.new()
	fx.texture = sheet
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The filenames on these two sheets use last frame indices, not counts.
	fx.hframes = 7 if sheet == SPARK else 6
	fx.vframes = 6 if sheet == SPARK else 5
	fx.scale = Vector2.ONE * diameter * fx.hframes / sheet.get_width()
	fx.modulate = tint
	fx.z_index = -1 if sheet == FIRE or sheet == SHOCK else 8
	fx.position = scene.to_local(at) if scene is Node2D else at
	scene.add_child(fx)
	var frames := fx.create_tween()
	# Skip empty frames at the beginning and end of the impact animations.
	var last := fx.hframes * fx.vframes - 1
	if sheet == SPARK or sheet == HIT:
		fx.frame = 1
		last = 29 if sheet == SPARK else 14
	frames.tween_method(func(index: int): fx.frame = index, fx.frame, last, duration)
	frames.tween_callback(fx.queue_free)

static func shadow(body: Node2D, base: Vector2, width: int) -> void:
	var shade := Node2D.new()
	body.add_child(shade)
	shade.show_behind_parent = true
	shade.position = base
	shade.draw.connect(func():
		shade.draw_rect(Rect2(-width,-1,width*2,3),Color("20152d8a"))
		shade.draw_rect(Rect2(2-width,-2,width*2-4,1),Color("20152d8a"))
		shade.draw_rect(Rect2(2-width,2,width*2-4,1),Color("20152d8a")))
