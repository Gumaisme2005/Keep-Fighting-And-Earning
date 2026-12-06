extends Node2D
## Automated verification suite for Ada Wong (Hero #9, index 8):
##   - BalanceConfig & GameManager registration, RE4 assets & synthesized SFX
##   - Left Click: Blacktail Silenced Pistol firing, hit & wall stop
##   - Right Click: 180-degree Fan Kick (front-arc 2x damage, back-arc miss, knockback, daze, I-frame)
##   - Key Q: Crimson Neck-Clamp Takedown (no-target CD refund, mob INSTANT EXECUTE, Boss -50% max HP, LOS guard)

const ADA_SCENE = preload("res://Scene/Character/AdaWong/ada_wong.tscn")
const Sprites = preload("res://Scene/Character/AdaWong/AdaSprites.gd")
const Util = preload("res://Scene/Character/AdaWong/ada_util.gd")

class MockEnemy extends CharacterBody2D:
	var hp: int = 10
	var max_hp: int = 10
	var is_dead: bool = false
	var is_active: bool = true
	var is_boss: bool = false
	var damage_taken: int = 0
	var hits_received: int = 0

	func _init(start_hp: int = 10, boss_flag: bool = false) -> void:
		hp = start_hp
		max_hp = start_hp
		is_boss = boss_flag
		if boss_flag:
			add_to_group("boss")
		var hb := Area2D.new()
		hb.name = "Hurtbox"
		hb.position = Vector2(0, -10)
		var cs := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 8.0
		cs.shape = shape
		hb.add_child(cs)
		add_child(hb)

	func take_damage(amount: int, _pierce: bool = false) -> void:
		if is_dead:
			return
		damage_taken += amount
		hits_received += 1
		hp = maxi(0, hp - amount)
		if hp <= 0:
			is_dead = true

class MockWorld extends Node2D:
	var wall_rect: Rect2 = Rect2()
	var los_blocked: bool = false

	func is_global_pos_wall_or_door(p: Vector2) -> bool:
		return wall_rect.size != Vector2.ZERO and wall_rect.has_point(p)

	func has_line_of_sight(_a: Vector2, _b: Vector2) -> bool:
		return not los_blocked

var passed := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
		print("  [PASS] ", msg)
	else:
		failed += 1
		printerr("  [FAIL] ", msg)

func _step_physics(n: int = 1) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _make_world() -> Dictionary:
	var w := MockWorld.new()
	add_child(w)
	var ada = ADA_SCENE.instantiate()
	w.add_child(ada)
	ada.global_position = Vector2(100, 100)
	ada.is_invincible = false
	return {"world": w, "ada": ada}

