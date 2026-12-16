extends Control

const FRAME := Color("100f1d")
const TRACK := Color("383747")
const COLORS := [
	Color("62edb1"), Color("89ec97"), Color("b2e779"), Color("e4df67"),
	Color("ffcf60"), Color("ffaf56"), Color("ff9459"), Color("ff7756"),
	Color("ff6158"), Color("ff4c69")
]

var tier := 1
var progress := 0

func _ready() -> void:
	$Title.label_settings = null
	$Title.add_theme_font_size_override("font_size",17)
	$Title.add_theme_constant_override("outline_size",4)
	UpgradeManager.difficulty_changed.connect(_update_tier)
	_update_tier(UpgradeManager.difficulty_tier(), UpgradeManager.tier_progress())

func _update_tier(level: int, points: int) -> void:
	tier = level
	progress = points
	$Title.text = "TIER %02d / %d    %s" % [tier, UpgradeManager.MAX_DIFFICULTY,"MAX" if tier == UpgradeManager.MAX_DIFFICULTY else ("CAP" if tier % 5 == 0 else "%d%%" % progress)]
	$Title.add_theme_color_override("font_color", _color(tier - 1))
	queue_redraw()

func _color(index: int) -> Color:
	var pos := float(index * (COLORS.size() - 1)) / (UpgradeManager.MAX_DIFFICULTY - 1)
	return COLORS[floori(pos)].lerp(COLORS[ceili(pos)], pos - floorf(pos))

func _draw() -> void:
	var count := UpgradeManager.MAX_DIFFICULTY
	var step := floorf((size.x - 6) / count)
	var left := floorf((size.x - step * count) * 0.5)
	draw_rect(Rect2(left - 3, 23, step * count + 6, 14), FRAME)
	for i in range(count):
		var segment := Rect2(left + step * i + 1, 26, step - 2, 8)
		draw_rect(segment, TRACK)
		if i < tier:
			draw_rect(segment, _color(i))
		elif i == tier and progress > 0:
			segment.size.x = roundf(segment.size.x * progress / 100.0)
			draw_rect(segment, _color(i))
