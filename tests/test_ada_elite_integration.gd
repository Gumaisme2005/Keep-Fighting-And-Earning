extends "res://tests/test_ada_wong.gd"

const EliteSupport = preload("res://tests/test_elite_enemy_runtime.gd")

func _run() -> void:
	var errors := EliteSupport.ERRORS.RuntimeErrors.new()
	OS.add_logger(errors)
	for scene in EliteSupport.SCENES:
		for modifier in ["FORTIFIED", "SWIFT"]:
			GameManager.start_new_run("ADA-ELITE-INTEGRATION")
			var ctx := _make_world()
			var world: MockWorld = ctx.world
			var ada = ctx.ada
			ada.set_physics_process(false)
			var enemy: BaseEnemy = scene.instantiate()
			enemy.combat_floor = 20
			enemy.loot_seed = 12345
			world.add_child(enemy)
			enemy.set_physics_process(false)
			_check(enemy.apply_elite_modifier(modifier), "Real enemy accepts " + modifier)
			enemy.is_active = true
			enemy.global_position = ada.global_position + Vector2(42, 0)
			var maximum := enemy.max_hp
			var speed := enemy.speed
			var hp := enemy.hp
			ada.current_aim_offset = Vector2(42, 0)
			ada._fire_bullet()
			await _step_physics(28)
			_check(enemy.hp < hp and not enemy.is_dead, "Pistol contacts real Elite hurtbox")
			enemy.hp = maximum
			enemy.global_position = ada.global_position + Vector2(32, 0)
			var position_before := enemy.global_position
			ada._kick_dir = Vector2.RIGHT
			ada._execute_fan_kick_hit()
			_check(enemy.hp < maximum and enemy.get_node_or_null("AdaStun") != null,
				"Fan Kick damages and stuns Elite")
			_check(enemy.global_position.distance_to(position_before) > 0.0,
				"Fan Kick knocks back Elite")
			await _step_physics(40)
			_check(enemy.get_node_or_null("AdaStun") == null and not enemy.is_physics_processing(),
				"Stun expires and restores prior physics state")
			_check(enemy.max_hp == maximum and is_equal_approx(enemy.speed, speed)
				and enemy.is_elite and enemy.elite_modifier == modifier
				and is_instance_valid(enemy._elite_visual), "Skills preserve Elite stats and presentation")
			enemy.hp = maximum
			_check(not Util.is_boss(enemy) and not Util.is_takedown_execute(enemy),
				"Full-health Elite uses regular mob takedown classification")
			_check(Util.compute_takedown_damage(enemy, ada.takedown_boss_hp_ratio,
				ada.get_total_damage(), ada.takedown_boss_max_damage,
				ada.takedown_execute_threshold, ada.takedown_non_execute_mult)
				== ada.get_total_damage() * ada.takedown_non_execute_mult,
				"Above-threshold Elite retains approved non-execute damage")
			enemy.hp = maxi(1, floori(maximum * ada.takedown_execute_threshold))
			_check(Util.is_takedown_execute(enemy), "Execute threshold uses modified max HP")
			ada._takedown_target = enemy
			ada._execute_takedown_impact()
			_check(enemy.is_dead and ada.takedowns_completed == 1, "Actual takedown executes Elite through death lifecycle")
			print("[TRACE] ada elite species=%s modifier=%s max_hp=%d speed=%.3f" % [enemy.enemy_balance_id, modifier, maximum, speed])
			world.queue_free()
			await _step_physics(3)
	OS.remove_logger(errors)
	_check(errors.messages.is_empty(), "No runtime errors in Ada/Elite integration")
	print("ADA ELITE RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)
