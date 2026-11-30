extends BaseEnemy

const BITE_HIT_START_FRAME: int = 3
const BITE_HIT_END_FRAME: int = 4

@export var retreat_range: float = 65.0
@export var attack_cooldown: float = 1.75
@export var magic_spell_scene: PackedScene = preload("res://Scene/Projectiles/magic_spell.tscn")

var can_attack: bool = true
var strafe_timer: float = 0.0
var strafe_sign: float = 1.0
var _attack_generation: int = 0

@onready var bite_hitbox = $BiteHitbox
@onready var bite_collision = $BiteHitbox/CollisionShape2D

var _cached_retreat_dir: Vector2 = Vector2.ZERO
var _cached_strafe_dir: Vector2 = Vector2.ZERO

func _init() -> void:
	loot_table = [
		preload("res://Scene/Items/Common/health_potion.tres"),
		preload("res://Scene/Items/Rare/big_health_potion.tres"),
		preload("res://Scene/Items/Rare/iron_armor.tres")
	]
	drop_chance = 0.05

func _ready() -> void:
	enemy_balance_id = "vampire"
	super._ready()
	var cfg: Dictionary = BalanceData.get_enemy_stats("vampire")
	retreat_range = float(cfg.get("retreat_range", retreat_range))
	attack_cooldown = float(cfg.get("attack_cooldown", attack_cooldown))
	bite_collision.disabled = true
	bite_hitbox.position = Vector2(0, -8)
	bite_hitbox.scale = Vector2.ONE
	if animated_sprite != null and not animated_sprite.frame_changed.is_connected(_on_animated_sprite_2d_frame_changed):
		animated_sprite.frame_changed.connect(_on_animated_sprite_2d_frame_changed)

func _physics_process(delta: float) -> void:
	if not is_active:
		_set_attack_hitbox_active(bite_collision, false, true)
		return
	if player == null or not is_instance_valid(player):
		_find_player()
		if player == null:
			return
	if is_dead or (animated_sprite != null and animated_sprite.animation == "hurt"):
		_set_attack_hitbox_active(bite_collision, false, true)
		return

	strafe_timer += delta
	if strafe_timer >= 1.2:
		strafe_timer = 0.0
		strafe_sign = -strafe_sign

	var distance: float = global_position.distance_to(player.global_position)
	var direction: Vector2 = global_position.direction_to(player.global_position)

	if direction.x < 0:
		animated_sprite.flip_h = true
	elif direction.x > 0:
		animated_sprite.flip_h = false

	if is_attacking:
		return

	var tmap = get_parent()
	_ai_tick_timer -= delta
	if _ai_tick_timer <= 0.0 or not _has_observed_los:
		_ai_tick_timer = _ai_tick_interval
		_has_observed_los = true
		_cached_has_los = (tmap == null or not tmap.has_method("has_line_of_sight") or tmap.has_line_of_sight(global_position, player.global_position))
		if not _cached_has_los or distance > attack_range:
			_cached_steer_dir = tmap.get_smart_steer_direction(global_position, direction) if (tmap != null and tmap.has_method("get_smart_steer_direction")) else direction
		elif distance < retreat_range:
			_cached_retreat_dir = tmap.get_smart_steer_direction(global_position, -direction) if (tmap != null and tmap.has_method("get_smart_steer_direction")) else -direction
		else:
			var lateral: Vector2 = direction.orthogonal() * strafe_sign
			_cached_strafe_dir = tmap.get_smart_steer_direction(global_position, lateral) if (tmap != null and tmap.has_method("get_smart_steer_direction")) else lateral

	# Nếu bị tường đá che khuất -> Lượn vòng qua vật cản tìm góc bắn
	if not _cached_has_los:
		var move_dir: Vector2 = _cached_steer_dir if _cached_steer_dir != Vector2.ZERO else direction
		velocity = move_dir * speed
		animated_sprite.play("walk")
		move_and_slide()
		return

	if distance > attack_range:
		# Bay áp sát về phía tầm bắn
		var move_dir: Vector2 = _cached_steer_dir if _cached_steer_dir != Vector2.ZERO else direction
		velocity = move_dir * speed
		animated_sprite.play("walk")
		move_and_slide()
	elif distance < retreat_range:
		# Người chơi áp sát quá gần -> Dơi vỗ cánh lùi lại giữ cự ly bắn chưởng
		var retreat_dir: Vector2 = _cached_retreat_dir if _cached_retreat_dir != Vector2.ZERO else -direction
		velocity = retreat_dir * (speed * 0.9)
		animated_sprite.play("walk")
		move_and_slide()
	else:
		# Trong tầm bắn lý tưởng
		if can_attack:
			velocity = Vector2.ZERO
			attack()
		else:
			# Bay lượn đảo cánh (Strafe) né đòn trong thời gian hồi phép
			var strafe_dir: Vector2 = _cached_strafe_dir if _cached_strafe_dir != Vector2.ZERO else (direction.orthogonal() * strafe_sign)
			velocity = strafe_dir * (speed * 0.75)
			animated_sprite.play("walk")
			move_and_slide()
			if get_slide_collision_count() > 0:
				strafe_sign = -strafe_sign

