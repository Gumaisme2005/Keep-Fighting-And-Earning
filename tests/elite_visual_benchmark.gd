extends Node2D

## Same-process comparative rendering probe, not a hardware-independent budget.
const PREVIEW = preload("res://tests/elite_visual_preview.gd")
const SUPPORT = preload("res://tests/test_elite_enemy_runtime.gd")
const VISUAL = preload("res://Scene/Enemies/Elite/EliteVisual.gd")

class DungeonWorkload extends Node2D:
	var enemies: Array = []
	func play_demo(animation: String) -> void:
		for enemy in enemies: enemy.animated_sprite.play(animation)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("[FAIL] Benchmark needs a graphical renderer")
		get_tree().quit(1)
		return
	var fps := "unknown"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--benchmark-fps="): fps = arg.get_slice("=", 1)
	var rows: Array = []
	for count in [15, 150, -1]:
		for mode in ["normal", "commit7", "commit8"]:
			var preview
			if count == -1:
				preview = DungeonWorkload.new()
				add_child(preview)
				GameManager.start_new_run("ELITE-ECONOMY-00")
				GameManager.current_level = 7
				var world = SUPPORT.WORLD.instantiate()
				preview.add_child(world)
				for frame in range(3): await get_tree().process_frame
				var gen: TileMap = world.get_node("TileMap")
				gen.the_player.set_physics_process(false)
				for enemy in gen.get_children():
					if enemy is BaseEnemy and not enemy.is_in_group("boss"):
						enemy.set_physics_process(false)
						enemy.is_active = true
						preview.enemies.append(enemy)
				for index in gen.room_managers:
					if not gen.planned_elite_assignments[index].is_empty():
						gen.the_player.global_position = gen.room_managers[index].global_position
						break
				for manager in gen.room_managers.values(): manager.set_physics_process(false)
				if is_instance_valid(gen.active_boss): gen.active_boss.set_physics_process(false)
			else:
				preview = PREVIEW.new()
				add_child(preview)
			while preview.enemies.size() < count:
				var index: int = preview.enemies.size()
				var enemy: BaseEnemy = SUPPORT.SCENES[index % 5].instantiate()
				enemy.position = Vector2(170 + (index % 15) * 22, 45 + (index / 15) * 24)
				preview.add_child(enemy)
				enemy.set_physics_process(false)
				enemy.apply_elite_modifier("FORTIFIED" if index % 2 == 0 else "SWIFT")
				enemy.is_active = true
				preview.enemies.append(enemy)
			for enemy in preview.enemies:
				var component: Node = enemy.get_node_or_null("EliteVisual")
				if mode != "commit8" and component != null:
					component.free()
					if mode == "commit7":
						var legacy: Node2D = load("res://.godot/elite_commit8/elite_visual_v7.gd").new()
						legacy.name = "EliteVisual"
						enemy.add_child(legacy)
			preview.play_demo("walk")
			await get_tree().create_timer(0.5).timeout
			var cached_before: int = VISUAL._outline_frames.size()
			var times: Array[float] = []
			var previous := Time.get_ticks_usec()
			for frame in range(90):
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				times.append(float(now - previous) / 1000.0)
				previous = now
			var average := 0.0
			for value in times: average += value / times.size()
			times.sort()
			var active := 0
			for enemy in preview.enemies:
				var component: Node = enemy.get_node_or_null("EliteVisual")
				if component != null and component.is_processing(): active += 1
			preview.hide()
			await get_tree().process_frame
			var hidden := 0
			for enemy in preview.enemies:
				var component: Node = enemy.get_node_or_null("EliteVisual")
				if component != null and component.is_processing(): hidden += 1
			var row := {"count": preview.enemies.size(), "workload": "production_dungeon_floor7" if count == -1 else "controlled", "mode": mode, "fps_cap": fps, "avg_frame_ms": average, "observed_fps": 1000.0 / average, "p95_ms": times[int(times.size() * 0.95)], "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "static_memory": OS.get_static_memory_usage(), "active_decorations": active, "hidden_processing": hidden, "cache_growth": VISUAL._outline_frames.size() - cached_before}
			rows.append(row)
			print("[TRACE] visual benchmark ", JSON.stringify(row))
			preview.free()
			await get_tree().process_frame
			await get_tree().process_frame
			row["nodes_after_cleanup"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
			row["orphan_nodes_after_cleanup"] = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	DirAccess.make_dir_recursive_absolute("res://.godot/elite_commit8")
	var file := FileAccess.open("res://.godot/elite_commit8/performance_" + fps + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"classification": "Comparative render-only stationary workload at gameplay zoom; frozen AI, warm caches, capped wall frame time includes scheduler/vsync", "rows": rows, "renderer": RenderingServer.get_video_adapter_name()}, "  "))
	file.close()
	print("ELITE BENCHMARK COMPLETE")
	get_tree().quit()
