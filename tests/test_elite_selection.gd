extends Node

## Elite enemy deterministic selection tests (Commit 3).
## Run: godot --headless --path . res://tests/test_elite_selection.tscn
##
## Covers the Commit 3 contract only: floor probability, room/enemy eligibility,
## one-elite limit, independent deterministic RNG, and spawn-plan regression.
## Stat application and BaseEnemy elite fields belong to Commit 4 and are not
## asserted here.

const ELITE_PATH := "res://Scene/Enemies/Elite/EliteSpawner.gd"
const SPAWNER_PATH := "res://Scene/Map/DungeonSpawner.gd"
const WORLD_SCENE = preload("res://world.tscn")
const DUNGEON = preload("res://Scene/Map/dungeon_generator.gd")
const ORC_SCENE = preload("res://Scene/Enemies/Orc/orc.tscn")
const ARMORED_ORC_SCENE = preload("res://Scene/Enemies/Armored_orc/armored_orc.tscn")

const FORTIFIED := "FORTIFIED"
const SWIFT := "SWIFT"
const GRID_SEEDS := ["ELITE-SEL-A", "ELITE-SEL-B", "ELITE-SEL-C"]
const DET_SEEDS := ["ELITE-DET-A", "ELITE-DET-B", "ELITE-DET-C", "ELITE-DET-D"]

class ManualDungeon extends "res://Scene/Map/dungeon_generator.gd":
	func _ready() -> void:
		pass

var _passed := 0
var _failed := 0
var _elite: Script = null
var _spawner: Script = null


func _ready() -> void:
	print("\n==================================================================")
	print("[ELITE SELECTION TESTS] Deterministic elite spawn selection (Commit 3)")
	print("==================================================================")
	run.call_deferred()
	get_tree().create_timer(240.0).timeout.connect(_on_timeout)


func _on_timeout() -> void:
	printerr("[FAIL] Elite selection suite timed out")
	get_tree().quit(1)


func run() -> void:
	_elite = load(ELITE_PATH)
	_spawner = load(SPAWNER_PATH)
	if _elite == null or _spawner == null:
		_check(false, "EliteSpawner and DungeonSpawner modules load")
		_finish()
		return

	_test_a_floor_chance_table()
	_test_commit8_boundaries()
	_test_selection_distribution()
	_test_a_planning_only_combat_rooms()
	_test_a_early_floor_generation()

	_test_b_combat_room_can_select()
	_test_b_non_combat_rooms_rejected()
	_test_b_invalid_floors_rejected()
	_test_b_empty_room_rejected()

	_test_c_one_elite_per_room()
	_test_c_repeated_planning_idempotent()
	_test_c_apply_modifier_once()
	_test_c_invalid_modifier_has_no_side_effects()

	_test_d_boss_excluded()
	_test_d_armored_orc_excluded()
	_test_d_normal_enemy_eligible()
	_test_d_scene_eligibility()
	_test_d_planning_excludes_armored_orc()

	_test_e_same_seed_same_selection()
	_test_e_same_room_identity()
	_test_e_unrelated_dungeon_rng_isolated()
	_test_e_dungeon_rng_untouched()

	_test_f_planning_preserves_spawn_plan()
	_test_f_planning_preserves_dungeon()
	_test_f_spawn_positions_counts_and_order()
	_test_f_spawn_metadata_matches_plan()

	_finish()


func _finish() -> void:
	print("------------------------------------------------------------------")
	print("ELITE SELECTION RESULTS: %d PASSED, %d FAILED" % [_passed, _failed])
	print("==================================================================\n")
	get_tree().quit(1 if _failed > 0 else 0)


