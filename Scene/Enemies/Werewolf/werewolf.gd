extends BaseEnemy

const CLAW_HIT_START_FRAME: int = 5
const CLAW_HIT_END_FRAME: int = 6

@export var pounce_damage: int = 3
@export var pounce_speed: float = 175.0
@export var pounce_distance: float = 95.0
@export var pounce_windup_time: float = 0.65
@export var pounce_min_range: float = 50.0
@export var pounce_max_range: float = 135.0
@export var pounce_cooldown: float = 3.5

var is_preparing_pounce: bool = false
var is_pouncing: bool = false

var pounce_timer: float = 0.0
var pounce_direction: Vector2 = Vector2.ZERO
var pounce_traveled: float = 0.0
var show_pounce_warning: bool = false
var windup_flash_tween: Tween = null
var _windup_generation: int = 0

@onready var claw_hitbox: Area2D = $ClawHitbox
@onready var claw_collision: CollisionShape2D = $ClawHitbox/CollisionShape2D
@onready var pounce_hitbox: Area2D = $PounceHitbox
@onready var pounce_collision: CollisionShape2D = $PounceHitbox/CollisionShape2D

func _init() -> void:
	loot_table = [
		preload("res://Scene/Items/Common/health_potion.tres"),
		preload("res://Scene/Items/Rare/big_health_potion.tres"),
		preload("res://Scene/Items/Common/iron_sword.tres")
	]
	drop_chance = 0.05

func _ready() -> void:
	enemy_balance_id = "werewolf"
	super._ready()
	var cfg: Dictionary = BalanceData.get_enemy_stats("werewolf")
	pounce_damage = int(cfg.get("pounce_damage", pounce_damage)) + FloorBalance.damage_bonus(combat_floor)
	pounce_speed = float(cfg.get("pounce_speed", pounce_speed))
	pounce_distance = float(cfg.get("pounce_distance", pounce_distance))
	pounce_windup_time = float(cfg.get("pounce_windup_time", pounce_windup_time))
	pounce_min_range = float(cfg.get("pounce_min_range", pounce_min_range))
	pounce_max_range = float(cfg.get("pounce_max_range", pounce_max_range))
	pounce_cooldown = float(cfg.get("pounce_cooldown", pounce_cooldown))

	claw_collision.disabled = true
	pounce_collision.disabled = true
	claw_hitbox.position = Vector2(0, -8)
	pounce_hitbox.position = Vector2(0, -8)
	if animated_sprite != null and not animated_sprite.frame_changed.is_connected(_on_animated_sprite_2d_frame_changed):
		animated_sprite.frame_changed.connect(_on_animated_sprite_2d_frame_changed)

func _draw() -> void:
	if show_pounce_warning:
		var origin: Vector2 = Vector2(0, -8)
		var norm_dir: Vector2 = pounce_direction.normalized() if pounce_direction != Vector2.ZERO else Vector2.RIGHT
		var end_pt: Vector2 = origin + norm_dir * pounce_distance

		# 1. Dải màu đỏ mờ biểu thị toàn bộ vệt lao đến
		draw_line(origin, end_pt, Color(1.0, 0.15, 0.15, 0.30), 22.0)
		# 2. Vạch chỉ hướng trung tâm sắc nét
		draw_line(origin, end_pt, Color(1.0, 0.3, 0.3, 0.85), 2.5)
		# 3. Điểm đánh dấu đích đến của cú vồ (tầm dừng lại)
		draw_circle(end_pt, 6.0, Color(1.0, 0.2, 0.2, 0.75))
		draw_arc(end_pt, 8.5, 0.0, TAU, 16, Color(1.0, 0.85, 0.3, 0.95), 1.5)

