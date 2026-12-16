extends Node

const Rules := preload("res://PerryParry/scripts/run_rules.gd")
const Daily := preload("res://PerryParry/scripts/daily_challenge.gd")
var rules := Rules.new()
const SaveManager := preload("res://PerryParry/scripts/save_manager.gd")
var saves := SaveManager.new(self)
var scene_shards := {}
var arena_broken := {}
var records := preload("res://PerryParry/scripts/run_records.gd").new()
const Mastery := preload("res://PerryParry/scripts/mastery.gd")

signal difficulty_changed(tier: int, progress: int)
signal coins_changed(amount: int)
var coins := 0:
	set(value):
		coins = maxi(0, value)
		coins_changed.emit(coins)
const MAX_TIER := 10
const MAX_DIFFICULTY := 20
const AI_BY_DIFFICULTY := [1,1,2,3,4, 5,5,6,7,8, 8,9,9,10,10, 10,10,10,10,10]
const ARENA_KILLS := [180, 235, 300]
const ARENA_WAVES := [8, 10, 12]
var purchased_hp := 0

# List of every upgrade in the game
var player_upgrades: Array[UpgradeData] = []
var parry_upgrades: Array[UpgradeData] = []
var core_upgrades: Array[UpgradeData] = []

const BUILDS := ["Perry", "Guardian", "Runner"]
enum Build { PERRY, GUARDIAN, RUNNER }
const ABILITY_NAMES := ["Echo", "Aegis", "Slipstream"]
const ABILITY_ICONS := [
	preload("res://PerryParry/assets/Icons/BulletDupe.png"),
	preload("res://PerryParry/assets/Icons/armor.png"),
	preload("res://PerryParry/assets/Icons/Evasion.png")
]
const BUILD_TINTS := [Color.WHITE, Color("87edff"), Color("ffd175")]
const BUILD_PASSIVES := [
	"Perfect projectile parries fire a second shot for 40% damage.  /  0.6s cooldown",
	"Parries bank 6 shield, up to 20.  /  +20 HP, -15 speed",
	"Parries refund 0.35s of dash cooldown. Dashing grants +25% speed for 1s.  /  -15 HP, +25 speed"
]
var build_index := 0
var disabled_cards := {}
var looks := {}
var alternate_starters := {}
const PROFILE := "user://build.cfg"

func equip_look(hero: String, key: String) -> bool:
	if hero not in BUILDS or key == "starter" or not Mastery.available(hero, key, records.profile):
		return false
	looks[hero] = key
	return true

func equip_starter(hero: String, alternate: bool) -> bool:
	if hero not in BUILDS or (alternate and not Mastery.available(hero, "starter", records.profile)):
		return false
	alternate_starters[hero] = alternate
	return true

func player_tint() -> Color:
	var hero: String = BUILDS[build_index]
	var key: String = looks.get(hero, "default")
	if not Mastery.available(hero, key, records.profile):
		return BUILD_TINTS[build_index]
	return Mastery.color(hero, key, BUILD_TINTS[build_index])

func starter(default_item: Resource) -> Resource:
	if not rules.day.is_empty(): return Mastery.DEFAULT_STARTER
	var hero: String = BUILDS[build_index]
	if alternate_starters.get(hero, false) and Mastery.available(hero, "starter", records.profile):
		return Mastery.STARTERS[hero]
	return default_item

func set_card_enabled(data: UpgradeData, enabled: bool) -> bool:
	if data.type == UpgradeData.UpgradeType.CORE:
		return false
	if enabled:
		disabled_cards.erase(data.id)
	elif not disabled_cards.has(data.id):
		var pool := get_pool(data.type)
		if pool.filter(func(card): return not disabled_cards.has(card.id)).size() <= 6:
			return false
		disabled_cards[data.id] = true
	return true

func load_build(path := PROFILE) -> void:
	var profile := ConfigFile.new()
	build_index = 0
	disabled_cards.clear()
	looks.clear()
	alternate_starters.clear()
	if profile.load(path) != OK:
		return
	for hero in BUILDS:
		var key = profile.get_value(hero, "look", "default")
		if key is String:
			equip_look(hero, key)
		var alternate = profile.get_value(hero, "alternate", false)
		if alternate is bool:
			equip_starter(hero, alternate)
	var choice = profile.get_value("build", "class", 0)
	if typeof(choice) == TYPE_INT and choice >= 0 and choice < BUILDS.size():
		build_index = choice
	var exclusions = profile.get_value("build", "disabled", [])
	if exclusions is Array:
		for data in player_upgrades + parry_upgrades:
			if data.id in exclusions:
				set_card_enabled(data, false)

