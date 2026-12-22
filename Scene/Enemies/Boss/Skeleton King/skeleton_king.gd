extends Node2D
## SKELETON KING — giant boss of the fixed arena that replaces the boss room on
## every 3rd floor (3, 6, 9...). He towers over the arena from behind its top
## wall and cannot be hit directly: heroes must shatter his Soul Crystals.
##
## Attacks (all physics-driven + seeded RNG so replays stay in sync):
##   • Slam  -> laser SHOCKWAVE: parallel beams fire one after another, sweeping
##              down from the King or rippling outward from the centre.
##   • Cast  -> laser VOLLEY: evenly spaced parallel vertical OR horizontal beams
##              (enraged: a full grid, or two shifted vertical volleys).
##   • Cast  -> SUMMON: calls the dungeon's existing enemies into the arena.
## Below 50% HP he becomes enraged: faster, more crystals, harsher patterns.
##
## Intro cutscene (skeleton_king_intro.gd): until the arena seals he hides in the darkness behind the
## top wall; once the hero is inside, a chunk of that wall caves in (skeleton_king_wall_gap.gd) and he
## emerges from the gap.
## Entering plays a fixed-length cutscene (hero wonders about the wall, the King
## emerges and slams, the hero steps back) before he awakens and the fight starts.

signal boss_hp_changed(current_hp: int, max_hp: int, phase: int, boss_name: String)

const FloorBalance = preload("res://Scene/Balance/EnemyFloorBalance.gd")
var armor_piercing: float = 0.0

const BalanceData = preload("res://Scene/BalanceConfig.gd")
const Crystal = preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_crystal.gd")
const LaserVolley = preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_laser.gd")
const Atmosphere = preload("res://Scene/Map/dungeon_atmosphere.gd")
const IntroScript = preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_intro.gd")
const WallGap = preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_wall_gap.gd")
const PassageSeal = preload("res://Scene/Enemies/Boss/Skeleton King/skeleton_king_passage_seal.gd")

const BOSS_NAME: String = "SKELETON KING — LORD OF THE BARROW-DOWNS"
const SPRITE_DIR := "res://Assets/Character/Skeleton King/"
const FRAME_SIZE := Vector2(444, 348)
# name: [file, frames, columns, fps, loop] — from skeleton_king_animations.json
const ANIMS: Dictionary = {
	"idle": ["skeleton_king_idle.png", 26, 8, 10.0, true],
	"idle_enraged": ["skeleton_king_idle_enraged.png", 26, 8, 12.0, true],
	"hit": ["skeleton_king_hit.png", 6, 6, 15.0, false],
	"slam": ["skeleton_king_slam.png", 16, 8, 12.0, false],
	"cast": ["skeleton_king_cast.png", 14, 8, 12.0, false],
	"enrage": ["skeleton_king_enrage.png", 18, 8, 12.0, false],
	"death": ["skeleton_king_death.png", 28, 8, 12.0, false],
}
const SLAM_IMPACT_FRAME := 8
const CAST_RELEASE_FRAME := 9
const TILE := 16.0
const WIDTH_RATIO := 0.58      # King width relative to arena width (example layout)
const HUD_TOP_MARGIN := 24.0   # screen px kept for the boss HP bar
const HUD_BOTTOM_MARGIN := 104.0 # screen px kept for the hotbar / skill labels
const BODY_WIDTH_PX := 430.0   # painted body width inside a 444px frame
const ANCHOR_DEPTH := 16.0     # node sits one tile below the top wall line
const EYE_CENTER_FRAME := Vector2(221.5, 99.0) # between the eye sockets, in a 444x348 frame
const EYE_SPREAD_FRAME := 14.5

# Wiring (set by the dungeon generator before add_child)
var tilemap: TileMap
var room_rect: Rect2i = Rect2i()
var room_manager: Node
var level: int = 3

# Stats
var max_hp: int = 60
var hp: int = 60
var current_phase: int = 1
var crystals_to_defeat: int = 5
var crystal_damage: int = 12
var crystal_hp: int = 6
var max_crystals: int = 2
var max_crystals_enraged: int = 3
var crystal_respawn: float = 2.5
var crystal_lifetime: float = 9.0
var crystal_lifetime_enraged: float = 7.5
var crystal_expire_heal_ratio: float = 0.5
var laser_damage: int = 1
var summon_cap: int = 4
var summon_cap_enraged: int = 6
var action_cooldown: float = 2.6
var action_cooldown_enraged: float = 1.7
var enrage_ratio: float = 0.5

