extends Node2D
## Tests for Dungeon Descent Portal (Scene/Map/portal.gd):
## 1. Never auto-teleports on touch (before or after the 0.8s spawn delay).
## 2. Requires pressing E ("interact" / KEY_E) while standing near the portal.
## 3. Shows prompt with unopened boss chest reminder, clears when chests open or leaving range.
## 4. Yields E to collectible WorldItems overlapping the player, without soft-locking when bag/potion cap is full.
## 5. Respects paused, dead, replay states, and ignores Area2D hitboxes in group "player".
## 6. End-to-end Boss Room flow: cross portal to open both boss chests without triggering, then press E to descend.

const PORTAL_SCENE := preload("res://Scene/Map/portal.tscn")
const WORLD_ITEM_SCENE := preload("res://Scene/Items/WorldItem/WorldItem.tscn")
const INVENTORY_SCRIPT := preload("res://Scene/Character/InventoryManager.gd")
const WORLD_SCENE := preload("res://world.tscn")
const SaveGuard := preload("res://tests/save_guard.gd")

var passed_count: int = 0
var failed_count: int = 0

class MockDungeonParent extends Node2D:
	var next_level_calls: int = 0
	func next_level() -> void:
		next_level_calls += 1

class MockChest extends Node2D:
	var is_boss_chest: bool = true
	var is_open: bool = false

class MockPlayer extends CharacterBody2D:
	var is_dead: bool = false

