extends Node2D
## Đòn đánh / cảnh báo của boss bọ cạp (Chimera Scorpion). Một node = một thứ trên sân:
##   telegraph_circle / telegraph_line  vùng sắp bị đánh (đỏ nhạt, đầy dần theo thời gian), không gây sát thương
##   glob    cục độc bay vòng cung tới điểm đích rồi thành puddle
##   puddle  vũng độc: đứng trong đó mất máu theo nhịp
##   ring    vòng chấn động nở ra từ tâm: trúng một lần khi mép vòng quét qua chỗ người chơi
##   rock    đá rơi: bóng đen lớn dần, hết giờ thì đập xuống (bán kính nhỏ)
##   orb     cầu hư không bay thẳng, chạm người chơi thì nổ
##   burst   vòng sáng trang trí (đổi dạng, va chạm), không gây sát thương
## Mọi thứ chạy trong _physics_process với delta cố định (không Timer / Tween) để Combat Replay khớp.

const FloorBalance = preload("res://Scene/Balance/EnemyFloorBalance.gd")

var kind := "burst"
var color := Color(1, 0.3, 0.3)
var radius := 16.0
var duration := 1.0
var damage := 1
var armor_piercing := 0.0
var tilemap: Node2D
var time := 0.0
# đường thẳng (telegraph_line)
var direction := Vector2.RIGHT
var length := 60.0
var width := 14.0
# bay (glob / orb)
var from_pos := Vector2.ZERO
var to_pos := Vector2.ZERO
var velocity := Vector2.ZERO
var arc_height := 26.0
var puddle_radius := 18.0
var puddle_time := 4.5
# vũng độc
var tick := 0.8
var _tick_left := 0.0
# vòng chấn động
var band := 9.0
var _hit_done := false

func _ready() -> void:
	# trên sàn và bẫy gai (z 0), dưới nhân vật / quái (z 2); thứ bay trên không thì trên cả nhân vật
	z_index = 3 if kind in ["glob", "orb", "burst"] else 1
	if kind == "glob":
		global_position = from_pos
	_tick_left = 0.0

func hero() -> Node2D:
	if is_instance_valid(tilemap) and tilemap.has_method("_resolve_player_node"):
		var h: Node2D = tilemap._resolve_player_node()
		if is_instance_valid(h) and h.get("is_dead") != true:
			return h
	return null

static func hero_center(h: Node2D) -> Vector2:
	return h.global_position + Vector2(0, -8)

func _hit_hero(amount: int) -> bool:
	var h := hero()
	if h == null:
		return false
	FloorBalance.hit(h, amount, armor_piercing)
	return true

func progress() -> float:
	return clampf(time / maxf(duration, 0.001), 0.0, 1.0)

func _physics_process(delta: float) -> void:
	time += delta
	match kind:
		"glob":
			var t := progress()
			global_position = from_pos.lerp(to_pos, t)
			if t >= 1.0:
				_land_glob()
				return
		"puddle":
			_tick_left -= delta
			var h := hero()
			if h != null and _tick_left <= 0.0 and hero_center(h).distance_to(global_position) <= radius + 4.0:
				_tick_left = tick
				_hit_hero(damage)
		"ring":
			var r := radius * progress()
			var h := hero()
			if h != null and not _hit_done and r > 6.0:
				var d := hero_center(h).distance_to(global_position)
				if absf(d - r) <= band:
					_hit_done = true
					_hit_hero(damage)
		"rock":
			if time >= duration and not _hit_done:
				_hit_done = true
				var h := hero()
				if h != null and hero_center(h).distance_to(global_position) <= radius + 3.0:
					_hit_hero(damage)
		"orb":
			global_position += velocity * delta
			var h := hero()
			if h != null and hero_center(h).distance_to(global_position) <= radius + 6.0:
				_hit_hero(damage)
				queue_free()
				return
			if is_instance_valid(tilemap) and tilemap.has_method("is_global_pos_wall_or_door") \
				and tilemap.is_global_pos_wall_or_door(global_position):
				queue_free()
				return
	queue_redraw()
	var life := duration
	if kind == "rock":
		life = duration + 0.25          # bụi sau cú đập
	elif kind == "ring":
		life = duration + 0.1
	if time >= life:
		queue_free()

