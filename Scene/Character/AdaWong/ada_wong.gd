extends "res://Scene/Character/Player 1_Pyrois/player.gd"
## Ada Wong (RE4 Crimson Dress) - Crimson Espionage Agent (hero #9).
##   Left Click   Blacktail Silenced Pistol: crisp high-velocity rounds along the aim (CD: 0.40s).
##   Right Click  180-degree Fan Kick: spinning crimson crescent sweep dealing 2x damage,
##                knockback (24px), and 0.5s daze to all enemies in a 180-degree front arc (CD: 5.0s).
##   Q            Crimson Neck-Clamp Takedown: acrobatic hurricanrana vault onto a target
##                in range (110px + LOS). Executes regular enemies at <=35% HP (otherwise 3x basic dmg);
##                deals 20% max HP (max 30 dmg) to Bosses. Cooldown: 22s (max 30% CDR). Does not consume CD if no target.
## Every timer runs in physics time and every input goes through the replay stream.

const Sprites = preload("res://Scene/Character/AdaWong/AdaSprites.gd")
const Util = preload("res://Scene/Character/AdaWong/ada_util.gd")
const Bullet = preload("res://Scene/Character/AdaWong/ada_bullet.gd")

const FEET_Y := 3.0
const TORSO_Y := -14.0
const TAKEDOWN_CDR_CAP := 0.30
const TAKEDOWN_LEAP_TIME := 0.18

var fan_kick_cooldown: float = 5.0
var fan_kick_radius: float = 52.0
var fan_kick_mult: int = 2
var fan_kick_daze: float = 0.5
var fan_kick_knockback: float = 24.0
var takedown_range: float = 110.0
var takedown_boss_hp_ratio: float = 0.2
var takedown_boss_max_damage: int = 30
var takedown_execute_threshold: float = 0.35
var takedown_non_execute_mult: int = 3
var bullet_speed: float = 380.0
var bullet_range: float = 240.0
var pistol_cooldown: float = 0.4

var facing: float = 1.0
var q_cd: float = 0.0
var rmb_cd: float = 0.0
var shot_cd: float = 0.0
var move: String = ""                 # "", shoot, fan_kick, takedown_leap, takedown_snap
var move_t: float = 0.0
var shots_fired: int = 0
var fan_kicks_used: int = 0
var takedowns_completed: int = 0
var _fired: bool = false
var _untouchable: bool = false
var _kick_dir: Vector2 = Vector2.RIGHT
var _shot_dir: Vector2 = Vector2.RIGHT
var _shot_aim: Vector2 = Vector2.RIGHT
var _takedown_target: Node2D = null
var _takedown_start_pos: Vector2 = Vector2.ZERO
var _takedown_end_pos: Vector2 = Vector2.ZERO
var _ui_sent: Array = [-1.0, -1.0]

func _ready() -> void:
	hero_balance_id = "ada_wong"
	var cfg: Dictionary = BalanceData.get_hero_stats("ada_wong")
	fan_kick_cooldown = float(cfg.get("fan_kick_cooldown", fan_kick_cooldown))
	fan_kick_radius = float(cfg.get("fan_kick_radius", fan_kick_radius))
	fan_kick_mult = int(cfg.get("fan_kick_mult", fan_kick_mult))
	fan_kick_daze = float(cfg.get("fan_kick_daze", fan_kick_daze))
	fan_kick_knockback = float(cfg.get("fan_kick_knockback", fan_kick_knockback))
	takedown_range = float(cfg.get("takedown_range", takedown_range))
	takedown_boss_hp_ratio = float(cfg.get("takedown_boss_hp_ratio", takedown_boss_hp_ratio))
	takedown_boss_max_damage = int(cfg.get("takedown_boss_max_damage", takedown_boss_max_damage))
	takedown_execute_threshold = float(cfg.get("takedown_execute_threshold", takedown_execute_threshold))
	takedown_non_execute_mult = int(cfg.get("takedown_non_execute_mult", takedown_non_execute_mult))
	bullet_speed = float(cfg.get("bullet_speed", bullet_speed))
	bullet_range = float(cfg.get("bullet_range", bullet_range))
	pistol_cooldown = float(cfg.get("attack_cooldown", pistol_cooldown))
	super._ready()
	rmb_cd_max = fan_kick_cooldown
	animated_sprite.sprite_frames = Sprites.character_frames()
	animated_sprite.centered = false
	animated_sprite.scale = Vector2.ONE * Sprites.SCALE
	animated_sprite.position = Vector2(0, FEET_Y)
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	animated_sprite.play("idle")
	_set_facing(1.0)

