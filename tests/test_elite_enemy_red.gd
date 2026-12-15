extends Node

## Elite Enemy System - RED acceptance tests (Commit 1).
## Run: godot --headless --path . res://tests/test_elite_enemy_red.tscn
##
## These tests intentionally fail until the Elite Enemy System is implemented in
## Commits 2-3. Missing production APIs are reported as assertion failures, never
## as parser or load errors.

const ELITE_SCRIPT_PATH := "res://Scene/Enemies/Elite/EliteSpawner.gd"
const SPAWNER_PATH := "res://Scene/Map/DungeonSpawner.gd"
const WORLD_SCENE = preload("res://world.tscn")
const DUNGEON = preload("res://Scene/Map/dungeon_generator.gd")
const FLOOR_BALANCE = preload("res://Scene/Balance/EnemyFloorBalance.gd")
const BALANCE = preload("res://Scene/BalanceConfig.gd")
const ORC_SCENE = preload("res://Scene/Enemies/Orc/orc.tscn")
const ARMORED_ORC_SCENE = preload("res://Scene/Enemies/Armored_orc/armored_orc.tscn")

const FORTIFIED := "FORTIFIED"
const SWIFT := "SWIFT"
const INVALID_MODIFIERS := ["", "fortified", "swift", "TOUGH", "ELITE", "FORTIFIED ", " SWIFT"]
const GRID_SEEDS := ["ELITE-GRID-A", "ELITE-GRID-B", "ALOALO1234"]
const DETERMINISM_SEEDS := [
	"ELITE-DET-A", "ELITE-DET-B", "ELITE-DET-C", "ELITE-DET-D",
	"ELITE-DET-E", "ELITE-DET-F", "ELITE-DET-G", "ELITE-DET-H"
]

class ManualDungeon extends "res://Scene/Map/dungeon_generator.gd":
	func _ready() -> void:
		pass

var _passed := 0
var _failed := 0
var _module_cache: Script = null
var _module_resolved := false
var _spawner_cache: Script = null

func _ready() -> void:
	print("\n==================================================================")
	print("[ELITE RED TESTS] Elite Enemy System acceptance coverage (Commit 1)")
	print("==================================================================")
	run.call_deferred()
	get_tree().create_timer(180.0).timeout.connect(_on_timeout)

func _on_timeout() -> void:
	printerr("[FAIL] Elite RED suite timed out")
	get_tree().quit(1)

func run() -> void:
	_test_group_a_floors_1_and_2()
	_test_group_a_floors_3_and_4()
	_test_group_a_floors_5_and_6()
	_test_group_a_floor_7_and_above()
	_test_group_a_only_combat_rooms()
	_test_group_a_boss_and_non_combat_rooms_rejected()
	_test_group_a_invalid_floors_never_spawn_elite()
	_test_group_a_generation_wires_planning()

	_test_group_b_one_elite_per_combat_room()
	_test_group_b_repeated_planning_does_not_duplicate()
	_test_group_b_apply_modifier_once()
	_test_group_b_spawn_integration_applies_assignments()

	_test_group_c_fortified_and_swift_valid()
	_test_group_c_undefined_modifiers_rejected()
	_test_group_c_invalid_modifier_has_no_side_effects()
	_test_group_c_modifier_math()

	_test_group_d_boss_excluded()
	_test_group_d_armored_orc_excluded_and_unchanged()
	_test_group_d_normal_enemy_unchanged()
	_test_group_d_balance_resources_unchanged()
	_test_group_d_planning_excludes_armored_orc()

	_test_group_e_same_seed_same_selection()
	_test_group_e_same_seed_reproduces_enemy()
	_test_group_e_dungeon_rng_untouched()
	_test_group_e_independent_of_unrelated_rng()

	_test_group_f_spawn_positions_and_counts_unchanged()
	_test_group_f_normal_spawn_entries_unchanged()
	_test_group_f_existing_spawn_invariants_hold()
	_test_group_f_dungeon_generation_unchanged()
	_test_group_f_normal_enemy_stats_unchanged()

	print("------------------------------------------------------------------")
	print("ELITE RED RESULTS: %d PASSED, %d FAILED" % [_passed, _failed])
	print("==================================================================\n")
	get_tree().quit(1 if _failed > 0 else 0)

# --- ASSERTION / API HELPERS ---

func _check(ok: bool, label: String, detail: String = "") -> void:
	var suffix := ""
	if not detail.is_empty():
		suffix = " - " + detail
	if ok:
		_passed += 1
		print("  [PASS] ", label, suffix)
	else:
		_failed += 1
		printerr("  [FAIL] ", label, suffix)

func _join_errors(errors: Array[String]) -> String:
	var parts := PackedStringArray()
	for error in errors:
		parts.append(error)
	return "; ".join(parts)

func _elite_module() -> Script:
	if not _module_resolved:
		_module_resolved = true
		if ResourceLoader.exists(ELITE_SCRIPT_PATH):
			_module_cache = load(ELITE_SCRIPT_PATH)
	return _module_cache

func _require_elite_method(method_name: String) -> Script:
	var module := _elite_module()
	if module == null:
		_check(false, "EliteSpawner module exists at %s (requires %s)" % [ELITE_SCRIPT_PATH, method_name])
		return null
	if not module.has_method(method_name):
		_check(false, "EliteSpawner.%s is implemented" % method_name)
		return null
	return module

func _spawner() -> Script:
	if _spawner_cache == null:
		_spawner_cache = load(SPAWNER_PATH)
	return _spawner_cache

