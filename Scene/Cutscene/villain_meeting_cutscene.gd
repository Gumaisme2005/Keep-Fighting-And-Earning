extends Node
## Cutscene "Trong lúc đó..." (1 lần mỗi run): hạ boss tầng 3, bước vào Cổng Xuống Tầng và chọn perk xong thì
## nhân vật biến vào cổng, màn hình tối lại, rồi ở chính căn phòng đó Cindera đang đứng đợi bên cổng, Groundbreaker
## từ hành lang đi vào và hai kẻ đứng sau lũ thần quái nói chuyện (kịch bản dialog + script). Xong thì xuống tầng 4.
##
## Điều khiển: Space / Enter / E / chuột trái - hiện hết câu đang gõ, bấm lần nữa sang câu sau; ESC - bỏ qua cả đoạn.
## Game tạm dừng suốt cutscene (mọi thứ ở đây chạy với PROCESS_MODE_ALWAYS) nên không khung vật lý nào trôi qua:
## Combat Replay không bị lệch dù người chơi đọc nhanh hay chậm. Khi đang xem replay thì không chạy.
## Phông nền vẫn sống: đuốc, linh hồn xanh (DungeonAtmosphere) và vòng xoáy của cổng tiếp tục chuyển động
## (chỉ là hình ảnh, chạy theo đồng hồ thật, không đụng tới gameplay). Đồ rơi, xu và những thứ nhân vật để lại
## (đòn đánh, triệu hồi...) được ẩn đi cho sân khấu gọn; tầng sau vốn dọn sạch chúng.

signal finished

const SpeechBubble = preload("res://Scene/UI/SpeechBubble.gd")
const CutsceneActor = preload("res://Scene/Cutscene/CutsceneActor.gd")
const CutsceneUtil = preload("res://Scene/Cutscene/CutsceneUtil.gd")
const Atmosphere = preload("res://Scene/Map/dungeon_atmosphere.gd")
const UITheme = preload("res://Scene/UI/UITheme.gd")

const STORY_KEY := "villain_meeting"
const FLOOR := 3
const CAPTION := "Trong lúc đó..."
const HINT := "Space / Click: tiếp      ESC: bỏ qua"

## Lời thoại (sửa tại đây). who: "cindera" | "groundbreaker".
## thought: bong bóng suy nghĩ (nghĩ trong đầu). arrive: Groundbreaker vừa nói vừa từ hành lang đi vào
## (chưa sang được câu sau cho tới khi hắn đứng vào chỗ).
const LINES: Array[Dictionary] = [
	{"who": "cindera", "thought": true, "text": "Không biết hắn đang làm gì mà mãi chưa thấy..."},
	{"who": "groundbreaker", "arrive": true, "text": "Lâu lắm rồi ta mới thấy ngươi. Có việc gì mà phải gọi ta gấp vậy?"},
	{"who": "cindera", "text": "Ngươi làm gì mà bây giờ mới tới?"},
	{"who": "groundbreaker", "text": "Có một số cuộc bạo loạn, nổi dậy xảy ra. Ta đã phải đi xử lý vài tên cầm đầu, làm gương cho những kẻ có ý định tạo phản."},
	{"who": "cindera", "text": "Ôi, thật là một vị vua oai phong, mạnh mẽ. Ngài có cần tôi bảo người đi đúc thêm cho ngài vài cái tượng vàng không?"},
	{"who": "groundbreaker", "text": "Ngươi biết đó, việc cai quản một đất nước không dễ như ngươi nghĩ đâu."},
	{"who": "cindera", "text": "Thật sao? Ta không biết đó nhỉ."},
	{"who": "groundbreaker", "text": "Hãy vào vấn đề chính đi. Chả nhẽ ngươi rảnh đến nỗi gọi ta ra đây tâm sự sao?"},
	{"who": "cindera", "text": "Như ngươi có thể thấy, một trong những con thần quái của chúng ta đã bị tiêu diệt."},
	{"who": "groundbreaker", "text": "Có mỗi vậy thôi sao? Dù gì nó cũng chỉ là một con thần quái cấp thấp, việc bị tiêu diệt cũng không có gì là lạ."},
	{"who": "groundbreaker", "text": "Vẫn theo kế hoạch cũ mà làm: tìm ra kẻ đã làm và đưa ra hai lựa chọn - gia nhập hoặc bị tiêu diệt."},
	{"who": "cindera", "text": "Nhưng tên này thì khác."},
	{"who": "groundbreaker", "text": "Ý ngươi là gì?"},
	{"who": "cindera", "text": "Hắn đang đi cùng cô ta."},
	{"who": "groundbreaker", "text": "Ý ngươi là người phụ nữ đó... và lời tiên tri..."},
	{"who": "groundbreaker", "text": "Ta hiểu rồi. Ta sẽ cử người để xử lý hắn và cô ta. Lời tiên tri phải bị ngăn chặn bằng bất cứ giá nào."},
]

