extends Node
## Cutscene mở màn của Skeleton King (chạy mỗi lần bước vào đấu trường, ~7.8 giây, không bỏ qua):
##   1. Cổng đóng, HUD ẩn đi, nhân vật bị khoá điều khiển, tự bước thêm vài bước vào phòng; camera quay cận.
##      Lúc này tường Bắc vẫn còn nguyên. Nếu có lối đi vào phòng qua tường Bắc, lối đi đó tối dần rồi
##      bị bịt kín thành tường (skeleton_king_passage_seal.gd).
##   2. Mặt đất rung, một mảng tường Bắc sụp xuống (gạch rơi, bụi bốc lên), để lộ khoảng tối phía sau.
##   3. Nhân vật thắc mắc (bong bóng thoại) về mảng tường vừa sụp.
##   4. Mặt đất rung, hai đốm mắt hồng loé lên trong khoảng tối, King hiện dần rồi sáng rõ.
##   5. King đập tay xuống tường: rung mạnh, nhân vật giật mình lùi lại ("C-cái gì thế kia?!").
##   6. HUD hiện lại, trả quyền điều khiển, King thức dậy (pha lê, thanh máu, banner) và trận đấu bắt đầu.
##
## Mọi bước chạy theo _physics_process của King (step(delta) với delta vật lý cố định) và nhân vật bị tắt xử lý
## vật lý trong lúc cutscene, nên khung hình không được ghi / không bị đọc: Combat Replay vẫn khớp từng khung.

signal finished

const SpeechBubble = preload("res://Scene/UI/SpeechBubble.gd")
const CutsceneUtil = preload("res://Scene/Cutscene/CutsceneUtil.gd")

const LINE_WONDER := "Hả...? Sao bức tường tự dưng sụp mất một mảng thế kia?"
const LINE_SHOCK := "C-cái gì thế kia?!"

# Mốc thời gian (giây kể từ lúc cổng đóng)
const WALK_END := 0.6
const SEAL_AT := 0.65                # lối đi phía Bắc tối dần rồi bị bịt (xong sau PassageSeal.SEAL_TIME)
const BREAK_AT := 1.3                # mảng tường Bắc bắt đầu sụp (sụp hết sau WallGap.COLLAPSE_TIME)
const WONDER_AT := 2.1               # nhân vật hỏi về mảng tường vừa sụp
const WONDER_END := 3.9
const PULL_BACK_AT := 3.9            # camera lùi từ cảnh cận (nhân vật + chỗ tường sụp) ra toàn đấu trường
const PULL_BACK_TIME := 1.0
const RUMBLE_AT := 4.1
const EYES_AT := 4.5
const EMERGE_AT := 4.75
const EMERGE_END := 5.45
const LIGHT_END := 6.05
const SLAM_AT := 5.8                 # nắm đấm chạm tường ở khung 8 (~0.67 s sau)
const STEP_BACK_TIME := 0.35
const SHOCK_END := 7.6
const DURATION := 7.8

const WALK_IN := 24.0                 # px nhân vật tự bước thêm vào phòng
const STEP_BACK := 30.0               # px nhân vật lùi lại khi King đập tay
const ROOM_MARGIN := 14.0             # giữ nhân vật cách tường
const SILHOUETTE := Color(0.18, 0.15, 0.24)
const BAR_H := 30.0

var king: Node2D
var hero: Node2D
var time := 0.0
var done := false
var bubble: Control
var layer: CanvasLayer
var eyes: Node2D
var _bars: Array[ColorRect] = []
var _fired: Dictionary = {}
var _hero_from := Vector2.ZERO
var _hero_walk_to := Vector2.ZERO
var _hero_back_from := Vector2.ZERO
var _hero_back_to := Vector2.ZERO
var _back_start := -1.0
var _hero_state: Dictionary = {}
var _hidden_ui: Array[Dictionary] = []   # HUD bị ẩn trong lúc cutscene: {ref, visible, unhandled}

