extends Node

const SUPPORT = preload("res://tests/test_elite_enemy_runtime.gd")
const MODEL = preload("res://Scene/Enemies/EliteEnemyModifier.gd")
const BALANCE = preload("res://Scene/BalanceConfig.gd")
const IDS = ["orc", "skeleton", "skeleton_archer", "vampire", "werewolf"]
# Independent copies of the approved normal ranges, not the reward helper.
const RANGES = [[3, 4], [2, 3], [3, 5], [3, 5], [4, 6]]
var passed := 0
var failed := 0
var errors := SUPPORT.ERRORS.RuntimeErrors.new()

func _ready() -> void:
	OS.add_logger(errors)
	run.call_deferred()
	get_tree().create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] Elite reward suite timed out")
		get_tree().quit(1))

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", label)

func room() -> Node2D:
	var node := Node2D.new()
	add_child(node)
	return node

func spawn(parent: Node, index: int = 0, modifier: String = "") -> BaseEnemy:
	var enemy: BaseEnemy = SUPPORT.SCENES[index].instantiate()
	enemy.combat_floor = GameManager.current_level
	enemy.loot_seed = 12345
	parent.add_child(enemy)
	enemy.set_physics_process(false)
	if not modifier.is_empty():
		check(enemy.apply_elite_modifier(modifier), "Valid reward fixture " + modifier)
	return enemy

func coins(parent: Node) -> Array:
	return parent.get_children().filter(func(child): return child.get_script() == GameManager.COIN_PICKUP_SCRIPT)

func total(parent: Node) -> int:
	var value := 0
	for coin in coins(parent): value += coin.value
	return value

func flush() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func new_run(floor_number: int = 5, replay: bool = false) -> void:
	GameManager.start_new_run("ELITE-REWARD-V1", replay, [])
	GameManager.current_level = floor_number

func expected_normal(index: int, floor_number: int, kill_index: int = 1) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("ELITE-REWARD-V1|coins|%d" % kill_index)
	var base := rng.randi_range(RANGES[index][0], RANGES[index][1])
	return maxi(1, roundi(float(base) * (1.0 + 0.15 * float(floor_number - 1))))

func test_model() -> void:
	# Dynamic lookup makes a missing reward API a feature assertion, not a parser error.
	var model: Script = MODEL
	var available: bool = model.has_method("get_coin_reward_multiplier") and model.has_method("get_coin_reward")
	check(available, "Elite model exposes deterministic coin reward policy")
	if not available: return
	for modifier in ["", "FORTIFIED", "SWIFT", "fortified", " SWIFT", "BERSERKER"]:
		var eligible: bool = modifier in ["FORTIFIED", "SWIFT"]
		check(model.call("get_coin_reward_multiplier", modifier) == (1.5 if eligible else 1.0), "Exact reward multiplier: " + modifier)
		for pair in [[0, 0], [2, 3], [3, 5], [4, 6], [7, 11], [10, 15]]:
			check(model.call("get_coin_reward", pair[0], modifier) == (pair[1] if eligible else pair[0]), "Independent rounding/zero: %s %s" % [modifier, pair])

func test_species_and_floors() -> void:
	var traces: Array = []
	for repeat in range(2):
		var trace: Array = []
		for floor_number in [1, 3, 5, 7, 12]:
			for index in range(IDS.size()):
				for modifier in ["", "FORTIFIED", "SWIFT"]:
					new_run(floor_number)
					var parent := room()
					var enemy := spawn(parent, index, modifier)
					GameManager.register_enemy_kill(enemy, IDS[index])
					check(coins(parent).is_empty(), "Coin creation remains deferred")
					await flush()
					var normal := expected_normal(index, floor_number)
					var expected := normal if modifier.is_empty() else roundi(float(normal) * 1.5)
					var pieces := coins(parent)
					check(total(parent) == expected, "Post-floor reward exactly once: %s floor%d %s expected%d got%d" % [IDS[index], floor_number, modifier, expected, total(parent)])
					check(pieces.size() == mini(expected, 6) and GameManager.MAX_COIN_PIECES == 6, "Unchanged exact pickup cap")
					var values: Array = []
					for i in range(pieces.size()):
						var value: int = expected / pieces.size() + (1 if i < expected % pieces.size() else 0)
						check(pieces[i].value == value and value > 0 and pieces[i].run_id == GameManager.run_id, "Valid split value/order/run")
						values.append(pieces[i].value)
					var wallet: int = GameManager.coins
					for coin in pieces:
						coin.collect()
						coin.collect()
					await flush()
					parent.free()
					check(GameManager.coins == wallet + expected and GameManager.run_coins == expected, "Collect twice then cleanup credits once")
					trace.append([floor_number, IDS[index], modifier, normal, expected, values])
		traces.append(trace)
	check(traces[0] == traces[1], "Repeated reward fixtures reproduce totals and splits")
	print("[TRACE] elite reward species/floors ", str(traces[0]).sha256_text())
	for row in traces[0]:
		if row[1] == "orc" and row[2] == "FORTIFIED": print("[TRACE] elite reward example ", row)