class MockGameUI extends Node:
	var open_calls: int = 0
	var last_callback: Callable
	func open_perk_selection(cb: Callable) -> void:
		open_calls += 1
		last_callback = cb
	func show_banner(_text: String, _color: Color = Color.WHITE) -> void:
		pass
	func show_toast(_text: String) -> void:
		pass

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] ", msg)
		passed_count += 1
	else:
		printerr("  [FAIL] ", msg)
		failed_count += 1

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _physics(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _press_interact_action() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := InputEventAction.new()
	up.action = "interact"
	up.pressed = false
	get_viewport().push_input(up)

func _press_key_e() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := InputEventKey.new()
	up.keycode = KEY_E
	up.physical_keycode = KEY_E
	up.pressed = false
	get_viewport().push_input(up)

func _make_mock_player(pos: Vector2) -> MockPlayer:
	var p := MockPlayer.new()
	p.name = "MockHero"
	p.add_to_group("player")
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 6.0
	col.shape = shape
	p.add_child(col)
	var inv := INVENTORY_SCRIPT.new()
	inv.name = "Inventory"
	p.add_child(inv)
	p.position = pos
	return p

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var save_guard := SaveGuard.new()
	print("\n========================================================")
	print("  RUNNING DESCENT PORTAL TESTS")
	print("========================================================\n")
	await _frames(2)

	await _test_no_auto_teleport_and_prompt()
	await _test_loot_priority_and_no_full_bag_softlock()
	await _test_guards_pause_dead_replay_and_area2d()
	await _test_real_boss_room_chests_then_descend()

	save_guard.restore()
	_check(save_guard.is_restored(), "save file preserved after tests")

	print("\n========================================================")
	print("  DESCENT PORTAL RESULTS: ", passed_count, " PASSED, ", failed_count, " FAILED")
	print("========================================================\n")
	get_tree().paused = false
	GameManager.is_replaying = false
	get_tree().quit(1 if failed_count > 0 else 0)

func _test_no_auto_teleport_and_prompt() -> void:
	print("--- Group 1: Touch safety, prompt state, and E activation ---")
	GameManager.is_replaying = false
	var arena := MockDungeonParent.new()
	add_child(arena)
	var ui := MockGameUI.new()
	ui.add_to_group("game_ui")
	arena.add_child(ui)

	var chest1 := MockChest.new()
	var chest2 := MockChest.new()
	arena.add_child(chest1)
	arena.add_child(chest2)

	var player := _make_mock_player(Vector2(0, -10))
	arena.add_child(player)

	var portal := PORTAL_SCENE.instantiate()
	portal.position = Vector2.ZERO
	arena.add_child(portal)
	await _physics(4)
	await _frames(2)

	_check(not portal.is_ready, "DP-01: Portal starts not ready during pop-in delay")
	_check(not portal.is_teleporting and ui.open_calls == 0, "DP-02: Standing on portal during spawn never auto-teleports")
	_check(portal.prompt_label != null and not portal.prompt_label.visible, "DP-03: Prompt stays hidden while not ready")
	_press_interact_action()
	await _frames(3)
	_check(not portal.is_teleporting and ui.open_calls == 0, "DP-04: Pressing E before ready does not trigger teleport")

	# Wait past 0.8s safety delay while player remains standing on portal
	await get_tree().create_timer(0.9).timeout
	await _physics(4)
	await _frames(2)

	_check(portal.is_ready, "DP-05: Portal becomes ready after safety delay")
	_check(not portal.is_teleporting and ui.open_calls == 0 and arena.next_level_calls == 0,
		"DP-06: Becoming ready with player overlapping does NOT auto-teleport")
	_check(portal.is_player_near and portal.prompt_label.visible, "DP-07: Prompt becomes visible once ready while player stands near")
	_check(portal.prompt_label.text.contains("Chests Unopened"), "DP-08: Prompt reminds player about unopened boss chests")

	# Walk away -> exit portal area -> walk back onto portal after ready
	player.position = Vector2(120, 0)
	await _physics(4)
	await _frames(2)
	_check(not portal.is_player_near and not portal.prompt_label.visible, "DP-09: Walking away clears near state and hides prompt")
	_press_interact_action()
	await _frames(2)
	_check(not portal.is_teleporting and ui.open_calls == 0, "DP-10: Pressing E away from portal does nothing")

	# Open both chests, walk back onto portal
	chest1.is_open = true
	chest2.is_open = true
	player.position = Vector2(0, -10)
	await _physics(4)
	await _frames(2)
	_check(not portal.is_teleporting and ui.open_calls == 0, "DP-11: Re-entering ready portal does NOT auto-teleport")
	_check(portal.prompt_label.visible and portal.prompt_label.text == "Press E — Descend",
		"DP-12: Prompt switches to clean 'Press E — Descend' after boss chests open")

	# Explicitly press E -> activates perk modal -> callback triggers next_level()
	_press_interact_action()
	await _frames(3)
	_check(portal.is_teleporting and ui.open_calls == 1 and not portal.prompt_label.visible,
		"DP-13: Pressing E near ready portal triggers teleport & opens perk selection")
	_press_interact_action()
	await _frames(2)
	_check(ui.open_calls == 1, "DP-14: Repeated E presses while teleporting do not re-trigger")
	ui.last_callback.call()
	await _frames(2)
	_check(arena.next_level_calls == 1, "DP-15: Perk selection completion advances to next floor")

	arena.queue_free()
	await _frames(3)

func _test_loot_priority_and_no_full_bag_softlock() -> void:
	print("--- Group 2: WorldItem loot priority & full-bag anti-softlock ---")
	var arena := MockDungeonParent.new()
	add_child(arena)
	var ui := MockGameUI.new()
	ui.add_to_group("game_ui")
	arena.add_child(ui)

	var player := _make_mock_player(Vector2(0, -10))
	arena.add_child(player)
	var inv = player.get_node("Inventory")

	# Drop collectible boss loot BEFORE portal (matches boss death order: loot added before portal)
	var sword_item := WORLD_ITEM_SCENE.instantiate()
	sword_item.item_data = ItemDatabase.get_item("rare_sword")
	sword_item.position = Vector2(0, -10)
	arena.add_child(sword_item)

	var portal := PORTAL_SCENE.instantiate()
	portal.position = Vector2.ZERO
	arena.add_child(portal)
	await get_tree().create_timer(0.9).timeout
	await _physics(4)
	await _frames(2)

	_check(not portal.can_interact() and not portal.prompt_label.visible,
		"DP-16: Portal yields prompt/interact when collectible WorldItem overlaps player")
	_press_key_e()
	await _frames(3)
	_check(not portal.is_teleporting and ui.open_calls == 0 and not is_instance_valid(sword_item) and inv.get_occupied_slots_count() == 1,
		"DP-17: First E picks up boss loot overlapping portal instead of teleporting")

	await _frames(2)
	_check(portal.can_interact() and portal.prompt_label.visible,
		"DP-18: Portal prompt reappears immediately after loot is picked up")

	# Now fill potion carry limit (4/4) and place an uncollectible potion on the portal (before portal in tree)
	var potion_template := ItemDatabase.get_item("common_potion_green")
	inv.add_item(potion_template.duplicate(), 4)
	var ground_potion := WORLD_ITEM_SCENE.instantiate()
	ground_potion.item_data = potion_template.duplicate()
	ground_potion.position = Vector2(0, -10)
	arena.add_child(ground_potion)
	arena.move_child(ground_potion, 0) # ensure earlier than portal (boss drop order)
	await _physics(4)
	await _frames(2)

	_check(inv.get_potion_count() == 4 and portal.can_interact(),
		"DP-19: Uncollectible potion at 4/4 cap does NOT soft-lock portal interaction")
	_press_key_e()
	await _frames(3)
	_check(portal.is_teleporting and ui.open_calls == 1,
		"DP-20: Pressing E descends cleanly even with uncollectible potion under portal")

	arena.queue_free()
	await _frames(3)

func _test_guards_pause_dead_replay_and_area2d() -> void:
	print("--- Group 3: Pause, death, replay & Area2D guards ---")
	var arena := MockDungeonParent.new()
	add_child(arena)
	var ui := MockGameUI.new()
	ui.add_to_group("game_ui")
	arena.add_child(ui)

	# Put a fake SwordHitbox Area2D first in group "player" to test safe player resolution
	var fake_hitbox := Area2D.new()
	fake_hitbox.name = "SwordHitbox"
	fake_hitbox.add_to_group("player")
	arena.add_child(fake_hitbox)

	var player := _make_mock_player(Vector2(0, -10))
	arena.add_child(player)

	var portal := PORTAL_SCENE.instantiate()
	portal.position = Vector2.ZERO
	arena.add_child(portal)
	await get_tree().create_timer(0.9).timeout
	await _physics(4)
	await _frames(2)

	# Pause guard
	get_tree().paused = true
	await _frames(2)
	_check(not portal.can_interact(), "DP-21: Portal cannot be activated while paused")
	_press_interact_action()
	await _frames(2)
	_check(not portal.is_teleporting, "DP-22: Pressing E while paused does not teleport")
	get_tree().paused = false
	await _frames(2)

	# Replay guard
	GameManager.is_replaying = true
	await _frames(2)
	_check(not portal.can_interact() and not portal.prompt_label.visible,
		"DP-23: Portal ignores manual E and hides prompt during Action Replay")
	_press_interact_action()
	await _frames(2)
	_check(not portal.is_teleporting, "DP-24: Pressing E during replay does not teleport")
	GameManager.is_replaying = false
	await _frames(2)

	# Dead player guard
	player.is_dead = true
	await _frames(2)
	_check(not portal.can_interact() and not portal.prompt_label.visible,
		"DP-25: Dead player cannot activate portal")
	_press_interact_action()
	await _frames(2)
	_check(not portal.is_teleporting, "DP-26: Pressing E while dead does not teleport")

	# Revived player activates cleanly despite Area2D being first in group "player"
	player.is_dead = false
	player.position = Vector2(100, 0)
	await _physics(3)
	player.position = Vector2(0, -10)
	await _physics(4)
	await _frames(2)
	_press_interact_action()
	await _frames(3)
	_check(portal.is_teleporting and ui.open_calls == 1,
		"DP-27: Living hero activates portal even when an Area2D precedes them in group 'player'")

	arena.queue_free()
	await _frames(3)

func _test_real_boss_room_chests_then_descend() -> void:
	print("--- Group 4: Real Boss Room (open both chests across portal, then E to descend) ---")
	GameManager.set_character_by_index(2) # Pyrois
	# Boss cuối tầng chọn theo seed: seed này cho Necromancer ở tầng 1 (DP-31 dựa vào đồ rơi của Necromancer)
	GameManager.start_new_run("PORTAL_TEST_2", false, [])
	var world := WORLD_SCENE.instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await _physics(6)
	await _frames(4)

	var gen = world.get_node("TileMap")
	var boss_idx: int = gen.room_types.find(gen.RoomType.BOSS)
	var manager = gen.room_managers[boss_idx]
	var boss = manager.enemies[0]
	var player: Node2D = gen.the_player
	var boss_center: Vector2 = gen.to_global(gen.map_to_local(gen.generated_rooms[boss_idx].get_center()))

	# Move player into boss room and defeat boss
	player.global_position = boss_center + Vector2(0, -40)
	await _physics(4)
	manager.lock_room()
	boss.set_physics_process(false)
	boss.take_damage(boss.hp * 2)

	var deadline := Time.get_ticks_msec() + 6000
	while not manager.is_cleared and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await _frames(4)

	var portal: Area2D = null
	var chests: Array = []
	for child in gen.get_children():
		if child.scene_file_path == "res://Scene/Map/portal.tscn":
			portal = child
		elif child.get("is_boss_chest") == true:
			chests.append(child)

	_check(portal != null and chests.size() == 2, "DP-28: Defeating real boss spawns portal and 2 boss chests")
	if portal == null or chests.size() < 2:
		world.queue_free()
		return

	# Wait for portal to become ready
	await get_tree().create_timer(0.9).timeout
	await _physics(3)

	# Walk right across the portal center to chest 0, then back across portal to chest 1!
	player.global_position = portal.global_position + Vector2(0, -10)
	await _physics(4)
	await _frames(2)
	_check(not portal.is_teleporting and gen.current_level == 1,
		"DP-29: Walking straight over the ready portal does NOT teleport before opening chests")

	player.global_position = chests[0].global_position
	await _physics(4)
	await _frames(2)
	player.global_position = portal.global_position + Vector2(0, -10)
	await _physics(3)
	player.global_position = chests[1].global_position
	await _physics(4)
	await _frames(2)
	_check(chests[0].is_open and chests[1].is_open and not portal.is_teleporting and gen.current_level == 1,
		"DP-30: Both boss chests opened safely after crossing the portal")

	# Walk back to portal: Necromancer's own boss drop may sit right on boss_center,
	# so first press(es) of KEY_E collect any overlapping boss loot, then E descends.
	player.global_position = portal.global_position + Vector2(0, -10)
	await _physics(4)
	await _frames(2)

	var boss_drop_picked := false
	if portal._has_collectible_world_item_near(player):
		_check(not portal.prompt_label.visible,
			"DP-31a: Portal yields prompt while Necromancer's boss loot sits underfoot")
		var before_slots: int = player.get_node("Inventory").get_occupied_slots_count()
		_press_key_e()
		await _frames(4)
		var after_slots: int = player.get_node("Inventory").get_occupied_slots_count()
		boss_drop_picked = after_slots > before_slots and not portal.is_teleporting
		_check(boss_drop_picked,
			"DP-31b: First E collects Necromancer's boss loot instead of teleporting away")

	await _frames(2)
	_check(portal.prompt_label.visible and portal.prompt_label.text == "Press E — Descend",
		"DP-31: Portal prompt ready after collecting boss loot and opening both boss chests")

	_press_key_e()
	await _frames(4)
	_check(portal.is_teleporting and get_tree().paused,
		"DP-32: Pressing E on real portal opens Perk Selection Modal and pauses world")

	# Click first ACCEPT button in PerkSelectionModal -> advances to Floor 2!
	var perk_modal: Node = null
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_signal("perk_chosen") and n.has_method("_on_perk_card_selected") and n.visible:
			perk_modal = n
			break
	var accept_btn: Button = null
	if perk_modal != null:
		for b in perk_modal.find_children("*", "Button", true, false):
			if b is Button and (b as Button).text == "ACCEPT":
				accept_btn = b as Button
				break
	if accept_btn != null:
		accept_btn.pressed.emit()
		await _physics(8)
		await _frames(4)
		_check(gen.current_level == 2 and not get_tree().paused,
			"DP-33: Selecting perk completes descent to Floor 2 cleanly")
	else:
		_check(false, "DP-33: PerkSelectionModal ACCEPT button did not appear after pressing E on portal")

	world.queue_free()
	await _frames(3)
