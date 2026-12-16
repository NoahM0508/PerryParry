extends HBoxContainer

const Style := preload("res://PerryParry/scripts/upgrade_skin.gd")
const Mastery := preload("res://PerryParry/scripts/mastery.gd")
const Records := preload("res://PerryParry/scripts/run_records.gd")
const GOLD := Color("ffda86")
const MINT := Color("8de6da")

var hero: String
var xp: int
var rank_value: int
var info: Label
var portrait: TextureRect
var caption: Label
var looks := {}
var starters := {}

func setup(index: int, details: Label) -> void:
	hero = UpgradeManager.BUILDS[index]
	xp = Mastery.points(UpgradeManager.records.profile.classes.get(hero, {}))
	rank_value = Mastery.rank(xp)
	info = details
	add_theme_constant_override("separation", 16)
	custom_minimum_size = Vector2(896, 228)
	var left := _column(260)
	_label(left, "RANK %d   /   %s" % [rank_value, hero.to_upper()], GOLD)
	var frame := preload("res://PerryParry/scripts/descent_frames.gd").hero(index).get_frame_texture("Idle",0)
	portrait = TextureRect.new()
	portrait.texture = frame
	portrait.texture_filter = TEXTURE_FILTER_NEAREST
	portrait.custom_minimum_size.y = 96
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(portrait)
	caption = _label(left, "", MINT)
	var meter := TextureProgressBar.new()
	Style.meter(meter, Style.BLUE, 236)
	meter.texture_filter = TEXTURE_FILTER_NEAREST
	left.add_child(meter)
	if rank_value == Mastery.THRESHOLDS.size():
		meter.value = 100
		_label(left, "%d XP   /   Mastered" % xp, GOLD)
	else:
		meter.max_value = Mastery.THRESHOLDS[rank_value]
		meter.value = xp
		_label(left, "%d / %d XP" % [xp, meter.max_value], Color.WHITE)

	var right := _column(604)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	right.add_child(row)
	var personal := _column(296, row)
	var shared := _column(296, row)
	_label(personal, "CLASS COLORS", GOLD)
	_label(shared, "ACHIEVEMENTS", GOLD)
	var grid_a := _grid(personal, 2)
	var grid_b := _grid(shared, 2)
	_add_look(grid_a, "default", "Original", "Default " + hero + " color")
	for level in Mastery.PALETTES[hero]:
		_add_look(grid_a, str(level), Mastery.reward(hero, level), "Reach %s rank %d   /   %d XP" % [hero, level, Mastery.THRESHOLDS[level-1]])
	for id in Mastery.ACHIEVEMENTS:
		var totals: Dictionary = UpgradeManager.records.profile.totals
		var goals := {"first_clear":["wins",1], "perfect_ten":["perfect",10], "full_chain":["best_combo",5], "overtime_minute":["best_overtime",60]}
		var goal: Array = goals[id]
		var progress := mini(int(totals.get(goal[0],0)), goal[1])
		_add_look(grid_b, id, Mastery.ACHIEVEMENTS[id][0], "%s    %d / %d    /    All classes" % [Records.MILESTONES[id],progress,goal[1]])
	_label(right, "STARTING EQUIPMENT", GOLD)
	var gear := _grid(right, 2)
	for alternate in [false, true]:
		var item: WeaponStats = Mastery.STARTERS[hero] if alternate else Mastery.DEFAULT_STARTER
		var b := _button(gear, item.weapon_name, item.weapon_texture, 298)
		starters[alternate] = b
		var available: bool = not alternate or rank_value >= 3
		if not available:
			b.text += "   /   Rank 3"
			_lock(b)
		var description := "%s    /    %d damage    /    %s per second    /    %d rounds" % [item.weapon_name,item.damage,str(item.fire_rate),item.magazine_size]
		if item.number_of_projectiles > 1:
			description = description.replace(" damage", " x %d damage" % item.number_of_projectiles)
		var preview := _describe_starter.bind(description, available)
		b.mouse_entered.connect(preview)
		b.focus_entered.connect(preview)
		b.pressed.connect(_select_starter.bind(alternate, description))
	_refresh()
	info.text = "Kills +1    /    Parries +2    /    Perfect bonus +3    /    Seals +40    /    Clears +100"
	if rank_value < 5:
		info.text += "\nNext: %s at rank %d" % [Mastery.reward(hero, rank_value+1), rank_value+1]

