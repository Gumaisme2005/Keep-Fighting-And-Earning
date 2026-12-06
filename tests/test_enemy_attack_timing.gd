extends Node2D
## Regression tests for Issue #105:
## [Combat] Enemy deals damage before the attack animation becomes visible
## Run: godot --headless --path . res://tests/test_enemy_attack_timing.tscn

const ORC_SCENE = preload("res://Scene/Enemies/Orc/orc.tscn")
const ARMORED_ORC_SCENE = preload("res://Scene/Enemies/Armored_orc/armored_orc.tscn")
const SKELETON_SCENE = preload("res://Scene/Enemies/Skeleton/skeleton.tscn")
const VAMPIRE_SCENE = preload("res://Scene/Enemies/Vampire/vampire.tscn")
const WEREWOLF_SCENE = preload("res://Scene/Enemies/Werewolf/werewolf.tscn")
const NECROMANCER_SCENE = preload("res://Scene/Enemies/Boss/Necromancer/necromancer.tscn")

const DORAEMON_SCENE = preload("res://Scene/Character/Doraemon/doraemon.tscn")
const PYROIS_SCENE = preload("res://Scene/Character/Player 1_Pyrois/player.tscn")
const OLAF_SCENE = preload("res://Scene/Character/Player 2_Olaf/player_2.tscn")
const MIYA_SCENE = preload("res://Scene/Character/Player 3_Miya/player_3.tscn")

class RuntimeErrorCollector extends Logger:
	var messages: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			script_backtraces: Array[ScriptBacktrace]) -> void:
		if not script_backtraces.is_empty() or file.ends_with(".gd"):
			messages.append("%s:%d %s %s" % [file, line, code, rationale])

var _passed: int = 0
var _failed: int = 0
var _errors := RuntimeErrorCollector.new()


func _ready() -> void:
	OS.add_logger(_errors)
	_run.call_deferred()
	get_tree().create_timer(40.0).timeout.connect(_on_timeout)


func _on_timeout() -> void:
	printerr("[FAIL] Enemy attack timing test suite timed out")
	get_tree().quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)


func _run() -> void:
	print("\n========================================================")
	print("  RUNNING ENEMY ATTACK ANIMATION / HITBOX SYNC TESTS (#105)")
	print("========================================================\n")

	await _test_orc_real_timing_and_dodge()
	await _test_armored_orc_normal_and_rage_timing()
	await _test_overlapping_enemies_and_iframes()
	await _test_multiple_playable_heroes()
	_test_walk_frame_reset_and_all_melee_frame_windows()
	await _test_physics_flush_interruption_safety()

	OS.remove_logger(_errors)
	for msg in _errors.messages:
		printerr("  [RUNTIME] ", msg)
	_check(_errors.messages.is_empty(), "No runtime script or physics-flush errors during combat timing tests")

	print("\n========================================================")
	print("  ATTACK TIMING RESULTS: %d PASSED, %d FAILED" % [_passed, _failed])
	print("========================================================\n")
	get_tree().quit(1 if _failed > 0 else 0)


func _make_arena() -> Node2D:
	var arena := Node2D.new()
	add_child(arena)
	return arena


func _spawn_hero(arena: Node2D, scene: PackedScene, pos: Vector2) -> CharacterBody2D:
	var hero: CharacterBody2D = scene.instantiate()
	hero.position = pos
	arena.add_child(hero)
	hero.set_physics_process(false)
	hero.is_invincible = false
	return hero


func _total_vitality(hero: CharacterBody2D) -> int:
	return int(hero.hp) + int(hero.current_armor)


