extends CharacterBody2D
## CHIMERA SCORPION - boss cuối tầng, chọn ngẫu nhiên theo seed cùng Necromancer / Orc Rider / Orc Warlord
## (DungeonSpawner.floor_boss_id; tầng chia hết cho 3 vẫn là Skeleton King).
##
## Trước khi có người vào phòng boss chỉ thấy một cái hố tối giữa phòng. Cổng đóng thì bọ cạp trồi lên từ hố
## (vòng băng gây sát thương quanh hố), rồi cứ ~9 giây đổi sang một dạng khác
## (dưới 50% máu: ~6.5 giây, nghỉ giữa các đòn ngắn hơn, đòn mạnh hơn). Giữa các đòn nó bò vòng quanh
## người chơi ở khoảng cách riêng của từng dạng, thỉnh thoảng đổi chiều. Mỗi dạng có 2 đòn:
##   HƯ KHÔNG (tím)  burrow: chui xuống hố, vết đất bám theo người chơi rồi trồi lên ngay dưới chân
##                   orbs:   bắn vòng cầu hư không ra mọi hướng
##   ĐỘC (xanh lá)   spit:   phun 3 cục độc thành vũng độc (đứng trong vũng mất máu theo nhịp)
##                   sting:  chích đuôi thẳng về phía người chơi ở gần
##   ĐẤT (hổ phách)  quake:  3 vòng chấn động nở ra quanh mình (đứng xa để tránh)
##                   rocks:  đá rơi vào các điểm quanh người chơi (bóng đen báo trước)
##   MÁU (đỏ)        smash:  dựng vuốt rồi đập xuống, vùng tròn quanh mình
##                   rush:   lao thẳng một đoạn dài theo đường báo trước
## Đòn nào cũng có vùng / đường đỏ báo trước. Mọi thứ chạy theo khung vật lý (không Timer / Tween)
## và RNG theo seed của run + tầng, nên Combat Replay khớp từng khung.

signal boss_hp_changed(current_hp: int, max_hp: int, phase: int, boss_name: String)

const FloorBalance = preload("res://Scene/Balance/EnemyFloorBalance.gd")
const BalanceData = preload("res://Scene/BalanceConfig.gd")
const Hazard = preload("res://Scene/Enemies/Boss/Scorpion/scorpion_hazard.gd")

const BOSS_NAME := "CHIMERA SCORPION — TERROR OF THE DEEP VAULTS"
const REWARD_KEY := "scorpion"
const SHEET_DIR := "res://Assets/Character/Scorpion/scorpion_"
const FRAME := 120
const COLS := 8
const FPS := 10.0
const SPRITE_OFFSET := Vector2(-1, -20)   # gốc node = giữa thân, sát mặt đất
const BODY_CENTER := Vector2(0, -12)

enum Form { VOID, POISON, EARTH, BLOOD }
const FORM_INFO := {
	Form.VOID: {"name": "VOID", "color": Color(0.74, 0.44, 1.0), "idle": "void_idle"},
	Form.POISON: {"name": "VENOM", "color": Color(0.35, 1.0, 0.42), "idle": "poison_idle"},
	Form.EARTH: {"name": "QUAKE", "color": Color(1.0, 0.62, 0.20), "idle": "earth_idle"},
	Form.BLOOD: {"name": "BLOOD", "color": Color(1.0, 0.18, 0.24), "idle": "blood_idle"},
}
const FORM_TIME := 9.0
const FORM_TIME_ENRAGED := 6.5
const ACTION_GAP := 1.9          # giữa hai đòn: bò quanh người chơi
const ACTION_GAP_ENRAGED := 1.2
const ENRAGE_RATIO := 0.5
## khoảng cách bọ cạp muốn giữ với người chơi ở từng dạng (bò vòng quanh ở khoảng đó)
const PREFERRED_RANGE := {Form.VOID: 104.0, Form.POISON: 84.0, Form.EARTH: 80.0, Form.BLOOD: 56.0}
const TRANSFORM_TIME := 0.8
const ROOM_MARGIN := 20.0
# khung sự kiện (chỉ số trong danh sách khung của từng hoạt ảnh)
const EMERGE_IMPACT := 10
const STING_FRAME := 3
const SPIT_FRAME := 7
const QUAKE_FRAMES: Array[int] = [6, 13, 21]
const SMASH_FRAME := 9
const RUSH_END := 11

