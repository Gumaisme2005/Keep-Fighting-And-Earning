extends Node
## Boss Orc Warlord (Gorzak): một trong các boss cuối tầng chọn ngẫu nhiên theo seed; phòng trống, đóng cổng thì
## rơi từ trên trời xuống (bóng báo trước), bước vòng quanh người chơi, hiệu lệnh chiến (gọi lính orc + cường hoá,
## tối đa 4 lính), 4 đòn rìu (trúng khi đứng trong vùng báo trước, trượt khi né), nổi điên, chết thì lính tan rã,
## phòng mở, cổng + 2 rương, xu, đồ; cùng seed thì cùng chuỗi đòn.

const SaveGuard = preload("res://tests/save_guard.gd")
const WORLD_SCENE := preload("res://world.tscn")
const Warlord := preload("res://Scene/Enemies/Boss/OrcWarlord/orc_warlord.gd")
const Hazard := preload("res://Scene/Enemies/Boss/OrcWarlord/orc_warlord_hazard.gd")
const Spawner := preload("res://Scene/Map/DungeonSpawner.gd")
const FloorBalance := preload("res://Scene/Balance/EnemyFloorBalance.gd")
const BalanceData := preload("res://Scene/BalanceConfig.gd")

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
	print("\n=== ORC WARLORD BOSS TESTS ===")
	var save_guard = SaveGuard.new()
	_test_schedule()
	await _test_fight()
	await _test_determinism()
	save_guard.restore()
	_check(save_guard.is_restored(), "OW-99: the real save file is left exactly as it was")
	print("[SUMMARY] ORC WARLORD: %d PASSED | %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _seed_with_warlord(prefix: String, level: int) -> String:
	for i in range(300):
		var seed_text := "%s-%d" % [prefix, i]
		if Spawner.floor_boss_id(seed_text, level) == "orc_warlord":
			return seed_text
	return ""

func _test_schedule() -> void:
	var on_king := false
	var floors_seen := {}
	var total := 0
	var count := 0
	for n in range(60):
		var seed_text := "OWS-%d" % n
		for lv in range(1, 10):
			var id := Spawner.floor_boss_id(seed_text, lv)
			if lv % 3 == 0:
				on_king = on_king or id == "orc_warlord"
				continue
			total += 1
			if id == "orc_warlord":
				count += 1
				floors_seen[lv] = true
	var share := float(count) / float(total)
	_check(Spawner.FLOOR_BOSSES.has("orc_warlord") and not on_king and floors_seen.has(1) and floors_seen.has(2)
		and share > 0.15 and share < 0.4,
		"OW-01: Gorzak is in the seeded floor-boss pool (any non-King floor, about a quarter of them, never a Skeleton King floor)",
		"%d of %d floors (%.0f%%)" % [count, total, share * 100.0])

func _player_total(p: Node) -> int:
	return int(p.hp) + int(p.current_armor)

func _clear_hazards(w: Node) -> void:
	for h in w.hazards:
		if is_instance_valid(h):
			h.queue_free()
	w.hazards.clear()

func _clear_minions(w: Node) -> void:
	for m in w.minions:
		if is_instance_valid(m):
			m.queue_free()
	w.minions.clear()

## Đặt người chơi, cho Gorzak ra một đòn, trả về số máu + giáp người chơi mất.
## dodge != 0: vài khung sau khi đòn bắt đầu (vùng báo trước đã hiện), người chơi bước ngang dodge px để né.
func _attack(w: Node, player: Node2D, attack: String, hero_offset: Vector2, dodge := Vector2.ZERO) -> int:
	_clear_hazards(w)
	w.global_position = w.get_meta("home")
	player.global_position = w.global_position + hero_offset
	player.is_invincible = false
	player.hp = 999
	w.action_timer = 999.0
	w.warcry_timer = 999.0
	w._start(attack)
	var before := _player_total(player)
	for i in range(60 * 5):
		await get_tree().physics_frame
		if i == 3 and dodge != Vector2.ZERO:
			player.global_position += dodge
		player.is_invincible = false
		w.action_timer = 999.0
		w.warcry_timer = 999.0
		if w.action == "":
			break
	# đợi các thứ còn bay / sắp trồi lên
	for i in range(90):
		await get_tree().physics_frame
		player.is_invincible = false
		w.action_timer = 999.0
		w.warcry_timer = 999.0
	return before - _player_total(player)

func _banner_has(text: String) -> bool:
	for ui in get_tree().get_nodes_in_group("game_ui"):
		if "banner_label" in ui and ui.banner_label != null and ui.banner_label.text.contains(text):
			return true
	return false

func _test_fight() -> void:
	var seed_text := _seed_with_warlord("OW-FIGHT", 2)
	GameManager.set_character_by_index(2)
	GameManager.start_new_run(seed_text, false, [])
	GameManager.current_level = 2
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var idx: int = gen.room_types.find(gen.RoomType.BOSS)
	var manager = gen.room_managers[idx]
	var w = manager.enemies[0] if manager.enemies.size() == 1 else null
	var room_world := Rect2(gen.to_global(Vector2(manager.room_rect.position) * 16.0), Vector2(manager.room_rect.size) * 16.0)
	_check(w != null and w.get_script() == Warlord and manager.is_boss_room and gen.active_boss == w and gen.get_floor_boss_id() == "orc_warlord"
		and w.is_in_group("enemies") and w.is_in_group("boss") and room_world.has_point(w.global_position),
		"OW-02: When the seed picks him, Gorzak is the floor boss in the boss room", "%s floor 2" % seed_text)
	if w == null:
		world.queue_free()
		return
	var cfg: Dictionary = BalanceData.get_boss_stats("orc_warlord")
	_check(w.max_hp == FloorBalance.health(int(cfg["hp"]), 2, true) and w.max_hp == 89 and w.hp == w.max_hp
		and w.damage == int(cfg["damage"]) + FloorBalance.damage_bonus(2) and w.armor_piercing == FloorBalance.penetration(2)
		and w.move_speed == float(cfg["speed"]) and BalanceData.is_boss_reward("orc_warlord")
		and BalanceData.get_coin_reward("orc_warlord") == [38, 48],
		"OW-03: Boss stats from Scene/Balance/Bosses/orc_warlord.tres, scaled by floor like the other bosses", "hp %d dmg %d" % [w.max_hp, w.damage])
	var hp0: int = w.hp
	w.take_damage(5)
	_check(not w.sprite.visible and w.untargetable and w.hp == hp0 and w.hurtbox.get_child(0).disabled,
		"OW-04: Before the room seals the boss room looks empty (he is not there yet and cannot be hit)")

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
	gen.boss_spawned.connect(func(b): if b == w: announced[0] += 1)
	w.set_meta("home", w.global_position)
	# đứng ngay trong bóng: bị đè khi hắn đáp xuống
	player.global_position = w.global_position + Vector2(10, 6)
	player.is_invincible = false
	var before := _player_total(player)
	manager.lock_room()
	await _frames(2)
	var shadow := false
	for hz in w.hazards:
		if is_instance_valid(hz) and hz.kind == "telegraph_circle":
			shadow = true
	_check(w.action == "drop" and shadow and w.untargetable and announced[0] == 1 and _banner_has("BOSS CHIEFTAIN EMERGES"),
		"OW-05: Sealing the room: a shadow grows where he will land, the boss bar and \"BOSS CHIEFTAIN EMERGES\" show")
	var waited := 0
	while w.action == "drop" and waited < 400:
		await _frames(1)
		player.is_invincible = false
		waited += 1
	_check(w.action == "" and not w.untargetable and w.sprite.visible and _player_total(player) < before
		and w.warcry_timer == Warlord.WARCRY_FIRST,
		"OW-06: He drops out of the sky onto the shadow (standing in it hurts), taunts, then the fight starts",
		"hit %d, after %.1f s" % [before - _player_total(player), waited / 60.0])

	# giữa các đòn: bước vòng quanh người chơi
	player.global_position = w.global_position + Vector2(0, 90)
	var path := 0.0
	var moving := 0
	var min_gap := INF
	var in_room := true
	var last_pos: Vector2 = w.global_position
	var flips := 0
	var last_flip: bool = w.sprite.flip_h
	for i in range(60 * 4):
		await get_tree().physics_frame
		w.action_timer = 999.0
		w.warcry_timer = 999.0
		path += w.global_position.distance_to(last_pos)
		if w.global_position.distance_to(last_pos) > 0.3:
			moving += 1
		last_pos = w.global_position
		min_gap = minf(min_gap, (w.global_position + Warlord.BODY_CENTER).distance_to(player.global_position + Vector2(0, -8)))
		in_room = in_room and room_world.has_point(w.global_position)
		if w.sprite.flip_h != last_flip:
			flips += 1
			last_flip = w.sprite.flip_h
	_check(path > 100.0 and moving > 60 * 4 * 0.8 and min_gap > 25.0 and in_room,
		"OW-07: Between attacks he keeps walking around the player at axe range (not standing still) and stays in the room",
		"%.0f px in 4 s, moving %d%%, closest %.0f px, turned %d times" % [path, roundi(moving * 100.0 / 240.0), min_gap, flips])

	# hiệu lệnh chiến
	w.global_position = w.get_meta("home")
	player.global_position = w.global_position + Vector2(0, 110)
	_clear_hazards(w)
	w._start("warcry")
	waited = 0
	while w.action == "warcry" and waited < 400:
		await _frames(1)
		w.action_timer = 999.0
		waited += 1
	var minions_ok: bool = w.minions.size() == 2
	for m in w.minions:
		minions_ok = minions_ok and m.is_in_group("enemies") and m.get_meta("summoned", false) == true \
			and m.combat_floor == 2 and m.is_active and room_world.grow(8.0).has_point(m.global_position)
	_check(minions_ok and w.rally_left > 0.0 and w._speed() > w.move_speed and _banner_has("CALLS THE HORDE")
		and w.warcry_timer == Warlord.WARCRY_EVERY,
		"OW-08: War cry (signature): plants the axe and roars, calls 2 orc soldiers and rallies (faster, shorter rests) for a few seconds",
		"%d soldiers, rally %.1f s" % [w.minions.size(), w.rally_left])
	for k in range(2):
		w._start("warcry")
		waited = 0
		while w.action == "warcry" and waited < 400:
			await _frames(1)
			w.action_timer = 999.0
			waited += 1
	_check(w.minions.size() == w.minion_cap and w.minion_cap == 4, "OW-09: Never more than 4 soldiers at once", "%d" % w.minions.size())
	_clear_minions(w)
	await _frames(2)

	# đòn rìu: trúng trong vùng báo trước, trượt khi né
	var cases := [
		["OW-10", "slam", Vector2(0, 90), Vector2(80, 0), "Leap slam lands where you stood (dodge out of the circle and the rock line)"],
		["OW-11", "spin", Vector2(0, 70), Vector2(72, 0), "Cyclone dash hits along its warned line and in a ring at the end; stepping aside dodges it"],
		["OW-12", "thrust", Vector2(0, 50), Vector2(60, 0), "Axe thrust hits along its warned line; stepping aside dodges it"],
		["OW-13", "rising", Vector2(0, 100), Vector2(72, 0), "Rising slash throws a wind wave along its warned line; stepping aside dodges it"],
	]
	for c in cases:
		var hit: int = await _attack(w, player, c[1], c[2])
		var miss: int = await _attack(w, player, c[1], c[2], c[3])
		_check(hit > 0 and miss == 0, "%s: %s" % [c[0], c[4]], "hit %d dodged %d" % [hit, miss])

	# gai đá: trồi sau vòng báo trước, chỉ trúng người đứng trên
	_clear_hazards(w)
	player.hp = 999
	player.is_invincible = false
	var hb := _player_total(player)
	var sp_on: Node2D = w._spawn("spike", player.global_position + Vector2(0, -8), {"radius": 11.0, "duration": 0.2, "color": Warlord.TELL, "damage": 2})
	var sp_off: Node2D = w._spawn("spike", player.global_position + Vector2(40, -8), {"radius": 11.0, "duration": 0.2, "color": Warlord.TELL, "damage": 5})
	await _frames(6)
	var early := hb - _player_total(player)
	await _frames(40)
	player.is_invincible = false
	_check(early == 0 and hb - _player_total(player) == 2 and is_instance_valid(sp_on) == false and is_instance_valid(sp_off) == false,
		"OW-14: Rock spikes only hurt once they erupt, and only whoever stands on them", "early %d, total %d" % [early, hb - _player_total(player)])

	# nổi điên dưới 50% máu
	_clear_hazards(w)
	w.global_position = w.get_meta("home")
	w.take_damage(w.hp - int(w.max_hp * 0.5) + 1)
	_check(w.enraged and w.warcry_timer <= 0.0 and _banner_has("RAGE") and w._spike_dirs().size() == 3 and w._wave_dirs().size() == 3
		and w._speed() > w.move_speed,
		"OW-15: Below half HP he flies into a rage: roars again right away, 3 rock lines / 3 wind waves, faster")
	w.action_timer = 0.0
	waited = 0
	while w.action != "warcry" and waited < 120:
		await _frames(1)
		waited += 1
	var roared: bool = w.action == "warcry"
	while w.action == "warcry" and waited < 500:
		await _frames(1)
		w.action_timer = 999.0
		waited += 1
	_check(roared and w.minions.size() == 3, "OW-16: The enraged war cry calls 3 soldiers", "%d" % w.minions.size())

	# chết: lính tan rã, phòng mở, cổng + 2 rương, xu, đồ
	_clear_hazards(w)
	var minion_refs: Array = w.minions.duplicate()
	var coins_before: int = GameManager.coins
	var items_before := get_tree().get_nodes_in_group("world_items").size()
	w.take_damage(9999)
	_check(w.is_dead and w.hp == 0 and w.untargetable and w.hazards.is_empty(), "OW-17: He dies (and his attacks vanish)")
	waited = 0
	while is_instance_valid(w) and waited < 300:
		await _frames(1)
		waited += 1
	await _frames(4)
	var soldiers_left := 0
	for m in minion_refs:
		if is_instance_valid(m):
			soldiers_left += 1
	var portals := 0
	var chests := 0
	for child in gen.get_children():
		if child.scene_file_path == "res://Scene/Map/portal.tscn":
			portals += 1
		if child.get("is_boss_chest") == true:
			chests += 1
	_check(not is_instance_valid(w) and soldiers_left == 0 and manager.is_cleared and not manager.is_locked and portals == 1 and chests == 2,
		"OW-18: His soldiers scatter, the room opens, the descent portal and 2 boss chests appear", "soldiers %d portal %d chests %d" % [soldiers_left, portals, chests])
	var coin_pickups := get_tree().get_nodes_in_group("coin_pickups").size()
	_check(GameManager.coins > coins_before or coin_pickups > 0, "OW-19: He drops coins", "coins %d -> %d, pickups %d" % [coins_before, GameManager.coins, coin_pickups])
	_check(get_tree().get_nodes_in_group("world_items").size() > items_before, "OW-20: He drops an item")
	world.queue_free()
	await _frames(2)

## Cùng seed, cùng vị trí người chơi: đúng cùng chuỗi đòn / vị trí (Combat Replay khớp).
func _record_run() -> Array:
	GameManager.set_character_by_index(2)
	GameManager.start_new_run(_seed_with_warlord("OW-DETERMINISM", 4), false, [])
	GameManager.current_level = 4
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var trace: Array = []
	var manager = gen.room_managers[gen.room_types.find(gen.RoomType.BOSS)]
	var w = manager.enemies[0]
	if w.get_script() != Warlord:
		world.queue_free()
		return trace
	var player: Node2D = gen._resolve_player_node()
	player.max_hp = 9999
	player.hp = 9999
	player.set_physics_process(false)
	player.global_position = w.global_position + Vector2(30, 90)
	manager.lock_room()
	var last := ""
	for i in range(60 * 20):
		await get_tree().physics_frame
		player.hp = 9999
		var key := "%s:%d" % [w.action, w.minions.size()]
		if key != last:
			trace.append("%d@%s" % [i, key])
			last = key
	trace.append(str(w.global_position.round()))
	world.queue_free()
	await _frames(2)
	return trace

func _test_determinism() -> void:
	var a: Array = await _record_run()
	var b: Array = await _record_run()
	_check(a.size() > 10 and a == b, "OW-21: Same seed, same positions -> exactly the same attacks, soldiers and position for 20 s", "%d events" % a.size())
