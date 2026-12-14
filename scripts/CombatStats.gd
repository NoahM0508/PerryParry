extends Node
class_name CombatStats

# === NEW DEFENSIVE STATS ===
@export var armor_rating: int = 0
@export var evasion_chance: float = 0.0
@export var life_steal: float = 0.0
@export var passive_regen: float = 0.0

# === NEW PARRY STATS ===
var crit_duration := 0.0
var has_crit_overload: bool:
	get: return crit_duration > 0
@export var duplication_count: int = 0
var retaliation_damage := 0
var has_explosive: bool:
	get: return retaliation_damage > 0
@export var heal_on_deflect: float = 0.0
var wave_damage := 0
var has_shockwave: bool:
	get: return wave_damage > 0
@export var window_extension: float = 0.0

# === CORE STATS ===
@export var parry_accuracy_level: int = 0
var echo_fraction := 0.4
var perfect_angle_bonus := 0.0
var shield_capacity := 20
var shield_gain := 6
var surge_duration := 1.0
var surge_fire_bonus := 0.0

var kinetic_battery := 0.0
var vortex_reach := 0.0
var has_bullet_vortex: bool:
	get: return vortex_reach > 0
var slow_duration := 0.0
var has_chronoshift: bool:
	get: return slow_duration > 0
var ricochet_bonus := 0.0
var shrapnel_rank := 0.0
var dash_damage := 0
var has_dash_strike: bool:
	get: return dash_damage > 0
var berserk_rate := 0.0
var has_berserker: bool:
	get: return berserk_rate > 0
var chamber_reduction := 0.0
var has_overclocked_chamber: bool:
	get: return chamber_reduction > 0
var demolition_xp := 0
var has_demolitionist: bool:
	get: return demolition_xp > 0
var fire_rate_ranks: int = 0

# --- BASE STATS ---
var base_max_health: int = 100
var base_move_speed: float = 180.0
var base_damage: float = 10.0
var base_attack_speed: float = 1.0

# --- FLAT BONUSES ---
var bonus_max_health: int = 0
var bonus_move_speed: float = 0.0
var bonus_damage: float = 0.0
var bonus_attack_speed: float = 0.0

var magazine_size_bonus: int = 0
var projectile_speed_bonus: float = 0.0 
var reload_speed_bonus: float = 0.0 
var piercing_bonus := 0.0

# --- MULTIPLIERS (Added by upgrades, 1.0 = 100%) ---
var max_health_multiplier: float = 1.0
var move_speed_multiplier: float = 1.0
var damage_multiplier: float = 1.0
var fire_rate_multiplier: float = 1.0

var magazine_size_multiplier: float = 1.0
var projectile_speed_multiplier: float = 1.0 
var reload_speed_multiplier: float = 1.0 
var piercing_multiplier: float = 1.0

# Wipes the slate clean every time you pick a new card!
func reset():
	armor_rating = 0
	evasion_chance = 0.0
	life_steal = 0.0
	passive_regen = 0.0
	crit_duration = 0.0
	duplication_count = 0
	retaliation_damage = 0
	heal_on_deflect = 0.0
	wave_damage = 0
	window_extension = 0.0
	parry_accuracy_level = 0
	echo_fraction = 0.4
	perfect_angle_bonus = 0.0
	shield_capacity = 20
	shield_gain = 6
	surge_duration = 1.0
	surge_fire_bonus = 0.0
	kinetic_battery = 0
	vortex_reach = 0.0
	slow_duration = 0.0
	ricochet_bonus = 0
	shrapnel_rank = 0
	dash_damage = 0
	berserk_rate = 0.0
	chamber_reduction = 0.0
	demolition_xp = 0
	fire_rate_ranks = 0

	bonus_max_health = 0
	bonus_move_speed = 0.0
	bonus_damage = 0.0
	bonus_attack_speed = 0.0
	magazine_size_bonus = 0
	projectile_speed_bonus = 0.0 
	reload_speed_bonus = 0.0 
	piercing_bonus = 0
	
	max_health_multiplier = 1.0
	move_speed_multiplier = 1.0
	damage_multiplier = 1.0
	fire_rate_multiplier = 1.0
	magazine_size_multiplier = 1.0
	projectile_speed_multiplier = 1.0 
	reload_speed_multiplier = 1.0 
	piercing_multiplier = 1.0

func get_max_health() -> int:
	return maxi(1, int((base_max_health + bonus_max_health) * max_health_multiplier))

func get_move_speed() -> float:
	return (base_move_speed + bonus_move_speed) * move_speed_multiplier
	
func get_damage() -> float:
	return (base_damage + bonus_damage) * damage_multiplier
	
func get_attack_speed() -> float:
	return (base_attack_speed + bonus_attack_speed) * fire_rate_multiplier

func get_effective_evasion_chance() -> float:
	var rating := maxf(0.0, evasion_chance)
	# UpgradeManager stores rating divided by 100; 50 rating is therefore 0.5.
	return rating / (rating + 0.5)

func scale_damage(base: float) -> float:
	return maxf(0.0, (base + bonus_damage) * damage_multiplier)

func is_berserking(health: int, max_health: int) -> bool:
	return has_berserker and health > 0 and health < max_health * 0.4

static func roll_count(points: float) -> int:
	var whole := floori(points)
	var fraction := points - whole
	return whole + int(fraction > 0.0 and randf() < fraction)

func get_shrapnel_count() -> int:
	return 0 if shrapnel_rank <= 0 else (3 if shrapnel_rank >= 4 else 2)

func get_shrapnel_fraction() -> float:
	return clampf(0.1 + shrapnel_rank * 0.05, 0.15, 1.0)
