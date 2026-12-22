extends Node2D
## "Chỗ tường bị mất" của đấu trường Skeleton King: một mảng tường Bắc ngay sau lưng King bị vỡ,
## để lộ khoảng tối phía sau (cùng màu nền đá gốc), mép vỡ lởm chởm và vài mẩu gạch vụn rơi trên sàn.
## Chỉ là hình vẽ: ô tường (và va chạm) vẫn nguyên, nên không ai đi lọt ra ngoài.
## Nếu hành lang đi vào phòng qua tường Bắc ngay chỗ này, các ô cửa đó được để nguyên (không phủ tối).
## Là con của King (toạ độ cục bộ: King đặt ở giữa mép trên phòng, thấp hơn đường tường 1 ô).
##
## Khi có cutscene mở màn, tường còn nguyên cho tới lúc người chơi vào phòng (start_intact): cutscene gọi
## collapse(), mảng tường sụp từ giữa ra hai bên trong COLLAPSE_TIME giây, gạch rơi xuống sàn thành gạch vụn,
## bụi bốc lên. Mọi thứ chạy theo step(delta) do King gọi trong _physics_process (không Tween / Timer),
## nên Combat Replay vẫn khớp từng khung.

const TILE := 16.0
const GAP_TILES := 14                 # bề rộng chỗ vỡ (ô); hai nắm đấm của King tì lên hai đầu tường còn lại
const VOID_COLOR := Color(0.012, 0.012, 0.018)   # = BedrockBackground của world.tscn
const SPILL_H := 22.0                 # bóng tối tràn xuống sàn ngay dưới chỗ vỡ (px)
const STONE := Color(0.36, 0.31, 0.38)
const STONE_LIGHT := Color(0.50, 0.44, 0.52)
const DUST := Color(0.55, 0.50, 0.56)
## Mép vỡ: mỗi dải cao 2 px ăn sâu thêm bấy nhiêu px vào phần tường còn lại.
const BITE_LEFT: Array[int] = [6, 2, 8, 3, 5, 1, 7, 4]
const BITE_RIGHT: Array[int] = [3, 7, 1, 5, 8, 2, 6, 3]
## Gạch vụn trên hàng sàn đầu tiên: [x, y, cỡ]
const RUBBLE: Array = [[-118, -14, 3], [-108, -11, 4], [-99, -14, 2], [-90, -9, 3], [-34, -12, 2],
	[18, -10, 3], [88, -13, 2], [97, -9, 4], [107, -14, 3], [116, -11, 2]]
const COLLAPSE_TIME := 0.6            # giây để cả mảng tường sụp hết (từ giữa ra hai bên)
const CHUNK_GRAVITY := 520.0
const DUST_TIME := 0.9

var wall_top := -2.0 * TILE           # đỉnh hàng tường Bắc (cục bộ)
var wall_bottom := -TILE              # đường tường / mép trên của sàn
## Mép trái (cục bộ) của các ô cửa trên tường Bắc: không phủ tối.
var open_columns: Array[float] = []
## true: tường còn nguyên lúc đầu (chờ cutscene gọi collapse()).
var start_intact := false
## 0 = tường còn nguyên, 1 = đã vỡ hẳn.
var broken := 1.0
var collapsing := false
var collapse_time := 0.0
## Mảnh gạch đang rơi: {pos, vel, size, landed_y}
var chunks: Array[Dictionary] = []
var _spawned_columns: Dictionary = {}
var spill: Node2D
var rubble: Node2D

func _ready() -> void:
	name = "WallGap"
	spill = Spill.new()
	spill.name = "DarknessSpill"
	spill.z_index = -1
	spill.top = wall_bottom
	spill.columns = dark_columns()
	add_child(spill)
	rubble = Rubble.new()
	rubble.name = "Rubble"
	rubble.z_index = -1               # nằm trên sàn, dưới nhân vật / pha lê
	add_child(rubble)
	if start_intact:
		set_intact()

func half_width() -> float:
	return GAP_TILES * TILE * 0.5

## Khoảng tường bị mất (toạ độ cục bộ của King).
func gap_rect() -> Rect2:
	return Rect2(-half_width(), wall_top, half_width() * 2.0, wall_bottom - wall_top)

## Mép trái (cục bộ) của từng ô tường bị mất, trừ ô cửa.
func dark_columns() -> Array[float]:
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

## Đổi danh sách ô cửa (vd. lối đi phía Bắc vừa bị bịt thì chỗ vỡ phủ cả chỗ cửa cũ).
func set_open_columns(cols: Array[float]) -> void:
	open_columns = cols
	if is_instance_valid(spill):
		spill.columns = dark_columns()
	_refresh()

func is_broken() -> bool:
	return broken >= 1.0 and not collapsing

## Tường còn nguyên: không vẽ khoảng tối, bóng tràn hay gạch vụn (ô tường thật bên dưới hiện ra).
func set_intact() -> void:
	broken = 0.0
	collapsing = false
	collapse_time = 0.0
	chunks.clear()
	_spawned_columns.clear()
	_refresh()

## Bắt đầu sụp: mảng tường vỡ dần từ giữa ra hai bên, gạch rơi xuống sàn.
func collapse() -> void:
	if collapsing or broken >= 1.0:
		return
	collapsing = true
	collapse_time = 0.0
	_refresh()

