class_name MainMenu
extends Control

const UITheme = preload("res://Scene/UI/UITheme.gd")
const GameManagerScript = preload("res://Scene/GameManager.gd")

@onready var start_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Start_button as Button
@onready var exit_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Exit_button as Button

var saved_list_vbox: VBoxContainer = null
var history_list_vbox: VBoxContainer = null
var seed_modal: PanelContainer = null
var lore_modal: PanelContainer = null
var help_modal: PanelContainer = null
var history_hdr_label: Label = null
var help_scroll: ScrollContainer = null
var help_body: Label = null
## SETTINGS > DUNGEON SEED (thay cho ô nhập seed từng nằm ngay ngoài menu chính)
var settings_modal: PanelContainer = null
var seed_random_btn: Button = null
var seed_custom_btn: Button = null
var seed_input: LineEdit = null
var seed_save_btn: Button = null
var seed_status_lbl: Label = null

## Các modal (lưu trữ seed, cốt truyện, điều khiển, cài đặt) luôn nằm gọn trong màn hình: kích thước thiết kế dưới đây,
## nhưng thu nhỏ khi cửa sổ hẹp / thấp hơn (chừa MODAL_MARGIN mỗi cạnh), căn giữa, tự tính lại khi đổi cỡ cửa sổ.
## Nội dung dài tự xuống dòng và cuộn dọc bên trong modal, nên không đẩy modal hay nút Close ra ngoài.
const MODAL_MARGIN := 16.0
const SEED_MODAL_SIZE := Vector2(720, 430)
const LORE_MODAL_SIZE := Vector2(700, 440)
const HELP_MODAL_SIZE := Vector2(680, 460)
const SETTINGS_MODAL_SIZE := Vector2(620, 250)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if get_node_or_null("/root/AudioManager") != null:
		AudioManager.play_bgm("menu")
	if not start_button.pressed.is_connected(_on_start_button_pressed):
		start_button.pressed.connect(_on_start_button_pressed)
	if not exit_button.pressed.is_connected(_on_exit_button_pressed):
		exit_button.pressed.connect(_on_exit_button_pressed)

	_enhance_main_menu_ui()