func _test_orc_real_timing_and_dodge() -> void:
	print("--- Group 1: Orc Real Animation Sync, Dodge Window & Recovery ---")

	# 1A. Real-time playback: Doraemon stationary inside Orc attack range (15px)
	var arena := _make_arena()
	var dora := _spawn_hero(arena, DORAEMON_SCENE, Vector2(115, 100))
	var start_vit := _total_vitality(dora)
	var orc = ORC_SCENE.instantiate()
	orc.position = Vector2(100, 100)
	orc.is_active = true
	arena.add_child(orc)

	var saw_windup := false
	var premature_damage := false
	var premature_hitbox := false
	var hit_frame := -1
	var hit_anim: StringName = &""
	var saw_recovery_disabled := false
	var saw_finished := false

	for _tick in range(90):
		await get_tree().physics_frame
		var anim: StringName = orc.animated_sprite.animation
		var frame: int = orc.animated_sprite.frame
		var dmg_now := start_vit - _total_vitality(dora)
		if anim == &"attack" and frame < orc.ATTACK_HIT_START_FRAME:
			saw_windup = true
			if not orc.axe_collision.disabled:
				premature_hitbox = true
			if dmg_now > 0:
				premature_damage = true
		if hit_frame == -1 and dmg_now > 0:
			hit_frame = frame
			hit_anim = anim
		if anim == &"attack" and frame > orc.ATTACK_HIT_END_FRAME and orc.axe_collision.disabled:
			saw_recovery_disabled = true
		if hit_frame != -1 and not orc.is_attacking and anim == &"idle":
			saw_finished = true
			break

	var damage_taken := start_vit - _total_vitality(dora)
	_check(saw_windup, "Orc enters visible windup frames (0..2) before swinging")
	_check(not premature_hitbox, "Orc AxeHitbox remains disabled throughout windup frames 0..2")
	_check(not premature_damage, "Doraemon takes zero damage before Orc reaches impact frame")
	_check(hit_anim == &"attack" and hit_frame >= orc.ATTACK_HIT_START_FRAME and hit_frame <= orc.ATTACK_HIT_END_FRAME,
		"Orc deals damage during impact frames (%d..%d); observed anim=%s frame=%d" % [
			orc.ATTACK_HIT_START_FRAME, orc.ATTACK_HIT_END_FRAME, str(hit_anim), hit_frame])
	_check(damage_taken == orc.damage, "Orc deals exact intended floor-1 damage (%d == %d)" % [damage_taken, orc.damage])
	_check(saw_recovery_disabled, "Orc disables AxeHitbox on recovery frame 5")
	_check(saw_finished and orc.axe_collision.disabled, "Orc completes attack cleanly and returns to idle with hitbox disabled")
	arena.queue_free()
	await get_tree().process_frame

	# 1B. Dodge during windup: moving out of range before frame 3 avoids damage completely
	arena = _make_arena()
	dora = _spawn_hero(arena, DORAEMON_SCENE, Vector2(115, 100))
	start_vit = _total_vitality(dora)
	orc = ORC_SCENE.instantiate()
	orc.position = Vector2(100, 100)
	orc.is_active = true
	arena.add_child(orc)

	var dodged := false
	for _tick in range(70):
		await get_tree().physics_frame
		if not dodged and orc.is_attacking and orc.animated_sprite.animation == &"attack" and orc.animated_sprite.frame >= 1:
			dora.position = Vector2(180, 100)
			dodged = true
		if dodged and not orc.is_attacking:
			break

	_check(dodged and _total_vitality(dora) == start_vit,
		"Doraemon dodging out of range during Orc windup takes zero damage")
	arena.queue_free()
	await get_tree().process_frame

	# 1C. Entering hitbox only during recovery frame 5 must not deal damage
	arena = _make_arena()
	dora = _spawn_hero(arena, DORAEMON_SCENE, Vector2(180, 100))
	start_vit = _total_vitality(dora)
	orc = ORC_SCENE.instantiate()
	orc.position = Vector2(100, 100)
	orc.is_active = true
	arena.add_child(orc)
	orc.player = dora
	orc.attack()

	var entered_on_recovery := false
	for _tick in range(60):
		await get_tree().physics_frame
		if orc.animated_sprite.animation == &"attack" and orc.animated_sprite.frame > orc.ATTACK_HIT_END_FRAME:
			dora.position = Vector2(112, 100)
			entered_on_recovery = true
		if entered_on_recovery and not orc.is_attacking:
			break

	_check(entered_on_recovery and _total_vitality(dora) == start_vit,
		"Walking into Orc during recovery frame 5 deals zero stray damage")
	arena.queue_free()
	await get_tree().process_frame