func _column(width: int, parent: Control = self) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 7)
	parent.add_child(box)
	return box

func _label(parent: Control, text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = color
	label.add_theme_font_size_override("font_size", 18)
	parent.add_child(label)
	return label

func _grid(parent: Control, count: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	return grid

func _button(parent: Control, title: String, icon: Texture2D, width: int) -> Button:
	var b := Button.new()
	b.text = title
	b.icon = icon
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 32)
	b.custom_minimum_size = Vector2(width, 44)
	parent.add_child(b)
	return b

func _lock(button: Button) -> void:
	button.modulate = Color("b9b2cf")
	button.add_theme_constant_override("h_separation",4)
	var lock := TextureRect.new()
	lock.texture = preload("res://PerryParry/assets/UI/SimplePixelArtUIpack/Artwork/Gray/icons/locked.png")
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(lock)
	lock.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	lock.offset_left = -23
	lock.offset_right = -5
	lock.offset_top = -9
	lock.offset_bottom = 9

func _add_look(grid: GridContainer, key: String, title: String, requirement: String) -> void:
	var color := Mastery.color(hero, key, UpgradeManager.BUILD_TINTS[UpgradeManager.build_index])
	var swatch := GradientTexture2D.new()
	swatch.width = 18
	swatch.height = 18
	swatch.gradient = Gradient.new()
	swatch.gradient.colors = PackedColorArray([color,color])
	var b := _button(grid, title, swatch, 144)
	b.add_theme_constant_override("icon_max_width", 18)
	looks[key] = b
	var available := Mastery.available(hero, key, UpgradeManager.records.profile)
	if not available:
		_lock(b)
		b.tooltip_text = "Locked: " + requirement
	var preview := _preview.bind(key, requirement, available)
	b.focus_entered.connect(preview)
	b.mouse_entered.connect(preview)
	b.mouse_exited.connect(_restore_portrait)
	b.focus_exited.connect(_restore_portrait)
	b.pressed.connect(_select_look.bind(key, requirement))

func _restore_portrait() -> void:
	if is_inside_tree():
		_portrait(UpgradeManager.looks.get(hero, "default"))

func _portrait(key: String) -> void:
	portrait.self_modulate = Mastery.color(hero, key, UpgradeManager.BUILD_TINTS[UpgradeManager.build_index])
	var equipped: bool = UpgradeManager.looks.get(hero, "default") == key
	caption.text = ("Equipped: " if equipped else "Preview: ") + looks[key].text

func _preview(key: String, requirement: String, available: bool) -> void:
	_portrait(key)
	info.text = ("Unlocked" if available else "Locked") + "   /   " + requirement

func _select_look(key: String, requirement: String) -> void:
	var changed := UpgradeManager.equip_look(hero, key)
	_refresh()
	_preview(key, requirement, changed)

func _describe_starter(description: String, available: bool) -> void:
	_portrait(UpgradeManager.looks.get(hero, "default"))
	info.text = description if available else "Locked   /   Reach rank 3 with %s (%d XP)\n%s" % [hero, Mastery.THRESHOLDS[2], description]

func _select_starter(alternate: bool, description: String) -> void:
	var changed := UpgradeManager.equip_starter(hero, alternate)
	_refresh()
	_describe_starter(description, changed)

func _refresh() -> void:
	var equipped: String = UpgradeManager.looks.get(hero, "default")
	for key in looks:
		Style.action(looks[key], key == equipped)
		looks[key].add_theme_font_size_override("font_size",16)
	for alternate in starters:
		Style.action(starters[alternate], alternate == UpgradeManager.alternate_starters.get(hero, false))
	_portrait(equipped)