func _enhance_main_menu_ui() -> void:
	var bg_rect := get_node_or_null("TextureRect") as TextureRect
	if bg_rect != null:
		bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED

	# Nút Bật/Tắt Nhạc nền ở góc trên phải Main Menu
	var is_muted_init: bool = (get_node_or_null("/root/AudioManager") != null and AudioManager.is_muted)
	var audio_btn := UITheme.create_button(
		"Audio: Off" if is_muted_init else "Audio: On",
		"",
		Vector2(120, 34),
		UITheme.COLOR_GOLD_BORDER,
		UITheme.COLOR_BG_DARK,
		13
	)
	audio_btn.anchor_left = 1.0
	audio_btn.anchor_right = 1.0
	audio_btn.offset_left = -140.0
	audio_btn.offset_right = -20.0
	audio_btn.offset_top = 18.0
	audio_btn.offset_bottom = 52.0
	audio_btn.pressed.connect(func():
		if get_node_or_null("/root/AudioManager") != null:
			var m: bool = AudioManager.toggle_mute()
			audio_btn.text = "Audio: Off" if m else "Audio: On"
	)
	add_child(audio_btn)

	# Compact BGM / SFX volume popover tucked under top-right audio controls
	var vol_panel := PanelContainer.new()
	vol_panel.visible = false
	vol_panel.anchor_left = 1.0
	vol_panel.anchor_right = 1.0
	vol_panel.offset_left = -210.0
	vol_panel.offset_right = -20.0
	vol_panel.offset_top = 58.0
	vol_panel.offset_bottom = 128.0
	vol_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 4, 10, 8))
	add_child(vol_panel)

	var vol_vbox := VBoxContainer.new()
	vol_vbox.add_theme_constant_override("separation", 6)
	vol_panel.add_child(vol_vbox)

	var am_init = get_node_or_null("/root/AudioManager")
	for pair in [["BGM", "bgm"], ["SFX", "sfx"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.text = pair[0]
		lbl.custom_minimum_size = Vector2(34, 0)
		UITheme.style_header_label(lbl, 11, UITheme.COLOR_TEXT_GOLD)
		row.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if am_init != null:
			sl.value = am_init.bgm_volume_linear if pair[1] == "bgm" else am_init.sfx_volume_linear
		else:
			sl.value = 0.5 if pair[1] == "bgm" else 0.7
		var kind: String = pair[1]
		sl.value_changed.connect(func(v: float):
			var audio = get_node_or_null("/root/AudioManager")
			if audio == null:
				return
			if kind == "bgm" and audio.has_method("set_bgm_volume_linear"):
				audio.set_bgm_volume_linear(v)
			elif kind == "sfx" and audio.has_method("set_sfx_volume_linear"):
				audio.set_sfx_volume_linear(v)
		)
		row.add_child(sl)
		vol_vbox.add_child(row)

	var vol_btn := UITheme.create_button("Vol", "", Vector2(56, 34), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 12)
	vol_btn.anchor_left = 1.0
	vol_btn.anchor_right = 1.0
	vol_btn.offset_left = -202.0
	vol_btn.offset_right = -146.0
	vol_btn.offset_top = 18.0
	vol_btn.offset_bottom = 52.0
	vol_btn.pressed.connect(func(): vol_panel.visible = not vol_panel.visible)
	add_child(vol_btn)

	var top_vbox := get_node_or_null("MarginContainer/VBoxContainer") as VBoxContainer
	if top_vbox != null:
		top_vbox.add_theme_constant_override("separation", 6)

	var title_lbl := get_node_or_null("MarginContainer/VBoxContainer/Label") as Label
	if title_lbl != null:
		title_lbl.text = "KEEP FIGHTING & EARNING"
		UITheme.style_title_label(title_lbl, 54, Color(1.0, 0.88, 0.36))

		var sub_lbl := Label.new()
		sub_lbl.text = "CHRONICLES OF MIDDLE-EARTH: MINES OF MORIA"
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.style_header_label(sub_lbl, 16, Color(0.62, 0.90, 1.0))
		top_vbox.add_child(sub_lbl)

	var sep3 := get_node_or_null("MarginContainer/HBoxContainer/VBoxContainer/Seperator3") as Control
	if sep3 != null:
		sep3.visible = false

	var menu_vbox := $MarginContainer/HBoxContainer/VBoxContainer as VBoxContainer
	menu_vbox.add_theme_constant_override("separation", 10)

	# 1. Start Button
	start_button.text = "START EXPEDITION"
	start_button.custom_minimum_size = Vector2(360, 44)
	UITheme.style_button(start_button, "", UITheme.COLOR_GOLD_BORDER_HOVER, UITheme.COLOR_BG_DARK, 16)

	# 2. Archives Button (ô nhập seed đã chuyển vào SETTINGS)
	var seed_mgr_btn := UITheme.create_button("SAVED SEEDS & COMBAT REPLAYS", "", Vector2(360, 40), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 14)
	seed_mgr_btn.pressed.connect(func():
		_refresh_seed_lists()
		seed_modal.visible = true
		lore_modal.visible = false
		help_modal.visible = false
		settings_modal.visible = false
	)
	menu_vbox.add_child(seed_mgr_btn)
	menu_vbox.move_child(seed_mgr_btn, 1)

	# 3. Info Row: Lore & Controls
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 8)
	menu_vbox.add_child(info_row)
	menu_vbox.move_child(info_row, 2)

	var lore_btn := UITheme.create_button("LORE & CHRONICLES", "", Vector2(176, 38), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	lore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lore_btn.pressed.connect(func():
		lore_modal.visible = true
		seed_modal.visible = false
		help_modal.visible = false
		settings_modal.visible = false
	)
	info_row.add_child(lore_btn)

	var help_btn := UITheme.create_button("CONTROLS & MECHANICS", "", Vector2(176, 38), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_btn.pressed.connect(func():
		help_modal.visible = true
		seed_modal.visible = false
		lore_modal.visible = false
		settings_modal.visible = false
	)
	info_row.add_child(help_btn)

	# 4. Settings: chọn seed ngẫu nhiên hoặc nhập seed tự chọn cho chuyến thám hiểm mới
	var settings_btn := UITheme.create_button("SETTINGS", "", Vector2(360, 38), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	settings_btn.pressed.connect(func():
		_refresh_seed_settings()
		settings_modal.visible = true
		seed_modal.visible = false
		lore_modal.visible = false
		help_modal.visible = false
	)
	menu_vbox.add_child(settings_btn)
	menu_vbox.move_child(settings_btn, 3)

	# 5. Quit Game Button
	exit_button.text = "QUIT GAME"
	exit_button.custom_minimum_size = Vector2(360, 38)
	UITheme.style_button(exit_button, "", UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 14)

	_build_seed_and_replay_modal()
	_build_lore_modal()
	_build_help_modal()
	_build_settings_modal()
	fit_modals()
	if not get_viewport().size_changed.is_connected(fit_modals):
		get_viewport().size_changed.connect(fit_modals)

## Đặt lại kích thước + vị trí của các modal theo khung nhìn hiện tại.
func fit_modals() -> void:
	_fit_modal(seed_modal, SEED_MODAL_SIZE)
	_fit_modal(lore_modal, LORE_MODAL_SIZE)
	_fit_modal(help_modal, HELP_MODAL_SIZE)
	_fit_modal(settings_modal, SETTINGS_MODAL_SIZE)

## Căn giữa `modal` với kích thước `design`, kẹp trong khung nhìn (trừ MODAL_MARGIN mỗi cạnh).
func _fit_modal(modal: Control, design: Vector2) -> void:
	if modal == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var w: float = floorf(minf(design.x, maxf(0.0, vp.x - MODAL_MARGIN * 2.0)))
	var h: float = floorf(minf(design.y, maxf(0.0, vp.y - MODAL_MARGIN * 2.0)))
	modal.anchor_left = 0.5
	modal.anchor_right = 0.5
	modal.anchor_top = 0.5
	modal.anchor_bottom = 0.5
	modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	modal.offset_left = -floorf(w / 2.0)
	modal.offset_right = w - floorf(w / 2.0)
	modal.offset_top = -floorf(h / 2.0)
	modal.offset_bottom = h - floorf(h / 2.0)

## Tiêu đề modal: chữ dài thì cắt bớt (…) thay vì đẩy nút Close ra ngoài.
func _style_modal_title(lbl: Label) -> void:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _build_seed_and_replay_modal() -> void:
	seed_modal = PanelContainer.new()
	seed_modal.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 6, 16, 14))
	seed_modal.visible = false
	add_child(seed_modal)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	seed_modal.add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "DUNGEON ARCHIVES & COMBAT REPLAYS"
	UITheme.style_header_label(title_lbl, 16, UITheme.COLOR_TEXT_GOLD)
	_style_modal_title(title_lbl)
	header.add_child(title_lbl)

	var close_btn := UITheme.create_danger_button("Close", "", Vector2(84, 30), 12)
	close_btn.pressed.connect(func(): seed_modal.visible = false)
	header.add_child(close_btn)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_vbox.add_child(cols)

	# Column 1: Saved Seeds
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_DARK, UITheme.COLOR_GOLD_BORDER_MUTED, 1, 4, 10, 8))
	cols.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	var l_hdr := Label.new()
	l_hdr.text = "SAVED SEEDS:"
	UITheme.style_header_label(l_hdr, 13, UITheme.COLOR_TEXT_GOLD)
	left_vbox.add_child(l_hdr)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(l_scroll)

	saved_list_vbox = VBoxContainer.new()
	saved_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saved_list_vbox.add_theme_constant_override("separation", 6)
	l_scroll.add_child(saved_list_vbox)

	# Column 2: Run History & Replays
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_DARK, UITheme.COLOR_GOLD_BORDER_MUTED, 1, 4, 10, 8))
	cols.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_vbox)

	history_hdr_label = Label.new()
	history_hdr_label.text = "EXPEDITION HISTORY & REPLAYS (Saved: 0/10):"
	UITheme.style_header_label(history_hdr_label, 13, UITheme.COLOR_TEXT_GOLD)
	history_hdr_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_vbox.add_child(history_hdr_label)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_vbox.add_child(r_scroll)

	history_list_vbox = VBoxContainer.new()
	history_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_list_vbox.add_theme_constant_override("separation", 6)
	r_scroll.add_child(history_list_vbox)