func save_build(path := PROFILE) -> Error:
	if path == PROFILE and FileAccess.file_exists("user://restore.pending"):
		return ERR_BUSY
	var profile := ConfigFile.new()
	profile.set_value("build", "class", build_index)
	profile.set_value("build", "disabled", disabled_cards.keys())
	for hero in BUILDS:
		profile.set_value(hero, "look", looks.get(hero, "default"))
		profile.set_value(hero, "alternate", alternate_starters.get(hero, false))
	return profile.save(path)

@export var starting_rerolls: int = 1
@export var skip_heal_amount: int = 25
var rerolls_remaining: int = 1

# Rarity weights
# Common through Mythic, interpolated between the starts of each depth and tier 20.
const LUCK := [
	[58.9, 25.0, 10.0, 5.0, 1.0, 0.1],
	[43.0, 30.0, 17.0, 7.0, 2.5, 0.5],
	[25.0, 30.0, 25.0, 13.0, 6.0, 1.0],
	[10.0, 25.0, 30.0, 20.0, 12.0, 3.0]
]

const RARITY_MULTIPLIERS = {
	UpgradeData.Rarity.COMMON: 1.0,
	UpgradeData.Rarity.UNCOMMON: 2.0,
	UpgradeData.Rarity.RARE: 4.0,
	UpgradeData.Rarity.EPIC: 8.0,
	UpgradeData.Rarity.LEGENDARY: 12.0,
	UpgradeData.Rarity.MYTHIC: 16.0
}

func load_upgrade_folder(path: String):
	var dir := DirAccess.open(path)
	if dir == null: return
	dir.list_dir_begin()
	var file = dir.get_next()

	while file != "":
		if !dir.current_is_dir() and (file.ends_with(".tres") or file.ends_with(".tres.remap")):
			var upgrade = load(path + file.trim_suffix(".remap"))
			if upgrade is UpgradeData:
				match upgrade.type:
					UpgradeData.UpgradeType.PLAYER:
						player_upgrades.append(upgrade)
					UpgradeData.UpgradeType.PARRY:
						parry_upgrades.append(upgrade)
					UpgradeData.UpgradeType.CORE:
						core_upgrades.append(upgrade)
		file = dir.get_next()
	dir.list_dir_end()

func _ready():
	# Standalone test SceneTrees must never write to the player's profile.
	if get_tree().get_script() == null:
		saves.dir = "user://"
		if FileAccess.file_exists(saves.dir.path_join(SaveManager.Store.MARKER)):
			records.save_error = true
		else:
			records.load_profile("user://records.json")
	rerolls_remaining = starting_rerolls
	load_upgrade_folder("res://PerryParry/resources/Upgrades/Player/")
	load_upgrade_folder("res://PerryParry/resources/Upgrades/Parry/")
	load_upgrade_folder("res://PerryParry/resources/Upgrades/Core/")
	print("Loaded ", player_upgrades.size(), " player upgrades.")
	print("Loaded ", parry_upgrades.size(), " parry upgrades.")
	print("Loaded ", core_upgrades.size(), " core upgrades.")

func get_dictionary(type: UpgradeData.UpgradeType, upgrades: PlayerUpgrades) -> Dictionary:
	match type:
		UpgradeData.UpgradeType.PLAYER: return upgrades.player_levels
		UpgradeData.UpgradeType.PARRY: return upgrades.parry_levels
		UpgradeData.UpgradeType.CORE: return upgrades.core_levels
	push_error("Unknown UpgradeType: %s" % [type])
	return {}

# Holds the actual applied stat amount for each upgrade (rarity already baked in).
# Kept separate from get_dictionary()'s level counts so rarity can scale power
# per-pick without also inflating how many "levels" a card counts as.
func get_bonus_dictionary(type: UpgradeData.UpgradeType, upgrades: PlayerUpgrades) -> Dictionary:
	match type:
		UpgradeData.UpgradeType.PLAYER: return upgrades.player_bonus_values
		UpgradeData.UpgradeType.PARRY: return upgrades.parry_bonus_values
		UpgradeData.UpgradeType.CORE: return upgrades.core_bonus_values
	push_error("Unknown UpgradeType: %s" % [type])
	return {}

