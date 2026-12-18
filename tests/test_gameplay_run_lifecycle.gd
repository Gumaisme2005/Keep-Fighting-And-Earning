extends "res://tests/test_gameplay_entry_flow.gd"
## Two live runs in one process. Reuse Entry Flow's input, portal and walking
## helpers, isolated-profile guard, SaveGuard, logger and 60-second watchdog.
var old_nodes: Array[WeakRef] = []
const RETRY_RESET_PRECONDITIONS := {
	"floor_vitality_gained": 2, "potion_max_hp_gained": 4,
	"potion_cooldown_remaining": 15.0, "thorns_cooldown_remaining": 12.0,
	"armor_break_cooldown_remaining": 9.0, "lightning_cooldown_remaining": 6.0,
}

func _timeout() -> void:
	if finished: return
	check(false, "Run lifecycle completes within 60 seconds")
	await _finish()

func remember_tree(node: Node) -> void:
	old_nodes.append(weakref(node))
	for child in node.get_children(): remember_tree(child)

func old_run_freed() -> bool:
	for reference in old_nodes:
		if reference.get_ref() != null: return false
	return not old_nodes.is_empty()

func _run() -> void:
	var initial_run: int = GameManager.run_id
	var history_size: int = GameManager.run_history.size()
	var saved_seeds: Array = GameManager.saved_seeds.duplicate(true)
	GameManager.set_seed_mode(GameManager.SEED_MODE_CUSTOM)
	GameManager.custom_seed = SEED
	GameManager.set_character_by_index(2) # First run Pyrois; Retry selects Miyabi.
	GameManager.start_new_run(SEED)
	var first_run: int = GameManager.run_id
	var world: Node = load(GameManager.DUNGEON_SCENE).instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var dungeon = world.get_node("TileMap")
	for unused in 120:
		if dungeon.entities_ready: break
		await ticks(1)
	check(dungeon.entities_ready and first_run == initial_run + 1, "First production dungeon initializes a new run")
	var hero: CharacterBody2D = dungeon.the_player
	check(is_instance_valid(hero) and hero.hp > 0 and not hero.is_dead, "First run owns a live production hero")
	if not is_instance_valid(hero):
		await _finish()
		return
	await enter_first_combat(dungeon, hero)
	if failed_count:
		await _finish()
		return
	# Follow the production death -> deferred coin spawn -> natural homing pickup.
	# Reward-table and Elite multiplier policy stay in their existing suites.
	var room: Node = dungeon.room_managers[dungeon.get_player_room_index()]
	var victim: Node = room.enemies[0]
	var kills_before: int = GameManager.enemies_killed
	var wallet_before: int = GameManager.coins
	var earned_before: int = GameManager.run_coins
	check(get_tree().get_nodes_in_group("coin_pickups").is_empty(), "No unrelated coin pickup precedes the first kill")
	victim.take_damage(100000)
	await get_tree().process_frame
	await get_tree().process_frame
	check(GameManager.enemies_killed == kills_before + 1, "Production enemy death updates the first run kill count")
	var pickups: Array = get_tree().get_nodes_in_group("coin_pickups")
	var spawned_value := 0
	var owned := not pickups.is_empty()
	for coin in pickups:
		spawned_value += int(coin.value)
		owned = owned and coin.get_script() == GameManager.COIN_PICKUP_SCRIPT \
			and coin.run_id == first_run and dungeon.is_ancestor_of(coin) and not coin.is_collected()
	check(owned and spawned_value > 0, "Enemy death spawns real, uncollected coins owned by the first run")
	check(GameManager.coins == wallet_before and GameManager.run_coins == earned_before,
		"Coin spawn alone never credits the wallet or run rewards")
	for unused in 360:
		if get_tree().get_nodes_in_group("coin_pickups").is_empty() and not is_instance_valid(victim): break
		await ticks(1)
	check(not hero.is_dead and get_tree().current_scene == world
		and get_tree().get_nodes_in_group("coin_pickups").is_empty() and not is_instance_valid(victim),
		"Live hero naturally collects all kill coins before death or scene teardown")
	check(GameManager.coins == wallet_before + spawned_value
		and GameManager.run_coins == earned_before + spawned_value,
		"Wallet and run rewards increase exactly once by the collected coin value (%d)" % spawned_value)
	var wallet: int = GameManager.coins
	var earned: int = GameManager.run_coins
	var kills: int = GameManager.enemies_killed
	check(earned > 0 and kills > 0 and not GameManager.current_recording_frames.is_empty(),
		"First run has rewards, kills and recorded live input to reset")
	remember_tree(world) # Weak references also detect detached, unfreed nodes.
	var first_hero_id: int = hero.get_instance_id()
	var game_over: Control = world.get_node("CanvasLayer/game_over_menu")
	check(not game_over.visible and not get_tree().paused, "Game Over is hidden while the first run is active")
	# Wait out any legitimate hit invincibility; never force death or invincibility.
	for unused in 180:
		if not hero.is_invincible: break
		await ticks(1)
	hero.take_damage(hero.hp + hero.current_armor + 1000)
	check(hero.is_dead and hero.hp == 0 and not hero.is_physics_processing(), "Lethal production damage ends hero gameplay")
	for unused in 240:
		if game_over.visible: break
		await ticks(1)
	check(game_over.is_visible_in_tree() and get_tree().paused, "Production death delay displays Game Over and pauses gameplay")
	check(GameManager.run_history.size() == history_size + 1, "Death records exactly one completed run")
	if not game_over.is_visible_in_tree() or GameManager.run_history.is_empty():
		await _finish()
		return
	var completed: Dictionary = GameManager.run_history[0].duplicate(true)
	check(completed.seed == SEED and completed.hero_idx == 2 and completed.floor == 1
		and completed.kills == kills and completed.coins == earned and completed.has_replay,
		"Death history preserves the first hero, seed, floor, kills, rewards and replay")
	check(GameManager.coins == wallet and GameManager.read_wallet_file(GameManager.wallet_path) == wallet,
		"Death flushes the persistent wallet without awarding run coins twice")
	check(GameManager.run_coins == earned_before + spawned_value and completed.coins == earned_before + spawned_value
		and wallet == wallet_before + spawned_value and get_tree().get_nodes_in_group("coin_pickups").is_empty(),
		"Death animation and Game Over preserve exactly the collected reward with no late or duplicate credit")
	# Controlled preconditions for run-owned state: avoid lengthy boss/potion
	# setup. The real Game Over has already paused processing, so every value
	# remains nonzero until the real Retry calls start_new_run().
	check(get_tree().paused and hero.is_dead, "Reset preconditions are applied only after real Game Over")
	for property in RETRY_RESET_PRECONDITIONS:
		GameManager.set(property, RETRY_RESET_PRECONDITIONS[property])
		check(GameManager.get(property) == RETRY_RESET_PRECONDITIONS[property] and GameManager.get(property) > 0,
			"Before Retry, reset state is genuinely nonzero: " + property)
	check(GameManager.enemies_killed > 0 and GameManager.run_coins > 0
		and not GameManager.current_recording_frames.is_empty(), "Real kills, collected rewards and recording remain nonzero immediately before Retry")
	var retry: Button = game_over.get_node("MarginContainer/HBoxContainer/VBoxContainer/Retry_button")
	check(retry.is_visible_in_tree() and not retry.disabled, "Real Game Over Retry button is available while paused")
	await click_control(retry)
	hall = await wait_scene(GameManager.GUILD_HALL_SCENE)
	check(hall != null, "Clicking Retry transitions to the production Guild Hall")
	if hall == null:
		await _finish()
		return
	await ticks(3)
	check(old_run_freed(), "Retry frees every captured old world, hero, enemy, room and UI instance")
	check(GameManager.run_id == first_run + 1 and GameManager.hall_selecting and hall.hero == null
		and get_tree().get_nodes_in_group("player").is_empty(), "Retry creates exactly one new run awaiting hero selection")
	check(not get_tree().paused and get_tree().get_nodes_in_group("enemies").is_empty(), "Retry clears pause and old combat actors")
	check(GameManager.current_level == 1 and GameManager.enemies_killed == 0 and GameManager.run_coins == 0
		and GameManager.current_recording_frames.is_empty() and GameManager.replay_frames.is_empty()
		and not GameManager.is_replaying, "Retry resets floor, kills, run rewards and recording/replay state")
	for property in RETRY_RESET_PRECONDITIONS:
		check(GameManager.get(property) == 0, "Retry clears previously nonzero state: " + property)
	check(GameManager.read_wallet_file(GameManager.wallet_path) == wallet,
		"Retry preserves collected reward on disk without crediting old coins again")
	check(GameManager.current_seed == SEED and GameManager.custom_seed == SEED
		and GameManager.seed_mode == GameManager.SEED_MODE_CUSTOM and GameManager.coins == wallet
		and GameManager.saved_seeds == saved_seeds and GameManager.run_history[0] == completed,
		"Retry preserves the seed settings, wallet, saved seeds and completed history")
	var second_world: Node = await select_and_enter_retry()
	if second_world == null:
		await _finish()
		return
	var second = second_world.get_node("TileMap")
	var next_hero: CharacterBody2D = second.the_player
	check(is_instance_valid(next_hero) and next_hero.get_instance_id() != first_hero_id
		and next_hero.scene_file_path == GameManager.CHARACTER_SCENES[HERO_INDEX].resource_path
		and next_hero.hp == next_hero.max_hp and not next_hero.is_dead and next_hero.is_physics_processing(),
		"Second dungeon owns a fresh, healthy selected hero with active physics")
	check(GameManager.run_id == first_run + 1 and second.map_seed == SEED and second.current_level == 1
		and GameManager.enemies_killed == 0 and GameManager.run_coins == 0 and GameManager.coins == wallet,
		"Second dungeon handoff keeps the Retry identity, seed, reset statistics and persistent wallet")
	check(next_hero.potion_max_hp_gained == 0 and next_hero.floor_vitality_applied == 0
		and next_hero.potion_cooldown_remaining == 0.0,
		"Fresh hero inherits reset progression and cooldowns rather than old run bonuses")
	check(not get_tree().paused and not GameManager.hall_selecting and next_hero.can_process()
		and not next_hero.is_training() and get_tree().get_nodes_in_group("training_player").is_empty()
		and not second_world.get_node("CanvasLayer/game_over_menu").visible, "Second run has no stale Game Over, pause or tutorial input owner")
	var position_before: Vector2 = next_hero.global_position
	Input.action_press("move_right")
	await ticks(6)
	Input.action_release("move_right")
	check(next_hero.global_position.distance_to(position_before) > 1.0, "Fresh hero responds to gameplay movement after Retry")
	await enter_first_combat(second, next_hero)
	check(old_run_freed() and GameManager.run_history.size() == history_size + 1
		and GameManager.run_history[0] == completed, "Second combat leaves old instances freed and death history unchanged")
	await _finish()