# ------------------------------------------------------------------ helpers
func _set_facing(f: float) -> void:
	if f == 0.0:
		return
	facing = signf(f)
	animated_sprite.flip_h = facing < 0.0
	animated_sprite.offset = Sprites.offset(facing < 0.0)
	sword_hitbox.scale.x = facing

func _face_aim() -> void:
	if absf(current_aim_offset.x) > 0.5:
		_set_facing(current_aim_offset.x)

func frame_point(p: Vector2) -> Vector2:
	return global_position + Vector2(0, FEET_Y) + Sprites.from_pivot(p, facing)

func _world() -> Node:
	return get_parent()

func _rate() -> float:
	return get_attack_speed_scale()

func _play(anim: String) -> void:
	if animated_sprite.animation != anim or not animated_sprite.is_playing():
		animated_sprite.play(anim)

func get_effective_q_cooldown() -> float:
	var cdr := PerkManager.get_cooldown_reduction() if gameplay_perks() != null else 0.0
	var capped_cdr := minf(cdr, TAKEDOWN_CDR_CAP)
	return skill_cooldown * (1.0 - capped_cdr)

func _sfx(key: String, pitch: float = -1.0) -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		if pitch > 0.0:
			am.play_sfx(key, pitch, pitch)
		else:
			am.play_sfx(key)

# ------------------------------------------------------------------ main loop
func _process(_delta: float) -> void:
	if q_cd != _ui_sent[0] or rmb_cd != _ui_sent[1]:
		_ui_sent = [q_cd, rmb_cd]
		q_cd_remaining = q_cd
		rmb_cd_remaining = rmb_cd
		skill_cooldown_changed.emit(q_cd, get_effective_q_cooldown(), rmb_cd, rmb_cd_max)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if is_hurt:
		_hurt_timer -= delta
		if _hurt_timer <= 0.0:
			is_hurt = false
	q_cd = maxf(0.0, q_cd - delta)
	rmb_cd = maxf(0.0, rmb_cd - delta)
	shot_cd = maxf(0.0, shot_cd - delta)
	can_use_skill = q_cd <= 0.0

	var gm = gameplay_manager()
	var replaying: bool = gm != null and gm.is_replaying
	var f: Dictionary = {}
	if replaying:
		if replay_frame_idx < gm.replay_frames.size():
			f = gm.replay_frames[replay_frame_idx]
			replay_frame_idx += 1
		else:
			gm.is_replaying = false
			if get_tree():
				gameplay_feedback(&"show_banner", ["COMBAT REPLAY CONCLUDED", Color(0.4, 1.0, 0.6)])
	else:
		var dir_in := input_direction()
		var aim := get_aim_world_position() - global_position
		f = {"dx": snappedf(dir_in.x, 0.01), "dy": snappedf(dir_in.y, 0.01),
			"ax": snappedf(aim.x, 0.5), "ay": snappedf(aim.y, 0.5),
			"atk": input_pressed(&"attack"), "rmb": input_pressed(&"skill_2") or pending_rmb_skill,
			"q": pending_q_skill, "slot": pending_hotbar_slot}
		pending_q_skill = false
		pending_rmb_skill = false
		pending_hotbar_slot = -1
		if gm != null:
			gm.record_frame_input(f)

	var direction := Vector2(float(f.get("dx", 0.0)), float(f.get("dy", 0.0)))
	current_aim_offset = Vector2(float(f.get("ax", 32.0)), float(f.get("ay", 0.0)))
	var atk := bool(f.get("atk", false))
	var rmb := bool(f.get("rmb", false))
	var q_pressed := bool(f.get("q", false))
	if int(f.get("slot", -1)) >= 0:
		inventory.use_or_equip_item(int(f.get("slot", -1)), self)

	if move != "":
		_step_move(delta, direction)
		return

	_face_aim()
	if q_pressed and q_cd <= 0.0:
		if _try_start_takedown():
			return
	elif rmb and rmb_cd <= 0.0:
		_start_fan_kick()
		return
	elif atk and shot_cd <= 0.0:
		_start_shoot()
		return

	var run_speed := minf(get_effective_speed(), max_speed_cap)
	velocity = direction * run_speed
	move_and_slide()
	if not is_hurt:
		_play("run" if direction != Vector2.ZERO else "idle")

func _begin(m: String, anim: String) -> void:
	training_action(&"basic" if m == "shoot" else &"skill" if m == "takedown_leap" else &"other")
	move = m
	move_t = 0.0
	_fired = false
	is_casting_skill = true
	animated_sprite.speed_scale = _rate() if m == "shoot" else 1.0
	animated_sprite.play(anim)

func _end_move() -> void:
	move = ""
	move_t = 0.0
	_fired = false
	is_casting_skill = false
	_untouchable = false
	_takedown_target = null
	velocity = Vector2.ZERO
	animated_sprite.speed_scale = 1.0
	if not is_dead:
		_play("idle")

