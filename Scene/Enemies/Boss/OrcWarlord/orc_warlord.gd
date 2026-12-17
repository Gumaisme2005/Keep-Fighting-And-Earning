extends CharacterBody2D
## GORZAK THE RED CLEAVER — ORC WARLORD: boss cuối tầng, chọn ngẫu nhiên theo seed cùng Necromancer / Orc Rider /
## Chimera Scorpion (DungeonSpawner.floor_boss_id; tầng chia hết cho 3 vẫn là Skeleton King). Hình: Otsoga.
##
## Trước khi có người vào phòng boss, phòng trống. Đóng cổng thì một bóng đen lớn dần giữa phòng rồi Gorzak từ trên
## trời rơi xuống (đứng trong bóng là trúng đòn), chĩa rìu thách thức, rồi vào trận. Giữa các đòn hắn bước vòng
## quanh người chơi ở tầm rìu. Đòn nào cũng có vùng / đường báo trước:
##   HIỆU LỆNH CHIẾN (kỹ năng đặc trưng): cắm rìu gầm lên, gọi 2 lính orc (nổi điên: 3; tối đa 4 con cùng lúc) và tự
##                   cường hoá vài giây (nhanh hơn, nghỉ giữa đòn ngắn hơn). Lần đầu ~4 giây sau khi vào trận, sau đó
##                   mỗi ~13 giây (nổi điên: ~10 giây, và gầm ngay khi vừa nổi điên).
##   ĐẬP ĐẤT    : lao tới, nhảy lên, bổ rìu xuống chỗ người chơi đứng, gai đá trồi thành hàng tiếp theo hướng đó
##                (nổi điên: 3 hàng toả ra).
##   CHÉM XOÁY : cuộn áo choàng lao thẳng một đoạn, kết thúc bằng một vòng chém quanh mình.
##   ĐÂM RÌU   : đâm thẳng về phía người chơi ở gần.
##   CHÉM HẤT  : chém hất lên, bắn một sóng gió lưỡi liềm bay thẳng (nổi điên: 3 sóng toả ra).
## Dưới 50% máu: nổi điên. Chết thì quỳ xuống mờ dần, lính của hắn tan biến.
## Mọi thứ chạy theo khung vật lý (không Timer / Tween) và RNG theo seed run + tầng, nên Combat Replay khớp từng khung.

signal boss_hp_changed(current_hp: int, max_hp: int, phase: int, boss_name: String)

const FloorBalance = preload("res://Scene/Balance/EnemyFloorBalance.gd")
const BalanceData = preload("res://Scene/BalanceConfig.gd")
const Hazard = preload("res://Scene/Enemies/Boss/OrcWarlord/orc_warlord_hazard.gd")
const MINION_SCENES: Array[PackedScene] = [
	preload("res://Scene/Enemies/Orc/orc.tscn"),
	preload("res://Scene/Enemies/Armored_orc/armored_orc.tscn"),
]

const BOSS_NAME := "GORZAK THE RED CLEAVER — ORC WARLORD"
const REWARD_KEY := "orc_warlord"
const SHEET_DIR := "res://Assets/Character/OrcWarlord/orc_warlord_"
const FW := 192
const FH := 128
const COLS := 8
const FPS := 10.0
const SPRITE_OFFSET := Vector2(0, -56)    # chân trong khung ở (96, 120) -> gốc node = chân
const BODY_CENTER := Vector2(0, -30)
const TELL := Color(1.0, 0.36, 0.18)       # màu vùng báo trước
const RALLY := Color(1.0, 0.62, 0.18)      # màu hiệu lệnh chiến

const ACTION_GAP := 1.5
const ACTION_GAP_ENRAGED := 1.0
const ENRAGE_RATIO := 0.5
const PREFERRED_RANGE := 62.0
const ROOM_MARGIN := 22.0
const WARCRY_FIRST := 4.0
const WARCRY_EVERY := 13.0
const WARCRY_EVERY_ENRAGED := 10.0
const RALLY_TIME := 6.0
const DROP_TIME := 0.6
const SLAM_TELEGRAPH := 0.8
const SPIN_TELEGRAPH := 0.35
const THRUST_TELEGRAPH := 0.25
# khung sự kiện (chỉ số trong danh sách khung của từng hoạt ảnh)
const LAND_IMPACT := 0
const ROAR_FRAME := 3
const DASH_START := 3
const SLAM_IMPACT := 12
const SPIN_MOVE_FIRST := 2
const SPIN_MOVE_LAST := 6
const SPIN_ARC := 7
const THRUST_HIT := 3
const WAVE_FRAME := 1

