extends Control

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const COIN := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/coin.png")
const STAR := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/star.png")
const CHECK := preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/check.png")
const SKULL := preload("res://PerryParry/assets/tiles/Dungeon/free D.png")
var border := Style.box(Style.PANEL, Color("ffffffed"))
const BOUNDS := Vector2(120,104)
var mini := false

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group("MazeMaps")

func _draw() -> void:
	var run := UpgradeManager.dungeon
	if not run.has("explored") or run.explored.is_empty():
		return
	var unit := minf((size.x - 28) / BOUNDS.x, (size.y - 28) / BOUNDS.y)
	var origin := (size - BOUNDS * unit) * 0.5
	draw_style_box(border, Rect2(Vector2.ZERO, size))
	for cell: Vector2i in run.explored:
		var here := origin + Vector2(cell)*unit
		draw_rect(Rect2(here.floor(), Vector2.ONE * ceilf(unit + 0.5)), Color("928cad"))
	for cell: Vector2i in run.landmarks:
		var marker: int = run.landmarks[cell]
		var here := origin + Vector2(cell)*unit
		var tint := Color("ff8074") if marker == 0 else Color("ffda76")
		if marker == -1:
			tint = Color("83edaa") if run.broken.has(cell) else Color("e3a06f")
		elif run.seals.has(marker) or (marker == 0 and run.seals.size() == 2):
			tint = Color("83edaa")
		if mini or marker == -1:
			draw_rect(Rect2(here - Vector2(3,3),Vector2(6,6)), tint)
		else:
			var box := Rect2(here.floor()-Vector2(10,10),Vector2(20,20))
			draw_rect(box, Color("1c162e"))
			if marker == 0:
				draw_texture_rect_region(SKULL,box.grow(6),Rect2(288,224,32,32), tint)
			else:
				draw_texture_rect(CHECK if run.seals.has(marker) else STAR,box,false)
			var title := "Boss" if marker == 0 else "Arena"
			var pos := Vector2(clampf(here.x - 28,10,size.x - 66),here.y - 14)
			draw_string_outline(Style.FONT, pos, title, HORIZONTAL_ALIGNMENT_CENTER,56,16,4,Color("161022"))
			draw_string(Style.FONT, pos, title, HORIZONTAL_ALIGNMENT_CENTER, 56, 16, tint)
	for cell: Vector2i in run.get("places", {}):
		var kind: String = run.places[cell]
		var here := (origin + Vector2(cell)*unit).floor()
		var done: bool = run.elite_dead.has(cell) or run.blessings.has(kind) or (kind == "merchant" and run.sold.size() == preload("res://PerryParry/scripts/dungeon_site.gd").COST.size())
		var tint: Color = {"merchant":Color("ffdb70"), "ember":Color("ff985b"), "stone":Color("81e9fc")}.get(kind, Color("ff7192"))
		if done:
			tint = Color("ada6bf")
		if mini:
			draw_rect(Rect2(here-Vector2(3,3),Vector2(6,6)), tint)
			continue
		var box := Rect2(here - Vector2(9,9),Vector2(18,18))
		draw_rect(box, Color("1c162e"))
		if done:
			draw_texture_rect(CHECK,box,false,tint)
		elif kind in ["warden","tempest"]:
			draw_texture_rect_region(SKULL,box.grow(6),Rect2(288,224,32,32),tint)
		else:
			draw_texture_rect(COIN if kind == "merchant" else STAR,box,false,tint)
		var pos := Vector2(clampf(here.x - 36,5,size.x - 77),here.y - 13)
		draw_string_outline(Style.FONT,pos,kind.capitalize(),HORIZONTAL_ALIGNMENT_CENTER,72,14,4,Color("161022"))
		draw_string(Style.FONT,pos,kind.capitalize(),HORIZONTAL_ALIGNMENT_CENTER,72,14,tint)
	var cursor := (origin + Vector2(run.location)*unit).floor()
	draw_rect(Rect2(cursor-Vector2(5,5), Vector2(10,10)), Color("121120"))
	draw_rect(Rect2(cursor-Vector2(3,3), Vector2(6,6)), Color("6ef8ff"))