func _physics_process(delta: float) -> void:
	if not is_active:
		_set_attack_hitbox_active(claw_collision, false, true)
		return

	if is_dead or (animated_sprite != null and animated_sprite.animation == "hurt"):
		_set_attack_hitbox_active(claw_collision, false, true)
		return

	# Đang trong pha tụ lực/khựng lại cảnh báo -> đứng yên
	if is_preparing_pounce:
		velocity = Vector2.ZERO
		return

	# Đang trong cú vồ: di chuyển theo một khoảng cách nhất định với vận tốc vừa phải
	if is_pouncing:
		var remain_dist: float = pounce_distance - pounce_traveled
		if remain_dist <= 0.0 or is_on_wall():
			_end_pounce_motion()
		else:
			var current_spd: float = pounce_speed
			if pounce_traveled > pounce_distance * 0.7:
				current_spd = pounce_speed * 0.65

			var step_dist: float = current_spd * delta
			if step_dist >= remain_dist:
				velocity = pounce_direction * (remain_dist / maxf(delta, 0.0001))
				move_and_slide()
				_end_pounce_motion()
			else:
				pounce_traveled += step_dist
				velocity = pounce_direction * current_spd
				move_and_slide()
		return

	if pounce_timer > 0.0:
		pounce_timer -= delta

	if player == null or not is_instance_valid(player):
		_find_player()
		if player == null:
			return

	if is_attacking:
		return

	var distance: float = global_position.distance_to(player.global_position)
	var direction: Vector2 = global_position.direction_to(player.global_position)

	# Định hướng sprite
	if direction.x < 0:
		animated_sprite.flip_h = true
	elif direction.x > 0:
		animated_sprite.flip_h = false

	# Xoay hitboxes theo hướng người chơi
	if direction != Vector2.ZERO:
		claw_hitbox.rotation = direction.angle()
		pounce_hitbox.rotation = direction.angle()

	var tmap = get_parent()
	_ai_tick_timer -= delta
	if _ai_tick_timer <= 0.0 or not _has_observed_los:
		_ai_tick_timer = _ai_tick_interval
		_has_observed_los = true
		_cached_has_los = (tmap == null or not tmap.has_method("has_line_of_sight") or tmap.has_line_of_sight(global_position, player.global_position))
		if distance > attack_range or not _cached_has_los:
			_cached_steer_dir = tmap.get_smart_steer_direction(global_position, direction) if (tmap != null and tmap.has_method("get_smart_steer_direction")) else direction
		else:
			_cached_steer_dir = direction

	# 1. Cự ly gần -> Đòn cào thường (Claw Slash - Attack01)
	if distance <= attack_range and _cached_has_los:
		attack_claw(direction)
	# 2. Cự ly trung bình + có LOS + hết cooldown -> Khựng lại tụ lực chuẩn bị vồ (Pounce - Attack02)
	elif distance >= pounce_min_range and distance <= pounce_max_range and pounce_timer <= 0.0 and _cached_has_los:
		start_pounce_windup(direction)
	# 3. Di chuyển truy đuổi bình thường
	else:
		var move_dir: Vector2 = _cached_steer_dir if _cached_steer_dir != Vector2.ZERO else direction
		velocity = move_dir * speed
		move_and_slide()
		animated_sprite.play("walk")

func attack_claw(dir: Vector2) -> void:
	claw_collision.disabled = true
	is_pouncing = false
	if dir != Vector2.ZERO:
		claw_hitbox.rotation = dir.angle()
	_start_melee_attack_animation(&"attack_1")

func _sync_claw_hitbox() -> void:
	var in_claw_anim := animated_sprite != null and animated_sprite.animation == &"attack_1"
	var should_enable := _is_animation_in_hit_window(&"attack_1", CLAW_HIT_START_FRAME, CLAW_HIT_END_FRAME)
	_set_attack_hitbox_active(claw_collision, should_enable, not in_claw_anim)

func _on_animated_sprite_2d_frame_changed() -> void:
	_sync_claw_hitbox()

func _end_pounce_motion() -> void:
	is_pouncing = false
	pounce_traveled = pounce_distance
	velocity = Vector2.ZERO
	if pounce_collision != null:
		pounce_collision.set_deferred("disabled", true)