# Gắn bởi DungeonSpawner trước add_child
var tilemap: Node2D
var room_rect := Rect2i()
var combat_floor := 1

var max_hp := 55
var hp := 55
var damage := 3
var armor_piercing := 0.0
var move_speed := 46.0
var move_speed_enraged := 58.0
var minion_cap := 4
var drop_telegraph := DROP_TIME
var slam_telegraph := SLAM_TELEGRAPH
var spin_telegraph := SPIN_TELEGRAPH
var thrust_telegraph := THRUST_TELEGRAPH
var is_active := false            # RoomManager.lock_room() bật lên
var is_dead := false
var awakened := false
var enraged := false
var untargetable := true          # trên trời: trước khi đáp xuống
var action := ""
var action_time := 0.0
var action_timer := 1.0
var warcry_timer := WARCRY_FIRST
var rally_left := 0.0
var stage := 0
var aim := Vector2.RIGHT
var start_pos := Vector2.ZERO
var target_pos := Vector2.ZERO
var marker: Node2D
var hazards: Array[Node2D] = []
var _telegraphs: Array[Node2D] = []
var minions: Array[Node2D] = []
var rng := RandomNumberGenerator.new()
var last_attack := ""
var _move_hit := false
var _orbit_dir := 1.0
var _orbit_left := 0.0
var _walk_time := 0.0
var _flash_color := Color.WHITE
var _flash_left := 0.0
var _flash_total := 0.0
var _anim_done := false
var _anim_speed := 1.0

var sprite: AnimatedSprite2D
var glow: PointLight2D
var hurtbox: Area2D
var body_shape: CollisionShape2D
var anim_name := ""
var anim_time := 0.0
var anim_frame := -1

static var _anims: Dictionary = {}
static var _frames_cache: SpriteFrames

static func _seq(a: int, b: int) -> Array[int]:
	var r: Array[int] = []
	for i in range(a, b + 1):
		r.append(i)
	return r

## tên -> [sheet, danh sách khung trong sheet, lặp?]
static func anim_table() -> Dictionary:
	if _anims.is_empty():
		_anims = {
			"drop": ["land", [0], true],
			"land": ["land", _seq(0, 15), false],
			"idle": ["combo", [0, 1, 2, 1], true],
			"warcry": ["warcry", _seq(0, 18), false],
			"slam": ["slam", _seq(0, 30), false],
			"spin": ["combo", _seq(4, 14), false],
			"thrust": ["combo", _seq(12, 19), false],
			"rising": ["combo", _seq(20, 23), false],
			"kneel": ["slam", [20, 21, 21, 21], false],
		}
	return _anims

static func build_sprite_frames() -> SpriteFrames:
	if _frames_cache != null:
		return _frames_cache
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var sheets := {}
	var table := anim_table()
	for anim in table:
		var info: Array = table[anim]
		var sheet := String(info[0])
		if not sheets.has(sheet):
			sheets[sheet] = load(SHEET_DIR + sheet + ".png")
		frames.add_animation(anim)
		frames.set_animation_speed(anim, FPS)
		frames.set_animation_loop(anim, bool(info[2]))
		for idx in info[1]:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheets[sheet]
			@warning_ignore("integer_division")
			atlas.region = Rect2((idx % COLS) * FW, (idx / COLS) * FH, FW, FH)
			atlas.filter_clip = true
			frames.add_frame(anim, atlas)
	_frames_cache = frames
	return frames