## Fixed corpus: 10,000 room identities for EACH boundary floor. Six-sigma
## binomial bands are deliberately conservative; no global RNG or random seeds.
func _test_selection_distribution() -> void:
	const SAMPLES := 10000
	for floor_number in [-1, 0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 12, 20]:
		var eligible: Array = [2, 5, 9]
		var selected := 0
		var fortified := 0
		var swift := 0
		var valid := true
		var input_unchanged := true
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		for room_index in range(SAMPLES):
			var result := _select(_combat_type(), floor_number, room_index, "ELITE-DISTRIBUTION-V1", eligible)
			input_unchanged = input_unchanged and eligible == [2, 5, 9]
			if result.is_empty():
				continue
			selected += 1
			valid = valid and result.size() == 2 and int(result.get("spawn_index", -1)) in [2, 5, 9]
			var modifier := str(result.get("modifier", ""))
			valid = valid and modifier in [FORTIFIED, SWIFT]
			fortified += int(modifier == FORTIFIED)
			swift += int(modifier == SWIFT)
			digest.update(("%d:%d:%s;" % [room_index, int(result.get("spawn_index", -1)), modifier]).to_utf8_buffer())
		# Independent contract values, not spawn_chance_for_floor().
		var probability := 0.0 if floor_number < 1 else (0.05 if floor_number <= 2 else (0.10 if floor_number <= 4 else (0.15 if floor_number <= 6 else (0.20 if floor_number <= 9 else 0.25))))
		var count_tolerance := 6.0 * sqrt(SAMPLES * probability * (1.0 - probability))
		_check(absf(selected - SAMPLES * probability) <= count_tolerance, "Distribution floor %d matches probability" % floor_number)
		_check(valid, "Distribution floor %d only assigns eligible indices and supported modifiers" % floor_number)
		_check(input_unchanged, "Distribution floor %d never mutates input" % floor_number)
		if probability > 0.0:
			_check(selected > 0 and absf(fortified - selected * 0.5) <= 6.0 * sqrt(selected * 0.25), "Distribution floor %d has uniform modifier weights" % floor_number)
		print("[TRACE] elite distribution floor=%d n=%d selected=%d fortified=%d swift=%d sha256=%s" % [floor_number, SAMPLES, selected, fortified, swift, digest.finish().hex_encode()])


# --- ASSERTION / MODULE HELPERS ---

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


func _chance(floor_number: int) -> float:
	return float(_elite.call("spawn_chance_for_floor", floor_number))


func _valid_modifier(modifier: String) -> bool:
	return _elite.call("is_valid_modifier", modifier) == true


func _can_be_elite(enemy: Node) -> bool:
	return _elite.call("can_be_elite", enemy) == true


func _apply_modifier(enemy: Node, modifier: String) -> bool:
	return _elite.call("apply_modifier", enemy, modifier) == true


func _select(room_type: int, floor_number: int, room_index: int, seed_text: String, eligible: Array) -> Dictionary:
	var result: Variant = _elite.call(
		"select_elite_for_room", room_type, floor_number, room_index, seed_text, eligible
	)
	if result is Dictionary:
		return result
	return {}


func _combat_type() -> int:
	return int(DUNGEON.RoomType.COMBAT)


# --- DUNGEON FIXTURES ---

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


func _plan(gen: TileMap) -> void:
	_spawner.call("plan_elite_assignments", gen)


func _free_node(node: Node) -> void:
	if is_instance_valid(node):
		node.free()


func _assignment_state(gen: TileMap) -> Variant:
	for property in gen.get_property_list():
		if String(property.name) == "planned_elite_assignments":
			return gen.get("planned_elite_assignments")
	return null


func _assignment_signature(gen: TileMap) -> String:
	var assignments: Variant = _assignment_state(gen)
	if not (assignments is Array):
		return "<missing>"
	var parts := PackedStringArray()
	for room_index in range(assignments.size()):
		var entry: Variant = assignments[room_index]
		if not (entry is Dictionary):
			parts.append("%d:?" % room_index)
			continue
		var assignment: Dictionary = entry
		if assignment.is_empty():
			continue
		parts.append("%d:%d:%s" % [
			room_index,
			int(assignment.get("spawn_index", -1)),
			str(assignment.get("modifier", ""))
		])
	return "|".join(parts)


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
			return "room %d is not a Combat Room" % room_index
		if assignment.size() != 2 or not assignment.has("spawn_index") or not assignment.has("modifier"):
			return "room %d assignment schema is invalid: %s" % [room_index, str(assignment)]
		var spawn_index := int(assignment.get("spawn_index", -1))
		var room_spawns: Array = gen.planned_enemy_spawns[room_index] if room_index < gen.planned_enemy_spawns.size() else []
		if spawn_index < 0 or spawn_index >= room_spawns.size():
			return "room %d elite spawn_index %d outside 0..%d" % [room_index, spawn_index, room_spawns.size() - 1]
		var modifier := str(assignment.get("modifier", ""))
		if modifier != FORTIFIED and modifier != SWIFT:
			return "room %d has invalid elite modifier '%s'" % [room_index, modifier]
	return ""