func _refresh_seed_lists() -> void:
	if saved_list_vbox == null or history_list_vbox == null:
		return
	for c in saved_list_vbox.get_children():
		c.queue_free()
	for c in history_list_vbox.get_children():
		c.queue_free()

	if get_node_or_null("/root/GameManager") == null:
		return

	for item in GameManager.saved_seeds:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_DARK, UITheme.COLOR_GOLD_BORDER_MUTED, 1, 4, 8, 6))
		var row := _make_card_body(card)

		var s_val: String = String(item.get("seed", "ALOALO1234"))
		var h_idx: int = int(item.get("hero_idx", 2))

		_add_card_label(card, "%s\n%s" % [s_val, String(item.get("note", ""))])

		var play_btn := UITheme.create_button("Play", "", Vector2(76, 28), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 12)
		play_btn.pressed.connect(func():
			GameManager.replay_seed_run(s_val, h_idx)
		)
		row.add_child(play_btn)

		var del_btn := UITheme.create_danger_button("Del", "", Vector2(50, 28), 11)
		del_btn.tooltip_text = "Delete this seed"
		del_btn.pressed.connect(func():
			GameManager.remove_saved_seed(s_val)
			_refresh_seed_lists()
		)
		row.add_child(del_btn)
		saved_list_vbox.add_child(card)

	if GameManager.run_history.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No combat history recorded.\nComplete an expedition to record a replay."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		history_list_vbox.add_child(empty_lbl)
	else:
		for run_item in GameManager.run_history:
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_DARK, UITheme.COLOR_GOLD_BORDER_MUTED, 1, 4, 8, 6))
			var row := _make_card_body(card)

			var s_val: String = String(run_item.get("seed", "ALOALO1234"))
			var h_idx: int = int(run_item.get("hero_idx", 2))
			var h_name: String = String(run_item.get("hero_name", "Hero"))
			var flr: int = int(run_item.get("floor", 1))
			var kills: int = int(run_item.get("kills", 0))
			var run_coins: int = int(run_item.get("coins", 0))

			_add_card_label(card, "%s • Seed: %s\nFloor: %d • Foes Slain: %d • Coins: %d" % [h_name, s_val, flr, kills, run_coins])

			var seed_btn := UITheme.create_button("Retry", "", Vector2(76, 28), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 11)
			seed_btn.pressed.connect(func():
				GameManager.replay_seed_run(s_val, h_idx)
			)
			row.add_child(seed_btn)

			if bool(run_item.get("has_replay", false)):
				var watch_btn := UITheme.create_button("Replay", "", Vector2(76, 28), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 11)
				watch_btn.pressed.connect(func():
					GameManager.start_action_replay(run_item)
				)
				row.add_child(watch_btn)

				var del_replay_btn := UITheme.create_danger_button("Del", "", Vector2(50, 28), 11)
				del_replay_btn.tooltip_text = "Delete replay data to free memory"
				del_replay_btn.pressed.connect(func():
					GameManager.delete_replay(run_item)
					_refresh_seed_lists()
				)
				row.add_child(del_replay_btn)

			history_list_vbox.add_child(card)

	if history_hdr_label != null:
		history_hdr_label.text = "EXPEDITION HISTORY & REPLAYS (Saved: %d/10):" % GameManager.get_saved_replays_count()