func _require_plan_api() -> bool:
	var spawner := _spawner()
	if spawner == null or not spawner.has_method("plan_elite_assignments"):
		_check(false, "DungeonSpawner.plan_elite_assignments is implemented")
		return false
	return true

func _plan_elite(gen: TileMap) -> void:
	_spawner().call("plan_elite_assignments", gen)

func _has_property(object: Object, property_name: String) -> bool:
	for property in object.get_property_list():
		if String(property.name) == property_name:
			return true
	return false

func _assignment_state(gen: TileMap) -> Variant:
	for property in gen.get_property_list():
		if String(property.name) == "planned_elite_assignments":
			return gen.get("planned_elite_assignments")
	return null

# --- DUNGEON / ENEMY FIXTURES ---

func _make_dungeon(seed_text: String, floor_number: int, rooms: int = 16) -> TileMap:
	var world = WORLD_SCENE.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	gen.set_script(ManualDungeon)
	world.remove_child(gen)
	world.free()
	gen.map_seed = seed_text
	gen.num_rooms = rooms
	gen.current_level = floor_number
	gen.enable_combat_room_variants = true
	gen.generate_dungeon()
	return gen

func _spawn_orc(floor_number: int) -> Node:
	var orc = ORC_SCENE.instantiate()
	orc.combat_floor = floor_number
	add_child(orc)
	orc.set_physics_process(false)
	return orc

func _free_node(node: Node) -> void:
	if is_instance_valid(node):
		node.free()

# --- ELITE PLAN ORACLES ---

func _validate_assignments(gen: TileMap, assignments: Variant) -> String:
	if not (assignments is Array):
		return "planned_elite_assignments is missing or not an Array"
	var typed_assignments: Array = assignments
	if typed_assignments.size() != gen.generated_rooms.size():
		return "assignment count %d != room count %d" % [typed_assignments.size(), gen.generated_rooms.size()]
	for room_index in range(typed_assignments.size()):
		var entry: Variant = typed_assignments[room_index]
		if not (entry is Dictionary):
			return "room %d assignment is not a Dictionary" % room_index
		var assignment: Dictionary = entry
		if assignment.is_empty():
			continue
		if gen.room_types[room_index] != gen.RoomType.COMBAT:
			return "room %d is not a Combat Room (type=%d)" % [room_index, gen.room_types[room_index]]
		var spawn_index := int(assignment.get("spawn_index", -1))
		var room_spawns: Array = gen.planned_enemy_spawns[room_index] if room_index < gen.planned_enemy_spawns.size() else []
		if spawn_index < 0 or spawn_index >= room_spawns.size():
			return "room %d elite spawn_index %d outside 0..%d" % [room_index, spawn_index, room_spawns.size() - 1]
		var modifier := str(assignment.get("modifier", ""))
		if modifier != FORTIFIED and modifier != SWIFT:
			return "room %d has invalid elite modifier '%s'" % [room_index, modifier]
	return ""

func _count_elite_assignments(gen: TileMap) -> int:
	var assignments: Variant = _assignment_state(gen)
	if not (assignments is Array):
		return -1
	var count := 0
	for entry in assignments:
		if entry is Dictionary:
			var assignment: Dictionary = entry
			if not assignment.is_empty():
				count += 1
	return count

func _assignment_signature(gen: TileMap) -> Array:
	var signature: Array = []
	var assignments: Variant = _assignment_state(gen)
	if not (assignments is Array):
		return [null]
	for room_index in range(assignments.size()):
		var entry: Variant = assignments[room_index]
		if entry is Dictionary:
			var assignment: Dictionary = entry
			if not assignment.is_empty():
				signature.append([
					room_index,
					int(assignment.get("spawn_index", -1)),
					str(assignment.get("modifier", ""))
				])
	return signature

func _selection_signature(gen: TileMap) -> Array:
	var signature: Array = []
	var assignments: Variant = _assignment_state(gen)
	if not (assignments is Array):
		return [null]
	for room_index in range(assignments.size()):
		var entry: Variant = assignments[room_index]
		if not (entry is Dictionary):
			continue
		var assignment: Dictionary = entry
		if assignment.is_empty():
			continue
		var spawn_index := int(assignment.get("spawn_index", -1))
		var cell := Vector2i(-9999, -9999)
		var enemy_index := -1
		var loot_seed := 0
		if room_index < gen.planned_enemy_spawns.size() and spawn_index >= 0 and spawn_index < gen.planned_enemy_spawns[room_index].size():
			var spawn: Dictionary = gen.planned_enemy_spawns[room_index][spawn_index]
			cell = spawn.get("cell", cell)
			enemy_index = int(spawn.get("enemy_idx", enemy_index))
			loot_seed = int(spawn.get("loot_seed", loot_seed))
		signature.append([
			room_index, spawn_index, cell, enemy_index, loot_seed,
			str(assignment.get("modifier", ""))
		])
	return signature

func _spawn_plan_signature(gen: TileMap) -> String:
	return str(gen.planned_enemy_spawns)

func _total_spawns(gen: TileMap) -> int:
	var total := 0
	for room_spawns in gen.planned_enemy_spawns:
		total += room_spawns.size()
	return total

