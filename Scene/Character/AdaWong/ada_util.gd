extends RefCounted
## Shared helpers for Ada Wong: enemy lookup, boss detection, 180-degree fan arc check,
## takedown damage calculation (<=35% HP execute or 3x basic on mobs; 20% max HP capped at 30 on bosses), LOS & stun.

const Stun = preload("res://Scene/Character/LuongTho/lt_stun.gd")
const ENEMY_RADIUS := 8.0
const EXECUTE_MIN_DAMAGE := 9999

static var _frame_cache: int = -1
static var _cached: Array = []

static func enemies(world: Node) -> Array:
	if is_instance_valid(world) and world.has_method("training_targets"):
		return world.training_targets()
	if world == null:
		return []
	var frame := Engine.get_physics_frames()
	if frame != _frame_cache:
		_cached.clear()
		for hb in world.find_children("Hurtbox", "Area2D", true, false):
			var t = hb.get_parent()
			if t != null and not t.has_method("take_damage"):
				t = t.get_parent()
			if t == null or not (t is Node2D) or not t.has_method("take_damage"):
				continue
			if t.is_in_group("player") or _cached.has(t):
				continue
			_cached.append(t)
		_frame_cache = frame
	var alive: Array = []
	for t in _cached:
		if is_instance_valid(t) and not t.is_queued_for_deletion() and t.get("is_dead") != true and t.get("is_active") != false:
			alive.append(t)
	return alive

static func hit_point(t: Node2D) -> Vector2:
	var hb = t.get_node_or_null("Hurtbox")
	if hb is Area2D:
		for c in hb.get_children():
			if c is CollisionShape2D:
				return c.global_position
		return hb.global_position
	return t.global_position + Vector2(0, -8)

static func sees(world: Node, a: Vector2, b: Vector2) -> bool:
	if world == null or not world.has_method("has_line_of_sight"):
		return true
	return world.has_line_of_sight(a, b)

static func is_wall(world: Node, p: Vector2) -> bool:
	return world != null and world.has_method("is_global_pos_wall_or_door") and world.is_global_pos_wall_or_door(p)

static func is_boss(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.is_in_group("boss"):
		return true
	if target.get("is_boss") == true:
		return true
	var s = target.get_script()
	return s != null and String(s.resource_path).contains("/Boss/")

## Returns true if `target_pos` is inside a 180-degree semicircle centered at `origin`
## oriented along `aim_dir` within `radius` (inclusive of enemy radius).
static func in_180_arc(origin: Vector2, aim_dir: Vector2, target_pos: Vector2, radius: float) -> bool:
	var delta := target_pos - origin
	var dist := delta.length()
	if dist > radius + ENEMY_RADIUS:
		return false
	if dist <= ENEMY_RADIUS:
		return true
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else Vector2.RIGHT
	# 180-degree front semicircle => dot product >= 0 (within -90..+90 degrees of aim)
	return dir.dot(delta / dist) >= -0.001

## Returns true if a non-boss target is at or below the execute HP threshold (default 35%).
static func is_takedown_execute(target: Node, execute_threshold: float = 0.35) -> bool:
	if target == null or not is_instance_valid(target) or is_boss(target):
		return false
	var cur_hp: int = int(target.get("hp")) if target.get("hp") != null else 1
	var max_hp_val: int = int(target.get("max_hp")) if target.get("max_hp") != null else cur_hp
	if max_hp_val <= 0:
		max_hp_val = maxi(1, cur_hp)
	return float(cur_hp) / float(max_hp_val) <= execute_threshold + 0.0001

## Calculates Q Hurricanrana Neck-Clamp Takedown damage:
## - Bosses: 20% of max HP (rounded up, at least 1), capped at boss_max_damage (default 30).
## - Regular enemies <= 35% HP: instant lethal execute.
## - Regular enemies > 35% HP: 3x basic attack damage.
static func compute_takedown_damage(target: Node, boss_ratio: float = 0.2, basic_damage: int = 1,
		boss_max_damage: int = 30, execute_threshold: float = 0.35, non_execute_mult: int = 3) -> int:
	if target == null or not is_instance_valid(target):
		return 0
	var cur_hp: int = int(target.get("hp")) if target.get("hp") != null else 1
	var max_hp_val: int = int(target.get("max_hp")) if target.get("max_hp") != null else cur_hp
	if max_hp_val <= 0:
		max_hp_val = maxi(1, cur_hp)
	if is_boss(target):
		return mini(boss_max_damage, maxi(1, int(ceil(float(max_hp_val) * boss_ratio))))
	if float(cur_hp) / float(max_hp_val) <= execute_threshold + 0.0001:
		return maxi(EXECUTE_MIN_DAMAGE, maxi(cur_hp, max_hp_val) * 2)
	return maxi(1, basic_damage * non_execute_mult)

## Selects best valid living target for Q Takedown within `max_range` and clear LOS,
## preferring enemies closest to `aim_dir` and shortest distance.
static func find_takedown_target(world: Node, origin: Vector2, aim_dir: Vector2, max_range: float) -> Node2D:
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var best: Node2D = null
	var best_score: float = INF
	for t in enemies(world):
		if t.get("is_immovable") == true and not t.has_method("receive_training_contact"):
			continue
		var pt := hit_point(t)
		var delta := pt - origin
		var dist := delta.length()
		if dist > max_range:
			continue
		if not sees(world, origin, pt):
			continue
		var align := dir.dot(delta / maxf(dist, 0.001))
		# Strongly prefer targets roughly in front, still allow close-by targets
		if align < -0.25 and dist > 28.0:
			continue
		var score := dist * (1.35 - 0.5 * clampf(align, -1.0, 1.0))
		if score < best_score:
			best_score = score
			best = t
	return best

static func stun(target: Node, seconds: float) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	if target.get("is_immovable") == true or target.get("is_dead") == true:
		return
	if is_boss(target):
		seconds *= 0.35
	var existing = target.get_node_or_null("AdaStun")
	if existing != null:
		existing.remaining = maxf(existing.remaining, seconds)
		return
	var s: Node = Stun.new()
	s.name = "AdaStun"
	s.remaining = seconds
	target.add_child(s)