# State (is_active is flipped on by RoomManager.lock_room())
var is_active = false
var is_dead: bool = false
var awakened: bool = false
var enraged: bool = false
var pending_enrage: bool = false
var action: String = ""
var action_timer: float = 1.4
var crystal_timer: float = 0.0
var action_count: int = 0
var event_fired: bool = false
var last_pattern: String = ""
var crystals: Array[Node2D] = []
var minions: Array[Node2D] = []
var volleys: Array[Node2D] = []
var rng := RandomNumberGenerator.new()

# Presentation
var sprite: AnimatedSprite2D
var anim_name: String = ""
var anim_time: float = 0.0
var anim_frame: int = -1
var shake_left: float = 0.0
var arena_camera: Camera2D
var player_camera: Camera2D
var arena_light: PointLight2D

# Intro cutscene (plays every time the arena seals; tests can turn it off before add_child)
var intro_enabled: bool = true
var intro_played: bool = false
var intro: Node = null
var wall_gap: Node2D
var passage_seal: Node2D

static var _frames_cache: SpriteFrames

static func build_sprite_frames() -> SpriteFrames:
	if _frames_cache != null:
		return _frames_cache
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in ANIMS:
		var info: Array = ANIMS[anim]
		var tex: Texture2D = load(SPRITE_DIR + String(info[0]))
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(info[3]))
		frames.set_animation_loop(anim, bool(info[4]))
		for i in range(int(info[1])):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			@warning_ignore("integer_division")
			atlas.region = Rect2(Vector2(i % int(info[2]), i / int(info[2])) * FRAME_SIZE, FRAME_SIZE)
			atlas.filter_clip = true
			frames.add_frame(anim, atlas)
	_frames_cache = frames
	return frames

func _ready() -> void:
	var cfg: Dictionary = BalanceData.get_boss_stats("skeleton_king")
	var tier := maxi(1, int(level / 3.0))
	max_hp = FloorBalance.health(int(cfg.get("hp", 60)), level, true)
	armor_piercing = FloorBalance.penetration(level)
	hp = max_hp
	crystals_to_defeat = int(cfg.get("crystals_to_defeat", 5)) + (tier - 1)
	crystal_damage = ceili(float(max_hp) / float(crystals_to_defeat))
	crystal_hp = int(cfg.get("crystal_hp", 6)) + (tier - 1) * int(cfg.get("crystal_hp_per_tier", 2))
	max_crystals = int(cfg.get("max_crystals", 2))
	max_crystals_enraged = int(cfg.get("max_crystals_enraged", 3))
	crystal_respawn = float(cfg.get("crystal_respawn", 2.5))
	crystal_lifetime = float(cfg.get("crystal_lifetime", 9.0))
	crystal_lifetime_enraged = float(cfg.get("crystal_lifetime_enraged", 7.5))
	crystal_expire_heal_ratio = float(cfg.get("crystal_expire_heal_ratio", 0.5))
	laser_damage = int(cfg.get("laser_damage", 1)) + FloorBalance.damage_bonus(level)
	summon_cap = int(cfg.get("summon_cap", 4))
	summon_cap_enraged = int(cfg.get("summon_cap_enraged", 6))
	action_cooldown = float(cfg.get("action_cooldown", 2.6))
	action_cooldown_enraged = float(cfg.get("action_cooldown_enraged", 1.7))
	enrage_ratio = float(cfg.get("enrage_ratio", 0.5))
	var seed_str := "SKELETON_KING"
	if get_node_or_null("/root/GameManager") != null:
		seed_str = GameManager.current_seed
	rng.seed = hash(seed_str + "_skeleton_king_" + str(level))

	sprite = AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.sprite_frames = build_sprite_frames()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s := get_sprite_scale()
	sprite.scale = Vector2(s, s)
	sprite.centered = true
	sprite.position = Vector2(0, -ANCHOR_DEPTH - FRAME_SIZE.y * s * 0.5)
	# Lit independently of the dark dungeon ambience, like the example layout.
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sprite.material = unshaded
	# Hidden in the darkness behind the top wall until the intro calls him out
	# (without the intro: dormant and dim until the arena seals, as before).
	sprite.modulate = Color(0, 0, 0, 0) if intro_enabled else Color(0.42, 0.42, 0.5)
	wall_gap = WallGap.new()
	wall_gap.open_columns = _top_door_columns()
	# With the intro the wall is still whole until the hero walks in (the intro breaks it);
	# without it the chunk is missing from the start, as before.
	wall_gap.start_intact = intro_enabled
	add_child(wall_gap)
	add_child(sprite)
	_play("idle")