func _step_move(delta: float, direction: Vector2) -> void:
	move_t += delta
	match move:
		"shoot":
			_step_shoot(direction)
		"fan_kick":
			_step_fan_kick(direction)
		"takedown_leap":
			_step_takedown_leap()
		"takedown_snap":
			_step_takedown_snap()

# ------------------------------------------------------------------ Left Click: Blacktail Pistol
func _start_shoot() -> void:
	_face_aim()
	_shot_aim = current_aim_offset
	_shot_dir = current_aim_offset.normalized() if current_aim_offset.length_squared() > 0.01 else Vector2(facing, 0.0)
	shot_cd = pistol_cooldown / maxf(_rate(), 0.2)
	_begin("shoot", "shoot")

func _step_shoot(direction: Vector2) -> void:
	velocity = direction * minf(get_effective_speed(), max_speed_cap) * 0.45
	move_and_slide()
	if not _fired and move_t >= Sprites.at_frame("shoot", Sprites.SHOOT_FIRE_FRAME) / maxf(_rate(), 0.2):
		_fired = true
		_fire_bullet()
	if move_t >= Sprites.duration("shoot") / maxf(_rate(), 0.2):
		_end_move()

func _fire_bullet() -> void:
	var world := _world()
	if world == null:
		return
	var spawn_pos := frame_point(Sprites.BULLET_SPAWN)
	if Util.is_wall(world, spawn_pos):
		var muzzle_y := (Sprites.BULLET_SPAWN.y - Sprites.PIVOT.y) * Sprites.SCALE + FEET_Y
		spawn_pos = global_position + Vector2(0, muzzle_y)
	# Converge bullet trajectory from the exact gun muzzle toward the player's aim point
	# so shots always originate at the pistol barrel AND hit the aimed target in all directions.
	var dir := _shot_dir
	if _shot_aim.length_squared() > 16.0:
		var to_aim := (global_position + _shot_aim) - spawn_pos
		if to_aim.length_squared() > 16.0 and to_aim.dot(_shot_dir) > 0.0:
			dir = to_aim.normalized()
	var b: Node2D = Bullet.new()
	b.dir = dir
	b.speed = bullet_speed
	b.max_range = bullet_range
	b.damage = get_total_damage()
	b.global_position = spawn_pos
	b.set_meta("training_owner", weakref(self))
	if has_meta("training_fact"):
		b.set_meta("training_fact", get_meta("training_fact"))
	world.add_child(b)
	shots_fired += 1
	_sfx("ada_shot")

# ------------------------------------------------------------------ Right Click: 180-degree Fan Kick
func _start_fan_kick() -> void:
	_face_aim()
	_kick_dir = current_aim_offset.normalized() if current_aim_offset.length_squared() > 0.01 else Vector2(facing, 0.0)
	rmb_cd = fan_kick_cooldown
	fan_kicks_used += 1
	_untouchable = true
	_begin("fan_kick", "fan_kick")
	_sfx("ada_fan_kick")

func _step_fan_kick(direction: Vector2) -> void:
	velocity = direction * minf(get_effective_speed(), max_speed_cap) * 0.25
	move_and_slide()
	if not _fired and move_t >= Sprites.at_frame("fan_kick", Sprites.FAN_KICK_HIT_FRAME):
		_fired = true
		_execute_fan_kick_hit()
	if move_t >= Sprites.duration("fan_kick") * 0.65:
		_untouchable = false
	if move_t >= Sprites.duration("fan_kick"):
		_end_move()

func _execute_fan_kick_hit() -> void:
	var world := _world()
	var origin := global_position + Vector2(0, TORSO_Y)
	var base_dmg := get_total_damage() * fan_kick_mult
	for t in Util.enemies(world):
		var pt := Util.hit_point(t)
		if not Util.in_180_arc(origin, _kick_dir, pt, fan_kick_radius):
			continue
		if not Util.sees(world, origin, pt):
			continue
		var dmg := apply_on_hit_effects(t, base_dmg)
		if t.has_method("receive_training_contact"):
			t.receive_training_contact(self, dmg)
		else:
			t.take_damage(dmg)
		Bullet.spawn_hit(world, pt)
		# Knockback away from Ada (clamped safely against walls)
		if t.get("is_immovable") != true and t.get("is_dead") != true:
			var push_dir := (pt - origin).normalized() if (pt - origin).length_squared() > 0.01 else _kick_dir
			_safe_knockback(world, t, push_dir, fan_kick_knockback)
			Util.stun(t, fan_kick_daze)

