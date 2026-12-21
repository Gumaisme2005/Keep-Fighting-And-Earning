extends Node2D
## Bịt lối đi phía Bắc của đấu trường Skeleton King trong cutscene mở màn (trước khi tường sụp).
## Hành lang đi vào phòng qua tường Bắc nằm đúng giữa chỗ tường sẽ vỡ, nên trước khi phá tường:
##   1. Đoạn hành lang phía trên tối dần rồi biến mất (SEAL_TIME giây).
##   2. Ô tilemap được sửa thật: ô cửa trên tường Bắc thành tường, đoạn hành lang bị xoá (nền đá tối),
##      đầu còn lại của hành lang được xây tường chặn (thành một hốc cụt sát phòng bên kia).
## Phòng boss là phòng lá của cây phòng (xa phòng Start nhất theo BFS) nên chỉ có đúng một lối vào:
## đánh xong thì ra bằng cổng xuống tầng như mọi phòng boss khác.
## Chạy theo step(delta) do King gọi trong _physics_process (không Tween / Timer) để Combat Replay khớp.

const TILE := 16.0
const SEAL_TIME := 0.45
const VOID_COLOR := Color(0.012, 0.012, 0.018)   # = BedrockBackground của world.tscn
const DUST := Color(0.55, 0.50, 0.56)

var tilemap: TileMap
var room_rect := Rect2i()
var room_manager: Node
## Ô cửa trên tường Bắc (hàng room_rect.position.y - 1).
var doors: Array[Vector2i] = []
var x_min := 0
var x_max := 0
var erase_from := 0                   # hàng trên cùng bị xoá (nhỏ nhất)
var erase_to := 0                     # hàng dưới cùng bị xoá (ngay trên tường Bắc)
var cap_row := 0                      # hàng tường chặn ở đầu còn lại
var time := 0.0
var running := false
var applied := false
var dust_left := 0.0                  # bụi ở chỗ cửa vừa bị bịt
const DUST_TIME := 0.4

func setup(map: TileMap, rect: Rect2i, manager: Node) -> void:
	name = "PassageSeal"
	tilemap = map
	room_rect = rect
	room_manager = manager
	z_index = 5
	doors = find_north_doors(map, rect)
	if doors.is_empty():
		return
	x_min = doors[0].x - 1
	x_max = doors[doors.size() - 1].x + 1
	for d in doors:
		x_min = mini(x_min, d.x - 1)
		x_max = maxi(x_max, d.x + 1)
	var top := rect.position.y
	erase_to = top - 2
	# phòng bên kia hành lang (nằm phía trên, cùng cột)
	var other_end := top - 1 - 40
	var rooms = map.get("generated_rooms")
	if rooms is Array:
		for r in rooms:
			var rr: Rect2i = r
			if rr == rect or rr.end.y > top - 1:
				continue
			@warning_ignore("integer_division")
			var cx := (x_min + x_max) / 2
			if cx >= rr.position.x and cx < rr.end.x:
				other_end = maxi(other_end, rr.end.y)
	# chừa 1 hàng hành lang sát phòng bên kia, hàng kế tiếp xây tường chặn, phần còn lại xoá hết
	cap_row = other_end + 2
	erase_from = other_end + 3
	if erase_from > erase_to:
		cap_row = erase_to
		erase_from = erase_to + 1       # đoạn hành lang quá ngắn: chỉ xây tường chặn

## Các ô cửa (ô sàn) trên tường Bắc của phòng.
static func find_north_doors(map: TileMap, rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if map == null or rect.size == Vector2i.ZERO:
		return out
	var floor_layer := int(map.get("LAYER_FLOOR")) if map.get("LAYER_FLOOR") != null else 0
	var floor_coord = map.get("FLOOR_COORD")
	var y := rect.position.y - 1
	for x in range(rect.position.x, rect.end.x):
		var cell := Vector2i(x, y)
		if map.get_cell_source_id(floor_layer, cell) != -1 and (floor_coord == null or map.get_cell_atlas_coords(floor_layer, cell) == floor_coord):
			out.append(cell)
	return out

func has_passage() -> bool:
	return not doors.is_empty()

func start() -> void:
	if doors.is_empty() or applied:
		return
	running = true
	time = 0.0
	queue_redraw()

func step(delta: float) -> void:
	if running:
		time += delta
		if time >= SEAL_TIME:
			apply()
		queue_redraw()
	elif dust_left > 0.0:
		dust_left = maxf(0.0, dust_left - delta)
		queue_redraw()

## Sửa tilemap ngay (cũng là bước cuối của hiệu ứng).
func apply() -> void:
	if applied or doors.is_empty() or not is_instance_valid(tilemap):
		running = false
		return
	applied = true
	running = false
	dust_left = DUST_TIME
	var floor_layer := int(tilemap.get("LAYER_FLOOR")) if tilemap.get("LAYER_FLOOR") != null else 0
	var layers := tilemap.get_layers_count()
	var corridor = tilemap.get("corridor_cells")
	for y in range(erase_from, erase_to + 1):
		for x in range(x_min, x_max + 1):
			var cell := Vector2i(x, y)
			for l in range(layers):
				tilemap.erase_cell(l, cell)
			if corridor is Dictionary:
				corridor.erase(cell)
	# ô cửa (và hàng chặn đầu kia) thành tường: xoá sàn rồi nối lại tường autotile với hai bên
	var walls: Array[Vector2i] = []
	for x in range(x_min, x_max + 1):
		for y in [room_rect.position.y - 1, cap_row]:
			var cell := Vector2i(x, y)
			for l in range(layers):
				tilemap.erase_cell(l, cell)
			if corridor is Dictionary:
				corridor.erase(cell)
			walls.append(cell)
	tilemap.set_cells_terrain_connect(floor_layer, walls, 0, 0)
	if is_instance_valid(room_manager) and "entrances" in room_manager:
		var kept: Array = []
		for e in room_manager.entrances:
			if not doors.has(e):
				kept.append(e)
		room_manager.entrances = kept
	queue_redraw()

func _draw() -> void:
	if doors.is_empty():
		return
	var top_px := float(erase_from) * TILE
	var bottom_px := float(room_rect.position.y - 1) * TILE
	var left_px := float(x_min) * TILE
	var w := float(x_max - x_min + 1) * TILE
	if running:
		# hành lang tối dần từ xa vào tới cửa
		var t := clampf(time / SEAL_TIME, 0.0, 1.0)
		draw_rect(Rect2(left_px, top_px, w, bottom_px - top_px), Color(VOID_COLOR, t))
		# cửa khép lại: hai bên tường lấn vào giữa
		var close := t * t
		var door_w := float(doors.size()) * TILE * 0.5 * close
		var door_l := float(doors[0].x) * TILE
		var door_r := float(doors[doors.size() - 1].x + 1) * TILE
		draw_rect(Rect2(door_l, bottom_px, door_w, TILE), Color(0.20, 0.17, 0.22, 0.9))
		draw_rect(Rect2(door_r - door_w, bottom_px, door_w, TILE), Color(0.20, 0.17, 0.22, 0.9))
	elif dust_left > 0.0:
		# bụi ở chân chỗ cửa vừa bị bịt
		var k := 1.0 - dust_left / DUST_TIME
		var a := 0.35 * (1.0 - k)
		for d in doors:
			var c := Vector2((float(d.x) + 0.5) * TILE, bottom_px + TILE + 2.0 - 6.0 * k)
			draw_circle(c, 3.0 + 5.0 * k, Color(DUST, a))