func get_sprite_scale() -> float:
	var arena_w := float(maxi(room_rect.size.x, 10)) * TILE
	return arena_w * WIDTH_RATIO / BODY_WIDTH_PX

func get_chest_global() -> Vector2:
	return global_position + Vector2(0, -ANCHOR_DEPTH - FRAME_SIZE.y * get_sprite_scale() * 0.38)

func get_top_local_y() -> float:
	return position.y - ANCHOR_DEPTH - FRAME_SIZE.y * get_sprite_scale()

# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	_step_anim(delta)
	_update_shake(delta)
	if is_instance_valid(passage_seal):
		passage_seal.step(delta)
		_after_passage_seal()
	if is_instance_valid(wall_gap):
		wall_gap.step(delta)
	if is_dead or not is_active:
		return
	if not awakened:
		if _run_intro(delta):
			return
		_awaken()
	_prune_lists()
	_update_crystals(delta)
	if action == "":
		if pending_enrage:
			_start_enrage()
			return
		action_timer -= delta
		if action_timer <= 0.0:
			_start_next_action()

func _awaken() -> void:
	awakened = true
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.6)
	for i in range(max_crystals):
		_spawn_crystal()
	crystal_timer = crystal_respawn
	action_timer = 1.6
	_setup_arena_camera()
	_setup_arena_light()
	_emit_hp()
	if get_tree():
		get_tree().call_group("game_ui", "show_banner", "THE SKELETON KING RISES — SHATTER HIS SOUL CRYSTALS!", Color(0.9, 0.45, 1.0))

## The broken wall stays broken after the King is gone (the gap outlives him on the tilemap).
func _leave_wall_gap() -> void:
	if is_instance_valid(wall_gap) and is_instance_valid(tilemap) and wall_gap.get_parent() == self:
		wall_gap.reparent(tilemap, true)
		wall_gap.z_index = z_index

## Local left edges of corridor openings in the arena's top wall (kept visible by the wall gap).
func _top_door_columns() -> Array[float]:
	var cols: Array[float] = []
	if not is_instance_valid(tilemap) or room_rect.size == Vector2i.ZERO:
		return cols
	var layer: int = int(tilemap.get("LAYER_FLOOR")) if tilemap.get("LAYER_FLOOR") != null else 0
	var floor_coord = tilemap.get("FLOOR_COORD")
	var y := room_rect.position.y - 1
	for x in range(room_rect.position.x, room_rect.end.x):
		var cell := Vector2i(x, y)
		if tilemap.get_cell_source_id(layer, cell) != -1 and (floor_coord == null or tilemap.get_cell_atlas_coords(layer, cell) == floor_coord):
			cols.append(x * TILE - position.x)
	return cols

## True while the intro cutscene is still playing (the fight waits for it).
func _run_intro(delta: float) -> bool:
	if not intro_enabled or intro_played:
		return false
	if intro == null:
		var hero: Node2D = _intro_hero()
		if hero == null:
			intro_played = true
			break_wall_now()
			_announce_boss()
			return false
		intro = IntroScript.new(self, hero)
		add_child(intro)
	if intro.step(delta):
		intro_played = true
		intro.queue_free()
		intro = null
		_announce_boss()
		return false
	return true

## The HUD boss bar waits for the intro (the generator skipped boss_spawned on entry).
func _announce_boss() -> void:
	if is_instance_valid(tilemap) and tilemap.has_signal("boss_spawned"):
		tilemap.boss_spawned.emit(self)

func _intro_hero() -> Node2D:
	if not is_instance_valid(tilemap) or not tilemap.has_method("_resolve_player_node"):
		return null
	var hero: Node2D = tilemap._resolve_player_node()
	if not is_instance_valid(hero) or not hero.is_inside_tree() or hero.get("is_dead") == true:
		return null
	return hero

## RoomManager skips its generic boss banner when the boss introduces itself.
func has_intro_cutscene() -> bool:
	return intro_enabled and not intro_played and not awakened

func is_intro_playing() -> bool:
	return intro != null

## Intro beat: the chunk of top wall behind him caves in (rumble, falling bricks, dust).
func break_wall() -> void:
	if is_instance_valid(wall_gap):
		wall_gap.collapse()
	shake_left = maxf(shake_left, 0.5)