func _spawn_plan_signature(gen: TileMap) -> String:
	return str(gen.planned_enemy_spawns)


func _total_spawns(gen: TileMap) -> int:
	var total := 0
	for room_spawns in gen.planned_enemy_spawns:
		total += room_spawns.size()
	return total


func _spawn_orc(floor_number: int) -> Node:
	var orc = ORC_SCENE.instantiate()
	orc.combat_floor = floor_number
	add_child(orc)
	orc.set_physics_process(false)
	return orc


# --- GROUP A - FLOOR PROBABILITY ---

func _test_a_floor_chance_table() -> void:
	_check(
		is_equal_approx(_chance(1), 0.05) and is_equal_approx(_chance(2), 0.05),
		"A1: floors 1-2 have a 5% elite chance"
	)


func _test_commit8_boundaries() -> void:
	for pair in [[-10, 0.0], [0, 0.0], [1, 0.05], [2, 0.05], [3, 0.10], [4, 0.10], [5, 0.15], [6, 0.15], [7, 0.20], [9, 0.20], [10, 0.25], [12, 0.25], [20, 0.25], [100, 0.25]]:
		_check(is_equal_approx(_chance(pair[0]), pair[1]), "Commit8 probability boundary %d" % pair[0])
	for floor_number in [1, 2]:
		var hits := 0
		for index in range(1000): hits += int(not _select(_combat_type(), floor_number, index, "EARLY-ELITE", [0]).is_empty())
		_check(hits > 0 and hits < 1000, "Early floor can select Elite without guaranteeing one")
	_check(
		is_equal_approx(_chance(3), 0.10) and is_equal_approx(_chance(4), 0.10),
		"A2: floors 3-4 have a 10% elite chance"
	)
	_check(
		is_equal_approx(_chance(5), 0.15) and is_equal_approx(_chance(6), 0.15),
		"A3: floors 5-6 have a 15% elite chance"
	)
	_check(
		is_equal_approx(_chance(7), 0.20)
			and is_equal_approx(_chance(8), 0.20)
			and is_equal_approx(_chance(20), 0.25),
		"A4: floors 7-9 have 20%, floor 10+ has 25%"
	)


func _test_a_planning_only_combat_rooms() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 5, 7]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			_plan(gen)
			var assignments: Variant = _assignment_state(gen)
			var validation := _validate_assignments(gen, assignments)
			if not validation.is_empty():
				errors.append("%s f%d: %s" % [seed_text, floor_number, validation])
			_free_node(gen)
	_check(errors.is_empty(), "A5: planning only targets Combat Rooms with a valid schema", _join_errors(errors))


func _test_a_early_floor_generation() -> void:
	for floor_number in [1, 2]:
		var found := false
		var found_empty := false
		for index in range(16):
			var gen := _make_dungeon("EARLY-ELITE-%d" % index, floor_number, 16)
			_check(_validate_assignments(gen, gen.planned_elite_assignments).is_empty(), "Early production plan remains valid")
			found = found or _count_elite_assignments(gen) > 0
			found_empty = found_empty or _count_elite_assignments(gen) == 0
			gen.free()
		_check(found and found_empty, "Production early floor has Elite and zero-Elite seeds")


# --- GROUP B - ROOM ELIGIBILITY ---

func _test_b_combat_room_can_select() -> void:
	var found := false
	var observed := {}
	for room_index in range(400):
		var result := _select(_combat_type(), 7, room_index, "ELITE-SELECTION-FIXTURE", [0, 1, 2])
		if not result.is_empty():
			found = true
			observed = result
			break
	_check(
		found
			and int(observed.get("spawn_index", -1)) in [0, 1, 2]
			and str(observed.get("modifier", "")) in [FORTIFIED, SWIFT],
		"B1: a floor-7 Combat Room can select one eligible elite"
	)


