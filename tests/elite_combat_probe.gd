extends "res://tests/elite_gameplay_probe.gd"

## Controlled open-arena bot observations. A lost duel is a measured outcome,
## not proof of a combat defect. Normal controls use the same bot and starting gear.
func _ready() -> void:
	OS.add_logger(errors)
	run_matrix.call_deferred()
	get_tree().create_timer(900.0).timeout.connect(func():
		printerr("[FAIL] Combat matrix timed out")
		get_tree().quit(1))

func run_matrix() -> void:
	if OS.get_cmdline_user_args().has("--narrow-only"):
		await verify_narrow_chase()
		OS.remove_logger(errors)
		for message in errors.messages: printerr("[RUNTIME] ", message)
		check(errors.messages.is_empty(), "Narrow chase has no runtime errors")
		print("ELITE NARROW RESULTS: %d PASSED, %d FAILED" % [passed, failed])
		get_tree().quit(1 if failed else 0)
		return
	var rows: Array = []
	for hero_index in range(GameManager.CHARACTER_SCENES.size()):
		for species in range(SUPPORT.SCENES.size()):
			for modifier in ["", "FORTIFIED", "SWIFT"]:
				GameManager.start_new_run("ELITE-COMBAT-MATRIX")
				var arena := Node2D.new()
				add_child(arena)
				var hero: BasePlayer = GameManager.CHARACTER_SCENES[hero_index].instantiate()
				arena.add_child(hero)
				hero.global_position = Vector2(250, 200)
				for unused in range(300):
					if hero.get("intro_active") != true: break
					await get_tree().physics_frame
				var enemy: BaseEnemy = SUPPORT.SCENES[species].instantiate()
				enemy.position = Vector2(290, 200)
				enemy.loot_seed = 12345
				arena.add_child(enemy)
				if not modifier.is_empty(): check(enemy.apply_elite_modifier(modifier), "Combat matrix applies approved modifier")
				enemy.is_active = true
				var id := enemy.enemy_balance_id
				var hp := enemy.hp
				var speed := enemy.speed
				var initial_hp := hero.hp
				var initial_armor := hero.current_armor
				var start := Time.get_ticks_msec()
				var enemy_ref: WeakRef = weakref(enemy)
				var moved := 0.0
				var previous := enemy.global_position
				for frame in range(900):
					await get_tree().physics_frame
					var target: BaseEnemy = enemy_ref.get_ref()
					if hero.is_dead or target == null or target.is_dead: break
					moved += target.global_position.distance_to(previous)
					previous = target.global_position
					var offset := target.global_position - hero.global_position
					Input.warp_mouse(hero.get_global_transform_with_canvas() * (hero.to_local(target.global_position) + Vector2(0, -8)))
					var desired := target.global_position + Vector2(-20, 0) - hero.global_position
					controls(desired.normalized() if desired.length() > 5 else Vector2.ZERO, frame % 24 == 0)
					# Yugi's production basic attack is mouse press/release, unlike
					# the seven heroes polling the generic attack action.
					if hero.hero_balance_id == "yugi" and frame % 24 in [0, 2]:
						var event := InputEventMouseButton.new()
						event.button_index = MOUSE_BUTTON_LEFT
						event.pressed = frame % 24 == 0
						hero._unhandled_input(event)
				controls(Vector2.ZERO, false)
				var target: BaseEnemy = enemy_ref.get_ref()
				var defeated := target == null or target.is_dead
				var row := {"hero": hero.hero_balance_id, "species": id, "modifier": modifier, "enemy_hp": hp, "move_speed": speed, "elapsed_ms": Time.get_ticks_msec() - start, "enemy_defeated": defeated, "hero_dead": hero.is_dead, "hp_lost": initial_hp - hero.hp, "armor_lost": initial_armor - hero.current_armor, "enemy_movement": moved, "enemy_remaining_hp": target.hp if target != null else 0}
				rows.append(row)
				print("[TRACE] elite combat ", JSON.stringify(row))
				arena.free()
				get_tree().paused = false
				await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("res://.godot/elite_commit8")
	var file := FileAccess.open("res://.godot/elite_commit8/combat.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"classification": "Real starting heroes/AI/hitboxes under simple scripted input in controlled open arena, no skills/gear upgrades; bot outcome is not player difficulty", "rows": rows}, "  "))
	file.close()
	OS.remove_logger(errors)
	for message in errors.messages: printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty() and rows.size() == GameManager.CHARACTER_SCENES.size() * SUPPORT.SCENES.size() * 3, "Complete full-roster five-species normal/two-modifier matrix without runtime errors")
	print("ELITE COMBAT RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func verify_narrow_chase() -> void:
	var distances: Array[float] = []
	for modifier in ["", "SWIFT"]:
		GameManager.start_new_run("ELITE-NARROW")
		var arena := Node2D.new()
		add_child(arena)
		for y in [176.0, 224.0]:
			var wall := StaticBody2D.new()
			var collision := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(320, 16)
			collision.shape = shape
			wall.position = Vector2(160, y)
			wall.add_child(collision)
			arena.add_child(wall)
		var hero: BasePlayer = GameManager.CHARACTER_SCENES[2].instantiate()
		hero.position = Vector2(270, 200)
		arena.add_child(hero)
		hero.set_physics_process(false)
		var enemy: BaseEnemy = SUPPORT.SCENES[1].instantiate()
		enemy.position = Vector2(70, 200)
		arena.add_child(enemy)
		if not modifier.is_empty(): check(enemy.apply_elite_modifier(modifier), "Narrow fixture applies SWIFT")
		enemy.is_active = true
		var hp := enemy.hp
		for frame in range(30): await get_tree().physics_frame
		var distance := enemy.position.x - 70.0
		distances.append(distance)
		check(distance > 40.0 and absf(enemy.position.y - 200.0) < 0.5, "Skeleton pursues through two-tile physical corridor")
		check(enemy.hp == hp and enemy.damage == int(SUPPORT.BALANCE.get_enemy_stats("skeleton").damage), "Narrow chase preserves HP/damage")
		print("[TRACE] elite narrow modifier=%s distance=%.3f speed=%.3f" % [modifier, distance, enemy.speed])
		arena.free()
		await get_tree().process_frame
	check(absf(distances[1] / distances[0] - 1.25) < 0.05, "SWIFT narrow chase displacement matches approved speed ratio")