const ACTORS := {
	"cindera": {"name": "Cindera", "color": Color(0.62, 0.18, 0.10), "frame": 130, "offset": Vector2(-34, 88), "anims": {
		"idle": ["res://Assets/Character/Cutscene/Cindera/boss_cindera_idle_strip.png", 12, 10.0, true],
		"run": ["res://Assets/Character/Cutscene/Cindera/boss_cindera_run_strip.png", 8, 12.0, true]}},
	"groundbreaker": {"name": "Groundbreaker", "color": Color(0.42, 0.30, 0.72), "frame": 140, "offset": Vector2(34, 88), "anims": {
		"idle": ["res://Assets/Character/Cutscene/Groundbreaker/f1_groundbreaker_idle_strip.png", 18, 10.0, true],
		"run": ["res://Assets/Character/Cutscene/Groundbreaker/f1_groundbreaker_run_strip.png", 6, 9.0, true]}},
}
const ROOM_MARGIN := 18.0
const BAR_H := 34.0

var gen: Node2D                       # TileMap của tầng hiện tại
var hero: Node2D
var portal: Node2D
var portal_pos := Vector2.ZERO
var room_rect := Rect2()              # phòng boss (toạ độ toàn cục)
var on_done: Callable
var actors: Dictionary = {}           # who -> CutsceneActor
var bubbles: Dictionary = {}          # who -> SpeechBubble
var line_index := -1
var phase := "start"                  # start -> intro -> dialog -> ending -> done
var skip_requested := false
var layer: CanvasLayer
var fade: ColorRect
var caption: Label
var hint: Label
var camera: Camera2D
var light: PointLight2D
var _bars: Array[ColorRect] = []
var _hero_state: Dictionary = {}
var _hidden_ui: Array[Dictionary] = []
var _prev_camera: Camera2D
var _was_paused := false
var _hidden_props: Array[Dictionary] = []      # {ref, visible}: đồ rơi / xu / thứ nhân vật để lại
var _live_props: Array[Dictionary] = []        # {ref, mode}: phông nền vẫn chạy khi game tạm dừng

## Tới lượt cutscene chưa: tầng 3, chưa xem trong run này, không phải đang xem replay.
static func should_play(level_gen: Node) -> bool:
	if level_gen == null or not level_gen.is_inside_tree():
		return false
	var gm := level_gen.get_node_or_null("/root/GameManager")
	var level = level_gen.get("current_level")
	if gm == null or bool(gm.get("is_replaying")) or not (level is int) or level != FLOOR:
		return false
	var seen = gm.get("story_seen")
	return not (seen is Dictionary and bool((seen as Dictionary).get(STORY_KEY, false)))

## Bắt đầu cutscene; done được gọi (một lần) khi xong hoặc bị bỏ qua, lúc game đã hết tạm dừng.
static func start(level_gen: Node2D, gateway: Node2D, player: Node2D, done: Callable) -> Node:
	var cs = load("res://Scene/Cutscene/villain_meeting_cutscene.gd").new()
	cs.gen = level_gen
	cs.portal = gateway
	cs.portal_pos = gateway.global_position
	cs.hero = player
	cs.on_done = done
	level_gen.get_tree().root.add_child(cs)
	return cs