func get_pool(type: UpgradeData.UpgradeType) -> Array[UpgradeData]:
	match type:
		UpgradeData.UpgradeType.PLAYER: return player_upgrades
		UpgradeData.UpgradeType.PARRY: return parry_upgrades
		UpgradeData.UpgradeType.CORE:
			return core_upgrades.filter(func(card): return card.class_index in [-1, build_index])
	push_error("Unknown UpgradeType: %s" % [type])
	return []

func get_used_slots(type: UpgradeData.UpgradeType, upgrades: PlayerUpgrades) -> int:
	var dictionary := get_dictionary(type, upgrades)
	var count := 0
	for level in dictionary.values():
		if level > 0: count += 1
	return count

func get_owned_upgrades(type: UpgradeData.UpgradeType, upgrades: PlayerUpgrades) -> Array[UpgradeData]:
	var owned: Array[UpgradeData] = []
	var dictionary := get_dictionary(type, upgrades)
	var pool := get_pool(type)
	for upgrade in pool:
		if int(dictionary.get(upgrade.id, 0)) > 0:
			owned.append(upgrade)
	return owned

func get_available_upgrades(type: UpgradeData.UpgradeType, upgrades: PlayerUpgrades) -> Array[UpgradeData]:
	var available: Array[UpgradeData] = []
	var dictionary := get_dictionary(type, upgrades)
	var pool := get_pool(type)
	for upgrade in pool:
		if (upgrades.debug_unlimited or not disabled_cards.has(upgrade.id)) and int(dictionary.get(upgrade.id, 0)) <= 0:
			available.append(upgrade)
	return available

func get_candidate_pool(type: UpgradeData.UpgradeType, upgrades: PlayerUpgrades) -> Array[UpgradeData]:
	var owned = get_owned_upgrades(type, upgrades)
	if upgrades.debug_unlimited or type == UpgradeData.UpgradeType.CORE or get_used_slots(type, upgrades) < upgrades.max_upgrade_slots:
		owned.append_array(get_available_upgrades(type, upgrades))
	return owned

func remove_maxed(pool: Array[UpgradeData], upgrades: PlayerUpgrades) -> Array[UpgradeData]:
	var filtered : Array[UpgradeData] = []
	for upgrade in pool:
		var level = upgrades.get_upgrade_level(upgrade.id, upgrade.type)
		if not upgrade.repeatable and level > 0:
			continue
		if upgrades.debug_unlimited or upgrade.uncapped or level < upgrade.max_level:
			filtered.append(upgrade)
	return filtered

func rarity_weight(rarity: int) -> float:
	var t := difficulty_tier() - 1
	var band := mini(2, floori(t / 5.0))
	var blend := (t - 5 * band) / (9.0 if band == 2 else 5.0)
	return lerpf(LUCK[band][rarity], LUCK[band + 1][rarity], blend)

func roll_rarity() -> UpgradeData.Rarity:
	var rng := rules.stream("rarity")
	var roll := (rng.randf() if rng else randf()) * 100.0
	for rarity in UpgradeData.Rarity.values():
		roll -= rarity_weight(rarity)
		if roll < 0.0: return rarity
	return UpgradeData.Rarity.MYTHIC

func build_card(upgrade: UpgradeData, upgrades: PlayerUpgrades) -> UpgradeCardData:
	var card := UpgradeCardData.new()
	card.upgrade = upgrade
	card.rarity = UpgradeData.Rarity.MYTHIC if upgrades.debug_unlimited else roll_rarity()
	card.current_level = upgrades.get_upgrade_level(upgrade.id, upgrade.type)
	card.next_level = card.current_level + 1
	card.bonus_amount = upgrade.bonus_for(card.rarity, RARITY_MULTIPLIERS[card.rarity])
	card.rarity_multiplier = card.bonus_amount / upgrade.increase_amount if upgrade.increase_amount else 1.0
	return card

func generate_player_cards(upgrades: PlayerUpgrades) -> Array[UpgradeCardData]:
	return generate_cards(upgrades, "player")

func generate_parry_cards(upgrades: PlayerUpgrades) -> Array[UpgradeCardData]:
	return generate_cards(upgrades, "parry")

