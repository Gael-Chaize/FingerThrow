extends "res://defenseur.gd"
class_name Lancier

const LANCE_TEXTURE = preload("res://SOURCES/NPC/Lance.png")

func spear_contact(center: Vector2, radius: float) -> Dictionary:
	if not visible or center.y < position.y + dimensions.y * 0.5 - 2.0:
		return {}
	var front_y := position.y + dimensions.y * 0.5
	var shaft := Geometry2D.get_closest_point_to_segment(center, Vector2(position.x, front_y), Vector2(position.x, front_y + 22))
	var front := Vector2(clampf(center.x, position.x - dimensions.x * 0.5, position.x + dimensions.x * 0.5), front_y)
	if center.distance_to(shaft) <= radius + 3 or center.distance_to(front) <= radius:
		return {"lethal": true}
	return {}

func shield_contact(center: Vector2, radius: float) -> Dictionary:
	return spear_contact(center, radius)

func _try_chain_contact(_candidate: Vector2, _peers: Array) -> bool:
	# Only defenders initiate chain reactions; lancers can be their victims.
	return false

func contact_bounds() -> Rect2:
	var rect := bounds()
	rect.size.y += 22
	return rect

func _draw() -> void:
	_draw_equipped_body()
	var height := dimensions.y * 0.55 + 22.0
	var size := LANCE_TEXTURE.get_size() * (height / LANCE_TEXTURE.get_height())
	var tip := dimensions.y * 0.5 + 22.0
	draw_texture_rect(LANCE_TEXTURE, Rect2(Vector2(-size.x * 0.5, tip - size.y), size), false)
