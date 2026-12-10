extends Node2D

## Scripted combat in an unmodified production dungeon. Navigation shortcut to
## the selected room is explicit; no Elite injection, damage calls or stat buffs.
const SUPPORT = preload("res://tests/test_elite_enemy_runtime.gd")
var passed := 0
var failed := 0
var errors := SUPPORT.ERRORS.RuntimeErrors.new()
var shots := 0

# Test input adapter only: keep Ada's production combat and replay recording,
# while supplying world-space aim without the unattended desktop's cursor.
class ProbeAda extends "res://Scene/Character/AdaWong/ada_wong.gd":
	var probe_aim := Vector2.ZERO
	func get_aim_world_position() -> Vector2:
		return probe_aim

func _ready() -> void:
	OS.add_logger(errors)
	run.call_deferred()
	get_tree().create_timer(150.0).timeout.connect(func():
		printerr("[FAIL] Gameplay probe timed out")
		get_tree().quit(1))

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", label)

func capture(tag: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/elite_commit8/gameplay_" + tag + ".png")

func controls(direction: Vector2, attack: bool) -> void:
	for pair in [["move_left", direction.x < -0.2], ["move_right", direction.x > 0.2], ["move_up", direction.y < -0.2], ["move_down", direction.y > 0.2], ["attack", attack]]:
		if pair[1]: Input.action_press(pair[0])
		else: Input.action_release(pair[0])

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://.godot/elite_commit8")
	var hero_index := 2
	var seed_text := "ELITE-ECONOMY-21"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--hero-index="): hero_index = int(argument.get_slice("=", 1))
		if argument.begins_with("--seed="): seed_text = argument.get_slice("=", 1)
	if hero_index < 0 or hero_index >= GameManager.CHARACTER_SCENES.size():
		printerr("[FAIL] Invalid probe hero index")
		get_tree().quit(1)
		return
	GameManager.selected_character_index = hero_index
	GameManager.selected_character_scene = GameManager.CHARACTER_SCENES[hero_index]
	GameManager.start_new_run(seed_text, false, [])
	if hero_index == 8:
		var template := GameManager.selected_character_scene.instantiate()
		template.set_script(ProbeAda)
		var aimed_scene := PackedScene.new()
		check(aimed_scene.pack(template) == OK, "Ada probe input adapter preserves production scene")
		template.free()
		GameManager.selected_character_scene = aimed_scene
	var world := SUPPORT.WORLD.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	add_child(world)
	for frame in range(20): await get_tree().physics_frame
	check(gen.current_level == 1 and gen.entities_ready and GameManager.current_level == 1, "Actual production dungeon starts Floor1")
	var hero: BasePlayer = gen.the_player
	for frame in range(300):
		if hero.get("intro_active") != true: break
		await get_tree().physics_frame
	var manager: Node = null
	var elite: BaseEnemy = null
	for index in range(gen.planned_elite_assignments.size()):
		if not gen.planned_elite_assignments[index].is_empty():
			manager = gen.room_managers[index]
			elite = manager.enemies[gen.planned_elite_assignments[index].spawn_index]
			break
	check(elite != null, "Fixed seed produces Elite through production planner")
	if elite == null:
		get_tree().quit(1)
		return
	var assignment: Dictionary = gen.planned_elite_assignments[manager.room_index].duplicate(true)
	var config: Dictionary = SUPPORT.BALANCE.get_enemy_stats(elite.enemy_balance_id)
	check(elite.max_hp == (roundi(float(config.hp) * 1.4) if elite.elite_modifier == "FORTIFIED" else config.hp), "Floor1 Elite HP matches approved contract")
	check(is_equal_approx(elite.speed, float(config.speed) * (1.25 if elite.elite_modifier == "SWIFT" else 1.0)), "Floor1 Elite speed matches approved contract")
	var initial := {"seed": GameManager.current_seed, "room": manager.room_index, "assignment": assignment, "species": elite.enemy_balance_id, "hp": elite.hp, "speed": elite.speed, "hero": hero.hero_balance_id, "hero_hp": hero.hp, "hero_armor": hero.current_armor, "room_enemies": manager.enemies.size()}
	print("[TRACE] gameplay initial ", JSON.stringify(initial))
	await capture("start")
	# Fixture navigation shortcut only; actual RoomManager observes hero entry.
	# Enter on a safe interior floor cell, as a player arriving from a corridor
	# would, rather than teleporting into the middle of six occupied spawn cells.
	var entry: Vector2 = manager.global_position
	var clearance := -1.0
	for x in range(manager.room_rect.position.x + 2, manager.room_rect.end.x - 2):
		for y in range(manager.room_rect.position.y + 2, manager.room_rect.end.y - 2):
			var cell := Vector2i(x, y)
			if not gen.is_valid_entity_spawn_cell(cell): continue
			var point: Vector2 = gen.to_global(gen.map_to_local(cell))
			var nearest := INF
			for enemy in manager.enemies: nearest = minf(nearest, point.distance_to(enemy.global_position))
			if nearest > clearance:
				clearance = nearest
				entry = point
	hero.global_position = entry
	for frame in range(12): await get_tree().physics_frame
	var camera := hero.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()
		camera.force_update_scroll()
	check(manager.is_locked and elite.is_active, "Actual hero entry activates room and enemy AI")
	await capture("elite_room")
	var audit := {"expected": 0, "spawned": 0, "seen": {}, "kills": []}
	var kill_observer := func(_floor: int, kill_index: int):
		for enemy in manager.enemies:
			if not is_instance_valid(enemy) or not enemy.is_dead or audit.seen.has(enemy.get_instance_id()): continue
			audit.seen[enemy.get_instance_id()] = true
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s|coins|%d" % [GameManager.current_seed, kill_index])
			var normal: int = GameManager.roll_kill_coin_reward(enemy.enemy_balance_id, false, rng)
			var expected := roundi(float(normal) * 1.5) if enemy.is_elite else normal
			audit.expected += expected
			audit.kills.append([kill_index, enemy.enemy_balance_id, enemy.elite_modifier, normal, expected])
	var pickup_observer := func(child: Node):
		if child.get_script() == GameManager.COIN_PICKUP_SCRIPT: audit.spawned += child.value
	GameManager.stats_updated.connect(kill_observer)
	gen.child_entered_tree.connect(pickup_observer)
	var start := Time.get_ticks_msec()
	var elite_ref: WeakRef = weakref(elite)
	var elite_dead_at := -1
	var moves := 0
	var position_before := hero.global_position
	for frame in range(5400):
		await get_tree().physics_frame
		if frame == 60: await capture("combat")
		if hero.is_dead or manager.is_cleared: break
		var living: Array = manager.enemies.filter(func(enemy): return is_instance_valid(enemy) and not enemy.is_dead)
		if living.is_empty():
			controls(Vector2.ZERO, false)
			continue
		living.sort_custom(func(a, b): return a.global_position.distance_squared_to(hero.global_position) < b.global_position.distance_squared_to(hero.global_position))
		var target: BaseEnemy = living[0]
		var aim := hero.get_global_transform_with_canvas() * (hero.to_local(target.global_position) + Vector2(0, -10))
		if hero is ProbeAda:
			hero.probe_aim = target.global_position + Vector2(0, -10)
		else:
			Input.warp_mouse(aim)
		var delta := target.global_position + Vector2(-16, 0) - hero.global_position
		var direction := delta.normalized() if delta.length() > 5 else Vector2.ZERO
		for enemy in living:
			if enemy.get("is_preparing_pounce") == true and hero.global_position.distance_to(enemy.global_position) < 120:
				var pounce_direction: Vector2 = enemy.pounce_direction
				direction = Vector2(-pounce_direction.y, pounce_direction.x)
				break
		if direction != Vector2.ZERO: direction = gen.get_smart_steer_direction(hero.global_position, direction)
		# Alternate press/release for the production just-pressed attack API.
		var attack := frame % 24 == 0
		if attack: shots += 1
		controls(direction, attack)
		if hero.can_use_skill and target.global_position.distance_to(hero.global_position) < 45:
			hero.pending_q_skill = true
		# The generic probe already uses Q. Ada also needs her production
		# defensive kick when this melee-oriented bot enters contact range.
		if hero.hero_balance_id == "ada_wong" and hero.rmb_cd <= 0.0 and target.global_position.distance_to(hero.global_position) < 52:
			hero.pending_rmb_skill = true
		if hero.global_position.distance_to(position_before) > 2: moves += 1
		position_before = hero.global_position
		var observed: BaseEnemy = elite_ref.get_ref()
		if elite_dead_at < 0 and (observed == null or observed.is_dead):
			elite_dead_at = Time.get_ticks_msec() - start
			await capture("elite_defeated")
	controls(Vector2.ZERO, false)
	check(moves > 0 and shots > 0, "Scripted input actually moves hero and issues attacks")
	check(elite_dead_at >= 0 and not hero.is_dead and manager.is_cleared, "Unbuffed hero defeats Elite and clears actual Combat Room")
	GameManager.stats_updated.disconnect(kill_observer)
	gen.child_entered_tree.disconnect(pickup_observer)
	check(audit.expected == audit.spawned and audit.kills.size() == manager.enemies.size(), "Actual kill-index coin totals include exactly one rounded Elite bonus")
	var result := {"initial": initial, "elapsed_ms": Time.get_ticks_msec() - start, "elite_ttk_ms": elite_dead_at, "hero_dead": hero.is_dead, "hero_hp": hero.hp, "hero_armor": hero.current_armor, "room_cleared": manager.is_cleared, "kills": GameManager.enemies_killed, "attacks": shots, "movement_frames": moves, "coins_credited": GameManager.run_coins, "coin_audit": audit.kills, "expected_coins": audit.expected, "spawned_coins": audit.spawned}
	print("[TRACE] gameplay result ", JSON.stringify(result))
	await capture("room_result")
	if not hero.is_dead and manager.is_cleared: await verify_descent(gen, hero, result)
	var file := FileAccess.open("res://.godot/elite_commit8/gameplay.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "  "))
	file.close()
	world.free()
	await get_tree().process_frame
	OS.remove_logger(errors)
	for message in errors.messages: printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty(), "Gameplay has no runtime errors")
	print("ELITE GAMEPLAY RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func verify_descent(gen: TileMap, hero: BasePlayer, result: Dictionary) -> void:
	# Separate lifecycle fixture: finish the real boss through its damage API.
	# This verifies death->portal->perk->descent, not a player-earned boss victory.
	var boss_room = gen.room_managers[gen.room_types.find(gen.RoomType.BOSS)]
	var boss: Node2D = boss_room.enemies[0]
	boss_room.lock_room()
	boss.set_physics_process(false)
	boss.take_damage(boss.hp)
	for frame in range(360):
		await get_tree().physics_frame
		if boss_room.is_cleared: break
	var portals: Array = get_tree().get_nodes_in_group("descent_portals").filter(func(node): return gen.is_ancestor_of(node))
	check(boss_room.is_cleared and portals.size() == 1, "Actual boss death lifecycle creates one descent portal")
	if portals.is_empty(): return
	var portal: Node2D = portals[0]
	hero.global_position = portal.global_position
	await get_tree().create_timer(1.0).timeout
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	for attempt in range(8):
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame
		if portal.is_teleporting: break
		var released := event.duplicate() as InputEventKey
		released.pressed = false
		Input.parse_input_event(released)
		await get_tree().create_timer(0.1).timeout
	check(portal.is_teleporting, "Actual E input activates production portal")
	var ui := hero.get_node_or_null("GameUi")
	if ui != null and ui.perk_modal != null and ui.perk_modal.visible:
		var buttons: Array = ui.perk_modal._cards_container.find_children("*", "Button", true, false)
		if not buttons.is_empty(): buttons[0].pressed.emit()
	for frame in range(30): await get_tree().process_frame
	check(gen.current_level == 2 and gen.entities_ready and GameManager.current_level == 2, "Portal/perk callback initializes Floor2 without softlock")
	result["descent_fixture"] = {"boss_completion": "controlled damage API, not bot combat", "floor": gen.current_level, "entities_ready": gen.entities_ready}
	await capture("floor2")