func _test_b_non_combat_rooms_rejected() -> void:
	var errors: Array[String] = []
	for room_type in [int(DUNGEON.RoomType.START), int(DUNGEON.RoomType.TREASURE), int(DUNGEON.RoomType.BOSS)]:
		for room_index in range(100):
			var result := _select(room_type, 9, room_index, "ELITE-NON-COMBAT", [0])
			if not result.is_empty():
				errors.append("room type %d index %d selected" % [room_type, room_index])
	_check(errors.is_empty(), "B2: START/TREASURE/BOSS rooms never select an elite", _join_errors(errors))


func _test_b_invalid_floors_rejected() -> void:
	var errors: Array[String] = []
	for floor_number in [-10, -1, 0]:
		for room_index in range(100):
			var result := _select(_combat_type(), floor_number, room_index, "ELITE-EARLY", [0])
			if not result.is_empty():
				errors.append("floor %d index %d selected" % [floor_number, room_index])
	_check(errors.is_empty(), "B3: Combat Rooms on floors below 1 never select an elite", _join_errors(errors))


func _test_b_empty_room_rejected() -> void:
	var errors: Array[String] = []
	for floor_number in [3, 5, 7]:
		for room_index in range(50):
			var result := _select(_combat_type(), floor_number, room_index, "ELITE-EMPTY", [])
			if not result.is_empty():
				errors.append("floor %d index %d selected from an empty room" % [floor_number, room_index])
	_check(errors.is_empty(), "B4: a room with no eligible spawn never selects an elite", _join_errors(errors))


# --- GROUP C - ELITE LIMIT ---

func _test_c_one_elite_per_room() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 4, 5, 6, 7, 8]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			_plan(gen)
			var assignments: Variant = _assignment_state(gen)
			var validation := _validate_assignments(gen, assignments)
			if not validation.is_empty():
				errors.append("%s f%d: %s" % [seed_text, floor_number, validation])
			var combat_rooms := 0
			for room_index in range(gen.generated_rooms.size()):
				if gen.room_types[room_index] == gen.RoomType.COMBAT:
					combat_rooms += 1
			var elite_count := _count_elite_assignments(gen)
			if elite_count > combat_rooms:
				errors.append("%s f%d: %d elites > %d combat rooms" % [seed_text, floor_number, elite_count, combat_rooms])
			_free_node(gen)
	_check(errors.is_empty(), "C1: each Combat Room holds at most one elite", _join_errors(errors))


func _test_c_repeated_planning_idempotent() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 24)
		var spawn_before := _spawn_plan_signature(gen)
		var signature_before := _assignment_signature(gen)
		var count_before := _count_elite_assignments(gen)
		_plan(gen)
		_plan(gen)
		if _assignment_signature(gen) != signature_before:
			errors.append("%s assignment changed on repeat" % seed_text)
		if _count_elite_assignments(gen) != count_before:
			errors.append("%s elite count changed on repeat" % seed_text)
		if _spawn_plan_signature(gen) != spawn_before:
			errors.append("%s spawn plan mutated on repeat" % seed_text)
		_free_node(gen)
	_check(errors.is_empty(), "C2: repeated planning is idempotent and never duplicates", _join_errors(errors))


func _test_c_apply_modifier_once() -> void:
	var orc := _spawn_orc(5)
	var first := _apply_modifier(orc, FORTIFIED)
	_check(first, "C3: the first modifier application succeeds")
	_check(
		orc.get_meta("is_elite", false) == true
			and str(orc.get_meta("elite_modifier", "")) == FORTIFIED,
		"C4: the elite assignment is recorded on the enemy"
	)
	var second := _apply_modifier(orc, FORTIFIED)
	_check(not second, "C5: a second application is rejected")
	var third := _apply_modifier(orc, SWIFT)
	_check(not third, "C6: a different second modifier is rejected")
	_check(not _can_be_elite(orc), "C7: an already-elite enemy is no longer eligible")
	_free_node(orc)


func _test_c_invalid_modifier_has_no_side_effects() -> void:
	var orc := _spawn_orc(5)
	var before := [orc.hp, orc.max_hp, orc.speed, orc.damage, orc.attack_range]
	var applied := _apply_modifier(orc, "TOUGH")
	var after := [orc.hp, orc.max_hp, orc.speed, orc.damage, orc.attack_range]
	_check(
		not applied and str(before) == str(after) and not orc.has_meta("is_elite"),
		"C8: an invalid modifier is rejected without any side effect"
	)
	_free_node(orc)