func start_pounce_windup(dir: Vector2) -> void:
	_windup_generation += 1
	var my_gen := _windup_generation
	is_attacking = true
	is_preparing_pounce = true
	is_pouncing = false
	velocity = Vector2.ZERO
	pounce_direction = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	pounce_timer = pounce_cooldown

	animated_sprite.play("idle")
	show_pounce_warning = true
	queue_redraw()

	_start_flash_windup_effect()

	await get_tree().create_timer(pounce_windup_time).timeout
	if not is_instance_valid(self) or not is_inside_tree() or is_dead or my_gen != _windup_generation:
		return

	if not is_preparing_pounce:
		return

	is_preparing_pounce = false
	show_pounce_warning = false
	queue_redraw()

	_stop_flash_effect()
	launch_pounce()

func _start_flash_windup_effect() -> void:
	_stop_flash_effect()
	windup_flash_tween = create_tween()
	windup_flash_tween.set_loops()
	windup_flash_tween.tween_property(animated_sprite, "modulate", Color(1.8, 0.4, 0.4), 0.12)
	windup_flash_tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.12)

func _stop_flash_effect() -> void:
	if windup_flash_tween != null and windup_flash_tween.is_valid():
		windup_flash_tween.kill()
		windup_flash_tween = null
	if animated_sprite != null:
		animated_sprite.modulate = Color.WHITE

func launch_pounce() -> void:
	is_pouncing = true
	pounce_traveled = 0.0
	velocity = pounce_direction * pounce_speed

	if pounce_direction != Vector2.ZERO:
		pounce_hitbox.rotation = pounce_direction.angle()

	animated_sprite.play("attack_2")
	pounce_collision.disabled = false

func take_damage(damage_amount: int) -> void:
	if not is_active or is_dead:
		return

	hp -= damage_amount
	_spawn_damage_popup(damage_amount, Color(1.0, 0.4, 0.4))

	if is_preparing_pounce:
		_windup_generation += 1
		is_preparing_pounce = false
		show_pounce_warning = false
		_stop_flash_effect()
		queue_redraw()

	if hp > 0:
		is_attacking = false
		is_pouncing = false
		claw_collision.set_deferred("disabled", true)
		pounce_collision.set_deferred("disabled", true)
		animated_sprite.play("hurt")
	else:
		_die()

func _die() -> void:
	_windup_generation += 1
	is_preparing_pounce = false
	show_pounce_warning = false
	_stop_flash_effect()
	queue_redraw()
	super._die()
	is_attacking = false
	is_pouncing = false
	claw_collision.set_deferred("disabled", true)
	pounce_collision.set_deferred("disabled", true)

func _on_animated_sprite_2d_animation_finished() -> void:
	if animated_sprite == null:
		return
	if animated_sprite.animation == "death":
		drop_loot()
		queue_free()
	elif animated_sprite.animation == "hurt":
		if not is_dead:
			animated_sprite.play("idle")
	elif animated_sprite.animation == "attack_1":
		is_attacking = false
		claw_collision.disabled = true
		animated_sprite.play("idle")
	elif animated_sprite.animation == "attack_2":
		is_attacking = false
		is_pouncing = false
		pounce_collision.disabled = true
		animated_sprite.play("idle")

func _on_claw_hitbox_area_entered(area: Area2D) -> void:
	if is_dead or not is_active or not is_attacking:
		return
	if animated_sprite != null and animated_sprite.animation == &"hurt":
		return
	if area.name == "PlayerHurtbox":
		var target = area.get_parent()
		if target == null or not is_instance_valid(target):
			return
		var tmap = get_parent()
		if tmap != null and tmap.has_method("has_line_of_sight") and not tmap.has_line_of_sight(global_position, target.global_position):
			return
		if target.has_method("take_damage"):
			FloorBalance.hit(target, damage, armor_piercing)

func _on_pounce_hitbox_area_entered(area: Area2D) -> void:
	if is_dead or not is_active or not is_attacking:
		return
	if area.name == "PlayerHurtbox":
		var target = area.get_parent()
		if target == null or not is_instance_valid(target):
			return
		var tmap = get_parent()
		if tmap != null and tmap.has_method("has_line_of_sight") and not tmap.has_line_of_sight(global_position, target.global_position):
			return
		if target.has_method("take_damage"):
			FloorBalance.hit(target, pounce_damage, armor_piercing)