## Thẻ trong danh sách seed / lịch sử: chữ ở trên (tự xuống dòng theo bề ngang cột), hàng nút ở dưới căn phải,
## để dòng chữ dài không đẩy nút Play / Retry / Replay / Del ra ngoài cột. Trả về hàng nút.
func _make_card_body(card: PanelContainer) -> HBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Body"
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	return row

func _add_card_label(card: PanelContainer, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	var box: Node = card.get_node("Body")
	box.add_child(lbl)
	box.move_child(lbl, 0)

func _build_lore_modal() -> void:
	lore_modal = PanelContainer.new()
	lore_modal.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 6, 18, 14))
	lore_modal.visible = false
	add_child(lore_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	lore_modal.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var h_title := Label.new()
	h_title.text = "CHRONICLES OF MIDDLE-EARTH: MINES OF MORIA"
	UITheme.style_header_label(h_title, 15, UITheme.COLOR_TEXT_GOLD)
	_style_modal_title(h_title)
	header.add_child(h_title)

	var close_btn := UITheme.create_danger_button("Close", "", Vector2(84, 30), 12)
	close_btn.pressed.connect(func(): lore_modal.visible = false)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var content_vbox := VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(content_vbox)

	var story_lbl := Label.new()
	story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_lbl.add_theme_font_size_override("font_size", 13)
	story_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_PRIMARY)
	story_lbl.text = GameManager.WORLD_LORE["story"] + "\n\n" + \
		"• NINE CHAMPIONS OF THE FELLOWSHIP VANGUARD:\n" + \
		"  1. Pyrois — Knight of the White Tower: Vitality 4, Armor 4, Damage 1. Wields the Blade of Andúril and Gondor Aegis, initiating Sovereign Rush.\n" + \
		"  2. Olaf — Dwarven Berserker of Erebor: Vitality 6, Armor 1, Damage 2. Swings the Greataxe of Khazad-dûm, unleashing Durin's Wrath to double strike damage.\n" + \
		"  3. Miya — Mirkwood Elven Archer: Vitality 3, Armor 1, Damage 1. Draws the Galadhrim Bow from afar, bombarding hordes with Orthanc Fire.\n" + \
		"  4. Charlotte — Dúnedain Shadow Ranger: Vitality 5, Armor 0, Damage 2. Brandishes the Twin Blades of Narsil with Triple Flurry and evasive Shadow Step.\n" + \
		"  5. Yugi / Atem — Pharaoh Summoner: Vitality 5, Armor 1, Damage 1. Summons monsters from his Duel Deck, guards with Shift, and unleashes a random Special Summon with Q.\n" + \
		"  6. Doraemon — Gadget Cat of the 22nd Century: Vitality 5, Armor 2, Damage 1. Fights with his whole 4D Pocket: 20 gadgets on 10 pages, 6 friends on Take-copters and 10 super moves powered by a 3-bar gauge.\n" + \
		"  7. Hoshimi Miyabi — Frost Swordswoman: Vitality 4, Armor 2, Damage 1. A 3-hit frost combo, an icy dash slash, a charged Frost Wave and the Frost Bloom ice spikes, with an ice spirit firing bolts at her side.\n" + \
		"  8. Lương Thơ — Twin Gunblade Duelist: Vitality 5, Armor 2, Damage 1. Stabs, swings and smashes with twin tonfa-gunblades, fires both barrels, and transforms into her empowered white-haired White Moon form.\n" + \
		"  9. Ada Wong — Crimson Espionage Agent: Vitality 4, Armor 2, Damage 1. Fires a Blacktail Silenced Pistol, sweeps foes with a 180-Degree Fan Kick, and vaults onto weakened targets with Crimson Neck-Clamp Takedown.\n\n" + \
		"• THE SHADOW LEGION OF MORIA:\n" + \
		"  - Hostile Ranks: Moria Orcs, Armored Uruk-hai, Barrow-wight Remains, Minas Morgul Bone Archers, Angmar Blood Bats, and Warg-breed Werewolves.\n" + \
		"  - Dungeon Overlords: The Necromancer of Dol Guldur summoning toxic shades, the ruthless Warg Rider Chieftain, and the Skeleton King of the Barrow-Downs."
	content_vbox.add_child(story_lbl)

