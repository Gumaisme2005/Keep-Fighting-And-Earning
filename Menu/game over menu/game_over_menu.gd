extends Control

const UITheme = preload("res://Scene/UI/UITheme.gd")

const SAVE_SEED_LABEL_DEFAULT: String = "RECORD SEED TO CHRONICLES"
const SAVE_SEED_LABEL_RECORDED: String = "SEED RECORDED & COPIED"
const SEED_FEEDBACK_HOLD_SEC: float = 1.8
const SEED_FEEDBACK_FADE_SEC: float = 0.4

var summary_label: Label = null
var save_seed_btn: Button = null
var seed_toast_panel: PanelContainer = null
var seed_toast_label: Label = null
var _seed_feedback_tween: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("game_over_menu")
	_build_extra_gameover_controls()
	hide()

func _build_extra_gameover_controls() -> void:
	var bg_rect := get_node_or_null("ColorRect") as ColorRect
	if bg_rect != null:
		bg_rect.color = Color(0.06, 0.02, 0.04, 0.82)

	var top_vbox := get_node_or_null("MarginContainer/VBoxContainer") as VBoxContainer
	if top_vbox != null:
		top_vbox.add_theme_constant_override("separation", 36)

	var title_lbl := get_node_or_null("MarginContainer/VBoxContainer/Label") as Label
	if title_lbl != null:
		title_lbl.text = "CHAMPION FALLEN"
		UITheme.style_title_label(title_lbl, 48, Color(0.98, 0.28, 0.30))

	var vbox := $MarginContainer/HBoxContainer/VBoxContainer as VBoxContainer
	if vbox == null:
		return
	vbox.add_theme_constant_override("separation", 10)

	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 4, 14, 8))
	vbox.add_child(summary_panel)
	vbox.move_child(summary_panel, 1)

	var sum_hbox := HBoxContainer.new()
	sum_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	summary_label = Label.new()
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.style_header_label(summary_label, 14, UITheme.COLOR_TEXT_GOLD)
	sum_hbox.add_child(summary_label)
	summary_panel.add_child(sum_hbox)

	var replay_same_seed_btn := UITheme.create_button("RETRY CURRENT SEED", "", Vector2(260, 38), UITheme.COLOR_GOLD_BORDER_HOVER, UITheme.COLOR_BG_DARK, 14)
	replay_same_seed_btn.pressed.connect(func():
		get_tree().paused = false
		if get_node_or_null("/root/GameManager") != null:
			GameManager.replay_seed_run(GameManager.current_seed, GameManager.selected_character_index)
		else:
			get_tree().reload_current_scene()
	)
	vbox.add_child(replay_same_seed_btn)

	var watch_replay_btn := UITheme.create_button("WATCH COMBAT REPLAY", "", Vector2(260, 38), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	watch_replay_btn.pressed.connect(func():
		get_tree().paused = false
		if get_node_or_null("/root/GameManager") != null:
			GameManager.start_action_replay()
	)
	vbox.add_child(watch_replay_btn)

	save_seed_btn = UITheme.create_button(SAVE_SEED_LABEL_DEFAULT, "", Vector2(260, 36), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	save_seed_btn.pressed.connect(_on_save_seed_pressed)
	vbox.add_child(save_seed_btn)

	var retry_btn := vbox.get_node_or_null("Retry_button") as Button
	if retry_btn != null:
		retry_btn.text = "SELECT NEW CHAMPION"
		retry_btn.custom_minimum_size = Vector2(260, 36)
		UITheme.style_button(retry_btn, "", UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)

	var menu_btn := UITheme.create_button("RETURN TO MAIN MENU", "", Vector2(260, 36), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	menu_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Menu/main menu/main_menu.tscn")
	)
	vbox.add_child(menu_btn)

	var exit_btn := vbox.get_node_or_null("Exit_button") as Button
	if exit_btn != null:
		exit_btn.text = "ABANDON EXPEDITION & QUIT"
		exit_btn.custom_minimum_size = Vector2(260, 36)
		UITheme.style_danger_button(exit_btn, "", 13)
		vbox.move_child(exit_btn, vbox.get_child_count() - 1)

	_build_seed_toast()

func _build_seed_toast() -> void:
	var toast_anchor := HBoxContainer.new()
	toast_anchor.name = "SeedToastAnchor"
	toast_anchor.anchor_left = 0.0
	toast_anchor.anchor_right = 1.0
	toast_anchor.anchor_top = 1.0
	toast_anchor.anchor_bottom = 1.0
	toast_anchor.offset_left = 12.0
	toast_anchor.offset_right = -12.0
	toast_anchor.offset_top = -54.0
	toast_anchor.offset_bottom = -18.0
	toast_anchor.alignment = BoxContainer.ALIGNMENT_CENTER
	toast_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_anchor)

	seed_toast_panel = PanelContainer.new()
	seed_toast_panel.name = "SeedToastPanel"
	seed_toast_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_toast_panel.add_theme_stylebox_override(
		"panel",
		UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER_HOVER, 2, 4, 14, 6)
	)
	seed_toast_panel.visible = false
	toast_anchor.add_child(seed_toast_panel)

	var toast_hbox := HBoxContainer.new()
	toast_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	toast_hbox.add_theme_constant_override("separation", 8)
	toast_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_toast_panel.add_child(toast_hbox)

	toast_hbox.add_child(UITheme.create_icon_rect("check", 16))

	seed_toast_label = Label.new()
	seed_toast_label.name = "SeedToastLabel"
	seed_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seed_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_header_label(seed_toast_label, 13, UITheme.COLOR_TEXT_GOLD)
	toast_hbox.add_child(seed_toast_label)