## The wall is shown broken right away (intro skipped or cut short).
func break_wall_now() -> void:
	seal_top_passage_now()
	if is_instance_valid(wall_gap):
		wall_gap.finish_collapse()

## Intro beat (before the wall caves in): the corridor entering through the top wall sits right where
## the wall will break, so it fades out and is walled off first (skeleton_king_passage_seal.gd).
func seal_top_passage() -> void:
	if is_instance_valid(passage_seal) or not is_instance_valid(tilemap):
		return
	passage_seal = PassageSeal.new()
	passage_seal.setup(tilemap, room_rect, room_manager)
	tilemap.add_child(passage_seal)
	if passage_seal.has_passage():
		passage_seal.start()
		shake_left = maxf(shake_left, 0.25)

func seal_top_passage_now() -> void:
	seal_top_passage()
	if is_instance_valid(passage_seal):
		passage_seal.apply()
	_after_passage_seal()

## Once the doorway is a wall again, the collapse covers the whole chunk (no door columns left open).
func _after_passage_seal() -> void:
	if is_instance_valid(passage_seal) and passage_seal.applied and is_instance_valid(wall_gap) and not wall_gap.open_columns.is_empty():
		var none: Array[float] = []
		wall_gap.set_open_columns(none)

## Intro camera: first a close shot on the hero and the top wall, later pulled back to the arena.
func setup_intro_camera(hero_point: Vector2) -> void:
	_setup_arena_camera(_focus_view(hero_point, global_position + Vector2(0, -2.0 * TILE)))

func intro_camera_to_arena(duration: float) -> void:
	_tween_camera(_arena_view(), duration)

func setup_intro_light() -> void:
	_setup_arena_light()

## Intro beat: fists slam the wall (no shockwave); the impact frame tells the intro.
func play_intro_slam() -> void:
	action = ""
	_play("slam")

## Point between the King's eyes (local to the King) and half the distance between them.
func get_eye_local_center() -> Vector2:
	var s := get_sprite_scale()
	return sprite.position + (EYE_CENTER_FRAME - FRAME_SIZE * 0.5) * s

func get_eye_spread() -> float:
	return EYE_SPREAD_FRAME * get_sprite_scale()

func _start_next_action() -> void:
	action_count += 1
	var cap := summon_cap_enraged if enraged else summon_cap
	var can_summon := minions.size() < cap
	var choice := ""
	if action_count == 1:
		choice = "cast_laser"
	elif action_count == 2 and can_summon:
		choice = "cast_summon"
	else:
		var roll := rng.randf()
		if roll < 0.40:
			choice = "slam"
		elif roll < 0.75 or not can_summon:
			choice = "cast_laser"
		else:
			choice = "cast_summon"
	action = choice
	event_fired = false
	_play("slam" if choice == "slam" else "cast")

func _finish_action() -> void:
	action = ""
	var base := action_cooldown_enraged if enraged else action_cooldown
	action_timer = base + rng.randf_range(0.0, 0.6)
	_play(_idle_anim())

func _idle_anim() -> String:
	return "idle_enraged" if enraged else "idle"

# ------------------------------------------------------------------ animation
func _play(anim: String) -> void:
	anim_name = anim
	anim_time = 0.0
	anim_frame = -1
	sprite.animation = anim
	sprite.stop()
	_set_frame(0)

func _set_frame(frame: int) -> void:
	if frame == anim_frame:
		return
	anim_frame = frame
	sprite.frame = frame
	_on_anim_frame(frame)

func _step_anim(delta: float) -> void:
	if anim_name.is_empty():
		return
	var info: Array = ANIMS[anim_name]
	var count := int(info[1])
	anim_time += delta
	var frame := int(anim_time * float(info[3]))
	if bool(info[4]):
		_set_frame(frame % count)
	elif frame >= count:
		_set_frame(count - 1)
		_on_anim_finished(anim_name)
	else:
		_set_frame(frame)

func _on_anim_frame(frame: int) -> void:
	if intro != null:
		if anim_name == "slam" and frame >= SLAM_IMPACT_FRAME:
			intro.on_slam_impact()
		return
	if event_fired or is_dead:
		return
	if anim_name == "slam" and action == "slam" and frame >= SLAM_IMPACT_FRAME:
		event_fired = true
		_fire_shockwave()
	elif anim_name == "cast" and frame >= CAST_RELEASE_FRAME:
		if action == "cast_laser":
			event_fired = true
			_fire_laser_volley()
		elif action == "cast_summon":
			event_fired = true
			_summon_minions()

