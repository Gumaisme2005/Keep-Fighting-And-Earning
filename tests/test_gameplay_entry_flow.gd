extends "res://tests/tutorial_hall_test_support.gd"
## One continuous production run; detailed selection/tutorial/portal cases stay in their suites.
const SaveGuard = preload("res://tests/save_guard.gd")
const Integration = preload("res://tests/test_enemy_ai_integration.gd")
const SEED := "GAMEPLAY-ENTRY-2"
const HERO_INDEX := 6 # Select Miyabi instead of the fresh profile's default Pyrois.
var guard: RefCounted
var errors := Integration.RuntimeErrors.new()
var finished := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The shared runner supplies a fresh project and save profile for this suite.
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("Tutorial Verification "):
		printerr("[FAIL] Run entry flow through run_tutorial_verification.py with an isolated save profile")
		get_tree().quit(1)
		return
	guard = SaveGuard.new()
	OS.add_logger(errors)
	get_tree().create_timer(60.0).timeout.connect(_timeout)
	_run.call_deferred()

func _timeout() -> void:
	if finished: return
	check(false, "Entry flow completes within 60 seconds")
	await _finish()

func wait_scene(path: String) -> Node:
	for unused in 600:
		await ticks(1)
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == path and scene.is_node_ready(): return scene
	return null

func _run() -> void:
	var initial_run: int = GameManager.run_id
	var menu: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await ticks(3)
	check(menu.scene_file_path == "res://Menu/main menu/main_menu.tscn" and menu.start_button.is_visible_in_tree(),
		"Real Main Menu exposes the connected START button")
	GameManager.set_seed_mode(GameManager.SEED_MODE_CUSTOM)
	GameManager.custom_seed = SEED
	await click_control(menu.start_button)
	hall = await wait_scene(GameManager.GUILD_HALL_SCENE)
	check(hall != null and not is_instance_valid(menu), "Main Menu START transitions to the production Guild Hall")
	if hall == null:
		await _finish()
		return
	var run_id: int = GameManager.run_id
	check(run_id == initial_run + 1 and GameManager.current_seed == SEED and GameManager.hall_selecting
		and hall.hero == null, "START creates exactly one fixed-seed run before hero selection")
	await ticks(3)
	var display_hero: Node2D = hall.hall_hero_node(HERO_INDEX)
	var screen: Vector2 = get_viewport().get_canvas_transform() * display_hero.global_position
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = screen
	click.pressed = true
	get_viewport().push_input(click, true)
	await ticks(1)
	click = click.duplicate()
	click.pressed = false
	get_viewport().push_input(click, true)
	await ticks(3)
	var select = hall.get_node("HeroSelect")
	check(select.panel != null and select.panel.index == HERO_INDEX, "World click opens the chosen hero's production selection UI")
	if select.panel == null:
		await _finish()
		return
	await key(KEY_ENTER) # HeroSelectUI's production keyboard START action.
	for unused in 300:
		if is_instance_valid(hall.hero) and is_instance_valid(hall.tutorial_host) and hall.tutorial_host.mode == "consent": break
		await ticks(1)
	host = hall.tutorial_host
	check(is_instance_valid(hall.hero) and not GameManager.hall_selecting and GameManager.selected_character_index == HERO_INDEX,
		"Selection START creates the requested playable hero")
	check(is_instance_valid(host) and host.mode == "consent" and host.ui.modal.visible,
		"Fresh production run presents optional tutorial consent")
	if not is_instance_valid(host) or host.mode != "consent":
		await _finish()
		return
	await click_control(host.ui.secondary) # Production Not Now; never force host/session state.
	await ticks(5)
	var hero: CharacterBody2D = hall.hero
	check(host.mode == "hall" and (not is_instance_valid(host.ui) or not host.ui.modal.visible) and hero.can_process()
		and get_tree().get_nodes_in_group("training_player").is_empty() and not get_tree().paused,
		"Not Now releases tutorial input ownership back to the original hero")
	var hero_id := hero.get_instance_id()
	var before := carryover(hero)
	var portal: Node = hall.get_node("Props/RuneSword")
	# Match existing portal fixtures: position within talk range, then use real input/UI.
	hero.global_position = portal.global_position + Vector2(0, 12)
	await ticks(5)
	await key(KEY_E, "interact")
	check(portal.shop != null, "Interact opens the production Rune Portal confirmation")
	if portal.shop == null:
		await _finish()
		return
	await choose_portal(portal.shop, true)
	check(portal.teleporting and get_tree().paused, "Confirmation starts the owned portal transition")
	var world := await wait_scene(GameManager.DUNGEON_SCENE)
	check(world != null, "Portal transitions to the production dungeon scene")
	if world == null:
		await _finish()
		return
	var dungeon = world.get_node("TileMap")
	for unused in 120:
		if dungeon.entities_ready and not get_tree().paused: break
		await ticks(1)
	await ticks(2) # The handoff queues the old hall for deferred deletion.
	check(not is_instance_valid(hall), "Completed portal handoff frees the Guild Hall")
	check(dungeon.entities_ready and is_instance_valid(hero) and dungeon.the_player == hero
		and hero.get_instance_id() == hero_id and hero.get_parent() == dungeon
		and hero.scene_file_path == GameManager.CHARACTER_SCENES[HERO_INDEX].resource_path,
		"Dungeon retains the selected hero instance through the actual scene handoff")
	check(GameManager.current_seed == SEED and dungeon.map_seed == SEED and GameManager.run_id == run_id
		and GameManager.current_level == 1 and dungeon.current_level == 1, "Handoff preserves seed/run identity and enters Floor 1")
	check(carryover(hero) == before, "HP, max HP, armor, inventory, equipment and wallet survive the portal unchanged")
	check(not get_tree().paused and hero.can_process() and not hero.is_training()
		and dungeon.get_player_room_index() == 0, "Hero is playable in the dungeon start room")
	await enter_first_combat(dungeon, hero)
	await _finish()

