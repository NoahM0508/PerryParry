extends Node2D
## Draw in whole pixels above the character, independently of sprite flipping.
var urgent := false

func show_progress(fraction: float) -> void:
	var next := fraction >= 0.7
	if urgent != next:
		urgent = next
		queue_redraw()
	show()

func _draw() -> void:
	var ink := Color("201425")
	var fill := Color("fff291") if not urgent else Color("ff7043")
	draw_rect(Rect2(-3, -8, 6, 10), ink)
	draw_rect(Rect2(-3, 2, 6, 6), ink)
	draw_rect(Rect2(-2, -7, 4, 6), fill)
	draw_rect(Rect2(-1, -1, 2, 2), fill)
	draw_rect(Rect2(-2, 3, 4, 4), fill)
	draw_rect(Rect2(-1, -7, 2, 2), Color.WHITE)