func _safe_knockback(world: Node, target: Node2D, push_dir: Vector2, dist: float) -> void:
	var steps := 4
	var step_vec := push_dir * (dist / float(steps))
	for _i in range(steps):
		var next_pos := target.global_position + step_vec
		if Util.is_wall(world, next_pos):
			break
		target.global_position = next_pos

# ------------------------------------------------------------------ Key Q: Crimson Neck-Clamp Takedown
func _try_start_takedown() -> bool:
	var world := _world()
	var origin := global_position + Vector2(0, TORSO_Y)
	var aim_dir := current_aim_offset.normalized() if current_aim_offset.length_squared() > 0.01 else Vector2(facing, 0.0)
	var target := Util.find_takedown_target(world, origin, aim_dir, takedown_range)
	if target == null:
		gameplay_feedback(&"show_banner", ["NO TARGET IN RANGE", Color(0.95, 0.35, 0.42)])
		return false
	_takedown_target = target
	_takedown_start_pos = global_position
	var to_target := target.global_position - global_position
	if absf(to_target.x) > 0.5:
		_set_facing(to_target.x)
	var approach_dir := to_target.normalized() if to_target.length_squared() > 0.01 else Vector2(facing, 0.0)
	var desired_pos := target.global_position - approach_dir * 10.0
	_takedown_end_pos = _takedown_start_pos if Util.is_wall(world, desired_pos) else desired_pos
	q_cd = get_effective_q_cooldown()
	can_use_skill = false
	_untouchable = true
	Util.stun(target, TAKEDOWN_LEAP_TIME + Sprites.duration("takedown_snap"))
	_begin("takedown_leap", "takedown_leap")
	_sfx("ada_takedown_leap")
	return true

func _step_takedown_leap() -> void:
	if is_instance_valid(_takedown_target) and _takedown_target.get("is_dead") != true:
		var world := _world()
		var to_t := _takedown_target.global_position - _takedown_start_pos
		var approach := to_t.normalized() if to_t.length_squared() > 0.01 else Vector2(facing, 0.0)
		var cand := _takedown_target.global_position - approach * 10.0
		if not Util.is_wall(world, cand):
			_takedown_end_pos = cand
	var frac := clampf(move_t / TAKEDOWN_LEAP_TIME, 0.0, 1.0)
	var next_pos := _takedown_start_pos.lerp(_takedown_end_pos, frac)
	if not Util.is_wall(_world(), next_pos):
		global_position = next_pos
	if move_t >= TAKEDOWN_LEAP_TIME:
		move = "takedown_snap"
		move_t = 0.0
		_fired = false
		animated_sprite.play("takedown_snap")

func _step_takedown_snap() -> void:
	velocity = Vector2.ZERO
	if not _fired and move_t >= Sprites.at_frame("takedown_snap", Sprites.TAKEDOWN_SNAP_HIT_FRAME):
		_fired = true
		_execute_takedown_impact()
	if move_t >= Sprites.duration("takedown_snap"):
		_end_move()

func _execute_takedown_impact() -> void:
	if not is_instance_valid(_takedown_target) or _takedown_target.is_queued_for_deletion():
		return
	if _takedown_target.get("is_dead") == true:
		return
	var world := _world()
	var is_boss_target := Util.is_boss(_takedown_target)
	var executed := (not is_boss_target) and Util.is_takedown_execute(_takedown_target, takedown_execute_threshold)
	var dmg := Util.compute_takedown_damage(
		_takedown_target, takedown_boss_hp_ratio, get_total_damage(),
		takedown_boss_max_damage, takedown_execute_threshold, takedown_non_execute_mult
	)
	if _takedown_target.has_method("receive_training_contact"):
		_takedown_target.receive_training_contact(self, dmg)
	else:
		_takedown_target.take_damage(dmg)
	takedowns_completed += 1
	var fx_pos := Util.hit_point(_takedown_target)
	Bullet.spawn_hit(world, fx_pos)
	if is_boss_target:
		_sfx("ada_takedown_boss")
		gameplay_feedback(&"show_banner", ["CRIMSON TAKEDOWN: -%d BOSS HP!" % dmg, Color(0.98, 0.24, 0.36)])
	elif executed:
		_sfx("ada_takedown_snap")
		gameplay_feedback(&"show_banner", ["INSTANT EXECUTE!", Color(0.98, 0.24, 0.36)])
	else:
		_sfx("ada_takedown_snap")
		gameplay_feedback(&"show_banner", ["CRIMSON TAKEDOWN!", Color(0.98, 0.24, 0.36)])

# ------------------------------------------------------------------ damage
func take_damage(amount: int, armor_piercing: float = 0.0) -> void:
	if _untouchable or is_dead:
		return
	super.take_damage(amount, armor_piercing)
	if is_dead:
		move = ""
		is_casting_skill = false
		_untouchable = false
		_takedown_target = null