func _test_armored_orc_normal_and_rage_timing() -> void:
	print("\n--- Group 2: Armored Orc Normal & Rage Attack Sync ---")

	# 2A. Armored Orc normal attack (current_armor > 0)
	var arena := _make_arena()
	var dora := _spawn_hero(arena, DORAEMON_SCENE, Vector2(115, 100))
	var start_vit := _total_vitality(dora)
	var aorc = ARMORED_ORC_SCENE.instantiate()
	aorc.position = Vector2(100, 100)
	aorc.is_active = true
	arena.add_child(aorc)

	var saw_windup := false
	var premature_damage := false
	var premature_hitbox := false
	var rage_leaked := false
	var hit_frame := -1
	var hit_anim: StringName = &""
	var saw_recovery_disabled := false

	for _tick in range(100):
		await get_tree().physics_frame
		var anim: StringName = aorc.animated_sprite.animation
		var frame: int = aorc.animated_sprite.frame
		var dmg_now := start_vit - _total_vitality(dora)
		if not aorc.rage_collision.disabled:
			rage_leaked = true
		if anim == &"attack_normal" and frame < aorc.NORMAL_HIT_START_FRAME:
			saw_windup = true
			if not aorc.axe_collision.disabled:
				premature_hitbox = true
			if dmg_now > 0:
				premature_damage = true
		if hit_frame == -1 and dmg_now > 0:
			hit_frame = frame
			hit_anim = anim
		if anim == &"attack_normal" and frame > aorc.NORMAL_HIT_END_FRAME and aorc.axe_collision.disabled:
			saw_recovery_disabled = true
		if hit_frame != -1 and not aorc.is_attacking:
			break

	var dmg_normal := start_vit - _total_vitality(dora)
	_check(saw_windup, "Armored Orc normal attack plays visible windup frames (0..3)")
	_check(not premature_hitbox and not rage_leaked, "Armored Orc keeps AxeHitbox & RageHitbox disabled during normal windup")
	_check(not premature_damage, "Doraemon takes zero damage before Armored Orc normal impact frame")
	_check(hit_anim == &"attack_normal" and hit_frame >= aorc.NORMAL_HIT_START_FRAME and hit_frame <= aorc.NORMAL_HIT_END_FRAME,
		"Armored Orc normal attack hits during impact frames (%d..%d); observed anim=%s frame=%d" % [
			aorc.NORMAL_HIT_START_FRAME, aorc.NORMAL_HIT_END_FRAME, str(hit_anim), hit_frame])
	_check(dmg_normal == aorc.normal_damage, "Armored Orc normal attack deals exact intended damage (%d == %d)" % [dmg_normal, aorc.normal_damage])
	_check(saw_recovery_disabled, "Armored Orc normal attack disables AxeHitbox on recovery frame 6")
	arena.queue_free()
	await get_tree().process_frame

	# 2B. Armored Orc rage attack (current_armor == 0)
	arena = _make_arena()
	dora = _spawn_hero(arena, DORAEMON_SCENE, Vector2(115, 100))
	start_vit = _total_vitality(dora)
	aorc = ARMORED_ORC_SCENE.instantiate()
	aorc.position = Vector2(100, 100)
	aorc.is_active = true
	arena.add_child(aorc)
	aorc.current_armor = 0

	saw_windup = false
	premature_damage = false
	premature_hitbox = false
	var axe_leaked := false
	hit_frame = -1
	hit_anim = &""
	saw_recovery_disabled = false

	for _tick in range(140):
		await get_tree().physics_frame
		var anim: StringName = aorc.animated_sprite.animation
		var frame: int = aorc.animated_sprite.frame
		var dmg_now := start_vit - _total_vitality(dora)
		if not aorc.axe_collision.disabled:
			axe_leaked = true
		if anim == &"attack_rage" and frame < aorc.RAGE_HIT_START_FRAME:
			saw_windup = true
			if not aorc.rage_collision.disabled:
				premature_hitbox = true
			if dmg_now > 0:
				premature_damage = true
		if hit_frame == -1 and dmg_now > 0:
			hit_frame = frame
			hit_anim = anim
		if anim == &"attack_rage" and frame > aorc.RAGE_HIT_END_FRAME and aorc.rage_collision.disabled:
			saw_recovery_disabled = true
		if hit_frame != -1 and not aorc.is_attacking:
			break

	var dmg_rage := start_vit - _total_vitality(dora)
	_check(saw_windup, "Armored Orc rage attack plays visible windup frames (0..4)")
	_check(not premature_hitbox and not axe_leaked, "Armored Orc keeps RageHitbox & AxeHitbox disabled during rage windup")
	_check(not premature_damage, "Doraemon takes zero damage before Armored Orc rage shockwave frame 5")
	_check(hit_anim == &"attack_rage" and hit_frame >= aorc.RAGE_HIT_START_FRAME and hit_frame <= aorc.RAGE_HIT_END_FRAME,
		"Armored Orc rage attack hits during shockwave impact frames (%d..%d); observed anim=%s frame=%d" % [
			aorc.RAGE_HIT_START_FRAME, aorc.RAGE_HIT_END_FRAME, str(hit_anim), hit_frame])
	_check(dmg_rage == aorc.rage_damage, "Armored Orc rage attack deals exact intended rage damage (%d == %d)" % [dmg_rage, aorc.rage_damage])
	_check(saw_recovery_disabled, "Armored Orc rage attack disables RageHitbox on recovery frames 7..8")
	arena.queue_free()
	await get_tree().process_frame


