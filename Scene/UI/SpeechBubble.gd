extends Control
## Bong bóng thoại kiểu pixel-art đi theo một nhân vật trong thế giới (dùng cho cutscene).
## Vẽ trong toạ độ màn hình (đặt trong một CanvasLayer) nên chữ luôn sắc nét dù camera zoom thế nào:
## khung trắng, viền xanh đậm, góc vát 1 "pixel", dải bóng tím nhạt ở đáy / mép phải, đuôi bậc thang chỉ xuống đầu nhân vật.
## Chữ hiện dần (gõ chữ); khung tính theo cả câu nên không co giãn khi đang gõ.
## Tuỳ chọn: thought = bong bóng suy nghĩ (đuôi là các chấm tròn pixel, chữ nghiêng màu nhạt hơn),
## speaker = thẻ tên nhỏ ở góc trên trái, show_continue = tam giác nhấp nháy khi đã gõ xong (chờ bấm sang câu).

const UITheme = preload("res://Scene/UI/UITheme.gd")

const P := 3                      # 1 "pixel" của khung = 3 px màn hình
const PAD := Vector2i(4, 2)       # lề chữ (đơn vị P)
const TAIL_FROM_EDGE := 3         # đuôi cách mép khung (đơn vị P)
const TAIL_H := 4                 # chiều cao đuôi (đơn vị P)
const MAX_TEXT_W := 300.0
const FONT_SIZE := 16
const CHARS_PER_SEC := 36.0
const COLOR_OUTLINE := Color(0.11, 0.12, 0.24)
const COLOR_FILL := Color(0.99, 0.99, 1.0)
const COLOR_SHADE := Color(0.74, 0.78, 0.93)
const COLOR_THOUGHT_TEXT := Color(0.30, 0.32, 0.48)
const NAME_FONT_SIZE := 12

var target: Node2D = null
## Điểm trên đầu nhân vật (toạ độ thế giới, tương đối với target) mà đuôi bong bóng chỉ vào.
var head_offset := Vector2(0, -32)
var label: Label
var mirrored := false             # đuôi ở mép phải khi bong bóng sát cạnh phải màn hình
var thought := false              # bong bóng suy nghĩ
var speaker := ""                 # tên trên thẻ ("" = không có thẻ)
var speaker_color := Color(0.55, 0.20, 0.16)
var show_continue := false        # tam giác "bấm để tiếp" khi đã gõ xong
var _blink := 0.0
var _body := Vector2i.ZERO        # kích thước khung (đơn vị P)
var _typed := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	label = Label.new()
	label.name = "Text"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", UITheme.FONT_BODY_BOLD)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", COLOR_OUTLINE)
	label.add_theme_constant_override("line_spacing", 0)
	add_child(label)

## Hiện câu thoại mới (gõ dần từ đầu).
func say(text: String) -> void:
	label.add_theme_color_override("font_color", COLOR_THOUGHT_TEXT if thought else COLOR_OUTLINE)
	label.text = text
	label.visible_characters = 0
	_typed = 0.0
	var font: Font = UITheme.FONT_BODY_BOLD
	var one_line := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var w := minf(ceilf(one_line) + 2.0, MAX_TEXT_W)
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, FONT_SIZE).y
	_body = Vector2i(ceili(w / P) + PAD.x * 2, ceili(h / P) + PAD.y * 2)
	if not speaker.is_empty():
		var name_w := UITheme.FONT_BODY_BOLD.get_string_size(speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
		_body.x = maxi(_body.x, ceili((name_w + 16.0) / P) + 4)
	label.position = Vector2(PAD * P)
	label.size = Vector2(w, h)
	size = Vector2(_body.x * P, (_body.y + _tail_h()) * P)
	visible = true
	_follow()
	queue_redraw()

func hide_bubble() -> void:
	visible = false

## Đã gõ xong cả câu chưa.
func is_fully_typed() -> bool:
	return label.visible_characters < 0 or label.visible_characters >= label.get_total_character_count()

## Hiện ngay toàn bộ câu (bấm lần đầu khi chữ còn đang gõ).
func complete_typing() -> void:
	label.visible_characters = -1
	queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	if not is_fully_typed():
		_typed += delta * CHARS_PER_SEC
		label.visible_characters = mini(int(_typed), label.get_total_character_count())
		if is_fully_typed():
			queue_redraw()
	elif show_continue:
		_blink += delta
		queue_redraw()
	_follow()

## Đặt bong bóng sao cho đầu đuôi chạm điểm trên đầu nhân vật (theo camera hiện tại), kẹp trong màn hình.
func _follow() -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var view := get_viewport_rect().size
	var head: Vector2 = target.get_viewport().get_canvas_transform() * (target.global_position + head_offset)
	var want_mirror := head.x + size.x - TAIL_FROM_EDGE * P > view.x - 8.0
	if want_mirror != mirrored:
		mirrored = want_mirror
		queue_redraw()
	var tip_x := float(_tail_x() * P) + P * 0.5
	var pos := head - Vector2(tip_x, size.y)
	pos.x = clampf(pos.x, 8.0, maxf(8.0, view.x - size.x - 8.0))
	pos.y = maxf(pos.y, 8.0)
	position = pos.round()

func _tail_h() -> int:
	return TAIL_H + 3 if thought else TAIL_H

func _tail_x() -> int:
	return _body.x - TAIL_FROM_EDGE - 1 if mirrored else TAIL_FROM_EDGE

func _px(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x * P, y * P, w * P, h * P), color)