func _ready() -> void:
	var cfg: Dictionary = BalanceData.get_boss_stats(REWARD_KEY)
	max_hp = FloorBalance.health(int(cfg.get("hp", 55)), combat_floor, true)
	hp = max_hp
	damage = int(cfg.get("damage", 3)) + FloorBalance.damage_bonus(combat_floor)
	move_speed = float(cfg.get("speed", move_speed))
	move_speed_enraged = float(cfg.get("speed_enraged", move_speed_enraged))
	minion_cap = int(cfg.get("minion_cap", minion_cap))
	drop_telegraph = maxf(0.1, float(cfg.get("drop_telegraph", DROP_TIME)))
	slam_telegraph = maxf(0.1, float(cfg.get("slam_telegraph", SLAM_TELEGRAPH)))
	spin_telegraph = maxf(0.1, float(cfg.get("spin_telegraph", SPIN_TELEGRAPH)))
	thrust_telegraph = maxf(0.1, float(cfg.get("thrust_telegraph", THRUST_TELEGRAPH)))
	armor_piercing = FloorBalance.penetration(combat_floor)
	var seed_str := "ORC_WARLORD"
	if get_node_or_null("/root/GameManager") != null:
		seed_str = GameManager.current_seed
	rng.seed = hash("%s_orc_warlord_%d_%s" % [seed_str, combat_floor, str(room_rect.position)])
	body_shape = CollisionShape2D.new()
	body_shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	body_shape.shape = circle
	body_shape.position = Vector2(0, -6)
	body_shape.disabled = true
	add_child(body_shape)
	hurtbox = Area2D.new()
	hurtbox.name = "Hurtbox"
	var hb_shape := CollisionShape2D.new()
	hb_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36, 60)
	hb_shape.shape = rect
	hb_shape.position = Vector2(0, -30)
	hb_shape.disabled = true
	hurtbox.add_child(hb_shape)
	add_child(hurtbox)
	sprite = AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.sprite_frames = build_sprite_frames()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = SPRITE_OFFSET
	sprite.visible = false                # chưa rơi xuống
	add_child(sprite)
	if DisplayServer.get_name() != "headless":
		glow = PointLight2D.new()
		glow.name = "RallyGlow"
		glow.texture = preload("res://Scene/Map/dungeon_atmosphere.gd").get_radial_light_texture()
		glow.texture_scale = 1.0
		glow.energy = 0.0
		glow.color = RALLY
		glow.position = BODY_CENTER
		add_child(glow)
	_play("idle")

# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	_step_anim(delta)
	_update_flash(delta)
	if is_dead:
		_step_dying(delta)
		return
	if not is_active:
		return
	if not awakened:
		_awaken()
	_prune()
	if stage > 0:
		action_time += delta
	if action != "drop":
		warcry_timer -= delta
	rally_left = maxf(0.0, rally_left - delta)
	match action:
		"drop":
			_step_drop()
		"warcry":
			_step_warcry()
		"slam":
			_step_slam()
		"spin":
			_step_spin()
		"thrust":
			_step_thrust()
		"rising":
			_step_rising()
		_:
			_step_idle(delta)

func _awaken() -> void:
	awakened = true
	_start("drop")
	# thanh máu boss và banner "BOSS CHIEFTAIN EMERGES" do phòng boss bật khi đóng cổng
	_emit_hp()

# ------------------------------------------------------------------ entrance
func _step_drop() -> void:
	var fall_time := minf(0.3, drop_telegraph * 0.5)
	if stage == 0:
		stage = 1
		marker = _spawn_telegraph("telegraph_circle", global_position, {"radius": 36.0, "duration": drop_telegraph, "color": TELL})
	if stage == 1 and action_time + 1e-6 >= drop_telegraph - fall_time:
		stage = 2
		sprite.visible = true
		_play("drop")
	if stage == 2:
		var k := clampf((action_time - (drop_telegraph - fall_time)) / maxf(fall_time, 0.001), 0.0, 1.0)
		sprite.position = SPRITE_OFFSET + Vector2(0, -220.0 * (1.0 - k * k))
		if action_time + 1e-6 >= drop_telegraph:
			stage = 3
			sprite.position = SPRITE_OFFSET
			_play("land")
			_release_telegraphs()
			_set_targetable(true)
			body_shape.set_deferred("disabled", false)
			_burst(Color(0.85, 0.63, 0.40), 46.0)
			_hit_in_radius(global_position + Vector2(0, -8), 40.0, damage)
	if stage == 3 and _anim_done:
		_end_action()
		action_timer = 0.8
		warcry_timer = WARCRY_FIRST

