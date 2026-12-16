extends Node2D
## Nhân vật chỉ dùng trong cutscene (không đánh nhau, không va chạm): AnimatedSprite2D dựng từ các dải ảnh
## ngang (mỗi khung vuông frame_size x frame_size). Gốc toạ độ của node là chân nhân vật, nên đặt vị trí /
## cho đi bộ theo điểm đứng trên sàn. Ảnh gốc nhìn sang phải; face(-1) để quay sang trái.

var sprite: AnimatedSprite2D
var display_name := ""
var name_color := Color(0.55, 0.20, 0.16)
## Đỉnh đầu so với chân (px thế giới, âm = phía trên) - để bong bóng thoại chỉ đúng vào đầu.
var head_y := -48.0
var walking := false
var walk_speed := 64.0
var _path: Array[Vector2] = []
var _idle_anim := "idle"
var _walk_anim := "run"

## anims: { tên: [đường dẫn dải ảnh, số khung, fps, lặp?] }
func setup(actor_name: String, frame_size: int, anims: Dictionary, scale_factor: float = 1.0) -> void:
	display_name = actor_name
	sprite = AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.scale = Vector2(scale_factor, scale_factor)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var feet := float(frame_size)
	var top := 0.0
	for anim in anims:
		var info: Array = anims[anim]
		var tex: Texture2D = load(String(info[0]))
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(info[2]))
		frames.set_animation_loop(anim, bool(info[3]))
		for i in range(int(info[1])):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * frame_size, 0, frame_size, frame_size)
			atlas.filter_clip = true
			frames.add_frame(anim, atlas)
		if anim == _idle_anim and tex != null:
			var used := tex.get_image().get_region(Rect2i(0, 0, frame_size, frame_size)).get_used_rect()
			feet = float(used.end.y)
			top = float(used.position.y)
	sprite.sprite_frames = frames
	# chân (đáy phần hình thật của khung đứng) nằm đúng gốc toạ độ
	sprite.position = Vector2(0, -(feet - frame_size * 0.5) * scale_factor)
	head_y = -(feet - top) * scale_factor
	add_child(sprite)
	play(_idle_anim)

func play(anim: String) -> void:
	if sprite != null and sprite.sprite_frames.has_animation(anim) and (sprite.animation != anim or not sprite.is_playing()):
		sprite.play(anim)

## dir_x > 0: nhìn sang phải (hướng gốc của ảnh), < 0: sang trái.
func face(dir_x: float) -> void:
	if sprite != null and absf(dir_x) > 0.5:
		sprite.flip_h = dir_x < 0.0

func face_towards(other: Node2D) -> void:
	if is_instance_valid(other):
		face(other.global_position.x - global_position.x)

## Đi bộ lần lượt qua các điểm (toạ độ toàn cục); xong thì đứng yên.
func walk_path(points: Array[Vector2]) -> void:
	_path = points.duplicate()
	walking = not _path.is_empty()
	if walking:
		play(_walk_anim)

## Tới nơi ngay (khi người chơi bỏ qua cutscene).
func finish_walk() -> void:
	if not _path.is_empty():
		global_position = _path[-1]
	_path.clear()
	walking = false
	play(_idle_anim)

func _process(delta: float) -> void:
	if not walking:
		return
	var step := walk_speed * delta
	while step > 0.0 and not _path.is_empty():
		var to: Vector2 = _path[0] - global_position
		face(to.x)
		if to.length() <= step:
			global_position = _path[0]
			step -= to.length()
			_path.remove_at(0)
		else:
			global_position += to.normalized() * step
			step = 0.0
	if _path.is_empty():
		walking = false
		play(_idle_anim)
