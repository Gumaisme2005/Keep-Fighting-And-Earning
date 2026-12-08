extends Node2D

const SUPPORT = preload("res://tests/test_elite_enemy_runtime.gd")
const VISUAL = preload("res://Scene/Enemies/Elite/EliteVisual.gd")
var passed := 0
var failed := 0
var errors := SUPPORT.ERRORS.RuntimeErrors.new()

func _ready() -> void:
	OS.add_logger(errors)
	run.call_deferred()
	get_tree().create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] Elite visual suite timed out")
		get_tree().quit(1))

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", label)

func spawn_enemy(scene: PackedScene) -> BaseEnemy:
	var enemy: BaseEnemy = scene.instantiate()
	enemy.combat_floor = 5
	enemy.loot_seed = 12345
	add_child(enemy)
	enemy.set_physics_process(false)
	return enemy

func visual_count(node: Node) -> int:
	var count := int(node.get_script() == VISUAL)
	for child in node.get_children():
		count += visual_count(child)
	return count

func combat_presentation(enemy: BaseEnemy) -> Array:
	var sprite := enemy.animated_sprite
	var state: Array = [sprite.modulate, sprite.self_modulate, sprite.material, sprite.scale,
		sprite.position, sprite.offset, sprite.speed_scale, sprite.animation, sprite.flip_h,
		enemy.damage, enemy.attack_range, enemy.armor_piercing]
	for collision in enemy.find_children("*", "CollisionShape2D", true, false):
		state.append([collision, collision.shape, collision.transform, collision.disabled])
	return state