func _build_help_modal() -> void:
	help_modal = PanelContainer.new()
	help_modal.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 6, 18, 14))
	help_modal.visible = false
	add_child(help_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	help_modal.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var h_title := Label.new()
	h_title.text = "COMBAT CONTROLS & MECHANICS"
	UITheme.style_header_label(h_title, 15, UITheme.COLOR_TEXT_GOLD)
	_style_modal_title(h_title)
	header.add_child(h_title)

	var close_top := UITheme.create_danger_button("Close", "", Vector2(84, 30), 12)
	close_top.pressed.connect(func(): help_modal.visible = false)
	header.add_child(close_top)

	# Nội dung cuộn dọc (không cuộn ngang) + tự xuống dòng: dòng dài của Yugi / Doraemon / Miyabi / Lương Thơ
	# không còn kéo giãn modal ra ngoài màn hình.
	help_scroll = ScrollContainer.new()
	help_scroll.name = "HelpScroll"
	help_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(help_scroll)

	var body := Label.new()
	body.name = "HelpBody"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("line_spacing", 4)
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	body.text = """• W, A, S, D: Move your champion in 4 directions
• Left Click: Strike or fire towards mouse cursor
• Key Q: Unleash champion active ability
• Right Click: Shadow Step dash exclusive to Charlotte
• Yugi: Left/Right Click to summon (hold 0.65s to charge), hold Shift to guard, Shift + Click for combo summons
• Doraemon: Mouse Wheel / Z / X switch gadget page, Left / Right Click use the page gadgets, Q friend (or SUPER with a full power bar), F Dorayaki
• Miyabi: Left Click 3-hit combo, Shift dash slash, hold / release Right Click for a Frost Wave, Q Frost Bloom
• Lương Thơ: Left Click combo Stab → Twin Swing → Ground Smash, Right Click Twin Barrels, Q White Moon transformation
• Ada Wong: Left Click Blacktail Silenced Pistol, Right Click 180-Degree Fan Kick, Q Crimson Neck-Clamp Takedown
• Key E: Interact and pick up dropped loot or chests
• Keys 1 to 9: Quick-use potions or equip hotbar items
• Key I or Tab: Toggle Backpack & Equipment screen
• Key M: Expand or minimize the tactical Minimap
• Key ESC: Pause expedition, save seed, or retry"""
	help_scroll.add_child(body)
	help_body = body

## SETTINGS: seed cho mỗi chuyến thám hiểm mới bấm từ START EXPEDITION.
##   RANDOM SEED - mỗi chuyến tung một seed mới (seed đã chơi vẫn nằm trong lịch sử để Retry).
##   CUSTOM SEED - luôn dùng seed người chơi nhập; Save thêm seed đó vào danh sách SAVED SEEDS.
## Lựa chọn được lưu vào file save khi đổi chế độ, nhấn Enter, rời ô nhập hoặc đóng modal.
func _build_settings_modal() -> void:
	settings_modal = PanelContainer.new()
	settings_modal.name = "SettingsModal"
	settings_modal.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_PANEL, UITheme.COLOR_GOLD_BORDER, 2, 6, 18, 14))
	settings_modal.visible = false
	add_child(settings_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	settings_modal.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var h_title := Label.new()
	h_title.text = "SETTINGS"
	UITheme.style_header_label(h_title, 16, UITheme.COLOR_TEXT_GOLD)
	_style_modal_title(h_title)
	header.add_child(h_title)

	var close_btn := UITheme.create_danger_button("Close", "", Vector2(84, 30), 12)
	close_btn.pressed.connect(_close_settings)
	header.add_child(close_btn)

	# cửa sổ thấp: nội dung cuộn dọc bên trong modal thay vì đẩy modal ra ngoài màn hình
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var section := PanelContainer.new()
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COLOR_BG_DARK, UITheme.COLOR_GOLD_BORDER_MUTED, 1, 4, 12, 10))
	scroll.add_child(section)

	var sec_vbox := VBoxContainer.new()
	sec_vbox.add_theme_constant_override("separation", 8)
	section.add_child(sec_vbox)

	var sec_hdr := Label.new()
	sec_hdr.text = "DUNGEON SEED"
	UITheme.style_header_label(sec_hdr, 13, UITheme.COLOR_TEXT_GOLD)
	sec_vbox.add_child(sec_hdr)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	sec_vbox.add_child(mode_row)

	var group := ButtonGroup.new()
	seed_random_btn = _make_seed_mode_button("RANDOM SEED", group)
	seed_random_btn.pressed.connect(func(): _select_seed_mode(GameManagerScript.SEED_MODE_RANDOM))
	mode_row.add_child(seed_random_btn)
	seed_custom_btn = _make_seed_mode_button("CUSTOM SEED", group)
	seed_custom_btn.pressed.connect(func(): _select_seed_mode(GameManagerScript.SEED_MODE_CUSTOM))
	mode_row.add_child(seed_custom_btn)

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 6)
	sec_vbox.add_child(input_row)

	seed_input = LineEdit.new()
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.custom_minimum_size = Vector2(160, 34)
	seed_input.max_length = GameManagerScript.MAX_SEED_LENGTH
	seed_input.placeholder_text = "Enter your dungeon seed..."
	UITheme.style_line_edit(seed_input, 13)
	seed_input.text_changed.connect(_on_seed_text_changed)
	seed_input.text_submitted.connect(func(_t: String): _commit_seed_settings())
	seed_input.focus_exited.connect(_commit_seed_settings)
	input_row.add_child(seed_input)

	seed_save_btn = UITheme.create_button("Save", "", Vector2(85, 34), UITheme.COLOR_GOLD_BORDER, UITheme.COLOR_BG_DARK, 13)
	seed_save_btn.tooltip_text = "Add this seed to Saved Seeds"
	seed_save_btn.pressed.connect(_save_custom_seed_entry)
	input_row.add_child(seed_save_btn)

	seed_status_lbl = Label.new()
	seed_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seed_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_status_lbl.add_theme_font_size_override("font_size", 12)
	sec_vbox.add_child(seed_status_lbl)

	_refresh_seed_settings()