func _init(boss: Node2D, player: Node2D) -> void:
	name = "SkeletonKingIntro"
	king = boss
	hero = player
	# _process chỉ để ẩn lớp phủ khi tạm dừng; dòng thời gian chạy theo step() trong vật lý của King
	process_mode = Node.PROCESS_MODE_ALWAYS

## Một bước của cutscene; trả về true khi đã xong.
func step(delta: float) -> bool:
	if done:
		return true
	if time == 0.0:
		_begin()
	time += delta
	_step_hero()
	if _once("seal", SEAL_AT):
		king.seal_top_passage()
	if _once("break", BREAK_AT):
		king.break_wall()
		_sfx("hit", 0.45, 0.5)
		_sfx("portal", 0.45, 0.5)
	if _once("wonder", WONDER_AT):
		bubble.say(LINE_WONDER)
	if _once("wonder_end", WONDER_END):
		bubble.hide_bubble()
	if _once("pull_back", PULL_BACK_AT):
		king.intro_camera_to_arena(PULL_BACK_TIME)
	if _once("rumble", RUMBLE_AT):
		king.shake_left = 0.7
		_sfx("portal", 0.5, 0.55)
	if _once("eyes", EYES_AT) and is_instance_valid(eyes):
		eyes.visible = true
	_step_king_reveal()
	if _once("slam", SLAM_AT):
		king.play_intro_slam()
	if _once("shock_end", SHOCK_END):
		bubble.hide_bubble()
	if time >= DURATION:
		_finish()
		return true
	return false

## King gọi khi nắm đấm chạm tường (khung va chạm của đòn đập): rung mạnh + nhân vật lùi lại.
func on_slam_impact() -> void:
	if done or _fired.has("impact"):
		return
	_fired["impact"] = true
	king.shake_left = 0.45
	_sfx("hit", 0.55, 0.6)
	if is_instance_valid(hero):
		_hero_back_from = hero.global_position
		_hero_back_to = _clamp_to_room(hero.global_position + _away_from_king() * STEP_BACK)
		_back_start = time
		_play_hero_anim(["walk", "run"])
	bubble.say(LINE_SHOCK)

func _once(key: String, at: float) -> bool:
	if time < at or _fired.has(key):
		return false
	_fired[key] = true
	return true

func _begin() -> void:
	_freeze_hero()
	_hide_hud()
	layer = CanvasLayer.new()
	layer.name = "SkeletonKingIntroLayer"
	layer.layer = 2
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		if not top:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
		layer.add_child(bar)
		_bars.append(bar)
	_set_bars(0.0)
	bubble = SpeechBubble.new()
	bubble.name = "SpeechBubble"
	bubble.target = hero
	bubble.head_offset = _head_offset()
	layer.add_child(bubble)
	eyes = EyeGlow.new()
	eyes.visible = false
	eyes.position = king.get_eye_local_center()
	eyes.spread = king.get_eye_spread()
	king.add_child(eyes)
	if is_instance_valid(hero):
		_hero_from = hero.global_position
		_hero_walk_to = _clamp_to_room(hero.global_position + _toward_room_center() * WALK_IN)
		_play_hero_anim(["walk", "run"])
		king.setup_intro_camera(_hero_walk_to)

func _process(_delta: float) -> void:
	# chữ / thanh đen là lớp phủ màn hình: ẩn khi game tạm dừng để không đè lên menu tạm dừng
	if is_instance_valid(layer):
		layer.visible = not get_tree().paused
	if not done:
		_set_bars(clampf(time / 0.4, 0.0, 1.0) * clampf((DURATION - time) / 0.4, 0.0, 1.0))

func _set_bars(t: float) -> void:
	if _bars.size() < 2:
		return
	var h := roundf(BAR_H * t)
	_bars[0].offset_top = 0.0
	_bars[0].offset_bottom = h
	_bars[1].offset_top = -h
	_bars[1].offset_bottom = 0.0