# Gắn bởi DungeonSpawner trước add_child
var tilemap: Node2D
var room_rect := Rect2i()
var combat_floor := 2

var max_hp := 60
var hp := 60
var damage := 2
var move_speed := 52.0           # từ Scene/Balance/Bosses/scorpion.tres
var move_speed_enraged := 68.0
var armor_piercing := 0.0
var is_active := false           # RoomManager.lock_room() bật lên
var is_dead := false
var awakened := false
var enraged := false
var untargetable := true         # dưới đất: trước khi trồi lên và khi đang chui
var form: int = Form.VOID
var form_timer := FORM_TIME
var action := ""
var action_time := 0.0
var action_timer := 1.2
var stage := 0
var aim := Vector2.RIGHT
var targets: Array[Vector2] = []
var marker: Node2D
var hazards: Array[Node2D] = []
var rng := RandomNumberGenerator.new()
var _next_form: int = -1
var _rush_hit := false
var _action_enraged := false
var _flash_color := Color.WHITE
var _flash_left := 0.0
var _flash_total := 0.0
var _anim_done := false
var _anim_speed := 1.0
var _orbit_dir := 1.0            # 1 / -1: bò vòng theo / ngược chiều kim đồng hồ quanh người chơi
var _orbit_left := 0.0
var _walk_time := 0.0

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
			"pit": ["emerge", [0, 1, 2, 3, 2, 1], true],
			"emerge": ["emerge", _seq(4, 21), false],
			"burrow": ["emerge", [15, 13, 11, 9, 7, 5, 4, 3, 2, 1, 0], false],
			"void_idle": ["void", _seq(0, 23), true],
			"poison_idle": ["poison_a", _seq(10, 27), true],
			"poison_sting": ["poison_a", _seq(3, 10), false],
			"poison_spit": ["poison_b", _seq(10, 29), false],
			"earth_idle": ["earth", [24, 25, 0, 1, 2, 1, 0, 25], true],
			"earth_quake": ["earth", _seq(0, 25), false],
			"blood_idle": ["blood_a", [0, 1, 2, 3, 4, 3, 2, 1], true],
			"blood_smash": ["blood_a", _seq(4, 29), false],
			"blood_rush": ["blood_b", _seq(6, 25), false],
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
			atlas.region = Rect2((idx % COLS) * FRAME, (idx / COLS) * FRAME, FRAME, FRAME)
			atlas.filter_clip = true
			frames.add_frame(anim, atlas)
	_frames_cache = frames
	return frames