func select_and_enter_retry() -> Node:
	# Use the actual world selection UI and its native keyboard START action.
	var display: Node2D = hall.hall_hero_node(HERO_INDEX)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = get_viewport().get_canvas_transform() * display.global_position
	event.pressed = true
	get_viewport().push_input(event, true)
	await ticks(1)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event, true)
	await ticks(3)
	var select: Node = hall.get_node("HeroSelect")
	check(select.panel != null and select.panel.index == HERO_INDEX, "Retry allows selecting a different hero through the world UI")
	if select.panel == null: return null
	await key(KEY_ENTER)
	for unused in 300:
		if is_instance_valid(hall.hero) and is_instance_valid(hall.tutorial_host) and hall.tutorial_host.mode == "consent": break
		await ticks(1)
	host = hall.tutorial_host
	check(is_instance_valid(host) and host.mode == "consent", "Retry offers optional tutorial through the normal hall flow")
	if not is_instance_valid(host) or host.mode != "consent": return null
	await click_control(host.ui.secondary)
	var portal: Node = hall.get_node("Props/RuneSword")
	hall.hero.global_position = portal.global_position + Vector2(0, 12)
	await ticks(5)
	await key(KEY_E, "interact")
	check(portal.shop != null, "Retry hero can interact with the production dungeon portal")
	if portal.shop == null: return null
	await choose_portal(portal.shop, true)
	var world: Node = await wait_scene(GameManager.DUNGEON_SCENE)
	check(world != null, "Retry portal enters the second production dungeon")
	if world == null: return null
	var dungeon = world.get_node("TileMap")
	for unused in 120:
		if dungeon.entities_ready and not get_tree().paused: break
		await ticks(1)
	await ticks(2)
	check(dungeon.entities_ready and not is_instance_valid(hall), "Second dungeon initializes and releases its hall")
	return world

func _finish() -> void:
	if finished: return
	finished = true
	release_inputs()
	get_tree().paused = false
	var scene: Node = get_tree().current_scene
	if is_instance_valid(scene) and scene != self: scene.free()
	await ticks(2)
	check(get_tree().get_nodes_in_group("player").is_empty()
		and get_tree().get_nodes_in_group("enemies").is_empty() and not get_tree().paused,
		"Cleanup releases all gameplay actors and pause")
	guard.restore()
	check(guard.is_restored(), "SaveGuard restores the pre-test save bytes")
	OS.remove_logger(errors)
	for message in errors.messages: printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty(), "Death, Retry, new combat and teardown have no script/runtime errors")
	print("TEST RESULTS: %d PASSED, %d FAILED" % [passed_count, failed_count])
	print("[GAMEPLAY_RUN_LIFECYCLE_COMPLETE]")
	get_tree().quit(1 if failed_count else 0)