func _init() -> void:
	name = "VillainMeetingCutscene"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.get("story_seen") is Dictionary:
		gm.story_seen[STORY_KEY] = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	room_rect = _find_room()
	_set_portal_labels(false)
	_stage_world()
	_build_overlay()
	_hidden_ui = CutsceneUtil.hide_hud(get_tree(), hero, layer)
	_run()

# ------------------------------------------------------------------ flow
func _run() -> void:
	phase = "intro"
	_set_bars(1.0, 0.4)
	await _hero_into_portal()
	if not _alive():
		return
	await _fade_to(1.0, 0.45)
	if not _alive():
		return
	_build_scene()
	if skip_requested:
		_end()
		return
	caption.modulate.a = 0.0
	caption.visible = true
	await _tween(caption, "modulate:a", 1.0, 0.4)
	await _wait(0.9)
	await _tween(caption, "modulate:a", 0.0, 0.4)
	caption.visible = false
	if not _alive():
		return
	if skip_requested:
		_end()
		return
	await _fade_to(0.0, 0.6)
	if not _alive():
		return
	if skip_requested:
		_end()
		return
	phase = "dialog"
	hint.visible = true
	_next_line()

func _next_line() -> void:
	line_index += 1
	if line_index >= LINES.size():
		_end()
		return
	var line: Dictionary = LINES[line_index]
	var who := String(line.get("who", "cindera"))
	for b in bubbles.values():
		b.hide_bubble()
	var gb: Node2D = actors.get("groundbreaker")
	if bool(line.get("arrive", false)) and is_instance_valid(gb) and not gb.visible:
		gb.visible = true
		gb.walk_path(_groundbreaker_path())
	var bubble = bubbles.get(who)
	if bubble == null:
		return
	bubble.thought = bool(line.get("thought", false))
	bubble.say(String(line.get("text", "")))

## Space / Enter / E / chuột: hiện hết câu, rồi sang câu sau (không sang khi Groundbreaker còn đang đi vào).
func advance() -> void:
	if phase != "dialog":
		return
	var bubble = _current_bubble()
	if bubble != null and not bubble.is_fully_typed():
		bubble.complete_typing()
		return
	if _someone_walking():
		return
	_next_line()

## ESC: bỏ qua cả đoạn.
func skip() -> void:
	if phase == "ending" or phase == "done":
		return
	skip_requested = true
	if phase == "dialog":
		_end()

func _end() -> void:
	if phase == "ending" or phase == "done":
		return
	phase = "ending"
	hint.visible = false
	for b in bubbles.values():
		b.hide_bubble()
	for a in actors.values():
		if is_instance_valid(a):
			a.finish_walk()
	await _fade_to(1.0, 0.5)
	_teardown()
	phase = "done"
	finished.emit()
	if on_done.is_valid():
		on_done.call()
	# màn hình giữ đen một chút trong lúc tầng mới được dựng, rồi sáng dần
	await _wait(0.3)
	_set_bars(0.0, 0.4)
	await _fade_to(0.0, 0.6)
	queue_free()

## Dọn mọi thứ trong thế giới, trả nhân vật / camera / HUD / trạng thái tạm dừng như cũ.
func _teardown() -> void:
	for a in actors.values():
		if is_instance_valid(a):
			a.queue_free()
	actors.clear()
	if is_instance_valid(light):
		light.queue_free()
	if is_instance_valid(camera):
		if is_instance_valid(_prev_camera) and _prev_camera.is_inside_tree():
			_prev_camera.make_current()
		camera.queue_free()
	_restore_hero()
	_set_portal_labels(true)
	_unstage_world()
	CutsceneUtil.restore_hud(_hidden_ui)
	if is_inside_tree():
		get_tree().paused = _was_paused

## Bị xoá giữa chừng (đổi scene...): luôn trả lại tạm dừng, nhân vật, HUD.
func _exit_tree() -> void:
	if phase != "done":
		phase = "done"
		_teardown()