func _ready() -> void:
	var cfg: Dictionary = BalanceData.get_boss_stats(REWARD_KEY)
	max_hp = FloorBalance.health(int(cfg.get("hp", 50)), combat_floor, true)
	hp = max_hp
	damage = int(cfg.get("damage", 2)) + FloorBalance.damage_bonus(combat_floor)
	move_speed = float(cfg.get("speed", move_speed))
	move_speed_enraged = float(cfg.get("speed_enraged", move_speed_enraged))
	armor_piercing = FloorBalance.penetration(combat_floor)
	var seed_str := "SCORPION"
	if get_node_or_null("/root/GameManager") != null:
		seed_str = GameManager.current_seed
	rng.seed = hash("%s_scorpion_%d_%s" % [seed_str, combat_floor, str(room_rect.position)])
	body_shape = CollisionShape2D.new()
	body_shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	body_shape.shape = circle
	add_child(body_shape)
	hurtbox = Area2D.new()
	hurtbox.name = "Hurtbox"
	var hb_shape := CollisionShape2D.new()
	hb_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(58, 56)
	hb_shape.shape = rect
	hb_shape.position = Vector2(0, -18)
	hb_shape.disabled = true
	hurtbox.add_child(hb_shape)
	add_child(hurtbox)
	sprite = AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.sprite_frames = build_sprite_frames()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = SPRITE_OFFSET
	add_child(sprite)
	# ánh sáng theo màu dạng hiện tại: thấy rõ bọ cạp trong hầm tối và biết nó đang ở dạng nào
	if DisplayServer.get_name() != "headless":
		glow = PointLight2D.new()
		glow.name = "FormGlow"
		glow.texture = preload("res://Scene/Map/dungeon_atmosphere.gd").get_radial_light_texture()
		glow.texture_scale = 1.1
		glow.energy = 0.0
		glow.position = BODY_CENTER
		add_child(glow)
	_play("pit")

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
	_prune_hazards()
	action_time += delta
	if action != "transform" and action != "emerge":
		form_timer -= delta        # đổi dạng theo thời gian thật của trận, kể cả lúc đang ra đòn
	match action:
		"emerge":
			_step_emerge()
		"transform":
			_step_transform()
		"spit":
			_step_spit()
		"sting":
			_step_sting()
		"quake":
			_step_quake()
		"rocks":
			_step_rocks()
		"smash":
			_step_smash()
		"rush":
			_step_rush()
		"burrow":
			_step_burrow(delta)
		"orbs":
			_step_orbs()
		_:
			_step_idle(delta)

func _awaken() -> void:
	awakened = true
	_start("emerge")
	_play("emerge")
	# thanh máu boss và banner "BOSS CHIEFTAIN EMERGES" do phòng boss bật khi đóng cổng (như Necromancer / Orc Rider)
	_emit_hp()

# ------------------------------------------------------------------ idle / choosing
func _step_idle(delta: float) -> void:
	action_timer -= delta
	var h := _hero()
	if h != null:
		velocity = _roam_velocity(Hazard.hero_center(h), delta)
		move_and_slide()
		if get_slide_collision_count() > 0:
			_orbit_dir = -_orbit_dir       # đụng tường / người chơi thì bò ngược lại
	else:
		velocity = Vector2.ZERO
	_walk_bob(delta)
	if form_timer <= 0.0:
		_start("transform")
		return
	if action_timer <= 0.0 and h != null:
		_choose_attack(Hazard.hero_center(h).distance_to(global_position))

## Bò vòng quanh người chơi ở khoảng cách của dạng hiện tại, thỉnh thoảng đổi chiều (theo RNG của trận),
## và tránh dồn vào góc phòng.
func _roam_velocity(hero_pos: Vector2, delta: float) -> Vector2:
	_orbit_left -= delta
	if _orbit_left <= 0.0:
		_orbit_left = rng.randf_range(1.1, 2.3)
		if rng.randf() < 0.55:
			_orbit_dir = -_orbit_dir
	var center := global_position + BODY_CENTER
	var to := hero_pos - center
	var dist := to.length()
	var radial := to / dist if dist > 0.01 else Vector2.DOWN
	var want: float = PREFERRED_RANGE[form]
	var approach := clampf((dist - want) / 36.0, -1.0, 1.0)
	var dir := radial * approach + radial.orthogonal() * _orbit_dir * 0.9
	var inside := _clamp_room(global_position)
	if room_rect.size != Vector2i.ZERO and is_instance_valid(tilemap):
		var a: Vector2 = tilemap.to_global(Vector2(room_rect.position) * 16.0) + Vector2(ROOM_MARGIN + 24.0, ROOM_MARGIN + 24.0)
		var b: Vector2 = tilemap.to_global(Vector2(room_rect.end) * 16.0) - Vector2(ROOM_MARGIN + 24.0, ROOM_MARGIN + 24.0)
		inside = global_position.clamp(a, b)
	if inside.distance_to(global_position) > 0.5:
		dir += (inside - global_position).normalized() * 1.2
	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir * (move_speed_enraged if enraged else move_speed)