func test_exclusions() -> void:
	for mode in ["normal", "metadata", "false_flag", "invalid", "empty", "lowercase", "summoned", "boss_group", "boss_key", "armored_key", "armored_scene", "unknown", "non_enemy", "tutorial"]:
		new_run()
		var parent := room()
		var enemy: Node2D
		if mode == "tutorial": parent.add_to_group("tutorial_training")
		if mode == "armored_scene":
			enemy = SUPPORT.ARMORED.instantiate()
			parent.add_child(enemy)
		elif mode == "non_enemy":
			enemy = Node2D.new()
			parent.add_child(enemy)
		else: enemy = spawn(parent)
		enemy.set_physics_process(false)
		var key := "orc"
		if enemy is BaseEnemy:
			enemy.is_elite = mode not in ["normal", "metadata", "false_flag"]
			enemy.elite_modifier = "FORTIFIED"
			if mode == "invalid": enemy.elite_modifier = "GUARDIAN"
			if mode == "empty": enemy.elite_modifier = ""
			if mode == "lowercase": enemy.elite_modifier = "fortified"
			if mode == "unknown": enemy.enemy_balance_id = "unknown"
		enemy.set_meta("is_elite", true)
		enemy.set_meta("elite_modifier", "FORTIFIED")
		if mode == "summoned": enemy.set_meta("summoned", true)
		if mode == "boss_group": enemy.add_to_group("boss")
		if mode == "boss_key": key = "necromancer"
		if mode in ["armored_key", "armored_scene"]: key = "armored_orc"
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("ELITE-REWARD-V1|coins|1")
		var expected: int = GameManager.roll_kill_coin_reward(key, mode == "summoned", rng)
		GameManager.register_enemy_kill(enemy, key)
		await flush()
		check(total(parent) == expected, "Excluded or malformed runtime identity keeps normal reward: " + mode)
		check(coins(parent).size() == mini(expected, 14 if mode == "boss_key" else 6), "Excluded category preserves piece limit")
		parent.free()

func loot_signature(parent: Node) -> Array:
	var items: Array = []
	for child in parent.get_children():
		if child.get("item_data") is ItemData:
			var item: ItemData = child.item_data
			items.append(str([item.item_name, item.type, item.rarity, item.damage, item.armor, item.max_hp_bonus, item.heal_amount, item.attack_speed_bonus, item.combat_effect, item.stack_count]))
	items.sort()
	return items

func test_death_and_loot() -> void:
	# A real on-kill perk consumes exactly one combat RNG draw per kill.
	for pity in [0, 44]:
		for chance in [0.05, 1.0]:
			var control: Array = []
			for modifier in ["", "FORTIFIED", "SWIFT"]:
				new_run()
				var perk := PerkData.new()
				perk.id = "reward_fixture"
				perk.modifiers = {"on_kill_heal_chance": 0.5}
				PerkManager.active_perks.append(perk)
				var combat_rng := RandomNumberGenerator.new()
				combat_rng.seed = (GameManager.current_seed + ":combat").hash()
				combat_rng.randf()
				GameManager.potion_kills_without_drop = pity
				var parent := room()
				var enemy := spawn(parent, 0, modifier)
				enemy.drop_chance = chance
				enemy.is_active = true
				enemy.take_damage(enemy.hp)
				enemy.take_damage(999)
				enemy._die()
				enemy.drop_loot()
				enemy.drop_loot()
				await flush()
				var signature := loot_signature(parent)
				var state: Array = [signature, GameManager.potion_kills_without_drop, PerkManager.get_combat_rng().state]
				if modifier.is_empty(): control = state
				check(state == control, "Equipment contents/rarity, potion/pity and perk RNG identical to normal")
				check(GameManager.enemies_killed == 1 and PerkManager.active_perks == [perk] and PerkManager.get_combat_rng().state == combat_rng.state, "One kill / one perk callback despite repeated lethal and death")
				var expected := expected_normal(0, 5)
				if not modifier.is_empty(): expected = roundi(float(expected) * 1.5)
				check(total(parent) == expected, "Death rewards once")
				var deadline := Time.get_ticks_msec() + 5000
				while is_instance_valid(enemy) and Time.get_ticks_msec() < deadline: await get_tree().process_frame
				check(not is_instance_valid(enemy) and GameManager.enemies_killed == 1, "Real animation completion does not register another kill")
				check(total(parent) == expected and loot_signature(parent) == signature, "Animation completion cannot duplicate coins/equipment/potion")
				print("[TRACE] elite reward loot pity=%d chance=%s modifier=%s coins=%d state=%s" % [pity, chance, modifier, expected, str(state).sha256_text()])
				parent.free()
				PerkManager.reset()