## Nút chọn chế độ seed (bật / tắt theo nhóm): lựa chọn đang bật có viền vàng sáng, chữ vàng.
## Style "pressed" mặc định của UITheme tối hơn bình thường, dễ hiểu nhầm là đang tắt, nên đặt lại ở đây.
func _make_seed_mode_button(text: String, group: ButtonGroup) -> Button:
	var b := UITheme.create_button(text, "", Vector2(170, 36), UITheme.COLOR_GOLD_BORDER_MUTED, UITheme.COLOR_BG_DARK, 13)
	b.toggle_mode = true
	b.button_group = group
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var on := UITheme.make_panel_style(UITheme.COLOR_BG_HOVER, UITheme.COLOR_GOLD_BORDER_HOVER, 3, 4, 12, 7)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_pressed_color", UITheme.COLOR_TEXT_GOLD)
	b.add_theme_color_override("font_hover_pressed_color", UITheme.COLOR_TEXT_GOLD)
	return b

## Đồng bộ modal SETTINGS với GameManager (mở modal, đổi chế độ).
func _refresh_seed_settings() -> void:
	if seed_input == null or get_node_or_null("/root/GameManager") == null:
		return
	var custom: bool = GameManager.seed_mode == GameManagerScript.SEED_MODE_CUSTOM
	seed_random_btn.set_pressed_no_signal(not custom)
	seed_custom_btn.set_pressed_no_signal(custom)
	seed_input.text = GameManager.custom_seed
	seed_input.editable = custom
	seed_input.modulate.a = 1.0 if custom else 0.45
	seed_save_btn.disabled = not custom
	_show_seed_mode_hint()