# ------------------------------------------------------------------ idle / choosing
func _step_idle(delta: float) -> void:
	action_timer -= delta
	var h := _hero()
	if h != null:
		velocity = _roam_velocity(Hazard.hero_center(h), delta)
		move_and_slide()
		if get_slide_collision_count() > 0:
			_orbit_dir = -_orbit_dir
		sprite.flip_h = Hazard.hero_center(h).x < global_position.x
	else:
		velocity = Vector2.ZERO
	_walk_bob(delta)
	if action_timer <= 0.0 and h != null:
		_choose_attack(Hazard.hero_center(h).distance_to(global_position + BODY_CENTER))

## Bước vòng quanh người chơi ở tầm rìu, thỉnh thoảng đổi chiều (RNG của trận), không dồn vào góc phòng.
func _roam_velocity(hero_pos: Vector2, delta: float) -> Vector2:
	_orbit_left -= delta
	if _orbit_left <= 0.0:
		_orbit_left = rng.randf_range(1.2, 2.4)
		if rng.randf() < 0.5:
			_orbit_dir = -_orbit_dir
	var center := global_position + BODY_CENTER
	var to := hero_pos - center
	var dist := to.length()
	var radial := to / dist if dist > 0.01 else Vector2.DOWN
	var approach := clampf((dist - PREFERRED_RANGE) / 30.0, -1.0, 1.0)
	var dir := radial * approach + radial.orthogonal() * _orbit_dir * 0.75
	var inside := global_position
	if room_rect.size != Vector2i.ZERO and is_instance_valid(tilemap):
		var a: Vector2 = tilemap.to_global(Vector2(room_rect.position) * 16.0) + Vector2(ROOM_MARGIN + 20.0, ROOM_MARGIN + 40.0)
		var b: Vector2 = tilemap.to_global(Vector2(room_rect.end) * 16.0) - Vector2(ROOM_MARGIN + 20.0, ROOM_MARGIN)
		inside = global_position.clamp(a, b)
	if inside.distance_to(global_position) > 0.5:
		dir += (inside - global_position).normalized() * 1.2
	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir * _speed()

func _speed() -> float:
	return (move_speed_enraged if enraged else move_speed) * (1.35 if rally_left > 0.0 else 1.0)

## Nhún nhẹ theo bước chân khi đang đi (bộ hình không có hoạt ảnh đi).
func _walk_bob(delta: float) -> void:
	if velocity.length() > 4.0:
		_walk_time += delta
		sprite.position = SPRITE_OFFSET + Vector2(0, -roundf(absf(sin(_walk_time * 10.0)) * 1.5))
	else:
		_walk_time = 0.0
		sprite.position = SPRITE_OFFSET

func _choose_attack(dist: float) -> void:
	if warcry_timer <= 0.0 and minions.size() < minion_cap:
		_start("warcry")
		return
	var pick := _roll_attack(dist)
	if pick == last_attack:
		pick = _roll_attack(dist)       # một lần gieo lại cho đỡ lặp
	last_attack = pick
	_start(pick)

func _roll_attack(dist: float) -> String:
	var roll := rng.randf()
	if dist < 60.0:
		return "thrust" if roll < 0.5 else ("spin" if roll < 0.8 else "slam")
	if dist < 130.0:
		return "spin" if roll < 0.4 else ("slam" if roll < 0.75 else "rising")
	return "rising" if roll < 0.45 else "slam"

func _start(name_: String) -> void:
	_release_telegraphs()
	action = name_
	action_time = 0.0
	stage = 0
	velocity = Vector2.ZERO
	_anim_speed = 1.0
	sprite.position = SPRITE_OFFSET

func _end_action() -> void:
	_release_telegraphs()
	action = ""
	stage = 0
	velocity = Vector2.ZERO
	_anim_speed = 1.0
	var gap := ACTION_GAP_ENRAGED if enraged else ACTION_GAP
	if rally_left > 0.0:
		gap *= 0.6
	action_timer = gap + rng.randf_range(0.0, 0.5)
	_play("idle")

func _aim_at_hero() -> void:
	var h := _hero()
	aim = ((Hazard.hero_center(h) if h != null else global_position + Vector2.RIGHT * 40.0) - (global_position + BODY_CENTER)).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	sprite.flip_h = aim.x < 0.0

