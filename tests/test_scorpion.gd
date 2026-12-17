extends Node
## Boss Chimera Scorpion: là một trong các boss cuối tầng chọn ngẫu nhiên theo seed (cùng Necromancer / Orc Rider / Orc Warlord,
## tầng chia hết cho 3 vẫn là Skeleton King), trồi lên từ hố trong phòng boss, thanh máu boss, bò quanh người chơi,
## đổi dạng theo thời gian, 8 đòn (trúng khi đứng trong vùng báo trước, trượt khi đứng ngoài), nổi điên,
## chết thì mở phòng, hiện cổng + 2 rương boss, rơi xu + đồ, và chạy lại cùng seed thì ra đúng cùng một chuỗi đòn.

const SaveGuard = preload("res://tests/save_guard.gd")
const WORLD_SCENE := preload("res://world.tscn")
const Scorpion := preload("res://Scene/Enemies/Boss/Scorpion/scorpion_boss.gd")
const Spawner := preload("res://Scene/Map/DungeonSpawner.gd")
const FloorBalance := preload("res://Scene/Balance/EnemyFloorBalance.gd")
const BalanceData := preload("res://Scene/BalanceConfig.gd")

class RuntimeErrorCollector extends Logger:
	var messages: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			script_backtraces: Array[ScriptBacktrace]) -> void:
		if not script_backtraces.is_empty() or file.ends_with(".gd"):
			messages.append("%s:%d %s %s" % [file, line, code, rationale])