func _step_hero() -> void:
	if not is_instance_valid(hero):
		return
	if time <= WALK_END + 0.001:
		var t: float = ease(clampf(time / WALK_END, 0.0, 1.0), -1.6)
		hero.global_position = _hero_from.lerp(_hero_walk_to, t)
		if time >= WALK_END:
			_play_hero_anim(["idle", "ready"])
	elif _back_start >= 0.0:
		var t: float = clampf((time - _back_start) / STEP_BACK_TIME, 0.0, 1.0)
		hero.global_position = _hero_back_from.lerp(_hero_back_to, ease(t, 0.4))
		if t >= 1.0:
			_back_start = -1.0
			_play_hero_anim(["idle", "ready"])
	_face_king()

func _step_king_reveal() -> void:
	var spr: CanvasItem = king.sprite
	if spr == null:
		return
	if time < EMERGE_AT:
		spr.modulate = Color(SILHOUETTE, 0.0)
	elif time < EMERGE_END:
		spr.modulate = Color(SILHOUETTE, clampf((time - EMERGE_AT) / (EMERGE_END - EMERGE_AT), 0.0, 1.0))
	elif time < LIGHT_END:
		var t := clampf((time - EMERGE_END) / (LIGHT_END - EMERGE_END), 0.0, 1.0)
		spr.modulate = SILHOUETTE.lerp(Color.WHITE, t)
		if _once("light", EMERGE_END):
			king.setup_intro_light()
	else:
		spr.modulate = Color.WHITE
	if is_instance_valid(eyes):
		# mắt sáng dần trong bóng tối rồi chìm vào gương mặt khi King hiện rõ
		var a := clampf((time - EYES_AT) / 0.35, 0.0, 1.0) * (1.0 - clampf((time - EMERGE_END) / 0.4, 0.0, 1.0))
		eyes.modulate.a = a

func _finish() -> void:
	done = true
	if is_instance_valid(king) and king.sprite != null:
		king.sprite.modulate = Color.WHITE
	if is_instance_valid(king) and is_instance_valid(king.wall_gap) and not king.wall_gap.is_broken():
		king.break_wall_now()
	if is_instance_valid(eyes):
		eyes.queue_free()
	if is_instance_valid(bubble):
		bubble.hide_bubble()
	_set_bars(0.0)
	if is_instance_valid(layer):
		layer.queue_free()
	_restore_hud()
	_unfreeze_hero()
	finished.emit()

## Dọn dẹp nếu King / đấu trường bị xoá giữa chừng (đổi scene, chết...): luôn trả quyền điều khiển.
func _exit_tree() -> void:
	if not done:
		done = true
		_restore_hud()
		_unfreeze_hero()

# ------------------------------------------------------------------ HUD
## Ẩn toàn bộ HUD trong lúc cutscene (xem CutsceneUtil); menu tạm dừng nằm ở lớp khác nên vẫn dùng được.
func _hide_hud() -> void:
	_hidden_ui = CutsceneUtil.hide_hud(get_tree(), hero, layer)

func _restore_hud() -> void:
	CutsceneUtil.restore_hud(_hidden_ui)

# ------------------------------------------------------------------ hero
func _freeze_hero() -> void:
	if not is_instance_valid(hero):
		return
	_hero_state = {
		"physics": hero.is_physics_processing(),
		"input": hero.is_processing_input(),
		"unhandled": hero.is_processing_unhandled_input(),
	}
	hero.set_physics_process(false)
	hero.set_process_input(false)
	hero.set_process_unhandled_input(false)
	if "velocity" in hero:
		hero.velocity = Vector2.ZERO
	if hero.has_method("clear_training_input"):
		hero.clear_training_input()
	hero.set_meta("_cutscene_locked", true)

func _unfreeze_hero() -> void:
	if not is_instance_valid(hero) or _hero_state.is_empty():
		return
	hero.set_physics_process(bool(_hero_state.physics))
	hero.set_process_input(bool(_hero_state.input))
	hero.set_process_unhandled_input(bool(_hero_state.unhandled))
	if hero.has_method("clear_training_input"):
		hero.clear_training_input()
	if hero.has_meta("_cutscene_locked"):
		hero.remove_meta("_cutscene_locked")
	_hero_state = {}