func _spawn_plan_invariants(gen: TileMap) -> String:
	for room_index in range(gen.generated_rooms.size()):
		var room_spawns: Array = gen.planned_enemy_spawns[room_index]
		if gen.room_types[room_index] != gen.RoomType.COMBAT:
			if not room_spawns.is_empty():
				return "non-combat room %d has %d planned spawns" % [room_index, room_spawns.size()]
			continue
		var used: Dictionary = {}
		for spawn in room_spawns:
			if not (spawn is Dictionary):
				return "room %d has a non-Dictionary spawn" % room_index
			var info: Dictionary = spawn
			var cell: Vector2i = info.get("cell", Vector2i(-9999, -9999))
			if used.has(cell):
				return "room %d duplicates spawn cell %s" % [room_index, str(cell)]
			used[cell] = true
			if not gen.is_valid_entity_spawn_cell(cell):
				return "room %d has invalid spawn cell %s" % [room_index, str(cell)]
			if not info.has("enemy_idx") or not info.has("loot_seed"):
				return "room %d spawn lacks enemy_idx/loot_seed" % room_index
	return ""

# --- GROUP A - SPAWN ELIGIBILITY ---

func _test_group_a_floors_1_and_2() -> void:
	var module := _require_elite_method("spawn_chance_for_floor")
	if module == null:
		return
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 1)), 0.05), "A1: floor 1 elite chance is 5%")
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 2)), 0.05), "A2: floor 2 elite chance is 5%")

func _test_group_a_floors_3_and_4() -> void:
	var module := _require_elite_method("spawn_chance_for_floor")
	if module == null:
		return
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 3)), 0.10), "A3: floor 3 elite chance is 10%")
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 4)), 0.10), "A4: floor 4 elite chance is 10%")

func _test_group_a_floors_5_and_6() -> void:
	var module := _require_elite_method("spawn_chance_for_floor")
	if module == null:
		return
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 5)), 0.15), "A5: floor 5 elite chance is 15%")
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 6)), 0.15), "A6: floor 6 elite chance is 15%")

func _test_group_a_floor_7_and_above() -> void:
	var module := _require_elite_method("spawn_chance_for_floor")
	if module == null:
		return
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 7)), 0.20), "A7: floor 7 elite chance is 20%")
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 8)), 0.20), "A8: floor 8 elite chance is 20%")
	_check(is_equal_approx(float(module.call("spawn_chance_for_floor", 20)), 0.25), "A9: floor 20 elite chance is 25%")

func _test_group_a_only_combat_rooms() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 5, 7]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			_plan_elite(gen)
			var assignments: Variant = _assignment_state(gen)
			var validation := _validate_assignments(gen, assignments)
			if not validation.is_empty():
				errors.append("%s f%d: %s" % [seed_text, floor_number, validation])
			if assignments is Array:
				for room_index in range(assignments.size()):
					var entry: Variant = assignments[room_index]
					if entry is Dictionary:
						var assignment: Dictionary = entry
						if not assignment.is_empty() and gen.room_types[room_index] != gen.RoomType.COMBAT:
							errors.append("%s f%d room %d is not COMBAT" % [seed_text, floor_number, room_index])
			_free_node(gen)
	_check(errors.is_empty(), "A10: elite assignments only target Combat Rooms", _join_errors(errors))

func _test_group_a_boss_and_non_combat_rooms_rejected() -> void:
	var module := _require_elite_method("select_elite_for_room")
	if module == null:
		return
	var eligible_spawn_indices := [0]
	var room_types := {
		"START": DUNGEON.RoomType.START,
		"TREASURE": DUNGEON.RoomType.TREASURE,
		"BOSS": DUNGEON.RoomType.BOSS
	}
	for room_label in room_types:
		var result: Variant = module.call(
			"select_elite_for_room", int(room_types[room_label]), 7, 3,
			"ELITE-ROOM-TYPE", eligible_spawn_indices
		)
		var is_empty := false
		if result is Dictionary:
			var typed_result: Dictionary = result
			is_empty = typed_result.is_empty()
		_check(is_empty, "A11: %s room never selects an elite" % room_label)
	var early_combat: Variant = module.call(
		"select_elite_for_room", int(DUNGEON.RoomType.COMBAT), 0, 3,
		"ELITE-ROOM-TYPE", eligible_spawn_indices
	)
	var early_is_empty := false
	if early_combat is Dictionary:
		var typed_early: Dictionary = early_combat
		early_is_empty = typed_early.is_empty()
	_check(early_is_empty, "A12: Combat Room below floor 1 never selects an elite")
	var no_eligible: Variant = module.call(
		"select_elite_for_room", int(DUNGEON.RoomType.COMBAT), 7, 3,
		"ELITE-ROOM-TYPE", []
	)
	var no_eligible_is_empty := false
	if no_eligible is Dictionary:
		var typed_none: Dictionary = no_eligible
		no_eligible_is_empty = typed_none.is_empty()
	_check(no_eligible_is_empty, "A14: a room with no eligible spawns never selects an elite")

func _test_group_a_invalid_floors_never_spawn_elite() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [-1, 0]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			_plan_elite(gen)
			var assignments: Variant = _assignment_state(gen)
			var validation := _validate_assignments(gen, assignments)
			if not validation.is_empty():
				errors.append("%s f%d: %s" % [seed_text, floor_number, validation])
			var elite_count := _count_elite_assignments(gen)
			if elite_count != 0:
				errors.append("%s f%d: %d elites" % [seed_text, floor_number, elite_count])
			_free_node(gen)
	_check(errors.is_empty(), "A13: floors below 1 never contain an elite", _join_errors(errors))