# ------------------------------------------------------------------ HIỆU LỆNH CHIẾN
func _step_warcry() -> void:
	if stage == 0:
		stage = 1
		_play("warcry")
		_flash(Color(1.6, 1.1, 0.6), 0.5)
	if stage == 1 and anim_frame >= ROAR_FRAME:
		stage = 2
		_burst(RALLY, 70.0)
		_spawn("burst", global_position + BODY_CENTER, {"radius": 110.0, "duration": 0.7, "color": RALLY})
		_summon()
		rally_left = RALLY_TIME
		if get_tree():
			get_tree().call_group("game_ui", "show_banner", "GORZAK CALLS THE HORDE!", RALLY)
	if stage == 2 and _anim_done:
		warcry_timer = WARCRY_EVERY_ENRAGED if enraged else WARCRY_EVERY
		_end_action()

func _summon() -> void:
	var count := mini(3 if enraged else 2, minion_cap - minions.size())
	var base_angle := rng.randf_range(0.0, TAU)
	var parent: Node = tilemap if is_instance_valid(tilemap) else get_parent()
	for i in range(count):
		var ang := base_angle + TAU * float(i) / float(maxi(count, 1))
		var pos := _clamp_room(global_position + Vector2(cos(ang), sin(ang) * 0.8) * 52.0)
		if is_instance_valid(tilemap) and tilemap.has_method("is_global_pos_wall_or_door") and tilemap.is_global_pos_wall_or_door(pos):
			pos = global_position
		var scene: PackedScene = MINION_SCENES[rng.randi() % MINION_SCENES.size()]
		var enemy: Node2D = scene.instantiate()
		if "loot_seed" in enemy:
			enemy.loot_seed = rng.randi()
		enemy.combat_floor = combat_floor
		enemy.z_index = 2
		enemy.add_to_group("enemies")
		enemy.add_to_group("orc_warlord_minions")
		enemy.set_meta("summoned", true)
		parent.add_child(enemy)
		enemy.global_position = pos
		enemy.is_active = true
		minions.append(enemy)
		_spawn("burst", pos + Vector2(0, -10), {"radius": 22.0, "duration": 0.45, "color": RALLY})

# ------------------------------------------------------------------ ĐẬP ĐẤT
func _step_slam() -> void:
	if stage == 0:
		stage = 1
		_aim_at_hero()
		_play("slam")
		start_pos = global_position
		var h := _hero()
		var feet: Vector2 = (h.global_position if h != null else global_position + aim * 80.0)
		var to := (feet - start_pos).limit_length(180.0)
		target_pos = _clamp_room(start_pos + to)
		var impact_time := slam_telegraph
		_anim_speed = float(SLAM_IMPACT) / (FPS * impact_time)
		_spawn_telegraph("telegraph_circle", target_pos + Vector2(0, -8), {"radius": 36.0, "duration": impact_time, "color": TELL})
		for d in _spike_dirs():
			_spawn_telegraph("telegraph_line", target_pos + Vector2(0, -6), {"direction": d, "length": 30.0 + 18.0 * 5.0 + 10.0,
				"width": 22.0, "duration": impact_time, "color": TELL})
	if stage == 1:
		if anim_frame >= DASH_START:
			var k := clampf((anim_time * FPS - DASH_START) / float(SLAM_IMPACT - DASH_START), 0.0, 1.0)
			global_position = start_pos.lerp(target_pos, k * k * (3.0 - 2.0 * k))
		if anim_frame >= SLAM_IMPACT:
			stage = 2
			_anim_speed = 1.0
			_release_telegraphs()
			global_position = target_pos
			_burst(Color(0.85, 0.63, 0.40), 44.0)
			_hit_in_radius(target_pos + Vector2(0, -8), 40.0, damage + 1)
			for d in _spike_dirs():
				for k in range(6):
					_spawn("spike", _clamp_room(target_pos + d * (30.0 + 18.0 * k)), {"radius": 11.0,
						"duration": 0.12 + 0.07 * k, "color": TELL, "damage": damage})
	if stage == 2 and _anim_done:
		_end_action()

func _spike_dirs() -> Array[Vector2]:
	var dirs: Array[Vector2] = [aim]
	if enraged:
		dirs.append(aim.rotated(deg_to_rad(32.0)))
		dirs.append(aim.rotated(deg_to_rad(-32.0)))
	return dirs

# ------------------------------------------------------------------ CHÉM XOÁY
func _spin_speed() -> float:
	return 250.0 if enraged else 210.0