func _on_anim_finished(anim: String) -> void:
	if intro != null and anim != "death":
		_play(_idle_anim())
		return
	match anim:
		"death":
			anim_name = ""
			_restore_camera()
			_leave_wall_gap()
			queue_free()
		"enrage", "slam", "cast":
			_finish_action()
		"hit":
			action = ""
			_play(_idle_anim())

# ------------------------------------------------------------------ geometry
func _col_x(col: int) -> float:
	return (float(col) + 0.5) * TILE

func _row_y(row: int) -> float:
	return (float(row) + 0.5) * TILE

func _vertical(col: int) -> Array[Vector2]:
	return [Vector2(_col_x(col), room_rect.position.y * TILE), Vector2(_col_x(col), room_rect.end.y * TILE)]

func _horizontal(row: int) -> Array[Vector2]:
	return [Vector2(room_rect.position.x * TILE, _row_y(row)), Vector2(room_rect.end.x * TILE, _row_y(row))]

## Evenly spaced columns/rows across the arena, starting at a shifted offset.
func get_parallel_lines(vertical: bool, spacing: int, offset: int) -> Array[int]:
	var result: Array[int] = []
	var start := room_rect.position.x if vertical else room_rect.position.y
	var end := room_rect.end.x if vertical else room_rect.end.y
	var i := start + offset
	while i < end:
		result.append(i)
		i += spacing
	return result

func _new_volley() -> Node2D:
	var volley: Node2D = LaserVolley.new()
	volley.tilemap = tilemap
	volley.damage = laser_damage
	volley.armor_piercing = armor_piercing
	volleys.append(volley)
	return volley

func _add_volley(volley: Node2D) -> void:
	if is_instance_valid(tilemap):
		tilemap.add_child(volley)

# Slam impact: a shockwave of parallel beams travelling across the arena.
func _fire_shockwave(force_pattern: String = "") -> void:
	shake_left = 0.35
	var patterns: Array[String] = ["wave_down", "wave_out"]
	var pattern := patterns[rng.randi() % patterns.size()]
	if pattern == last_pattern:
		pattern = patterns[(patterns.find(pattern) + 1) % patterns.size()]
	if force_pattern != "":
		pattern = force_pattern
	last_pattern = pattern
	var volley := _new_volley()
	var warn := 0.55 if enraged else 0.65
	var active := 0.32
	if pattern == "wave_down":
		# Horizontal beams, 3 rows apart, rippling down from the King's hands.
		var step := 0.16 if enraged else 0.22
		var rows := get_parallel_lines(false, 3, 1)
		for k in range(rows.size()):
			var line := _horizontal(rows[k])
			volley.add_line(line[0], line[1], k * step, warn, active)
	else:
		# Vertical beams, 3 columns apart, rippling out from the centre to both walls.
		var step := 0.15 if enraged else 0.2
		@warning_ignore("integer_division")
		var center := room_rect.position.x + room_rect.size.x / 2
		for col in get_parallel_lines(true, 3, (center - room_rect.position.x) % 3):
			var line := _vertical(col)
			@warning_ignore("integer_division")
			volley.add_line(line[0], line[1], absi(col - center) / 3 * step, warn, active)
	_add_volley(volley)

# Cast release: evenly spaced parallel beams.
func _fire_laser_volley(force_pattern: String = "") -> void:
	var patterns: Array[String] = ["vertical", "horizontal"]
	if enraged:
		patterns.append_array(["grid", "double_vertical"])
	var pattern := patterns[rng.randi() % patterns.size()]
	if pattern == last_pattern:
		pattern = patterns[(patterns.find(pattern) + 1) % patterns.size()]
	if force_pattern != "":
		pattern = force_pattern
	last_pattern = pattern
	var volley := _new_volley()
	var warn := 0.8 if enraged else 1.0
	var active := 0.45
	match pattern:
		"vertical":
			for col in get_parallel_lines(true, 4, rng.randi_range(1, 3)):
				var line := _vertical(col)
				volley.add_line(line[0], line[1], 0.0, warn, active)
		"horizontal":
			for row in get_parallel_lines(false, 4, rng.randi_range(1, 3)):
				var line := _horizontal(row)
				volley.add_line(line[0], line[1], 0.0, warn, active)
		"grid":
			var off := rng.randi_range(1, 4)
			for col in get_parallel_lines(true, 5, off):
				var v := _vertical(col)
				volley.add_line(v[0], v[1], 0.0, warn, active)
			for row in get_parallel_lines(false, 5, off):
				var h := _horizontal(row)
				volley.add_line(h[0], h[1], 0.0, warn, active)
		"double_vertical":
			var first := rng.randi_range(1, 2)
			for col in get_parallel_lines(true, 4, first):
				var a := _vertical(col)
				volley.add_line(a[0], a[1], 0.0, warn, active)
			for col in get_parallel_lines(true, 4, first + 2):
				var b := _vertical(col)
				volley.add_line(b[0], b[1], warn + active + 0.15, warn * 0.8, active)
	_add_volley(volley)

