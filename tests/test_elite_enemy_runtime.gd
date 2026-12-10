extends Node

## Run: godot --headless --path . res://tests/test_elite_enemy_runtime.tscn
const ELITE = preload("res://Scene/Enemies/Elite/EliteSpawner.gd")
const BALANCE = preload("res://Scene/BalanceConfig.gd")
const FLOOR = preload("res://Scene/Balance/EnemyFloorBalance.gd")
const SCENES = [
	preload("res://Scene/Enemies/Orc/orc.tscn"),
	preload("res://Scene/Enemies/Skeleton/skeleton.tscn"),
	preload("res://Scene/Enemies/Skeleton Archer/skeleton_archer.tscn"),
	preload("res://Scene/Enemies/Vampire/vampire.tscn"),
	preload("res://Scene/Enemies/Werewolf/werewolf.tscn"),
]
const ARMORED = preload("res://Scene/Enemies/Armored_orc/armored_orc.tscn")
const WORLD = preload("res://world.tscn")
const SPAWNER = preload("res://Scene/Map/DungeonSpawner.gd")
const ROOM = preload("res://Scene/Map/RoomManager.tscn")
const ERRORS = preload("res://tests/test_defensive_combat_balance.gd")
class ManualDungeon extends "res://Scene/Map/dungeon_generator.gd":
	func _ready() -> void:
		pass

class RoomMap extends TileMap:
	var cleared := 0
	func notify_room_entered(_index: int, _boss: bool) -> void:
		pass
	func notify_room_cleared(_index: int) -> void:
		cleared += 1

var passed := 0
var failed := 0
var runtime_errors := ERRORS.RuntimeErrors.new()

func _ready() -> void:
	OS.add_logger(runtime_errors)
	run.call_deferred()
	get_tree().create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] Elite runtime suite timed out")
		get_tree().quit(1))

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", label)

func spawn_enemy(scene: PackedScene, floor_number: int = 7) -> BaseEnemy:
	var enemy: BaseEnemy = scene.instantiate()
	enemy.combat_floor = floor_number
	enemy.loot_seed = 12345
	add_child(enemy)
	enemy.set_physics_process(false)
	return enemy

func snapshot(enemy: BaseEnemy) -> Array:
	return [enemy.hp, enemy.max_hp, enemy.speed, enemy.damage, enemy.attack_range,
		enemy.armor_piercing, enemy.get("is_elite"), enemy.get("elite_modifier"),
		enemy.has_meta("is_elite"), enemy.get_meta("is_elite", false),
		enemy.has_meta("elite_modifier"), enemy.get_meta("elite_modifier", "")]

func unchanged_combat(enemy: BaseEnemy) -> Array:
	var values: Array = [enemy.damage, enemy.attack_range, enemy.armor_piercing,
		enemy.is_active, enemy.is_attacking, enemy._ai_tick_timer,
		enemy.animated_sprite.speed_scale, enemy.animated_sprite.sprite_frames]
	for property in ["attack_cooldown", "pounce_speed", "pounce_damage", "pounce_cooldown", "arrow_scene"]:
		values.append(enemy.get(property))
	for animation in enemy.animated_sprite.sprite_frames.get_animation_names():
		values.append(enemy.animated_sprite.sprite_frames.get_animation_speed(animation))
	if enemy.get("arrow_scene") is PackedScene:
		var projectile: Node = enemy.get("arrow_scene").instantiate()
		values.append(projectile.get("speed"))
		projectile.free()
	return values

func rejected(enemy: BaseEnemy, modifier: String, label: String) -> void:
	var before := snapshot(enemy)
	check(not ELITE.apply_modifier(enemy, modifier), label + " returns false")
	check(snapshot(enemy) == before, label + " has no side effects")
	if enemy.has_method("apply_elite_modifier"):
		check(not enemy.call("apply_elite_modifier", modifier), label + " direct API rejects")
		check(snapshot(enemy) == before, label + " direct API has no side effects")
	else:
		check(false, "BaseEnemy runtime API exists")

