class_name Obstacle
extends Node2D

const SHADOW = preload("res://npc_shadow.tres")
const ATLAS = preload("res://SOURCES/Obstacles/Obstacles.png")
const METADATA = preload("res://SOURCES/Obstacles/Obstacles.json")
static var variants: Dictionary = {}
var variant_name := ""
var sprite_texture: AtlasTexture
var pivot_ratio := Vector2(0.5, 0.5)
var shadow_base_ratio := 1.0

static func variant_names() -> Array:
	if variants.is_empty():
		var atlas_image := ATLAS.get_image()
		for capture in METADATA.data.captures:
			var box: Dictionary = capture.bbox
			var texture := AtlasTexture.new()
			texture.atlas = ATLAS
			texture.region = Rect2(box.x, box.y, box.width, box.height)
			texture.filter_clip = true
			var pivot := Vector2(capture.pivot.x, capture.pivot.y)
			variants[capture.name] = {
				"texture": texture,
				"pivot_ratio": pivot / texture.get_size(),
				"shadow_base_ratio": _find_shadow_base(atlas_image, Rect2i(texture.region)),
			}
	return variants.keys()

static func _find_shadow_base(image: Image, region: Rect2i) -> float:
	if image == null or image.is_empty():
		return 1.0
	# The authored bounds can include faint pixels well below the visible base.
	for y in range(region.end.y - 1, region.position.y - 1, -1):
		for x in range(region.position.x, region.end.x):
			if image.get_pixel(x, y).a >= 0.5:
				return float(y + 1 - region.position.y) / region.size.y
	return 1.0

func set_variant(name_key: String, scale_percent: float) -> void:
	variant_name = name_key
	var frame: Dictionary = variants[variant_name]
	sprite_texture = frame.texture
	pivot_ratio = frame.pivot_ratio
	shadow_base_ratio = frame.shadow_base_ratio
	apply_sprite_scale(scale_percent)

func apply_sprite_scale(scale_percent: float) -> void:
	dimensions = sprite_texture.get_size() * (scale_percent / 100.0)

@export var dimensions := Vector2(180, 90):
	set(value):
		dimensions = value
		queue_redraw()

func bounds() -> Rect2:
	return Rect2(position - dimensions * pivot_ratio, dimensions)

func contains(point: Vector2) -> bool:
	return bounds().has_point(point)

func circle_contact(center: Vector2, radius: float) -> Dictionary:
	var rect := bounds()
	var closest := center.clamp(rect.position, rect.end)
	var offset := center - closest
	var distance := offset.length()
	if distance >= radius:
		return {}
	if distance > 0.00001:
		return {"normal": offset / distance, "depth": radius - distance}
	# A dragged rectangle can cover the circle's center: eject by nearest face.
	var distances := [center.x - rect.position.x, rect.end.x - center.x, center.y - rect.position.y, rect.end.y - center.y]
	var normals := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	var nearest := 0
	for index in range(1, 4):
		if distances[index] < distances[nearest]:
			nearest = index
	return {"normal": normals[nearest], "depth": radius + distances[nearest]}

func _draw() -> void:
	var rect := Rect2(-dimensions * pivot_ratio, dimensions)
	if sprite_texture != null:
		var shadow_size := Vector2(rect.size.x * 1.24, clampf(rect.size.x * 0.28, 8.0, 30.0))
		var shadow_center := Vector2(rect.get_center().x, rect.position.y + rect.size.y * shadow_base_ratio - shadow_size.y * 0.12)
		draw_texture_rect(SHADOW, Rect2(shadow_center - shadow_size * 0.5, shadow_size), false)
		draw_texture_rect(sprite_texture, rect, false)
		return
	draw_rect(rect, Color("64748b"))
	draw_rect(rect.grow(-3), Color("a5b4c5"), false, 2)
