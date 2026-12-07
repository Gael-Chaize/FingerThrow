extends "res://enemi.gd"
class_name Bonus

func _draw() -> void:
	var rect := Rect2(-dimensions * 0.5, dimensions)
	draw_rect(rect, Color("e4ad27"))
	draw_rect(rect.grow(-4), Color("fff0a3"), false, 2)
	var arm := minf(dimensions.x, dimensions.y) * 0.28
	var points := PackedVector2Array([Vector2(0, -arm), Vector2(arm * 0.35, -arm * 0.35), Vector2(arm, 0), Vector2(arm * 0.35, arm * 0.35), Vector2(0, arm), Vector2(-arm * 0.35, arm * 0.35), Vector2(-arm, 0), Vector2(-arm * 0.35, -arm * 0.35)])
	draw_colored_polygon(points, Color("fff5ce"))