func _test_overlapping_enemies_and_iframes() -> void:
	print("\n--- Group 3: Overlapping Enemies & I-Frame Protection (TC-EN-11) ---")
	var arena := _make_arena()
	var dora := _spawn_hero(arena, DORAEMON_SCENE, Vector2(115, 100))
	var start_vit := _total_vitality(dora)
	var enemies: Array = []
	for offset in [Vector2(100, 100), Vector2(100, 103), Vector2(100, 97)]:
		var o = ORC_SCENE.instantiate()
		o.position = offset
		o.is_active = true
		arena.add_child(o)
		enemies.append(o)
	var aorc = ARMORED_ORC_SCENE.instantiate()
	aorc.position = Vector2(101, 100)
	aorc.is_active = true
	arena.add_child(aorc)
	enemies.append(aorc)

	var premature_crowd_damage := false
	var saw_any_impact := false
	var first_hit_damage := 0
	var prev_lost := 0

	for _tick in range(90):
		await get_tree().physics_frame
		var any_in_impact := false
		for e in enemies:
			var anim: StringName = e.animated_sprite.animation
			var frame: int = e.animated_sprite.frame
			if anim == &"attack" and frame >= e.ATTACK_HIT_START_FRAME and frame <= e.ATTACK_HIT_END_FRAME:
				any_in_impact = true
			elif anim == &"attack_normal" and frame >= e.NORMAL_HIT_START_FRAME and frame <= e.NORMAL_HIT_END_FRAME:
				any_in_impact = true
		var lost := start_vit - _total_vitality(dora)
		if lost > prev_lost:
			if not any_in_impact:
				premature_crowd_damage = true
			if not saw_any_impact:
				saw_any_impact = true
				first_hit_damage = lost - prev_lost
			prev_lost = lost

	_check(not premature_crowd_damage, "Multiple overlapping Orc/Armored Orc deal zero damage before any enemy reaches impact frame")
	_check(saw_any_impact and first_hit_damage == 2,
		"Overlapping melee enemies trigger single i-frame-protected hit (-2) on synchronized impact; got -%d" % first_hit_damage)
	arena.queue_free()
	await get_tree().process_frame


func _test_multiple_playable_heroes() -> void:
	print("\n--- Group 4: Multi-Hero Verification (Pyrois, Olaf, Miya) ---")
	var heroes := [
		["Pyrois", PYROIS_SCENE],
		["Olaf", OLAF_SCENE],
		["Miya", MIYA_SCENE],
	]
	for entry in heroes:
		var hero_name: String = entry[0]
		var scene: PackedScene = entry[1]
		var arena := _make_arena()
		var hero := _spawn_hero(arena, scene, Vector2(115, 100))
		var start_vit := _total_vitality(hero)
		var orc = ORC_SCENE.instantiate()
		orc.position = Vector2(100, 100)
		orc.is_active = true
		arena.add_child(orc)

		var premature := false
		var hit_frame := -1
		for _tick in range(90):
			await get_tree().physics_frame
			var lost := start_vit - _total_vitality(hero)
			if orc.animated_sprite.animation == &"attack" and orc.animated_sprite.frame < orc.ATTACK_HIT_START_FRAME and lost > 0:
				premature = true
			if hit_frame == -1 and lost > 0:
				hit_frame = orc.animated_sprite.frame
				break

		var dmg := start_vit - _total_vitality(hero)
		_check(not premature and hit_frame >= orc.ATTACK_HIT_START_FRAME and hit_frame <= orc.ATTACK_HIT_END_FRAME and dmg == orc.damage,
			"%s receives -%d only on Orc impact frame (frame=%d, premature=%s)" % [hero_name, dmg, hit_frame, str(premature)])
		arena.queue_free()
		await get_tree().process_frame


