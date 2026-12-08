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
var passed := 0
var failed := 0

func _ready() -> void:
	run.call_deferred()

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
		for reason in ["boss", "dead", "zero_hp", "active", "damaged", "attacking", "legacy_elite"]:
			var enemy := spawn_enemy(SCENES[0])
			match reason:
				"boss": enemy.add_to_group("boss")
				"dead": enemy.is_dead = true
				"zero_hp": enemy.hp = 0
				"active": enemy.is_active = true
				"damaged": enemy.hp -= 1
				"attacking": enemy.is_attacking = true
				"legacy_elite": enemy.set_meta("is_elite", true)
			rejected(enemy, modifier, reason)
			enemy.free()
		var armored := spawn_enemy(ARMORED)
		rejected(armored, modifier, "Armored Orc")
		armored.free()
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
	print("ELITE RUNTIME RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)
