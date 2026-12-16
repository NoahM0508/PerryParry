extends ColorRect

const ATLAS := preload("res://PerryParry/assets/tiles/Dungeon/free D.png")
const DOOR := preload("res://PerryParry/assets/tiles/Dungeon/Door.png")
const FLAME := preload("res://PerryParry/assets/brackeys_vfx_bundle/predrawn/fire_point_6x5.png")
const BRICK := Rect2(32,32,32,26)

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	resized.connect(_layout)
	for i in [-1,1]:
		var fire := Sprite2D.new()
		fire.texture = FLAME
		fire.hframes = 6
		fire.vframes = 5
		fire.scale = Vector2.ONE * 86.0 / (FLAME.get_width() / 6.0)
		add_child(fire)
		var loop := fire.create_tween().set_loops()
		loop.tween_method(func(n: int): fire.frame = n, 0, 29, 1.2 + i * 0.06)
	_layout()

func _layout() -> void:
	for i in range(2):
		get_child(i).position = (size / 2).floor() + Vector2((2*i-1)*334,-58)
	queue_redraw()

func _draw() -> void:
	var mid := (size / 2).floor()
	var base := mid.y + 126
	# Tile the masonry and flagstones past the safe area on ultrawide displays.
	for col in range(-ceili(size.x / 128)-1, ceili(size.x / 128)+1):
		var x := mid.x + col*64
		for row in range(ceili(base / 52)):
			var light := clampf(0.22 + 0.17 * absf(col) / 6.0 - row*0.018,0.14,0.4)
			draw_texture_rect_region(ATLAS,Rect2(x,base-52*(row+1),64,52),BRICK,Color(light,light,light+0.06))
		for row in range(ceili((size.y-base)/64)):
			draw_texture_rect_region(ATLAS, Rect2(x,base+64*row,64,64), Rect2(32,64,32,32),Color("3e3a51"))
	for side: int in [-1,1]:
		var x := mid.x + 334*side
		draw_texture_rect(DOOR,Rect2(x-100,base-240,200,240), false, Color("b1a2bf"))
		draw_rect(Rect2(x-58,base-148,116,148), Color("171323"))
		draw_texture_rect_region(ATLAS,Rect2(x-24,mid.y-48,48,60),Rect2(328,262,16,20))
		draw_texture_rect_region(ATLAS,Rect2(x-40,mid.y-308,80,80),Rect2(320,224,32,32))
		draw_texture_rect_region(ATLAS,Rect2(x+side*140-48,base-78,96,96),Rect2(320,192,32,32))
		draw_texture_rect_region(ATLAS,Rect2(x+side*100-32,base-24,64,64),Rect2(256,224,32,32))
		draw_texture_rect_region(ATLAS,Rect2(x-44,base+52,88,88),Rect2(288,224,32,32),Color("b8b1cc"))