func _show_seed_mode_hint() -> void:
	if GameManager.seed_mode == GameManagerScript.SEED_MODE_CUSTOM:
		_set_seed_hint("Every new expedition uses seed %s: the same layout, traps, enemies and loot." % GameManager.custom_seed)
	else:
		_set_seed_hint("Every new expedition rolls a fresh random seed. Seeds you played stay in Saved Seeds & Combat Replays for a retry.")

func _set_seed_hint(msg: String, color: Color = UITheme.COLOR_TEXT_MUTED) -> void:
	if seed_status_lbl != null:
		seed_status_lbl.text = msg
		seed_status_lbl.add_theme_color_override("font_color", color)

func _select_seed_mode(mode: String) -> void:
	if get_node_or_null("/root/GameManager") == null:
		return
	GameManager.set_seed_mode(mode)
	_commit_seed_settings()
	_refresh_seed_settings()
	if mode == GameManagerScript.SEED_MODE_CUSTOM and seed_input.is_inside_tree():
		seed_input.grab_focus()
		seed_input.caret_column = seed_input.text.length()

## Gõ seed: chỉ nhận chữ, số, - và _ (dấu cách thành _); seed thực sự dùng được hiện ngay bên dưới.
func _on_seed_text_changed(new_text: String) -> void:
	if get_node_or_null("/root/GameManager") == null:
		return
	if GameManager.set_custom_seed(new_text):
		_show_seed_mode_hint()
	else:
		_set_seed_hint("A seed needs letters, digits, - or _. Keeping %s." % GameManager.custom_seed, Color(1.0, 0.55, 0.45))