func _step_spin() -> void:
	var windup := spin_telegraph
	var lead_in := minf(1.0 / FPS, windup * 0.4)
	var hold_time := windup - lead_in
	if stage == 0:
		stage = 1
		_aim_at_hero()
		_play("spin")
		_anim_speed = 0.0                 # giữ thế giơ rìu trong lúc vùng báo trước hiện
		_move_hit = false
		var travel := _spin_speed() * (SPIN_MOVE_LAST - SPIN_MOVE_FIRST + 1) / FPS
		_spawn_telegraph("telegraph_line", global_position + BODY_CENTER * 0.5, {"direction": aim, "length": travel + 30.0,
			"width": 36.0, "duration": windup, "color": TELL})
	if stage == 1 and action_time + 1e-6 >= hold_time:
		stage = 2
		anim_time = 1.0 / FPS
		_set_frame(1)
		_anim_speed = 1.0 / (FPS * maxf(lead_in, 0.001))
	if stage == 2 and (anim_frame >= SPIN_MOVE_FIRST or action_time + 1e-6 >= windup):
		stage = 3
		if anim_frame < SPIN_MOVE_FIRST:
			anim_time = float(SPIN_MOVE_FIRST) / FPS
			_set_frame(SPIN_MOVE_FIRST)
		_anim_speed = 1.0
		_release_telegraphs()
	if stage == 3:
		if anim_frame >= SPIN_MOVE_FIRST and anim_frame <= SPIN_MOVE_LAST:
			velocity = aim * _spin_speed()
			move_and_slide()
			var h := _hero()
			if not _move_hit and h != null and Hazard.hero_center(h).distance_to(global_position + Vector2(0, -16)) <= 28.0:
				_move_hit = true
				FloorBalance.hit(h, damage, armor_piercing)
			if get_slide_collision_count() > 0 and not _only_player_hit():
				velocity = Vector2.ZERO
		else:
			velocity = Vector2.ZERO
		if anim_frame >= SPIN_ARC:
			stage = 4
			_burst(Color(1.0, 0.92, 0.3), 44.0)
			if not _move_hit:           # một lượt chém xoáy chỉ trúng một lần
				_hit_in_radius(global_position + Vector2(0, -20), 46.0, damage)
	if stage == 4 and _anim_done:
		_end_action()

func _only_player_hit() -> bool:
	for i in range(get_slide_collision_count()):
		var c := get_slide_collision(i).get_collider()
		if c == null or not (c is Node) or not (c as Node).is_in_group("player"):
			return false
	return true

# ------------------------------------------------------------------ ĐÂM RÌU
func _step_thrust() -> void:
	if stage == 0:
		stage = 1
		_aim_at_hero()
		_play("thrust")
		var impact_time := thrust_telegraph
		_anim_speed = float(THRUST_HIT) / (FPS * impact_time)
		_spawn_telegraph("telegraph_line", global_position + Vector2(0, -16), {"direction": aim, "length": 74.0, "width": 22.0,
			"duration": impact_time, "color": TELL})
	if stage == 1 and anim_frame >= THRUST_HIT:
		stage = 2
		_anim_speed = 1.0
		_release_telegraphs()
		var h := _hero()
		if h != null and _in_line(Hazard.hero_center(h), global_position + Vector2(0, -16), aim, 74.0, 22.0 + 8.0):
			FloorBalance.hit(h, damage + 1, armor_piercing)
	if stage == 2 and anim_frame <= THRUST_HIT + 1:
		velocity = aim * 90.0               # nhích lên theo cú đâm
		move_and_slide()
	elif stage == 2:
		velocity = Vector2.ZERO
	if stage == 2 and _anim_done:
		_end_action()

# ------------------------------------------------------------------ CHÉM HẤT
func _wave_dirs() -> Array[Vector2]:
	var dirs: Array[Vector2] = [aim]
	if enraged:
		dirs.append(aim.rotated(deg_to_rad(22.0)))
		dirs.append(aim.rotated(deg_to_rad(-22.0)))
	return dirs

func _step_rising() -> void:
	if stage == 0:
		stage = 1
		_aim_at_hero()
		_play("rising")
		_anim_speed = 0.55
		for d in _wave_dirs():
			_spawn_telegraph("telegraph_line", global_position + Vector2(0, -16), {"direction": d, "length": 120.0, "width": 36.0,
				"duration": WAVE_FRAME / (FPS * 0.55), "color": TELL})
	if stage == 1 and anim_frame >= WAVE_FRAME:
		stage = 2
		_anim_speed = 1.0
		_release_telegraphs()
		for d in _wave_dirs():
			_spawn("wave", global_position + Vector2(0, -16) + d * 18.0, {"velocity": d * 165.0, "duration": 2.4,
				"half_width": 18.0, "color": Hazard.WAVE_EDGE, "damage": damage})
	if stage == 2 and _anim_done:
		_end_action()