func run() -> void:
	for scene in SUPPORT.SCENES:
		for modifier in ["FORTIFIED", "SWIFT"]:
			var enemy := spawn_enemy(scene)
			var sprite := enemy.animated_sprite
			var original := combat_presentation(enemy)
			var normal_hp := enemy.hp
			var normal_speed := enemy.speed
			check(visual_count(enemy) == 0, "Normal enemy has no Elite visual")
			seed(61001)
			var expected_random := randi()
			seed(61001)
			check(enemy.apply_elite_modifier(modifier), "Visual follows successful modifier application")
			check(randi() == expected_random, "Visual creation never consumes global gameplay RNG")
			var visual: Node2D = enemy.get_node_or_null("EliteVisual")
			check(visual != null and visual_count(enemy) == 1, "Exactly one visual: " + enemy.enemy_balance_id + modifier)
			if visual == null:
				enemy.free()
				continue
			var badge = visual.get_node("ModifierBadge")
			var ring = visual.get_node("GroundRing")
			var outline := sprite.get_node_or_null("EliteOutline") as Sprite2D
			check(outline != null, "Commit8 silhouette outline exists")
			check(badge.shield == (modifier == "FORTIFIED"), "Shape matches authoritative modifier")
			check(badge.accent == (VISUAL.FORTIFIED_PRIMARY if modifier == "FORTIFIED" else VISUAL.SWIFT_PRIMARY), "Accent matches modifier")
			check(badge.position.y < sprite.position.y and ring.z_index < sprite.z_index, "Icon above sprite; ring underneath")
			var clear_of_animations := true
			for animation in sprite.sprite_frames.get_animation_names():
				if animation == &"death":
					continue
				for index in range(sprite.sprite_frames.get_frame_count(animation)):
					var texture := sprite.sprite_frames.get_frame_texture(animation, index)
					var used := texture.get_image().get_used_rect()
					if used.has_area():
						var top: float = sprite.position.y + sprite.scale.y * (used.position.y - texture.get_height() * 0.5 + sprite.offset.y)
						clear_of_animations = clear_of_animations and badge.position.y + 7 < top
			check(clear_of_animations, "Badge clears all living animation silhouettes")
			check(combat_presentation(enemy) == original, "Original sprite, attack hitboxes, shapes and combat properties unchanged")
			check(enemy.max_hp == (roundi(normal_hp * 1.4) if modifier == "FORTIFIED" else normal_hp), "Approved HP contract unchanged")
			check(enemy.speed == (normal_speed * 1.25 if modifier == "SWIFT" else normal_speed), "Approved movement contract unchanged")
			check(not enemy.apply_elite_modifier(modifier) and visual_count(enemy) == 1, "Rejected duplicate creates no visual")
			check(visual.find_children("*", "CollisionObject2D", true, false).is_empty(), "Presentation has no gameplay collisions")
			check(visual.find_children("*", "Light2D", true, false).is_empty() and visual.material == null, "No light or unshaded material reveals hidden enemies")
			check(not visual.is_processing(), "Inactive decorations do not process")
			enemy.is_active = true
			check(visual.is_processing(), "Active visible enemy animates")
			enemy.hide()
			check(not visual.is_visible_in_tree() and not visual.is_processing(), "Enemy visibility hides and pauses effects")
			enemy.show()
			check(visual.is_processing(), "Visibility resumes animation")
			enemy.is_active = false
			check(not visual.is_processing(), "Deactivation pauses effects")
			if outline != null: verify_outline(enemy, visual, outline)
			var visual_position := visual.global_position
			enemy.position += Vector2(42, 17)
			check(visual.global_position == visual_position + Vector2(42, 17), "Visual follows enemy movement")
			if enemy.enemy_balance_id == "werewolf":
				enemy.is_active = true
				enemy.start_pounce_windup(Vector2.RIGHT)
				await get_tree().create_timer(0.07).timeout
				check(enemy.show_pounce_warning and enemy.is_preparing_pounce and sprite.modulate != Color.WHITE, "Actual Werewolf windup still flashes original sprite")
				enemy.take_damage(1)
				check(not enemy.show_pounce_warning and sprite.modulate == Color.WHITE, "Interrupted windup resets normally without Elite tint")
			enemy.is_active = true
			enemy.take_damage(enemy.hp)
			check(enemy.is_dead and not visual.visible and not visual.is_processing(), "Death stops and hides decoration")
			check(sprite.animation == &"death" and sprite.is_playing(), "Original death animation runs")
			enemy.free()
			check(not is_instance_valid(visual), "Enemy deletion owns visual cleanup")
			await get_tree().process_frame
	for scene in [SUPPORT.ARMORED, SUPPORT.SCENES[0]]:
		var enemy := spawn_enemy(scene)
		if scene == SUPPORT.SCENES[0]:
			enemy.add_to_group("boss")
		check(not enemy.apply_elite_modifier("FORTIFIED") and visual_count(enemy) == 0, "Excluded enemies receive no visual")
		enemy.free()
	var invalid := spawn_enemy(SUPPORT.SCENES[0])
	check(not invalid.apply_elite_modifier("INVALID") and visual_count(invalid) == 0, "Invalid application creates no visual")
	invalid.free()
	var first := spawn_enemy(SUPPORT.SCENES[0])
	var second := spawn_enemy(SUPPORT.SCENES[0])
	first.apply_elite_modifier("FORTIFIED")
	second.apply_elite_modifier("SWIFT")
	first.get_node("EliteVisual/GroundRing").modulate.a = 0.2
	check(second.get_node("EliteVisual/GroundRing").modulate.a == 1.0, "Instances do not share mutable presentation state")
	first.free()
	second.free()
	await test_floor_cleanup()
	verify_atlas_padding()
	OS.remove_logger(errors)
	for message in errors.messages:
		printerr("[RUNTIME] ", message)
	check(errors.messages.is_empty(), "Visual suite has no runtime errors")
	print("ELITE VISUAL RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	get_tree().quit(1 if failed else 0)

func make_dungeon() -> TileMap:
	var world = SUPPORT.WORLD.instantiate()
	var gen: TileMap = world.get_node("TileMap")
	gen.set_script(SUPPORT.ManualDungeon)
	world.remove_child(gen)
	world.free()
	gen.map_seed = "FLOOR-INIT"
	gen.current_level = 5
	gen.generate_dungeon()
	return gen

func verify_outline(enemy: BaseEnemy, visual: Node2D, outline: Sprite2D) -> void:
	var sprite := enemy.animated_sprite
	var original: Array = [sprite.animation, sprite.frame, sprite.flip_h, sprite.flip_v, sprite.offset, sprite.scale, sprite.centered]
	var cached: int = VISUAL._outline_frames.size()
	check(outline.self_modulate == Color(VISUAL.FORTIFIED_PRIMARY if enemy.elite_modifier == "FORTIFIED" else VISUAL.SWIFT_PRIMARY, 0.85), "Outline approved palette and opacity")
	for animation in sprite.sprite_frames.get_animation_names():
		sprite.animation = animation
		for frame in range(sprite.sprite_frames.get_frame_count(animation)):
			sprite.frame = frame
			var source := sprite.sprite_frames.get_frame_texture(animation, frame)
			check(outline.texture == VISUAL._outline_frames[source] and outline.texture.get_size() == source.get_size() + Vector2(2, 2), "Cached padded outline synchronizes every animation frame")
	for flip in [false, true]:
		sprite.flip_h = flip
		sprite.flip_v = flip
		sprite.offset = Vector2(3, -2)
		sprite.scale = Vector2(1.3, 0.8)
		sprite.centered = flip
		visual._sync_outline()
		check(outline.flip_h == flip and outline.flip_v == flip and outline.global_transform == sprite.global_transform and outline.offset == sprite.offset - (Vector2.ZERO if flip else Vector2.ONE), "Flip/scale/offset/centered transform matches source")
	check(VISUAL._outline_frames.size() == cached, "Animation/transform changes allocate no new resources")
	sprite.animation = original[0]
	sprite.frame = original[1]
	sprite.flip_h = original[2]
	sprite.flip_v = original[3]
	sprite.offset = original[4]
	sprite.scale = original[5]
	sprite.centered = original[6]
	visual._sync_outline()

func verify_atlas_padding() -> void:
	var pixels := Image.create(6, 4, false, Image.FORMAT_RGBA8)
	pixels.set_pixel(0, 0, Color.WHITE) # Touch the atlas edge: needs outer padding.
	for y in range(4):
		for x in range(3, 6): pixels.set_pixel(x, y, Color.WHITE) # Unrelated adjacent frame.
	var atlas := AtlasTexture.new()
	atlas.atlas = ImageTexture.create_from_image(pixels)
	atlas.region = Rect2(0, 0, 3, 4)
	VISUAL._cache_outline(atlas)
	var border: Image = VISUAL._outline_frames[atlas].get_image()
	check(border.get_size() == Vector2i(5, 6), "Atlas outline has outside padding")
	check(border.get_pixel(0, 1).a > 0 and border.get_pixel(1, 0).a > 0, "Edge silhouette is not clipped")
	check(border.get_pixel(1, 1).a == 0 and border.get_pixel(4, 3).a == 0, "Outline excludes sprite interior and adjacent atlas pixels")

func test_floor_cleanup() -> void:
	var gen := make_dungeon()
	var assignments: Array = gen.planned_elite_assignments.duplicate(true)
	var rng_state: int = gen.rng.state
	add_child(gen)
	gen.spawn_entities()
	var visuals: Array = []
	var expected := 0
	for assignment in assignments:
		expected += int(not assignment.is_empty())
	for enemy in gen.get_children():
		if enemy is BaseEnemy and enemy.has_node("EliteVisual"):
			visuals.append(enemy.get_node("EliteVisual"))
	check(visuals.size() == expected and visual_count(gen) == expected and expected > 0, "Planned Elite identity has exactly one visual per assignment")
	check(gen.rng.state == rng_state and gen.planned_elite_assignments == assignments, "Visual creation leaves dungeon RNG and selection untouched")
	gen.spawn_entities()
	SUPPORT.SPAWNER.spawn_entities(gen)
	check(visual_count(gen) == expected, "Repeated spawning creates no duplicate visuals")
	gen.next_level()
	await get_tree().process_frame
	await get_tree().process_frame
	var removed := true
	for visual in visuals:
		removed = removed and not is_instance_valid(visual)
	check(removed, "Floor transition frees every old visual")
	gen.free()
	check(visual_count(self) == 0, "No visual survives as an orphan")
