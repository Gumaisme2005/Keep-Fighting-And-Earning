extends Node2D
## "Chỗ tường bị mất" của đấu trường Skeleton King: một mảng tường Bắc ngay sau lưng King bị vỡ,
## để lộ khoảng tối phía sau (cùng màu nền đá gốc), mép vỡ lởm chởm và vài mẩu gạch vụn rơi trên sàn.
## Chỉ là hình vẽ: ô tường (và va chạm) vẫn nguyên, nên không ai đi lọt ra ngoài.
## Nếu hành lang đi vào phòng qua tường Bắc chạm phạm vi chỗ vỡ (kể cả góc tường hành lang),
## không vẽ chỗ tường mất để tường trên nối liền tới tường hành lang, không tạo 2 mảng đen hai bên lối vào.
## Là con của King (toạ độ cục bộ: King đặt ở giữa mép trên phòng, thấp hơn đường tường 1 ô).

const TILE := 16.0
const GAP_TILES := 14                 # bề rộng chỗ vỡ (ô); hai nắm đấm của King tì lên hai đầu tường còn lại
const VOID_COLOR := Color(0.012, 0.012, 0.018)   # = BedrockBackground của world.tscn
const SPILL_H := 22.0                 # bóng tối tràn xuống sàn ngay dưới chỗ vỡ (px)
const STONE := Color(0.36, 0.31, 0.38)
const STONE_LIGHT := Color(0.50, 0.44, 0.52)
## Mép vỡ: mỗi dải cao 2 px ăn sâu thêm bấy nhiêu px vào phần tường còn lại.
const BITE_LEFT: Array[int] = [6, 2, 8, 3, 5, 1, 7, 4]
const BITE_RIGHT: Array[int] = [3, 7, 1, 5, 8, 2, 6, 3]
## Gạch vụn trên hàng sàn đầu tiên: [x, y, cỡ]
const RUBBLE: Array = [[-118, -14, 3], [-108, -11, 4], [-99, -14, 2], [-90, -9, 3], [-34, -12, 2],
	[18, -10, 3], [88, -13, 2], [97, -9, 4], [107, -14, 3], [116, -11, 2]]

var wall_top := -2.0 * TILE           # đỉnh hàng tường Bắc (cục bộ)
var wall_bottom := -TILE              # đường tường / mép trên của sàn
## Mép trái (cục bộ) của các ô cửa trên tường Bắc: không phủ tối.
var open_columns: Array[float] = []

func _ready() -> void:
	name = "WallGap"
	var cols := dark_columns()
	var has_gap := not cols.is_empty()
	var spill := Spill.new()
	spill.name = "DarknessSpill"
	spill.z_index = -1
	spill.top = wall_bottom
	spill.columns = cols
	spill.visible = has_gap
	add_child(spill)
	var rubble := Rubble.new()
	rubble.name = "Rubble"
	rubble.z_index = -1               # nằm trên sàn, dưới nhân vật / pha lê
	rubble.visible = has_gap
	add_child(rubble)

func half_width() -> float:
	return GAP_TILES * TILE * 0.5

## Khoảng tường bị mất (toạ độ cục bộ của King).
func gap_rect() -> Rect2:
	return Rect2(-half_width(), wall_top, half_width() * 2.0, wall_bottom - wall_top)

## True khi lối vào hành lang phía Bắc (kèm 1 ô góc tường mỗi bên) giao với phạm vi mảng tường vỡ
## và phần mép vỡ BITE_LEFT / BITE_RIGHT.
func has_corridor_conflict() -> bool:
	if open_columns.is_empty():
		return false
	var hw := half_width()
	for c in open_columns:
		if c + 2.0 * TILE > -hw - TILE + 0.5 and c - TILE < hw + TILE - 0.5:
			return true
	return false

## True khi chỗ tường vỡ thực sự hiển thị (không bị hành lang phía Bắc cắt ngang).
func has_visible_gap() -> bool:
	return not dark_columns().is_empty()

## Mép trái (cục bộ) của từng ô tường bị mất, trừ ô cửa (rỗng nếu hành lang phía Bắc cắt ngang vùng vỡ).
func dark_columns() -> Array[float]:
	if has_corridor_conflict():
		return []
	var cols: Array[float] = []
	var x := -half_width()
	while x < half_width() - 0.5:
		var is_door := false
		for c in open_columns:
			if absf(c - x) < 0.5:
				is_door = true
		if not is_door:
			cols.append(x)
		x += TILE
	return cols

func _draw() -> void:
	var cols := dark_columns()
	if cols.is_empty():
		return
	for x in cols:
		draw_rect(Rect2(x, wall_top, TILE, wall_bottom - wall_top), VOID_COLOR)
	var hw := half_width()
	for i in range(BITE_LEFT.size()):
		var y := wall_top + i * 2.0
		draw_rect(Rect2(-hw - BITE_LEFT[i], y, BITE_LEFT[i], 2.0), VOID_COLOR)
		draw_rect(Rect2(hw, y, BITE_RIGHT[i], 2.0), VOID_COLOR)

## Bóng tối từ khoảng trống tràn xuống mép sàn (mờ dần), để chỗ tường mất nhìn rõ cả khi camera ở xa.
class Spill extends Node2D:
	var top := -16.0
	var columns: Array[float] = []
	func _draw() -> void:
		var steps := 8
		for i in range(steps):
			var a := 0.62 * (1.0 - float(i) / steps)
			for x in columns:
				draw_rect(Rect2(x, top + i * SPILL_H / steps, TILE, SPILL_H / steps), Color(VOID_COLOR, a))

class Rubble extends Node2D:
	func _draw() -> void:
		for r in RUBBLE:
			var s := float(r[2])
			draw_rect(Rect2(float(r[0]), float(r[1]), s, s), STONE)
			draw_rect(Rect2(float(r[0]), float(r[1]), s, 1.0), STONE_LIGHT)