func _run() -> void:
	print("==========================================================")
	print("[ADA WONG TESTS] RE4 Crimson Agent Verification")
	print("==========================================================")

	# 1. Roster, BalanceConfig, Assets & Audio registration
	var cfg := BalanceConfig.get_hero_stats("ada_wong")
	_check(int(cfg.get("index", -1)) == 8 and String(cfg.get("name", "")) == "Ada Wong",
		"AW-01: BalanceConfig registers Ada Wong at index 8")
	_check(int(cfg.get("hp", 0)) == 4 and int(cfg.get("armor", 0)) == 2 and is_equal_approx(float(cfg.get("speed", 0.0)), 168.0),
		"AW-02: Base stats match ada_wong.tres (HP=4, Armor=2, Speed=168)")
	_check(GameManager.CHARACTER_SCENES.size() >= 9 and GameManager.CHARACTER_SCENES[8] == ADA_SCENE,
		"AW-03: GameManager.CHARACTER_SCENES[8] points to ada_wong.tscn")
	var portrait := Sprites.texture("ada_portrait.png")
	var frames := Sprites.character_frames()
	_check(portrait != null and frames.has_animation("fan_kick") and frames.has_animation("takedown_snap"),
		"AW-04: RE4 crimson sprite sheet, portrait, fan_kick and takedown_snap animations loaded")
	var am = get_node_or_null("/root/AudioManager")
	var sfx_ok := am != null
	if am != null:
		for k in ["ada_shot", "ada_fan_kick", "ada_takedown_leap", "ada_takedown_snap", "ada_takedown_boss"]:
			sfx_ok = sfx_ok and am.HERO_SFX_PATHS.has(k) and FileAccess.file_exists(String(am.HERO_SFX_PATHS[k][0]))
	_check(sfx_ok, "AW-05: All 5 synthesized Ada Wong WAV SFX exist and are registered in AudioManager")

	# 2. Pure utility checks (180-degree arc + boss/mob takedown damage)
	_check(Util.in_180_arc(Vector2.ZERO, Vector2.RIGHT, Vector2(30, 0), 52.0)
		and Util.in_180_arc(Vector2.ZERO, Vector2.RIGHT, Vector2(10, 40), 52.0)
		and not Util.in_180_arc(Vector2.ZERO, Vector2.RIGHT, Vector2(-30, 0), 52.0),
		"AW-06: 180-degree arc hits front semicircle and rejects enemies behind")
	var mob_probe := MockEnemy.new(12, false)
	var boss_probe := MockEnemy.new(40, true)
	_check(Util.compute_takedown_damage(mob_probe) >= 9999 and Util.compute_takedown_damage(boss_probe, 0.5) == 20,
		"AW-07: Takedown damage computes instant execute on mob and exact 50% max HP (20/40) on boss")
	mob_probe.free()
	boss_probe.free()

	# 3. Left Click: Blacktail Silenced Pistol
	var ctx := _make_world()
	var w: MockWorld = ctx.world
	var ada = ctx.ada
	var target := MockEnemy.new(6, false)
	w.add_child(target)
	target.global_position = ada.global_position + Vector2(60, 0)
	ada.current_aim_offset = Vector2(60, 0)
	ada._start_shoot()
	await _step_physics(25)
	_check(ada.shots_fired == 1 and target.hits_received == 1 and target.hp < 6,
		"AW-08: LMB Blacktail Pistol fires bullet and damages enemy ahead")
	w.queue_free()
	await _step_physics(2)

	# 4. Left Click: Bullet stops at walls
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	w.wall_rect = Rect2(120, 70, 20, 60)
	var behind_wall := MockEnemy.new(6, false)
	w.add_child(behind_wall)
	behind_wall.global_position = ada.global_position + Vector2(65, 0)
	ada.current_aim_offset = Vector2(65, 0)
	ada._start_shoot()
	await _step_physics(25)
	_check(ada.shots_fired == 1 and behind_wall.hits_received == 0,
		"AW-09: LMB pistol bullet stops on wall and does not hit enemy behind wall")
	w.queue_free()
	await _step_physics(2)

	# 5. Right Click: 180-degree Fan Kick (hits front, misses back, knockback, daze, I-frame)
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var front_e := MockEnemy.new(10, false)
	var side_e := MockEnemy.new(10, false)
	var back_e := MockEnemy.new(10, false)
	w.add_child(front_e)
	w.add_child(side_e)
	w.add_child(back_e)
	front_e.global_position = ada.global_position + Vector2(32, -14)
	side_e.global_position = ada.global_position + Vector2(12, 22)
	back_e.global_position = ada.global_position + Vector2(-32, -14)
	var front_start := front_e.global_position
	ada.current_aim_offset = Vector2(32, 0)
	ada._start_fan_kick()
	# I-frame during spin kick
	var hp_before: int = ada.hp + ada.current_armor
	ada.take_damage(2)
	_check(ada.hp + ada.current_armor == hp_before,
		"AW-10: RMB 180-degree Fan Kick grants I-frames during spin")
	await _step_physics(28)
	_check(front_e.damage_taken == ada.get_total_damage() * 2 and side_e.damage_taken == ada.get_total_damage() * 2
		and back_e.damage_taken == 0,
		"AW-11: RMB 180-degree Fan Kick deals 2x damage to front 180-degree arc and 0 to rear")
	_check(front_e.global_position.distance_to(front_start) > 10.0 and front_e.get_node_or_null("AdaStun") != null,
		"AW-12: RMB 180-degree Fan Kick knocks enemies back and applies daze stun")
	w.queue_free()
	await _step_physics(2)

	# 6. Key Q: No target in range does NOT consume cooldown
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var started_empty: bool = ada._try_start_takedown()
	_check(not started_empty and ada.q_cd == 0.0,
		"AW-13: Q Takedown does not consume cooldown when no valid target is in range")
	w.queue_free()
	await _step_physics(2)

	# 7. Key Q: Regular enemy -> INSTANT EXECUTE
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var mob := MockEnemy.new(50, false)
	w.add_child(mob)
	mob.global_position = ada.global_position + Vector2(75, 0)
	ada.current_aim_offset = Vector2(75, 0)
	var started_mob: bool = ada._try_start_takedown()
	_check(started_mob and ada.q_cd > 0.0 and ada._untouchable,
		"AW-14: Q Takedown locks onto regular mob in range with full I-frames")
	await _step_physics(45)
	_check(mob.is_dead and mob.hp == 0 and ada.takedowns_completed == 1,
		"AW-15: Q Hurricanrana Neck-Clamp Takedown INSTANTLY EXECUTES regular enemy (50 -> 0 HP)")
	w.queue_free()
	await _step_physics(2)

	# 8. Key Q: Boss -> EXACTLY 50% MAX HP
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var boss := MockEnemy.new(60, true)
	w.add_child(boss)
	boss.global_position = ada.global_position + Vector2(80, 0)
	ada.current_aim_offset = Vector2(80, 0)
	var started_boss: bool = ada._try_start_takedown()
	await _step_physics(45)
	_check(started_boss and not boss.is_dead and boss.damage_taken == 30 and boss.hp == 30,
		"AW-16: Q Takedown deals exact 50% max HP damage to Boss (60 -> 30 HP)")
	w.queue_free()
	await _step_physics(2)

	# 9. Key Q: Blocked by LOS -> rejected cleanly
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	w.los_blocked = true
	var hidden_mob := MockEnemy.new(10, false)
	w.add_child(hidden_mob)
	hidden_mob.global_position = ada.global_position + Vector2(50, 0)
	ada.current_aim_offset = Vector2(50, 0)
	_check(not ada._try_start_takedown() and ada.q_cd == 0.0,
		"AW-17: Q Takedown respects Line of Sight and does not vault through walls")
	w.queue_free()
	await _step_physics(2)

	print("==========================================================")
	print("ADA WONG RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("==========================================================")
	get_tree().quit(1 if failed > 0 else 0)
