extends Control

const UpgradeSkin = preload("res://PerryParry/scripts/upgrade_skin.gd")
signal confirmed(card_data: UpgradeCardData)
signal selected(card_data: UpgradeCardData)

var card_data: UpgradeCardData

@export var hover_scale := 1.035

@onready var title_label = $CardButton/CardPanel/MarginContainer/VBoxContainer/Title
@onready var desc_label = $CardButton/CardPanel/MarginContainer/VBoxContainer/Description
@onready var bonus_label = $CardButton/CardPanel/MarginContainer/VBoxContainer/BonusLabel
@onready var level_label = $CardButton/CardPanel/MarginContainer/VBoxContainer/LevelLabel
@onready var rarity_label = $CardButton/CardPanel/MarginContainer/VBoxContainer/RarityLabel
@onready var icon_rect = $CardButton/CardPanel/MarginContainer/VBoxContainer/Icon

@onready var card_panel = $CardButton/CardPanel
@onready var click_button = $CardButton
@onready var animation: AnimationPlayer = $CardButton/AnimationPlayer

var hover_tween : Tween
var is_selected: bool = false

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

	click_button.mouse_entered.connect(_on_mouse_entered)
	click_button.mouse_exited.connect(_on_mouse_exited)
	click_button.pressed.connect(_on_pressed)
	click_button.gui_input.connect(_on_card_input)
	click_button.focus_entered.connect(card_panel.queue_redraw)
	click_button.focus_exited.connect(card_panel.queue_redraw)
	for state in ["normal", "pressed", "hover", "disabled", "focus", "hover_pressed"]:
		click_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	UpgradeSkin.panel(card_panel)
	card_panel.draw.connect(_draw_trim)
	
	scale = Vector2.ONE

func setup(card: UpgradeCardData) -> void:
	card_data = card

	title_label.text = card.upgrade.title
	desc_label.text = card.upgrade.description
	icon_rect.texture = card.upgrade.icon
	level_label.text = "Lv %d → Lv %d" % [
		card.current_level,
		card.next_level
	]
	if not card.upgrade.repeatable:
		level_label.text = "Once per run"
	bonus_label.text = "+" + String.num(snappedf(card.bonus_amount, 0.01))
	if not card.upgrade.bonus_suffix.is_empty():
		bonus_label.text = String.num(card.bonus_amount, 2).trim_suffix(".0") + card.upgrade.bonus_suffix
	elif not card.upgrade.repeatable:
		bonus_label.text = "Unlock"
	elif card.upgrade.id == "fire_rate":
		bonus_label.text = "+%d%%" % roundi(100 * card.bonus_amount)
	elif card.upgrade.id in ["resonance", "tailwind"]:
		bonus_label.text += "%"
	elif card.upgrade.id == "golden_eye":
		bonus_label.text += " deg"
	elif card.upgrade.id in ["window_extension", "long_stride"]:
		bonus_label.text += " s"
	
	update_rarity()

func set_selection(chosen: bool, has_selection: bool) -> void:
	is_selected = chosen
	modulate = Color.WHITE if chosen or not has_selection else Color(0.78, 0.78, 0.78)
	card_panel.queue_redraw()

func _on_card_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		if is_selected and not click_button.disabled:
			confirmed.emit(card_data)

func _draw_trim() -> void:
	if not card_data:
		return
	var color := get_rarity_color(card_data.rarity)
	var bounds := Rect2(Vector2.ZERO, card_panel.size)
	var edge := Color("ffdc86") if is_selected else color
	card_panel.draw_rect(bounds.grow(-2), edge, false, 3.0)
	if is_selected or click_button.has_focus():
		card_panel.draw_rect(bounds.grow(-7), edge if is_selected else Color("ada9cd"), false, 1.0)
	card_panel.draw_rect(Rect2(22, 41, bounds.size.x-44, 2), color.darkened(0.4))
	for corner in [Vector2(10,10), Vector2(bounds.size.x-14,10), Vector2(10,bounds.size.y-14), bounds.size-Vector2(14,14)]:
		card_panel.draw_rect(Rect2(corner,Vector2(4,4)), edge)
	

func update_rarity():

	var color = get_rarity_color(card_data.rarity)

	card_panel.queue_redraw()

	rarity_label.text = get_rarity_name(card_data.rarity)

	rarity_label.modulate = color

func get_rarity_name(rarity: UpgradeData.Rarity) -> String:
	match rarity:
		UpgradeData.Rarity.COMMON:
			return "COMMON"
		UpgradeData.Rarity.UNCOMMON:
			return "UNCOMMON"
		UpgradeData.Rarity.RARE:
			return "RARE"
		UpgradeData.Rarity.EPIC:
			return "EPIC"
		UpgradeData.Rarity.LEGENDARY:
			return "LEGENDARY"
		UpgradeData.Rarity.MYTHIC:
			return "MYTHIC"

	return "UNKNOWN"

func get_rarity_color(rarity: UpgradeData.Rarity) -> Color:

	match rarity:

		UpgradeData.Rarity.COMMON:
			return Color("ddd9e5")

		UpgradeData.Rarity.UNCOMMON:
			return Color("81eaab")

		UpgradeData.Rarity.RARE:
			return Color("72caff")

		UpgradeData.Rarity.EPIC:
			return Color("cb9dff")

		UpgradeData.Rarity.LEGENDARY:
			return Color("ffff00ff")

		UpgradeData.Rarity.MYTHIC:
			return Color("ff8780")

	return Color.WHITE

func _on_mouse_entered():
	card_panel.pivot_offset = card_panel.size * 0.5

	if hover_tween:
		hover_tween.kill()

	hover_tween = create_tween()

	hover_tween.set_trans(Tween.TRANS_BACK)
	hover_tween.set_ease(Tween.EASE_OUT)

	hover_tween.tween_property(
		card_panel,
		"scale",
		Vector2.ONE * hover_scale,
		0.12
	)

	hover_tween.parallel().tween_property(
		card_panel,
		"position:y",
		-6,
		0.12
	)

func _on_mouse_exited():

	if hover_tween:
		hover_tween.kill()

	hover_tween = create_tween()

	hover_tween.set_trans(Tween.TRANS_BACK)
	hover_tween.set_ease(Tween.EASE_OUT)

	hover_tween.tween_property(
		card_panel,
		"scale",
		Vector2.ONE,
		0.12
	)

	hover_tween.parallel().tween_property(
		card_panel,
		"position:y",
		0,
		0.12
	)
func _on_pressed():
	selected.emit(card_data)