func attack() -> void:
	_attack_generation += 1
	var my_gen := _attack_generation
	can_attack = false
	bite_collision.disabled = true
	if player != null and is_instance_valid(player):
		var dir = global_position.direction_to(player.global_position)
		if dir != Vector2.ZERO:
			bite_hitbox.rotation = dir.angle()
	_start_melee_attack_animation(&"attack")

	# Nhịp vỗ cánh phát động ma pháp (bắn chưởng pháp sư)
	await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(self) or not is_inside_tree() or is_dead or my_gen != _attack_generation:
		return

	if is_attacking and player != null and is_instance_valid(player):
		var tmap = get_parent()
		if tmap == null or not tmap.has_method("has_line_of_sight") or tmap.has_line_of_sight(global_position, player.global_position):
			shoot_magic_spell()

	await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(self) or not is_inside_tree() or is_dead or my_gen != _attack_generation:
		return

	if is_attacking:
		is_attacking = false
		bite_collision.disabled = true
		animated_sprite.play("idle")

	await get_tree().create_timer(maxf(0.1, attack_cooldown - 0.70)).timeout
	if not is_instance_valid(self) or not is_inside_tree() or is_dead or my_gen != _attack_generation:
		return
	can_attack = true

func shoot_magic_spell() -> void:
	if magic_spell_scene == null or get_parent() == null or not is_instance_valid(player):
		return
	var spell = magic_spell_scene.instantiate()
	var shoot_dir: Vector2 = global_position.direction_to(player.global_position).normalized()
	if shoot_dir == Vector2.ZERO:
		shoot_dir = Vector2.RIGHT
	var spawn_pos: Vector2 = global_position + (shoot_dir * 8.0)
	if get_parent() is Node2D:
		spell.position = (get_parent() as Node2D).to_local(spawn_pos)
	spell.direction = shoot_dir
	spell.rotation = shoot_dir.angle()
	spell.damage = damage
	spell.armor_piercing = armor_piercing
	get_parent().add_child(spell)
	spell.global_position = spawn_pos

func _on_hurt() -> void:
	_attack_generation += 1
	var cur_gen := _attack_generation
	bite_collision.set_deferred("disabled", true)
	await get_tree().create_timer(maxf(0.2, attack_cooldown * 0.5)).timeout
	if is_instance_valid(self) and is_inside_tree() and not is_dead and cur_gen == _attack_generation:
		can_attack = true

func _die() -> void:
	_attack_generation += 1
	super._die()
	bite_collision.set_deferred("disabled", true)

func _exit_tree() -> void:
	_attack_generation += 1

func _sync_attack_hitbox() -> void:
	var in_attack_anim := animated_sprite != null and animated_sprite.animation == &"attack"
	var should_enable := _is_animation_in_hit_window(&"attack", BITE_HIT_START_FRAME, BITE_HIT_END_FRAME)
	_set_attack_hitbox_active(bite_collision, should_enable, not in_attack_anim)

func _on_animated_sprite_2d_frame_changed() -> void:
	_sync_attack_hitbox()

func _on_animated_sprite_2d_animation_finished() -> void:
	if animated_sprite == null:
		return
	if animated_sprite.animation == "death":
		drop_loot()
		queue_free()
	elif animated_sprite.animation == "hurt":
		if not is_dead:
			animated_sprite.play("idle")
	elif animated_sprite.animation == "attack":
		is_attacking = false
		bite_collision.disabled = true
		animated_sprite.play("idle")

func _on_bite_hitbox_area_entered(area: Area2D) -> void:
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
