extends Node2D
## Blacktail Silenced Pistol round for Ada Wong.
## Flies in physics time, stops cleanly at walls/doors/crates, and triggers crimson hit sparks.

const Sprites = preload("res://Scene/Character/AdaWong/AdaSprites.gd")
const Util = preload("res://Scene/Character/AdaWong/ada_util.gd")

var dir: Vector2 = Vector2.RIGHT
var speed: float = 380.0
var max_range: float = 240.0
var damage: int = 1
var travelled: float = 0.0
var hits: Dictionary = {}
var done: bool = false
var sprite: AnimatedSprite2D

func _ready() -> void:
	z_index = 3
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = Sprites.bullet_frames()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * Sprites.BULLET_SCALE
	sprite.use_parent_material = true
	var left := dir.x < 0.0
	sprite.flip_h = left
	sprite.offset = Sprites.offset(left, Sprites.BULLET_FRAME, Sprites.BULLET_PIVOT)
	sprite.rotation = (-dir if left else dir).angle()
	add_child(sprite)
	sprite.play("fly")

func _physics_process(delta: float) -> void:
	if done:
		return
	var world := get_parent()
	var step := dir * speed * delta
	if travelled >= max_range or Util.is_wall(world, global_position + step):
		_burst(world)
		return
	global_position += step
	travelled += step.length()
	for t in Util.enemies(world):
		var id: int = t.get_instance_id()
		if hits.has(id):
			continue
		if Util.hit_point(t).distance_to(global_position) <= 4.0 + Util.ENEMY_RADIUS:
			hits[id] = true
			var bullet_dmg := damage
			var players := get_tree().get_nodes_in_group("player")
			if not players.is_empty() and players[0].has_method("apply_on_hit_effects"):
				bullet_dmg = players[0].apply_on_hit_effects(t, damage)
			if t.has_method("receive_training_contact"):
				t.receive_training_contact(self, bullet_dmg)
			else:
				t.take_damage(bullet_dmg)
			_burst(world)
			return

func _burst(world: Node) -> void:
	done = true
	spawn_hit(world, global_position)
	queue_free()

static func spawn_hit(world: Node, at: Vector2) -> void:
	if world == null:
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = Sprites.bullet_frames()
	fx.centered = false
	fx.offset = Sprites.offset(false, Sprites.BULLET_FRAME, Sprites.BULLET_PIVOT)
	fx.scale = Vector2.ONE * Sprites.BULLET_SCALE
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.z_index = 4
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	fx.material = mat
	world.add_child(fx)
	fx.global_position = at
	fx.play("hit")
	fx.animation_finished.connect(fx.queue_free)