func generate_cards(upgrades: PlayerUpgrades, pool_type: String, previous: Array[UpgradeCardData] = [], shown: Dictionary = {}) -> Array[UpgradeCardData]:
	var cards: Array[UpgradeCardData] = []
	if upgrades == null or pool_type not in ["player", "parry"]:
		return cards
	var type := UpgradeData.UpgradeType.PARRY if pool_type == "parry" else UpgradeData.UpgradeType.PLAYER
	var pool := get_candidate_pool(type, upgrades)
	pool.append_array(get_candidate_pool(UpgradeData.UpgradeType.CORE, upgrades))
	pool = remove_maxed(pool, upgrades)
	if not rules.day.is_empty():
		pool.sort_custom(func(a,b): return a.id < b.id)
	rules.shuffle(pool,"offers")
	var old_ids: Array[String] = []
	for card in previous:
		old_ids.append(card.upgrade.id)
	var fresh: Array[UpgradeData] = []
	var earlier: Array[UpgradeData] = []
	var fallback: Array[UpgradeData] = []
	var seen: Array[String] = []
	for upgrade in pool:
		if upgrade.id in seen:
			continue
		seen.append(upgrade.id)
		if upgrade.id in old_ids:
			fallback.append(upgrade)
		elif shown.has(upgrade.id):
			earlier.append(upgrade)
		else:
			fresh.append(upgrade)
	# Show the whole eligible deck before recycling earlier hands.
	fresh.append_array(earlier)
	fresh.append_array(fallback)
	for upgrade in fresh:
		cards.append(build_card(upgrade, upgrades))
		if cards.size() == (2 if "Limited Choices" in rules.mods else 3):
			break
	return cards

func reroll_cards(upgrades: PlayerUpgrades, pool_type: String, previous: Array[UpgradeCardData], shown: Dictionary = {}) -> Array[UpgradeCardData]:
	if not upgrades.debug_unlimited and rerolls_remaining <= 0:
		return []
	var cards := generate_cards(upgrades, pool_type, previous, shown)
	if not cards.is_empty() and not upgrades.debug_unlimited:
		rerolls_remaining -= 1
	return cards

func apply_card(card: UpgradeCardData, upgrades: PlayerUpgrades) -> bool:
	if card == null or card.upgrade == null or upgrades == null:
		return false
	var upgrade := card.upgrade
	var eligible := remove_maxed(get_candidate_pool(upgrade.type, upgrades), upgrades)
	var level := upgrades.get_upgrade_level(upgrade.id, upgrade.type)
	if upgrade not in eligible or card.current_level != level or card.next_level != level + 1:
		return false
	var levels := get_dictionary(upgrade.type, upgrades)
	var bonuses := get_bonus_dictionary(upgrade.type, upgrades)
	levels[upgrade.id] = level + 1
	bonuses[upgrade.id] = float(bonuses.get(upgrade.id, 0.0)) + card.bonus_amount
	return true

func get_upgrade_by_id(id:String) -> UpgradeData:
	for pool in [player_upgrades, parry_upgrades, core_upgrades]:
		for upgrade in pool:
			if upgrade.id == id: return upgrade
	return null

func apply_all_upgrades(upgrades: PlayerUpgrades, stats: CombatStats):
	stats.fire_rate_ranks = upgrades.get_upgrade_level("fire_rate", UpgradeData.UpgradeType.PLAYER)
	# Walk PLAYER, PARRY, and CORE upgrades (previously only PLAYER was applied,
	# which is why parry/core upgrades like parry_accuracy never had any effect).
	for type in [UpgradeData.UpgradeType.PLAYER, UpgradeData.UpgradeType.PARRY, UpgradeData.UpgradeType.CORE]:
		var bonus_dict = get_bonus_dictionary(type, upgrades)

		for id in bonus_dict.keys():
			var amount = bonus_dict[id]
			var upgrade = get_upgrade_by_id(id)

			if upgrade == null or upgrade.class_index not in [-1, build_index]:
				continue

			stats.ranks[id] = upgrades.get_upgrade_level(id, type)
			apply_single_upgrade(upgrade, amount, stats)
	if "Glass Cannon" in rules.mods:
		stats.max_health_multiplier *= 0.7
		stats.damage_multiplier *= 1.15
	var ranks := clampi(stats.parry_accuracy_level, 0, 10)
	var ember := pact_count("ember")
	stats.damage_multiplier *= pow(1.2, ember)
	stats.bonus_max_health += purchased_hp - 20 * ember
	var stone := pact_count("stone")
	stats.armor_rating += 4 * stone
	stats.move_speed_multiplier *= pow(0.9, stone)
	match build_index:
		Build.GUARDIAN:
			stats.bonus_max_health += 20 + 2 * ranks
			stats.bonus_move_speed -= 15
		Build.RUNNER:
			stats.bonus_max_health -= 15
			stats.bonus_move_speed += 25 + 2 * ranks

