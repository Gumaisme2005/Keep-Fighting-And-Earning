class_name EliteEnemyModifier
extends RefCounted

## Reusable Elite Enemy stat modifiers and coin reward policy.
##
## Pure, scene-independent logic: no autoloads, spawners, dungeon generator,
## UI, or BaseEnemy coupling. Callers pass base stats in and receive modified
## values; nothing is applied to a live enemy by this module.
##
## Invalid modifier input is always rejected explicitly:
## - is_valid_modifier() returns false.
## - get_modifier_config() and get_modified_stats() return an empty Dictionary.
## - get_modified_max_hp() returns INVALID_STAT (-1).
## - get_modified_move_speed() returns INVALID_SPEED (-1.0).

const FORTIFIED: String = "FORTIFIED"
const SWIFT: String = "SWIFT"

## Applied to the already rounded, floor-scaled normal coin reward.
const COIN_REWARD_MULTIPLIER: float = 1.5

## Shared pure species contract for planning, runtime conversion and rewards.
const ELIGIBLE_SCENES: Dictionary = {
	"orc": "res://Scene/Enemies/Orc/orc.tscn",
	"skeleton": "res://Scene/Enemies/Skeleton/skeleton.tscn",
	"skeleton_archer": "res://Scene/Enemies/Skeleton Archer/skeleton_archer.tscn",
	"vampire": "res://Scene/Enemies/Vampire/vampire.tscn",
	"werewolf": "res://Scene/Enemies/Werewolf/werewolf.tscn",
}

static func is_eligible_species(balance_id: String, scene_path: String) -> bool:
	return ELIGIBLE_SCENES.has(balance_id) and (scene_path.is_empty() or scene_path == ELIGIBLE_SCENES[balance_id])

const HP_MULTIPLIER_KEY: String = "hp_multiplier"
const SPEED_MULTIPLIER_KEY: String = "speed_multiplier"
const MAX_HP_KEY: String = "max_hp"
const MOVE_SPEED_KEY: String = "move_speed"

## Failure sentinels for the scalar helpers. Real enemy HP and Move Speed are
## never negative, so callers can detect an invalid modifier without guessing.
const INVALID_STAT: int = -1
const INVALID_SPEED: float = -1.0

const _SUPPORTED_MODIFIERS: Array[String] = [FORTIFIED, SWIFT]

# Centralized stat configuration. Keep this the only place that defines
# stat multiplier values; calculations below read from it.
const _CONFIG: Dictionary = {
	FORTIFIED: {
		HP_MULTIPLIER_KEY: 1.4,
		SPEED_MULTIPLIER_KEY: 1.0,
	},
	SWIFT: {
		HP_MULTIPLIER_KEY: 1.0,
		SPEED_MULTIPLIER_KEY: 1.25,
	},
}


## Returns the exact modifier identifiers supported by the MVP.
static func get_supported_modifiers() -> PackedStringArray:
	return PackedStringArray(_SUPPORTED_MODIFIERS)


## Case-sensitive validation. Returns true only for exact "FORTIFIED" / "SWIFT".
static func is_valid_modifier(modifier: String) -> bool:
	return _CONFIG.has(modifier)


## Invalid/normal identities safely preserve the normal reward.
static func get_coin_reward_multiplier(modifier: String) -> float:
	return COIN_REWARD_MULTIPLIER if is_valid_modifier(modifier) else 1.0


## Pure calculation; eligibility and once-only death accounting belong to callers.
static func get_coin_reward(normal_reward: int, modifier: String) -> int:
	return roundi(float(normal_reward) * get_coin_reward_multiplier(modifier))


## Returns a deep copy of a modifier's configuration, or {} when invalid.
## The copy prevents callers from mutating the shared configuration.
static func get_modifier_config(modifier: String) -> Dictionary:
	var config := _shared_config_for(modifier)
	return config.duplicate(true)


## Calculates both modified stats without mutating any input or balance data.
## Returns {} when the modifier is invalid; otherwise:
##   {"max_hp": int, "move_speed": float}
static func get_modified_stats(base_max_hp: int, base_speed: float, modifier: String) -> Dictionary:
	var config := _shared_config_for(modifier)
	if config.is_empty():
		return {}
	return {
		MAX_HP_KEY: _modified_max_hp(base_max_hp, config),
		MOVE_SPEED_KEY: _modified_move_speed(base_speed, config),
	}


## Returns roundi(base_max_hp * hp_multiplier), or INVALID_STAT when invalid.
static func get_modified_max_hp(base_max_hp: int, modifier: String) -> int:
	var config := _shared_config_for(modifier)
	if config.is_empty():
		return INVALID_STAT
	return _modified_max_hp(base_max_hp, config)


## Returns base_speed * speed_multiplier, or INVALID_SPEED when invalid.
static func get_modified_move_speed(base_speed: float, modifier: String) -> float:
	var config := _shared_config_for(modifier)
	if config.is_empty():
		return INVALID_SPEED
	return _modified_move_speed(base_speed, config)


static func _shared_config_for(modifier: String) -> Dictionary:
	return _CONFIG.get(modifier, {})


static func _modified_max_hp(base_max_hp: int, config: Dictionary) -> int:
	return roundi(float(base_max_hp) * float(config[HP_MULTIPLIER_KEY]))


static func _modified_move_speed(base_speed: float, config: Dictionary) -> float:
	return base_speed * float(config[SPEED_MULTIPLIER_KEY])
