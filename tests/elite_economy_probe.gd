extends Node

## Controlled available Combat Room rewards; not earned income or a playthrough.
const SUPPORT = preload("res://tests/test_elite_enemy_runtime.gd")
const SELECT = preload("res://Scene/Enemies/Elite/EliteSpawner.gd")
const MODEL = preload("res://Scene/Enemies/EliteEnemyModifier.gd")
const FLOORS = [1, 2, 3, 4, 5, 6, 7, 9, 10, 12, 20]
const SAMPLES = 30
var passed := 0
var failed := 0

func _ready() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", label)

func dungeon(seed_text: String, floor_number: int) -> TileMap:
	var world = SUPPORT.WORLD.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	gen.set_script(SUPPORT.ManualDungeon)
	world.remove_child(gen)
	world.free()
	gen.map_seed = seed_text
	gen.current_level = floor_number
	gen.generate_dungeon()
	return gen

func old_assignment(floor_number: int, room_index: int, seed_text: String, eligible: Array) -> Dictionary:
	if eligible.is_empty() or floor_number <= 2: return {}
	var probability := 0.10 if floor_number <= 4 else (0.15 if floor_number <= 6 else 0.20)
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s|elite_v1|%d|%d" % [seed_text, floor_number, room_index]).hash()
	if rng.randf() >= probability: return {}
	return {"spawn_index": eligible[rng.randi_range(0, eligible.size() - 1)], "modifier": ["FORTIFIED", "SWIFT"][rng.randi_range(0, 1)]}

func run() -> void:
	var rows: Array = []
	var fixed_seed := ""
	var empty_seed := ""
	for floor_number in FLOORS:
		var row := {"floor": floor_number, "seeds": SAMPLES, "rooms": 0, "eligible_enemies": 0, "normal": 0, "commit7": 0, "commit8": 0, "old_elites": 0, "elites": 0, "fortified": 0, "swift": 0}
		for sample in range(SAMPLES):
			var seed_text := "ELITE-ECONOMY-%02d" % sample
			var gen := dungeon(seed_text, floor_number)
			var state: int = gen.rng.state
			var plan: Array = gen.planned_enemy_spawns.duplicate(true)
			var seed_elites := 0
			var kill_index := 0
			GameManager.current_level = floor_number
			for room_index in range(gen.generated_rooms.size()):
				if gen.room_types[room_index] != gen.RoomType.COMBAT: continue
				row.rooms += 1
				var eligible: Array = []
				var spawns: Array = plan[room_index]
				for index in range(spawns.size()):
					if SELECT.is_eligible_enemy_scene(gen.enemy_scenes[spawns[index].enemy_idx]): eligible.append(index)
				row.eligible_enemies += eligible.size()
				var old := old_assignment(floor_number, room_index, gen.get_effective_seed_string(), eligible)
				var current := SELECT.select_elite_for_room(gen.RoomType.COMBAT, floor_number, room_index, gen.get_effective_seed_string(), eligible)
				check(current == gen.planned_elite_assignments[room_index], "Simulation uses actual production assignments")
				row.old_elites += int(not old.is_empty())
				row.elites += int(not current.is_empty())
				seed_elites += int(not current.is_empty())
				if not current.is_empty(): row["fortified" if current.modifier == "FORTIFIED" else "swift"] += 1
				for index in range(spawns.size()):
					kill_index += 1
					var scene: PackedScene = gen.enemy_scenes[spawns[index].enemy_idx]
					var id := "armored_orc"
					for key in MODEL.ELIGIBLE_SCENES:
						if MODEL.ELIGIBLE_SCENES[key] == scene.resource_path: id = key
					var rng := RandomNumberGenerator.new()
					rng.seed = ("%s|coins|%d" % [seed_text, kill_index]).hash()
					var normal: int = GameManager.roll_kill_coin_reward(id, false, rng)
					row.normal += normal
					row.commit7 += roundi(float(normal) * 1.5) if old.get("spawn_index", -1) == index else normal
					row.commit8 += MODEL.get_coin_reward(normal, current.modifier) if current.get("spawn_index", -1) == index else normal
			if floor_number == 1:
				if seed_elites > 0 and fixed_seed.is_empty(): fixed_seed = seed_text
				if seed_elites == 0 and empty_seed.is_empty(): empty_seed = seed_text
			check(gen.rng.state == state and gen.planned_enemy_spawns == plan, "Economy comparison preserves dungeon RNG/species/cells/loot seeds")
			gen.free()
		row["average_elites"] = float(row.elites) / SAMPLES
		for key in ["normal", "commit7", "commit8"]: row["average_" + key] = float(row[key]) / SAMPLES
		row["increase_vs_normal_pct"] = 100.0 * (float(row.commit8) / row.normal - 1.0)
		row["increase_vs_commit7_pct"] = 100.0 * (float(row.commit8) / row.commit7 - 1.0)
		rows.append(row)
		print("[TRACE] elite economy ", JSON.stringify(row))
		await get_tree().process_frame
	check(not fixed_seed.is_empty() and not empty_seed.is_empty(), "Production Floor1 corpus includes Elite and non-Elite seeds")
	var evidence := {"classification": "Simulated available Combat Room coin rewards; complete-clear assumption, excludes bosses/chests/spending and player survival", "rows": rows, "floor1_elite_seed": fixed_seed, "floor1_empty_seed": empty_seed}
	DirAccess.make_dir_recursive_absolute("res://.godot/elite_commit8")
	var file := FileAccess.open("res://.godot/elite_commit8/economy.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(evidence, "  "))
	file.close()
	print("ELITE ECONOMY RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)