func _test_walk_frame_reset_and_all_melee_frame_windows() -> void:
	print("\n--- Group 5: Walk->Attack Frame Reset & All Melee Enemies Frame Windows ---")
	var arena := _make_arena()

	# 5A. Walk frame 4 -> attack() must reset to frame 0 with hitbox disabled (never inherit walk frame!)
	var orc = ORC_SCENE.instantiate()
	orc.is_active = true
	arena.add_child(orc)
	orc.set_physics_process(false)
	orc.animated_sprite.speed_scale = 0.0
	orc.animated_sprite.play("walk")
	orc.animated_sprite.frame = 4
	orc.attack()
	_check(orc.animated_sprite.animation == &"attack" and orc.animated_sprite.frame == 0 and orc.axe_collision.disabled,
		"Orc transitioning from walk frame 4 into attack() resets to frame 0 with hitbox disabled")
	orc.animated_sprite.frame = orc.ATTACK_HIT_START_FRAME
	_check(not orc.axe_collision.disabled, "Orc enables AxeHitbox at frame %d" % orc.ATTACK_HIT_START_FRAME)
	orc.animated_sprite.frame = orc.ATTACK_HIT_END_FRAME
	_check(not orc.axe_collision.disabled, "Orc keeps AxeHitbox enabled at frame %d" % orc.ATTACK_HIT_END_FRAME)
	orc.animated_sprite.frame = orc.ATTACK_HIT_END_FRAME + 1
	_check(orc.axe_collision.disabled, "Orc disables AxeHitbox at recovery frame %d" % (orc.ATTACK_HIT_END_FRAME + 1))

	# 5B. Skeleton
	var skel = SKELETON_SCENE.instantiate()
	skel.is_active = true
	arena.add_child(skel)
	skel.set_physics_process(false)
	skel.animated_sprite.speed_scale = 0.0
	skel.animated_sprite.play("walk")
	skel.animated_sprite.frame = 4
	skel.attack()
	var skel_ok: bool = skel.animated_sprite.frame == 0 and skel.sword_collision.disabled
	skel.animated_sprite.frame = skel.ATTACK_HIT_START_FRAME - 1
	skel_ok = skel_ok and skel.sword_collision.disabled
	skel.animated_sprite.frame = skel.ATTACK_HIT_START_FRAME
	skel_ok = skel_ok and not skel.sword_collision.disabled
	skel.animated_sprite.frame = skel.ATTACK_HIT_END_FRAME + 1
	skel_ok = skel_ok and skel.sword_collision.disabled
	_check(skel_ok, "Skeleton SwordHitbox is active exclusively on impact frames 3..4")

	# 5C. Vampire
	var vamp = VAMPIRE_SCENE.instantiate()
	vamp.is_active = true
	arena.add_child(vamp)
	vamp.set_physics_process(false)
	vamp.animated_sprite.speed_scale = 0.0
	vamp.attack()
	var vamp_ok: bool = vamp.animated_sprite.frame == 0 and vamp.bite_collision.disabled
	vamp.animated_sprite.frame = vamp.BITE_HIT_START_FRAME - 1
	vamp_ok = vamp_ok and vamp.bite_collision.disabled
	vamp.animated_sprite.frame = vamp.BITE_HIT_START_FRAME
	vamp_ok = vamp_ok and not vamp.bite_collision.disabled
	vamp.animated_sprite.frame = vamp.BITE_HIT_END_FRAME + 1
	vamp_ok = vamp_ok and vamp.bite_collision.disabled
	_check(vamp_ok, "Vampire BiteHitbox is active exclusively on impact frames 3..4")

	# 5D. Werewolf claw attack_1
	var wolf = WEREWOLF_SCENE.instantiate()
	wolf.is_active = true
	arena.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.animated_sprite.speed_scale = 0.0
	wolf.attack_claw(Vector2.RIGHT)
	var wolf_ok: bool = wolf.animated_sprite.frame == 0 and wolf.claw_collision.disabled
	wolf.animated_sprite.frame = wolf.CLAW_HIT_START_FRAME - 1
	wolf_ok = wolf_ok and wolf.claw_collision.disabled
	wolf.animated_sprite.frame = wolf.CLAW_HIT_START_FRAME
	wolf_ok = wolf_ok and not wolf.claw_collision.disabled
	wolf.animated_sprite.frame = wolf.CLAW_HIT_END_FRAME + 1
	wolf_ok = wolf_ok and wolf.claw_collision.disabled
	_check(wolf_ok, "Werewolf ClawHitbox is active exclusively on impact frames 5..6")

	# 5E. Necromancer melee attack_1
	var necro = NECROMANCER_SCENE.instantiate()
	necro.is_active = true
	arena.add_child(necro)
	necro.set_physics_process(false)
	necro.anim.speed_scale = 0.0
	necro.attack_melee()
	var necro_ok: bool = necro.anim.frame == 0 and necro.scythe_collision.disabled
	necro.anim.frame = necro.MELEE_HIT_START_FRAME - 1
	necro_ok = necro_ok and necro.scythe_collision.disabled
	necro.anim.frame = necro.MELEE_HIT_START_FRAME
	necro_ok = necro_ok and not necro.scythe_collision.disabled
	necro.anim.frame = necro.MELEE_HIT_END_FRAME + 1
	necro_ok = necro_ok and necro.scythe_collision.disabled
	_check(necro_ok, "Necromancer ScytheHitbox is active exclusively on impact frames 5..6")

	arena.free()


