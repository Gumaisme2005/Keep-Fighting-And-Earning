extends CharacterBody2D
class_name BaseEnemy

## BaseEnemy — Lớp cơ sở trừu tượng cho tất cả quái vật thường trong trò chơi.
## Quản lý chỉ số cơ bản, vòng đời nhận sát thương/chết, rơi đồ ngẫu nhiên theo hạt giống,
## và bộ đệm điều hướng AI (Throttled Raycast Steer).

const BalanceData = preload("res://Scene/BalanceConfig.gd")
const FloorBalance = preload("res://Scene/Balance/EnemyFloorBalance.gd")
const EliteModifier = preload("res://Scene/Enemies/EliteEnemyModifier.gd")
const ElitePresentation = preload("res://Scene/Enemies/Elite/EliteVisual.gd")
var combat_floor: int = 1
var armor_piercing: float = 0.0

# --- CHỈ SỐ CƠ BẢN (DATA-DRIVEN) ---
@export var damage: int = 1
@export var speed: float = 70.0
@export var attack_range: float = 20.0
@export var world_item_scene: PackedScene
@export var loot_table: Array[ItemData] = []
@export var drop_chance: float = 0.05
var loot_seed: int = 0
var defensive_spawn_order: int = -1
var _equipment_loot_generated: bool = false
var _potion_loot_generated: bool = false

var hp: int = 3
var max_hp: int = 3
var is_dead: bool = false
var is_attacking: bool = false
var is_active: bool = false:
	set(value):
		is_active = value
		if is_instance_valid(_elite_visual):
			_elite_visual.refresh_animation()
var is_elite: bool = false
var elite_modifier: String = ""
var _elite_visual: Node2D = null

# --- THÔNG TIN ĐIỀU HƯỚNG AI & TIẾT KIỆM TÍNH TOÁN RAYCAST ---
var _ai_tick_timer: float = 0.0
var _ai_tick_interval: float = 0.1 # Cập nhật tìm đường 10 lần/s thay vì 60 lần/s
@warning_ignore("unused_private_class_variable") # dùng bởi lớp con & TacticalNavigationCache
var _cached_steer_dir: Vector2 = Vector2.ZERO
@warning_ignore("unused_private_class_variable")
var _cached_has_los: bool = false
@warning_ignore("unused_private_class_variable") # dùng ở lớp con (werewolf, armored_orc, skeleton, vampire)
var _has_observed_los: bool = false

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
var player: Node2D = null

# ID định danh trong BalanceConfig (ví dụ: "orc", "skeleton", "vampire", etc.)
var enemy_balance_id: String = ""

func _ready() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm != null and defensive_spawn_order < 0:
		defensive_spawn_order = gm.allocate_defensive_spawn_order()
	if not enemy_balance_id.is_empty():
		_apply_balance_stats()
	if animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("idle"):
		animated_sprite.play("idle")
	# Khởi tạo độ trễ AI timer một cách tất định (deterministic) để không làm lệch global RNG của replay stream:
	var seed_val: int = loot_seed if loot_seed != 0 else (int(abs(global_position.x * 73856093)) ^ int(abs(global_position.y * 19349663)))
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = seed_val
	_ai_tick_timer = local_rng.randf_range(0.0, _ai_tick_interval)
	_find_player()

func _apply_balance_stats() -> void:
	var cfg: Dictionary = BalanceData.get_enemy_stats(enemy_balance_id)
	if not cfg.is_empty():
		hp = FloorBalance.health(int(cfg.get("hp", hp)), combat_floor)
		max_hp = hp
		damage = int(cfg.get("damage", damage)) + FloorBalance.damage_bonus(combat_floor)
		armor_piercing = FloorBalance.penetration(combat_floor)
		speed = float(cfg.get("speed", speed))
		attack_range = float(cfg.get("attack_range", attack_range))
		drop_chance = float(cfg.get("drop_chance", drop_chance))

## Category/arena eligibility shared by conversion and rewards, including at death.
func has_elite_eligibility() -> bool:
	if not EliteModifier.is_eligible_species(enemy_balance_id, scene_file_path) or is_in_group("boss") or get_meta("summoned", false) == true:
		return false
	# Arena-local exclusion: completing a tutorial never disables real dungeon Elites.
	var ancestor: Node = self
	while ancestor != null:
		if ancestor.is_in_group("tutorial_training"):
			return false
		ancestor = ancestor.get_parent()
	return true

## Spawn-only conversion, after the complete subclass _ready() and floor scaling.
## Validate everything before changing stats or publishing compatibility metadata.
func apply_elite_modifier(modifier: String) -> bool:
	if not EliteModifier.is_valid_modifier(modifier):
		return false
	if not is_node_ready() or is_queued_for_deletion():
		return false
	if not has_elite_eligibility():
		return false
	if is_elite or get_meta("is_elite", false) == true:
		return false
	if is_dead or is_active or is_attacking or hp <= 0 or hp != max_hp:
		return false

	var stats := EliteModifier.get_modified_stats(max_hp, speed, modifier)
	max_hp = int(stats[EliteModifier.MAX_HP_KEY])
	hp = max_hp
	speed = float(stats[EliteModifier.MOVE_SPEED_KEY])
	is_elite = true
	elite_modifier = modifier
	set_meta("is_elite", is_elite)
	set_meta("elite_modifier", elite_modifier)
	_elite_visual = ElitePresentation.new()
	_elite_visual.name = "EliteVisual"
	add_child(_elite_visual)
	return true