## Vỡ hẳn ngay (vd. cutscene bị bỏ qua / dừng giữa chừng).
func finish_collapse() -> void:
	broken = 1.0
	collapsing = false
	chunks.clear()
	_refresh()

## King gọi mỗi khung vật lý.
func step(delta: float) -> void:
	if not collapsing:
		return
	collapse_time += delta
	broken = clampf(collapse_time / COLLAPSE_TIME, 0.0, 1.0)
	# ô nào vừa sụp thì thả 2 mảng gạch từ chỗ đó
	for x in dark_columns():
		if _column_gone(x) and not _spawned_columns.has(x):
			_spawned_columns[x] = true
			_spawn_chunks(x)
	for c in chunks:
		var p: Vector2 = c["pos"]
		var v: Vector2 = c["vel"]
		var floor_y: float = c["landed_y"]
		if p.y < floor_y or v.y < 0.0:
			v.y += CHUNK_GRAVITY * delta
			p += v * delta
			if p.y >= floor_y and v.y > 0.0:
				p.y = floor_y
				v = Vector2.ZERO
			c["pos"] = p
			c["vel"] = v
	if collapse_time >= COLLAPSE_TIME + DUST_TIME:
		collapsing = false
		chunks.clear()
	_refresh()

## Ô ở xa tâm hơn thì sụp sau (thứ tự 0..GAP_TILES/2 tính từ giữa).
func _column_gone(x: float) -> bool:
	var order := absf(x + TILE * 0.5) / half_width()        # 0 ở giữa, ~1 ở hai mép
	return broken >= 1.0 or broken > order * 0.85

func _spawn_chunks(x: float) -> void:
	var k := int(absf(x) / TILE)
	for j in range(2):
		# thông số cố định theo vị trí ô (không dùng RNG) để lần chạy lại giống hệt
		var jitter := float((k * 7 + j * 5) % 9) - 4.0
		chunks.append({
			"pos": Vector2(x + 4.0 + j * 7.0, wall_top + 4.0 + j * 5.0),
			"vel": Vector2(jitter * 6.0, -30.0 - j * 25.0),
			"size": 3.0 + float((k + j) % 3),
			"landed_y": -14.0 + float((k * 3 + j * 4) % 6),
		})

func _refresh() -> void:
	queue_redraw()
	if is_instance_valid(spill):
		spill.amount = broken
		spill.queue_redraw()
	if is_instance_valid(rubble):
		rubble.visible = broken >= 1.0
		rubble.queue_redraw()

func _draw() -> void:
	if broken <= 0.0:
		return
	for x in dark_columns():
		if _column_gone(x):
			draw_rect(Rect2(x, wall_top, TILE, wall_bottom - wall_top), VOID_COLOR)
	if broken >= 1.0:
		var hw := half_width()
		for i in range(BITE_LEFT.size()):
			var y := wall_top + i * 2.0
			draw_rect(Rect2(-hw - BITE_LEFT[i], y, BITE_LEFT[i], 2.0), VOID_COLOR)
			draw_rect(Rect2(hw, y, BITE_RIGHT[i], 2.0), VOID_COLOR)
	for c in chunks:
		var s: float = c["size"]
		var p: Vector2 = c["pos"]
		draw_rect(Rect2(p, Vector2(s, s)), STONE)
		draw_rect(Rect2(p, Vector2(s, 1.0)), STONE_LIGHT)
	if collapsing:
		# bụi bốc lên từ chân tường (trên sàn, ngay dưới chỗ vỡ) rồi tan dần
		var t := clampf(collapse_time / (COLLAPSE_TIME + DUST_TIME), 0.0, 1.0)
		var a := 0.32 * (1.0 - t) * (1.0 - t)
		for x in dark_columns():
			if _column_gone(x):
				var k := int(absf(x) / TILE)
				for j in range(3):
					var ox := 3.0 + 5.0 * j + float((k + j) % 3)
					var r := 2.5 + 4.0 * t + float((k * 2 + j) % 3)
					var y := wall_bottom + 3.0 - 7.0 * t - float(j % 2) * 2.0
					draw_circle(Vector2(x + ox, y), r, Color(DUST, a))

## Bóng tối từ khoảng trống tràn xuống mép sàn (mờ dần), để chỗ tường mất nhìn rõ cả khi camera ở xa.
class Spill extends Node2D:
	var top := -16.0
	var columns: Array[float] = []
	var amount := 1.0
	func _draw() -> void:
		if amount <= 0.0:
			return
		var steps := 8
		for i in range(steps):
			var a := 0.62 * (1.0 - float(i) / steps) * amount
			for x in columns:
				draw_rect(Rect2(x, top + i * SPILL_H / steps, TILE, SPILL_H / steps), Color(VOID_COLOR, a))

class Rubble extends Node2D:
	func _draw() -> void:
		for r in RUBBLE:
			var s := float(r[2])
			draw_rect(Rect2(float(r[0]), float(r[1]), s, s), STONE)
			draw_rect(Rect2(float(r[0]), float(r[1]), s, 1.0), STONE_LIGHT)