# ------------------------------------------------------------------ summons
func _summon_minions() -> void:
	if not is_instance_valid(tilemap):
		return
	var raw_scenes: Variant = tilemap.get("enemy_scenes")
	if not (raw_scenes is Array):
		return
	var scenes: Array = raw_scenes
	if scenes.is_empty():
		return
	var cap := summon_cap_enraged if enraged else summon_cap
	var count := mini(rng.randi_range(3, 4) if enraged else rng.randi_range(2, 3), cap - minions.size())
	for i in range(count):
		var cell := _find_free_cell(4, 2, 4)
		if cell == Vector2i(-9999, -9999):
			break
		var scene: PackedScene = scenes[rng.randi() % scenes.size()]
		var enemy: Node2D = scene.instantiate()
		if "loot_seed" in enemy:
			enemy.loot_seed = rng.randi()
		enemy.combat_floor = level
		enemy.z_index = 2
		enemy.add_to_group("enemies")
		enemy.add_to_group("skeleton_king_minions")
		enemy.set_meta("summoned", true)
		tilemap.add_child(enemy)
		enemy.position = tilemap.map_to_local(cell)
		enemy.is_active = true
		minions.append(enemy)
		if is_instance_valid(room_manager) and "enemies" in room_manager:
			room_manager.enemies.append(enemy)
		_spawn_ring(enemy.position, Color(0.55, 1.0, 0.65))

# ------------------------------------------------------------------ crystals
func _update_crystals(delta: float) -> void:
	var target := max_crystals_enraged if enraged else max_crystals
	if crystals.size() >= target:
		crystal_timer = minf(crystal_timer, crystal_respawn)
		return
	crystal_timer -= delta
	if crystal_timer <= 0.0:
		_spawn_crystal()
		crystal_timer = crystal_respawn * (0.7 if enraged else 1.0)

func _spawn_crystal() -> Node2D:
	if not is_instance_valid(tilemap):
		return null
	var cell := _find_free_cell(3, 5, 3)
	if cell == Vector2i(-9999, -9999):
		return null
	var crystal: Node2D = Crystal.new()
	crystal.king = self
	crystal.max_hp = crystal_hp
	crystal.lifetime = crystal_lifetime_enraged if enraged else crystal_lifetime
	crystal.name = "SoulCrystal"
	tilemap.add_child(crystal)
	crystal.position = tilemap.map_to_local(cell)
	crystals.append(crystal)
	return crystal

## Called by a crystal when the player shatters it.
func on_crystal_shattered(crystal: Node2D) -> void:
	crystals.erase(crystal)
	if is_dead:
		return
	hp = maxi(0, hp - crystal_damage)
	if get_tree():
		get_tree().call_group("game_ui", "spawn_damage_number", get_chest_global(), crystal_damage, Color(1.0, 0.4, 0.9))
	_emit_hp()
	if hp <= 0:
		_die()
		return
	var flash := create_tween()
	flash.tween_property(sprite, "modulate", Color(1.8, 0.7, 1.8), 0.06)
	flash.tween_property(sprite, "modulate", Color.WHITE, 0.2)
	if not enraged and float(hp) <= float(max_hp) * enrage_ratio:
		pending_enrage = true
	if action == "":
		action = "hit"
		_play("hit")

## Called by a crystal whose lifetime ran out: it returns to the King and heals him.
func get_expire_heal() -> int:
	return maxi(1, ceili(float(crystal_damage) * crystal_expire_heal_ratio))

func on_crystal_expired(crystal: Node2D) -> void:
	crystals.erase(crystal)
	if is_dead:
		return
	var heal := mini(get_expire_heal(), max_hp - hp)
	if heal <= 0:
		return
	hp += heal
	if get_tree():
		get_tree().call_group("game_ui", "spawn_damage_number", get_chest_global(), heal, Color(0.35, 1.0, 0.45))
	_emit_hp()
	var glow := create_tween()
	glow.tween_property(sprite, "modulate", Color(0.8, 1.6, 0.9), 0.08)
	glow.tween_property(sprite, "modulate", Color.WHITE, 0.3)