# ------------------------------------------------------------------ damage / death
func take_damage(amount: int) -> void:
	if not is_active or is_dead or untargetable or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	if get_tree():
		get_tree().call_group("game_ui", "spawn_damage_number", global_position + Vector2(0, -62), amount, Color(1.0, 0.5, 0.2))
	if hp <= 0:
		_die()
		return
	if not enraged and hp <= max_hp * ENRAGE_RATIO:
		enraged = true
		warcry_timer = minf(warcry_timer, 0.0)       # gầm ngay ở lượt sau
		if get_tree():
			get_tree().call_group("game_ui", "show_banner", "GORZAK FLIES INTO A RAGE!", Color(1.0, 0.35, 0.3))
	_flash(Color(1.5, 0.5, 0.5), 0.1)
	_emit_hp()

func _die() -> void:
	is_dead = true
	_set_targetable(false)
	body_shape.set_deferred("disabled", true)
	boss_hp_changed.emit(0, max_hp, 2 if enraged else 1, BOSS_NAME)
	for hz in hazards:
		if is_instance_valid(hz):
			hz.queue_free()
	hazards.clear()
	_telegraphs.clear()
	for m in minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			_spawn_free("burst", m.global_position + Vector2(0, -10), {"radius": 20.0, "duration": 0.45, "color": RALLY})
			m.queue_free()              # quân của hắn tan rã (không thưởng, như lính Necromancer)
	minions.clear()
	if get_node_or_null("/root/GameManager") != null:
		GameManager.register_enemy_kill(self, REWARD_KEY)
	_drop_loot()
	sprite.visible = true
	sprite.position = SPRITE_OFFSET
	_anim_speed = 1.0
	_play("kneel")
	action = "dying"
	action_time = 0.0
	rally_left = 0.0

func _step_dying(delta: float) -> void:
	action_time += delta
	sprite.modulate.a = clampf(1.0 - (action_time - 0.6) / 0.6, 0.0, 1.0)
	if action_time >= 1.2:
		queue_free()

func _drop_loot() -> void:
	var floor_lvl := combat_floor
	var seed_val := hash("ORC_WARLORD_loot_%d" % floor_lvl)
	if get_node_or_null("/root/GameManager") != null:
		seed_val = (GameManager.current_seed + "_orc_warlord_loot_" + str(floor_lvl)).hash()
	var loot_rng := RandomNumberGenerator.new()
	loot_rng.seed = seed_val
	var item: ItemData = ItemDatabase.get_random_drop(floor_lvl, true, loot_rng)
	if item == null:
		return
	var drop = preload("res://Scene/Items/WorldItem/WorldItem.tscn").instantiate()
	drop.item_data = item
	var parent_node := get_parent() if get_parent() != null else get_tree().current_scene
	parent_node.call_deferred("add_child", drop)
	drop.set_deferred("global_position", global_position)

# ------------------------------------------------------------------ helpers
func _emit_hp() -> void:
	boss_hp_changed.emit(hp, max_hp, 2 if enraged else 1, BOSS_NAME)

func _hero() -> Node2D:
	if is_instance_valid(tilemap) and tilemap.has_method("_resolve_player_node"):
		var h: Node2D = tilemap._resolve_player_node()
		if is_instance_valid(h) and h.get("is_dead") != true:
			return h
	return null

func _hit_in_radius(center: Vector2, r: float, amount: int) -> void:
	var h := _hero()
	if h != null and Hazard.hero_center(h).distance_to(center) <= r:
		FloorBalance.hit(h, amount, armor_piercing)

static func _in_line(p: Vector2, origin: Vector2, dir: Vector2, length: float, width: float) -> bool:
	var rel := p - origin
	var along := rel.dot(dir)
	return along >= -6.0 and along <= length and absf(rel.dot(dir.orthogonal())) <= width * 0.5

