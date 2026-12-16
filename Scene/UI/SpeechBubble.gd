extends Control
## Bong bóng thoại kiểu pixel-art đi theo một nhân vật trong thế giới (dùng cho cutscene).
## Vẽ trong toạ độ màn hình (đặt trong một CanvasLayer) nên chữ luôn sắc nét dù camera zoom thế nào:
## khung trắng, viền xanh đậm, góc vát 1 "pixel", dải bóng tím nhạt ở đáy / mép phải, đuôi bậc thang chỉ xuống đầu nhân vật.
## Chữ hiện dần (gõ chữ); khung tính theo cả câu nên không co giãn khi đang gõ.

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

var target: Node2D = null
## Điểm trên đầu nhân vật (toạ độ thế giới, tương đối với target) mà đuôi bong bóng chỉ vào.
var head_offset := Vector2(0, -32)
var label: Label
var mirrored := false             # đuôi ở mép phải khi bong bóng sát cạnh phải màn hình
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
	label.text = text
	label.visible_characters = 0
	_typed = 0.0
	var font: Font = UITheme.FONT_BODY_BOLD
	var one_line := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var w := minf(ceilf(one_line) + 2.0, MAX_TEXT_W)
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, FONT_SIZE).y
	_body = Vector2i(ceili(w / P) + PAD.x * 2, ceili(h / P) + PAD.y * 2)
	label.position = Vector2(PAD * P)
	label.size = Vector2(w, h)
	size = Vector2(_body.x * P, (_body.y + TAIL_H) * P)
	visible = true
	_follow()
	queue_redraw()

func hide_bubble() -> void:
	visible = false

## Đã gõ xong cả câu chưa.
func is_fully_typed() -> bool:
	return label.visible_characters < 0 or label.visible_characters >= label.get_total_character_count()

func _process(delta: float) -> void:
	if not visible:
		return
	if not is_fully_typed():
		_typed += delta * CHARS_PER_SEC
		label.visible_characters = mini(int(_typed), label.get_total_character_count())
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

func _tail_x() -> int:
	return _body.x - TAIL_FROM_EDGE - 1 if mirrored else TAIL_FROM_EDGE

func _px(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x * P, y * P, w * P, h * P), color)

func _draw() -> void:
	if _body == Vector2i.ZERO:
		return
	var w := _body.x
	var h := _body.y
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
