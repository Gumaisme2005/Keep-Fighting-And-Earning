extends Node2D

## Repeatable in-engine preview at gameplay zoom. Cosmetic demo controls only.
## godot --path . res://tests/elite_visual_preview.tscn
## Add -- --capture-elite=30 (or 144) to save screenshots and exit.
const SUPPORT = preload("res://tests/test_elite_enemy_runtime.gd")
const ATMOSPHERE = preload("res://Scene/Map/dungeon_atmosphere.gd")
var enemies: Array[BaseEnemy] = []
var _labels: CanvasLayer
var _ambient: CanvasModulate

func label_at(text: String, pos: Vector2, color: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", 18)
	label.modulate = color
	label.z_index = 10
	_labels.add_child(label)

func _ready() -> void:
	get_window().title = "Elite visual preview | gameplay zoom 2.2x"
	_labels = CanvasLayer.new()
	_labels.scale = get_viewport_rect().size / Vector2(1280, 720)
	add_child(_labels)
	var world = SUPPORT.WORLD.instantiate()
	var floor_map: TileMap = world.get_node("TileMap")
	world.remove_child(floor_map)
	world.free()
	floor_map.set_script(null)
	floor_map.clear()
	# Same world TileSet / stone floor atlas used by DungeonGenerator.
	var config = load("res://Scene/Map/dungeon_generator.gd").new()
	for x in range(35):
		for y in range(21):
			floor_map.set_cell(0, Vector2i(x, y), 0, config.FLOOR_COORD)
	config.free()
	floor_map.z_index = -1
	add_child(floor_map)
	var ambient := CanvasModulate.new()
	_ambient = ambient
	ambient.color = Color(0.20, 0.22, 0.28)
	add_child(ambient)
	for x in [190, 330, 470]:
		var light := PointLight2D.new()
		light.texture = ATMOSPHERE.get_radial_light_texture()
		light.position = Vector2(x, 160)
		light.texture_scale = 4.0
		light.energy = 0.85
		add_child(light)
	var camera := Camera2D.new()
	camera.position = Vector2(275, 155)
	camera.zoom = Vector2(2.2, 2.2)
	add_child(camera)
	label_at("ELITE BESTIARY  /  2.2x GAMEPLAY ZOOM", Vector2(28, 16))
	label_at("NORMAL", Vector2(404, 66), Color("a9abb4"))
	label_at("FORTIFIED", Vector2(718, 66), Color("e8b94f"))
	label_at("SWIFT", Vector2(1050, 66), Color("49c5e8"))
	var names := ["ORC", "SKELETON", "SKELETON ARCHER", "VAMPIRE", "WEREWOLF"]
	for row in range(SUPPORT.SCENES.size()):
		label_at(names[row], Vector2(28, 157 + row * 106), Color("b7b8c4"))
		for column in range(3):
			var enemy: BaseEnemy = SUPPORT.SCENES[row].instantiate()
			enemy.combat_floor = 5
			enemy.position = Vector2(198 + column * 136, 83 + row * 48)
			add_child(enemy)
			enemy.set_physics_process(false)
			if column > 0:
				enemy.apply_elite_modifier("FORTIFIED" if column == 1 else "SWIFT")
			enemy.is_active = true
			enemies.append(enemy)
	label_at("1 IDLE   2 WALK   3 ATTACK   4 POUNCE WARNING   H HIDE GOLD   D DEATH", Vector2(28, 686), Color("b7b8c4"))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-elite="):
			capture.call_deferred(argument.get_slice("=", 1))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		match event.keycode:
			KEY_1: play_demo("idle")
			KEY_2: play_demo("walk")
			KEY_3: play_demo("attack")
			KEY_4: warn_pounce()
			KEY_H: toggle_gold()
			KEY_D: kill_demo()

func play_demo(kind: String) -> void:
	for enemy in enemies:
		if not enemy.is_dead:
			for animation in enemy.animated_sprite.sprite_frames.get_animation_names():
				if String(animation).contains(kind):
					enemy.animated_sprite.play(animation)
					break

func warn_pounce() -> void:
	for enemy in enemies:
		if enemy.enemy_balance_id == "werewolf" and not enemy.is_dead:
			enemy.start_pounce_windup(Vector2.RIGHT)

func toggle_gold() -> void:
	for index in range(1, enemies.size(), 3):
		enemies[index].visible = not enemies[index].visible

func kill_demo() -> void:
	for enemy in enemies:
		if not enemy.is_dead:
			enemy.take_damage(enemy.hp)

func screenshot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "res://.godot/elite_commit8/" + tag + ".png"
	var error := get_viewport().get_texture().get_image().save_png(path)
	print("ELITE PREVIEW CAPTURE: %s error=%d" % [path, error])
	if error != OK:
		get_tree().quit(1)

func capture(fps_label: String) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("[FAIL] Graphical preview requires a rendering display")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://.godot/elite_commit8")
	await get_tree().create_timer(0.3).timeout
	await screenshot("elite_preview_" + fps_label + "_idle")
	play_demo("walk")
	await get_tree().create_timer(0.15).timeout
	await screenshot("elite_preview_" + fps_label + "_walk")
	play_demo("attack")
	await get_tree().create_timer(0.12).timeout
	await screenshot("elite_preview_" + fps_label + "_attack")
	warn_pounce()
	await get_tree().create_timer(0.07).timeout
	await screenshot("elite_preview_" + fps_label + "_windup")
	for enemy in enemies: enemy.take_damage(1)
	await get_tree().create_timer(0.03).timeout
	await screenshot("elite_preview_" + fps_label + "_hit_flash")
	_ambient.color = Color(0.06, 0.07, 0.10)
	await screenshot("elite_preview_" + fps_label + "_dark")
	_ambient.color = Color(0.55, 0.57, 0.65)
	await screenshot("elite_preview_" + fps_label + "_bright")
	_ambient.color = Color(0.20, 0.22, 0.28)
	for enemy in enemies: enemy.animated_sprite.flip_h = true
	await screenshot("elite_preview_" + fps_label + "_flip")
	var positions: Array = enemies.map(func(enemy): return enemy.position)
	for index in range(enemies.size()): enemies[index].position.x = 280 + (index % 3) * 20
	await screenshot("elite_preview_" + fps_label + "_crowded")
	for index in range(enemies.size()): enemies[index].position = positions[index]
	toggle_gold()
	await screenshot("elite_preview_" + fps_label + "_hidden")
	toggle_gold()
	kill_demo()
	await get_tree().create_timer(0.1).timeout
	await screenshot("elite_preview_" + fps_label + "_death")
	get_tree().quit()
