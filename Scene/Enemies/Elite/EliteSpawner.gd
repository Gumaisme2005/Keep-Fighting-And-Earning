class_name EliteSpawner
extends RefCounted

## Deterministic Elite enemy selection (Commit 3).
##
## This module owns the *selection* responsibility only:
## - floor-based spawn chance,
## - room/enemy eligibility,
## - a dedicated, dungeon-seed-derived RNG stream,
## - deterministic modifier assignment.
##
## It deliberately does not apply combat stat changes. Commit 4 will consume the
## recorded assignment and apply the FORTIFIED / SWIFT stat multipliers through
## EliteEnemyModifier. Commit 3 only records the selected spawn and modifier on
## the instantiated enemy as metadata so the existing spawn pipeline stays
## unchanged.

const EliteModifier = preload("res://Scene/Enemies/EliteEnemyModifier.gd")

## Mirrors DungeonGenerator.RoomType.COMBAT. Duplicated as a plain int so this
## reusable module does not need to preload the dungeon generator (which would
## create a preload cycle through DungeonSpawner).
const COMBAT_ROOM_TYPE: int = 1

## Stable salt that keeps the elite stream independent from every other RNG
## stream derived from the same dungeon seed.
const SEED_SALT: String = "elite_v1"

const ARMORED_ORC_BALANCE_ID: String = "armored_orc"
const ARMORED_ORC_SCENE_PATH: String = "res://Scene/Enemies/Armored_orc/armored_orc.tscn"

## Metadata keys written by apply_modifier() in Commit 3. Commit 4 can promote
## these to first-class BaseEnemy fields without changing the selection contract.
const META_IS_ELITE: String = "is_elite"
const META_ELITE_MODIFIER: String = "elite_modifier"


## Returns the agreed floor probability table. Floors 1-2 are always 0%.
static func spawn_chance_for_floor(floor_number: int) -> float:
	if floor_number <= 2:
		return 0.0
	if floor_number <= 4:
		return 0.10
	if floor_number <= 6:
		return 0.15
	return 0.20


## Case-sensitive modifier validation delegated to the Commit 2 model.
static func is_valid_modifier(modifier: String) -> bool:
	return EliteModifier.is_valid_modifier(modifier)


## True only for a regular BaseEnemy that is not a boss, not the Armored Orc,
## and not already elite.
static func can_be_elite(enemy: Node) -> bool:
	if enemy == null or not is_instance_valid(enemy):
		return false
	if not (enemy is BaseEnemy):
		return false
	if enemy.is_in_group("boss"):
		return false
	if str(enemy.get("enemy_balance_id")) == ARMORED_ORC_BALANCE_ID:
		return false
	if enemy.scene_file_path == ARMORED_ORC_SCENE_PATH:
		return false
	if _is_already_elite(enemy):
		return false
	return true


## True when a planned enemy scene may be converted into an elite. The Armored
## Orc is the only special variant excluded by the accepted specification.
static func is_eligible_enemy_scene(scene: PackedScene) -> bool:
	if scene == null:
		return false
	return scene.resource_path != ARMORED_ORC_SCENE_PATH


## Pure room-level selection. Exactly one probability roll happens per eligible
## Combat Room. Returns {} when no elite is selected, otherwise
## {"spawn_index": int, "modifier": String}. The input array is never mutated.
static func select_elite_for_room(
	room_type: int,
	floor_number: int,
	room_index: int,
	dungeon_seed: String,
	eligible_spawn_indices: Array
) -> Dictionary:
	if room_type != COMBAT_ROOM_TYPE:
		return {}
	if eligible_spawn_indices == null or eligible_spawn_indices.is_empty():
		return {}

	var chance := spawn_chance_for_floor(floor_number)
	if chance <= 0.0:
		return {}

	# Independent stream: never reads, seeds, or advances the dungeon RNG.
	var elite_rng := RandomNumberGenerator.new()
	elite_rng.seed = _seed_for(floor_number, room_index, dungeon_seed)

	# The single room-level probability roll.
	if elite_rng.randf() >= chance:
		return {}

	var pick := elite_rng.randi_range(0, eligible_spawn_indices.size() - 1)
	var modifier := _pick_modifier(elite_rng)
	if modifier.is_empty():
		return {}

	return {
		"spawn_index": int(eligible_spawn_indices[pick]),
		"modifier": modifier,
	}


## Records the elite assignment on an instantiated enemy. Returns false for an
## invalid modifier, an ineligible enemy, or an already-elite enemy without any
## side effects. Commit 3 records metadata only; stat application is Commit 4.
static func apply_modifier(enemy: Node, modifier: String) -> bool:
	if not is_valid_modifier(modifier):
		return false
	if not can_be_elite(enemy):
		return false

	enemy.set_meta(META_IS_ELITE, true)
	enemy.set_meta(META_ELITE_MODIFIER, modifier)

	# Bridge for Commit 4: if BaseEnemy gains first-class fields, keep them in
	# sync without requiring this module to depend on the field existing now.
	if _has_property(enemy, META_IS_ELITE):
		enemy.set(META_IS_ELITE, true)
	if _has_property(enemy, META_ELITE_MODIFIER):
		enemy.set(META_ELITE_MODIFIER, modifier)

	return true


## Stable, deterministic seed derivation from the dungeon seed plus floor and
## room identity. Uses only strings/ints so no instance IDs or memory addresses
## can leak into the result.
static func _seed_for(floor_number: int, room_index: int, dungeon_seed: String) -> int:
	var seed_text := "%s|%s|%d|%d" % [dungeon_seed, SEED_SALT, floor_number, room_index]
	return seed_text.hash()


static func _pick_modifier(elite_rng: RandomNumberGenerator) -> String:
	var modifiers := EliteModifier.get_supported_modifiers()
	if modifiers.is_empty():
		return ""
	return modifiers[elite_rng.randi_range(0, modifiers.size() - 1)]


static func _is_already_elite(enemy: Node) -> bool:
	if enemy.get(META_IS_ELITE) == true:
		return true
	return enemy.has_meta(META_IS_ELITE) and enemy.get_meta(META_IS_ELITE) == true


static func _has_property(object: Object, property_name: String) -> bool:
	for property in object.get_property_list():
		if String(property.name) == property_name:
			return true
	return false
