extends Node
## Run through run_tutorial_verification.py --suites test_gameplay_integration_smoke
## Keep the authored world intact; policy/balance coverage belongs to other suites.
const SaveGuard = preload("res://tests/save_guard.gd")
const Integration = preload("res://tests/test_enemy_ai_integration.gd")
const SEED := "GAMEPLAY-SMOKE-1"
var guard: RefCounted
var errors := Integration.RuntimeErrors.new()
var world: Node
var passed := 0
var failed := 0
var finished := false

func _ready() -> void:
	guard = SaveGuard.new()
	OS.add_logger(errors)
	get_tree().create_timer(20.0).timeout.connect(_timeout)
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("[PASS] " if ok else "[FAIL] ", label)

func _timeout() -> void:
	if finished: return
	check(false, "Gameplay initialization completes within 20 seconds")
	await finish()

func _run() -> void:
	GameManager.set_character_by_index(2) # Pyrois, independent of the saved selection.
	GameManager.start_new_run(SEED)
	var run_id: int = GameManager.run_id
	var packed := load(GameManager.DUNGEON_SCENE) as PackedScene
	check(packed != null, "Production dungeon scene loads")
	if packed == null:
		await finish()
		return
	world = packed.instantiate()
	var dungeon = world.get_node_or_null("TileMap")
	check(dungeon != null, "Production scene owns its dungeon generator")
	if dungeon == null:
		await finish()
		return
	var initialized: Array = []
	dungeon.entities_initialized.connect(func(): initialized.append(true))
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	# Bounded polling also catches a deferred spawn that never emits readiness.
	for unused in 120:
		if dungeon.entities_ready: break
		await get_tree().physics_frame
	check(dungeon.entities_ready and initialized.size() == 1, "Deferred production initialization completes exactly once")
	var hero = dungeon.the_player
	check(is_instance_valid(hero) and dungeon.is_ancestor_of(hero), "Production spawner owns a live hero")
	if not is_instance_valid(hero):
		await finish()
		return
	check(hero.scene_file_path == GameManager.selected_character_scene.resource_path,
		"Spawner uses the selected production hero scene")
	check(hero.is_in_group("player") and hero.can_process() and not hero.is_dead and hero.hp > 0,
		"Hero is registered, alive and processing")
	check(is_instance_valid(hero.inventory) and hero.inventory.is_inside_tree(), "Hero inventory initializes in the live world")
	check(dungeon.tile_set != null and not dungeon.get_used_cells(0).is_empty(), "Authored tileset paints a nonempty dungeon")
	check(dungeon.generated_rooms.size() == dungeon.num_rooms and dungeon.room_types[0] == dungeon.RoomType.START,
		"Authored room count and start room initialize")
	check(dungeon.get_player_room_index() == 0, "Hero starts in the generated start room")
	check(GameManager.current_seed == SEED and dungeon.map_seed == SEED and GameManager.run_id == run_id
		and GameManager.current_level == 1 and dungeon.current_level == 1 and not GameManager.is_replaying,
		"World preserves the fresh run seed, identity, floor and live mode")
	check(is_instance_valid(dungeon.active_boss), "Production boss initializes with the dungeon")
	var combat: Node = null
	var total_enemies := 0
	var valid_rooms := true
	for index in range(dungeon.room_types.size()):
		if dungeon.room_types[index] != dungeon.RoomType.COMBAT: continue
		var room = dungeon.room_managers.get(index)
		if not is_instance_valid(room):
			valid_rooms = false
			continue
		if combat == null: combat = room
		valid_rooms = valid_rooms and room.tilemap == dungeon and room.room_index == index \
			and not room.is_locked and not room.is_cleared and not room.entrances.is_empty() \
			and room.get_node("CollisionShape2D").shape != null \
			and room.enemies.size() == dungeon.planned_enemy_spawns[index].size() and not room.enemies.is_empty()
		for enemy in room.enemies:
			total_enemies += 1
			valid_rooms = valid_rooms and is_instance_valid(enemy) and enemy.is_inside_tree() \
				and dungeon.is_ancestor_of(enemy) and enemy.is_in_group("enemies") \
				and enemy.hp > 0 and not enemy.is_active and enemy.player == hero
	check(combat != null and total_enemies > 0 and valid_rooms,
		"Generated combat rooms wire live dormant enemies, hero targets, entrances and collision resources")
	if combat != null:
		# Enter through production physics detection, without calling lock_room().
		hero.global_position = dungeon.to_global(dungeon.map_to_local(combat.room_rect.get_center()))
		for unused in 30:
			await get_tree().physics_frame
			if combat.is_locked: break
		check(combat.is_locked and not combat.is_cleared and dungeon.visited_rooms.has(combat.room_index),
			"Real hero entry activates the generated combat room")
		var active := true
		for enemy in combat.enemies: active = active and enemy.is_active
		check(active, "Room activation reaches every spawned enemy")
		var sealed := true
		for cell in combat.entrances: sealed = sealed and dungeon.get_cell_source_id(2, cell) != -1
		check(sealed, "Combat entry seals the generated entrances")
	await finish()

func finish() -> void:
	if finished: return
	finished = true
	if is_instance_valid(world): world.free()
	await get_tree().process_frame
	await get_tree().process_frame
	guard.restore()
	check(guard.is_restored(), "SaveGuard restores the original save bytes")
	OS.remove_logger(errors)
	for message in errors.messages: printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty(), "Initialization, activation and teardown have no script/runtime errors")
	print("TEST RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("[GAMEPLAY_INTEGRATION_SMOKE_COMPLETE]")
	get_tree().quit(1 if failed else 0)
