extends PanelContainer

@onready var dash = $HBoxContainer/Dash
@onready var parry = $HBoxContainer/Parry
@onready var ability = $HBoxContainer/ClassAbility

var perry: CharacterBody2D

func initialize(player):
	perry = player
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	$HBoxContainer.alignment = BoxContainer.ALIGNMENT_BEGIN
	$HBoxContainer.add_theme_constant_override("separation", 6)
	dash.set_icon(preload("res://PerryParry/assets/Icons/Speed.png"))
	parry.set_icon(preload("res://PerryParry/assets/Icons/ParryIcon.png"))
	ability.set_icon(UpgradeManager.ABILITY_ICONS[UpgradeManager.build_index])
	ability.tooltip_text = UpgradeManager.ABILITY_NAMES[UpgradeManager.build_index]

func _process(_delta: float) -> void:
	if is_instance_valid(perry):
		dash.refresh(perry.dash_cooldown_timer, perry.dash_cooldown, perry.is_dashing)
		parry.refresh(perry.parry_cooldown_timer, perry.parry_whiff_cooldown, perry.is_parrying)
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
