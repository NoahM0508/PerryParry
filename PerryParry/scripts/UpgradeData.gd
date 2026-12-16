extends Resource
class_name UpgradeData

enum UpgradeType {
	PLAYER,
	PARRY,
	CORE
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
	MYTHIC
}

@export var id: String
@export var title: String
@export_multiline var description: String


@export var type: UpgradeType = UpgradeType.PLAYER
@export_enum("Shared:-1", "Perry:0", "Guardian:1", "Runner:2") var class_index: int = -1

@export var icon: Texture2D

@export var max_level: int = 20
@export var repeatable: bool = true
@export var uncapped: bool = false
@export var scales_with_rarity: bool = true
## Linear bonus per rarity for count-based upgrades, instead of exponential scaling.
@export var rarity_step := 0.0
@export var bonus_suffix := ""

# This is the stat this upgrade modifies
@export var stat_name: String

# How much is added every level
@export var increase_amount: float = 1.0

func bonus_for(rarity: Rarity, multiplier: float) -> float:
	if rarity_step > 0.0:
		return increase_amount + rarity_step * rarity
	return increase_amount * multiplier if scales_with_rarity else increase_amount