func _draw() -> void:
	if _body == Vector2i.ZERO:
		return
	var w := _body.x
	var h := _body.y
	if thought:
		_draw_thought(w, h)
	else:
		_draw_speech(w, h)
	if not speaker.is_empty():
		_draw_name_tab()
	if show_continue and is_fully_typed() and fmod(_blink, 0.8) < 0.5:
		# tam giác nhỏ trỏ xuống ở góc dưới phải: bấm để sang câu
		var cx := w - 4
		_px(cx - 1, h - 4, 3, 1, COLOR_OUTLINE)
		_px(cx, h - 3, 1, 1, COLOR_OUTLINE)

## Bong bóng suy nghĩ: khung bo tròn hơn (vát 2 pixel), đuôi là 3 chấm tròn nhỏ dần về phía đầu nhân vật.
func _draw_thought(w: int, h: int) -> void:
	_px(2, 0, w - 4, 1, COLOR_OUTLINE)
	_px(2, h - 1, w - 4, 1, COLOR_OUTLINE)
	_px(0, 2, 1, h - 4, COLOR_OUTLINE)
	_px(w - 1, 2, 1, h - 4, COLOR_OUTLINE)
	_px(1, 1, 1, 1, COLOR_OUTLINE)
	_px(w - 2, 1, 1, 1, COLOR_OUTLINE)
	_px(1, h - 2, 1, 1, COLOR_OUTLINE)
	_px(w - 2, h - 2, 1, 1, COLOR_OUTLINE)
	_px(2, 1, w - 4, h - 2, COLOR_FILL)
	_px(1, 2, w - 2, h - 4, COLOR_FILL)
	_px(2, h - 2, w - 4, 1, COLOR_SHADE)
	_px(w - 2, 2, 1, h - 4, COLOR_SHADE)
	var tx := _tail_x()
	# chấm lớn (viền + lõi trắng) sát khung, chấm vừa, rồi chấm nhỏ ở gần đầu nhân vật
	var big_x := tx - 3 if mirrored else tx + 1
	_px(big_x, h + 1, 4, 3, COLOR_OUTLINE)
	_px(big_x + 1, h + 1, 2, 2, COLOR_FILL)
	_px(tx, h + 4, 2, 2, COLOR_OUTLINE)
	_px(tx, h + 6, 1, 1, COLOR_OUTLINE)

## Thẻ tên nhỏ đè lên mép trên khung, góc trái.
func _draw_name_tab() -> void:
	var font: Font = UITheme.FONT_BODY_BOLD
	var tw := font.get_string_size(speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x
	var rect := Rect2(2 * P, -5 * P, ceilf((tw + 12.0) / P) * P, 6 * P)
	draw_rect(rect.grow(P), COLOR_OUTLINE)
	draw_rect(rect, speaker_color)
	draw_string(font, Vector2(rect.position.x + 6.0, rect.end.y - 4.0), speaker, HORIZONTAL_ALIGNMENT_LEFT, -1,
		NAME_FONT_SIZE, Color(1.0, 0.97, 0.9))

func _draw_speech(w: int, h: int) -> void:
	# viền (góc vát 1 pixel) + nền
	_px(1, 0, w - 2, 1, COLOR_OUTLINE)
	_px(1, h - 1, w - 2, 1, COLOR_OUTLINE)
	_px(0, 1, 1, h - 2, COLOR_OUTLINE)
	_px(w - 1, 1, 1, h - 2, COLOR_OUTLINE)
	_px(1, 1, w - 2, h - 2, COLOR_FILL)
	# bóng tím nhạt ở đáy và mép phải bên trong
	_px(1, h - 2, w - 2, 1, COLOR_SHADE)
	_px(w - 2, 1, 1, h - 2, COLOR_SHADE)
	# đuôi bậc thang: một cạnh thẳng đứng, một cạnh chéo, nối liền với đáy khung
	var tx := _tail_x()
	var d := -1 if mirrored else 1    # hướng cạnh chéo
	_px(tx + d, h - 1, 1, 1, COLOR_FILL)
	_px(tx + 2 * d, h - 1, 1, 1, COLOR_FILL)
	for row in range(TAIL_H):
		var inner := 2 - row          # số ô nền trong đuôi ở hàng này
		_px(tx, h + row, 1, 1, COLOR_OUTLINE)
		for k in range(maxi(inner, 0)):
			_px(tx + (k + 1) * d, h + row, 1, 1, COLOR_FILL)
		if row < TAIL_H - 1:
			_px(tx + (maxi(inner, 0) + 1) * d, h + row, 1, 1, COLOR_OUTLINE)