func _land_glob() -> void:
	var p: Node2D = get_script().new()
	p.kind = "puddle"
	p.tilemap = tilemap
	p.color = color
	p.radius = puddle_radius
	p.duration = puddle_time
	p.damage = damage
	p.armor_piercing = armor_piercing
	p.tick = tick
	var parent := get_parent()
	if parent != null:
		parent.add_child(p)
		p.global_position = to_pos
	queue_free()

func _draw() -> void:
	var t := progress()
	match kind:
		"telegraph_circle":
			draw_circle(Vector2.ZERO, radius, Color(color, 0.14))
			draw_circle(Vector2.ZERO, radius * t, Color(color, 0.22))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color, 0.75), 1.5)
		"telegraph_line":
			var n := direction.orthogonal() * width * 0.5
			var a := Vector2.ZERO
			var b := direction * length
			draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), Color(color, 0.14))
			var bt := direction * length * t
			draw_colored_polygon(PackedVector2Array([a + n, bt + n, bt - n, a - n]), Color(color, 0.24))
			draw_polyline(PackedVector2Array([a + n, b + n, b - n, a - n, a + n]), Color(color, 0.75), 1.5)
		"glob":
			var h := sin(t * PI) * arc_height
			draw_circle(Vector2.ZERO, 3.0, Color(0, 0, 0, 0.35))
			draw_circle(Vector2(0, -h), 4.5, color.darkened(0.25))
			draw_circle(Vector2(0, -h - 1), 3.0, color.lightened(0.2))
		"puddle":
			var fade := clampf((duration - time) / 0.6, 0.0, 1.0)
			var grow := clampf(time / 0.25, 0.3, 1.0)
			draw_circle(Vector2.ZERO, radius * grow, Color(color.darkened(0.45), 0.55 * fade))
			draw_circle(Vector2.ZERO, radius * grow * 0.7, Color(color, 0.45 * fade))
			for i in range(3):
				var ang := time * 1.7 + i * TAU / 3.0
				draw_circle(Vector2(cos(ang), sin(ang) * 0.6) * radius * 0.45, 2.0, Color(color.lightened(0.4), 0.8 * fade))
		"ring":
			var r := radius * t
			var a2 := clampf(1.0 - (time - duration) / 0.1, 0.0, 1.0)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, 0.9 * a2), band * 0.9)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(1, 0.95, 0.8, 0.6 * a2), 2.0)
		"rock":
			if time < duration:
				draw_circle(Vector2.ZERO, radius * (0.35 + 0.65 * t), Color(0, 0, 0, 0.35 + 0.25 * t))
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(color, 0.7), 1.2)
				var fall := (1.0 - t) * 70.0
				draw_circle(Vector2(0, -fall), 5.0, Color(0.45, 0.32, 0.22))
				draw_circle(Vector2(-1, -fall - 1), 3.0, Color(0.62, 0.48, 0.34))
			else:
				var k := clampf((time - duration) / 0.25, 0.0, 1.0)
				draw_circle(Vector2.ZERO, radius * (1.0 + k * 0.4), Color(color.lightened(0.2), 0.55 * (1.0 - k)))
				draw_circle(Vector2.ZERO, 5.0, Color(0.45, 0.32, 0.22, 1.0 - k))
		"orb":
			draw_circle(Vector2.ZERO, radius + 2.0, Color(color, 0.35))
			draw_circle(Vector2.ZERO, radius, color)
			draw_circle(Vector2(-1, -1), radius * 0.45, Color(1, 0.9, 1, 0.9))
		"burst":
			var r2 := radius * (0.35 + 0.65 * t)
			draw_arc(Vector2.ZERO, r2, 0.0, TAU, 48, Color(color, 1.0 - t), 3.0 * (1.0 - t) + 1.0)
			draw_circle(Vector2.ZERO, r2 * 0.6, Color(color, 0.25 * (1.0 - t)))
