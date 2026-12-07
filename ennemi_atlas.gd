extends "res://enemi.gd"

const ATLAS = preload("res://SOURCES/NPC/Default/Default_authored.png")
const METADATA = preload("res://SOURCES/NPC/Default/Default_authored.json")
const FRAME_TIME := 0.5
const OUTCOME_TIME := 0.25
const SHADOW = preload("res://npc_shadow.tres")
const REFERENCE_FRAME := "Static_001"
static var frames: Dictionary = {}
var frame_name := "Walk_001"
var animation := "Walk"
var elapsed := 0.0
var mirrored := false
var victorious := false

func _init() -> void:
	if not frames.is_empty():
		return
	for capture in METADATA.data.captures:
		var box: Dictionary = capture.bbox
		var texture := AtlasTexture.new()
		texture.atlas = ATLAS
		texture.region = Rect2(box.x, box.y, box.width, box.height)
		texture.filter_clip = true
		frames[capture.name] = {"texture": texture, "pivot": Vector2(capture.pivot.x, capture.pivot.y)}

func advance(delta: float, speed: float, screen: Vector2, goal_y: float, obstacles: Array, peers: Array) -> void:
	var before := position
	super.advance(delta, speed, screen, goal_y, obstacles, peers)
	_animate_motion(position - before, delta, screen, obstacles, peers)

func _animate_motion(motion: Vector2, delta: float, screen: Vector2, obstacles: Array, peers: Array) -> void:
	if motion.length_squared() < 0.000001:
		return
	var turning := absf(motion.x) > absf(motion.y) * 0.45
	var next_animation := "Turn" if turning else "Walk"
	elapsed = elapsed + delta if next_animation == animation else 0.0
	animation = next_animation
	var next_frame := "%s_%03d" % [animation, 1 + floori(elapsed / FRAME_TIME) % 2]
	var next_mirror := turning and motion.x < 0.0
	if next_frame != frame_name or next_mirror != mirrored:
		var previous_frame := frame_name
		var previous_mirror := mirrored
		frame_name = next_frame
		mirrored = next_mirror
		var local := bounds()
		local.position -= position
		var candidate := position
		candidate.x = clampf(position.x, -local.position.x, screen.x - local.end.x)
		if not _free(candidate, obstacles, peers):
			frame_name = previous_frame
			mirrored = previous_mirror
			return
		position = candidate
		queue_redraw()

func frame_bounds(name_key: String, flip: bool = false) -> Rect2:
	var frame: Dictionary = frames[name_key]
	var size: Vector2 = frame.texture.get_size()
	var pivot: Vector2 = frame.pivot
	if flip:
		pivot.x = size.x - pivot.x
	var reference: AtlasTexture = frames[REFERENCE_FRAME].texture
	var factor := dimensions.x / reference.get_width()
	return Rect2(-pivot * factor, size * factor)

func bounds() -> Rect2:
	var rect := frame_bounds(frame_name, mirrored)
	rect.position += position
	return rect

func outcome_pose() -> Dictionary:
	var name_key := "Victory_001" if victorious else "Death_001"
	var rect := frame_bounds(name_key)
	rect.position += position
	return {"texture": frames[name_key].texture, "rect": rect, "position": position, "remaining": OUTCOME_TIME}

static func draw_shadow(canvas: CanvasItem, rect: Rect2) -> void:
	var size := Vector2(rect.size.x * 0.72, rect.size.x * 0.26)
	var center := Vector2(rect.get_center().x, rect.end.y - size.y * 0.24)
	canvas.draw_texture_rect(SHADOW, Rect2(center - size * 0.5, size), false)

func _draw() -> void:
	_draw_body()

func _draw_body(vertical_offset: float = 0.0) -> void:
	var offset := Vector2(0, vertical_offset)
	var shadow_rect := frame_bounds(frame_name, mirrored)
	shadow_rect.position += offset
	draw_shadow(self, shadow_rect)
	var horizontal_scale := -1.0 if mirrored else 1.0
	draw_set_transform(offset, 0.0, Vector2(horizontal_scale, 1))
	draw_texture_rect(frames[frame_name].texture, frame_bounds(frame_name), false)
	draw_set_transform(Vector2.ZERO)