func apply_single_upgrade(upgrade: UpgradeData, amount: float, stats: CombatStats) -> void:
	var picks := stats.rank(upgrade.id)
	match upgrade.stat_name:
		"slipstream_wake":
			stats.wake_slow = minf(60, amount)
			stats.wake_shots = minf(45, stats.secondary(amount, upgrade.id, 10, 22, 8, 16))
		"volatile_mag":
			stats.volatile_damage = minf(200, amount)
			stats.reload_move = minf(50, stats.secondary(amount, upgrade.id, 18, 40, 12, 25))
		"quickdraw":
			stats.reload_boost = minf(75, amount)
			stats.quick_fire = minf(60, stats.secondary(amount, upgrade.id, 12, 24, 10, 20))
		"velocity_rounds":
			stats.velocity_bonus = minf(80, amount)
			stats.range_bonus = minf(60, stats.secondary(amount, upgrade.id, 12, 25, 10, 20))
		"steady_aim":
			stats.spread_cut = minf(60, amount)
			stats.aim_crit = minf(30, stats.secondary(amount, upgrade.id, 10, 20, 4, 9))
		"second_wind":
			stats.dash_cut = minf(35, amount)
			stats.wind_guard = minf(45, stats.secondary(amount, upgrade.id, 6, 12, 10, 20))
		"scavenger":
			stats.pickup_bonus = minf(300, amount)
			stats.loot_chance = minf(35, stats.secondary(amount, upgrade.id, 45, 90, 5, 12))
		"riposte_capacitor":
			stats.riposte_damage = minf(250, amount)
			stats.riposte_pierce = minf(3, stats.secondary(amount, upgrade.id, 30, 70, 0.5, 1.5))
		"aegis_feedback":
			stats.feedback_damage = minf(140, amount)
		"counterforce":
			stats.counter_damage = minf(140, amount)
			stats.counter_push = minf(48, stats.secondary(amount, upgrade.id, 18, 40, 8, 16))
		"hair_trigger_guard":
			stats.guard_cut = minf(45, amount)
		"momentum_guard":
			stats.momentum_speed = minf(60, amount)
			stats.dash_refund = minf(1, stats.secondary(amount, upgrade.id, 12, 25, 0.15, 0.35))
		"ironclad_guard":
			stats.guard_defense = minf(60, amount)
			stats.temp_gain = minf(25, stats.secondary(amount, upgrade.id, 10, 20, 2, 5))
		"shatter_guard":
			stats.shatter_bonus = minf(35, amount)
		# === PLAYER UPGRADES ===
		"damage":
			stats.bonus_damage += amount
		"armor":
			stats.armor_rating += int(amount)
		"evasion":
			stats.evasion_chance += amount / 100.0
		"fire_rate":
			stats.fire_rate_multiplier += amount
			stats.magazine_size_multiplier += amount
		"life_steal":
			stats.life_steal += amount
		"max_hp":
			stats.bonus_max_health += int(amount)
		"movement_speed":
			stats.bonus_move_speed += amount
		"passive_regen":
			stats.passive_regen += amount

		# === PARRY UPGRADES ===
		"crit_overload":
			stats.crit_duration = minf(4.0, amount)
			stats.crit_bonus = minf(1.0, amount * 0.625)
		"duplication_count":
			stats.duplication_count += amount
		"explosive":
			stats.retaliation_damage = roundi(amount)
			stats.blast_radius = minf(140, 72 + 12 * picks)
		"heal_deflect":
			stats.heal_on_deflect += amount
		"shockwave":
			stats.wave_damage = roundi(amount)
			stats.wave_radius = minf(135, 80 + 10 * picks)
		"window_extension":
			stats.window_extension += amount

		# === CORE UPGRADES ===
		"parry_accuracy":
			stats.parry_accuracy_level += int(amount)
		"resonance":
			stats.echo_fraction += amount / 100.0
		"golden_eye":
			stats.perfect_angle_bonus += amount
		"rampart":
			stats.shield_capacity += int(amount)
		"reforge":
			stats.shield_gain += int(amount)
		"long_stride":
			stats.surge_duration += amount
		"tailwind":
			stats.surge_fire_bonus += amount / 100.0
		"kinetic_battery":
			stats.kinetic_battery = amount
		"bullet_vortex":
			stats.vortex_reach = minf(240, 96 + amount)
			stats.vortex_speed = minf(720, 432 + 2 * amount)
		"chronoshift":
			stats.slow_duration = minf(1.8, amount)
			stats.slow_fraction = minf(0.65, 0.35 + 0.2 * amount)
		"ricochet":
			stats.ricochet_bonus = minf(5, amount)
			stats.bounce_bonus = minf(0.6, 0.05 * picks + 0.1 * amount)
		"shrapnel_rounds":
			stats.shrapnel_rank = amount
		"dash_strike":
			stats.dash_damage = roundi(amount)
			stats.dash_exposure = minf(0.5, 0.2 + 0.05 * picks + (amount - 12 * picks) / 360.0)
		"heavy_caliber":
			stats.piercing_bonus += amount
		"berserker":
			stats.berserk_rate = minf(120, amount)
		"overclocked_chamber":
			stats.chamber_reduction = minf(75, 25 + amount)
			stats.chamber_crit = minf(4, (amount - 3 * picks) / 10.0)
		"demolitionist":
			stats.demolition_xp = roundi(amount)

