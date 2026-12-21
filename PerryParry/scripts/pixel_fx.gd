extends RefCounted

const ROOT := "res://PerryParry/assets/brackeys_vfx_bundle/predrawn/"
const HIT := preload(ROOT + "impact_white_6x4.png")
const BREAK := preload(ROOT + "big_hit_6x5.png")
const SPARK := preload(ROOT + "star_explosion_6x5.png")
const FIRE := preload(ROOT + "fire_ring_6x5.png")
const SHOCK := preload(ROOT + "electric_ring_6x5.png")

# A dense volley can produce hundreds of impacts at once. Draw the individual
# frames together, without creating a Sprite2D and Tween per impact.
class ImpactLayer extends Node2D:
	var impacts: Array[Dictionary] = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = 8

	func add(at: Vector2, sheet: Texture2D, diameter: float, tint: Color, duration: float, spark: bool) -> void:
		var columns := 7 if spark else 6
		var cell := sheet.get_size() / Vector2(columns, 6 if spark else 5)
		var size := Vector2.ONE * diameter
		size.y *= cell.y / cell.x
		impacts.append({"rect":Rect2(at - size * 0.5, size), "sheet":sheet, "tint":tint,
			"columns":columns, "cell":cell, "last":29 if spark else 14, "progress":0.0, "duration":duration})
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		for i in range(impacts.size()-1, -1, -1):
			var impact := impacts[i]
			impact.progress += delta / impact.duration
			if impact.progress >= 1.0:
				impacts.remove_at(i)
		set_process(not impacts.is_empty())
		queue_redraw()

	func _draw() -> void:
		for impact in impacts:
			var frame := 1 + int(impact.progress * (impact.last - 1))
			var offset := Vector2(frame % impact.columns, floorf(float(frame) / impact.columns))
			draw_texture_rect_region(impact.sheet, impact.rect, Rect2(offset * impact.cell, impact.cell), impact.tint)

static func burst(source: Node2D, at: Vector2, sheet: Texture2D, diameter: float, tint := Color.WHITE, duration := 0.24) -> void:
	if not source.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var scene := source.get_tree().current_scene
	if not scene or not source.get_viewport_rect().grow(100).has_point(source.get_canvas_transform() * at):
		return
	var reduced: bool = source.get_node("/root/SettingsManager").values.ReducedImpacts == 1
	if reduced and (sheet == HIT or sheet == SPARK):
		return
	if not reduced and diameter >= 30:
		var lighting := source.get_tree().get_first_node_in_group("DungeonLighting")
		if lighting:
			var light_color := Color("ff7329") if sheet == FIRE else (Color("52efff") if sheet == SHOCK else tint)
			lighting.flash_at(at, diameter, light_color, duration)
	if sheet == HIT or sheet == SPARK:
		var layer := scene.get_node_or_null("ImpactLayer") as ImpactLayer
		if not layer:
			layer = ImpactLayer.new()
			layer.name = "ImpactLayer"
			scene.add_child(layer)
		layer.add(layer.to_local(at), sheet, diameter, tint, duration, sheet == SPARK)
		return
	var fx := Sprite2D.new()
	fx.texture = sheet
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The filenames on these two sheets use last frame indices, not counts.
	fx.hframes = 6
	fx.vframes = 5
	fx.scale = Vector2.ONE * diameter * fx.hframes / sheet.get_width()
	fx.modulate = tint
	fx.z_index = -1 if sheet == FIRE or sheet == SHOCK else 8
	fx.position = scene.to_local(at) if scene is Node2D else at
	scene.add_child(fx)
	var frames := fx.create_tween()
	var last := fx.hframes * fx.vframes - 1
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
