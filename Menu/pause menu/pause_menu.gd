extends Control

const UITheme = preload("res://Scene/UI/UITheme.gd")

var info_label: Label = null
var mute_btn: Button = null
var bgm_slider: HSlider = null
var sfx_slider: HSlider = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_extra_pause_controls()
	hide()

func _build_extra_pause_controls() -> void:
	var bg_rect := get_node_or_null("ColorRect") as ColorRect
	if bg_rect != null:
		bg_rect.color = Color(0.03, 0.04, 0.08, 0.78)

	var top_vbox := get_node_or_null("MarginContainer/VBoxContainer") as VBoxContainer
	if top_vbox != null:
		top_vbox.add_theme_constant_override("separation", 40)

	var title_lbl := get_node_or_null("MarginContainer/VBoxContainer/Label") as Label
	if title_lbl != null:
		title_lbl.text = "EXPEDITION PAUSED"
		UITheme.style_title_label(title_lbl, 46, Color(1.0, 0.86, 0.35))

	var vbox := $MarginContainer/HBoxContainer/VBoxContainer as VBoxContainer
	if vbox == null:
		return
	vbox.add_theme_constant_override("separation", 10)

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 4, 14, 8))
	vbox.add_child(info_panel)
	vbox.move_child(info_panel, 1)

	var info_hbox := HBoxContainer.new()
	info_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	info_label = Label.new()
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.style_header_label(info_label, 14, UITheme.COLOR_TEXT_GOLD)
	info_hbox.add_child(info_label)
	info_panel.add_child(info_hbox)

	var resume_btn := vbox.get_node_or_null("Resume_button") as Button
	if resume_btn != null:
		resume_btn.text = "RESUME EXPEDITION"
		resume_btn.custom_minimum_size = Vector2(260, 38)
		UITheme.style_button(resume_btn, "", UITheme.COLOR_GOLD_BORDER_HOVER, UITheme.COLOR_BG_DARK, 14)

	var restart_btn := vbox.get_node_or_null("Restart_button") as Button
	if restart_btn != null:
		restart_btn.text = "RETRY CURRENT SEED"
		restart_btn.custom_minimum_size = Vector2(260, 38)
		UITheme.style_button(restart_btn, "", UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 14)

	var save_seed_btn := UITheme.create_button("RECORD SEED TO CHRONICLES", "", Vector2(260, 36), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	save_seed_btn.pressed.connect(func():
		if get_node_or_null("/root/GameManager") != null:
			DisplayServer.clipboard_set(GameManager.current_seed)
			GameManager.save_seed_entry(GameManager.current_seed)
			info_label.text = "Dungeon seed recorded: " + GameManager.current_seed
	)
	vbox.add_child(save_seed_btn)

	var new_seed_btn := UITheme.create_button("EMBARK ON NEW EXPEDITION", "", Vector2(260, 36), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	new_seed_btn.pressed.connect(func():
		get_tree().paused = false
		if get_node_or_null("/root/GameManager") != null:
			var s: String = GameManager.generate_random_seed()
			GameManager.replay_seed_run(s, GameManager.selected_character_index)
		else:
			get_tree().reload_current_scene()
	)
	vbox.add_child(new_seed_btn)

	var menu_btn := UITheme.create_button("RETURN TO MAIN MENU", "", Vector2(260, 36), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	menu_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://Menu/main menu/main_menu.tscn")
	)
	vbox.add_child(menu_btn)

	# Compact Audio Controls (Mute + BGM / SFX volume sliders)
	var audio_panel := PanelContainer.new()
	audio_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER_MUTED, 1, 4, 12, 8))
	vbox.add_child(audio_panel)

	var audio_vbox := VBoxContainer.new()
	audio_vbox.add_theme_constant_override("separation", 6)
	audio_panel.add_child(audio_vbox)

	var am = get_node_or_null("/root/AudioManager")
	var muted_now: bool = (am != null and am.is_muted)
	mute_btn = UITheme.create_button("AUDIO: OFF" if muted_now else "AUDIO: ON", "", Vector2(236, 28), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 12)
	mute_btn.pressed.connect(func():
		var audio = get_node_or_null("/root/AudioManager")
		if audio != null:
			var m: bool = audio.toggle_mute()
			mute_btn.text = "AUDIO: OFF" if m else "AUDIO: ON"
	)
	audio_vbox.add_child(mute_btn)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 8)
	var bgm_lbl := Label.new()
	bgm_lbl.text = "BGM"
	bgm_lbl.custom_minimum_size = Vector2(36, 0)
	UITheme.style_header_label(bgm_lbl, 12, UITheme.COLOR_TEXT_GOLD)
	bgm_row.add_child(bgm_lbl)
	bgm_slider = HSlider.new()
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 1.0
	bgm_slider.step = 0.05
	bgm_slider.value = am.bgm_volume_linear if am != null else 0.5
	bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_slider.value_changed.connect(func(v: float):
		var audio = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("set_bgm_volume_linear"):
			audio.set_bgm_volume_linear(v)
	)
	bgm_row.add_child(bgm_slider)
	audio_vbox.add_child(bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 8)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "SFX"
	sfx_lbl.custom_minimum_size = Vector2(36, 0)
	UITheme.style_header_label(sfx_lbl, 12, UITheme.COLOR_TEXT_GOLD)
	sfx_row.add_child(sfx_lbl)
	sfx_slider = HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = am.sfx_volume_linear if am != null else 0.7
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_slider.value_changed.connect(func(v: float):
		var audio = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("set_sfx_volume_linear"):
			audio.set_sfx_volume_linear(v)
	)
	sfx_row.add_child(sfx_slider)
	audio_vbox.add_child(sfx_row)

	var exit_btn := vbox.get_node_or_null("Exit_button") as Button
	if exit_btn != null:
		exit_btn.text = "ABANDON EXPEDITION & QUIT"
		exit_btn.custom_minimum_size = Vector2(260, 36)
		UITheme.style_danger_button(exit_btn, "", 13)
		vbox.move_child(exit_btn, vbox.get_child_count() - 1)