# --- GROUP D - ENEMY ELIGIBILITY ---

func _test_d_boss_excluded() -> void:
	var boss := Node2D.new()
	boss.name = "BossStandIn"
	boss.add_to_group("boss")
	add_child(boss)
	_check(not _can_be_elite(boss), "D1: a boss-group node is not eligible")
	_check(not _apply_modifier(boss, FORTIFIED), "D2: a modifier is rejected for a boss")
	_free_node(boss)


func _test_d_armored_orc_excluded() -> void:
	var armored = ARMORED_ORC_SCENE.instantiate()
	armored.combat_floor = 4
	add_child(armored)
	armored.set_physics_process(false)
	var before := [
		armored.hp, armored.max_hp, armored.speed, armored.damage,
		armored.current_armor, armored.rage_damage
	]
	_check(not _can_be_elite(armored), "D3: the Armored Orc is excluded from elite selection")
	_check(not _apply_modifier(armored, FORTIFIED), "D4: a modifier is rejected for the Armored Orc")
	var after := [
		armored.hp, armored.max_hp, armored.speed, armored.damage,
		armored.current_armor, armored.rage_damage
	]
	_check(str(before) == str(after), "D5: the Armored Orc keeps its original stats")
	_free_node(armored)


func _test_d_normal_enemy_eligible() -> void:
	var orc := _spawn_orc(5)
	_check(_can_be_elite(orc), "D6: a regular Orc is eligible")
	_check(_apply_modifier(orc, SWIFT), "D7: a regular Orc accepts a valid modifier")
	_check(str(orc.get_meta("elite_modifier", "")) == SWIFT, "D8: the assigned modifier is SWIFT")
	_free_node(orc)


func _test_d_scene_eligibility() -> void:
	var gen := _make_dungeon("ELITE-SCENE-FILTER", 7, 16)
	var errors: Array[String] = []
	var armored_path: String = ARMORED_ORC_SCENE.resource_path
	for scene in gen.enemy_scenes:
		var eligible: bool = _elite.call("is_eligible_enemy_scene", scene) == true
		if scene.resource_path == armored_path:
			if eligible:
				errors.append("Armored Orc scene marked eligible")
		elif not eligible:
			errors.append("scene %s marked ineligible" % scene.resource_path)
	_free_node(gen)
	_check(errors.is_empty(), "D9: only the Armored Orc scene is excluded", _join_errors(errors))


func _test_d_planning_excludes_armored_orc() -> void:
	var gen := _make_dungeon("ELITE-ARMORED-ONLY", 7, 16)
	var errors: Array[String] = []
	var armored_path: String = ARMORED_ORC_SCENE.resource_path
	var armored_index := -1
	for enemy_index in range(gen.enemy_scenes.size()):
		if gen.enemy_scenes[enemy_index].resource_path == armored_path:
			armored_index = enemy_index
			break
	if armored_index < 0:
		errors.append("Armored Orc scene missing from gen.enemy_scenes")
	else:
		var target_room := -1
		for room_index in range(gen.room_types.size()):
			if gen.room_types[room_index] != gen.RoomType.COMBAT:
				continue
			if gen.planned_enemy_spawns[room_index].is_empty():
				continue
			target_room = room_index
			break
		if target_room < 0:
			errors.append("no Combat Room available for the Armored Orc filter check")
		else:
			var original_cell: Vector2i = gen.planned_enemy_spawns[target_room][0]["cell"]
			gen.planned_enemy_spawns[target_room] = [{
				"cell": original_cell,
				"enemy_idx": armored_index,
				"loot_seed": 123
			}]
			_plan(gen)
			var assignments: Variant = _assignment_state(gen)
			if not (assignments is Array) or target_room >= assignments.size():
				errors.append("filter check did not produce an assignment array")
			else:
				var entry: Variant = assignments[target_room]
				if not (entry is Dictionary):
					errors.append("Armored Orc-only room entry is not a Dictionary")
				else:
					var armored_entry: Dictionary = entry
					if not armored_entry.is_empty():
						errors.append("Armored Orc-only room received an elite assignment")
	_free_node(gen)
	_check(errors.is_empty(), "D10: planning never selects an Armored Orc spawn", _join_errors(errors))