func test_cleanup_and_isolation() -> void:
	for mode in ["floor", "deferred_floor", "new_run", "deferred_run", "cap", "replay", "replay_deferred"]:
		new_run()
		GameManager.coins = GameManager.MAX_COINS - 2 if mode == "cap" else 100
		GameManager.flush_wallet()
		var disk := FileAccess.get_file_as_string(GameManager.wallet_path)
		if mode.begins_with("replay"): new_run(5, true)
		var before: int = GameManager.coins
		var parent := room()
		var enemy := spawn(parent, 0, "FORTIFIED")
		GameManager.register_enemy_kill(enemy, "orc")
		var reward := roundi(float(expected_normal(0, 5)) * 1.5)
		if mode in ["deferred_floor", "replay_deferred"]: parent.free()
		elif mode == "deferred_run":
			new_run()
			parent.free()
		else:
			await flush()
			if mode == "new_run": new_run()
			if mode in ["cap", "replay", "new_run"]:
				for coin in coins(parent): coin.collect()
			if mode == "floor": GameManager.register_level_advance(6)
			parent.free()
		await flush()
		var delta := reward
		if mode in ["new_run", "deferred_run", "replay", "replay_deferred"]: delta = 0
		if mode == "cap": delta = 2
		check(GameManager.coins == before + delta, "Cleanup/run/replay/cap accounting: " + mode)
		check(GameManager.run_coins == delta, "Run coin accounting: " + mode)
		if mode.begins_with("replay"):
			GameManager.flush_wallet()
			check(FileAccess.get_file_as_string(GameManager.wallet_path) == disk, "Replay leaves wallet file bytes unchanged: " + mode)
		print("[TRACE] elite reward cleanup %s delta=%d" % [mode, GameManager.coins - before])
	new_run()
	var parent := room()
	var one := spawn(parent, 0, "FORTIFIED")
	var two := spawn(parent, 4, "SWIFT")
	one.is_active = true
	two.is_active = true
	one.take_damage(one.hp)
	two.take_damage(two.hp)
	one._die()
	two._die()
	await flush()
	var expected := roundi(float(expected_normal(0, 5, 1)) * 1.5) + roundi(float(expected_normal(4, 5, 2)) * 1.5)
	check(GameManager.enemies_killed == 2 and total(parent) == expected, "Same-frame kills retain independent kill-index rewards")
	print("[TRACE] elite reward simultaneous total=%d kills=%d" % [total(parent), GameManager.enemies_killed])
	parent.free()

func run() -> void:
	var before: Dictionary = BALANCE.ENEMY_STATS.duplicate(true)
	var ranges: Dictionary = BALANCE.COIN_REWARDS.duplicate(true)
	var resources: Dictionary = {}
	for id in BALANCE.ENEMY_RESOURCES: resources[id] = BALANCE.ENEMY_RESOURCES[id].to_dictionary().duplicate(true)
	test_model()
	await test_species_and_floors()
	await test_exclusions()
	await test_death_and_loot()
	await test_cleanup_and_isolation()
	check(BALANCE.ENEMY_STATS == before and BALANCE.COIN_REWARDS == ranges, "Shared enemy stats and coin ranges unchanged")
	for id in resources: check(BALANCE.ENEMY_RESOURCES[id].to_dictionary() == resources[id], "Shared balance resource unchanged: " + id)
	await flush()
	OS.remove_logger(errors)
	for message in errors.messages: printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty(), "No script/runtime errors")
	print("ELITE REWARD RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)
