extends Node2D

const SOFT_TEXTURE = preload("res://fx_halo.tres")
const EMISSION_INTERVAL := 1.0 / 90.0
const MAX_EMBERS := 36
const VISUAL_SCALE := 1.5

var embers: Array[Dictionary] = []
var ball_position := Vector2.ZERO
var ball_radius := 30.0
var ball_active := false
var boosted := false
var emission_time := 0.0
var clock := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	z_index = 1
	rng.randomize()

func show_ball(at: Vector2, radius: float, combo: bool) -> void:
	ball_position = at
	ball_radius = radius
	boosted = combo
	ball_active = true
	queue_redraw()

func tick(delta: float) -> void:
	clock += delta
	for index in range(embers.size() - 1, -1, -1):
		var ember := embers[index]
		ember.remaining -= delta
		if ember.remaining <= 0.0:
			embers.remove_at(index)
		else:
			ember.position += ember.velocity * delta
	if ball_active:
		emission_time += minf(delta, 0.05)
		while emission_time >= EMISSION_INTERVAL:
			emission_time -= EMISSION_INTERVAL
			var direction := Vector2.from_angle(rng.randf() * TAU)
			var offset := direction * rng.randf_range(0.0, ball_radius * 0.52 * VISUAL_SCALE)
			var drift := Vector2.UP * rng.randf_range(48.0, 100.0) + direction * rng.randf_range(10.0, 45.0)
			_emit(ball_position + offset, drift, ball_radius * VISUAL_SCALE * rng.randf_range(0.24, 0.64), rng.randf_range(0.08, 0.18), boosted)
	queue_redraw()

func burst(at: Vector2, radius: float) -> void:
	for index in 12:
		var direction := Vector2.from_angle(rng.randf() * TAU)
		_emit(at, direction * rng.randf_range(100.0, 230.0), radius * VISUAL_SCALE * rng.randf_range(0.2, 0.65), rng.randf_range(0.10, 0.20), boosted)
	queue_redraw()

func clear() -> void:
	embers.clear()
	ball_active = false
	emission_time = 0.0
	queue_redraw()

func _emit(at: Vector2, drift: Vector2, radius: float, duration: float, combo: bool) -> void:
	if embers.size() >= MAX_EMBERS:
		embers.pop_front()
	embers.append({"position": at, "velocity": drift, "radius": radius, "duration": duration, "remaining": duration, "boosted": combo})

func _draw() -> void:
	for ember in embers:
		var remaining: float = ember.remaining / ember.duration
		var tint := Color("ff6019").lerp(Color("fff0ad") if ember.boosted else Color("ffab48"), remaining)
		tint.a = remaining * (0.95 if ember.boosted else 0.76)
		var radius: float = ember.radius * lerpf(0.45, 1.0, remaining)
		_draw_soft_circle(ember.position, radius, tint)
	if not ball_active:
		return
	var flicker := 1.0 + 0.06 * sin(clock * 33.0) + 0.03 * sin(clock * 57.0)
	var radius := ball_radius * VISUAL_SCALE * flicker
	_draw_soft_circle(ball_position, radius * 1.35, Color("ff671b") if boosted else Color("ed5b20"))
	_draw_soft_circle(ball_position, radius * 0.82, Color("ffd56a") if boosted else Color("ff9d38"))
	_draw_soft_circle(ball_position, radius * 0.43, Color("fff9d6") if boosted else Color("ffd37d"))

func _draw_soft_circle(at: Vector2, radius: float, tint: Color) -> void:
	var extent := Vector2.ONE * radius
	draw_texture_rect(SOFT_TEXTURE, Rect2(at - extent, extent * 2.0), false, tint)