## Nhún nhẹ theo bước chân khi đang bò (hoạt ảnh đứng của bọ cạp vốn đã cử động chân).
func _walk_bob(delta: float) -> void:
	if velocity.length() > 4.0:
		_walk_time += delta
		sprite.position = SPRITE_OFFSET + Vector2(0, -roundf(absf(sin(_walk_time * 9.0)) * 1.5))
	else:
		_walk_time = 0.0
		sprite.position = SPRITE_OFFSET

func _choose_attack(dist: float) -> void:
	var roll := rng.randf()
	match form:
		Form.POISON:
			_start("sting" if dist < 80.0 and roll < 0.6 else "spit")
		Form.EARTH:
			_start("quake" if dist < 115.0 and roll < 0.65 else "rocks")
		Form.BLOOD:
			_start("smash" if dist < 85.0 else "rush")
		_:
			_start("burrow" if roll < 0.55 else "orbs")

func _start(name_: String) -> void:
	action = name_
	action_time = 0.0
	stage = 0
	velocity = Vector2.ZERO
	sprite.position = SPRITE_OFFSET
	targets.clear()
	_action_enraged = enraged

func _end_action() -> void:
	action = ""
	stage = 0
	velocity = Vector2.ZERO
	sprite.flip_h = false
	_anim_speed = 1.0
	action_timer = (ACTION_GAP_ENRAGED if enraged else ACTION_GAP) + rng.randf_range(0.0, 0.6)
	_play(FORM_INFO[form].idle)

# ------------------------------------------------------------------ emerge / transform
func _step_emerge() -> void:
	if stage == 0 and anim_frame >= EMERGE_IMPACT:
		stage = 1
		_set_targetable(true)
		_burst(Color(0.45, 0.85, 1.0), 40.0)
		_hit_in_radius(global_position + BODY_CENTER, 36.0, damage)
	if _anim_done:
		form = Form.VOID
		form_timer = FORM_TIME_ENRAGED if enraged else FORM_TIME
		_emit_hp()
		_end_action()
		action_timer = 1.0

func _step_transform() -> void:
	if stage == 0:
		stage = 1
		var options: Array[int] = []
		for f in [Form.VOID, Form.POISON, Form.EARTH, Form.BLOOD]:
			if f != form:
				options.append(f)
		_next_form = options[rng.randi() % options.size()]
		_flash(Color(2.0, 2.0, 2.0), TRANSFORM_TIME * 0.6)
	if stage == 1 and action_time >= TRANSFORM_TIME * 0.4:
		stage = 2
		form = _next_form
		_play(FORM_INFO[form].idle)
		_burst(FORM_INFO[form].color, 50.0)
		_emit_hp()
	if action_time >= TRANSFORM_TIME:
		form_timer = FORM_TIME_ENRAGED if enraged else FORM_TIME
		_end_action()
		action_timer = 0.8

# ------------------------------------------------------------------ VENOM
func _step_spit() -> void:
	var col: Color = FORM_INFO[Form.POISON].color
	if stage == 0:
		stage = 1
		_play("poison_spit")
		var h := _hero()
		var c: Vector2 = Hazard.hero_center(h) if h != null else global_position + Vector2(0, 60)
		var dir := (c - global_position).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.DOWN
		var side := dir.orthogonal()
		var count := 4 if _action_enraged else 3
		for i in range(count):
			var off := (float(i) - (count - 1) * 0.5) * 28.0
			var p := _clamp_room(c + side * off + dir * rng.randf_range(-10.0, 10.0))
			targets.append(p)
			_spawn("telegraph_circle", p, {"radius": 18.0, "duration": 0.7 + 0.45, "color": col})
	if stage == 1 and anim_frame >= SPIT_FRAME:
		stage = 2
		var mouth := global_position + Vector2(0, -26)
		for p in targets:
			_spawn("glob", mouth, {"from_pos": mouth, "to_pos": p, "duration": 0.45, "color": col,
				"damage": 1, "puddle_radius": 18.0, "puddle_time": 6.0 if _action_enraged else 4.5, "tick": 0.8})
	if _anim_done:
		_end_action()