func _alive() -> bool:
	return is_inside_tree() and phase != "done"

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if phase == "done" or phase == "ending":
		return
	var handled := false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				skip()
				handled = true
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E:
				advance()
				handled = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		handled = true
	if handled and is_inside_tree():
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if phase != "dialog" and phase != "intro":
		return
	var cin: Node2D = actors.get("cindera")
	var gb: Node2D = actors.get("groundbreaker")
	if is_instance_valid(cin) and is_instance_valid(gb) and gb.visible:
		# Cindera quay sang nhìn kẻ vừa tới; hắn đứng vào chỗ thì quay mặt về phía cô
		cin.face_towards(gb)
		if not gb.walking:
			gb.face_towards(cin)
	var bubble = _current_bubble()
	for b in bubbles.values():
		b.show_continue = b == bubble and not _someone_walking()
	_update_camera(delta, false)

func _current_bubble() -> Control:
	if line_index < 0 or line_index >= LINES.size():
		return null
	return bubbles.get(String(LINES[line_index].get("who", "")))

func _someone_walking() -> bool:
	for a in actors.values():
		if is_instance_valid(a) and a.walking:
			return true
	return false

# ------------------------------------------------------------------ scene
func _find_room() -> Rect2:
	var rooms = gen.get("generated_rooms")
	if rooms is Array:
		var cell: Vector2i = gen.local_to_map(gen.to_local(portal_pos))
		for r in rooms:
			if (r as Rect2i).has_point(cell):
				return Rect2(gen.to_global(Vector2(r.position) * 16.0), Vector2(r.size) * 16.0)
	return Rect2(portal_pos - Vector2(200, 140), Vector2(400, 280))

func _clamp_in_room(p: Vector2) -> Vector2:
	var r := room_rect.grow(-ROOM_MARGIN)
	return p.clamp(r.position, r.end)

func _spot(who: String) -> Vector2:
	return _clamp_in_room(portal_pos + Vector2(ACTORS[who].offset))

func _build_scene() -> void:
	for who in ACTORS:
		var info: Dictionary = ACTORS[who]
		var actor = CutsceneActor.new()
		actor.name = "Cutscene_" + String(info.name)
		actor.process_mode = Node.PROCESS_MODE_ALWAYS
		actor.setup(String(info.name), int(info.frame), info.anims)
		actor.name_color = info.color
		gen.add_child(actor)
		actor.global_position = _spot(who)
		actors[who] = actor
		var bubble = SpeechBubble.new()
		bubble.name = "Bubble_" + String(info.name)
		bubble.target = actor
		bubble.head_offset = Vector2(0, actor.head_y - 2.0)
		bubble.speaker = String(info.name)
		bubble.speaker_color = info.color
		layer.add_child(bubble)
		bubbles[who] = bubble
	# Cindera đứng đợi, mắt nhìn về phía cửa hắn sẽ đi vào; Groundbreaker chưa xuất hiện
	var gb = actors["groundbreaker"]
	var path := _groundbreaker_path()
	gb.global_position = path[0]
	gb.visible = false
	actors["cindera"].face(path[1].x - actors["cindera"].global_position.x)
	# chút ánh sáng để thấy rõ hai kẻ trong căn phòng tối (nhân vật mang đèn đã đi mất)
	light = PointLight2D.new()
	light.name = "CutsceneLight"
	light.texture = Atmosphere.get_radial_light_texture()
	light.color = Color(1.0, 0.86, 0.72)
	light.energy = 0.9
	light.texture_scale = 2.6
	gen.add_child(light)
	light.global_position = (_spot("cindera") + _spot("groundbreaker")) * 0.5 + Vector2(0, -24)
	_prev_camera = get_viewport().get_camera_2d()
	camera = Camera2D.new()
	camera.name = "CutsceneCamera"
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	gen.add_child(camera)
	_update_camera(0.0, true)
	camera.make_current()

