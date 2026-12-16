extends RefCounted
## Tiện ích dùng chung cho các cutscene: ẩn / hiện lại HUD.

## Ẩn toàn bộ HUD: GameUI (máu, seed, xu, hotbar, nhãn kỹ năng, bản đồ, banner...) và các HUD riêng
## của nhân vật (vd. túi bảo bối của Doraemon), đồng thời tắt phím tắt của chúng (túi đồ, bỏ đồ, bản đồ...).
## Bỏ qua `keep` (lớp phủ của chính cutscene). Trả về danh sách để restore_hud() trả lại đúng như cũ.
static func hide_hud(tree: SceneTree, hero: Node, keep: CanvasLayer = null) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if tree == null:
		return records
	var layers: Array = []
	for n in tree.get_nodes_in_group("game_ui"):
		if n is CanvasLayer:
			layers.append(n)
	if is_instance_valid(hero):
		for n in hero.find_children("*", "CanvasLayer", true, false):
			layers.append(n)
	for l in layers:
		var cl := l as CanvasLayer
		if cl == keep or not cl.visible or records.any(func(r): return r.ref.get_ref() == cl):
			continue
		records.append({"ref": weakref(cl), "visible": cl.visible, "unhandled": cl.is_processing_unhandled_input()})
		cl.visible = false
		cl.set_process_unhandled_input(false)
	return records

static func restore_hud(records: Array[Dictionary]) -> void:
	for r in records:
		var cl = r.ref.get_ref()
		if is_instance_valid(cl):
			cl.visible = bool(r.visible)
			cl.set_process_unhandled_input(bool(r.unhandled))
	records.clear()
