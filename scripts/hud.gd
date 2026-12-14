extends CanvasLayer

@onready var health_panel = %HealthPanel
@onready var xp_panel = %XPPanel
@onready var inventory_panel = %WeaponInventoryPanel
@onready var ammo_panel = %AmmoPanel
@onready var cooldown_panel = %CooldownPanel

@onready var wave_label: Label = %WaveLabel
@onready var boss_box: VBoxContainer = %BossBox
@onready var boss_name_label: Label = %BossNameLabel
@onready var boss_progress_bar: ProgressBar = %BossProgressBar
@onready var survival_label: Label = %SurvivalLabel
@onready var banner_label: Label = %BannerLabel

var banner_timer: float = 0.0
var in_arena_room: bool = false
var in_boss_room: bool = false
var boss_defeated: bool = false
var is_overtime: bool = false
var survival_elapsed: float = 0.0
var arena_cleared_recorded: bool = false

var boss_ref: Node = null
@onready var balance := Label.new()

func _update_balance(amount: int) -> void:
	balance.text = str(amount)

func _ready() -> void:
	add_to_group("HUD")
	var wallet := HBoxContainer.new()
	wallet.name = "Coins"
	wallet.position = Vector2(18,152)
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Control.add_child(wallet)
	var coin := TextureRect.new()
	coin.texture = preload("res://PerryParry/assets/UI/TinyPixelUI_Free/PNG/1x/icons/coin.png")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(20,20)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_child(coin)
	balance.add_theme_font_size_override("font_size", 18)
	balance.add_theme_constant_override("outline_size", 4)
	balance.modulate = Color("ffdd86")
	wallet.add_child(balance)
	_update_balance(UpgradeManager.coins)
	UpgradeManager.coins_changed.connect(_update_balance)
	$Control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for label in [wave_label, survival_label, boss_name_label]:
		label.add_theme_color_override("font_outline_color", Color("171329"))
		label.add_theme_constant_override("outline_size", 4)
	var style = preload("res://PerryParry/scripts/upgrade_skin.gd")
	boss_progress_bar.add_theme_stylebox_override("fill", style.box(style.RED, Color.WHITE))
	boss_progress_bar.add_theme_stylebox_override("background", style.box(style.TRACK, Color.WHITE))
	var current_scene_name = get_tree().current_scene.name if get_tree().current_scene else ""
	var current_scene_path = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""

	in_boss_room = "boss" in current_scene_name.to_lower() or "boss" in current_scene_path.to_lower()
	in_arena_room = ("arena" in current_scene_name.to_lower() or "arena" in current_scene_path.to_lower()) and not in_boss_room

	if wave_label: wave_label.visible = in_arena_room
	if boss_box: boss_box.visible = in_boss_room

func initialize(player):
	health_panel.set_health(player.health, player.max_health)
	if not player.health_changed.is_connected(health_panel.set_health):
		player.health_changed.connect(health_panel.set_health)

	xp_panel.set_player(player)
	inventory_panel.set_inventory(player.weapon_inventory)
	inventory_panel.holder = player.weapon_holder
	cooldown_panel.initialize(player)

	ammo_panel.set_weapon(player.weapon_holder.get_weapon())
	if not player.weapon_holder.weapon_changed.is_connected(ammo_panel.set_weapon):
		player.weapon_holder.weapon_changed.connect(ammo_panel.set_weapon)

func show_banner_message(text_msg: String, color: Color = Color.RED, duration: float = 3.0) -> void:
	if banner_label:
		if not in_arena_room and not in_boss_room:
			banner_label.set_anchor_and_offset(SIDE_TOP, 0.0, 52)
			banner_label.set_anchor_and_offset(SIDE_BOTTOM, 0.0, 86)
		banner_label.text = text_msg
		banner_label.add_theme_color_override("font_color", color)
		banner_label.visible = true
		banner_timer = duration

func _process(delta: float) -> void:
	if banner_timer > 0.0:
		banner_timer -= delta
		if banner_timer <= 0.0 and banner_label:
			banner_label.visible = false

	# --- ARENA ROOM WAVE TRACKING ---
	if in_arena_room and wave_label:
		var director = get_tree().get_first_node_in_group("RunDirector")
		var wave_str: String = ""
		var remaining_count: int = 0

		if director:
			var cur_w: int = (director.get("current_wave_index") + 1) if director.get("current_wave_index") != null else 1
			var total_w: int = director.get("wave_enemy_counts").size() if director.get("wave_enemy_counts") != null else 1
			wave_str = "WAVE %d/%d - " % [cur_w, total_w]

			var active_list = director.get("active_wave_enemies")
			if director.finale:
				wave_str = "GUARDIANS   /   "
			if active_list is Array:
				for e in active_list:
					if is_instance_valid(e) and not e.is_queued_for_deletion():
						if e.get("current_state") != null and e.get("current_state") == e.State.DEAD:
							continue
						remaining_count += 1
		else:
			var enemies = get_tree().get_nodes_in_group("Enemies")
			remaining_count = enemies.size()

		wave_label.text = wave_str + "ENEMIES: " + str(remaining_count)

	# --- BOSS ROOM & BOSS HP TRACKING ---
	if in_boss_room:
		if boss_ref == null or not is_instance_valid(boss_ref):
			var bosses = get_tree().get_nodes_in_group("Boss")
			if bosses.size() > 0:
				boss_ref = bosses[0]

		if boss_ref and is_instance_valid(boss_ref) and boss_progress_bar and not boss_defeated:
			if boss_ref is BossEnemy:
				var phase_name: String = boss_ref.phase_title()
				boss_name_label.text = boss_ref.title() + "   /   " + ("STAGGERED" if boss_ref.stun_timer > 0 else phase_name)
			var max_hp = boss_ref.get("max_health")
			var cur_hp = boss_ref.get("current_health")
			if max_hp != null and cur_hp != null and max_hp > 0:
				boss_progress_bar.value = clamp((float(cur_hp) / float(max_hp)) * 100.0, 0.0, 100.0)

	# --- OVERTIME SURVIVAL TIMER ---
	if is_overtime:
		survival_elapsed += delta
		if UpgradeManager != null:
			UpgradeManager.update_survival_time(survival_elapsed)

		if survival_label:
			var mins: int = int(survival_elapsed / 60.0)
			var secs: float = fmod(survival_elapsed, 60.0)
			survival_label.text = "SURVIVAL TIME: %02d:%04.1f" % [mins, secs]

func on_boss_defeated(final_clear: bool) -> void:
	if boss_defeated:
		return
	boss_defeated = true
	if boss_progress_bar:
		boss_progress_bar.value = 0.0
	if boss_box:
		boss_box.visible = false
	if not final_clear:
		show_banner_message("GATE OPEN   /   Return to the entrance", Color("ffda76"), 4.0)
		return
	show_banner_message("YOU WON!", Color.GREEN, 2.5)

	await get_tree().create_timer(2.5, false).timeout
	show_banner_message("SURVIVE!", Color.RED, 3.0)

	is_overtime = true
	if survival_label:
		survival_label.visible = true

	var director = get_tree().get_first_node_in_group("RunDirector")
	if director and director.has_method("start_overtime"):
		director.start_overtime()
