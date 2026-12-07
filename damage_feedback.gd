extends Node

const DURATION := 0.3
const SHAKE_PIXELS := 8.0
const COMBO_FLASH_TIME := 0.18
const COMBO_PULSE_PERIOD := 0.72
const COMBO_BORDER_FADE_TIME := 0.26
var combo_fade_remaining := 0.0
var combo_fade_start := 0.0
var combo_active := false
var combo_pulse_time := 0.0
var combo_flash_remaining := 0.0
var combo_border := Node2D.new()
var remaining := 0.0
var camera := Camera2D.new()
var flash := ColorRect.new()

func _ready() -> void:
	camera.position = get_viewport().get_visible_rect().size * 0.5
	add_child(camera)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	layer.add_child(flash)
	layer.add_child(combo_border)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	combo_border.material = additive
	combo_border.draw.connect(_draw_combo_border)
	combo_border.hide()
	get_viewport().size_changed.connect(combo_border.queue_redraw)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float strength = 0.0;
uniform float combo_flash = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.1, 1.2, length(p));
	float damage = strength * (0.25 + 0.75 * edge);
	float alpha = combo_flash + damage * (1.0 - combo_flash);
	vec3 red = vec3(0.95, 0.025, 0.015);
	vec3 gold = vec3(1.0, 0.88, 0.58);
	vec3 tint = (gold * combo_flash + red * damage * (1.0 - combo_flash)) / max(alpha, 0.0001);
	COLOR = vec4(tint, alpha);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	flash.material = material
	clear()

func trigger() -> void:
	remaining = DURATION
	_apply()

func trigger_combo() -> void:
	combo_flash_remaining = COMBO_FLASH_TIME
	_apply_combo()

func advance(delta: float) -> void:
	_advance_combo_border(delta)
	combo_flash_remaining = maxf(0.0, combo_flash_remaining - delta)
	remaining = maxf(0.0, remaining - delta)
	_apply()

func clear() -> void:
	combo_flash_remaining = 0.0
	remaining = 0.0
	_apply()

func _apply() -> void:
	var ratio := remaining / DURATION
	camera.position = get_viewport().get_visible_rect().size * 0.5
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * SHAKE_PIXELS * ratio * ratio if remaining > 0 else Vector2.ZERO
	flash.material.set_shader_parameter("strength", 0.6 * ratio)
	_apply_combo()

func _apply_combo() -> void:
	var elapsed := COMBO_FLASH_TIME - combo_flash_remaining
	var flash_ratio := clampf(1.0 - maxf(elapsed - 0.04, 0.0) / (COMBO_FLASH_TIME - 0.04), 0.0, 1.0)
	flash.material.set_shader_parameter("combo_flash", 0.30 * flash_ratio)
	flash.visible = remaining > 0.0 or flash_ratio > 0.0

func set_combo_active(active: bool) -> void:
	if active == combo_active:
		return
	combo_active = active
	if active:
		combo_pulse_time = 0.0
		combo_fade_remaining = 0.0
		combo_border.self_modulate.a = 0.25
		combo_border.show()
	else:
		combo_fade_start = combo_border.self_modulate.a
		combo_fade_remaining = COMBO_BORDER_FADE_TIME

func _advance_combo_border(delta: float) -> void:
	if not combo_border.visible:
		return
	if combo_active:
		combo_pulse_time = fposmod(combo_pulse_time + delta, COMBO_PULSE_PERIOD)
		var pulse := sin(PI * combo_pulse_time / COMBO_PULSE_PERIOD)
		combo_border.self_modulate.a = 0.25 + 0.25 * pulse * pulse
	else:
		combo_fade_remaining = maxf(0.0, combo_fade_remaining - delta)
		combo_border.self_modulate.a = combo_fade_start * combo_fade_remaining / COMBO_BORDER_FADE_TIME
		if combo_fade_remaining <= 0.0:
			combo_border.hide()

func _draw_combo_border() -> void:
	var size := get_viewport().get_visible_rect().size
	var width := 14.0
	var outside := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var inside := PackedVector2Array([Vector2(width, width), Vector2(size.x - width, width), size - Vector2.ONE * width, Vector2(width, size.y - width)])
	var color := Color(1.0, 0.78, 0.35, 1.0)
	var transparent := Color(color, 0.0)
	var colors := PackedColorArray([color, color, transparent, transparent])
	for index in 4:
		var next := (index + 1) % 4
		combo_border.draw_polygon(PackedVector2Array([outside[index], outside[next], inside[next], inside[index]]), colors)