var passed := 0
var failed := 0
var _errors := RuntimeErrorCollector.new()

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
	print("\n=== CHIMERA SCORPION BOSS TESTS ===")
	OS.add_logger(_errors)
	var save_guard = SaveGuard.new()
	_test_schedule()
	await _test_fight()
	await _test_determinism()
	OS.remove_logger(_errors)
	for msg in _errors.messages:
		printerr("  [RUNTIME] ", msg)
	_check(_errors.messages.is_empty(), "SC-29: No runtime script errors during Chimera Scorpion tests",
		"" if _errors.messages.is_empty() else "; ".join(_errors.messages))
	save_guard.restore()
	_check(save_guard.is_restored(), "SC-99: the real save file is left exactly as it was")
	print("[SUMMARY] CHIMERA SCORPION: %d PASSED | %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

## Seed đầu tiên (prefix-0, prefix-1, ...) mà boss tầng level là bọ cạp.
func _seed_with_scorpion(prefix: String, level: int) -> String:
	for i in range(200):
		var seed_text := "%s-%d" % [prefix, i]
		if Spawner.floor_boss_id(seed_text, level) == "scorpion":
			return seed_text
	return ""

func _test_schedule() -> void:
	var ok_rules := true
	var rule_detail := ""
	var counts := {}
	for boss_id in Spawner.FLOOR_BOSSES:
		counts[boss_id] = 0
	var floor1 := {}
	var non_king := 0
	for n in range(60):
		var seed_text := "SCHED-%d" % n
		var previous := ""
		for lv in range(1, 10):
			var id := Spawner.floor_boss_id(seed_text, lv)
			if lv % 3 == 0:
				if id != "skeleton_king":
					ok_rules = false
					rule_detail = "%s floor %d: %s" % [seed_text, lv, id]
			else:
				non_king += 1
				if not counts.has(id) or id == previous:
					ok_rules = false
					rule_detail = "%s floor %d: %s after %s" % [seed_text, lv, id, previous]
				else:
					counts[id] += 1
				if lv == 1:
					floor1[id] = true
			ok_rules = ok_rules and Spawner.floor_boss_id(seed_text, lv) == id
			previous = id
	_check(ok_rules and Spawner.FLOOR_BOSSES.has("scorpion"),
		"SC-01: Every 3rd floor is still the Skeleton King; other floors pick from the floor-boss pool (with the scorpion), never the previous floor's boss",
		rule_detail)
	var share := float(counts["scorpion"]) / float(non_king)
	var all_seen := true
	for boss_id in counts:
		all_seen = all_seen and counts[boss_id] > 0
	var fair := 1.0 / float(Spawner.FLOOR_BOSSES.size())
	_check(all_seen and floor1.size() == Spawner.FLOOR_BOSSES.size() and share > fair * 0.6 and share < fair * 1.5,
		"SC-02: Every floor boss turns up (also on floor 1); the scorpion gets a fair share of the non-King floors",
		"%s (scorpion %.0f%%)" % [str(counts), share * 100.0])
	# chọn boss không đụng tới RNG / kế hoạch sinh bản đồ; phòng boss vốn trống (không cột, đồ trang trí, bẫy)
	var ok_rng := true
	var arena := ""
	for seed_text in ["ALOALO1234", "SC-A", "SC-B"]:
		for lv in [1, 2, 4, 5]:
			var world = WORLD_SCENE.instantiate()
			var gen: TileMap = world.get_node("TileMap")
			gen.map_seed = seed_text
			gen.current_level = lv
			gen.generate_dungeon()
			var state_before: int = gen.rng.state
			var plan_before := str(gen.planned_enemy_spawns)
			var id: String = gen.get_floor_boss_id()
			ok_rng = ok_rng and id == Spawner.floor_boss_id(seed_text, lv) and gen.rng.state == state_before and str(gen.planned_enemy_spawns) == plan_before
			var boss_idx: int = gen.room_types.find(gen.RoomType.BOSS)
			var problem := _arena_problem(gen, boss_idx)
			if problem != "":
				arena = "%s floor %d: %s" % [seed_text, lv, problem]
			world.free()
	_check(ok_rng and arena == "", "SC-03: Picking the boss uses its own RNG (same seed -> same boss, map / enemy plans unchanged); the boss room is an empty arena",
		arena)

## "" nếu phòng trống trơn: không ô tường (cột đá), không đồ trang trí, không bẫy gai trong phòng.
func _arena_problem(gen: TileMap, room_index: int) -> String:
	var room: Rect2i = gen.generated_rooms[room_index]
	for x in range(room.position.x, room.end.x):
		for y in range(room.position.y, room.end.y):
			var cell := Vector2i(x, y)
			if gen.get_cell_atlas_coords(gen.LAYER_FLOOR, cell) != gen.FLOOR_COORD:
				return "pillar at %s" % cell
			if gen.get_cell_source_id(gen.LAYER_DECOR, cell) != -1:
				return "decoration at %s" % cell
	for t in gen.reserved_trap_positions:
		if room.has_point(t):
			return "spike trap at %s" % t
	return ""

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
		if i == 0 and attack == "orbs" and hero_offset.length() < 100.0:
			# hướng vòng cầu được chọn ngẫu nhiên lúc bắt đầu: đứng đúng trên đường bay của một quả
			player.global_position = sc.global_position + Scorpion.BODY_CENTER + sc.aim * hero_offset.length() + Vector2(0, 8)
		if i == 3 and dodge != Vector2.ZERO:
			player.global_position += dodge
		player.is_invincible = false        # đếm cả các nhịp vũng độc
		sc.form_timer = 999.0
		sc.action_timer = 999.0
		if sc.action == "":
			break
	await _frames(2)
	return before - _player_total(player)

## Một trong 4 hướng (phải / trái / dưới / trên) cách from dist px mà còn nhiều chỗ nhất trong phòng.
func _far_offset(room_world: Rect2, from: Vector2, dist: float) -> Vector2:
	var best := Vector2(0, dist)
	var best_room := -INF
	for d in [Vector2(dist, 0), Vector2(-dist, 0), Vector2(0, dist), Vector2(0, -dist)]:
		var p: Vector2 = from + d
		var room_left := minf(minf(p.x - room_world.position.x, room_world.end.x - p.x), minf(p.y - room_world.position.y, room_world.end.y - p.y))
		if room_left > best_room:
			best_room = room_left
			best = d
	return best

func _clear_hazards(sc: Node) -> void:
	for h in sc.hazards:
		if is_instance_valid(h):
			h.queue_free()
	sc.hazards.clear()

func _test_fight() -> void:
	var seed_text := _seed_with_scorpion("SC-FIGHT", 2)
	GameManager.set_character_by_index(2)
	GameManager.start_new_run(seed_text, false, [])
	GameManager.current_level = 2
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var idx: int = gen.room_types.find(gen.RoomType.BOSS)
	var manager = gen.room_managers[idx]
	var sc = manager.enemies[0] if manager.enemies.size() == 1 else null
	var room_world := Rect2(gen.to_global(Vector2(manager.room_rect.position) * 16.0), Vector2(manager.room_rect.size) * 16.0)
	_check(sc != null and sc.get_script() == Scorpion and manager.is_boss_room and gen.active_boss == sc
		and sc.is_in_group("enemies") and sc.is_in_group("boss") and room_world.has_point(sc.global_position),
		"SC-04: When the seed picks it, the scorpion is the floor boss in the boss room", "%s floor 2" % seed_text)
	if sc == null:
		world.queue_free()
		return
	var cfg: Dictionary = BalanceData.get_boss_stats("scorpion")
	_check(sc.max_hp == FloorBalance.health(int(cfg["hp"]), 2, true) and sc.hp == sc.max_hp and sc.max_hp == 83
		and sc.damage == int(cfg["damage"]) + FloorBalance.damage_bonus(2) and sc.armor_piercing == FloorBalance.penetration(2)
		and sc.move_speed == float(cfg["speed"]) and BalanceData.is_boss_reward("scorpion"),
		"SC-05: Boss stats from Scene/Balance/Bosses/scorpion.tres, scaled by floor like the other bosses", "hp %d dmg %d" % [sc.max_hp, sc.damage])
	var hp0: int = sc.hp
	sc.take_damage(5)
	_check(sc.anim_name == "pit" and sc.untargetable and sc.hp == hp0 and sc.hurtbox.get_child(0).disabled,
		"SC-06: Before the room seals there is only a dark pit (untargetable)")

	var arena_problem := _arena_problem(gen, idx)
	var traps_in_room := 0
	for n in gen.get_children():
		if n.scene_file_path == "res://Scene/Map/SpikeTrap.tscn" and room_world.grow(8.0).has_point(n.global_position):
			traps_in_room += 1
	# bẫy gai các phòng khác: bỏ đi để chỉ đo đòn của bọ cạp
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
	var boss_banner := false
	for ui in get_tree().get_nodes_in_group("game_ui"):
		if "banner_label" in ui and ui.banner_label != null and ui.banner_label.text.contains("BOSS CHIEFTAIN EMERGES"):
			boss_banner = true
	_check(sc.is_active and sc.awakened and sc.action == "emerge" and announced[0] == 1 and sc.untargetable
		and boss_banner and arena_problem == "" and traps_in_room == 0,
		"SC-07: Sealing the empty boss room: it bursts out of the pit, the boss bar and \"BOSS CHIEFTAIN EMERGES\" show like the other bosses",
		"traps %d %s" % [traps_in_room, arena_problem])
	var waited := 0
	while sc.action == "emerge" and waited < 400:
		await _frames(1)
		waited += 1
	_check(not sc.untargetable and sc.form == Scorpion.Form.VOID and sc.anim_name == "void_idle"
		and bar_names.size() > 0 and bar_names[-1].contains("VOID"),
		"SC-08: After emerging it can be hit and starts in VOID form", bar_names[-1] if bar_names.size() > 0 else "")

	# giữa các đòn: bò vòng quanh người chơi, không đứng yên
	sc.form_timer = 999.0
	sc.action_timer = 999.0
	var path := 0.0
	var moving := 0
	var min_gap := INF
	var in_room := true
	var orbit_flips := 0
	var last_dir: float = sc._orbit_dir
	var last_pos: Vector2 = sc.global_position
	var roam_frames := 60 * 5
	for i in range(roam_frames):
		await get_tree().physics_frame
		sc.action_timer = 999.0
		sc.form_timer = 999.0
		path += sc.global_position.distance_to(last_pos)
		if sc.global_position.distance_to(last_pos) > 0.3:
			moving += 1
		last_pos = sc.global_position
		min_gap = minf(min_gap, (sc.global_position + Scorpion.BODY_CENTER).distance_to(player.global_position + Vector2(0, -8)))
		in_room = in_room and room_world.has_point(sc.global_position)
		if sc._orbit_dir != last_dir:
			orbit_flips += 1
			last_dir = sc._orbit_dir
	_check(path > 150.0 and moving > roam_frames * 0.8 and min_gap > 30.0 and in_room and orbit_flips > 0,
		"SC-09: Between attacks it keeps crawling around the player (not standing still), keeps its distance and stays in the room",
		"%.0f px in 5 s, moving %d%% of the time, closest %.0f px, %d turns" % [path, roundi(moving * 100.0 / roam_frames), min_gap, orbit_flips])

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
	# chỗ đứng xa (ngoài tầm vòng chấn động) nhưng vẫn trong phòng: phòng khoá sẽ kéo người chơi ở ngoài vào lại
	var far := _far_offset(room_world, sc.get_meta("home"), 140.0)
	# [mã, dạng, đòn, chỗ đứng khi trúng, chỗ đứng khi né, bước né sau khi vùng báo trước hiện, mô tả]
	var cases := [
		["SC-11", F.POISON, "spit", Vector2(0, 90), Vector2(0, 90), Vector2(110, 0), "Venom spit: puddles where you stood - stay and you are hurt, step away and you are not"],
		["SC-12", F.POISON, "sting", Vector2(0, 55), Vector2(0, 55), Vector2(60, 0), "Tail sting hits along its warned line; stepping aside dodges it"],
		["SC-13", F.EARTH, "quake", Vector2(0, 80), far, Vector2.ZERO, "Quake rings hit within their reach, not beyond"],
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

	# nổi điên dưới 50% máu NGAY GIỮA ĐÒN ROCKS (hồi quy Issue #119: không crash targets[5])
	_clear_hazards(sc)
	sc.global_position = sc.get_meta("home")
	player.global_position = sc.global_position + Vector2(0, 100)
	sc.form = F.EARTH
	sc._play(sc.FORM_INFO[F.EARTH].idle)
	sc.form_timer = 999.0
	sc.action_timer = 999.0
	sc._start("rocks")
	var mid_rocks: Array = []
	waited = 0
	while sc.stage < 3 and waited < 60:
		await _frames(1)
		sc.form_timer = 999.0
		sc.action_timer = 999.0
		for hz in sc.hazards:
			if is_instance_valid(hz) and hz.kind == "rock" and not mid_rocks.has(hz):
				mid_rocks.append(hz)
		waited += 1
	var targets_before_enrage: int = sc.targets.size()
	sc.take_damage(sc.hp - int(sc.max_hp * 0.5))
	_check(sc.enraged and sc.form_timer <= 1.0 and sc.hp < sc.max_hp * 0.5, "SC-20: Below half HP it grows frenzied and shifts sooner")
	waited = 0
	while sc.action == "rocks" and waited < 240:
		await _frames(1)
		sc.form_timer = 999.0
		sc.action_timer = 999.0
		for hz in sc.hazards:
			if is_instance_valid(hz) and hz.kind == "rock" and not mid_rocks.has(hz):
				mid_rocks.append(hz)
		waited += 1
	_check(sc.action == "" and targets_before_enrage == 5 and mid_rocks.size() == 5 and _errors.messages.is_empty(),
		"SC-26: Entering Enraged mid-Rocks completes without out-of-bounds crash and spawns all 5 planned rocks (#119)",
		"targets=%d rocks=%d errors=%d" % [targets_before_enrage, mid_rocks.size(), _errors.messages.size()])

	# bắt đầu Rocks khi đã ở trạng thái Enraged: tạo đủ 7 đá rơi hợp lệ
	_clear_hazards(sc)
	sc.form = F.EARTH
	sc._start("rocks")
	var enraged_rocks: Array = []
	waited = 0
	while sc.action == "rocks" and waited < 240:
		await _frames(1)
		sc.form_timer = 999.0
		sc.action_timer = 999.0
		for hz in sc.hazards:
			if is_instance_valid(hz) and hz.kind == "rock" and not enraged_rocks.has(hz):
				enraged_rocks.append(hz)
		waited += 1
	_check(sc.action == "" and sc.targets.size() == 7 and enraged_rocks.size() == 7 and _errors.messages.is_empty(),
		"SC-27: Starting Rocks while already Enraged spawns all 7 rocks cleanly",
		"targets=%d rocks=%d" % [sc.targets.size(), enraged_rocks.size()])

	# nổi điên giữa đòn Quake: 3 vòng chấn động vẫn giữ đúng bán kính của vùng cảnh báo ban đầu
	_clear_hazards(sc)
	sc.enraged = false
	sc.hp = sc.max_hp
	sc.form = F.EARTH
	sc._start("quake")
	await _frames(2)
	var quake_tg_radius := -1.0
	for hz in sc.hazards:
		if is_instance_valid(hz) and hz.kind == "telegraph_circle":
			quake_tg_radius = float(hz.radius)
	sc.take_damage(sc.hp - int(sc.max_hp * 0.5))
	var quake_rings: Array = []
	var rings_match := true
	waited = 0
	while sc.action == "quake" and waited < 240:
		await _frames(1)
		sc.form_timer = 999.0
		sc.action_timer = 999.0
		for hz in sc.hazards:
			if is_instance_valid(hz) and hz.kind == "ring" and not quake_rings.has(hz):
				quake_rings.append(hz)
				rings_match = rings_match and is_equal_approx(float(hz.radius), quake_tg_radius)
		waited += 1
	_check(sc.action == "" and sc.enraged and is_equal_approx(quake_tg_radius, 110.0) and quake_rings.size() == 3 and rings_match,
		"SC-28: Entering Enraged mid-Quake keeps ring radii consistent with the started telegraph",
		"tg=%.0f rings=%d match=%s" % [quake_tg_radius, quake_rings.size(), str(rings_match)])

	# chết: xu, đồ, mở phòng, cổng xuống tầng + 2 rương boss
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
	var portals := 0
	var chests := 0
	for child in gen.get_children():
		if child.scene_file_path == "res://Scene/Map/portal.tscn":
			portals += 1
		if child.get("is_boss_chest") == true:
			chests += 1
	_check(not is_instance_valid(sc) and manager.is_cleared and not manager.is_locked and portals == 1 and chests == 2,
		"SC-22: Once it sinks back into the pit the room opens, the descent portal and 2 boss chests appear", "portal %d chests %d" % [portals, chests])
	_check(GameManager.coins > coins_before or coin_pickups > 0, "SC-23: It drops coins", "coins %d -> %d, pickups %d" % [coins_before, GameManager.coins, coin_pickups])
	_check(get_tree().get_nodes_in_group("world_items").size() > items_before, "SC-24: It drops an item")
	world.queue_free()
	await _frames(2)

## Cùng seed, cùng vị trí người chơi: đúng cùng chuỗi dạng / đòn (Combat Replay khớp).
func _record_run() -> Array:
	GameManager.set_character_by_index(2)
	GameManager.start_new_run(_seed_with_scorpion("SC-DETERMINISM", 4), false, [])
	GameManager.current_level = 4
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var trace: Array = []
	var manager = gen.room_managers[gen.room_types.find(gen.RoomType.BOSS)]
	var sc = manager.enemies[0]
	if sc.get_script() != Scorpion:
		world.queue_free()
		return trace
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