func carryover(hero: Node) -> Dictionary:
	var state := {"hp": hero.hp, "max_hp": hero.max_hp, "armor": hero.current_armor,
		"coins": GameManager.coins, "bag": [], "equipment": []}
	for item in hero.inventory.bag:
		state.bag.append([item, item.stack_count] if item != null else null)
	for item in hero.inventory.equipment.values():
		state.equipment.append([item, item.stack_count] if item != null else null)
	return state

func enter_first_combat(dungeon: TileMap, hero: CharacterBody2D) -> void:
	# Find the nearest reachable combat interior on the authored floor. Walk the
	# resulting cell path with gameplay input; do not teleport or call lock_room().
	var start: Vector2i = dungeon.local_to_map(dungeon.to_local(hero.global_position))
	var queue: Array[Vector2i] = [start]
	var previous := {start: start}
	var cursor := 0
	var room: Node = null
	var target := start
	while cursor < queue.size() and cursor < 20000:
		var cell := queue[cursor]
		cursor += 1
		for index in dungeon.room_managers:
			var candidate = dungeon.room_managers[index]
			if not candidate.is_boss_room and candidate.room_rect.grow(-2).has_point(cell):
				room = candidate
				target = cell
				break
		if room != null: break
		for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var next: Vector2i = cell + direction
			if previous.has(next) or dungeon._is_cell_wall_or_door(next): continue
			previous[next] = cell
			queue.append(next)
	check(room != null, "Start room has a walkable route to the first reachable combat room")
	if room == null: return
	var path: Array[Vector2i] = []
	while target != start:
		path.push_front(target)
		target = previous[target]
	check(not room.is_locked and not room.enemies.is_empty(), "First combat room has dormant enemies before entry")
	for cell in path:
		var point: Vector2 = dungeon.to_global(dungeon.map_to_local(cell))
		for unused in 30:
			if room.is_locked or hero.global_position.distance_to(point) < 2.0: break
			var offset := point - hero.global_position
			release_inputs()
			Input.action_press(("move_right" if offset.x > 0 else "move_left") if absf(offset.x) > absf(offset.y)
				else ("move_down" if offset.y > 0 else "move_up"))
			await ticks(1)
		release_inputs()
		if room.is_locked: break
	await ticks(2)
	check(room.is_locked and not room.is_cleared and dungeon.get_player_room_index() == room.room_index,
		"Walking from the start room activates and locks the first combat room")
	var active: bool = not room.enemies.is_empty()
	for enemy in room.enemies: active = active and is_instance_valid(enemy) and enemy.is_active and enemy.player == hero
	check(active, "First room activates its spawned enemies against the carried-over hero")
	var sealed: bool = not room.entrances.is_empty()
	for cell in room.entrances: sealed = sealed and dungeon.get_cell_source_id(2, cell) != -1
	check(sealed, "Production room entry seals every entrance")

func _finish() -> void:
	if finished: return
	finished = true
	release_inputs()
	get_tree().paused = false
	var scene := get_tree().current_scene
	if is_instance_valid(scene) and scene != self: scene.free()
	await ticks(2)
	guard.restore()
	check(guard.is_restored(), "SaveGuard restores the pre-test run save")
	OS.remove_logger(errors)
	for message in errors.messages: printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty(), "Entry flow and cleanup produce no script/runtime errors")
	print("TEST RESULTS: %d PASSED, %d FAILED" % [passed_count, failed_count])
	print("[GAMEPLAY_ENTRY_FLOW_COMPLETE]")
	get_tree().quit(1 if failed_count else 0)
