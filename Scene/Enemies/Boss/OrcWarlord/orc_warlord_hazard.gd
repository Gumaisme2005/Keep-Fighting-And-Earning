extends "res://Scene/Enemies/Boss/Scorpion/scorpion_hazard.gd"
## Đòn đánh / cảnh báo của boss Orc Warlord. Dùng lại các loại của bọ cạp (telegraph_circle, telegraph_line,
## ring, burst) và thêm:
##   spike   gai đá trồi lên: vòng báo trước, hết `duration` thì trồi lên (trúng nếu đứng trong `radius`), rồi lún xuống
##   wave    sóng gió hình lưỡi liềm bay thẳng theo `velocity`, xuyên qua người chơi (trúng một lần), vỡ khi chạm tường
## Vẫn chạy trong _physics_process theo khung vật lý để Combat Replay khớp.

const ROCK_DARK := Color(0.22, 0.02, 0.06)
const ROCK_MID := Color(0.43, 0.19, 0.13)
const ROCK_LIGHT := Color(0.85, 0.63, 0.40)
const WAVE_CORE := Color(0.97, 0.98, 1.0)
const WAVE_EDGE := Color(0.80, 0.86, 0.99)

## nửa bề ngang của sóng gió (vuông góc với hướng bay)
var half_width := 20.0
var _sink := 0.45
## Nếu bật, telegraph giữ nguyên ở 100% cho tới khi boss giải phóng đúng khung kích hoạt sát thương.
var hold_until_release := false

func _ready() -> void:
	super()
	if kind == "wave":
		z_index = 3
	elif kind == "spike":
		z_index = 1

func _physics_process(delta: float) -> void:
	match kind:
		"spike":
			time += delta
			if time >= duration and not _hit_done:
				_hit_done = true
				var h := hero()
				if h != null and hero_center(h).distance_to(global_position) <= radius + 3.0:
					_hit_hero(damage)
			queue_redraw()
			if time >= duration + _sink:
				queue_free()
		"wave":
			time += delta
			global_position += velocity * delta
			var h := hero()
			if h != null and not _hit_done:
				var dir := velocity.normalized()
				var rel := hero_center(h) - global_position
				if absf(rel.dot(dir)) <= 9.0 and absf(rel.dot(dir.orthogonal())) <= half_width:
					_hit_done = true
					_hit_hero(damage)
			queue_redraw()
			if time >= duration or (is_instance_valid(tilemap) and tilemap.has_method("is_global_pos_wall_or_door")
				and tilemap.is_global_pos_wall_or_door(global_position)):
				queue_free()
		"telegraph_circle", "telegraph_line":
			time += delta
			queue_redraw()
			if not hold_until_release and time >= duration:
				queue_free()
		_:
			super(delta)

func _draw() -> void:
	match kind:
		"spike":
			if time < duration:
				var t := progress()
				draw_circle(Vector2.ZERO, radius * (0.4 + 0.6 * t), Color(color, 0.18 + 0.2 * t))
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(color, 0.75), 1.2)
				# đất nứt rung nhẹ trước khi trồi
				var j := 1.0 if int(time * 30.0) % 2 == 0 else -1.0
				draw_line(Vector2(-radius * 0.6, 0), Vector2(radius * 0.6, j), Color(ROCK_DARK, 0.7), 1.0)
			else:
				var k := clampf((time - duration) / _sink, 0.0, 1.0)
				var rise := 1.0 - k * k
				_draw_spikes(radius * 1.15 * rise, 1.0 - k * 0.6)
		"wave":
			var dir := velocity.normalized() if velocity != Vector2.ZERO else Vector2.RIGHT
			var ang := dir.angle()
			var fade := clampf((duration - time) / 0.25, 0.0, 1.0)
			# lưỡi liềm: cung lồi về phía trước, đuôi mờ phía sau
			var c := -dir * half_width * 0.9
			draw_arc(c, half_width * 1.25, ang - 0.95, ang + 0.95, 18, Color(WAVE_EDGE, 0.55 * fade), 7.0)
			draw_arc(c, half_width * 1.2, ang - 0.85, ang + 0.85, 18, Color(WAVE_CORE, 0.95 * fade), 4.0)
			draw_arc(c - dir * 6.0, half_width * 1.05, ang - 0.7, ang + 0.7, 14, Color(WAVE_EDGE, 0.35 * fade), 2.0)
		_:
			super()

## Cụm 3 gai đá (tối / giữa / sáng như đá trong sprite).
func _draw_spikes(h: float, alpha: float) -> void:
	if h <= 1.0:
		return
	var w := radius * 0.55
	var shapes := [[-w * 0.9, w * 0.55, h * 0.7], [w * 0.35, w * 0.6, h * 0.85], [-w * 0.15, w * 0.7, h]]
	for i in range(shapes.size()):
		var s: Array = shapes[i]
		var x: float = s[0]
		var half: float = s[1]
		var top: float = s[2]
		var pts := PackedVector2Array([Vector2(x - half, 2), Vector2(x + half * 0.2, -top), Vector2(x + half, 2)])
		draw_colored_polygon(pts, Color(ROCK_MID, alpha))
		draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(x - half * 0.1, 2)]), Color(ROCK_DARK, alpha))
		draw_line(pts[1], pts[1] + Vector2(half * 0.35, top * 0.45), Color(ROCK_LIGHT, alpha), 1.0)
	draw_line(Vector2(-radius, 2), Vector2(radius, 2), Color(ROCK_DARK, 0.6 * alpha), 1.0)