## Chốt seed đang nhập (ô trống / toàn ký tự lạ thì giữ seed cũ) và lưu Settings vào file save.
func _commit_seed_settings() -> void:
	# focus_exited có thể đến lúc menu đang rời cây (đổi scene): khi đó không còn gì để chốt
	if not is_inside_tree() or get_node_or_null("/root/GameManager") == null:
		return
	if seed_input != null:
		GameManager.set_custom_seed(seed_input.text)
		if seed_input.text != GameManager.custom_seed:
			seed_input.text = GameManager.custom_seed
	GameManager.save_data_to_disk()

func _save_custom_seed_entry() -> void:
	if get_node_or_null("/root/GameManager") == null:
		return
	_commit_seed_settings()
	GameManager.save_seed_entry(GameManager.custom_seed, "Saved from Settings")
	_refresh_seed_lists()
	_set_seed_hint("Saved seed %s to Saved Seeds!" % GameManager.custom_seed, Color(1.0, 0.90, 0.45))

func _close_settings() -> void:
	_commit_seed_settings()
	_show_seed_mode_hint()
	settings_modal.visible = false

func on_start_pressed() -> void:
	_on_start_button_pressed()

func on_exit_pressed() -> void:
	_on_exit_button_pressed()

func _on_start_button_pressed() -> void:
	# Chọn nhân vật ngay trong Guild Hall (màn "Chọn nhân vật" kiểu Soul Knight) thay cho màn chọn cũ
	# Seed của chuyến mới theo SETTINGS: ngẫu nhiên mỗi lần, hoặc seed tự chọn.
	if get_node_or_null("/root/GameManager") != null:
		if settings_modal != null and settings_modal.visible:
			_close_settings()
		GameManager.start_run_in_hall(GameManager.next_run_seed(), true)
	else:
		get_tree().change_scene_to_file("res://Scene/Map/GuildHall/guild_hall.tscn")

func _on_exit_button_pressed() -> void:
	get_tree().quit()
