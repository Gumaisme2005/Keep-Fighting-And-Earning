extends Node
## Mini boss Chimera Scorpion: chọn phòng theo seed (bản đồ không đổi), trồi lên từ hố, thanh máu boss,
## đổi dạng theo thời gian, 8 đòn (trúng khi đứng trong vùng báo trước, trượt khi đứng ngoài), nổi điên,
## chết thì rơi xu + đồ và mở phòng, và chạy lại cùng seed thì ra đúng cùng một chuỗi đòn.

const SaveGuard = preload("res://tests/save_guard.gd")
const WORLD_SCENE := preload("res://world.tscn")
const Scorpion := preload("res://Scene/Enemies/Boss/Scorpion/scorpion_boss.gd")
const Spawner := preload("res://Scene/Map/DungeonSpawner.gd")
const FloorBalance := preload("res://Scene/Balance/EnemyFloorBalance.gd")

var passed := 0
var failed := 0

func _check(cond: bool, check_name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] ", check_name, (" - " + detail) if detail != "" else "")
	else:
		failed += 1
		print("  [FAIL] ", check_name, (" - " + detail) if detail != "" else "")

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _ready() -> void:
	print("\n=== CHIMERA SCORPION MINI BOSS TESTS ===")
	var save_guard = SaveGuard.new()
	_test_room_selection()
	await _test_fight()
	await _test_determinism()
	save_guard.restore()
	_check(save_guard.is_restored(), "SC-99: the real save file is left exactly as it was")
	print("[SUMMARY] CHIMERA SCORPION: %d PASSED | %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _make_gen(seed_text: String, level: int) -> TileMap:
	var world = WORLD_SCENE.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	gen.map_seed = seed_text
	gen.current_level = level
	gen.generate_dungeon()
	return gen

func _test_room_selection() -> void:
	var ok_floor1 := true
	var ok_pick := true
	var ok_stable := true
	var ok_rng := true
	for seed_text in ["ALOALO1234", "SC-A", "SC-B", "SC-C"]:
		for lv in range(1, 7):
			var gen := _make_gen(seed_text, lv)
			var state_before: int = gen.rng.state
			var plan_before := str(gen.planned_enemy_spawns)
			var pick := Spawner.pick_scorpion_room(gen)
			ok_rng = ok_rng and gen.rng.state == state_before and str(gen.planned_enemy_spawns) == plan_before
			if lv < 2:
				ok_floor1 = ok_floor1 and pick == -1
			else:
				ok_pick = ok_pick and pick > 0 and gen.room_types[pick] == gen.RoomType.COMBAT and pick != gen.skeleton_king_room_index \
					and not (gen.planned_enemy_spawns[pick] as Array).is_empty()
				ok_stable = ok_stable and Spawner.pick_scorpion_room(gen) == pick
			gen.get_parent().free()
	_check(ok_floor1, "SC-01: No scorpion on floor 1")
	_check(ok_pick, "SC-02: From floor 2, one combat room per floor is picked (never the start, treasure or boss room)")
	_check(ok_stable and ok_rng, "SC-03: The pick is stable and uses its own RNG (map, enemy plans and generator RNG unchanged)")

func _player_total(p: Node) -> int:
	return int(p.hp) + int(p.current_armor)

## Đặt người chơi, cho bọ cạp ra một đòn, trả về số máu + giáp người chơi mất.
## dodge != 0: vài khung sau khi đòn bắt đầu (vùng báo trước đã hiện), người chơi bước ngang dodge px để né.
func _attack(sc: Node, player: Node2D, form: int, attack: String, hero_offset: Vector2, seconds: float, dodge := Vector2.ZERO) -> int:
	_clear_hazards(sc)
	sc.global_position = sc.get_meta("home")
	player.global_position = sc.global_position + hero_offset
	player.is_invincible = false
	player.hp = 999
	sc.form = form
	sc._play(sc.FORM_INFO[form].idle)
	sc.form_timer = 999.0
	sc.action_timer = 999.0
	sc._start(attack)
	var before := _player_total(player)
	var frames := int(seconds * 60.0)
	for i in range(frames):
		await get_tree().physics_frame
		if i == 3 and dodge != Vector2.ZERO:
			player.global_position += dodge
		player.is_invincible = false        # đếm cả các nhịp vũng độc
		sc.form_timer = 999.0
		sc.action_timer = 999.0
		if sc.action == "":
			break
	await _frames(2)
	return before - _player_total(player)

func _clear_hazards(sc: Node) -> void:
	for h in sc.hazards:
		if is_instance_valid(h):
			h.queue_free()
	sc.hazards.clear()

func _test_fight() -> void:
	GameManager.set_character_by_index(2)
	GameManager.start_new_run("ALOALO1234", false, [])
	GameManager.current_level = 2
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var idx: int = gen.scorpion_room_index
	_check(idx > 0, "SC-04: Floor 2 has a scorpion room", "room %d" % idx)
	if idx <= 0:
		world.queue_free()
		return
	var manager = gen.room_managers[idx]
	var sc = manager.enemies[0] if manager.enemies.size() > 0 else null
	_check(manager.enemies.size() == 1 and sc != null and sc.get_script() == Scorpion and sc.is_in_group("enemies"),
		"SC-05: The scorpion replaces the room's regular enemies", "%d in room" % manager.enemies.size())
	if sc == null:
		world.queue_free()
		return
	_check(sc.max_hp == FloorBalance.health(Scorpion.BASE_HP, 2, true) and sc.hp == sc.max_hp
		and sc.damage == Scorpion.BASE_DAMAGE + FloorBalance.damage_bonus(2) and sc.armor_piercing == FloorBalance.penetration(2),
		"SC-06: Stats scale with the floor like a boss", "hp %d dmg %d" % [sc.max_hp, sc.damage])
	var hp0: int = sc.hp
	sc.take_damage(5)
	_check(sc.anim_name == "pit" and sc.untargetable and sc.hp == hp0 and sc.hurtbox.get_child(0).disabled,
		"SC-07: Before the room seals there is only a dark pit (untargetable)")

	# bẫy gai của phòng cũng gây sát thương: bỏ đi để chỉ đo đòn của bọ cạp
	for n in gen.get_children():
		if n.scene_file_path == "res://Scene/Map/SpikeTrap.tscn":
			n.queue_free()
	var player: Node2D = gen._resolve_player_node()
	player.max_hp = 999
	player.hp = 999
	player.max_armor = 0
	player.current_armor = 0
	player.set_physics_process(false)
	var announced := [0]
	var bar_names: Array[String] = []
	gen.boss_spawned.connect(func(b): if b == sc: announced[0] += 1)
	sc.boss_hp_changed.connect(func(_c, _m, _p, n): bar_names.append(n))
	sc.set_meta("home", sc.global_position)
	player.global_position = sc.global_position + Vector2(0, 150)
	manager.lock_room()
	await _frames(2)
	_check(sc.is_active and sc.awakened and sc.action == "emerge" and announced[0] == 1 and sc.untargetable,
		"SC-08: Sealing the room makes it burst out of the pit and shows the boss bar")
	var waited := 0
	while sc.action == "emerge" and waited < 400:
		await _frames(1)
		waited += 1
	_check(not sc.untargetable and sc.form == Scorpion.Form.VOID and sc.anim_name == "void_idle"
		and bar_names.size() > 0 and bar_names[-1].contains("VOID"),
		"SC-09: After emerging it can be hit and starts in VOID form", bar_names[-1] if bar_names.size() > 0 else "")

	# đổi dạng theo thời gian
	sc.form_timer = 0.05
	sc.action_timer = 999.0
	var first_form: int = sc.form
	waited = 0
	while (sc.form == first_form or sc.action == "transform") and waited < 200:
		await _frames(1)
		sc.action_timer = 999.0
		waited += 1
	_check(sc.form != first_form and sc.form_timer > 5.0 and bar_names[-1].contains(String(Scorpion.FORM_INFO[sc.form].name)),
		"SC-10: It shifts into another form when its form timer runs out (bar shows the form)", bar_names[-1])

	# từng đòn: trúng trong vùng, trượt ngoài vùng
	var F := Scorpion.Form
	# [mã, dạng, đòn, chỗ đứng khi trúng, chỗ đứng khi né, bước né sau khi vùng báo trước hiện, mô tả]
	var cases := [
		["SC-11", F.POISON, "spit", Vector2(0, 90), Vector2(0, 90), Vector2(110, 0), "Venom spit: puddles where you stood - stay and you are hurt, step away and you are not"],
		["SC-12", F.POISON, "sting", Vector2(0, 55), Vector2(0, 55), Vector2(60, 0), "Tail sting hits along its warned line; stepping aside dodges it"],
		["SC-13", F.EARTH, "quake", Vector2(0, 80), Vector2(0, 160), Vector2.ZERO, "Quake rings hit within their reach, not beyond"],
		["SC-14", F.EARTH, "rocks", Vector2(0, 100), Vector2(0, 100), Vector2(130, 0), "Falling rocks land where you stood; moving away dodges them"],
		["SC-15", F.BLOOD, "smash", Vector2(0, 45), Vector2(0, 95), Vector2.ZERO, "Claw smash hits around it only"],
		["SC-16", F.BLOOD, "rush", Vector2(0, 100), Vector2(0, 100), Vector2(90, 0), "Blood rush hits along its warned line; stepping out of the line dodges it"],
		["SC-17", F.VOID, "orbs", Vector2(0, 70), Vector2(-150, -150), Vector2.ZERO, "Void orbs fly outward and hit on contact"],
		["SC-18", F.VOID, "burrow", Vector2(0, 100), Vector2(0, 100), Vector2.ZERO, "Burrow: vanishes, the pit follows you and it bursts out right under you"],
	]
	for c in cases:
		var hit: int = await _attack(sc, player, c[1], c[2], c[3], 6.0)
		var miss_ok := true
		var detail := ""
		if c[2] == "burrow":
			var under: float = (sc.global_position + Scorpion.BODY_CENTER).distance_to(player.global_position + Vector2(0, -8))
			miss_ok = under < 20.0 and not sc.untargetable
			detail = " under %.1f px" % under
		else:
			var miss: int = await _attack(sc, player, c[1], c[2], c[4], 6.0, c[5])
			miss_ok = miss == 0
			detail = " dodged %d" % miss
		_check(hit > 0 and miss_ok, "%s: %s" % [c[0], c[6]], "hit %d%s" % [hit, detail])

	# burrow: không bị đánh khi đang dưới đất
	_clear_hazards(sc)
	sc._start("burrow")
	await _frames(70)
	var hp_under: int = sc.hp
	sc.take_damage(3)
	_check(sc.untargetable and sc.hp == hp_under and not sc.sprite.visible, "SC-19: Underground it cannot be hit")
	while sc.action != "":
		await _frames(1)
		sc.action_timer = 999.0

	# nổi điên dưới 50% máu
	sc.form_timer = 999.0
	sc.take_damage(sc.hp - int(sc.max_hp * 0.5) + 1)
	_check(sc.enraged and sc.form_timer <= 1.0 and sc.hp < sc.max_hp * 0.5, "SC-20: Below half HP it grows frenzied and shifts sooner")

	# chết: xu, đồ, mở phòng, thanh máu tắt
	_clear_hazards(sc)
	var coins_before: int = GameManager.coins
	var items_before := get_tree().get_nodes_in_group("world_items").size()
	sc.take_damage(9999)
	_check(sc.is_dead and sc.hp == 0 and sc.untargetable and sc.hazards.is_empty(), "SC-21: It dies (and its attacks vanish)")
	waited = 0
	while is_instance_valid(sc) and waited < 300:
		await _frames(1)
		waited += 1
	await _frames(4)
	var coin_pickups := get_tree().get_nodes_in_group("coin_pickups").size()
	_check(not is_instance_valid(sc) and manager.is_cleared and not manager.is_locked,
		"SC-22: The room opens once it sinks back into the pit")
	_check(GameManager.coins > coins_before or coin_pickups > 0, "SC-23: It drops coins", "coins %d -> %d, pickups %d" % [coins_before, GameManager.coins, coin_pickups])
	_check(get_tree().get_nodes_in_group("world_items").size() > items_before, "SC-24: It drops an item")
	world.queue_free()
	await _frames(2)

## Cùng seed, cùng vị trí người chơi: đúng cùng chuỗi dạng / đòn (Combat Replay khớp).
func _record_run() -> Array:
	GameManager.set_character_by_index(2)
	GameManager.start_new_run("SC-DETERMINISM", false, [])
	GameManager.current_level = 3
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var trace: Array = []
	if gen.scorpion_room_index <= 0:
		world.queue_free()
		return trace
	var manager = gen.room_managers[gen.scorpion_room_index]
	var sc = manager.enemies[0]
	var player: Node2D = gen._resolve_player_node()
	player.max_hp = 9999
	player.hp = 9999
	player.set_physics_process(false)
	player.global_position = sc.global_position + Vector2(30, 90)
	manager.lock_room()
	var last := ""
	for i in range(60 * 20):
		await get_tree().physics_frame
		player.hp = 9999
		var key := "%d:%s" % [sc.form, sc.action]
		if key != last:
			trace.append("%d@%s" % [i, key])
			last = key
	trace.append(str(sc.global_position.round()))
	world.queue_free()
	await _frames(2)
	return trace

func _test_determinism() -> void:
	var a: Array = await _record_run()
	var b: Array = await _record_run()
	_check(a.size() > 10 and a == b, "SC-25: Same seed, same positions -> exactly the same forms and attacks for 20 s", "%d events" % a.size())