func _unhandled_input(event: InputEvent) -> void:
	var game_over_menu := get_tree().get_first_node_in_group("game_over_menu")
	if game_over_menu != null and game_over_menu.is_visible_in_tree():
		return
	var gm := get_node_or_null("/root/GameManager")
	if event.is_action_pressed("esc") and not event.is_echo():
		if visible:
			resume()
			get_viewport().set_input_as_handled()
		elif not get_tree().paused and (gm == null or not bool(gm.get("hall_selecting"))):
			pause()
			get_viewport().set_input_as_handled()

func resume() -> void:
	get_tree().paused = false
	hide()

func pause() -> void:
	if info_label != null and get_node_or_null("/root/GameManager") != null:
		info_label.text = "Seed: %s  •  Floor: %d  •  Enemies Slain: %d  •  Coins: %d" % [
			GameManager.current_seed, GameManager.current_level, GameManager.enemies_killed, GameManager.coins
		]
	var am = get_node_or_null("/root/AudioManager")
	if am != null:
		if mute_btn != null:
			mute_btn.text = "AUDIO: OFF" if am.is_muted else "AUDIO: ON"
		if bgm_slider != null:
			bgm_slider.set_value_no_signal(am.bgm_volume_linear)
		if sfx_slider != null:
			sfx_slider.set_value_no_signal(am.sfx_volume_linear)
	show()
	get_tree().paused = true

func _on_resume_button_pressed() -> void:
	resume()

func _on_restart_button_pressed() -> void:
	get_tree().paused = false
	if get_node_or_null("/root/GameManager") != null:
		GameManager.replay_seed_run(GameManager.current_seed, GameManager.selected_character_index)
	else:
		get_tree().reload_current_scene()

func _on_exit_button_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()
