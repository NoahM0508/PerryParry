extends CanvasLayer

signal upgrade_selected(card_data: UpgradeCardData)
signal upgrade_finished(skipped: bool)

enum State { CLOSED, OPENING, CHOOSING, CLOSING }
const UpgradeSkin := preload("res://PerryParry/scripts/upgrade_skin.gd")
const CARD_SCENE := preload("res://PerryParry/scenes/upgrade_card.tscn")

@onready var card_container = $ColorRect/CenterContainer/VBoxContainer/CardContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var confirm_button: Button = $ColorRect/CenterContainer/VBoxContainer/Actions/Confirm
@onready var reroll_button: Button = $ColorRect/CenterContainer/VBoxContainer/Actions/Reroll
@onready var skip_button: Button = $ColorRect/CenterContainer/VBoxContainer/Actions/Skip
@onready var subtitle: Label = $ColorRect/CenterContainer/VBoxContainer/Subtitle

var state: State = State.CLOSED
var player_upgrades: PlayerUpgrades
var selected_card_data: UpgradeCardData = null
var offered_cards: Array[UpgradeCardData] = []
var shown_ids := {}
var pool_type: String = "player"
var _previous_pause: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("UpgradeScreen")
	for button in [confirm_button, reroll_button, skip_button]:
		UpgradeSkin.action(button, button == confirm_button)
	confirm_button.pressed.connect(confirm_upgrade)
	reroll_button.pressed.connect(reroll_cards)
	skip_button.pressed.connect(skip_upgrade)
	hide()

func open_upgrade_screen(upgrades: PlayerUpgrades, requested_pool: String = "player") -> void:
	if state != State.CLOSED:
		return
	player_upgrades = upgrades
	pool_type = requested_pool
	shown_ids.clear()
	_previous_pause = get_tree().paused
	get_tree().paused = true
	state = State.OPENING
	show()
	_display_cards(UpgradeManager.generate_cards(upgrades, pool_type))
	if animation_player.has_animation("Open"):
		animation_player.play("Open")
		await animation_player.animation_finished
	else:
		await get_tree().process_frame
	state = State.CHOOSING
	_update_controls()
	_focus_first_card()

func _display_cards(cards: Array[UpgradeCardData]) -> void:
	selected_card_data = null
	offered_cards = cards
	for child in card_container.get_children():
		card_container.remove_child(child)
		child.queue_free()
	for card_data in cards:
		shown_ids[card_data.upgrade.id] = true
		var card = CARD_SCENE.instantiate()
		card_container.add_child(card)
		card.setup(card_data)
		card.selected.connect(select_card)
		card.confirmed.connect(_confirm_card)
	subtitle.text = "NO UPGRADES AVAILABLE" if cards.is_empty() else ("PARRY UPGRADES" if pool_type == "parry" else "PLAYER UPGRADES")
	_update_controls()

func _confirm_card(card_data: UpgradeCardData) -> void:
	if selected_card_data == card_data:
		confirm_upgrade()

func select_card(card_data: UpgradeCardData) -> void:
	if state != State.CHOOSING or card_data not in offered_cards:
		return
	selected_card_data = card_data
	_update_controls()

func _update_controls() -> void:
	var choosing := state == State.CHOOSING
	confirm_button.disabled = not choosing or selected_card_data == null
	reroll_button.disabled = not choosing or offered_cards.is_empty() or (not player_upgrades.debug_unlimited and UpgradeManager.rerolls_remaining <= 0)
	reroll_button.text = "Reroll" if player_upgrades.debug_unlimited else "Reroll (%d)" % UpgradeManager.rerolls_remaining
	skip_button.disabled = not choosing
	skip_button.text = "Skip (+%d HP)" % UpgradeManager.skip_heal_amount
	for card in card_container.get_children():
		card.click_button.disabled = not choosing
		card.set_selection(card.card_data == selected_card_data, selected_card_data != null)

func confirm_upgrade() -> void:
	if state != State.CHOOSING or selected_card_data == null:
		return
	if not UpgradeManager.apply_card(selected_card_data, player_upgrades):
		_display_cards(UpgradeManager.generate_cards(player_upgrades, pool_type))
		_focus_first_card()
		return
	_finish(false)

func reroll_cards() -> void:
	if state != State.CHOOSING or offered_cards.is_empty():
		return
	var cards := UpgradeManager.reroll_cards(player_upgrades, pool_type, offered_cards, shown_ids)
	if cards.is_empty():
		return
	_display_cards(cards)
	_focus_first_card()

func skip_upgrade() -> void:
	if state == State.CHOOSING:
		_finish(true)

func _finish(skipped: bool) -> void:
	# Lock all actions before yielding so rapid inputs cannot grant two rewards.
	state = State.CLOSING
	_update_controls()
	if animation_player.has_animation("Close"):
		animation_player.play("Close")
		await animation_player.animation_finished
	else:
		await get_tree().process_frame
	hide()
	state = State.CLOSED
	get_tree().paused = _previous_pause
	if not skipped:
		upgrade_selected.emit(selected_card_data)
	upgrade_finished.emit(skipped)

func _focus_first_card() -> void:
	if card_container.get_child_count() > 0:
		card_container.get_child(0).click_button.grab_focus()
	else:
		skip_button.grab_focus()

func _input(event: InputEvent) -> void:
	if state == State.CLOSED:
		return
	if state != State.CHOOSING or event.is_action_pressed("pause") or event.is_echo():
		get_viewport().set_input_as_handled()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_move_horizontal(focus, 1 if event.is_action_pressed("ui_right") else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		if focus == reroll_button:
			reroll_cards()
			get_viewport().set_input_as_handled()
			return
		if focus == skip_button:
			skip_upgrade()
			get_viewport().set_input_as_handled()
			return
		for card in card_container.get_children():
			if focus == card.click_button and card.card_data != selected_card_data:
				select_card(card.card_data)
				get_viewport().set_input_as_handled()
				return
		confirm_upgrade()
		get_viewport().set_input_as_handled()

func _move_horizontal(focus: Control, step: int) -> void:
	var actions := [reroll_button, confirm_button, skip_button]
	if focus in actions:
		var index := actions.find(focus)
		for i in actions.size():
			index = wrapi(index + step, 0, actions.size())
			if not actions[index].disabled:
				actions[index].grab_focus()
				return
		return
	for card in card_container.get_children():
		if focus == card.click_button:
			var index := wrapi(card.get_index() + step, 0, offered_cards.size())
			select_card(offered_cards[index])
			card_container.get_child(index).click_button.grab_focus()
			return
	_focus_first_card()

func _exit_tree() -> void:
	if state != State.CLOSED:
		get_tree().paused = _previous_pause