func _test_group_a_generation_wires_planning() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 16)
		var assignments: Variant = _assignment_state(gen)
		if not (assignments is Array):
			errors.append("%s: generate_dungeon did not populate planned_elite_assignments" % seed_text)
		else:
			var validation := _validate_assignments(gen, assignments)
			if not validation.is_empty():
				errors.append("%s: %s" % [seed_text, validation])
		_free_node(gen)
	_check(
		errors.is_empty(),
		"A15: generate_dungeon wires elite planning automatically",
		_join_errors(errors)
	)

# --- GROUP B - ELITE LIMIT ---

func _test_group_b_one_elite_per_combat_room() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 4, 5, 6, 7, 8]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			_plan_elite(gen)
			var assignments: Variant = _assignment_state(gen)
			var validation := _validate_assignments(gen, assignments)
			if not validation.is_empty():
				errors.append("%s f%d: %s" % [seed_text, floor_number, validation])
			var elite_count := _count_elite_assignments(gen)
			var combat_rooms := 0
			for room_index in range(gen.generated_rooms.size()):
				if gen.room_types[room_index] == gen.RoomType.COMBAT:
					combat_rooms += 1
			if elite_count > combat_rooms:
				errors.append("%s f%d: %d elites > %d combat rooms" % [seed_text, floor_number, elite_count, combat_rooms])
			_free_node(gen)
	_check(errors.is_empty(), "B1: every Combat Room has at most one elite", _join_errors(errors))

func _test_group_b_repeated_planning_does_not_duplicate() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 24)
		var spawn_before := _spawn_plan_signature(gen)
		_plan_elite(gen)
		var first_assignment := str(_assignment_signature(gen))
		var first_selection := str(_selection_signature(gen))
		var first_count := _count_elite_assignments(gen)
		_plan_elite(gen)
		_plan_elite(gen)
		if str(_assignment_signature(gen)) != first_assignment:
			errors.append("%s assignment changed on repeat" % seed_text)
		if str(_selection_signature(gen)) != first_selection:
			errors.append("%s selected enemy changed on repeat" % seed_text)
		if _count_elite_assignments(gen) != first_count:
			errors.append("%s elite count changed on repeat" % seed_text)
		if _spawn_plan_signature(gen) != spawn_before:
			errors.append("%s spawn plan mutated on repeat" % seed_text)
		_free_node(gen)
	_check(errors.is_empty(), "B2: repeated planning is idempotent and never duplicates an elite", _join_errors(errors))

func _test_group_b_apply_modifier_once() -> void:
	var module := _require_elite_method("apply_modifier")
	if module == null:
		return
	var orc := _spawn_orc(1)
	_check(
		_has_property(orc, "is_elite") and _has_property(orc, "elite_modifier"),
		"B3: BaseEnemy exposes is_elite and elite_modifier"
	)
	var original_speed: float = orc.speed
	var original_damage: int = orc.damage
	var original_range: float = orc.attack_range
	var first := bool(module.call("apply_modifier", orc, FORTIFIED))
	var fortified_max: int = orc.max_hp
	_check(first, "B4: first FORTIFIED application succeeds")
	_check(
		orc.get("is_elite") == true and str(orc.get("elite_modifier")) == FORTIFIED,
		"B5: elite state records FORTIFIED"
	)
	_check(
		orc.hp == fortified_max and orc.max_hp > 0 and is_equal_approx(orc.speed, original_speed),
		"B6: FORTIFIED changes HP only"
	)
	var second := bool(module.call("apply_modifier", orc, FORTIFIED))
	_check(
		not second and orc.max_hp == fortified_max and orc.hp == fortified_max,
		"B7: repeated FORTIFIED is rejected without stacking"
	)
	var third := bool(module.call("apply_modifier", orc, SWIFT))
	_check(
		not third and orc.max_hp == fortified_max and is_equal_approx(orc.speed, original_speed),
		"B8: a second modifier is rejected"
	)
	_check(
		orc.damage == original_damage and is_equal_approx(orc.attack_range, original_range),
		"B9: elite conversion does not change damage or range"
	)
	var can_module := _require_elite_method("can_be_elite")
	if can_module != null:
		_check(
			not bool(can_module.call("can_be_elite", orc)),
			"B12: an already-elite enemy is not eligible"
		)
	_free_node(orc)