func _step_sting() -> void:
	var windup := 0.45
	if stage == 0:
		stage = 1
		var h := _hero()
		aim = ((Hazard.hero_center(h) if h != null else global_position + Vector2.DOWN) - (global_position + BODY_CENTER)).normalized()
		if aim == Vector2.ZERO:
			aim = Vector2.DOWN
		_spawn("telegraph_line", global_position + BODY_CENTER, {"direction": aim, "length": 78.0, "width": 18.0,
			"duration": windup + STING_FRAME / FPS, "color": FORM_INFO[Form.POISON].color})
	if stage == 1 and action_time >= windup:
		stage = 2
		_play("poison_sting")
	if stage == 2 and anim_frame >= STING_FRAME:
		stage = 3
		var h := _hero()
		if h != null and _in_line(Hazard.hero_center(h), global_position + BODY_CENTER, aim, 78.0, 18.0 + 8.0):
			FloorBalance.hit(h, damage + 1, armor_piercing)
	if stage == 3 and _anim_done:
		_end_action()

# ------------------------------------------------------------------ QUAKE
func _ring_radius() -> float:
	return 130.0 if (_action_enraged if action == "quake" else enraged) else 110.0

func _step_quake() -> void:
	var col: Color = FORM_INFO[Form.EARTH].color
	if stage == 0:
		stage = 1
		_play("earth_quake")
		_spawn("telegraph_circle", global_position, {"radius": _ring_radius(), "duration": QUAKE_FRAMES[0] / FPS, "color": col})
	# stage 1..3: vòng thứ stage
	if stage >= 1 and stage <= QUAKE_FRAMES.size() and anim_frame >= QUAKE_FRAMES[stage - 1]:
		# 3 vòng liên tiếp: mỗi vòng nhẹ hơn đòn đánh thường một chút
		_spawn("ring", global_position, {"radius": _ring_radius(), "duration": 0.5, "color": col, "damage": maxi(1, damage - 1), "band": 9.0})
		stage += 1
	if _anim_done:
		_end_action()

func _step_rocks() -> void:
	var col: Color = FORM_INFO[Form.EARTH].color
	if stage == 0:
		stage = 1
		_play("earth_quake")
		var count := 7 if _action_enraged else 5
		var h := _hero()
		var c: Vector2 = Hazard.hero_center(h) if h != null else global_position + Vector2(0, 60)
		targets.append(_clamp_room(c))
		for i in range(count - 1):
			var ang := rng.randf_range(0.0, TAU)
			targets.append(_clamp_room(c + Vector2(cos(ang), sin(ang)) * rng.randf_range(24.0, 60.0)))
	var total := targets.size()
	var spawn_index := int(action_time / 0.18)
	while stage >= 1 and stage - 1 < total and stage - 1 <= spawn_index:
		_spawn("rock", targets[stage - 1], {"radius": 15.0, "duration": 0.95, "color": col, "damage": damage})
		stage += 1
	if stage - 1 >= total and action_time >= total * 0.18 + 0.7:
		_end_action()

# ------------------------------------------------------------------ BLOOD
func _step_smash() -> void:
	var col: Color = FORM_INFO[Form.BLOOD].color
	var r := 58.0 if _action_enraged else 54.0
	if stage == 0:
		stage = 1
		_play("blood_smash")
		_spawn("telegraph_circle", global_position, {"radius": r, "duration": SMASH_FRAME / FPS, "color": col})
	if stage == 1 and anim_frame >= SMASH_FRAME:
		stage = 2
		_burst(col, r + 6.0)
		_hit_in_radius(global_position, r + 4.0, damage + 1)
	if _anim_done:
		_end_action()

