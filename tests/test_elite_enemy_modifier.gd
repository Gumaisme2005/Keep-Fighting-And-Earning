extends SceneTree

## Focused tests for the reusable Elite Enemy modifier model (Commit 2).
## Run: godot --headless --path . --script res://tests/test_elite_enemy_modifier.gd

const EliteModifier = preload("res://Scene/Enemies/EliteEnemyModifier.gd")
const Balance = preload("res://Scene/BalanceConfig.gd")

const FORTIFIED: String = "FORTIFIED"
const SWIFT: String = "SWIFT"

const INVALID_MODIFIERS: Array[String] = [
	"", "fortified", "swift", "TOUGH", "ELITE",
	"Fortified", "Swift", "fortified ", " SWIFT", "FORTIFIED ",
]
const VALID_HP_FIXTURES: Array[int] = [1, 2, 3, 5, 6, 7, 10, 11, 37, 100]
const VALID_SPEED_FIXTURES: Array[float] = [0.0, 1.0, 12.5, 40.0, 60.0, 70.0, 123.45]

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_test_group_a_validation()
	_test_group_b_fortified_calculations()
	_test_group_c_swift_calculations()
	_test_group_d_configuration_integrity()
	_test_group_e_invalid_inputs()
	print("ELITE MODIFIER RESULTS: %d PASSED, %d FAILED" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(condition: bool, label: String, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		printerr("[FAIL] ", label, "" if detail.is_empty() else " - " + detail)


# --- GROUP A - MODIFIER VALIDATION ---

func _test_group_a_validation() -> void:
	_check(EliteModifier.is_valid_modifier(FORTIFIED), "A1: FORTIFIED is accepted")
	_check(EliteModifier.is_valid_modifier(SWIFT), "A2: SWIFT is accepted")
	for modifier in INVALID_MODIFIERS:
		_check(
			not EliteModifier.is_valid_modifier(modifier),
			"A3: invalid modifier '%s' is rejected case-sensitively" % modifier
		)
	# Validation is deterministic and side-effect free.
	var first_pass: Array[bool] = []
	var second_pass: Array[bool] = []
	for modifier in INVALID_MODIFIERS:
		first_pass.append(EliteModifier.is_valid_modifier(modifier))
		second_pass.append(EliteModifier.is_valid_modifier(modifier))
	_check(first_pass == second_pass and EliteModifier.is_valid_modifier(FORTIFIED),
		"A4: repeated validation is deterministic")


# --- GROUP B - FORTIFIED CALCULATIONS ---

func _test_group_b_fortified_calculations() -> void:
	for base_hp in VALID_HP_FIXTURES:
		var expected := roundi(float(base_hp) * 1.4)
		var actual := EliteModifier.get_modified_max_hp(base_hp, FORTIFIED)
		_check(actual == expected, "B1: FORTIFIED HP %d -> %d" % [base_hp, actual],
			"expected %d" % expected)
	for base_speed in VALID_SPEED_FIXTURES:
		var actual_speed := EliteModifier.get_modified_move_speed(base_speed, FORTIFIED)
		_check(actual_speed == base_speed, "B2: FORTIFIED keeps speed %.3f unchanged" % base_speed,
			"actual %.6f" % actual_speed)
	var stats := EliteModifier.get_modified_stats(10, 70.0, FORTIFIED)
	_check(
		stats.size() == 2
			and int(stats.get(EliteModifier.MAX_HP_KEY, -1)) == 14
			and float(stats.get(EliteModifier.MOVE_SPEED_KEY, -1.0)) == 70.0,
		"B3: FORTIFIED combined stats only change Max HP",
		str(stats)
	)


# --- GROUP C - SWIFT CALCULATIONS ---

func _test_group_c_swift_calculations() -> void:
	for base_speed in VALID_SPEED_FIXTURES:
		var expected := base_speed * 1.25
		var actual := EliteModifier.get_modified_move_speed(base_speed, SWIFT)
		_check(actual == expected, "C1: SWIFT speed %.3f -> %.3f" % [base_speed, actual],
			"expected %.6f" % expected)
	for base_hp in VALID_HP_FIXTURES:
		var actual_hp := EliteModifier.get_modified_max_hp(base_hp, SWIFT)
		_check(actual_hp == base_hp, "C2: SWIFT keeps HP %d unchanged" % base_hp,
			"actual %d" % actual_hp)
	var stats := EliteModifier.get_modified_stats(10, 70.0, SWIFT)
	_check(
		stats.size() == 2
			and int(stats.get(EliteModifier.MAX_HP_KEY, -1)) == 10
			and float(stats.get(EliteModifier.MOVE_SPEED_KEY, -1.0)) == 87.5,
		"C3: SWIFT combined stats only change Move Speed",
		str(stats)
	)


# --- GROUP D - CONFIGURATION INTEGRITY ---

func _test_group_d_configuration_integrity() -> void:
	var supported := EliteModifier.get_supported_modifiers()
	_check(
		supported.size() == 2 and supported.has(FORTIFIED) and supported.has(SWIFT),
		"D1: exactly FORTIFIED and SWIFT are supported",
		str(supported)
	)

	var fortified := EliteModifier.get_modifier_config(FORTIFIED)
	var fortified_keys := fortified.keys()
	fortified_keys.sort()
	_check(
		fortified_keys == [EliteModifier.HP_MULTIPLIER_KEY, EliteModifier.SPEED_MULTIPLIER_KEY]
			and float(fortified.get(EliteModifier.HP_MULTIPLIER_KEY, 0.0)) == 1.4
			and float(fortified.get(EliteModifier.SPEED_MULTIPLIER_KEY, 0.0)) == 1.0,
		"D2: FORTIFIED configuration preserves 1.4 HP / 1.0 speed",
		str(fortified)
	)

	var swift := EliteModifier.get_modifier_config(SWIFT)
	var swift_keys := swift.keys()
	swift_keys.sort()
	_check(
		swift_keys == [EliteModifier.HP_MULTIPLIER_KEY, EliteModifier.SPEED_MULTIPLIER_KEY]
			and float(swift.get(EliteModifier.HP_MULTIPLIER_KEY, 0.0)) == 1.0
			and float(swift.get(EliteModifier.SPEED_MULTIPLIER_KEY, 0.0)) == 1.25,
		"D3: SWIFT configuration preserves 1.0 HP / 1.25 speed",
		str(swift)
	)

	# Mutating a returned configuration must not leak into shared state.
	fortified[EliteModifier.HP_MULTIPLIER_KEY] = 99.0
	fortified["injected"] = true
	var fresh := EliteModifier.get_modifier_config(FORTIFIED)
	_check(
		not fresh.has("injected")
			and float(fresh.get(EliteModifier.HP_MULTIPLIER_KEY, 0.0)) == 1.4,
		"D4: returned configuration is isolated from shared state",
		str(fresh)
	)

	# Mutating the returned identifier list must not leak either.
	supported.append("TOUGH")
	_check(
		not EliteModifier.get_supported_modifiers().has("TOUGH"),
		"D5: returned modifier list is isolated from shared state"
	)

	var first_stats := EliteModifier.get_modified_stats(17, 83.5, FORTIFIED)
	var repeated_ok := true
	for _iteration in range(5):
		if EliteModifier.get_modified_stats(17, 83.5, FORTIFIED) != first_stats:
			repeated_ok = false
	_check(repeated_ok, "D6: repeated calculations return identical results")


# --- GROUP E - INVALID INPUTS ---

func _test_group_e_invalid_inputs() -> void:
	for modifier in INVALID_MODIFIERS:
		_check(EliteModifier.get_modifier_config(modifier).is_empty(),
			"E1: invalid modifier '%s' has no configuration" % modifier)
		_check(EliteModifier.get_modified_stats(10, 70.0, modifier).is_empty(),
			"E2: invalid modifier '%s' produces no partial stats" % modifier)
		_check(EliteModifier.get_modified_max_hp(10, modifier) == EliteModifier.INVALID_STAT,
			"E3: invalid modifier '%s' returns INVALID_STAT" % modifier)
		_check(EliteModifier.get_modified_move_speed(70.0, modifier) == EliteModifier.INVALID_SPEED,
			"E4: invalid modifier '%s' returns INVALID_SPEED" % modifier)

	# A failed call must not poison later valid calculations.
	var failed_stats := EliteModifier.get_modified_stats(10, 70.0, "TOUGH")
	var valid_stats := EliteModifier.get_modified_stats(10, 70.0, FORTIFIED)
	_check(
		failed_stats.is_empty()
			and int(valid_stats.get(EliteModifier.MAX_HP_KEY, -1)) == 14
			and float(valid_stats.get(EliteModifier.MOVE_SPEED_KEY, -1.0)) == 70.0,
		"E5: a failed calculation leaves later valid calculations intact"
	)

	# The module must never touch BalanceConfig or its resources.
	var balance_before := Balance.ENEMY_STATS.duplicate(true)
	var orc_stats := Balance.get_enemy_stats("orc")
	var base_hp := int(orc_stats.get("hp", 1))
	var base_speed := float(orc_stats.get("speed", 0.0))
	for modifier in [FORTIFIED, SWIFT, "TOUGH", ""]:
		EliteModifier.get_modified_stats(base_hp, base_speed, modifier)
		EliteModifier.get_modified_max_hp(base_hp, modifier)
		EliteModifier.get_modified_move_speed(base_speed, modifier)
		EliteModifier.get_modifier_config(modifier)
	var balance_after := Balance.ENEMY_STATS.duplicate(true)
	_check(balance_before == balance_after, "E6: global balance data is never modified")