func _hero_sprite() -> AnimatedSprite2D:
	if not is_instance_valid(hero):
		return null
	var spr = hero.get("animated_sprite")
	return spr if spr is AnimatedSprite2D else hero.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

func _play_hero_anim(names: Array) -> void:
	var spr := _hero_sprite()
	if spr == null or spr.sprite_frames == null:
		return
	for n in names:
		if spr.sprite_frames.has_animation(n):
			if spr.animation != n or not spr.is_playing():
				spr.play(n)
			return

func _face_king() -> void:
	var spr := _hero_sprite()
	if spr != null and is_instance_valid(king):
		var dx: float = king.global_position.x - hero.global_position.x
		if absf(dx) > 2.0:
			spr.flip_h = dx < 0.0

## Điểm trên đỉnh đầu nhân vật (tương đối với nhân vật) theo phần hình thật của khung đứng yên
## (không lấy khung đang chạy: vd. Yugi vừa xuống tầng còn đang ở hoạt ảnh "intro" khung lớn).
func _head_offset() -> Vector2:
	var spr := _hero_sprite()
	if spr == null or spr.sprite_frames == null:
		return Vector2(0, -32)
	var anim: StringName = spr.animation
	for n in ["idle", "ready", "walk", "run"]:
		if spr.sprite_frames.has_animation(n) and spr.sprite_frames.get_frame_count(n) > 0:
			anim = n
			break
	var tex: Texture2D = spr.sprite_frames.get_frame_texture(anim, 0)
	if tex == null:
		return Vector2(0, -32)
	# Ảnh của AtlasTexture chỉ là vùng region (không kèm margin): cộng lại margin để về toạ độ khung
	var top_in_tex := 0.0
	var img := tex.get_image()
	if img != null and not img.get_used_rect().has_area():
		return Vector2(0, -32)
	if img != null:
		top_in_tex = float(img.get_used_rect().position.y)
		if tex is AtlasTexture:
			top_in_tex += (tex as AtlasTexture).margin.position.y
	var top_local := top_in_tex + spr.offset.y - (tex.get_size().y * 0.5 if spr.centered else 0.0)
	var top: Vector2 = spr.get_global_transform() * Vector2(0, top_local)
	return Vector2(0, clampf(top.y - hero.global_position.y - 4.0, -72.0, -16.0))

func _room_rect_px() -> Rect2:
	var r: Rect2i = king.room_rect
	var rect := Rect2(Vector2(r.position) * 16.0, Vector2(r.size) * 16.0).grow(-ROOM_MARGIN)
	if is_instance_valid(king.tilemap):
		rect.position = king.tilemap.to_global(rect.position)
	return rect

func _clamp_to_room(p: Vector2) -> Vector2:
	var r := _room_rect_px()
	return p.clamp(r.position, r.end)

func _toward_room_center() -> Vector2:
	var d := _room_rect_px().get_center() - hero.global_position
	return d.normalized() if d.length() > 1.0 else Vector2.ZERO

func _away_from_king() -> Vector2:
	var d: Vector2 = hero.global_position - king.global_position
	return d.normalized() if d.length() > 1.0 else Vector2.DOWN

func _sfx(key: String, lo: float, hi: float) -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx(key, lo, hi)

## Hai đốm mắt hồng phát sáng trong bóng tối (không bị ánh sáng hầm ngục làm tối).
class EyeGlow extends Node2D:
	var spread := 14.0
	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
		z_index = 2
	func _draw() -> void:
		for sx in [-1.0, 1.0]:
			var c := Vector2(sx * spread, 0)
			draw_circle(c, 7.0, Color(1.0, 0.25, 0.65, 0.18))
			draw_circle(c, 4.0, Color(1.0, 0.35, 0.75, 0.45))
			draw_circle(c, 1.8, Color(1.0, 0.85, 0.95, 1.0))
