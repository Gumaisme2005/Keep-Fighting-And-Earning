extends Node2D
## Automated verification suite for Ada Wong (Hero #9, index 8):
##   - BalanceConfig & GameManager registration, RE4 assets & synthesized SFX
##   - Issue #112: Blacktail Silenced Pistol muzzle origin (L/R/U/D) & wall stop
##   - Issue #113: Guild Hall statue scale & anchor consistency (no overframe)
##   - Issue #114: Rebalanced pistol CD (0.40s), Fan Kick (CD 5.0s, daze 0.5s, KB 24),
##                 Takedown (<=35% execute / >35% 3x basic on mobs; 20% max HP capped at 30 on bosses)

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
	_check(int(cfg.get("hp", 0)) == 4 and int(cfg.get("armor", 0)) == 2 and is_equal_approx(float(cfg.get("speed", 0.0)), 168.0)
		and is_equal_approx(float(cfg.get("attack_cooldown", 0.0)), 0.4)
		and is_equal_approx(float(cfg.get("fan_kick_cooldown", 0.0)), 5.0)
		and is_equal_approx(float(cfg.get("fan_kick_daze", 0.0)), 0.5)
		and is_equal_approx(float(cfg.get("fan_kick_knockback", 0.0)), 24.0)
		and is_equal_approx(float(cfg.get("takedown_boss_hp_ratio", 0.0)), 0.2)
		and int(cfg.get("takedown_boss_max_damage", 0)) == 30
		and is_equal_approx(float(cfg.get("takedown_execute_threshold", 0.0)), 0.35)
		and int(cfg.get("takedown_non_execute_mult", 0)) == 3,
		"AW-02: Rebalanced stats match ada_wong.tres (Issue #114)")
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
	var mob_low := MockEnemy.new(100, false)
	mob_low.hp = 35
	var mob_high := MockEnemy.new(100, false)
	mob_high.hp = 36
	var boss_small := MockEnemy.new(60, true)
	var boss_huge := MockEnemy.new(300, true)
	_check(Util.compute_takedown_damage(mob_low, 0.2, 2, 30, 0.35, 3) >= 9999
		and Util.compute_takedown_damage(mob_high, 0.2, 2, 30, 0.35, 3) == 6
		and Util.compute_takedown_damage(boss_small, 0.2, 2, 30, 0.35, 3) == 12
		and Util.compute_takedown_damage(boss_huge, 0.2, 2, 30, 0.35, 3) == 30,
		"AW-07: Takedown damage computes <=35% execute, >35% 3x basic (6), 20% boss (12/60) capped at 30 (30/300)")
	mob_low.free()
	mob_high.free()
	boss_small.free()
	boss_huge.free()

	# 3. Left Click: Blacktail Silenced Pistol (muzzle origin + 4 directions — Issue #112)
	var ctx := _make_world()
	var w: MockWorld = ctx.world
	var ada = ctx.ada
	ada._set_facing(1.0)
	var muzzle_r: Vector2 = ada.frame_point(Sprites.BULLET_SPAWN) - ada.global_position
	ada._set_facing(-1.0)
	var muzzle_l: Vector2 = ada.frame_point(Sprites.BULLET_SPAWN) - ada.global_position
	_check(muzzle_r.y <= -9.0 and muzzle_r.y >= -18.0 and muzzle_r.x > 15.0
		and is_equal_approx(muzzle_l.y, muzzle_r.y) and is_equal_approx(muzzle_l.x, -muzzle_r.x),
		"AW-08a: Bullet muzzle spawns at gun height (y=%.1f) and mirrors cleanly L/R (Issue #112)" % muzzle_r.y)
	var all_dirs_hit := true
	for aim_vec in [Vector2(60, 0), Vector2(-60, 0), Vector2(0, -60), Vector2(0, 60)]:
		var dir_target := MockEnemy.new(6, false)
		w.add_child(dir_target)
		dir_target.global_position = ada.global_position + aim_vec
		ada.current_aim_offset = aim_vec
		ada.shot_cd = 0.0
		ada.move = ""
		ada._start_shoot()
		await _step_physics(28)
		all_dirs_hit = all_dirs_hit and dir_target.hits_received == 1 and dir_target.hp < 6
		dir_target.queue_free()
		await _step_physics(2)
	_check(all_dirs_hit and ada.shots_fired == 4,
		"AW-08: LMB Blacktail Pistol fires from gun muzzle and hits targets in all 4 directions (R/L/U/D)")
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

	# 7. Key Q: Healthy regular enemy (>35% HP) -> 3x basic damage (NOT instant execute)
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var healthy_mob := MockEnemy.new(50, false)
	w.add_child(healthy_mob)
	healthy_mob.global_position = ada.global_position + Vector2(75, 0)
	ada.current_aim_offset = Vector2(75, 0)
	var started_healthy: bool = ada._try_start_takedown()
	_check(started_healthy and ada.q_cd > 0.0 and ada._untouchable,
		"AW-14: Q Takedown locks onto regular mob in range with full I-frames")
	await _step_physics(45)
	var expected_3x: int = ada.get_total_damage() * 3
	_check(not healthy_mob.is_dead and healthy_mob.damage_taken == expected_3x and healthy_mob.hp == 50 - expected_3x,
		"AW-15a: Q Takedown deals 3x basic damage (%d) to healthy mob (>35%% HP) without executing" % expected_3x)
	w.queue_free()
	await _step_physics(2)

	# 7b. Key Q: Low-HP regular enemy (<=35% HP) -> INSTANT EXECUTE
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var low_mob := MockEnemy.new(50, false)
	low_mob.hp = 17 # 34% HP <= 35%
	w.add_child(low_mob)
	low_mob.global_position = ada.global_position + Vector2(75, 0)
	ada.current_aim_offset = Vector2(75, 0)
	var started_low: bool = ada._try_start_takedown()
	await _step_physics(45)
	_check(started_low and low_mob.is_dead and low_mob.hp == 0 and ada.takedowns_completed == 1,
		"AW-15: Q Takedown INSTANTLY EXECUTES regular enemy at <=35% HP (17/50 -> 0 HP)")
	w.queue_free()
	await _step_physics(2)

	# 8. Key Q: Boss -> 20% MAX HP, CAPPED AT 30 DAMAGE
	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var boss := MockEnemy.new(60, true)
	w.add_child(boss)
	boss.global_position = ada.global_position + Vector2(80, 0)
	ada.current_aim_offset = Vector2(80, 0)
	var started_boss: bool = ada._try_start_takedown()
	await _step_physics(45)
	_check(started_boss and not boss.is_dead and boss.damage_taken == 12 and boss.hp == 48,
		"AW-16: Q Takedown deals 20% max HP damage to Boss (60 -> 48 HP, -12)")
	w.queue_free()
	await _step_physics(2)

	ctx = _make_world()
	w = ctx.world
	ada = ctx.ada
	var mega_boss := MockEnemy.new(250, true)
	w.add_child(mega_boss)
	mega_boss.global_position = ada.global_position + Vector2(80, 0)
	ada.current_aim_offset = Vector2(80, 0)
	var started_mega: bool = ada._try_start_takedown()
	await _step_physics(45)
	_check(started_mega and not mega_boss.is_dead and mega_boss.damage_taken == 30 and mega_boss.hp == 220,
		"AW-16b: Q Takedown caps Boss damage at 30 max (250 -> 220 HP, -30 instead of -50)")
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

	# 10. Guild Hall statue scale & anchor consistency (Issue #113)
	var hall_scene := preload("res://Scene/Map/GuildHall/guild_hall.tscn")
	var hall = hall_scene.instantiate()
	add_child(hall)
	await _step_physics(2)
	var statue: AnimatedSprite2D = hall.get_node_or_null("Props/HeroAdaWong") as AnimatedSprite2D
	var lt_statue: AnimatedSprite2D = hall.get_node_or_null("Props/HeroLuongTho") as AnimatedSprite2D
	var hall_ok := statue != null and lt_statue != null
	if hall_ok:
		var ada_h := float(statue.sprite_frames.get_frame_texture("idle", 0).get_image().get_used_rect().size.y) * statue.scale.y
		var lt_h := float(lt_statue.sprite_frames.get_frame_texture("idle", 0).get_image().get_used_rect().size.y) * lt_statue.scale.y
		hall_ok = is_equal_approx(statue.scale.x, Sprites.SCALE) and statue.offset == -Sprites.PIVOT and absf(ada_h - lt_h) <= 6.0
	_check(hall_ok, "AW-18: Guild Hall HeroAdaWong statue uses AdaSprites.SCALE/PIVOT and matches roster height (Issue #113)")
	hall.queue_free()
	await _step_physics(2)

	# 11. Ada Wong SFX playback log & AudioManager volume controls
	var sfx_played_ok := am != null
	if am != null:
		for k in ["ada_shot", "ada_fan_kick", "ada_takedown_leap", "ada_takedown_snap", "ada_takedown_boss"]:
			sfx_played_ok = sfx_played_ok and am.played_log.has(k)
		var orig_bgm: float = am.bgm_volume_linear
		var orig_sfx: float = am.sfx_volume_linear
		am.set_bgm_volume_linear(0.25)
		am.set_sfx_volume_linear(0.40)
		sfx_played_ok = sfx_played_ok and is_equal_approx(am.bgm_volume_linear, 0.25) and is_equal_approx(am.sfx_volume_linear, 0.40)
		am.set_bgm_volume_linear(orig_bgm)
		am.set_sfx_volume_linear(orig_sfx)
	_check(sfx_played_ok, "AW-19: All 5 Ada Wong SFX trigger in AudioManager.played_log and BGM/SFX volume sliders apply cleanly")

	print("==========================================================")
	print("ADA WONG RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	print("==========================================================")
	get_tree().quit(1 if failed > 0 else 0)
