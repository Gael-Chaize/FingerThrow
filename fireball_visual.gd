extends Node2D

const ATLAS = preload("res://SOURCES/Fireball/Fireball.png")
const METADATA = preload("res://SOURCES/Fireball/Fireball.json")
const BURST_DURATION := 0.22
const FRAME_RATE := 14.0
var frames: Dictionary = {}
var bursts: Array[Dictionary] = []
var ball_active := false
var ball_position := Vector2.ZERO
var ball_radius := 30.0
var animation_time := 0.0

func _ready() -> void:
	for capture in METADATA.data.captures:
		var box: Dictionary = capture.bbox
		var texture := AtlasTexture.new()
		texture.atlas = ATLAS
		texture.region = Rect2(box.x, box.y, box.width, box.height)
		texture.filter_clip = true
		frames[capture.name] = {"texture": texture, "pivot": Vector2(capture.pivot.x, capture.pivot.y)}
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode blend_add;
uniform float combo_boost = 0.0;
void fragment() {
	vec3 rgb = clamp((COLOR.rgb - vec3(0.5)) * 1.12 + vec3(0.55), 0.0, 1.0);
	// Reduce the atlas' baked glow more than the bright core in standard mode.
	float intensity = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	float normal_alpha = mix(0.42, 0.86, smoothstep(0.22, 0.78, intensity));
	COLOR = vec4(mix(COLOR.rgb, rgb, combo_boost), COLOR.a * mix(normal_alpha, 1.0, combo_boost));
}
"""
	var effect_material := ShaderMaterial.new()
	effect_material.shader = shader
	material = effect_material
	z_index = 1

func tick(delta: float) -> void:
	if ball_active:
		animation_time += delta
	if not bursts.is_empty():
		for index in range(bursts.size() - 1, -1, -1):
			bursts[index].remaining -= delta
			if bursts[index].remaining <= 0.0:
				bursts.remove_at(index)
		queue_redraw()

func show_ball(at: Vector2, radius: float, boosted: bool) -> void:
	if not ball_active:
		animation_time = 0.0
	ball_active = true
	ball_position = at
	ball_radius = radius
	material.set_shader_parameter("combo_boost", 1.0 if boosted else 0.0)
	queue_redraw()

func burst(at: Vector2, radius: float) -> void:
	if bursts.size() >= 8:
		bursts.pop_front()
	bursts.append({"position": at, "radius": radius, "remaining": BURST_DURATION})
	queue_redraw()

func clear() -> void:
	bursts.clear()
	ball_active = false
	queue_redraw()

func _draw() -> void:
	for flash in bursts:
		var strength: float = flash.remaining / BURST_DURATION
		_draw_frame("Fireball_Burst", flash.position, flash.radius * 2.0 / 240.0 * lerpf(1.15, 0.85, strength), strength)
	if ball_active:
		var frame := 1 + floori(animation_time * FRAME_RATE) % 4
		_draw_frame("Fireball_%02d" % frame, ball_position, ball_radius * 2.0 / 200.0, 1.0)

func _draw_frame(key: String, at: Vector2, factor: float, opacity: float) -> void:
	var frame: Dictionary = frames[key]
	var texture: AtlasTexture = frame.texture
	var pivot: Vector2 = frame.pivot
	draw_texture_rect(texture, Rect2(at - pivot * factor, texture.get_size() * factor), false, Color(1, 1, 1, opacity))