func _find_free_cell(min_player_dist: int, min_crystal_dist: int, top_margin: int) -> Vector2i:
	var player: Node2D = tilemap._resolve_player_node() if tilemap.has_method("_resolve_player_node") else null
	var player_cell := Vector2i(-9999, -9999)
	if is_instance_valid(player):
		player_cell = tilemap.local_to_map(tilemap.to_local(player.global_position))
	for attempt in range(48):
		var cell := Vector2i(
			rng.randi_range(room_rect.position.x + 2, room_rect.end.x - 3),
			rng.randi_range(room_rect.position.y + top_margin, room_rect.end.y - 3))
		if tilemap.has_method("is_valid_entity_spawn_cell") and not tilemap.is_valid_entity_spawn_cell(cell):
			continue
		if Vector2(cell).distance_to(Vector2(player_cell)) < float(min_player_dist):
			continue
		var blocked := false
		for other in crystals + minions:
			if is_instance_valid(other):
				var other_cell := tilemap.local_to_map(other.position)
				if Vector2(cell).distance_to(Vector2(other_cell)) < float(min_crystal_dist):
					blocked = true
					break
		if not blocked:
			return cell
	return Vector2i(-9999, -9999)

# ------------------------------------------------------------------ phases
func _start_enrage() -> void:
	pending_enrage = false
	enraged = true
	current_phase = 2
	action = "enrage"
	shake_left = 0.6
	_play("enrage")
	_emit_hp()
	if get_tree():
		get_tree().call_group("game_ui", "show_banner", "THE SKELETON KING IS ENRAGED!", Color(1.0, 0.3, 0.45))

func _die() -> void:
	is_dead = true
	hp = 0
	action = "death"
	pending_enrage = false
	_emit_hp()
	for list in [volleys, crystals, minions]:
		for node in list:
			if is_instance_valid(node) and not node.is_queued_for_deletion():
				node.queue_free()
		list.clear()
	if get_node_or_null("/root/GameManager") != null:
		GameManager.register_enemy_kill(self, "skeleton_king")
	_drop_boss_loot()
	shake_left = 0.8
	_play("death")

func _drop_boss_loot() -> void:
	var floor_lvl := 1
	var seed_val := 12345
	if get_node_or_null("/root/GameManager") != null:
		floor_lvl = GameManager.current_level
		seed_val = (GameManager.current_seed + "_skeletonking_loot_" + str(floor_lvl)).hash()
	var loot_rng := RandomNumberGenerator.new()
	loot_rng.seed = seed_val
	var boss_item: ItemData = ItemDatabase.get_random_drop(floor_lvl, true, loot_rng)
	if boss_item != null:
		var item_scene = preload("res://Scene/Items/WorldItem/WorldItem.tscn")
		var item_drop = item_scene.instantiate()
		item_drop.item_data = boss_item
		var parent_node = get_parent() if get_parent() != null else get_tree().current_scene
		parent_node.call_deferred("add_child", item_drop)
		item_drop.set_deferred("global_position", global_position)

func take_damage(_amount: int) -> void:
	# Invulnerable: only Soul Crystals can wound the King.
	pass

func _emit_hp() -> void:
	boss_hp_changed.emit(hp, max_hp, current_phase, BOSS_NAME)

func _prune_lists() -> void:
	for list in [crystals, minions, volleys]:
		for i in range(list.size() - 1, -1, -1):
			var node = list[i] # untyped: entries may already be freed
			if not is_instance_valid(node) or node.is_queued_for_deletion() or node.get("is_dead") == true:
				list.remove_at(i)

# ------------------------------------------------------------------ camera / fx
## Whole arena + King framing: [global centre, zoom].
func _arena_view() -> Array:
	var left := room_rect.position.x * TILE - TILE
	var right := room_rect.end.x * TILE + TILE
	var top := get_top_local_y() - 8.0
	var bottom := room_rect.end.y * TILE + TILE
	var area := Vector2(right - left, bottom - top)
	var view := get_viewport_rect().size
	var usable := Vector2(view.x, maxf(120.0, view.y - HUD_TOP_MARGIN - HUD_BOTTOM_MARGIN))
	var zoom := minf(usable.x / area.x, usable.y / area.y)
	# Shift so the arena is centred in the space between the HUD bars.
	var hud_shift := (HUD_BOTTOM_MARGIN - HUD_TOP_MARGIN) * 0.5 / zoom
	return [tilemap.to_global(Vector2((left + right) * 0.5, (top + bottom) * 0.5 + hud_shift)), zoom]