func _clamp_room(p: Vector2) -> Vector2:
	if room_rect.size == Vector2i.ZERO or not is_instance_valid(tilemap):
		return p
	var a: Vector2 = tilemap.to_global(Vector2(room_rect.position) * 16.0) + Vector2(ROOM_MARGIN, ROOM_MARGIN + 18.0)
	var b: Vector2 = tilemap.to_global(Vector2(room_rect.end) * 16.0) - Vector2(ROOM_MARGIN, ROOM_MARGIN)
	return p.clamp(a, b)

func _set_targetable(on: bool) -> void:
	untargetable = not on
	if hurtbox != null and hurtbox.get_child_count() > 0:
		(hurtbox.get_child(0) as CollisionShape2D).set_deferred("disabled", not on)

func _spawn(kind: String, pos: Vector2, props: Dictionary) -> Node2D:
	var hz := _spawn_free(kind, pos, props)
	hazards.append(hz)
	return hz

func _spawn_telegraph(kind: String, pos: Vector2, props: Dictionary) -> Node2D:
	var p := props.duplicate()
	p["hold_until_release"] = true
	var hz := _spawn(kind, pos, p)
	_telegraphs.append(hz)
	return hz

func _release_telegraphs() -> void:
	for hz in _telegraphs:
		if is_instance_valid(hz) and not hz.is_queued_for_deletion():
			hz.queue_free()
	_telegraphs.clear()

## Như _spawn nhưng không gắn vào danh sách của boss (hiệu ứng còn lại sau khi boss chết).
func _spawn_free(kind: String, pos: Vector2, props: Dictionary) -> Node2D:
	var hz: Node2D = Hazard.new()
	hz.kind = kind
	hz.tilemap = tilemap
	hz.armor_piercing = armor_piercing
	for k in props:
		hz.set(k, props[k])
	var parent: Node = tilemap if is_instance_valid(tilemap) else get_parent()
	parent.add_child(hz)
	hz.global_position = pos
	return hz

func _burst(col: Color, r: float) -> void:
	_spawn("burst", global_position + BODY_CENTER, {"radius": r, "duration": 0.45, "color": col})

func _prune() -> void:
	hazards = hazards.filter(func(h): return is_instance_valid(h) and not h.is_queued_for_deletion())
	_telegraphs = _telegraphs.filter(func(h): return is_instance_valid(h) and not h.is_queued_for_deletion())
	minions = minions.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion() and m.get("is_dead") != true)

func _flash(col: Color, seconds: float) -> void:
	_flash_color = col
	_flash_left = seconds
	_flash_total = seconds

func _update_flash(delta: float) -> void:
	if is_instance_valid(glow):
		var target_energy := 0.0 if (is_dead or not sprite.visible) else (0.55 if rally_left > 0.0 else (0.25 if enraged else 0.0))
		glow.energy = move_toward(glow.energy, target_energy, delta * 2.0)
	if sprite == null:
		return
	var base := Color(1, 1, 1, sprite.modulate.a)
	if rally_left > 0.0 and not is_dead:
		# hiệu lệnh chiến: ửng đỏ cam nhịp nhàng
		var pulse := 0.5 + 0.5 * sin(rally_left * 9.0)
		base = Color(1.0 + 0.12 * pulse, 1.0 - 0.04 * pulse, 1.0 - 0.14 * pulse, base.a)
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		var k := _flash_left / maxf(_flash_total, 0.001)
		sprite.modulate = base.lerp(Color(_flash_color, base.a), k)
	else:
		sprite.modulate = base

# ------------------------------------------------------------------ animation (bước theo khung vật lý)
func _play(anim: String) -> void:
	anim_name = anim
	anim_time = 0.0
	anim_frame = -1
	_anim_done = false
	sprite.animation = anim
	sprite.stop()
	_set_frame(0)

func _set_frame(f: int) -> void:
	if f == anim_frame:
		return
	anim_frame = f
	sprite.frame = f

func _step_anim(delta: float) -> void:
	if anim_name.is_empty() or sprite == null:
		return
	var info: Array = anim_table()[anim_name]
	var count: int = (info[1] as Array).size()
	anim_time += delta * _anim_speed
	var f := int(anim_time * FPS + 1e-6)
	if bool(info[2]):
		_set_frame(f % count)
	elif f >= count:
		_set_frame(count - 1)
		_anim_done = true
	else:
		_set_frame(f)