func _test_group_b_spawn_integration_applies_assignments() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in ["ELITE-SPAWN-A", "ELITE-SPAWN-B"]:
		var gen := _make_dungeon(seed_text, 7, 16)
		_plan_elite(gen)
		var assignments: Variant = _assignment_state(gen)
		if not (assignments is Array):
			errors.append("%s: planned_elite_assignments missing" % seed_text)
			_free_node(gen)
			continue
		var typed_assignments: Array = assignments
		var target_room := -1
		var target_spawn := -1
		for room_index in range(typed_assignments.size()):
			if gen.room_types[room_index] != gen.RoomType.COMBAT:
				continue
			var room_spawns: Array = gen.planned_enemy_spawns[room_index]
			for spawn_index in range(room_spawns.size()):
				var spawn: Dictionary = room_spawns[spawn_index]
				var enemy_idx := int(spawn.get("enemy_idx", -1))
				if enemy_idx < 0 or enemy_idx >= gen.enemy_scenes.size():
					continue
				if gen.enemy_scenes[enemy_idx].resource_path == ARMORED_ORC_SCENE.resource_path:
					continue
				target_room = room_index
				target_spawn = spawn_index
				break
			if target_room >= 0:
				break
		if target_room < 0:
			errors.append("%s: no Combat Room with an eligible planned spawn" % seed_text)
			_free_node(gen)
			continue
		# Inject one deterministic assignment so this test checks spawn wiring,
		# not the random selection outcome.
		var target_modifier := FORTIFIED if seed_text == "ELITE-SPAWN-A" else SWIFT
		for room_index in range(typed_assignments.size()):
			typed_assignments[room_index] = {}
		typed_assignments[target_room] = {"spawn_index": target_spawn, "modifier": target_modifier}
		add_child(gen)
		_spawner().call("spawn_entities", gen)
		for room_index in range(typed_assignments.size()):
			if gen.room_types[room_index] != gen.RoomType.COMBAT:
				continue
			var manager = gen.room_managers.get(room_index)
			if manager == null:
				errors.append("%s room %d: missing room manager" % [seed_text, room_index])
				continue
			var room_spawns: Array = gen.planned_enemy_spawns[room_index]
			if manager.enemies.size() != room_spawns.size():
				errors.append(
					"%s room %d: spawned %d != planned %d" % [seed_text, room_index, manager.enemies.size(), room_spawns.size()]
				)
				continue
			for spawn_index in range(manager.enemies.size()):
				var enemy = manager.enemies[spawn_index]
				if not _has_property(enemy, "is_elite") or not _has_property(enemy, "elite_modifier"):
					errors.append(
						"%s room %d spawn %d: BaseEnemy lacks elite fields" % [seed_text, room_index, spawn_index]
					)
					continue
				var is_elite: bool = enemy.get("is_elite") == true
				var modifier := str(enemy.get("elite_modifier"))
				if room_index == target_room and spawn_index == target_spawn:
					if not is_elite:
						errors.append(
							"%s room %d spawn %d: injected elite is not elite" % [seed_text, room_index, spawn_index]
						)
					if modifier != target_modifier:
						errors.append(
							"%s room %d spawn %d: modifier '%s' != '%s'" % [seed_text, room_index, spawn_index, modifier, target_modifier]
						)
					var cfg: Dictionary = BALANCE.get_enemy_stats(str(enemy.get("enemy_balance_id")))
					var base_hp: int = FLOOR_BALANCE.health(int(cfg.get("hp", 0)), 7)
					var base_speed: float = float(cfg.get("speed", 0.0))
					if target_modifier == FORTIFIED:
						var expected_hp := roundi(float(base_hp) * 1.4)
						if enemy.max_hp != expected_hp or enemy.hp != expected_hp:
							errors.append(
								"%s room %d spawn %d: FORTIFIED HP %d/%d != %d" % [
									seed_text, room_index, spawn_index, enemy.hp, enemy.max_hp, expected_hp
								]
							)
						if not is_equal_approx(float(enemy.speed), base_speed):
							errors.append(
								"%s room %d spawn %d: FORTIFIED changed speed" % [seed_text, room_index, spawn_index]
							)
					else:
						if not is_equal_approx(float(enemy.speed), base_speed * 1.25):
							errors.append(
								"%s room %d spawn %d: SWIFT speed %.3f != %.3f" % [
									seed_text, room_index, spawn_index, enemy.speed, base_speed * 1.25
								]
							)
						if enemy.max_hp != base_hp or enemy.hp != base_hp:
							errors.append(
								"%s room %d spawn %d: SWIFT changed HP" % [seed_text, room_index, spawn_index]
							)
				else:
					if is_elite:
						errors.append(
							"%s room %d spawn %d: unexpected elite" % [seed_text, room_index, spawn_index]
						)
					if not modifier.is_empty():
						errors.append(
							"%s room %d spawn %d: unexpected modifier '%s'" % [seed_text, room_index, spawn_index, modifier]
						)
		if gen.the_player != null:
			gen.the_player.set_physics_process(false)
		_free_node(gen)
	_check(
		errors.is_empty(),
		"B10: spawn_entities applies exactly the injected elite assignments",
		_join_errors(errors)
	)

# --- GROUP C - MODIFIER VALIDATION ---

func _test_group_c_fortified_and_swift_valid() -> void:
	var module := _require_elite_method("is_valid_modifier")
	if module == null:
		return
	_check(bool(module.call("is_valid_modifier", FORTIFIED)), "C1: FORTIFIED is a valid modifier")
	_check(bool(module.call("is_valid_modifier", SWIFT)), "C2: SWIFT is a valid modifier")

func _test_group_c_undefined_modifiers_rejected() -> void:
	var module := _require_elite_method("is_valid_modifier")
	if module == null:
		return
	var errors: Array[String] = []
	for invalid in INVALID_MODIFIERS:
		if bool(module.call("is_valid_modifier", invalid)):
			errors.append("accepted '%s'" % invalid)
	_check(errors.is_empty(), "C3: undefined or inexact modifiers are rejected", _join_errors(errors))

func _test_group_c_invalid_modifier_has_no_side_effects() -> void:
	var module := _require_elite_method("apply_modifier")
	if module == null:
		return
	var orc := _spawn_orc(1)
	var before := [orc.hp, orc.max_hp, orc.speed, orc.damage, orc.attack_range]
	var applied := bool(module.call("apply_modifier", orc, "TOUGH"))
	var after := [orc.hp, orc.max_hp, orc.speed, orc.damage, orc.attack_range]
	_check(
		not applied and str(before) == str(after),
		"C4: an undefined modifier is rejected without stat changes"
	)
	_check(orc.get("is_elite") != true, "C5: an undefined modifier leaves is_elite false")
	_free_node(orc)

