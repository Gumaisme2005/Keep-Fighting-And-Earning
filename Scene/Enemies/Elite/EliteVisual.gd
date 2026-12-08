extends Node2D

## Presentation only. No RNG, gameplay state, lights, shaders or sprite writes.
## Geometry is built once; active, visible enemies only animate cached opacity.
const FORTIFIED_PRIMARY := Color("e8b94f")
const SWIFT_PRIMARY := Color("49c5e8")
static var _texture_bounds: Dictionary = {}
static var _animation_tops: Dictionary = {}
static var _outline_frames: Dictionary = {}
const OUTLINE_PADDING: int = 1

var _sprite: AnimatedSprite2D
var _outline: Sprite2D

var _enemy: Node2D
var _ring: GroundRing
var _badge: ModifierBadge
var _phase: float = 0.0
var _pulse_rate: float = 0.0
var _stopped: bool = false

class GroundRing extends Node2D:
	var points := PackedVector2Array()
	var accent := Color.WHITE
	func _draw() -> void:
		draw_polyline(points, Color(0.04, 0.06, 0.09, 0.8), 3.0)
		draw_polyline(points, accent, 1.0)

class ModifierBadge extends Node2D:
	var shield: bool = true
	var accent := Color.WHITE
	var highlight := Color.WHITE
	var shadow := Color.BLACK
	var _shield_points := PackedVector2Array([Vector2(-4, -5), Vector2(4, -5), Vector2(4, 0), Vector2(3, 2), Vector2(0, 5), Vector2(-3, 2), Vector2(-4, 0)])
	var _bolt_points := PackedVector2Array([Vector2(0, -5), Vector2(4, -5), Vector2(1, -1), Vector2(4, -1), Vector2(-2, 5), Vector2(-1, 1), Vector2(-4, 1)])
	func _draw() -> void:
		# Dark pixel frame keeps both silhouettes readable against stone and VFX.
		draw_rect(Rect2(-6, -7, 12, 14), Color(0.04, 0.05, 0.08, 0.9))
		draw_rect(Rect2(-5, -6, 10, 12), shadow)
		if shield:
			draw_colored_polygon(_shield_points, accent)
			draw_line(Vector2(-3, -4), Vector2(3, -4), highlight, 1.0)
			draw_line(Vector2(0, -2), Vector2(0, 2), highlight, 1.0)
		else:
			draw_colored_polygon(_bolt_points, accent)
			draw_line(Vector2(1, -4), Vector2(-2, 0), highlight, 1.0)

func _ready() -> void:
	_enemy = get_parent() as Node2D
	if _enemy == null or _enemy.get("is_elite") != true or _enemy.get("elite_modifier") not in ["FORTIFIED", "SWIFT"]:
		hide()
		set_process(false)
		return
	var fortified: bool = _enemy.get("elite_modifier") == "FORTIFIED"
	_pulse_rate = TAU / (2.8 if fortified else 1.6)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ring = GroundRing.new()
	_ring.name = "GroundRing"
	_ring.z_index = -1
	_ring.accent = FORTIFIED_PRIMARY if fortified else SWIFT_PRIMARY
	_badge = ModifierBadge.new()
	_badge.name = "ModifierBadge"
	_badge.z_index = 1
	_badge.shield = fortified
	_badge.accent = _ring.accent
	_badge.highlight = Color("ffe39a") if fortified else Color("b9f3ff")
	_badge.shadow = Color("91611e") if fortified else Color("216d9f")
	_place_geometry()
	add_child(_ring)
	add_child(_badge)
	_create_outline()
	visibility_changed.connect(refresh_animation)
	refresh_animation()

func _place_geometry() -> void:
	var radius := 9.0
	var sprite := _enemy.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	_badge.position = Vector2(0, -30)
	if sprite != null and sprite.sprite_frames != null:
		var animation: StringName = &"idle" if sprite.sprite_frames.has_animation(&"idle") else sprite.animation
		if sprite.sprite_frames.get_frame_count(animation) > 0:
			var texture := sprite.sprite_frames.get_frame_texture(animation, 0)
			if texture != null:
				if not _texture_bounds.has(texture):
					var image := texture.get_image()
					_texture_bounds[texture] = Rect2(image.get_used_rect()) if image != null else Rect2(Vector2.ZERO, texture.get_size())
				var bounds: Rect2 = _texture_bounds[texture]
				var origin := sprite.offset - (texture.get_size() * 0.5 if sprite.centered else Vector2.ZERO)
				var head := bounds.position + Vector2(bounds.size.x * 0.5, 0) + origin
				# Bat wings / weapons can rise above the idle silhouette. Reserve
				# headroom for every living animation, cached once per SpriteFrames.
				var tops := _living_animation_tops(sprite.sprite_frames)
				if is_finite(tops.x):
					head.y = (tops.x if sprite.centered else tops.y) + sprite.offset.y
				_badge.position = (sprite.transform * head + Vector2(0, -9)).round()
				radius = clampf(bounds.size.x * absf(sprite.scale.x) * 0.45, 7.0, 12.0)
	var feet := _enemy.get_node_or_null("CollisionShape2D") as Node2D
	_ring.position = (feet.position if feet != null else Vector2.ZERO) + Vector2(0, 3)
	for index in range(25):
		var angle := TAU * index / 24.0
		_ring.points.append(Vector2(cos(angle) * radius, sin(angle) * 3.0).round())

