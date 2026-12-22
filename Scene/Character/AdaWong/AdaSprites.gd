extends RefCounted
## Ada Wong (RE4 Crimson Dress) sprite data.
## Character frames are 64x64 on ada_sheet.png (8 columns x 8 rows); she faces RIGHT and
## stands on pivot (24, 55), scaled by 0.75 (~29px tall in-game & Guild Hall, matching Luong Tho's exact pixel density).
## Bullets are 32x32 on ada_bullets.png, pivot = (21, 16), scaled by 0.75.

const DIR := "res://Assets/Character/AdaWong/"
const SCALE := 0.75
const BULLET_SCALE := 0.75
const PIVOT := Vector2(24, 55)
const FRAME := 64
const BULLET_PIVOT := Vector2(21, 16)
const BULLET_FRAME := 32

## Character animations: name -> [row, frames, fps, loop].
const ANIMS: Dictionary = {
	"idle": [0, 6, 6.0, true],
	"run": [1, 8, 12.0, true],
	"shoot": [2, 4, 14.0, false],
	"fan_kick": [3, 6, 15.0, false],
	"takedown_leap": [4, 4, 14.0, false],
	"takedown_snap": [5, 6, 13.0, false],
	"hurt": [6, 4, 10.0, false],
	"death": [7, 6, 8.0, false],
}

const BULLETS: Dictionary = {
	"fly": [0, 4, 14.0, true],
	"hit": [1, 4, 16.0, false],
}

const SHOOT_FIRE_FRAME := 1
const FAN_KICK_HIT_FRAME := 2
const TAKEDOWN_SNAP_HIT_FRAME := 3
const BULLET_SPAWN := Vector2(50, 36)   # frame px, facing right (exact silenced pistol muzzle tip, ~-11.25px world Y)

static var _tex_cache: Dictionary = {}
static var _frames_cache: Dictionary = {}

static func texture(file: String) -> Texture2D:
	if _tex_cache.has(file):
		return _tex_cache[file]
	var path := DIR + file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[file] = tex
	return tex

static func _cell(tex: Texture2D, size: int, row: int, col: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(col * size, row * size, size, size)
	return atlas

static func character_frames() -> SpriteFrames:
	if _frames_cache.has("ada"):
		return _frames_cache["ada"]
	var tex := texture("ada_sheet.png")
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for anim in ANIMS:
		var info: Array = ANIMS[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(info[2]))
		frames.set_animation_loop(anim, bool(info[3]))
		for i in range(int(info[1])):
			frames.add_frame(anim, _cell(tex, FRAME, int(info[0]), i))
	_frames_cache["ada"] = frames
	return frames

static func bullet_frames() -> SpriteFrames:
	if _frames_cache.has("bullets"):
		return _frames_cache["bullets"]
	var tex := texture("ada_bullets.png")
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for anim in BULLETS:
		var info: Array = BULLETS[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(info[2]))
		frames.set_animation_loop(anim, bool(info[3]))
		for i in range(int(info[1])):
			frames.add_frame(anim, _cell(tex, BULLET_FRAME, int(info[0]), i))
	_frames_cache["bullets"] = frames
	return frames

static func at_frame(anim: String, index: int) -> float:
	var fps: float = float(ANIMS[anim][2])
	return float(index) / fps

static func duration(anim: String) -> float:
	var info: Array = ANIMS[anim]
	return float(info[1]) / float(info[2])

static func offset(flip_h: bool, size: int = FRAME, pivot: Vector2 = PIVOT) -> Vector2:
	return Vector2(-(size - pivot.x) if flip_h else -pivot.x, -pivot.y)

static func from_pivot(point: Vector2, facing: float, pivot: Vector2 = PIVOT) -> Vector2:
	return Vector2((point.x - pivot.x) * facing, point.y - pivot.y) * SCALE
