extends Node
## Kiểm thử hồi quy Issue #121: bấm RECORD SEED TO CHRONICLES ở Pause Menu và Game Over Menu
## không được làm co ngang/dọc hay xê dịch cột nút, vẫn giữ nguyên thông tin run,
## vẫn lưu seed vào Chronicles và hiển thị phản hồi riêng không đẩy layout.

const SaveGuard = preload("res://tests/save_guard.gd")
const PAUSE_SCENE := "res://Menu/pause menu/pause_menu.tscn"
const GAME_OVER_SCENE := "res://Menu/game over menu/game_over_menu.tscn"

const VIEWPORT_SIZES := [
	Vector2i(1152, 648),
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(800, 480),
]

const SEED_CASES := [
	{"label": "issue121", "seed": "ALOALO12", "floor": 4, "kills": 161, "coins": 2661},
	{"label": "short", "seed": "S1", "floor": 1, "kills": 0, "coins": 0},
	{"label": "max32", "seed": "MAX_LENGTH_SEED_1234567890_ABCDE", "floor": 12, "kills": 999, "coins": 99999},
]

var passed_count: int = 0
var failed_count: int = 0

func assert_test(cond: bool, test_name: String) -> void:
	if cond:
		print("  [PASS] ", test_name)
		passed_count += 1
	else:
		printerr("  [FAIL] ", test_name)
		failed_count += 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var save_guard = SaveGuard.new()
	var prev_seed: String = GameManager.current_seed
	var prev_level: int = GameManager.current_level
	var prev_kills: int = GameManager.enemies_killed
	var prev_coins: int = GameManager.coins

	print("\n========================================================")
	print("  RUNNING PAUSE & GAME OVER SEED LAYOUT TESTS (#121)")
	print("========================================================\n")
	await _frames(2)

	for vp_size in VIEWPORT_SIZES:
		for case_cfg in SEED_CASES:
			await _test_pause_menu_case(vp_size, case_cfg)
			await _test_game_over_menu_case(vp_size, case_cfg)

	await _test_pause_menu_lifecycle_and_auto_reset()
	await _test_game_over_menu_lifecycle_and_auto_reset()

	get_tree().paused = false
	GameManager.current_seed = prev_seed
	GameManager.current_level = prev_level
	GameManager.enemies_killed = prev_kills
	GameManager.coins = prev_coins
	save_guard.restore()
	assert_test(save_guard.is_restored(), "real save file is left untouched")

	print("\n========================================================")
	print("  PAUSE/GAMEOVER SEED LAYOUT RESULTS: %d PASSED, %d FAILED" % [passed_count, failed_count])
	print("========================================================\n")
	get_tree().quit(1 if failed_count > 0 else 0)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _apply_run_state(case_cfg: Dictionary) -> void:
	GameManager.current_seed = String(case_cfg["seed"])
	GameManager.current_level = int(case_cfg["floor"])
	GameManager.enemies_killed = int(case_cfg["kills"])
	GameManager.coins = int(case_cfg["coins"])

func _capture_layout(vbox: VBoxContainer) -> Dictionary:
	var rects: Dictionary = {"__vbox__": vbox.get_global_rect()}
	for child in vbox.get_children():
		if child is Control:
			rects[child.get_instance_id()] = (child as Control).get_global_rect()
	return rects

func _layout_matches(vbox: VBoxContainer, before: Dictionary) -> bool:
	var vbox_before: Rect2 = before.get("__vbox__", Rect2())
	if not vbox.get_global_rect().is_equal_approx(vbox_before):
		return false
	for child in vbox.get_children():
		if child is Control:
			var id := child.get_instance_id()
			if not before.has(id):
				return false
			var prev_rect: Rect2 = before[id]
			if not (child as Control).get_global_rect().is_equal_approx(prev_rect):
				return false
	return true