# --- GROUP E - DETERMINISTIC BEHAVIOR ---

func _test_e_same_seed_same_selection() -> void:
	var errors: Array[String] = []
	var observed := 0
	for seed_text in DET_SEEDS:
		var first := _make_dungeon(seed_text, 7, 24)
		var second := _make_dungeon(seed_text, 7, 24)
		_plan(first)
		_plan(second)
		if _assignment_signature(first) != _assignment_signature(second):
			errors.append("%s assignment mismatch" % seed_text)
		observed += _count_elite_assignments(first)
		_free_node(first)
		_free_node(second)
	_check(errors.is_empty(), "E1: the same dungeon seed reproduces the same assignment", _join_errors(errors))
	_check(observed > 0, "E2: the deterministic fixture produced at least one elite", "observed=%d" % observed)


func _test_e_same_room_identity() -> void:
	var first := _select(_combat_type(), 7, 5, "ELITE-ROOM-IDENTITY", [0, 1, 2])
	var repeat_ok := true
	for _iteration in range(5):
		if _select(_combat_type(), 7, 5, "ELITE-ROOM-IDENTITY", [0, 1, 2]) != first:
			repeat_ok = false
	seed(987654)
	for _iteration in range(9):
		randi()
		randf()
	var after_global_rng := _select(_combat_type(), 7, 5, "ELITE-ROOM-IDENTITY", [0, 1, 2])
	_check(repeat_ok, "E3: identical room identity and eligible ordering are reproducible")
	_check(after_global_rng == first, "E4: global RNG calls do not affect elite selection")


func _test_e_unrelated_dungeon_rng_isolated() -> void:
	var errors: Array[String] = []
	for seed_text in ["ELITE-RNG-A", "ELITE-RNG-B"]:
		var first := _make_dungeon(seed_text, 7, 16)
		var second := _make_dungeon(seed_text, 7, 16)
		for _i in range(17):
			first.rng.randi()
		_plan(first)
		_plan(second)
		if _assignment_signature(first) != _assignment_signature(second):
			errors.append("%s selection depends on unrelated dungeon RNG" % seed_text)
		_free_node(first)
		_free_node(second)
	_check(errors.is_empty(), "E5: unrelated dungeon RNG consumption does not change selection", _join_errors(errors))


func _test_e_dungeon_rng_untouched() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 16)
		var state_before: int = gen.rng.state
		var seed_before: int = gen.rng.seed
		var spawns_before := _spawn_plan_signature(gen)
		_plan(gen)
		if gen.rng.state != state_before:
			errors.append("%s rng.state changed" % seed_text)
		if gen.rng.seed != seed_before:
			errors.append("%s rng.seed changed" % seed_text)
		if _spawn_plan_signature(gen) != spawns_before:
			errors.append("%s planned spawns changed" % seed_text)
		_free_node(gen)
	_check(errors.is_empty(), "E6: elite planning leaves the dungeon RNG and spawn plan untouched", _join_errors(errors))


# --- GROUP F - SPAWN REGRESSION ---

func _test_f_planning_preserves_spawn_plan() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		for floor_number in [3, 5, 7]:
			var gen := _make_dungeon(seed_text, floor_number, 24)
			var plan_before := _spawn_plan_signature(gen)
			var count_before := _total_spawns(gen)
			_plan(gen)
			if _spawn_plan_signature(gen) != plan_before:
				errors.append("%s f%d spawn plan changed" % [seed_text, floor_number])
			if _total_spawns(gen) != count_before:
				errors.append("%s f%d spawn count changed" % [seed_text, floor_number])
			_free_node(gen)
	_check(errors.is_empty(), "F1: elite planning never relocates, adds, or removes spawns", _join_errors(errors))