func _find_player() -> void:
	player = null
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		# Sword hitboxes also use this group; AI and low-HP loot need the hero.
		if is_instance_valid(p) and not p.is_queued_for_deletion() and p is Node2D and not p is Area2D:
			player = p
			return

func _spawn_damage_popup(amount: int, color: Color = Color(1.0, 0.9, 0.3)) -> void:
	if get_tree():
		get_tree().call_group("game_ui", "spawn_damage_number", global_position + Vector2(0, -20), amount, color)

func take_damage(damage_amount: int) -> void:
	if not is_active or is_dead:
		return

	hp -= damage_amount
	_spawn_damage_popup(damage_amount)
	if hp > 0:
		is_attacking = false
		if animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("hurt"):
			animated_sprite.play("hurt")
		_on_hurt()
	else:
		_die()

func _on_hurt() -> void:
	# Virtual callback - để lớp con ghi đè tắt hitbox hoặc ngắt chiêu nếu cần
	pass

func _start_melee_attack_animation(anim_name: StringName) -> void:
	if animated_sprite == null:
		is_attacking = true
		return
	animated_sprite.stop()
	animated_sprite.animation = anim_name
	animated_sprite.set_frame_and_progress(0, 0.0)
	is_attacking = true
	animated_sprite.play(anim_name)

func _is_animation_in_hit_window(anim_name: StringName, start_frame: int, end_frame: int) -> bool:
	if animated_sprite == null or not is_active or is_dead or not is_attacking:
		return false
	return animated_sprite.animation == anim_name and animated_sprite.frame >= start_frame and animated_sprite.frame <= end_frame

func _set_attack_hitbox_active(collision: CollisionShape2D, should_enable: bool, prefer_deferred_disable: bool = false) -> void:
	if collision == null:
		return
	var target_disabled := not should_enable
	if collision.disabled == target_disabled:
		return
	if target_disabled and prefer_deferred_disable:
		collision.set_deferred("disabled", true)
	else:
		collision.disabled = target_disabled

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	if is_instance_valid(_elite_visual):
		_elite_visual.stop()
	is_attacking = false
	# Count eligible defeats at death, rather than animation completion order.
	_drop_potion_loot()
	var gm = get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("register_enemy_kill"):
		gm.register_enemy_kill(self, enemy_balance_id)
	if animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("death"):
		animated_sprite.play("death")
	_disable_all_collisions()

func _disable_all_collisions() -> void:
	var hurtbox_col = get_node_or_null("Hurtbox/CollisionShape2D")
	if hurtbox_col != null:
		hurtbox_col.set_deferred("disabled", true)
	var main_col = get_node_or_null("CollisionShape2D")
	if main_col != null:
		main_col.set_deferred("disabled", true)

func drop_loot() -> void:
	if not is_dead or _equipment_loot_generated:
		return
	_equipment_loot_generated = true
	var item_scene = world_item_scene if world_item_scene != null else preload("res://Scene/Items/WorldItem/WorldItem.tscn")
	var rng := RandomNumberGenerator.new()
	rng.seed = loot_seed if loot_seed != 0 else (int(global_position.x * 911) ^ int(global_position.y * 3571))
	if rng.randf() < drop_chance:
		var floor_lvl := 1
		if get_node_or_null("/root/GameManager") != null:
			floor_lvl = GameManager.current_level
		var random_item: ItemData = ItemDatabase.get_random_drop(floor_lvl, false, rng, true)
		if random_item == null and loot_table.size() > 0:
			var equipment_pool: Array[ItemData] = []
			var weights := ItemDatabase.get_rarity_weights(floor_lvl)
			for item in loot_table:
				if item != null and item.type != ItemData.ItemType.POTION and int(weights[item.rarity]) > 0:
					equipment_pool.append(item)
			if not equipment_pool.is_empty():
				random_item = equipment_pool[rng.randi() % equipment_pool.size()].duplicate()

		if random_item != null:
			var item_drop = item_scene.instantiate()
			item_drop.item_data = random_item
			var parent_node = get_parent() if get_parent() != null else get_tree().current_scene
			if parent_node != null:
				parent_node.call_deferred("add_child", item_drop)
				item_drop.set_deferred("global_position", global_position)
			else:
				item_drop.free()

func _drop_potion_loot() -> void:
	if _potion_loot_generated or is_in_group("boss"):
		return
	_potion_loot_generated = true
	var gm = get_node_or_null("/root/GameManager")
	var parent_node = get_parent()
	if gm == null or parent_node == null:
		return
	if not is_instance_valid(player) or player.is_queued_for_deletion():
		_find_player()
	var rng := RandomNumberGenerator.new()
	var source_seed := loot_seed if loot_seed != 0 else (int(global_position.x * 911) ^ int(global_position.y * 3571))
	rng.seed = (str(source_seed) + ":potion").hash()
	var potion: ItemData = gm.roll_enemy_potion(rng, player)
	if potion == null:
		return
	var item_scene = world_item_scene if world_item_scene != null else preload("res://Scene/Items/WorldItem/WorldItem.tscn")
	var item_drop = item_scene.instantiate()
	item_drop.item_data = potion
	parent_node.call_deferred("add_child", item_drop)
	item_drop.set_deferred("global_position", global_position + Vector2(0, 8))