# =====================================================
# PERSISTENT PLAYER & RUN STATE ACROSS SCENE TRANSITIONS
# =====================================================

var saved_player_data: Dictionary = {}
var dungeon: Dictionary = {}
const DEPTH_NAMES := ["CATACOMBS", "HOLLOW KEEP", "INFERNO"]
var depth := 1
var run_seed := 0
var replay_seed := -1

func replay_layout(value: int, run := {}) -> void:
	start_mode("Replay",run.get("mods",[]),value,run.get("day",""),BUILDS.find(run.get("hero","")))

func start_daily(day: String) -> void:
	if day != Daily.today(): return
	var cfg := Daily.config(day)
	var retry := Daily.results(records.profile).has(day)
	start_mode("Replay" if retry else "Daily",cfg.mods,cfg.seed,day,cfg.hero)

func start_mode(mode: String, ids: Array, layout := -1, day := "", hero := -1) -> void:
	if mode not in Rules.MODES or not Rules.valid_mods(ids): return
	if mode == "Standard" and not ids.is_empty() or mode == "Modified" and ids.is_empty(): return
	if mode == "Daily":
		if day != Daily.today(): return
		var cfg := Daily.config(day)
		if hero != cfg.hero or ids != cfg.mods or layout != cfg.seed: return
	reset_run_state()
	rules.mode = mode
	rules.mods = ids.duplicate()
	rules.day = day
	replay_seed = layout
	if mode in ["Daily","Replay"]:
		rules.original_build = {"hero":build_index,"disabled":disabled_cards.duplicate()}
		if hero in [0,1,2]: build_index = hero
		if not day.is_empty(): disabled_cards.clear()
	if get_tree().change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn") == OK:
		MusicManager.stop_music()
		MusicManager.play_main_theme()
	else:
		reset_run_state()

func begin_records(seed_value: int, debug: bool) -> void:
	records.begin(BUILDS[build_index],seed_value,debug or rules.mode in ["Replay","Practice"])
	if rules.mode == "Daily" and not debug:
		records.current.date = rules.day
		if not Daily.reserve(records,rules.day):
			rules.mode = "Replay"
			records.mark_practice()

var previous_pacts := {}

func pact_count(kind: String) -> int:
	var choice := "power" if kind == "ember" else "armor"
	return int(previous_pacts.get(kind,0)) + int(dungeon.get("blessings",{}).get(kind) == choice)

func descend() -> void:
	# Player state, class, economy, difficulty and records belong to the whole run.
	for kind in ["ember","stone"]:
		previous_pacts[kind] = pact_count(kind)
	depth += 1
	_reset_band()
	cleared_arena_rooms_count = 0
	return_door_id = 0
	target_door_id = 0
	is_returning_to_maze = false
	return_spawn_position = Vector2.ZERO
	scene_dropped_weapons.clear()
	scene_shards.clear()
	arena_broken.clear()
	dungeon = {}

var dungeon_time := 0.0
var has_saved_data: bool = false
var return_spawn_position: Vector2 = Vector2.ZERO
var return_door_id: int = 0
var target_door_id: int = 0
var is_returning_to_maze: bool = false
var cleared_arena_rooms_count: int = 0
var best_survival_time: float:
	get: return records.profile.totals.get("best_overtime", 0.0)
var current_survival_time: float = 0.0
var total_kills: int = 0
var ai_level: int = 1
var band_kills := 0
var band_waves := 0
var band_points := 0
var overtime_scaling := false

# Count unpaused gameplay, including time spent inside either trial.
func _physics_process(delta: float) -> void:
	if not dungeon.is_empty():
		dungeon_time += delta
		saves.tick(delta)