func _test_group_c_modifier_math() -> void:
	var module := _require_elite_method("apply_modifier")
	if module == null:
		return
	var fortified := _spawn_orc(1)
	var base_hp: int = fortified.max_hp
	var base_speed: float = fortified.speed
	var fortified_ok := bool(module.call("apply_modifier", fortified, FORTIFIED))
	_check(
		fortified_ok and fortified.max_hp == roundi(float(base_hp) * 1.4) and fortified.hp == fortified.max_hp,
		"C6: FORTIFIED adds exactly 40% Max HP",
		"base=%d actual=%d" % [base_hp, fortified.max_hp]
	)
	_check(
		is_equal_approx(fortified.speed, base_speed),
		"C7: FORTIFIED leaves move speed unchanged"
	)
	_free_node(fortified)
	var swift := _spawn_orc(1)
	var swift_hp: int = swift.max_hp
	var swift_ok := bool(module.call("apply_modifier", swift, SWIFT))
	_check(
		swift_ok and is_equal_approx(swift.speed, base_speed * 1.25),
		"C8: SWIFT adds exactly 25% move speed",
		"base=%.3f actual=%.3f" % [base_speed, swift.speed]
	)
	_check(
		swift.max_hp == swift_hp and swift.hp == swift_hp,
		"C9: SWIFT leaves HP unchanged"
	)
	_free_node(swift)

# --- GROUP D - ENEMY EXCLUSION ---

func _test_group_d_boss_excluded() -> void:
	var can_module := _require_elite_method("can_be_elite")
	if can_module == null:
		return
	var apply_module := _require_elite_method("apply_modifier")
	if apply_module == null:
		return
	var boss := Node2D.new()
	boss.name = "BossStandIn"
	boss.add_to_group("boss")
	add_child(boss)
	_check(not bool(can_module.call("can_be_elite", boss)), "D1: a boss-group enemy is not eligible")
	_check(
		not bool(apply_module.call("apply_modifier", boss, FORTIFIED)),
		"D2: an elite modifier is rejected for bosses"
	)
	_free_node(boss)

func _test_group_d_armored_orc_excluded_and_unchanged() -> void:
	var can_module := _require_elite_method("can_be_elite")
	if can_module == null:
		return
	var apply_module := _require_elite_method("apply_modifier")
	if apply_module == null:
		return
	var armored = ARMORED_ORC_SCENE.instantiate()
	armored.combat_floor = 4
	add_child(armored)
	armored.set_physics_process(false)
	var cfg: Dictionary = BALANCE.get_enemy_stats("armored_orc")
	var expected_hp: int = FLOOR_BALANCE.health(int(cfg.get("hp", 0)), 4)
	var expected_rage: int = int(cfg.get("rage_damage", 0)) + FLOOR_BALANCE.damage_bonus(4)
	var before := [
		armored.hp, armored.max_hp, armored.speed, armored.damage,
		armored.current_armor, armored.rage_damage
	]
	_check(
		armored.hp == expected_hp and armored.max_hp == expected_hp,
		"D3: Armored Orc keeps floor-scaled HP"
	)
	_check(armored.current_armor == int(cfg.get("armor", 0)), "D4: Armored Orc keeps armor")
	_check(armored.rage_damage == expected_rage, "D5: Armored Orc keeps rage damage")
	_check(not bool(can_module.call("can_be_elite", armored)), "D6: Armored Orc is excluded from elite selection")
	var applied := bool(apply_module.call("apply_modifier", armored, FORTIFIED))
	var after := [
		armored.hp, armored.max_hp, armored.speed, armored.damage,
		armored.current_armor, armored.rage_damage
	]
	_check(
		not applied and str(before) == str(after),
		"D7: elite modifiers cannot change Armored Orc"
	)
	_free_node(armored)

func _test_group_d_normal_enemy_unchanged() -> void:
	var module := _require_elite_method("can_be_elite")
	if module == null:
		return
	var orc := _spawn_orc(5)
	var cfg: Dictionary = BALANCE.get_enemy_stats("orc")
	var expected_hp: int = FLOOR_BALANCE.health(int(cfg.get("hp", 0)), 5)
	var expected_damage: int = int(cfg.get("damage", 0)) + FLOOR_BALANCE.damage_bonus(5)
	_check(
		orc.hp == expected_hp and orc.max_hp == expected_hp,
		"D8: a normal enemy keeps floor-scaled HP"
	)
	_check(
		is_equal_approx(orc.speed, float(cfg.get("speed", 0.0))),
		"D9: a normal enemy keeps move speed"
	)
	_check(
		orc.damage == expected_damage and is_equal_approx(orc.attack_range, float(cfg.get("attack_range", 0.0))),
		"D10: a normal enemy keeps damage and range"
	)
	_check(orc.get("is_elite") != true, "D11: a normal enemy is not elite")
	_check(bool(module.call("can_be_elite", orc)), "D12: a regular Orc is eligible")
	_free_node(orc)