func _rect_inside(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(0.5).encloses(inner)

func _count_seed_occurrences(seed_str: String) -> int:
	var count := 0
	for entry in GameManager.saved_seeds:
		if String(entry.get("seed", "")) == seed_str:
			count += 1
	return count

func _test_pause_menu_case(vp_size: Vector2i, case_cfg: Dictionary) -> void:
	var tag := "PauseMenu %dx%d [%s]" % [vp_size.x, vp_size.y, String(case_cfg["label"])]
	_apply_run_state(case_cfg)
	var vp := SubViewport.new()
	vp.size = vp_size
	vp.gui_disable_input = true
	add_child(vp)

	var pm: Control = (load(PAUSE_SCENE) as PackedScene).instantiate()
	vp.add_child(pm)
	await _frames(2)

	pm.pause()
	await _frames(3)

	var vbox := pm.get_node("MarginContainer/HBoxContainer/VBoxContainer") as VBoxContainer
	var title_lbl := pm.get_node("MarginContainer/VBoxContainer/Label") as Label
	var exit_btn := vbox.get_node("Exit_button") as Button
	var before_info: String = pm.info_label.text
	var before_layout := _capture_layout(vbox)

	assert_test(
		before_info.contains(String(case_cfg["seed"]))
			and before_info.contains("Floor: %d" % int(case_cfg["floor"]))
			and before_info.contains("Enemies Slain: %d" % int(case_cfg["kills"]))
			and before_info.contains("Coins: %d" % int(case_cfg["coins"])),
		"%s: info_label displays full run stats before click" % tag
	)

	pm.save_seed_btn.pressed.emit()
	await _frames(3)

	var seed_str: String = String(case_cfg["seed"])
	assert_test(pm.info_label.text == before_info, "%s: info_label text is preserved after clicking Record Seed" % tag)
	assert_test(_layout_matches(vbox, before_layout), "%s: vbox and all buttons keep exact rect (no shrink/shift)" % tag)
	assert_test(
		pm.save_seed_btn.text == pm.SAVE_SEED_LABEL_RECORDED
			and pm.seed_toast_panel.visible
			and pm.seed_toast_label.text.contains(seed_str)
			and pm.seed_toast_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"%s: separate feedback shows on button and non-blocking toast" % tag
	)
	var view_rect := Rect2(Vector2.ZERO, Vector2(vp_size))
	var toast_rect: Rect2 = pm.seed_toast_panel.get_global_rect()
	assert_test(
		_rect_inside(view_rect, toast_rect) and not toast_rect.intersects(title_lbl.get_global_rect()),
		"%s: toast stays inside viewport and does not overlap title" % tag
	)
	if vp_size.y >= 648:
		assert_test(not toast_rect.intersects(exit_btn.get_global_rect()), "%s: toast sits cleanly below Exit button" % tag)
	assert_test(
		not GameManager.saved_seeds.is_empty() and String(GameManager.saved_seeds[0].get("seed", "")) == seed_str,
		"%s: seed is recorded at top of Chronicles" % tag
	)
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		assert_test(DisplayServer.clipboard_get() == seed_str, "%s: seed is copied to clipboard" % tag)

	# Repeated click must stay stable and not duplicate Chronicles entries
	pm.save_seed_btn.pressed.emit()
	await _frames(2)
	assert_test(
		_layout_matches(vbox, before_layout) and _count_seed_occurrences(seed_str) == 1,
		"%s: repeated click keeps layout identical and avoids duplicate seed entry" % tag
	)

	pm.resume()
	vp.queue_free()
	await _frames(2)

func _test_game_over_menu_case(vp_size: Vector2i, case_cfg: Dictionary) -> void:
	var tag := "GameOverMenu %dx%d [%s]" % [vp_size.x, vp_size.y, String(case_cfg["label"])]
	_apply_run_state(case_cfg)
	var vp := SubViewport.new()
	vp.size = vp_size
	vp.gui_disable_input = true
	add_child(vp)

	var go: Control = (load(GAME_OVER_SCENE) as PackedScene).instantiate()
	vp.add_child(go)
	await _frames(2)

	go.pause()
	await _frames(3)

	var vbox := go.get_node("MarginContainer/HBoxContainer/VBoxContainer") as VBoxContainer
	var title_lbl := go.get_node("MarginContainer/VBoxContainer/Label") as Label
	var exit_btn := vbox.get_node("Exit_button") as Button
	var before_summary: String = go.summary_label.text
	var before_layout := _capture_layout(vbox)

	assert_test(
		before_summary.contains(String(case_cfg["seed"]))
			and before_summary.contains("Floor Reached: %d" % int(case_cfg["floor"]))
			and before_summary.contains("Enemies Slain: %d" % int(case_cfg["kills"]))
			and before_summary.contains("Coins: %d" % int(case_cfg["coins"])),
		"%s: summary_label displays 2-line run stats before click" % tag
	)

	go.save_seed_btn.pressed.emit()
	await _frames(3)

	var seed_str: String = String(case_cfg["seed"])
	assert_test(go.summary_label.text == before_summary, "%s: summary_label text is preserved after clicking Record Seed" % tag)
	assert_test(_layout_matches(vbox, before_layout), "%s: vbox and all buttons keep exact horizontal and vertical rect" % tag)
	assert_test(
		go.save_seed_btn.text == go.SAVE_SEED_LABEL_RECORDED
			and go.seed_toast_panel.visible
			and go.seed_toast_label.text.contains(seed_str)
			and go.seed_toast_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"%s: separate feedback shows on button and non-blocking toast" % tag
	)
	var view_rect := Rect2(Vector2.ZERO, Vector2(vp_size))
	var toast_rect: Rect2 = go.seed_toast_panel.get_global_rect()
	assert_test(
		_rect_inside(view_rect, toast_rect) and not toast_rect.intersects(title_lbl.get_global_rect()),
		"%s: toast stays inside viewport and does not overlap title" % tag
	)
	if vp_size.y >= 648:
		assert_test(not toast_rect.intersects(exit_btn.get_global_rect()), "%s: toast sits cleanly below Exit button" % tag)
	assert_test(
		not GameManager.saved_seeds.is_empty() and String(GameManager.saved_seeds[0].get("seed", "")) == seed_str,
		"%s: seed is recorded at top of Chronicles" % tag
	)

	go.save_seed_btn.pressed.emit()
	await _frames(2)
	assert_test(
		_layout_matches(vbox, before_layout) and _count_seed_occurrences(seed_str) == 1,
		"%s: repeated click keeps layout identical and avoids duplicate seed entry" % tag
	)

	get_tree().paused = false
	vp.queue_free()
	await _frames(2)

func _test_pause_menu_lifecycle_and_auto_reset() -> void:
	print("--- PauseMenu lifecycle reset & pause-safe auto-reset ---")
	_apply_run_state(SEED_CASES[0])
	var vp := SubViewport.new()
	vp.size = Vector2i(1152, 648)
	vp.gui_disable_input = true
	add_child(vp)

	var pm: Control = (load(PAUSE_SCENE) as PackedScene).instantiate()
	vp.add_child(pm)
	await _frames(2)

	pm.pause()
	await _frames(2)
	var vbox := pm.get_node("MarginContainer/HBoxContainer/VBoxContainer") as VBoxContainer
	var before_layout := _capture_layout(vbox)

	# Clicking then resuming immediately resets feedback
	pm.save_seed_btn.pressed.emit()
	await _frames(2)
	pm.resume()
	await _frames(2)
	assert_test(
		not pm.visible and not get_tree().paused
			and pm.save_seed_btn.text == pm.SAVE_SEED_LABEL_DEFAULT
			and not pm.seed_toast_panel.visible,
		"PauseMenu resume() immediately clears seed recorded feedback"
	)

	# Re-opening and clicking auto-resets while tree stays paused
	pm.pause()
	await _frames(2)
	pm.save_seed_btn.pressed.emit()
	await _frames(2)
	assert_test(get_tree().paused and pm.seed_toast_panel.visible, "PauseMenu feedback is active while game is paused")
	await get_tree().create_timer(pm.SEED_FEEDBACK_HOLD_SEC + pm.SEED_FEEDBACK_FADE_SEC + 0.25, true).timeout
	await _frames(2)
	assert_test(
		get_tree().paused
			and pm.save_seed_btn.text == pm.SAVE_SEED_LABEL_DEFAULT
			and not pm.seed_toast_panel.visible
			and _layout_matches(vbox, before_layout),
		"PauseMenu feedback auto-resets cleanly while paused with zero layout change"
	)

	pm.resume()
	vp.queue_free()
	await _frames(2)

func _test_game_over_menu_lifecycle_and_auto_reset() -> void:
	print("--- GameOverMenu lifecycle reset & pause-safe auto-reset ---")
	_apply_run_state(SEED_CASES[0])
	var vp := SubViewport.new()
	vp.size = Vector2i(1152, 648)
	vp.gui_disable_input = true
	add_child(vp)

	var go: Control = (load(GAME_OVER_SCENE) as PackedScene).instantiate()
	vp.add_child(go)
	await _frames(2)

	go.pause()
	await _frames(2)
	var vbox := go.get_node("MarginContainer/HBoxContainer/VBoxContainer") as VBoxContainer
	var before_layout := _capture_layout(vbox)

	# Re-opening pause() resets any active feedback
	go.save_seed_btn.pressed.emit()
	await _frames(2)
	go.pause()
	await _frames(2)
	assert_test(
		go.save_seed_btn.text == go.SAVE_SEED_LABEL_DEFAULT and not go.seed_toast_panel.visible,
		"GameOverMenu pause() resets previous feedback state cleanly"
	)

	# Clicking auto-resets while tree stays paused
	go.save_seed_btn.pressed.emit()
	await _frames(2)
	assert_test(get_tree().paused and go.seed_toast_panel.visible, "GameOverMenu feedback is active while game is paused")
	await get_tree().create_timer(go.SEED_FEEDBACK_HOLD_SEC + go.SEED_FEEDBACK_FADE_SEC + 0.25, true).timeout
	await _frames(2)
	assert_test(
		get_tree().paused
			and go.save_seed_btn.text == go.SAVE_SEED_LABEL_DEFAULT
			and not go.seed_toast_panel.visible
			and _layout_matches(vbox, before_layout),
		"GameOverMenu feedback auto-resets cleanly while paused with zero layout change"
	)

	get_tree().paused = false
	vp.queue_free()
	await _frames(2)