func _test_physics_flush_interruption_safety() -> void:
	print("\n--- Group 6: Mid-Impact Interruption Inside Physics Callback (Flush Safety) ---")
	var arena := _make_arena()
	var orc = ORC_SCENE.instantiate()
	orc.position = Vector2(100, 100)
	orc.is_active = true
	arena.add_child(orc)
	orc.set_physics_process(false)
	orc.animated_sprite.speed_scale = 0.0
	orc.attack()
	orc.animated_sprite.frame = orc.ATTACK_HIT_START_FRAME
	_check(not orc.axe_collision.disabled, "Orc hitbox active before mid-swing physics interruption")

	var aorc = ARMORED_ORC_SCENE.instantiate()
	aorc.position = Vector2(100, 100)
	aorc.is_active = true
	arena.add_child(aorc)
	aorc.set_physics_process(false)
	aorc.animated_sprite.speed_scale = 0.0
	aorc.attack()
	aorc.animated_sprite.frame = aorc.NORMAL_HIT_START_FRAME
	_check(not aorc.axe_collision.disabled, "Armored Orc hitbox active before mid-swing block interruption")

	# Trigger take_damage from inside a real Area2D.area_entered physics flush callback
	var attacker_area := Area2D.new()
	attacker_area.position = Vector2(100, 93)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 30)
	shape.shape = rect
	attacker_area.add_child(shape)
	var hits := {"orc": false, "aorc": false}
	attacker_area.area_entered.connect(func(area: Area2D):
		if area.name == "Hurtbox":
			var enemy = area.get_parent()
			if enemy == orc and not hits["orc"]:
				hits["orc"] = true
				enemy.take_damage(1)
			elif enemy == aorc and not hits["aorc"]:
				hits["aorc"] = true
				enemy.take_damage(1)
	)
	arena.add_child(attacker_area)

	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame

	_check(hits["orc"] and not orc.is_attacking and orc.axe_collision.disabled,
		"Interrupting Orc during impact frame inside physics callback disables AxeHitbox cleanly")
	_check(hits["aorc"] and not aorc.is_attacking and aorc.axe_collision.disabled and aorc.rage_collision.disabled,
		"Interrupting Armored Orc during impact frame inside physics callback disables hitboxes cleanly")

	arena.queue_free()
	await get_tree().process_frame