func reset_run_state(player: Node = null) -> void:
	if not rules.original_build.is_empty():
		build_index = rules.original_build.hero
		disabled_cards = rules.original_build.disabled
	rules = Rules.new()
	saves.reset()
	arena_broken.clear()
	scene_shards.clear()
	records.reset()
	coins = 0
	depth = 1
	run_seed = 0
	replay_seed = -1
	previous_pacts.clear()
	dungeon.clear()
	dungeon_time = 0.0
	rerolls_remaining = starting_rerolls
	has_saved_data = false
	saved_player_data.clear()
	scene_dropped_weapons.clear()
	return_spawn_position = Vector2.ZERO
	return_door_id = 0
	target_door_id = 0
	is_returning_to_maze = false
	cleared_arena_rooms_count = 0
	current_survival_time = 0.0
	total_kills = 0
	purchased_hp = 0
	_reset_band()

	if player != null and player.get("upgrades") != null:
		if player.has_method("reset_class_ability"):
			player.reset_class_ability()
		var upg = player.get("upgrades")
		if upg.has_method("reset_upgrades"):
			upg.reset_upgrades()
		if player.has_method("rebuild_stats"):
			player.rebuild_stats()

func record_kill() -> void:
	saves.quiet = 0
	total_kills += 1
	if not dungeon.is_empty():
		coins += 1
	band_kills += 1
	if band_points < 400:
		_refresh_difficulty()

func enemy_xp(_tier: int) -> int:
	return 20

func record_wave_cleared() -> void:
	if not overtime_scaling:
		band_waves += 1
		_refresh_difficulty()

func start_overtime_scaling() -> void:
	if not overtime_scaling:
		_reset_band(true)

func _reset_band(overtime := false) -> void:
	overtime_scaling = overtime
	band_kills = 0
	band_waves = 0
	_refresh_difficulty()

func _refresh_difficulty() -> void:
	# Exploration can accelerate half a band, but cannot exhaust future dungeons.
	if overtime_scaling:
		band_points = mini(400, floori(band_kills * 2.5))
	else:
		var i := depth - 1
		band_points = mini(200, floori(200.0 * band_kills / ARENA_KILLS[i]))
		band_points += mini(200, floori(200.0 * band_waves / ARENA_WAVES[i]))
	ai_level = AI_BY_DIFFICULTY[difficulty_tier() - 1]
	difficulty_changed.emit(difficulty_tier(), tier_progress())

func difficulty_tier() -> int:
	return (16 if overtime_scaling else 1 + (depth - 1) * 5) + floori(band_points / 100.0)

func tier_progress() -> int:
	return band_points % 100

func get_current_ai_level() -> int:
	return ai_level

func record_arena_room_cleared() -> void:
	if not dungeon.is_empty():
		if return_door_id not in [1,2] or dungeon.seals.has(return_door_id):
			return
		dungeon.seals[return_door_id] = true
	cleared_arena_rooms_count += 1
	print("Cleared Arena Room! Total cleared: ", cleared_arena_rooms_count)

func update_survival_time(elapsed: float) -> void:
	current_survival_time = elapsed

func save_player_state(player: Node) -> void:
	if player == null:
		return
	has_saved_data = true
	saved_player_data = {
		"shield": player.get("shield"),
		"temp_shield": player.get("temp_shield"),
		"riposte_ready": player.get("riposte_ready"),
		"echo_timer": player.get("echo_timer"),
		"surge_timer": player.get("surge_timer"),
		"dash_cooldown_timer": player.get("dash_cooldown_timer"),
		"health": player.get("health"),
		"max_health": player.get("max_health"),
		"player_level": player.get("player_level"),
		"current_xp": player.get("current_xp"),
		"xp_to_next_level": player.get("xp_to_next_level"),
		"parry_level": player.get("parry_level"),
		"current_parry_xp": player.get("current_parry_xp"),
		"parry_xp_to_next": player.get("parry_xp_to_next"),
		"upgrades": player.get("upgrades")
	}

	if player.get("weapon_inventory") != null:
		saved_player_data["weapon_runtime"] = player.weapon_holder.snapshot_runtime()
		var inv = player.weapon_inventory
		var weapon_slots: Array = []
		for slot in inv.slots:
			weapon_slots.append(slot)
		saved_player_data["inventory_slots"] = weapon_slots
		saved_player_data["equipped_slot"] = inv.equipped_slot