func _test_f_planning_preserves_dungeon() -> void:
	var errors: Array[String] = []
	for seed_text in GRID_SEEDS:
		var gen := _make_dungeon(seed_text, 7, 16)
		var rooms_before := str(gen.generated_rooms)
		var positions_before := str(gen.room_positions)
		var types_before := str(gen.room_types)
		var edges_before := str(gen.edges)
		var traps_before := str(gen.reserved_trap_positions)
		_plan(gen)
		if str(gen.generated_rooms) != rooms_before:
			errors.append("%s rooms changed" % seed_text)
		if str(gen.room_positions) != positions_before:
			errors.append("%s positions changed" % seed_text)
		if str(gen.room_types) != types_before:
			errors.append("%s room types changed" % seed_text)
		if str(gen.edges) != edges_before:
			errors.append("%s edges changed" % seed_text)
		if str(gen.reserved_trap_positions) != traps_before:
			errors.append("%s traps changed" % seed_text)
		_free_node(gen)
	_check(errors.is_empty(), "F2: elite planning does not alter dungeon layout or traps", _join_errors(errors))


func _test_f_spawn_positions_counts_and_order() -> void:
	var errors: Array[String] = []
	for seed_text in ["ELITE-SPAWN-A", "ELITE-SPAWN-B"]:
		var gen := _make_dungeon(seed_text, 7, 16)
		_plan(gen)
		add_child(gen)
		_spawner.call("spawn_entities", gen)
		for room_index in range(gen.generated_rooms.size()):
			if gen.room_types[room_index] != gen.RoomType.COMBAT:
				continue
			var manager = gen.room_managers.get(room_index)
			if manager == null:
				errors.append("%s room %d: missing room manager" % [seed_text, room_index])
				continue
			var room_spawns: Array = gen.planned_enemy_spawns[room_index]
			if manager.enemies.size() != room_spawns.size():
				errors.append(
					"%s room %d: spawned %d != planned %d" % [
						seed_text, room_index, manager.enemies.size(), room_spawns.size()
					]
				)
				continue
			for spawn_index in range(room_spawns.size()):
				var expected_position: Vector2 = gen.to_global(gen.map_to_local(room_spawns[spawn_index]["cell"]))
				var enemy = manager.enemies[spawn_index]
				if not enemy.global_position.is_equal_approx(expected_position):
					errors.append(
						"%s room %d spawn %d: position %s != %s" % [
							seed_text, room_index, spawn_index,
							str(enemy.global_position), str(expected_position)
						]
					)
		if gen.the_player != null:
			gen.the_player.set_physics_process(false)
		_free_node(gen)
	_check(errors.is_empty(), "F3: spawn positions, counts, and ordering are unchanged", _join_errors(errors))


func _test_f_spawn_metadata_matches_plan() -> void:
	var errors: Array[String] = []
	for seed_text in ["ELITE-SPAWN-A", "ELITE-SPAWN-B"]:
		var gen := _make_dungeon(seed_text, 7, 16)
		_plan(gen)
		add_child(gen)
		_spawner.call("spawn_entities", gen)
		var assignments: Variant = _assignment_state(gen)
		if not (assignments is Array):
			errors.append("%s: planned_elite_assignments missing" % seed_text)
		else:
			var typed_assignments: Array = assignments
			for room_index in range(typed_assignments.size()):
				if gen.room_types[room_index] != gen.RoomType.COMBAT:
					continue
				var manager = gen.room_managers.get(room_index)
				if manager == null:
					continue
				var entry: Variant = typed_assignments[room_index]
				var assignment: Dictionary = entry if entry is Dictionary else {}
				var elite_spawn := int(assignment.get("spawn_index", -1))
				var expected_modifier := str(assignment.get("modifier", ""))
				for spawn_index in range(manager.enemies.size()):
					var enemy = manager.enemies[spawn_index]
					var tagged: bool = enemy.get_meta("is_elite", false) == true
					if spawn_index == elite_spawn and not assignment.is_empty():
						if not tagged:
							errors.append("%s room %d spawn %d: planned elite is not tagged" % [seed_text, room_index, spawn_index])
						elif str(enemy.get_meta("elite_modifier", "")) != expected_modifier:
							errors.append("%s room %d spawn %d: modifier mismatch" % [seed_text, room_index, spawn_index])
					elif tagged:
						errors.append("%s room %d spawn %d: unexpected elite tag" % [seed_text, room_index, spawn_index])
		if gen.the_player != null:
			gen.the_player.set_physics_process(false)
		_free_node(gen)
	_check(errors.is_empty(), "F4: spawned elite metadata matches the planned assignment exactly", _join_errors(errors))