func _test_group_d_balance_resources_unchanged() -> void:
	var before := {}
	for enemy_id in ["orc", "armored_orc", "skeleton", "skeleton_archer", "vampire", "werewolf"]:
		before[enemy_id] = BALANCE.get_enemy_resource(enemy_id).to_dictionary()
	var module := _require_elite_method("apply_modifier")
	if module == null:
		return
	if _require_plan_api():
		var gen := _make_dungeon("ELITE-RESOURCE", 7, 16)
		_plan_elite(gen)
		_free_node(gen)
	var orc := _spawn_orc(3)
	module.call("apply_modifier", orc, SWIFT)
	_free_node(orc)
	var changed: Array[String] = []
	for enemy_id in before:
		var after: Dictionary = BALANCE.get_enemy_resource(enemy_id).to_dictionary()
		if str(after) != str(before[enemy_id]):
			changed.append(enemy_id)
	_check(changed.is_empty(), "D13: BalanceConfig enemy resources are never mutated", _join_errors(changed))

func _test_group_d_planning_excludes_armored_orc() -> void:
	if not _require_plan_api():
		return
	var armored_path: String = ARMORED_ORC_SCENE.resource_path
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 5, 7, 9]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			_plan_elite(gen)
			var assignments: Variant = _assignment_state(gen)
			if not (assignments is Array):
				errors.append("%s f%d: planned_elite_assignments missing" % [seed_text, floor_number])
				_free_node(gen)
				continue
			var typed_assignments: Array = assignments
			for room_index in range(typed_assignments.size()):
				var entry: Variant = typed_assignments[room_index]
				if not (entry is Dictionary):
					continue
				var assignment: Dictionary = entry
				if assignment.is_empty():
					continue
				var spawn_index := int(assignment.get("spawn_index", -1))
				if room_index >= gen.planned_enemy_spawns.size() or spawn_index < 0 or spawn_index >= gen.planned_enemy_spawns[room_index].size():
					errors.append(
						"%s f%d room %d: spawn_index %d out of range" % [seed_text, floor_number, room_index, spawn_index]
					)
					continue
				var spawn: Dictionary = gen.planned_enemy_spawns[room_index][spawn_index]
				var enemy_idx := int(spawn.get("enemy_idx", -1))
				if enemy_idx < 0 or enemy_idx >= gen.enemy_scenes.size():
					errors.append(
						"%s f%d room %d: enemy_idx %d out of range" % [seed_text, floor_number, room_index, enemy_idx]
					)
					continue
				if gen.enemy_scenes[enemy_idx].resource_path == armored_path:
					errors.append(
						"%s f%d room %d spawn %d selected Armored Orc" % [seed_text, floor_number, room_index, spawn_index]
					)
			_free_node(gen)
	var filter_gen := _make_dungeon("ELITE-ARMORED-ONLY", 7, 16)
	var armored_index := -1
	for enemy_index in range(filter_gen.enemy_scenes.size()):
		if filter_gen.enemy_scenes[enemy_index].resource_path == armored_path:
			armored_index = enemy_index
			break
	if armored_index < 0:
		errors.append("Armored Orc scene missing from gen.enemy_scenes")
	else:
		var armored_room := -1
		for room_index in range(filter_gen.room_types.size()):
			if filter_gen.room_types[room_index] != filter_gen.RoomType.COMBAT:
				continue
			if filter_gen.planned_enemy_spawns[room_index].is_empty():
				continue
			armored_room = room_index
			break
		if armored_room < 0:
			errors.append("no Combat Room available for the Armored Orc filter check")
		else:
			var original_cell: Vector2i = filter_gen.planned_enemy_spawns[armored_room][0]["cell"]
			filter_gen.planned_enemy_spawns[armored_room] = [{
				"cell": original_cell,
				"enemy_idx": armored_index,
				"loot_seed": 123
			}]
			_plan_elite(filter_gen)
			var filter_assignments: Variant = _assignment_state(filter_gen)
			if not (filter_assignments is Array) or armored_room >= filter_assignments.size():
				errors.append("Armored Orc filter check did not produce an assignment array")
			else:
				var armored_entry: Variant = filter_assignments[armored_room]
				if not (armored_entry is Dictionary):
					errors.append("an Armored Orc-only room assignment is not a Dictionary")
				else:
					var armored_assignment: Dictionary = armored_entry
					if not armored_assignment.is_empty():
						errors.append("an Armored Orc-only room received an elite assignment")
	_free_node(filter_gen)
	_check(errors.is_empty(), "D14: planning never selects an Armored Orc spawn", _join_errors(errors))

# --- GROUP E - DETERMINISTIC SELECTION ---

func _test_group_e_same_seed_same_selection() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	var observed := 0
	for seed_text in DETERMINISM_SEEDS:
		var first := _make_dungeon(seed_text, 7, 24)
		var second := _make_dungeon(seed_text, 7, 24)
		_plan_elite(first)
		_plan_elite(second)
		if str(_assignment_signature(first)) != str(_assignment_signature(second)):
			errors.append("%s assignment mismatch" % seed_text)
		observed += _count_elite_assignments(first)
		_free_node(first)
		_free_node(second)
	_check(errors.is_empty(), "E1: the same seed reproduces the same elite assignment", _join_errors(errors))
	_check(
		observed > 0,
		"E2: the deterministic fixture produced at least one elite",
		"observed=%d across %d seeds" % [observed, DETERMINISM_SEEDS.size()]
	)

func _test_group_e_same_seed_reproduces_enemy() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in DETERMINISM_SEEDS:
		var first := _make_dungeon(seed_text, 7, 24)
		var second := _make_dungeon(seed_text, 7, 24)
		_plan_elite(first)
		_plan_elite(second)
		if str(_selection_signature(first)) != str(_selection_signature(second)):
			errors.append(seed_text)
		_free_node(first)
		_free_node(second)
	_check(
		errors.is_empty(),
		"E3: the same seed reproduces the selected enemy cell/enemy/loot/modifier",
		_join_errors(errors)
	)