func _step_rush() -> void:
	var col: Color = FORM_INFO[Form.BLOOD].color
	var windup := 0.6
	var speed := 290.0 if _action_enraged else 240.0
	if stage == 0:
		stage = 1
		_rush_hit = false
		var h := _hero()
		aim = ((Hazard.hero_center(h) if h != null else global_position + Vector2.RIGHT) - global_position).normalized()
		if aim == Vector2.ZERO:
			aim = Vector2.RIGHT
		_spawn("telegraph_line", global_position + BODY_CENTER, {"direction": aim, "length": speed * (RUSH_END + 1) / FPS,
			"width": 34.0, "duration": windup, "color": col})
	if stage == 1 and action_time >= windup:
		stage = 2
		_play("blood_rush")
		sprite.flip_h = aim.x < 0.0      # vệt bóng đỏ nằm phía sau hướng lao
	if stage == 2:
		if anim_frame <= RUSH_END:
			velocity = aim * speed
			move_and_slide()
			var h := _hero()
			if not _rush_hit and h != null and Hazard.hero_center(h).distance_to(global_position + BODY_CENTER) <= 30.0:
				_rush_hit = true
				FloorBalance.hit(h, damage + 1, armor_piercing)
			if get_slide_collision_count() > 0 and not _rush_hit_only_player():
				stage = 3
				velocity = Vector2.ZERO
		else:
			stage = 3
			velocity = Vector2.ZERO
	if stage == 3 and _anim_done:
		_end_action()

func _rush_hit_only_player() -> bool:
	for i in range(get_slide_collision_count()):
		var c := get_slide_collision(i).get_collider()
		if c == null or not (c is Node) or not (c as Node).is_in_group("player"):
			return false
	return true

# ------------------------------------------------------------------ VOID
func _step_burrow(delta: float) -> void:
	var col: Color = FORM_INFO[Form.VOID].color
	var travel := 1.3
	var lock := 0.45
	match stage:
		0:
			stage = 1
			_set_targetable(false)
			_anim_speed = 1.6
			_play("burrow")
		1:
			if _anim_done:
				stage = 2
				sprite.visible = false
				marker = _spawn("telegraph_circle", global_position, {"radius": 30.0, "duration": travel + lock, "color": col})
				action_time = 0.0
		2:
			var h := _hero()
			if is_instance_valid(marker) and h != null and action_time < travel:
				var to: Vector2 = Hazard.hero_center(h) - marker.global_position
				var step := (180.0 if _action_enraged else 140.0) * delta
				marker.global_position = _clamp_room(marker.global_position + (to.limit_length(step)))
			if action_time >= travel + lock:
				stage = 3
				if is_instance_valid(marker):
					global_position = marker.global_position - BODY_CENTER
				sprite.visible = true
				_anim_speed = 2.0
				_play("emerge")
		3:
			if anim_frame >= EMERGE_IMPACT:
				stage = 4
				_set_targetable(true)
				_burst(col, 44.0)
				_hit_in_radius(global_position + BODY_CENTER, 34.0, damage + 1)
		4:
			if _anim_done:
				_end_action()

func _step_orbs() -> void:
	var col: Color = FORM_INFO[Form.VOID].color
	var count := 12 if _action_enraged else 8
	var waves := 2 if _action_enraged else 1
	if stage == 0:
		stage = 1
		aim = Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU))
		_flash(Color(1.6, 1.2, 2.0), 0.4)
	while stage - 1 < waves and action_time >= 0.4 + (stage - 1) * 0.8:
		var offset := (TAU / count) * 0.5 * float(stage - 1)
		for i in range(count):
			var d := aim.rotated(TAU * i / count + offset)
			_spawn("orb", global_position + BODY_CENTER + d * 18.0, {"velocity": d * 70.0, "radius": 5.0, "duration": 3.2,
				"color": col, "damage": 1})
		stage += 1
	if stage - 1 >= waves and action_time >= 0.4 + waves * 0.8:
		_end_action()

# ------------------------------------------------------------------ damage / death
func take_damage(amount: int) -> void:
	if not is_active or is_dead or untargetable or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	if get_tree():
		get_tree().call_group("game_ui", "spawn_damage_number", global_position + Vector2(0, -44), amount, Color(1.0, 0.5, 0.2))
	if hp <= 0:
		_die()
		return
	if not enraged and hp <= max_hp * ENRAGE_RATIO:
		enraged = true
		form_timer = minf(form_timer, 1.0)
		if get_tree():
			get_tree().call_group("game_ui", "show_banner", "THE SCORPION GROWS FRENZIED!", Color(1.0, 0.35, 0.3))
	_flash(Color(1.5, 0.5, 0.5), 0.1)
	_emit_hp()

