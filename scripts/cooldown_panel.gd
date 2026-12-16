extends PanelContainer

@onready var dash = $HBoxContainer/Dash
@onready var parry = $HBoxContainer/Parry
@onready var ability = $HBoxContainer/ClassAbility

var perry: CharacterBody2D
var effects: Label
var effect_row: HBoxContainer
var badge: TextureRect
var shown_ranks := {}
var synergies := PackedStringArray()
var synergy_index := 0
var cycle_time := 0.0

func initialize(player):
	perry = player
	if effects == null:
		effects = Label.new()
		effect_row = HBoxContainer.new()
		badge = TextureRect.new()
		# One row for synergies and one for live combat status.
		effects.custom_minimum_size = Vector2(196, 36)
		effects.clip_text = true
		effects.max_lines_visible = 2
		effects.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		effects.add_theme_constant_override("line_spacing", 0)
		effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
		effects.add_theme_font_size_override("font_size", 15)
		effects.add_theme_color_override("font_color", Color("93fff2"))
		effects.add_theme_constant_override("outline_size", 3)
		effect_row.add_child(badge)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size.x = 24
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		effect_row.add_child(effects)
		effect_row.hide()
		$HBoxContainer.add_child(effect_row)
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	$HBoxContainer.alignment = BoxContainer.ALIGNMENT_BEGIN
	$HBoxContainer.add_theme_constant_override("separation", 6)
	dash.set_icon(preload("res://PerryParry/assets/Icons/Speed.png"))
	parry.set_icon(preload("res://PerryParry/assets/Icons/ParryIcon.png"))
	ability.set_icon(UpgradeManager.ABILITY_ICONS[UpgradeManager.build_index])
	ability.tooltip_text = UpgradeManager.ABILITY_NAMES[UpgradeManager.build_index]

func _process(delta: float) -> void:
	if is_instance_valid(perry):
		var stats: CombatStats = perry.combat_stats
		if shown_ranks != stats.ranks:
			shown_ranks = stats.ranks.duplicate()
			synergies.clear()
			synergy_index = 0
			cycle_time = 0.0
			for key in CombatStats.SYNERGIES:
				if stats.active(key):
					synergies.append(key)
		var title := ""
		if synergies.size() > 1:
			cycle_time += delta
			if cycle_time >= 3.0:
				cycle_time -= 3.0
				synergy_index = (synergy_index + 1) % synergies.size()
			title = "%d/%d " % [synergy_index + 1, synergies.size()]
		if not synergies.is_empty():
			title += synergies[synergy_index]
			var pair: Array = CombatStats.SYNERGIES[synergies[synergy_index]]
			if badge.get_meta("key","") != pair[0]:
				var card = UpgradeManager.get_upgrade_by_id(pair[0])
				badge.texture = card.icon if card else null
				badge.set_meta("key",pair[0])
		var status := "Shield +%d" % perry.temp_shield if perry.temp_shield > 0 else ""
		if perry.riposte_ready:
			status += "  Riposte ready"
		effects.text = (title + "\n" + status.strip_edges()).strip_edges()
		badge.visible = not synergies.is_empty()
		effect_row.visible = not effects.text.is_empty()
		dash.refresh(perry.dash_cooldown_timer, perry.dash_cooldown * (1.0 - stats.dash_cut / 100.0), perry.is_dashing)
		parry.refresh(perry.parry_cooldown_timer, perry.get_guard_recovery(), perry.is_parrying)
		match UpgradeManager.build_index:
			UpgradeManager.Build.PERRY:
				ability.refresh(perry.echo_timer, perry.ECHO_COOLDOWN, perry.echo_timer <= 0)
			UpgradeManager.Build.GUARDIAN:
				var capacity: int = perry.combat_stats.shield_capacity
				ability.refresh(capacity - perry.shield, capacity, perry.shield > 0)
				ability.timer_label.text = str(perry.shield)
			UpgradeManager.Build.RUNNER:
				var duration: float = perry.combat_stats.surge_duration
				ability.refresh(duration - perry.surge_timer, duration, perry.surge_timer > 0)
				ability.timer_label.text = "%.1f" % perry.surge_timer if perry.surge_timer > 0 else ""