func _test_group_e_dungeon_rng_untouched() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 16)
		var state_before: int = gen.rng.state
		var seed_before: int = gen.rng.seed
		var spawns_before := _spawn_plan_signature(gen)
		_plan_elite(gen)
		if gen.rng.state != state_before:
			errors.append("%s rng.state changed" % seed_text)
		if gen.rng.seed != seed_before:
			errors.append("%s rng.seed changed" % seed_text)
		if _spawn_plan_signature(gen) != spawns_before:
			errors.append("%s planned spawns changed" % seed_text)
		_free_node(gen)
	_check(
		errors.is_empty(),
		"E4: elite planning leaves the dungeon RNG and spawn plan untouched",
		_join_errors(errors)
	)

func _test_group_e_independent_of_unrelated_rng() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var first := _make_dungeon(seed_text, 7, 16)
		var second := _make_dungeon(seed_text, 7, 16)
		for i in range(17):
			first.rng.randi()
		_plan_elite(first)
		_plan_elite(second)
		if str(_selection_signature(first)) != str(_selection_signature(second)):
			errors.append("%s selection depends on unrelated RNG" % seed_text)
		_free_node(first)
		_free_node(second)
	_check(
		errors.is_empty(),
		"E5: unrelated dungeon RNG calls do not affect elite selection",
		_join_errors(errors)
	)

# --- GROUP F - SPAWN REGRESSION ---

func _test_group_f_spawn_positions_and_counts_unchanged() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 5, 7]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			var plan_before := _spawn_plan_signature(gen)
			var count_before := _total_spawns(gen)
			_plan_elite(gen)
			if _spawn_plan_signature(gen) != plan_before:
				errors.append("%s f%d spawn plan changed" % [seed_text, floor_number])
			if _total_spawns(gen) != count_before:
				errors.append("%s f%d spawn count changed" % [seed_text, floor_number])
			_free_node(gen)
	_check(
		errors.is_empty(),
		"F1: elite planning never relocates, adds, or removes spawns",
		_join_errors(errors)
	)

func _test_group_f_normal_spawn_entries_unchanged() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 24)
		_plan_elite(gen)
		for room_index in range(gen.planned_enemy_spawns.size()):
			var room_spawns: Array = gen.planned_enemy_spawns[room_index]
			for spawn_index in range(room_spawns.size()):
				var spawn: Dictionary = room_spawns[spawn_index]
				if not spawn.has("cell") or not spawn.has("enemy_idx") or not spawn.has("loot_seed"):
					errors.append("%s room %d spawn %d missing base keys" % [seed_text, room_index, spawn_index])
				for extra_key in spawn.keys():
					if extra_key not in ["cell", "enemy_idx", "loot_seed"]:
						errors.append(
							"%s room %d spawn %d gained key %s" % [seed_text, room_index, spawn_index, str(extra_key)]
						)
		_free_node(gen)
	_check(
		errors.is_empty(),
		"F2: planned spawn dictionaries keep their original shape",
		_join_errors(errors)
	)

func _test_group_f_existing_spawn_invariants_hold() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [1, 3, 5, 7]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			var error := _spawn_plan_invariants(gen)
			if not error.is_empty():
				errors.append("%s f%d: %s" % [seed_text, floor_number, error])
			_free_node(gen)
	_check(
		errors.is_empty(),
		"F3: existing spawn validity, unique-cell, and count invariants still hold",
		_join_errors(errors)
	)

func _test_group_f_dungeon_generation_unchanged() -> void:
	if not _require_plan_api():
		return
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 16)
		var rooms_before := str(gen.generated_rooms)
		var positions_before := str(gen.room_positions)
		var types_before := str(gen.room_types)
		var edges_before := str(gen.edges)
		var traps_before := str(gen.reserved_trap_positions)
		_plan_elite(gen)
		if str(gen.generated_rooms) != rooms_before:
			errors.append("%s rooms changed" % seed_text)
		if str(gen.room_positions) != positions_before:
			errors.append("%s positions changed" % seed_text)
		if str(gen.room_types) != types_before:
			errors.append("%s types changed" % seed_text)
		if str(gen.edges) != edges_before:
			errors.append("%s edges changed" % seed_text)
		if str(gen.reserved_trap_positions) != traps_before:
			errors.append("%s traps changed" % seed_text)
		_free_node(gen)
	_check(
		errors.is_empty(),
		"F4: elite planning does not alter dungeon layout, traps, or room types",
		_join_errors(errors)
	)

func _test_group_f_normal_enemy_stats_unchanged() -> void:
	var module := _require_elite_method("apply_modifier")
	if module == null:
		return
	var elite := _spawn_orc(1)
	module.call("apply_modifier", elite, FORTIFIED)
	_free_node(elite)
	var normal := _spawn_orc(1)
	var cfg: Dictionary = BALANCE.get_enemy_stats("orc")
	var expected_hp: int = FLOOR_BALANCE.health(int(cfg.get("hp", 0)), 1)
	_check(
		normal.hp == expected_hp and normal.max_hp == expected_hp,
		"F5: a separate normal enemy keeps base HP"
	)
	_check(
		is_equal_approx(normal.speed, float(cfg.get("speed", 0.0))),
		"F6: a separate normal enemy keeps base speed"
	)
	_check(normal.get("is_elite") != true, "F7: the normal enemy is not accidentally elite")
	_free_node(normal)