static func _living_animation_tops(frames: SpriteFrames) -> Vector2:
	if _animation_tops.has(frames):
		return _animation_tops[frames]
	var tops := Vector2(INF, INF)
	for animation in frames.get_animation_names():
		if animation == &"death":
			continue
		for index in range(frames.get_frame_count(animation)):
			var texture := frames.get_frame_texture(animation, index)
			if texture == null:
				continue
			var image := texture.get_image()
			if image == null:
				continue
			var bounds := image.get_used_rect()
			if bounds.has_area():
				tops.x = minf(tops.x, bounds.position.y - texture.get_height() * 0.5)
				tops.y = minf(tops.y, bounds.position.y)
	_animation_tops[frames] = tops
	return tops

## Called by BaseEnemy activation and inherited visibility changes, not polling.
func refresh_animation() -> void:
	set_process(not _stopped and is_instance_valid(_enemy) and _enemy.get("is_active") == true and is_visible_in_tree())
	if is_instance_valid(_outline):
		_outline.visible = not _stopped and is_visible_in_tree()
		if is_processing(): _sync_outline()

func stop() -> void:
	_stopped = true
	hide()
	set_process(false)
	if is_instance_valid(_outline): _outline.hide()

func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * _pulse_rate, TAU)
	_ring.modulate.a = 0.72 + 0.12 * sin(_phase)
	_sync_outline()

func _create_outline() -> void:
	_sprite = _enemy.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if _sprite == null or _sprite.sprite_frames == null: return
	# Bake each atlas region once, including padding outside its texture edges.
	# No atlas sampling shader, per-frame image creation or combat material writes.
	for animation in _sprite.sprite_frames.get_animation_names():
		for index in range(_sprite.sprite_frames.get_frame_count(animation)):
			_cache_outline(_sprite.sprite_frames.get_frame_texture(animation, index))
	_outline = Sprite2D.new()
	_outline.name = "EliteOutline"
	_outline.z_index = -1
	_outline.self_modulate = _ring.accent
	_outline.self_modulate.a = 0.85
	_sprite.add_child(_outline)
	_sprite.frame_changed.connect(_sync_outline)
	_sprite.animation_changed.connect(_sync_outline)
	_sync_outline()

static func _cache_outline(texture: Texture2D) -> void:
	if texture == null or _outline_frames.has(texture): return
	var image := texture.get_image()
	if image == null: return
	var size := image.get_size()
	var padded := Image.create(size.x + 2, size.y + 2, false, Image.FORMAT_RGBA8)
	padded.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i.ONE)
	var mask := BitMap.new()
	mask.create_from_image_alpha(padded, 0.5)
	mask.grow_mask(OUTLINE_PADDING, Rect2i(Vector2i.ZERO, padded.get_size()))
	var border := Image.create(size.x + 2, size.y + 2, false, Image.FORMAT_RGBA8)
	var used := padded.get_used_rect().grow(1).intersection(Rect2i(Vector2i.ZERO, padded.get_size()))
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if mask.get_bit(x, y) and padded.get_pixel(x, y).a <= 0.5:
				border.set_pixel(x, y, Color.WHITE)
	_outline_frames[texture] = ImageTexture.create_from_image(border)

func _sync_outline() -> void:
	if not is_instance_valid(_outline) or _sprite.sprite_frames == null: return
	var texture := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	_outline.texture = _outline_frames.get(texture)
	_outline.centered = _sprite.centered
	_outline.offset = _sprite.offset - (Vector2.ZERO if _sprite.centered else Vector2.ONE)
	_outline.flip_h = _sprite.flip_h
	_outline.flip_v = _sprite.flip_v

func _exit_tree() -> void:
	# The drawing child inherits the source sprite's transform/lighting/tint.
	# Also release it if only this component is removed during a preview.
	if is_instance_valid(_outline): _outline.queue_free()