func _on_save_seed_pressed() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	var seed_str: String = String(gm.current_seed)
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(seed_str)
	gm.save_seed_entry(seed_str)
	_show_seed_recorded_feedback(seed_str)

func _show_seed_recorded_feedback(seed_str: String) -> void:
	if _seed_feedback_tween != null and _seed_feedback_tween.is_valid():
		_seed_feedback_tween.kill()
	if save_seed_btn != null:
		save_seed_btn.text = SAVE_SEED_LABEL_RECORDED
		save_seed_btn.add_theme_color_override("font_color", UITheme.COLOR_TEXT_GOLD)
	if seed_toast_panel != null and seed_toast_label != null:
		seed_toast_label.text = "Dungeon seed recorded & copied: " + seed_str
		seed_toast_panel.modulate.a = 1.0
		seed_toast_panel.visible = true
	_seed_feedback_tween = create_tween()
	_seed_feedback_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_seed_feedback_tween.tween_interval(SEED_FEEDBACK_HOLD_SEC)
	if seed_toast_panel != null:
		_seed_feedback_tween.tween_property(seed_toast_panel, "modulate:a", 0.0, SEED_FEEDBACK_FADE_SEC)
	_seed_feedback_tween.tween_callback(func():
		_seed_feedback_tween = null
		_clear_seed_feedback_visuals()
	)

func _clear_seed_feedback_visuals() -> void:
	if save_seed_btn != null:
		save_seed_btn.text = SAVE_SEED_LABEL_DEFAULT
		save_seed_btn.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	if seed_toast_panel != null:
		seed_toast_panel.visible = false
		seed_toast_panel.modulate.a = 1.0

func _reset_seed_feedback() -> void:
	if _seed_feedback_tween != null and _seed_feedback_tween.is_valid():
		_seed_feedback_tween.kill()
	_seed_feedback_tween = null
	_clear_seed_feedback_visuals()

func pause() -> void:
	_reset_seed_feedback()
	var pause_menu := get_node_or_null("../pause_menu")
	if pause_menu != null:
		pause_menu.hide()
	if summary_label != null and get_node_or_null("/root/GameManager") != null:
		summary_label.text = "Seed: %s\nFloor Reached: %d   •   Enemies Slain: %d   •   Coins: %d" % [
			GameManager.current_seed, GameManager.current_level, GameManager.enemies_killed, GameManager.coins
		]
	show()
	get_tree().paused = true
	$MarginContainer/HBoxContainer/VBoxContainer/Retry_button.grab_focus()

func _on_retry_button_pressed() -> void:
	get_tree().paused = false
	# chọn lại nhân vật ở Guild Hall (run mới, cùng seed)
	if get_node_or_null("/root/GameManager") != null:
		GameManager.start_run_in_hall(GameManager.current_seed, true)
	else:
		get_tree().change_scene_to_file("res://Scene/Map/GuildHall/guild_hall.tscn")

func _on_exit_button_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()