func _die() -> void:
	is_dead = true
	_set_targetable(false)
	body_shape.set_deferred("disabled", true)
	boss_hp_changed.emit(0, max_hp, 2 if enraged else 1, _bar_name())
	for hz in hazards:
		if is_instance_valid(hz) and hz.kind != "puddle":
			hz.queue_free()
	hazards.clear()
	if get_node_or_null("/root/GameManager") != null:
		GameManager.register_enemy_kill(self, REWARD_KEY)
	_drop_loot()
	sprite.visible = true
	sprite.flip_h = false
	_anim_speed = 1.0
	_play("burrow")
	action = "dying"
	action_time = 0.0

func _step_dying(delta: float) -> void:
	action_time += delta
	sprite.modulate.a = clampf(1.0 - (action_time - 0.6) / 0.6, 0.0, 1.0)
	if action_time >= 1.2:
		queue_free()

func _drop_loot() -> void:
	var floor_lvl := combat_floor
	var seed_val := hash("SCORPION_loot_%d" % floor_lvl)
	if get_node_or_null("/root/GameManager") != null:
		seed_val = (GameManager.current_seed + "_scorpion_loot_" + str(floor_lvl)).hash()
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
func _bar_name() -> String:
	return "CHIMERA SCORPION — %s FORM" % String(FORM_INFO[form].name)

func _emit_hp() -> void:
	boss_hp_changed.emit(hp, max_hp, 2 if enraged else 1, _bar_name())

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
	var a: Vector2 = tilemap.to_global(Vector2(room_rect.position) * 16.0) + Vector2(ROOM_MARGIN, ROOM_MARGIN)
	var b: Vector2 = tilemap.to_global(Vector2(room_rect.end) * 16.0) - Vector2(ROOM_MARGIN, ROOM_MARGIN)
	return p.clamp(a, b)

func _set_targetable(on: bool) -> void:
	untargetable = not on
	if hurtbox != null and hurtbox.get_child_count() > 0:
		(hurtbox.get_child(0) as CollisionShape2D).set_deferred("disabled", not on)

func _spawn(kind: String, pos: Vector2, props: Dictionary) -> Node2D:
	var hz: Node2D = Hazard.new()
	hz.kind = kind
	hz.tilemap = tilemap
	hz.armor_piercing = armor_piercing
	for k in props:
		hz.set(k, props[k])
	var parent: Node = tilemap if is_instance_valid(tilemap) else get_parent()
	parent.add_child(hz)
	hz.global_position = pos
	hazards.append(hz)
	return hz

func _burst(col: Color, r: float) -> void:
	_spawn("burst", global_position + BODY_CENTER, {"radius": r, "duration": 0.45, "color": col})

func _prune_hazards() -> void:
	hazards = hazards.filter(func(h): return is_instance_valid(h) and not h.is_queued_for_deletion())

func _flash(col: Color, seconds: float) -> void:
	_flash_color = col
	_flash_left = seconds
	_flash_total = seconds

func _update_flash(delta: float) -> void:
	if is_instance_valid(glow):
		var target_energy := 0.0 if (not awakened or is_dead or not sprite.visible) else (1.0 if enraged else 0.75)
		glow.energy = move_toward(glow.energy, target_energy, delta * 2.0)
		glow.color = glow.color.lerp(FORM_INFO[form].color, minf(1.0, delta * 4.0))
	if sprite == null:
		return
	var base := Color(1, 1, 1, sprite.modulate.a)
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
	var f := int(anim_time * FPS)
	if bool(info[2]):
		_set_frame(f % count)
	elif f >= count:
		_set_frame(count - 1)
		_anim_done = true
	else:
		_set_frame(f)