## Closer framing that keeps both global points (and a margin) on screen, never wider than the arena view.
func _focus_view(a: Vector2, b: Vector2) -> Array:
	var view := get_viewport_rect().size
	var span := (a - b).abs() + Vector2(220.0, 150.0)
	var usable := Vector2(view.x, maxf(120.0, view.y - HUD_TOP_MARGIN - HUD_BOTTOM_MARGIN))
	var zoom := clampf(minf(usable.x / span.x, usable.y / span.y), float(_arena_view()[1]), 2.2)
	var hud_shift := (HUD_BOTTOM_MARGIN - HUD_TOP_MARGIN) * 0.5 / zoom
	return [(a + b) * 0.5 + Vector2(0, hud_shift), zoom]

func _tween_camera(view: Array, duration: float) -> void:
	if not is_instance_valid(arena_camera):
		return
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(arena_camera, "global_position", view[0], duration)
	tween.tween_property(arena_camera, "zoom", Vector2(view[1], view[1]), duration)

func _setup_arena_camera(first_view: Array = []) -> void:
	if not is_instance_valid(tilemap) or not is_inside_tree() or is_instance_valid(arena_camera):
		return
	var arena: Array = _arena_view()
	var target: Vector2 = arena[0]
	var zoom: float = arena[1]
	arena_camera = Camera2D.new()
	arena_camera.name = "SkeletonKingArenaCamera"
	tilemap.add_child(arena_camera)
	var player: Node2D = tilemap._resolve_player_node() if tilemap.has_method("_resolve_player_node") else null
	if is_instance_valid(player):
		player_camera = player.get_node_or_null("Camera2D") as Camera2D
	if is_instance_valid(player_camera):
		arena_camera.global_position = player_camera.get_screen_center_position()
		arena_camera.zoom = player_camera.zoom
	else:
		arena_camera.global_position = target
		arena_camera.zoom = Vector2(zoom, zoom)
	arena_camera.make_current()
	_tween_camera(arena if first_view.is_empty() else first_view, 0.9)

func _restore_camera() -> void:
	if is_instance_valid(player_camera):
		player_camera.make_current()
	if is_instance_valid(arena_camera):
		arena_camera.queue_free()
	arena_camera = null

func _exit_tree() -> void:
	if is_instance_valid(arena_camera):
		_restore_camera()

func _setup_arena_light() -> void:
	if DisplayServer.get_name() == "headless" or is_instance_valid(arena_light):
		return
	arena_light = PointLight2D.new()
	arena_light.texture = Atmosphere.get_radial_light_texture()
	arena_light.color = Color(1.0, 0.82, 0.62)
	arena_light.energy = 0.0
	arena_light.texture_scale = float(room_rect.size.x) * TILE / 128.0
	arena_light.position = Vector2(0, room_rect.size.y * TILE * 0.5)
	add_child(arena_light)
	create_tween().tween_property(arena_light, "energy", 0.75, 1.0)

func _update_shake(delta: float) -> void:
	if not is_instance_valid(arena_camera):
		return
	if shake_left > 0.0:
		shake_left -= delta
		var amp := 3.0 * clampf(shake_left / 0.3, 0.0, 1.0)
		arena_camera.offset = Vector2(sin(shake_left * 91.0), cos(shake_left * 73.0)) * amp
	else:
		arena_camera.offset = Vector2.ZERO

func _spawn_ring(local_pos: Vector2, color: Color) -> void:
	var ring := RingFlash.new()
	ring.color = color
	ring.position = local_pos
	tilemap.add_child(ring)

class RingFlash extends Node2D:
	var color := Color.WHITE
	var age := 0.0
	func _ready() -> void:
		z_index = 3
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = mat
	func _physics_process(delta: float) -> void:
		age += delta
		queue_redraw()
		if age >= 0.5:
			queue_free()
	func _draw() -> void:
		var k := age / 0.5
		draw_arc(Vector2.ZERO, 6.0 + 22.0 * k, 0.0, TAU, 28, Color(color, 1.0 - k), 2.5)
		draw_circle(Vector2.ZERO, 10.0 * (1.0 - k), Color(color, 0.35 * (1.0 - k)))
