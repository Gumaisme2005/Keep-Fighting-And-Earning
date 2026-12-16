extends Area2D

const InventoryManagerScript = preload("res://Scene/Character/InventoryManager.gd")
const VillainMeeting = preload("res://Scene/Cutscene/villain_meeting_cutscene.gd")

var is_ready: bool = false
var is_teleporting: bool = false
var is_player_near: bool = false
var player_node: Node2D = null
var title_label: Label = null
var prompt_label: Label = null
var _prompt_base_y: float = -60.0
var _prompt_bob_t: float = 0.0

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")

func _ready() -> void:
	add_to_group("descent_portals")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	scale = Vector2(0.1, 0.1)
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	title_label = Label.new()
	title_label.name = "TitleLabel"
	title_label.text = "DESCENT GATEWAY"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.position = Vector2(-80, -76)
	title_label.size = Vector2(160, 18)
	title_label.add_theme_font_size_override("font_size", 10)
	title_label.add_theme_color_override("font_color", Color(0.6, 0.95, 1.0))
	title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	title_label.add_theme_constant_override("outline_size", 3)
	add_child(title_label)

	prompt_label = Label.new()
	prompt_label.name = "PromptLabel"
	prompt_label.text = "Press E — Descend"
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.position = Vector2(-120, _prompt_base_y)
	prompt_label.size = Vector2(240, 18)
	prompt_label.add_theme_font_size_override("font_size", 9)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.45))
	prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt_label.add_theme_constant_override("outline_size", 3)
	prompt_label.visible = false
	add_child(prompt_label)

	# Safety delay to finish spawn pop-in before accepting E interaction
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return
	is_ready = true
	for body in get_overlapping_bodies():
		if _is_valid_player(body):
			is_player_near = true
			player_node = body
			break
	_refresh_prompt()

func _process(delta: float) -> void:
	if is_player_near and not _is_valid_player(player_node):
		is_player_near = false
		player_node = null
	_refresh_prompt()
	if prompt_label != null and prompt_label.visible:
		_prompt_bob_t += delta
		prompt_label.position.y = _prompt_base_y + roundf(sin(_prompt_bob_t * 4.5) * 1.5)

func _is_valid_player(body: Node) -> bool:
	return is_instance_valid(body) and body is Node2D and not body is Area2D \
		and not body.is_queued_for_deletion() and body.is_in_group("player") \
		and body.get("is_dead") != true and body.get_world_2d() == get_world_2d()

func _is_replaying() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	return gm != null and bool(gm.get("is_replaying"))

func _can_inventory_accept_item(inventory: Node, item_data: ItemData) -> bool:
	if inventory == null or item_data == null or item_data.stack_count <= 0:
		return false
	if item_data.type == ItemData.ItemType.POTION:
		var max_potions: int = InventoryManagerScript.MAX_POTION_UNITS
		if inventory.has_method("get_potion_count") and int(inventory.get_potion_count()) >= max_potions:
			return false
	if inventory.has_method("is_full") and not bool(inventory.is_full()):
		return true
	if item_data.has_method("get_is_stackable") and bool(item_data.get_is_stackable()):
		var max_stack: int = maxi(1, int(item_data.max_stack))
		var bag_items = inventory.get("bag")
		if bag_items is Array:
			for slot_item in bag_items:
				if slot_item != null and slot_item.item_name == item_data.item_name \
					and slot_item.type == item_data.type and slot_item.rarity == item_data.rarity \
					and int(slot_item.stack_count) < max_stack:
					return true
	return false

## Yield E to any collectible WorldItem overlapping the player so boss loot near the portal
## is always picked up first, while full-bag/full-potion drops never soft-lock descent.
func _has_collectible_world_item_near(player: Node2D) -> bool:
	if not is_instance_valid(player) or get_tree() == null:
		return false
	var inventory := player.get_node_or_null("Inventory")
	if inventory == null:
		return false
	for node in get_tree().get_nodes_in_group("world_items"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node.get("is_player_near") != true or node.get("player_node") != player:
			continue
		if not node is Area2D or (node as Area2D).get_world_2d() != get_world_2d():
			continue
		var data = node.get("item_data")
		if data is ItemData and _can_inventory_accept_item(inventory, data as ItemData):
			return true
	return false

func _has_unopened_boss_chest() -> bool:
	var parent_node := get_parent()
	if parent_node == null:
		return false
	for child in parent_node.get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion() \
			and child.get("is_boss_chest") == true and child.get("is_open") != true:
			return true
	return false

func can_interact() -> bool:
	return is_ready and not is_teleporting and is_player_near \
		and _is_valid_player(player_node) and get_tree() != null \
		and not get_tree().paused and not _is_replaying() \
		and not _has_collectible_world_item_near(player_node)

func _refresh_prompt() -> void:
	var active := can_interact()
	if prompt_label != null:
		prompt_label.visible = active
		if active:
			if _has_unopened_boss_chest():
				prompt_label.text = "Press E — Descend (Chests Unopened)"
				prompt_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.32))
			else:
				prompt_label.text = "Press E — Descend"
				prompt_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.45))
	if animated_sprite != null:
		animated_sprite.modulate = Color(1.25, 1.25, 1.35) if active else Color.WHITE

func _on_body_entered(body: Node2D) -> void:
	if _is_valid_player(body):
		is_player_near = true
		player_node = body
		_refresh_prompt()

func _on_body_exited(body: Node2D) -> void:
	if body == player_node:
		is_player_near = false
		player_node = null
		_refresh_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if event == null or event.is_echo():
		return
	var is_interact_press: bool = event.is_action_pressed("interact") \
		or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_E)
	if not is_interact_press:
		return
	if can_interact():
		get_viewport().set_input_as_handled()
		_trigger_teleport()

func _resolve_active_player() -> Node2D:
	if _is_valid_player(player_node):
		return player_node
	if get_tree() == null:
		return null
	for n in get_tree().get_nodes_in_group("player"):
		if _is_valid_player(n):
			return n as Node2D
	return null

func _trigger_teleport() -> void:
	if is_teleporting:
		return
	var hero := _resolve_active_player()
	if hero == null:
		return
	is_teleporting = true
	if "velocity" in hero:
		hero.velocity = Vector2.ZERO
	_refresh_prompt()
	if get_node_or_null("/root/AudioManager") != null:
		AudioManager.play_sfx("portal")
	print("[PORTAL] Descent Gateway activated!")

	# Mở giao diện Chọn Perk trước khi bước xuống tầng sâu hơn
	var uis = get_tree().get_nodes_in_group("game_ui")
	if not uis.is_empty() and uis[0].has_method("open_perk_selection"):
		uis[0].open_perk_selection(func():
			_after_perk_selection()
		)
	else:
		_after_perk_selection()

## Chọn perk xong: nếu tới lượt thì chạy cutscene cốt truyện (sau boss tầng 3, 1 lần mỗi run) rồi mới xuống tầng.
func _after_perk_selection() -> void:
	var hero := _resolve_active_player()
	if hero != null and VillainMeeting.should_play(get_parent()):
		VillainMeeting.start(get_parent(), self, hero, _proceed_to_next_floor)
	else:
		_proceed_to_next_floor()

func _proceed_to_next_floor() -> void:
	if get_tree():
		get_tree().call_group("game_ui", "show_banner", "DESCENDING TO DEEPER VAULTS OF MORIA...", Color(0.4, 0.85, 1.0))
	if get_parent() != null and get_parent().has_method("next_level"):
		get_parent().call_deferred("next_level")
