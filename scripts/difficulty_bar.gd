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
	UpgradeManager.difficulty_changed.connect(_update_tier)
	_update_tier(UpgradeManager.get_current_ai_level(), UpgradeManager.tier_progress())

func _update_tier(level: int, kills: int) -> void:
	tier = level
	progress = kills
	$Title.text = "DIFFICULTY  %d / %d" % [tier, UpgradeManager.MAX_TIER]
	$Title.add_theme_color_override("font_color", COLORS[tier - 1])
	queue_redraw()

func _draw() -> void:
	# Full segments show the current tier. Each kill fills a sixth of the next.
	var count := UpgradeManager.MAX_TIER
	var step := floorf((size.x - 6) / count)
	var left := floorf((size.x - step * count) * 0.5)
	draw_rect(Rect2(left - 3, 23, step * count + 6, 14), FRAME)
	for i in range(count):
		var segment := Rect2(left + step * i + 1, 26, step - 2, 8)
		draw_rect(segment, TRACK)
		if i < tier:
			draw_rect(segment, COLORS[i])
		elif i == tier and progress > 0:
			segment.size.x = roundf(segment.size.x * progress / UpgradeManager.KILLS_PER_TIER)
			draw_rect(segment, COLORS[i])