func restore_player_state(player: Node) -> void:
	if not has_saved_data or player == null:
		return

	if saved_player_data.has("upgrades") and saved_player_data["upgrades"] != null:
		player.upgrades = saved_player_data["upgrades"]

	player.set("player_level", saved_player_data.get("player_level", 1))
	for key in ["shield", "temp_shield", "riposte_ready", "echo_timer", "surge_timer", "dash_cooldown_timer"]:
		if saved_player_data.get(key) != null:
			player.set(key, saved_player_data[key])
	player.set("current_xp", saved_player_data.get("current_xp", 0))
	player.set("xp_to_next_level", saved_player_data.get("xp_to_next_level", 100))
	player.set("parry_level", saved_player_data.get("parry_level", 1))
	player.set("current_parry_xp", saved_player_data.get("current_parry_xp", 0))
	player.set("parry_xp_to_next", saved_player_data.get("parry_xp_to_next", 8))

	for key in SaveManager.Codec.TIMERS + ["combo_count","parry_streak"]:
		if saved_player_data.has(key):
			player.set(key, saved_player_data[key])
	if player.has_method("rebuild_stats"):
		player.rebuild_stats()

	var saved_hp = saved_player_data.get("health", player.get("max_health"))
	player.set("health", mini(saved_hp, player.max_health))

	if saved_player_data.has("inventory_slots") and player.get("weapon_inventory") != null:
		var inv = player.weapon_inventory
		var slots_data: Array = saved_player_data["inventory_slots"]
		for i in range(min(slots_data.size(), inv.MAX_SLOTS)):
			inv.slots[i] = slots_data[i]
		var equipped_idx: int = saved_player_data.get("equipped_slot", 0)
		inv.equipped_slot = equipped_idx
		inv.restore_runtime(saved_player_data.get("weapon_runtime", []))
		if inv.has_signal("equipped_weapon_changed"):
			inv.equipped_weapon_changed.emit()

	if player.has_signal("health_changed"):
		player.emit_signal("health_changed", player.get("health"), player.get("max_health"))

# =====================================================
# SCENE WORLD STATE PERSISTENCE (FLOOR WEAPONS & OBJECTS)
# =====================================================

var scene_dropped_weapons: Dictionary = {}

func save_current_scene_state(scene_root: Node) -> void:
	if scene_root == null:
		return
	var scene_file: String = scene_root.scene_file_path
	if scene_file.is_empty():
		return

	var dropped_data: Array = []
	for node in scene_root.get_tree().get_nodes_in_group("FloorWeapons"):
		if node is Node2D and not node.is_queued_for_deletion() and node.get("stats") != null:
			dropped_data.append({
				"stats": node.get("stats"),
				"runtime": node.runtime_state.duplicate(),
				"position": node.global_position
			})
	scene_dropped_weapons[scene_file] = dropped_data
	var loot := []
	for shard in get_tree().get_nodes_in_group("LooseXP"):
		if shard.is_queued_for_deletion() or shard.is_in_group("CacheXP"): continue
		loot.append([[shard.global_position.x,shard.global_position.y],shard.xp_amount,
			shard.extra_coins + int(shard.bonus_coin)])
	scene_shards[scene_file.get_file().get_basename()] = loot

func restore_current_scene_state(scene_root: Node) -> void:
	if scene_root == null:
		return
	var scene_file: String = scene_root.scene_file_path
	if not scene_dropped_weapons.has(scene_file):
		return

	for entry in scene_shards.get(scene_file.get_file().get_basename(),[]):
		var shard = load("res://PerryParry/scenes/xp_shard.tscn").instantiate()
		shard.position = scene_root.to_local(Vector2(entry[0][0],entry[0][1]))
		shard.xp_amount = int(entry[1])
		shard.extra_coins = int(entry[2])
		scene_root.call_deferred("add_child",shard)
	# Remove any default un-saved floor weapons in scene
	for existing in scene_root.get_tree().get_nodes_in_group("FloorWeapons"):
		if is_instance_valid(existing):
			existing.queue_free()

	var floor_weapon_scene = load("res://PerryParry/scenes/floor_weapon.tscn")
	if floor_weapon_scene == null:
		return

	var saved_list: Array = scene_dropped_weapons.get(scene_file, [])
	for item in saved_list:
		if item.has("stats") and item["stats"] != null:
			var drop = floor_weapon_scene.instantiate()
			drop.stats = item["stats"]
			drop.runtime_state = item.get("runtime", {}).duplicate()
			drop.global_position = item["position"]
			scene_root.call_deferred("add_child", drop)