## Cửa vào phòng ở phía trên-phải nhất (như phác thảo): đi từ ngoài hành lang vào qua cửa rồi tới chỗ đứng.
func _groundbreaker_path() -> Array[Vector2]:
	var target := _spot("groundbreaker")
	var door := _pick_door()
	if door.is_empty():
		return [target + Vector2(160, -60), target]
	var center: Vector2 = door.center
	var outward: Vector2 = door.outward
	return [center + outward * 48.0, center - outward * 10.0, target]

func _pick_door() -> Dictionary:
	var managers = gen.get("room_managers")
	var rooms = gen.get("generated_rooms")
	if not (managers is Array) or not (rooms is Array):
		return {}
	var cell: Vector2i = gen.local_to_map(gen.to_local(portal_pos))
	for i in range(rooms.size()):
		var r: Rect2i = rooms[i]
		if not r.has_point(cell) or i >= managers.size() or managers[i] == null:
			continue
		var cells: Array = managers[i].get("entrances") if managers[i].get("entrances") != null else []
		if cells.is_empty():
			return {}
		# gom các ô cửa theo cạnh tường, chọn cạnh có cửa nằm trên-phải nhất
		var sides := {}
		for c in cells:
			var side := "top" if c.y < r.position.y else ("bottom" if c.y >= r.end.y else ("left" if c.x < r.position.x else "right"))
			if not sides.has(side):
				sides[side] = []
			sides[side].append(c)
		var best := ""
		var best_score := -INF
		for side in sides:
			var sum := Vector2.ZERO
			for c in sides[side]:
				sum += Vector2(c)
			var avg: Vector2 = sum / float(sides[side].size())
			var score := avg.x - avg.y
			if score > best_score:
				best_score = score
				best = side
		var avg_cell := Vector2.ZERO
		for c in sides[best]:
			avg_cell += Vector2(c)
		avg_cell /= float(sides[best].size())
		var outward: Vector2 = {"top": Vector2.UP, "bottom": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[best]
		return {"center": gen.to_global(avg_cell * 16.0 + Vector2(8, 8)), "outward": outward}
	return {}

## Camera ôm lấy những nhân vật đang thấy (và chừa chỗ cho bong bóng thoại phía trên đầu).
func _update_camera(delta: float, snap: bool) -> void:
	if not is_instance_valid(camera):
		return
	var pts: Array[Vector2] = []
	for a in actors.values():
		if is_instance_valid(a) and a.visible:
			pts.append(a.global_position)
			pts.append(a.global_position + Vector2(0, a.head_y))
	if pts.is_empty():
		pts.append(portal_pos)
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var view := get_viewport().get_visible_rect().size
	var span := box.size + Vector2(260.0, 200.0)
	var zoom := clampf(minf(view.x / span.x, (view.y - BAR_H * 2.0) / span.y), 1.3, 2.4)
	var center := box.get_center() + Vector2(0, -26.0)
	if snap:
		camera.global_position = center
		camera.zoom = Vector2(zoom, zoom)
	else:
		var k := 1.0 - exp(-3.5 * delta)
		camera.global_position = camera.global_position.lerp(center, k)
		camera.zoom = camera.zoom.lerp(Vector2(zoom, zoom), k)
	if is_instance_valid(light):
		light.global_position = light.global_position.lerp(box.get_center() + Vector2(0, -20), 1.0 if snap else 1.0 - exp(-3.0 * delta))

## Dọn sân khấu: ẩn đồ rơi, xu và những gì nhân vật để lại trên sàn; cho phông nền tiếp tục chuyển động.
func _stage_world() -> void:
	var props: Array = []
	for g in ["world_items", "coin_pickups"]:
		props.append_array(get_tree().get_nodes_in_group(g))
	if is_instance_valid(gen):
		for c in gen.get_children():
			var sc = c.get_script()
			if c != hero and sc is Script and String((sc as Script).resource_path).begins_with("res://Scene/Character/"):
				props.append(c)
	for n in props:
		if n is CanvasItem and is_instance_valid(n) and (n as CanvasItem).visible:
			_hidden_props.append({"ref": weakref(n), "visible": true})
			(n as CanvasItem).visible = false
	var live: Array = []
	if is_instance_valid(gen):
		var atmo := gen.get_node_or_null("DungeonAtmosphere")
		if atmo != null:
			live.append(atmo)
	if is_instance_valid(portal):
		for c in portal.find_children("*", "", true, false):
			if c is AnimatedSprite2D or c is GPUParticles2D or c is CPUParticles2D or c is PointLight2D:
				live.append(c)
	for n in live:
		_live_props.append({"ref": weakref(n), "mode": n.process_mode})
		n.process_mode = Node.PROCESS_MODE_ALWAYS

func _unstage_world() -> void:
	for r in _hidden_props:
		var n = r.ref.get_ref()
		if is_instance_valid(n):
			n.visible = bool(r.visible)
	_hidden_props.clear()
	for r in _live_props:
		var n = r.ref.get_ref()
		if is_instance_valid(n):
			n.process_mode = int(r.mode)
	_live_props.clear()

## Chữ "DESCENT GATEWAY" của cổng ẩn trong lúc cutscene.
func _set_portal_labels(on: bool) -> void:
	if is_instance_valid(portal):
		var title := portal.get_node_or_null("TitleLabel") as CanvasItem
		if title != null:
			title.visible = on

# ------------------------------------------------------------------ hero
## Nhân vật bước vào cổng: thu nhỏ, mờ dần vào tâm cổng rồi ẩn (giữ nguyên trạng để trả lại khi xong).
func _hero_into_portal() -> void:
	if not is_instance_valid(hero):
		return
	_hero_state = {"pos": hero.global_position, "scale": hero.scale, "modulate": hero.modulate, "visible": hero.visible}
	var tw := _new_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(hero, "global_position", portal_pos + Vector2(0, -6), 0.45)
	tw.tween_property(hero, "scale", hero.scale * 0.25, 0.45)
	tw.tween_property(hero, "modulate:a", 0.0, 0.45)
	await tw.finished
	if is_instance_valid(hero):
		hero.visible = false

func _restore_hero() -> void:
	if not is_instance_valid(hero) or _hero_state.is_empty():
		return
	hero.global_position = _hero_state.pos
	hero.scale = _hero_state.scale
	hero.modulate = _hero_state.modulate
	hero.visible = bool(_hero_state.visible)
	_hero_state = {}

# ------------------------------------------------------------------ overlay
func _build_overlay() -> void:
	layer = CanvasLayer.new()
	layer.name = "VillainMeetingLayer"
	layer.layer = 3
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
	_apply_bars(0.0)
	fade = ColorRect.new()
	fade.name = "Fade"
	fade.color = Color.BLACK
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)
	caption = Label.new()
	caption.name = "Caption"
	caption.text = CAPTION
	caption.visible = false
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.style_header_label(caption, 30, Color(0.95, 0.90, 0.80))
	layer.add_child(caption)
	hint = Label.new()
	hint.name = "Hint"
	hint.text = HINT
	hint.visible = false
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -420.0
	hint.offset_right = -18.0
	hint.offset_top = -BAR_H + 6.0
	hint.offset_bottom = -6.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", UITheme.FONT_BODY)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.72, 0.74, 0.80))
	layer.add_child(hint)

func _set_bars(t: float, duration: float) -> void:
	var tw := _new_tween()
	tw.tween_method(_apply_bars, _bars[0].offset_bottom / BAR_H, t, duration)

func _apply_bars(t: float) -> void:
	if _bars.size() < 2:
		return
	var h := roundf(BAR_H * t)
	_bars[0].offset_top = 0.0
	_bars[0].offset_bottom = h
	_bars[1].offset_top = -h
	_bars[1].offset_bottom = 0.0

func _fade_to(alpha: float, duration: float) -> void:
	await _tween(fade, "modulate:a", alpha, duration)

func _tween(obj: Object, prop: String, value, duration: float) -> void:
	var tw := _new_tween()
	tw.tween_property(obj, prop, value, duration)
	await tw.finished

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout

## Tween vẫn chạy khi game tạm dừng.
func _new_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