func run() -> void:
	var balance_before := BALANCE.ENEMY_STATS.duplicate(true)
	var resources_before := {}
	for id in BALANCE.ENEMY_RESOURCES:
		resources_before[id] = BALANCE.ENEMY_RESOURCES[id].to_dictionary().duplicate(true)
	for scene in SCENES:
		for floor_number in [1, 4, 7]:
			for modifier in ["FORTIFIED", "SWIFT"]:
				var enemy := spawn_enemy(scene, floor_number)
				var normal := spawn_enemy(scene, floor_number)
				var cfg: Dictionary = BALANCE.get_enemy_stats(enemy.enemy_balance_id)
				var base_hp := FLOOR.health(int(cfg.hp), floor_number)
				var base_speed := float(cfg.speed)
				var combat := unchanged_combat(enemy)
				var label := "%s floor %d %s" % [enemy.enemy_balance_id, floor_number, modifier]
				check(enemy.hp == base_hp and enemy.max_hp == base_hp, label + " floor-scaled baseline")
				check(enemy.has_method("apply_elite_modifier"), label + " runtime API")
				check(ELITE.apply_modifier(enemy, modifier), label + " applies")
				var expected_hp := roundi(base_hp * 1.4) if modifier == "FORTIFIED" else base_hp
				var expected_speed := base_speed * 1.25 if modifier == "SWIFT" else base_speed
				check(enemy.hp == expected_hp and enemy.max_hp == expected_hp, label + " HP")
				check(is_equal_approx(enemy.speed, expected_speed), label + " normal movement speed")
				check(enemy.get("is_elite") == true and enemy.get("elite_modifier") == modifier, label + " authoritative state")
				check(enemy.get_meta("is_elite", false) == true and enemy.get_meta("elite_modifier", "") == modifier, label + " metadata")
				check(unchanged_combat(enemy) == combat, label + " combat, timing, animation and special movement unchanged")
				print("[TRACE] elite runtime %s hp=%d/%d speed=%.3f damage=%d" % [label, enemy.hp, enemy.max_hp, enemy.speed, enemy.damage])
				rejected(enemy, modifier, label + " duplicate")
				rejected(enemy, "SWIFT" if modifier == "FORTIFIED" else "FORTIFIED", label + " second modifier")
				check(normal.hp == base_hp and normal.max_hp == base_hp and normal.speed == base_speed, label + " instance isolation")
				check(normal.get("is_elite") == false and normal.get("elite_modifier") == "" and not normal.has_meta("is_elite") and not normal.has_meta("elite_modifier"), label + " normal state")
				enemy.free()
				normal.free()
	for modifier in ["FORTIFIED", "SWIFT"]:
		var unready: BaseEnemy = SCENES[0].instantiate()
		rejected(unready, modifier, "uninitialized")
		unready.free()
		for reason in ["boss", "dead", "zero_hp", "active", "damaged", "attacking", "legacy_elite", "summoned", "tutorial", "unknown"]:
			var enemy := spawn_enemy(SCENES[0])
			match reason:
				"boss": enemy.add_to_group("boss")
				"dead": enemy.is_dead = true
				"zero_hp": enemy.hp = 0
				"active": enemy.is_active = true
				"damaged": enemy.hp -= 1
				"attacking": enemy.is_attacking = true
				"legacy_elite": enemy.set_meta("is_elite", true)
				"summoned": enemy.set_meta("summoned", true)
				"tutorial": enemy.add_to_group("tutorial_training")
				"unknown": enemy.enemy_balance_id = "unknown"
			rejected(enemy, modifier, reason)
			enemy.free()
		var armored := spawn_enemy(ARMORED)
		rejected(armored, modifier, "Armored Orc")
		armored.free()
		var arena: Node2D = load("res://Scene/Tutorial/training_world.gd").new()
		add_child(arena)
		var trainee: BaseEnemy = SCENES[0].instantiate()
		arena.add_child(trainee)
		trainee.set_physics_process(false)
		rejected(trainee, modifier, "Actual tutorial arena ancestor")
		arena.free()
		var queued := spawn_enemy(SCENES[0])
		queued.queue_free()
		rejected(queued, modifier, "queued for deletion")
		queued.free()
	for modifier in ["", "fortified", "swift", "TOUGH", "ELITE", "FORTIFIED ", " SWIFT"]:
		var enemy := spawn_enemy(SCENES[0])
		rejected(enemy, modifier, "invalid " + modifier)
		enemy.free()
	check(BALANCE.ENEMY_STATS == balance_before, "shared balance dictionary unchanged")
	for id in resources_before:
		check(BALANCE.ENEMY_RESOURCES[id].to_dictionary() == resources_before[id], "balance resource unchanged: " + id)
	await test_spawn_lifecycle()
	await test_room_clearing_and_rewards()
	OS.remove_logger(runtime_errors)
	for message in runtime_errors.messages:
		printerr("[RUNTIME] ", message)
	check(runtime_errors.messages.is_empty(), "Elite runtime has no script/runtime errors")
	print("ELITE RUNTIME RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func make_dungeon(floor_number: int) -> TileMap:
	var world = WORLD.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	gen.set_script(ManualDungeon)
	world.remove_child(gen)
	world.free()
	gen.map_seed = "FLOOR-INIT"
	gen.current_level = floor_number
	gen.generate_dungeon()
	return gen

func spawn_signature(gen: TileMap) -> Array:
	var signature: Array = []
	for room_index in gen.room_managers:
		if gen.room_types[room_index] != gen.RoomType.COMBAT:
			continue
		var manager = gen.room_managers[room_index]
		var spawns: Array = gen.planned_enemy_spawns[room_index]
		check(manager.enemies.size() == spawns.size(), "Lifecycle spawn count matches plan")
		var assignment: Dictionary = gen.planned_elite_assignments[room_index]
		for spawn_index in range(manager.enemies.size()):
			var enemy: BaseEnemy = manager.enemies[spawn_index]
			var modifier := str(assignment.get("modifier", "")) if int(assignment.get("spawn_index", -1)) == spawn_index else ""
			check(enemy.is_elite == (not modifier.is_empty()) and enemy.elite_modifier == modifier, "Lifecycle Elite identity matches planned index")
			if spawn_index < spawns.size():
				check(enemy.global_position.is_equal_approx(gen.to_global(gen.map_to_local(spawns[spawn_index].cell))), "Lifecycle spawn position matches plan")
			signature.append([room_index, spawn_index, enemy.enemy_balance_id, enemy.position, enemy.hp, enemy.max_hp, enemy.speed, modifier])
	return signature

func test_spawn_lifecycle() -> void:
	var gen := make_dungeon(5)
	var plan: Array = gen.planned_elite_assignments.duplicate(true)
	gen.plan_elite_assignments()
	gen.plan_elite_assignments()
	check(gen.planned_elite_assignments == plan, "Repeated planning preserves assignments")
	add_child(gen)
	var notifications: Array = []
	gen.entities_initialized.connect(func(): notifications.append(true))
	gen.spawn_entities()
	var before := spawn_signature(gen)
	var child_count := gen.get_child_count()
	gen.spawn_entities()
	SPAWNER.spawn_entities(gen)
	check(gen.get_child_count() == child_count, "Repeated public/direct spawning does not duplicate entities or managers")
	check(spawn_signature(gen) == before, "Repeated spawning preserves instances' stats, positions and Elite identity")
	check(notifications.size() == 1, "Initialization signal emitted once per floor")
	check(gen.planned_elite_assignments == plan, "Spawning never duplicates or rewrites assignments")
	# next_level() owns removal of old entities and queues the new spawn pass.
	var old_enemies: Array = []
	for manager in gen.room_managers.values():
		old_enemies.append_array(manager.enemies)
	gen.next_level()
	await get_tree().process_frame
	await get_tree().process_frame
	var fresh := make_dungeon(6)
	check(gen.planned_elite_assignments == fresh.planned_elite_assignments, "Floor transition recomputes assignments without stale entries")
	check(notifications.size() == 2 and gen.entities_ready, "Next floor initializes exactly once")
	var old_removed := true
	for enemy in old_enemies:
		old_removed = old_removed and not is_instance_valid(enemy)
	check(old_removed, "Floor transition removes old normal and Elite enemies")
	var after := spawn_signature(gen)
	print("[TRACE] elite lifecycle floor5=%s floor6=%s" % [str(before).sha256_text(), str(after).sha256_text()])
	gen.free()
	fresh.current_level = 0
	fresh.generate_dungeon()
	var no_elites := true
	for assignment in fresh.planned_elite_assignments:
		no_elites = no_elites and assignment.is_empty()
	check(no_elites and not fresh.entities_ready, "Regeneration clears prior assignments and spawn readiness")
	fresh.free()
	await get_tree().process_frame

func reward_signature(parent: Node) -> Array:
	var coins := 0
	var items: Array = []
	for child in parent.get_children():
		if child.get_script() == GameManager.COIN_PICKUP_SCRIPT:
			coins += child.value
		if child.get("item_data") is ItemData:
			items.append(child.item_data.item_name)
	items.sort()
	return [coins, items]

func test_room_clearing_and_rewards() -> void:
	# Same seed, loot seed, kill index and pity state for normal / both Elites.
	var normal_rewards: Array = []
	for modifier in ["", "FORTIFIED", "SWIFT"]:
		GameManager.start_new_run("ELITE-REWARDS", false, [])
		GameManager.current_level = 5
		GameManager.potion_kills_without_drop = GameManager.POTION_PITY_KILLS
		var map := RoomMap.new()
		add_child(map)
		var room = ROOM.instantiate()
		room.tilemap = map
		room.room_index = 1
		room.entrances = [Vector2i(0, 0)]
		map.add_child(room)
		# Use a real TileMap door layer; unlocking must remove its occupied cell.
		var tiles := TileSet.new()
		var source := TileSetAtlasSource.new()
		source.texture = GradientTexture2D.new()
		source.texture_region_size = Vector2i(16, 16)
		source.create_tile(Vector2i(1, 3))
		tiles.add_source(source, 0)
		map.tile_set = tiles
		while map.get_layers_count() <= 2:
			map.add_layer(-1)
		var enemy: BaseEnemy = SCENES[0].instantiate()
		enemy.combat_floor = 5
		enemy.loot_seed = 12345
		map.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.drop_chance = 1.0 # Exercise the existing equipment path deterministically.
		if not modifier.is_empty():
			check(ELITE.apply_modifier(enemy, modifier), "Room fixture applies " + modifier)
		room.enemies.append(enemy)
		room.lock_room()
		check(map.get_cell_source_id(2, Vector2i.ZERO) == 0, "Room doors close before combat")
		var hp_before := enemy.hp
		enemy.take_damage(1)
		check(enemy.hp == hp_before - 1 and not enemy.is_dead and not room.is_cleared, "Elite takes normal nonlethal damage: " + modifier)
		enemy.take_damage(enemy.hp)
		enemy.take_damage(999)
		enemy._die()
		check(GameManager.enemies_killed == 1, "Elite kill registration occurs once: " + modifier)
		enemy.drop_loot()
		enemy.drop_loot()
		await get_tree().process_frame
		await get_tree().process_frame
		var rewards := reward_signature(map)
		if modifier.is_empty():
			normal_rewards = rewards
		var expected_coins := 6 if modifier.is_empty() else roundi(6.0 * 1.5)
		check(rewards[0] == expected_coins and normal_rewards[0] == 6 and rewards[1] == normal_rewards[1] and rewards[1].size() == 2, "Approved Elite coins; identical equipment/potion rewards: " + modifier)
		var deadline := Time.get_ticks_msec() + 5000
		while is_instance_valid(enemy) and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		check(not is_instance_valid(enemy), "Enemy removed through death animation: " + modifier)
		check(room.is_cleared and not room.is_locked and map.cleared == 1, "Final Elite clears Combat Room once: " + modifier)
		check(map.get_cell_source_id(2, Vector2i.ZERO) == -1, "Room doors unlock: " + modifier)
		check(GameManager.enemies_killed == 1, "Animation completion never duplicates kill accounting: " + modifier)
		check(reward_signature(map) == rewards, "Animation completion never duplicates equipment/potion/coin drops: " + modifier)
		print("[TRACE] elite room modifier=%s rewards=%s kills=%d cleared=%d" % [modifier, str(rewards), GameManager.enemies_killed, map.cleared])
		map.free()
		await get_tree().process_frame
