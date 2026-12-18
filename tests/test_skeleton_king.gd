extends Node
## Skeleton King arena: floor rotation, fixed layout, missing-wall gap, intro cutscene, crystals, lasers, summons, death,
## and the floor-3 story cutscene (Cindera + Groundbreaker) after taking the portal.

const WORLD_SCENE := preload("res://world.tscn")
const LaserVolley := preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_laser.gd")
const Intro := preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_intro.gd")
const WallGap := preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_wall_gap.gd")
const Meeting := preload("res://Scene/Cutscene/villain_meeting_cutscene.gd")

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
	print("\n=== SKELETON KING TESTS ===")
	_test_floor_rotation_and_layout()
	await _test_north_corridor_wall_gap()
	await _test_boss_fight()
	print("[SUMMARY] SKELETON KING: %d PASSED | %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _make_gen(level: int) -> TileMap:
	var world = WORLD_SCENE.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	gen.map_seed = "ALOALO1234"
	gen.current_level = level
	gen.generate_dungeon()
	return gen

func _test_floor_rotation_and_layout() -> void:
	var expected := {1: false, 2: false, 3: true, 4: false, 5: false, 6: true, 9: true}
	var ok := true
	for lv in expected:
		var gen := _make_gen(lv)
		var boss_idx: int = gen.room_types.find(gen.RoomType.BOSS)
		var is_king: bool = gen.skeleton_king_room_index == boss_idx and boss_idx >= 0
		if is_king != expected[lv]:
			ok = false
			print("    level ", lv, " king room mismatch")
		if is_king:
			var room: Rect2i = gen.generated_rooms[boss_idx]
			if room.size != gen.SKELETON_KING_ROOM_SIZE:
				ok = false
			# Clean arena: no pillars and no decor clusters inside.
			for x in range(room.position.x, room.end.x):
				for y in range(room.position.y, room.end.y):
					var c := Vector2i(x, y)
					if gen.get_cell_atlas_coords(gen.LAYER_FLOOR, c) != gen.FLOOR_COORD or gen.get_cell_source_id(gen.LAYER_DECOR, c) != -1:
						ok = false
		gen.get_parent().free()
	_check(ok, "SK-01: Skeleton King arena replaces the boss room on floors 3, 6, 9 (fixed 32x18, clean floor)")

	# Non-boss rooms keep their size on king floors (rng consumption preserved).
	var g3 := _make_gen(3)
	var boss3: int = g3.skeleton_king_room_index
	var others_ok := true
	for i in range(g3.generated_rooms.size()):
		if i == boss3:
			continue
		var r: Rect2i = g3.generated_rooms[i]
		if r.size.x < g3.room_min_size or r.size.x > g3.room_max_size or r.size.y < g3.room_min_size or r.size.y > g3.room_max_size:
			others_ok = false
	_check(others_ok and g3.generated_rooms.size() == 16, "SK-02: Other rooms on a king floor stay within normal size bounds")
	_check(g3.enable_combat_room_variants and g3.combat_room_variants.size() == g3.generated_rooms.size()
		and g3.combat_room_variants[boss3] == g3.CombatRoomVariant.NONE and g3.combat_room_pillar_counts[boss3] == 0,
		"SK-02b: Enabled combat variants leave Skeleton King metadata NONE with zero variant pillars")
	g3.get_parent().free()

## GameUI và HUD riêng của nhân vật (CanvasLayer).
func _hud_layers() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("game_ui"):
		if n is CanvasLayer:
			out.append(n)
	return out

## Số khung vật lý đã ghi cho replay (khung đứng yên được gộp bằng "repeat").
func _recorded_ticks() -> int:
	var n := 0
	for f in GameManager.current_recording_frames:
		n += int(f.get("repeat", 1))
	return n

## Missing wall + intro cutscene: the King hides in the dark gap, the hero wonders, the King emerges and slams,
## the hero steps back, then the fight starts. Fixed length, hero input frozen (nothing recorded for the replay).
func _test_intro_cutscene(gen: TileMap, king: Node2D, room: Rect2i, player: Node2D) -> void:
	var gap: Node2D = king.wall_gap
	var gap_rect: Rect2 = gap.gap_rect() if is_instance_valid(gap) else Rect2()
	_check(is_instance_valid(gap) and gap.get_index() < king.sprite.get_index()
		and absf(gap_rect.end.y - (room.position.y * 16.0 - king.position.y)) < 0.5 and gap_rect.size.y == 16.0
		and gap_rect.size.x == 14 * 16.0 and absf(gap_rect.get_center().x) < 0.5,
		"SK-INTRO-01: A 14-tile chunk of the top wall behind the King is missing (dark gap, drawn behind him)", str(gap_rect))
	var wall_cell := Vector2i(room.position.x + int(room.size.x * 0.5) - 3, room.position.y - 1)
	_check(gen.get_cell_source_id(gen.LAYER_FLOOR, wall_cell) != -1, "SK-INTRO-02: The gap is only painted - wall tiles and collision stay")
	_check(king.sprite.modulate.a == 0.0 and king.has_intro_cutscene() and not king.is_active,
		"SK-INTRO-03: Before anyone enters, the King hides in the darkness (invisible)")

	var announced := [0]
	gen.boss_spawned.connect(func(_b): announced[0] += 1)
	var rec_before: int = _recorded_ticks()
	var start_local := room.get_center() + Vector2i(0, 4)
	player.global_position = gen.to_global(gen.map_to_local(start_local))
	var lock_frames := 0
	while not king.is_intro_playing() and lock_frames < 30:
		await _frames(1)
		lock_frames += 1
	var intro: Node = king.intro
	_check(intro != null and king.is_active and not king.awakened and king.room_manager.is_locked,
		"SK-INTRO-04: Entering seals the gates and starts the intro instead of the fight", "frames=%d" % lock_frames)
	if intro == null:
		return
	var p0: Vector2 = player.global_position
	var rec_frozen: int = _recorded_ticks()
	await _frames(2)
	_check(not player.is_physics_processing() and not player.is_processing_unhandled_input() and player.has_meta("_cutscene_locked")
		and king.crystals.is_empty() and announced[0] == 0 and king.room_manager._boss_plays_intro(),
		"SK-INTRO-05: During the intro the hero is frozen, no crystals, no boss bar or generic boss banner yet")
	var huds := _hud_layers()
	_check(not huds.is_empty() and huds.all(func(l): return not l.visible and not l.is_processing_unhandled_input()),
		"SK-INTRO-05b: The whole HUD is hidden (and its hotkeys off) while the cutscene plays", "%d layer(s)" % huds.size())
	await _frames(int(0.9 * 60))
	var walked: float = player.global_position.distance_to(p0)
	_check(walked > 18.0 and walked < 26.0 and player.global_position.distance_to(gen.to_global(gen.map_to_local(room.get_center()))) < p0.distance_to(gen.to_global(gen.map_to_local(room.get_center()))),
		"SK-INTRO-06: The hero takes a few steps into the arena on their own", "%.1f px" % walked)
	_check(intro.bubble.visible and intro.bubble.label.text == Intro.LINE_WONDER and king.sprite.modulate.a == 0.0,
		"SK-INTRO-07: The hero wonders aloud about the missing wall while the King is still hidden", intro.bubble.label.text)
	var cam: Camera2D = get_viewport().get_camera_2d()
	_check(cam != null and cam.name == "SkeletonKingArenaCamera" and cam.zoom.x > float(king._arena_view()[1]) + 0.3,
		"SK-INTRO-08: The camera first moves in close on the hero and the gap", "zoom=%s" % (str(cam.zoom) if cam != null else "none"))
	while intro.time < Intro.EMERGE_AT + 0.3:
		await _frames(1)
	var a_mid: float = king.sprite.modulate.a
	_check(a_mid > 0.2 and a_mid < 0.9 and king.sprite.modulate.r < 0.3 and intro.eyes.visible,
		"SK-INTRO-09: The King emerges from the darkness as a dark silhouette with glowing eyes", "a=%.2f" % a_mid)
	var before_slam: Vector2 = player.global_position
	while intro.time < Intro.SLAM_AT + 1.2:
		await _frames(1)
	_check(king.sprite.modulate == Color.WHITE and king.anim_name in ["slam", "idle"] and king.volleys.is_empty(),
		"SK-INTRO-10: Fully revealed, he slams his fists on the wall (no shockwave during the intro)")
	var stepped: float = player.global_position.distance_to(before_slam)
	_check(stepped > 10.0 and player.global_position.distance_to(king.global_position) > before_slam.distance_to(king.global_position)
		and intro.bubble.label.text == Intro.LINE_SHOCK,
		"SK-INTRO-11: The hero flinches and steps back from the King", "%.1f px" % stepped)
	var frames_in := 0
	var last_t: float = intro.time
	while king.is_intro_playing() and frames_in < 600:
		last_t = intro.time
		await _frames(1)
		frames_in += 1
	if is_instance_valid(intro):
		last_t = intro.time
	_check(not king.is_intro_playing() and king.awakened and last_t >= Intro.DURATION - 1.0 / 60.0 - 0.001 and last_t < Intro.DURATION + 0.05,
		"SK-INTRO-12: The intro always lasts the same %.1f s, then the King awakens" % Intro.DURATION, "%.2f s" % last_t)
	_check(player.is_physics_processing() and player.is_processing_unhandled_input() and not player.has_meta("_cutscene_locked")
		and announced[0] == 1 and _recorded_ticks() <= rec_frozen + 2,
		"SK-INTRO-13: Control returns, the boss bar appears once, and no replay frames were recorded during the intro",
		"recorded ticks %d -> %d -> %d" % [rec_before, rec_frozen, _recorded_ticks()])
	_check(huds.all(func(l): return is_instance_valid(l) and l.visible and l.is_processing_unhandled_input()),
		"SK-INTRO-13b: The HUD comes back (with the boss bar) when the fight starts")
	await _frames(2)
	_check(get_tree().root.find_child("SkeletonKingIntroLayer", true, false) == null and not is_instance_valid(intro)
		and get_tree().root.find_child("SpeechBubble", true, false) == null,
		"SK-INTRO-14: The cutscene overlay (bars, speech bubble) is cleaned up")

## Chờ tới khi cond() đúng, tối đa max_sec giây thật (cutscene chạy theo thời gian thực, game đang tạm dừng).
func _wait_until(cond: Callable, max_sec: float) -> float:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < int(max_sec * 1000.0):
		await get_tree().process_frame
	return (Time.get_ticks_msec() - t0) / 1000.0

func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	return ev

## Floor 3: taking the portal (after the perk pick) plays the Cindera / Groundbreaker scene once per run,
## with the game paused the whole time (replay-safe), then descends to floor 4.
func _test_story_cutscene(gen: TileMap, player: Node2D) -> void:
	var portal: Node2D = null
	for n in get_tree().get_nodes_in_group("descent_portals"):
		portal = n
	if portal == null:
		_check(false, "SK-STORY-00: portal present")
		return
	GameManager.story_seen.clear()
	GameManager.is_replaying = true
	_check(not Meeting.should_play(gen), "SK-STORY-01: Never plays while watching a replay")
	GameManager.is_replaying = false
	_check(Meeting.should_play(gen) and gen.current_level == 3, "SK-STORY-02: Due on floor 3 when not seen yet this run")
	gen.current_level = 4
	_check(not Meeting.should_play(gen), "SK-STORY-03: Not on other floors")
	gen.current_level = 3

	# một món đồ rơi cạnh cổng (như loot boss): phải được dọn khỏi sân khấu
	var loot: Node2D = (load("res://Scene/Items/WorldItem/WorldItem.tscn") as PackedScene).instantiate()
	loot.item_data = ItemDatabase.get_item("rare_helm")
	gen.get_parent().add_child(loot)
	loot.global_position = portal.global_position + Vector2(50, 60)
	await get_tree().process_frame
	var rec_before: int = _recorded_ticks()
	var hero_scale: Vector2 = player.scale
	var descended := [0]
	portal._after_perk_selection()
	var cs: Node = get_tree().root.get_node_or_null("VillainMeetingCutscene")
	_check(cs != null and get_tree().paused and GameManager.story_seen.get(Meeting.STORY_KEY, false) and not Meeting.should_play(gen),
		"SK-STORY-04: Taking the portal starts the scene, pauses the game and marks it seen for this run")
	if cs == null:
		return
	cs.finished.connect(func(): descended[0] += 1)
	var huds := _hud_layers()
	_check(huds.all(func(l): return not l.visible) and not portal.get_node("TitleLabel").visible,
		"SK-STORY-05: HUD and the gateway caption are hidden")
	var atmo: Node = gen.get_node_or_null("DungeonAtmosphere")
	var portal_anim: Node = portal.get_node_or_null("AnimatedSprite2D")
	var items_hidden := get_tree().get_nodes_in_group("world_items").all(func(n): return not n.visible)
	_check(items_hidden and not loot.visible and atmo != null and atmo.can_process() and portal_anim != null and portal_anim.can_process()
		and not portal.can_process(),
		"SK-STORY-05b: Loot is cleared off the floor; torches, wisps and the gateway swirl keep moving while the game is paused")
	var waited: float = await _wait_until(func(): return cs.phase == "dialog", 8.0)
	await get_tree().process_frame
	var cin: Node2D = cs.actors.get("cindera")
	var gb: Node2D = cs.actors.get("groundbreaker")
	_check(not player.visible and is_instance_valid(cin) and is_instance_valid(gb) and cin.visible and get_tree().paused,
		"SK-STORY-06: The hero has gone into the portal; Cindera stands waiting by the gateway", "%.1f s" % waited)
	var b_cin = cs.bubbles["cindera"]
	_check(cs.line_index == 0 and b_cin.visible and b_cin.thought and b_cin.label.text == Meeting.LINES[0].text and not gb.visible,
		"SK-STORY-07: She thinks to herself (thought bubble) before Groundbreaker shows up", b_cin.label.text)
	cs._input(_key(KEY_SPACE))
	_check(b_cin.is_fully_typed() and cs.line_index == 0, "SK-STORY-08: First press shows the whole line")
	cs._input(_key(KEY_SPACE))
	var b_gb = cs.bubbles["groundbreaker"]
	_check(cs.line_index == 1 and gb.visible and gb.walking and b_gb.visible and not b_cin.visible
		and cs.room_rect.grow(32.0).has_point(gb.global_position) == false or gb.global_position.distance_to(cs._spot("groundbreaker")) > 60.0,
		"SK-STORY-09: Groundbreaker walks in from the corridor while speaking")
	b_gb.complete_typing()
	cs._input(_key(KEY_ENTER))
	_check(cs.line_index == 1, "SK-STORY-10: The next line waits until he has walked in")
	waited = await _wait_until(func(): return not gb.walking, 12.0)
	await get_tree().process_frame
	_check(not gb.walking and gb.global_position.distance_to(cs._spot("groundbreaker")) < 1.0 and gb.sprite.flip_h and not cin.sprite.flip_h,
		"SK-STORY-11: He takes his place next to her and they face each other", "%.1f s" % waited)
	var lines_seen := 2
	cs._input(_key(KEY_E))
	while cs.phase == "dialog" and cs.line_index < Meeting.LINES.size() - 1:
		var b = cs._current_bubble()
		if b.label.text != Meeting.LINES[cs.line_index].text:
			break
		lines_seen += 1
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		cs._input(click)
		cs._input(click)
	if cs.line_index == Meeting.LINES.size() - 1 and cs._current_bubble().label.text == Meeting.LINES[-1].text:
		lines_seen += 1
	_check(lines_seen == Meeting.LINES.size() and cs.line_index == Meeting.LINES.size() - 1
		and cs._current_bubble() == cs.bubbles[Meeting.LINES[-1].who] and get_tree().paused,
		"SK-STORY-12: Every scripted line is shown in order over the right speaker", "%d/%d" % [lines_seen, Meeting.LINES.size()])
	_check(_recorded_ticks() == rec_before, "SK-STORY-13: The world stays paused: no replay frames pass during the scene")
	cs._input(_key(KEY_SPACE))   # hiện hết câu cuối
	cs._input(_key(KEY_SPACE))   # kết thúc
	await _wait_until(func(): return descended[0] > 0, 6.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(descended[0] == 1 and not get_tree().paused and player.visible and player.modulate.a == 1.0 and player.scale.is_equal_approx(hero_scale),
		"SK-STORY-14: After the last line the game resumes and the hero is back")
	await _frames(10)
	_check(gen.current_level == 4 and get_tree().root.find_child("Cutscene_Cindera", true, false) == null
		and get_tree().root.find_child("CutsceneCamera", true, false) == null and huds.all(func(l): return is_instance_valid(l) and l.visible),
		"SK-STORY-15: ...then descends to floor 4 with actors, camera and overlay cleaned up and the HUD back", "floor %d" % gen.current_level)
	_check(not Meeting.should_play(gen), "SK-STORY-16: It does not play again in the same run")

	var cs_ref: WeakRef = weakref(cs)
	await _wait_until(func(): return cs_ref.get_ref() == null, 4.0)

	# ESC skips the whole scene (a stand-in gateway: the real one went with floor 3)
	GameManager.story_seen.clear()
	var gate := Node2D.new()
	gen.add_child(gate)
	gate.global_position = player.global_position + Vector2(0, -40)
	var done2 := [0]
	var cs2: Node = Meeting.start(gen, gate, player, func(): done2[0] += 1)
	await get_tree().process_frame
	cs2._input(_key(KEY_ESCAPE))
	waited = await _wait_until(func(): return done2[0] > 0, 6.0)
	_check(done2[0] == 1 and not get_tree().paused and player.visible and cs2.phase == "done",
		"SK-STORY-17: ESC skips the scene and still continues the descent",
		"%.1f s done=%d paused=%s visible=%s phase=%s" % [waited, done2[0], get_tree().paused, player.visible, cs2.phase])
	var cs2_ref: WeakRef = weakref(cs2)
	await _wait_until(func(): return cs2_ref.get_ref() == null, 4.0)
	gate.queue_free()

func _test_boss_fight() -> void:
	GameManager.set_character_by_index(2)
	GameManager.current_seed = "ALOALO1234"
	GameManager.current_level = 3
	var world = WORLD_SCENE.instantiate()
	add_child(world)
	await _frames(4)
	var gen: TileMap = world.get_node("TileMap")
	var king = gen.active_boss
	_check(is_instance_valid(king) and king.name == "SkeletonKing", "SK-03: Floor 3 spawns the Skeleton King as the active boss")
	if not is_instance_valid(king):
		return
	var room: Rect2i = gen.generated_rooms[gen.skeleton_king_room_index]
	var player: Node2D = gen._resolve_player_node()
	player.max_hp = 999
	player.hp = 999

	# Anchored behind the top wall: sprite bottom sits on the arena's top edge.
	var spr: AnimatedSprite2D = king.sprite
	var sprite_bottom: float = king.position.y + spr.position.y + 348.0 * spr.scale.y * 0.5
	_check(absf(sprite_bottom - room.position.y * 16.0) < 0.5 and absf(king.position.x - (room.position.x + room.size.x * 0.5) * 16.0) < 0.5,
		"SK-04: King is centred on the top wall with his body rising above the arena")

	var hp_before: int = king.hp
	king.take_damage(999)
	_check(king.hp == hp_before, "SK-05: King is invulnerable to direct hits")

	await _test_intro_cutscene(gen, king, room, player)

	king.action_timer = 999.0 # freeze the AI so the checks below are controlled
	var crystals: Array = king.crystals.duplicate()
	_check(king.is_active and king.awakened and crystals.size() == king.max_crystals, "SK-06: Entering the arena awakens the King and raises Soul Crystals", "crystals=%d" % crystals.size())
	var cam: Camera2D = get_viewport().get_camera_2d()
	_check(cam != null and cam.name == "SkeletonKingArenaCamera", "SK-07: Arena camera frames the whole room and the King")
	var in_room := true
	for c in crystals:
		if not room.has_point(gen.local_to_map(c.position)):
			in_room = false
	_check(in_room and crystals[0].has_node("Hurtbox"), "SK-08: Crystals spawn inside the arena with a Hurtbox")

	# Evenly spaced parallel laser lines.
	var cols: Array[int] = king.get_parallel_lines(true, 4, 1)
	var rows: Array[int] = king.get_parallel_lines(false, 4, 2)
	var even := cols.size() >= 7 and rows.size() >= 4
	for i in range(1, cols.size()):
		even = even and cols[i] - cols[i - 1] == 4
	for i in range(1, rows.size()):
		even = even and rows[i] - rows[i - 1] == 4
	even = even and cols[0] >= room.position.x and cols[-1] < room.end.x and rows[-1] < room.end.y
	_check(even, "SK-09: Vertical / horizontal laser lines are parallel and evenly spaced inside the arena", "cols=%s rows=%s" % [cols, rows])

	# Beam damages a player standing on it, not one standing in the gap.
	var p_local: Vector2 = gen.to_local(player.global_position)
	var on_beam: Node2D = LaserVolley.new()
	on_beam.tilemap = gen
	on_beam.add_line(Vector2(p_local.x, room.position.y * 16.0), Vector2(p_local.x, room.end.y * 16.0), 0.0, 0.1, 0.3)
	var off_beam: Node2D = LaserVolley.new()
	off_beam.tilemap = gen
	off_beam.add_line(Vector2(p_local.x + 40.0, room.position.y * 16.0), Vector2(p_local.x + 40.0, room.end.y * 16.0), 0.0, 0.1, 0.3)
	gen.add_child(on_beam)
	gen.add_child(off_beam)
	await _frames(12)
	_check(on_beam.player_hits == 1 and off_beam.player_hits == 0, "SK-10: Active beam hits the player on it once; the gap between beams is safe")
	await _frames(30)
	_check(not is_instance_valid(on_beam), "SK-11: Laser volley frees itself after firing")

	# Shockwave: beams fire one after another.
	king._fire_shockwave()
	var wave: Node2D = king.volleys[-1]
	var starts: Array = []
	for b in wave.beams:
		starts.append(float(b["start"]))
	var sorted_starts := starts.duplicate()
	sorted_starts.sort()
	_check(wave.beams.size() >= 5 and sorted_starts[-1] > sorted_starts[0], "SK-12: Slam shockwave staggers parallel beams across the arena", "beams=%d" % wave.beams.size())
	wave.queue_free()

	# Every pattern stays inside the arena; grid mixes both orientations.
	var patterns_ok := true
	for pat in ["vertical", "horizontal", "grid", "double_vertical"]:
		king._fire_laser_volley(pat)
		var v: Node2D = king.volleys[-1]
		var has_v := false
		var has_h := false
		for b in v.beams:
			var a: Vector2 = b["a"]
			var e: Vector2 = b["b"]
			if is_equal_approx(a.x, e.x): has_v = true
			if is_equal_approx(a.y, e.y): has_h = true
			var rect := Rect2(Vector2(room.position) * 16.0, Vector2(room.size) * 16.0).grow(0.5)
			patterns_ok = patterns_ok and rect.has_point(a) and rect.has_point(e)
		if pat == "grid": patterns_ok = patterns_ok and has_v and has_h
		if pat == "vertical": patterns_ok = patterns_ok and has_v and not has_h
		if pat == "horizontal": patterns_ok = patterns_ok and has_h and not has_v
		v.queue_free()
	king._fire_shockwave("wave_out")
	var wo: Node2D = king.volleys[-1]
	patterns_ok = patterns_ok and wo.beams.size() >= 8
	wo.queue_free()
	_check(patterns_ok, "SK-12b: Vertical, horizontal, grid, double and shockwave patterns all stay inside the arena")

	# Summon existing dungeon enemies.
	king._summon_minions()
	await _frames(2)
	var minions_ok: bool = king.minions.size() >= 2
	for m in king.minions:
		minions_ok = minions_ok and m.is_active and room.has_point(gen.local_to_map(m.position)) and king.room_manager.enemies.has(m)
	_check(minions_ok, "SK-13: King summons existing enemies into the arena", "count=%d" % king.minions.size())

	# Shattering a crystal wounds the King; below 50% he enrages.
	var c0: Node2D = crystals[0]
	c0.take_damage(c0.hp)
	_check(king.hp == hp_before - king.crystal_damage, "SK-14: Shattering a Soul Crystal damages the King", "hp=%d/%d" % [king.hp, king.max_hp])

	# Crystals are rooted: pushes, Yugi pulls and lightning stuns cannot move or freeze them.
	var c1: Node2D = crystals[1]
	var home: Vector2 = c1.position
	c1.global_position += Vector2(60, 40)
	c1.set_physics_process(false)
	preload("res://Scene/Character/Yugi/lightning_hit.gd").apply(c1)
	var pull = preload("res://Scene/Character/Yugi/room_pull.gd").new()
	gen.add_child(pull)
	pull.global_position = player.global_position
	await _frames(1)
	pull._pull_targets()
	var age_before: float = c1.age
	await _frames(10)
	_check(c1.position == home and c1.is_physics_processing() and c1.age > age_before,
		"SK-14b: Soul Crystals cannot be moved, pulled or frozen", "pos=%s home=%s" % [c1.position, home])
	pull.queue_free()

	# A crystal left alone expires and heals the King.
	var hp_mid: int = king.hp
	c1.age = c1.lifetime - 0.05
	await _frames(6)
	_check(c1.expired and king.hp == mini(king.max_hp, hp_mid + king.get_expire_heal()) and not king.crystals.has(c1),
		"SK-14c: An expired crystal vanishes and heals the King", "hp %d -> %d (+%d)" % [hp_mid, king.hp, king.get_expire_heal()])
	await _frames(45)
	_check(not is_instance_valid(c1), "SK-14d: Expired crystal is removed after its fade-out")
	while king.hp > king.max_hp / 2:
		king.on_crystal_shattered(null)
	king.action = ""
	await _frames(3)
	_check(king.enraged and king.current_phase == 2, "SK-15: King enrages at 50% HP")
	king.action_timer = 999.0

	# Kill: minions & crystals vanish, death plays, room unlocks and portal opens.
	while king.hp > 0:
		king.on_crystal_shattered(null)
	await _frames(2)
	_check(king.is_dead and king.minions.is_empty() and king.crystals.is_empty(), "SK-16: Death clears crystals and summoned minions")
	await _frames(200)
	var portal_found := false
	for child in gen.get_children():
		if child.name.begins_with("Portal") or child.get_script() == preload("res://Scene/Map/portal.gd"):
			portal_found = true
	var cam_after: Camera2D = get_viewport().get_camera_2d()
	_check(not is_instance_valid(king) and portal_found and cam_after != null and cam_after.name == "Camera2D",
		"SK-17: After the death animation the arena unlocks, a portal opens and the hero camera returns")
	var gap_left := gen.get_node_or_null("WallGap")
	_check(gap_left != null and gap_left.z_index == 1, "SK-17b: The broken wall stays broken after the King is gone")
	await _test_story_cutscene(gen, player)
	world.queue_free()

## Regression (#122): when a vertical corridor enters the Skeleton King arena through its north wall,
## WallGap must not paint two black cutouts beside the corridor entrance or darken the floor beneath.
func _test_north_corridor_wall_gap() -> void:
	# Unit boundary checks on WallGap directly
	var solid_gap: Node2D = WallGap.new()
	add_child(solid_gap)
	var center_corridor_gap: Node2D = WallGap.new()
	center_corridor_gap.open_columns.assign([-32.0, -16.0, 0.0, 16.0, 32.0])
	add_child(center_corridor_gap)
	var left_jamb_gap: Node2D = WallGap.new()
	left_jamb_gap.open_columns.assign([-144.0]) # right wall jamb [-128, -112] touches BITE_LEFT
	add_child(left_jamb_gap)
	var right_jamb_gap: Node2D = WallGap.new()
	right_jamb_gap.open_columns.assign([128.0]) # left wall jamb [112, 128] touches BITE_RIGHT
	add_child(right_jamb_gap)
	var far_door_gap: Node2D = WallGap.new()
	far_door_gap.open_columns.assign([-160.0, 144.0]) # outside gap + jagged bite margin
	add_child(far_door_gap)

	_check(
		not solid_gap.has_corridor_conflict() and solid_gap.has_visible_gap() and solid_gap.dark_columns().size() == 14
			and solid_gap.get_node("DarknessSpill").visible and solid_gap.get_node("Rubble").visible
			and center_corridor_gap.has_corridor_conflict() and not center_corridor_gap.has_visible_gap()
			and center_corridor_gap.dark_columns().is_empty()
			and not center_corridor_gap.get_node("DarknessSpill").visible and not center_corridor_gap.get_node("Rubble").visible
			and left_jamb_gap.has_corridor_conflict() and right_jamb_gap.has_corridor_conflict()
			and not far_door_gap.has_corridor_conflict() and far_door_gap.dark_columns().size() == 14,
		"SK-GAP-01: WallGap suppresses black patches, spill and rubble whenever a north doorway or its corner jamb intersects the gap"
	)
	for n in [solid_gap, center_corridor_gap, left_jamb_gap, right_jamb_gap, far_door_gap]:
		n.queue_free()
	await _frames(1)

	# Exact Issue #122 repro: seed ALOALO12 Floor 3 (Yugi) has a 5-tile north corridor into Skeleton King room 13
	GameManager.set_character_by_index(4)
	GameManager.current_seed = "ALOALO12"
	GameManager.current_level = 3
	var world3 = WORLD_SCENE.instantiate()
	add_child(world3)
	await _frames(4)
	var gen3: TileMap = world3.get_node("TileMap")
	var king3 = gen3.active_boss
	var room3: Rect2i = gen3.generated_rooms[gen3.skeleton_king_room_index]
	var gap3: Node2D = king3.wall_gap if is_instance_valid(king3) else null
	var spill3: Node2D = gap3.get_node_or_null("DarknessSpill") if is_instance_valid(gap3) else null
	var rubble3: Node2D = gap3.get_node_or_null("Rubble") if is_instance_valid(gap3) else null
	_check(
		is_instance_valid(king3) and is_instance_valid(gap3)
			and gap3.open_columns.size() == 5 and gap3.has_corridor_conflict()
			and not king3.has_visible_wall_gap() and gap3.dark_columns().is_empty()
			and spill3 != null and not spill3.visible and spill3.columns.is_empty()
			and rubble3 != null and not rubble3.visible,
		"SK-GAP-02: ALOALO12 floor 3 north-corridor Skeleton King arena draws zero black wall patches or floor spill",
		"open=%s dark=%s" % [str(gap3.open_columns if gap3 != null else []), str(gap3.dark_columns() if gap3 != null else [])]
	)

	var top_y := room3.position.y - 1
	var door_xs: Array[int] = []
	var wall_intact := true
	for x in range(room3.position.x - 1, room3.end.x + 1):
		var c := Vector2i(x, top_y)
		if gen3.get_cell_source_id(gen3.LAYER_FLOOR, c) == -1:
			wall_intact = false
		elif gen3.get_cell_atlas_coords(gen3.LAYER_FLOOR, c) == gen3.FLOOR_COORD:
			door_xs.append(x)
	var left_corner := Vector2i(door_xs[0] - 1, top_y) if not door_xs.is_empty() else Vector2i.ZERO
	var right_corner := Vector2i(door_xs[-1] + 1, top_y) if not door_xs.is_empty() else Vector2i.ZERO
	_check(
		wall_intact and door_xs.size() == 5
			and gen3.get_cell_atlas_coords(gen3.LAYER_FLOOR, left_corner) != gen3.FLOOR_COORD
			and gen3.get_cell_atlas_coords(gen3.LAYER_FLOOR, right_corner) != gen3.FLOOR_COORD,
		"SK-GAP-03: North wall stays continuous from both corners right up to the 5-tile corridor entrance",
		"door_xs=%s" % str(door_xs)
	)

	# Intro dialogue adapts when the north wall has no missing chunk
	var player3: Node2D = gen3._resolve_player_node()
	player3.global_position = gen3.to_global(gen3.map_to_local(room3.get_center() + Vector2i(0, 4)))
	var wait_f := 0
	while not king3.is_intro_playing() and wait_f < 30:
		await _frames(1)
		wait_f += 1
	await _frames(int(0.9 * 60))
	var line3: String = king3.intro.bubble.label.text if is_instance_valid(king3.intro) and is_instance_valid(king3.intro.bubble) else ""
	_check(
		king3.is_intro_playing() and line3 == Intro.LINE_WONDER_INTACT,
		"SK-GAP-04: Intro dialogue matches intact north wall when corridor enters from above",
		line3
	)

	# Leaving after death must not reparent a suppressed WallGap onto tilemap
	king3._leave_wall_gap()
	king3.queue_free()
	await _frames(2)
	_check(
		gen3.get_node_or_null("WallGap") == null,
		"SK-GAP-05: Defeating Skeleton King on a north-corridor arena leaves no WallGap behind on tilemap"
	)
	world3.queue_free()
	await _frames(2)

	# Non-north-corridor Skeleton King arena on the same seed (ALOALO12 Floor 6) still shows the 14-tile broken wall
	GameManager.current_seed = "ALOALO12"
	GameManager.current_level = 6
	var world6 = WORLD_SCENE.instantiate()
	add_child(world6)
	await _frames(4)
	var gen6: TileMap = world6.get_node("TileMap")
	var king6 = gen6.active_boss
	var gap6: Node2D = king6.wall_gap if is_instance_valid(king6) else null
	_check(
		is_instance_valid(king6) and is_instance_valid(gap6)
			and gap6.open_columns.is_empty() and not gap6.has_corridor_conflict()
			and king6.has_visible_wall_gap() and gap6.dark_columns().size() == 14
			and gap6.get_node("DarknessSpill").visible and gap6.get_node("Rubble").visible,
		"SK-GAP-06: Solid north wall arena (ALOALO12 floor 6) preserves the full 14-tile broken wall visual"
	)
	world6.queue_free()
	await _frames(2)
