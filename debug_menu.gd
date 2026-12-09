extends Node2D

@export var spawn_bottom_percent := 12.5
@export var shooting_zone_lift := 20.0
@export var castle_hit_height := 10.0
@export var castle_visual_offset_y := 10.0
const CASTLE_SHAKE_TIME := 0.26
var castle_shake_remaining := 0.0
@export var shooting_zone_radius := 80.0
@export var bounce_life := 0.0
@export var enemy_hit_life := 0.0
@export var puck_radius := 30.0
@export var friction := 350.0
@export var restitution := 0.9
@export var swipe_window_ms := 100.0
@export var throw_multiplier := 1.0
@export var minimum_speed := 80.0
@export var maximum_speed := 3000.0

const DamageFeedbackScript = preload("res://damage_feedback.gd")
var damage_feedback = DamageFeedbackScript.new()

const MAX_LIVES := 3
const CASTLE_ATLAS = preload("res://SOURCES/BG/castle/Castle.png")
const CASTLE_METADATA = preload("res://SOURCES/BG/castle/Castle.json")
var castle_states: Dictionary = {}
var castle_reference_width := 1.0

const ObstacleScript = preload("res://obstacle.gd")
const LancierScript = preload("res://lancier.gd")
const DefenseurScript = preload("res://defenseur.gd")
const AtlasEnemyScript = preload("res://ennemi_atlas.gd")
var enemy_outcomes: Array[Dictionary] = []
var victory_poses: Array[Dictionary] = []
var game_over_ready := false
var victory_time := 0.0
const EnemiScript = preload("res://enemi.gd")
var obstacle: Node2D
var obstacles: Array = []
var obstacle_count := 1.0
@export var wave_interval := 6.0
@export var stage_end_wave_frequency := 2.0
@export var waves_per_stage := 10.0
@export var stage_banner_duration := 2.0
@export var enemy_speed := 65.0
@export var wave_size := 3.0
@export var extra_life_every_waves := 5.0
@export var extra_life_speed_multiplier := 2.0
@export var lancers_per_wave := 1.0
@export var lancer_speed_multiplier := 1.0
@export var defenders_per_wave := 1.0
@export var chain_reaction := false
@export var breakable_shields := false
@export var defender_recoil := 12.0
@export var defender_speed_multiplier := 1.0
var pending_types: Array[int] = []
var enemies: Array = []
var wave_remaining := 0.0
var pending_enemies := 0
var spawn_remaining := 0.0
var wave_number := 0
var stage_number := 1
var stage_wave_count := 0
var stage_waiting_for_clear := false
var stage_banner_remaining := 0.0
var stage_label: Label
var lives := MAX_LIVES
var final_score_label: Label
var score := 0
var dragged_object: Node2D
var drag_offset := Vector2.ZERO
var obstacle_scale_percent := 45.0
var obstacle_bottom_units := 2.0
var obstacle_top_units := 3.0
var obstacle_padding := 18.0
var obstacle_layout_settings: Array = []
var enemy_width := 60.0
var enemy_height := 60.0
var particles: Array[Dictionary] = []
var bounce_count := 0
var enemy_hit_count := 0
var puck_life_active := false
var puck_exploded := false
var combo_label: Label
var combo_hits := 0
var combo_shot_active := false
var combo_shot_committed := false
var combo_previous_hits := 0
var combo_previous_piercing := false
var piercing := false
var combo_chain_from_puck := false

var shot_in_flight := false
var return_armed := false
var return_active := false
var return_start := Vector2.ZERO
var return_elapsed := 0.0
var return_duration := 0.0
var return_slope := 0.0

const TRAIL_DURATION := 0.9
const TRAIL_SEGMENT_LIMIT := 128
var trail_clock := 0.0
var trail_segments: Array[Dictionary] = []

var puck_position := Vector2.ZERO
var velocity := Vector2.ZERO
var pointer_down := false
var touch_index := -1
var previous_pointer := Vector2.ZERO
var previous_time := 0.0
var contacting := false
var samples: Array[Dictionary] = []
var last_throw := Vector2.ZERO
@onready var debug_panel: PanelContainer = $DebugOverlay/Panel
@onready var debug_button: Button = $DebugOverlay/DebugButton
var readout: Label
var settings_path := "user://debug_settings.cfg"
var debug_settings := ConfigFile.new()
var setting_fields: Dictionary = {}

@export var fireball_look_sprite := false
@export var debug_space_combo := false
const FIREBALL_ORANGE := Color("ff852c")
const FIREBALL_COMBO := Color("fff3b0")
var fireball_particles = preload("res://fireball_particles.gd").new()
var fireball_atlas = preload("res://fireball_visual.gd").new()
var fireball_visual = fireball_particles
const FX_HALO = preload("res://fx_halo.tres")
const FX_HALO_LIMIT := 24
var fx_halos: Array[Dictionary] = []
var fx_halo_layer := Node2D.new()

func _ready() -> void:
	add_child(fireball_particles)
	add_child(fireball_atlas)
	fireball_atlas.hide()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx_halo_layer.material = additive
	fx_halo_layer.draw.connect(_draw_fx_halos)
	add_child(fx_halo_layer)
	_load_castle_states()
	if not settings_path.is_empty():
		var error := debug_settings.load(settings_path)
		if error != OK and error != ERR_FILE_NOT_FOUND:
			push_warning("Impossible de charger les reglages debug : %s" % error_string(error))
	# Preserve the previous spawn height when upgrading from the rectangular zone.
	if not debug_settings.has_section_key("debug", "spawn_bottom_percent") and debug_settings.has_section_key("debug", "shooting_zone_percent"):
		var old_height: Variant = debug_settings.get_value("debug", "shooting_zone_percent")
		if old_height is float or old_height is int:
			debug_settings.set_value("debug", "spawn_bottom_percent", float(old_height) * 0.5)
	if OS.has_feature("web_android"):
		_import_laptop_settings()
	add_child(damage_feedback)
	Input.use_accumulated_input = false
	_setup_debug_button()
	_build_debug_panel()
	_update_dimensions()
	restart_game()

func _import_laptop_settings() -> void:
	if settings_path.is_empty() or debug_settings.has_section_key("imports", "laptop_debug_settings"):
		return
	var snapshot := ConfigFile.new()
	var error := snapshot.load("res://mobile_debug_settings.cfg")
	if error != OK:
		push_warning("Impossible de charger les réglages du laptop : %s" % error_string(error))
		return
	for key in snapshot.get_section_keys("debug"):
		debug_settings.set_value("debug", key, snapshot.get_value("debug", key))
	debug_settings.set_value("imports", "laptop_debug_settings", true)
	_save_debug_settings()

func _save_debug_settings() -> void:
	if settings_path.is_empty():
		return
	var error := debug_settings.save(settings_path)
	if error != OK:
		push_warning("Impossible de sauvegarder les réglages debug : %s" % error_string(error))

func zone_radius() -> float:
	return minf(shooting_zone_radius, get_viewport_rect().size.x * 0.5)

func spawn_point() -> Vector2:
	var size := get_viewport_rect().size
	var radius := zone_radius()
	return Vector2(size.x * 0.5, clampf(size.y * (1.0 - spawn_bottom_percent / 100.0) - shooting_zone_lift, radius, size.y - radius))

func shooting_zone() -> Rect2:
	# Bounds are useful for layout; gameplay uses the actual circle below.
	var extent := Vector2.ONE * zone_radius()
	return Rect2(spawn_point() - extent, extent * 2.0)

func in_shooting_zone(point: Vector2) -> bool:
	return point.distance_squared_to(spawn_point()) <= zone_radius() * zone_radius() + 0.001

func enemy_touches_zone(enemy: Node2D) -> bool:
	var rect: Rect2 = enemy.bounds()
	var closest := spawn_point().clamp(rect.position, rect.end)
	return closest.distance_squared_to(spawn_point()) <= zone_radius() * zone_radius()

func _zone_entry_fraction(start: Vector2, end: Vector2) -> float:
	var motion := end - start
	var offset := start - spawn_point()
	var a := motion.length_squared()
	if a < 0.000001:
		return 0.0 if in_shooting_zone(start) else -1.0
	var b := 2.0 * offset.dot(motion)
	var c := offset.length_squared() - zone_radius() * zone_radius()
	var discriminant := b * b - 4.0 * a * c
	if discriminant < 0:
		return -1.0
	var fraction := (-b - sqrt(discriminant)) / (2.0 * a)
	return fraction if fraction >= 0.0 and fraction <= 1.0 else -1.0

func reset_puck() -> void:
	_finish_combo_shot()
	puck_life_active = false
	bounce_count = 0
	enemy_hit_count = 0
	shot_in_flight = false
	return_armed = false
	return_active = false
	puck_position = shooting_zone().get_center()
	_confine_puck()
	velocity = Vector2.ZERO
	_cancel_swipe()
	queue_redraw()

func _input(event: InputEvent) -> void:
	# Releases over UI still finish an object drag.
	if is_instance_valid(dragged_object):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_cancel_swipe()
		elif event is InputEventScreenTouch and event.index == touch_index and not event.pressed:
			_cancel_swipe()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			_toggle_debug_panel()
			get_viewport().set_input_as_handled()
		elif game_over_ready and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			debug_panel.hide()
			restart_game()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not debug_panel.visible and lives > 0:
			_sync_obstacles(true)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE and debug_space_combo and not debug_panel.visible and lives > 0:
			_activate_combo_power()
			if combo_shot_active and not combo_shot_committed:
				combo_previous_piercing = true
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			reset_puck()

func _unhandled_input(event: InputEvent) -> void:
	if debug_panel.visible:
		return
	# Touch-to-mouse emulation drives the GUI. Gameplay uses the original touch.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and touch_index == -1:
		if event.pressed:
			_begin_swipe(event.position)
		else:
			_end_swipe(event.position)
	elif event is InputEventMouseMotion and pointer_down and touch_index == -1:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move_pointer(event.position)
		else:
			_cancel_swipe()
	elif event is InputEventScreenTouch:
		if event.pressed and not pointer_down and not debug_button.get_global_rect().has_point(event.position):
			touch_index = event.index
			_begin_swipe(event.position)
		elif not event.pressed and event.index == touch_index:
			_end_swipe(event.position)
	elif event is InputEventScreenDrag and event.index == touch_index:
		_move_pointer(event.position)

func _begin_swipe(point: Vector2) -> void:
	pointer_down = true
	for enemy in enemies:
		if not is_instance_valid(dragged_object) and enemy.contains(point):
			dragged_object = enemy
			break
	if not is_instance_valid(dragged_object):
		for index in range(obstacles.size() - 1, -1, -1):
			if obstacles[index].contains(point):
				dragged_object = obstacles[index]
				break
	if is_instance_valid(dragged_object):
		drag_offset = dragged_object.position - point
		return
	previous_pointer = point
	previous_time = Time.get_ticks_usec() / 1000000.0
	contacting = in_shooting_zone(point)
	samples.clear()

func _move_pointer(point: Vector2) -> void:
	if is_instance_valid(dragged_object):
		var rect: Rect2 = dragged_object.bounds()
		rect.position -= dragged_object.position
		if dragged_object is ObstacleScript:
			var area := _obstacle_placement_area()
			var candidate := (point + drag_offset).clamp(area.position - rect.position, area.end - rect.end)
			var other_rects: Array[Rect2] = []
			for item in obstacles:
				if item != dragged_object:
					other_rects.append(item.bounds())
			var candidate_rect := Rect2(candidate + rect.position, rect.size)
			if _obstacle_fits(candidate_rect, area, other_rects):
				for enemy in enemies:
					if enemy.visible and candidate_rect.intersects(enemy.bounds()):
						return
				dragged_object.position = candidate
		else:
			dragged_object.position = (point + drag_offset).clamp(-rect.position, get_viewport_rect().size - rect.end)
		return
	var now := Time.get_ticks_usec() / 1000000.0
	var elapsed := maxf(now - previous_time, 0.000001)
	var closest := Geometry2D.get_closest_point_to_segment(spawn_point(), previous_pointer, point)
	if in_shooting_zone(closest):
		contacting = true
		samples.append({"time": now, "duration": elapsed, "delta": point - previous_pointer})
		_trim_samples(now)
	if contacting and not in_shooting_zone(point):
		_launch(now)
	previous_pointer = point
	previous_time = now

func _trim_samples(now: float) -> void:
	while not samples.is_empty() and float(samples[0]["time"]) <= now - swipe_window_ms / 1000.0:
		samples.pop_front()

func _launch(now: float) -> void:
	if debug_panel.visible or (_enemy_mode_active() and lives <= 0) or not in_shooting_zone(puck_position):
		contacting = false
		samples.clear()
		return
	_trim_samples(now)
	var displacement := Vector2.ZERO
	var duration := 0.0
	var cutoff := now - swipe_window_ms / 1000.0
	for sample in samples:
		var sample_duration: float = sample["duration"]
		var overlap := minf(sample_duration, float(sample["time"]) - cutoff)
		displacement += Vector2(sample["delta"]) * (overlap / sample_duration)
		duration += overlap
	if duration > 0.0:
		var swipe_velocity := displacement / duration
		if swipe_velocity.length() >= minimum_speed:
			velocity = (swipe_velocity * throw_multiplier).limit_length(maximum_speed)
			_start_combo_shot()
			last_throw = velocity
			bounce_count = 0
			enemy_hit_count = 0
			puck_life_active = true
			puck_exploded = false
			shot_in_flight = true
			return_armed = false
			return_active = false
	contacting = false
	samples.clear()

func _end_swipe(point: Vector2) -> void:
	if not pointer_down:
		return
	if point != previous_pointer:
		_move_pointer(point)
	if contacting:
		_launch(Time.get_ticks_usec() / 1000000.0)
	_cancel_swipe()

func _cancel_swipe() -> void:
	dragged_object = null
	pointer_down = false
	touch_index = -1
	contacting = false
	samples.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_swipe()

func _physics_process(delta: float) -> void:
	if debug_panel.visible:
		return
	_advance_castle_shake(delta)
	fireball_visual.tick(delta)
	_advance_fx_halos(delta)
	trail_clock += delta
	while not trail_segments.is_empty() and trail_clock - float(trail_segments[0].time) >= TRAIL_DURATION:
		trail_segments.pop_front()
	damage_feedback.advance(delta)
	puck_exploded = false
	var was_moving := velocity.length_squared() > 0.0
	var guided_this_frame := return_active
	for index in range(enemy_outcomes.size() - 1, -1, -1):
		enemy_outcomes[index].remaining -= delta
		if enemy_outcomes[index].remaining <= 0.000001:
			_spawn_enemy_fire(enemy_outcomes[index].position, enemy_outcomes[index].victorious)
			enemy_outcomes[index].visual.queue_free()
			enemy_outcomes.remove_at(index)
	_update_broken_shields(delta)
	_update_enemies(delta)
	for index in range(particles.size() - 1, -1, -1):
		particles[index]["life"] -= delta
		particles[index]["position"] += particles[index]["velocity"] * delta
		if particles[index]["life"] <= 0.0:
			particles.remove_at(index)
	if lives == 0 and enemy_outcomes.is_empty():
		if not game_over_ready:
			_begin_victory_scene()
		victory_time += delta
		for pose in victory_poses:
			pose.sprite.position.y = pose.sprite_rest_y - 7.0 * absf(sin(victory_time * 8.0 + pose.phase))
		queue_redraw()
		return
	# Substeps keep fast throws inside the screen and preserve rebounds.
	var steps := maxi(1, ceili(velocity.length() * delta / maxf(puck_radius, 1.0)))
	var dt := delta / steps
	for step in steps:
		var previous_position := puck_position
		var previous_velocity := velocity
		if guided_this_frame:
			if return_active:
				_advance_guided_return(dt)
			continue
		_advance_puck(dt, friction)
		if shot_in_flight and not in_shooting_zone(puck_position):
			_commit_combo_shot()
		_confine_puck()
		if puck_exploded:
			break
		_resolve_obstacle()
		if puck_exploded:
			break
		if shot_in_flight and not return_active:
			if return_armed:
				var fraction := 0.0 if in_shooting_zone(previous_position) else _zone_entry_fraction(previous_position, puck_position)
				if fraction >= 0.0:
					puck_position = previous_position.lerp(puck_position, fraction)
					velocity = previous_velocity.lerp(velocity, fraction)
					_begin_guided_return()
					guided_this_frame = true
					_advance_guided_return(dt * (1.0 - fraction))
					continue
			elif not in_shooting_zone(puck_position):
				return_armed = true
		if puck_exploded:
			break
		_record_trail(previous_position, puck_position)
		if lives > 0:
			for enemy in enemies:
				if enemy.touches_circle(puck_position, puck_radius):
					if enemy is LancierScript and not piercing and not enemy.spear_contact(puck_position, puck_radius).is_empty():
						_explode_puck()
						break
					if enemy is DefenseurScript and not enemy is LancierScript and not piercing:
						var contact: Dictionary = enemy.shield_contact(puck_position, puck_radius)
						if not contact.is_empty():
							var normal: Vector2 = contact["normal"]
							puck_position += normal * (float(contact["depth"]) + 0.01)
							if velocity.dot(normal) < 0:
								_spawn_shield_particles(puck_position - normal * puck_radius, normal, false)
								velocity -= (1.0 + restitution) * velocity.dot(normal) * normal
								enemy.chain_reaction = chain_reaction
								combo_chain_from_puck = true
								enemy.recoil(obstacles, enemies, defender_recoil)
								combo_chain_from_puck = false
								if breakable_shields and enemy.visible:
									enemy.register_shield_hit()
								if _register_bounce():
									break
							continue
					enemy.defeat()
					_add_score(1)
					_register_combo_hits(1)
					if enemy.extra_life:
						lives = mini(lives + 1, MAX_LIVES)
						_update_lives()
					if puck_life_active:
						enemy_hit_count += 1
						if enemy_hit_life > 0 and enemy_hit_count >= int(enemy_hit_life):
							_explode_puck()
							break
		if puck_exploded:
			break
	# Treat very small rebound velocities as stopped as well.
	if was_moving and not guided_this_frame and velocity.length_squared() < 1.0:
		reset_puck()
	if is_instance_valid(readout):
		readout.text = "Vitesse : %.0f px/s\nDernier lancer : (%.0f, %.0f)" % [velocity.length(), last_throw.x, last_throw.y]
	fx_halo_layer.queue_redraw()
	queue_redraw()

func _advance_puck(dt: float, deceleration: float) -> void:
	var moving_time := dt
	if deceleration > 0.0:
		moving_time = minf(dt, velocity.length() / deceleration)
	var next_velocity := velocity.move_toward(Vector2.ZERO, deceleration * moving_time)
	puck_position += (velocity + next_velocity) * 0.5 * moving_time
	velocity = next_velocity

func _confine_puck() -> void:
	var size := get_viewport_rect().size
	for axis in 2:
		var radius := minf(puck_radius, size[axis] * 0.5)
		if puck_position[axis] < radius:
			puck_position[axis] = radius
			var bounced := velocity[axis] < 0
			velocity[axis] = absf(velocity[axis]) * restitution
			if bounced and _register_bounce():
				return
		elif puck_position[axis] > size[axis] - radius:
			puck_position[axis] = size[axis] - radius
			var bounced := velocity[axis] > 0
			velocity[axis] = -absf(velocity[axis]) * restitution
			if bounced and _register_bounce():
				return

func _draw() -> void:
	var fire_color := FIREBALL_COMBO if piercing else FIREBALL_ORANGE
	var zone_fill := Color(fire_color, 0.10)
	var zone_outline := Color(fire_color, 0.62)
	draw_circle(spawn_point(), zone_radius(), zone_fill)
	draw_arc(spawn_point(), zone_radius(), 0, TAU, 96, zone_outline, 2.0, true)
	for particle in particles:
		var color: Color = particle.get("color", Color("df785b"))
		color.a = clampf(particle["life"] / 0.5, 0, 1)
		if particle.has("fire_duration"):
			var remaining := clampf(particle.life / particle.fire_duration, 0.0, 1.0)
			color = Color("ff851f").lerp(Color("fff7dc"), remaining)
			color.a = minf(1.0, remaining * 2.5)
			draw_circle(particle.position, particle.radius * (0.4 + 0.6 * remaining), color)
		elif particle.has("duration"):
			color.a = clampf(particle.life / particle.duration, 0.0, 1.0)
			draw_circle(particle.position, particle.radius, color)
		else:
			draw_circle(particle["position"], 4 * color.a, color)
	_draw_puck_trail()
	_update_fireball_look()
	fireball_visual.show_ball(puck_position, puck_radius, piercing)

func _setup_debug_button() -> void:
	debug_button.add_theme_font_size_override("font_size", 26)
	var colors := {"normal": Color("302820"), "hover": Color("47392e"), "pressed": Color("66503d")}
	for state in colors:
		var style := StyleBoxFlat.new()
		style.bg_color = colors[state]
		style.border_color = Color("fff3d4")
		style.set_border_width_all(2)
		style.set_corner_radius_all(24)
		debug_button.add_theme_stylebox_override(state, style)
	debug_button.pressed.connect(_toggle_debug_panel)

func _toggle_debug_panel() -> void:
	_cancel_swipe()
	debug_panel.visible = not debug_panel.visible

func _build_debug_panel() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	debug_panel.offset_top = 78
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400, 570)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	debug_panel.add_child(scroll)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var palets := _add_debug_section(box, "Palets")
	_add_setting(palets, "Spawn : hauteur du bas (%)", "spawn_bottom_percent", 5, 35, 0.5)
	_add_setting(palets, "Zone de tir : avancee (px)", "shooting_zone_lift", 0, 200, 1)
	_add_setting(palets, "Zone de tir : rayon (px)", "shooting_zone_radius", 20, 180, 1)
	_add_setting(palets, "Rayon du palet (px)", "puck_radius", 8, 100, 1)
	_add_setting(palets, "Friction (px/s²)", "friction", 0, 2000, 10)
	_add_setting(palets, "Rebond", "restitution", 0, 1, 0.05)
	_add_setting(palets, "Fenêtre de moyenne (ms)", "swipe_window_ms", 10, 300, 5)
	_add_setting(palets, "Multiplicateur du lancer", "throw_multiplier", 0.1, 5, 0.1)
	_add_setting(palets, "Seuil du swipe (px/s)", "minimum_speed", 0, 1000, 10)
	_add_setting(palets, "Vitesse maximale (px/s)", "maximum_speed", 100, 6000, 100)
	_add_setting(palets, "Rebonds max (0 = infini)", "bounce_life", 0, 100, 1)
	_add_setting(palets, "Touches max (0 = infini)", "enemy_hit_life", 0, 100, 1)
	_add_toggle(palets, "Fireball look (sprite)", "fireball_look_sprite")
	_add_toggle(palets, "Espace : combo instantan?", "debug_space_combo")
	readout = Label.new()
	palets.add_child(readout)
	var ennemis := _add_debug_section(box, "Ennemis")
	_add_setting(ennemis, "Ennemi : taille X (px)", "enemy_width", 10, 180, 1)
	_add_setting(ennemis, "Ennemi : taille Y (px)", "enemy_height", 10, 180, 1)
	_add_setting(ennemis, "Vitesse de base (px/s)", "enemy_speed", 10, 300, 5)
	_add_setting(ennemis, "Lanciers : vitesse x", "lancer_speed_multiplier", 0.1, 5, 0.1)
	_add_setting(ennemis, "Defenseurs : vitesse x", "defender_speed_multiplier", 0.1, 5, 0.1)
	_add_setting(ennemis, "Recul defenseur (px)", "defender_recoil", 0, 300, 1)
	_add_setting(ennemis, "Bonus : vitesse x", "extra_life_speed_multiplier", 0.1, 5, 0.1)
	_add_toggle(ennemis, "Chain reaction", "chain_reaction")
	_add_toggle(ennemis, "Boucliers cassables", "breakable_shields")
	var waves := _add_debug_section(box, "Waves")
	_add_setting(waves, "Intervalle vagues (s)", "wave_interval", 0.5, 30, 0.5)
	_add_setting(waves, "Cadence fin de stage (?)", "stage_end_wave_frequency", 1, 5, 0.1)
	_add_setting(waves, "Vagues par stage", "waves_per_stage", 1, 100, 1)
	_add_setting(waves, "Affichage stage (s)", "stage_banner_duration", 0.1, 10, 0.1)
	_add_setting(waves, "Ennemis par vague", "wave_size", 0, 8, 1)
	_add_setting(waves, "Lanciers par vague", "lancers_per_wave", 0, 8, 1)
	_add_setting(waves, "Defenseurs par vague", "defenders_per_wave", 0, 8, 1)
	_add_setting(waves, "Bonus : toutes X vagues", "extra_life_every_waves", 1, 50, 1)
	var terrain := _add_debug_section(box, "Terrain")
	_add_setting(terrain, "Ch?teau : d?calage vertical (px)", "castle_visual_offset_y", -150, 150, 1)
	_add_setting(terrain, "Chateau : ligne de degats (px)", "castle_hit_height", 0, 150, 1)
	_add_setting(terrain, "Nombre obstacles (max 10)", "obstacle_count", 0, 10, 1)
	_add_setting(terrain, "Obstacles : ?chelle (%)", "obstacle_scale_percent", 5, 100, 1)
	_add_setting(terrain, "Marge basse (unit?s)", "obstacle_bottom_units", 0, 10, 0.1)
	_add_setting(terrain, "Marge haute (unit?s)", "obstacle_top_units", 0, 10, 0.1)
	_add_setting(terrain, "Padding par unit? (px)", "obstacle_padding", 0, 80, 1)
	var reset := Button.new()
	reset.text = "Replacer le palet (R)"
	reset.pressed.connect(reset_puck)
	box.add_child(reset)
	var restart := Button.new()
	restart.text = "Recommencer (3 vies)"
	restart.pressed.connect(restart_game)
	box.add_child(restart)
	final_score_label = Label.new()
	final_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	final_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	final_score_label.add_theme_font_size_override("font_size", 54)
	final_score_label.add_theme_color_override("font_color", Color.WHITE)
	final_score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	final_score_label.add_theme_constant_override("outline_size", 10)
	$Debug.add_child(final_score_label)
	final_score_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_label = final_score_label.duplicate() as Label
	stage_label.name = "StageBanner"
	$Debug.add_child(stage_label)
	stage_label.hide()
	combo_label = Label.new()
	combo_label.position = Vector2(0, get_viewport_rect().size.y * 0.23)
	combo_label.size = Vector2(get_viewport_rect().size.x, 60)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.add_theme_font_size_override("font_size", 34)
	combo_label.add_theme_color_override("font_color", Color.WHITE)
	combo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	combo_label.add_theme_constant_override("outline_size", 10)
	combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Debug.add_child(combo_label)
	var hint := Label.new()
	hint.add_theme_color_override("font_color", Color.BLACK)
	hint.text = "Glisse dans la zone de tir pour lancer"
	hint.position = Vector2(16, 710)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Debug.add_child(hint)

func _add_debug_section(parent: VBoxContainer, title: String) -> VBoxContainer:
	var header := Button.new()
	header.text = "?  " + title
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.toggle_mode = true
	parent.add_child(header)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	parent.add_child(content)
	content.hide()
	header.toggled.connect(func(expanded: bool) -> void:
		content.visible = expanded
		header.text = ("?  " if expanded else "?  ") + title
	)
	return content

func _add_setting(box: VBoxContainer, caption: String, property: String, low: float, high: float, increment: float) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.step = increment
	var saved: Variant = debug_settings.get_value("debug", property, get(property))
	if (saved is float or saved is int) and is_finite(float(saved)):
		field.value = clampf(float(saved), low, high)
	else:
		field.value = get(property)
	set(property, field.value)
	debug_settings.set_value("debug", property, field.value)
	setting_fields[property] = field
	field.custom_minimum_size.x = 110
	field.value_changed.connect(func(value: float) -> void:
		var previous_value: Variant = get(property)
		set(property, value)
		if property == "castle_visual_offset_y":
			_update_castle()
		if property in ["wave_size", "defenders_per_wave", "lancers_per_wave"] and (value == 0 or previous_value == 0):
			_reset_enemy_mode()
		debug_settings.set_value("debug", property, value)
		_save_debug_settings()
		if property in ["wave_interval", "stage_end_wave_frequency", "waves_per_stage"]:
			wave_remaining = minf(wave_remaining, _stage_wave_interval())
		if property in ["spawn_bottom_percent", "shooting_zone_radius", "shooting_zone_lift"] and velocity == Vector2.ZERO:
			reset_puck()
		_update_dimensions()
		_cancel_swipe()
		_confine_puck()
		queue_redraw()
	)
	row.add_child(field)

func _resolve_obstacle() -> void:
	for item in obstacles:
		var contact: Dictionary = item.circle_contact(puck_position, puck_radius)
		if contact.is_empty():
			continue
		var normal: Vector2 = contact["normal"]
		puck_position += normal * (float(contact["depth"]) + 0.01)
		if velocity.dot(normal) < 0:
			velocity -= (1.0 + restitution) * velocity.dot(normal) * normal
			if _register_bounce():
				return

func _obstacle_unit() -> float:
	return enemy_width + obstacle_padding

func _obstacle_placement_area() -> Rect2:
	var screen := get_viewport_rect().size
	var top := minf(screen.y, obstacle_top_units * _obstacle_unit())
	var bottom := maxf(top, screen.y - obstacle_bottom_units * _obstacle_unit())
	return Rect2(0, top, screen.x, bottom - top)

func _obstacle_fits(rect: Rect2, area: Rect2, occupied: Array[Rect2]) -> bool:
	if not area.grow(0.001).encloses(rect):
		return false
	var minimum_gap := _obstacle_unit() - 0.001
	var left_gap := rect.position.x - area.position.x
	var right_gap := area.end.x - rect.end.x
	if (left_gap > 0.001 and left_gap < minimum_gap) or (right_gap > 0.001 and right_gap < minimum_gap):
		return false
	for other in occupied:
		var overlap := rect.intersection(other).size
		if overlap.x > 0.001 and overlap.y > 0.001:
			return false
		var gap := Vector2(
			maxf(0.0, maxf(other.position.x - rect.end.x, rect.position.x - other.end.x)),
			maxf(0.0, maxf(other.position.y - rect.end.y, rect.position.y - other.end.y))
		).length()
		if gap > 0.001 and gap < minimum_gap:
			return false
	return true

func _sync_obstacles(force: bool = false) -> void:
	var settings := [obstacle_count, obstacle_scale_percent, obstacle_top_units, obstacle_bottom_units, enemy_width, obstacle_padding, get_viewport_rect().size]
	if not force and settings == obstacle_layout_settings:
		return
	obstacle_layout_settings = settings
	var target := clampi(int(obstacle_count), 0, 10)
	var area := _obstacle_placement_area()
	var best_layout: Array[Dictionary] = []
	if target > 0 and area.has_area():
		var preview = ObstacleScript.new()
		for attempt in 8:
			var layout: Array[Dictionary] = []
			var occupied: Array[Rect2] = []
			for slot in target:
				var options := ObstacleScript.variant_names()
				options.shuffle()
				for variant in options:
					preview.set_variant(variant, obstacle_scale_percent)
					var local: Rect2 = preview.bounds()
					var origin := _find_obstacle_origin(local.size, area, occupied)
					if not origin.is_finite():
						continue
					layout.append({"variant": variant, "position": origin - local.position})
					occupied.append(Rect2(origin, local.size))
					break
				if layout.size() <= slot:
					break
			if layout.size() > best_layout.size():
				best_layout = layout
			if best_layout.size() == target:
				break
		preview.free()
	for item in obstacles:
		if dragged_object == item:
			_cancel_swipe()
		item.hide()
		item.queue_free()
	obstacles.clear()
	for entry in best_layout:
		var item = ObstacleScript.new()
		item.set_variant(entry.variant, obstacle_scale_percent)
		item.position = entry.position
		add_child(item)
		obstacles.append(item)
	obstacle = obstacles.front() if not obstacles.is_empty() else null
	_clear_enemies_under_obstacles()

func _find_obstacle_origin(size: Vector2, area: Rect2, occupied: Array[Rect2]) -> Vector2:
	var limit := area.end - size
	if limit.x < area.position.x or limit.y < area.position.y:
		return Vector2.INF
	for attempt in 36:
		var origin := Vector2(randf_range(area.position.x, limit.x), randf_range(area.position.y, limit.y))
		if _obstacle_fits(Rect2(origin, size), area, occupied):
			return origin
	# Edge-aligned candidates fit exact contacts and narrow legal pockets.
	var gap := _obstacle_unit()
	var xs := [area.position.x, area.position.x + gap, limit.x - gap, limit.x]
	var ys := [area.position.y, limit.y]
	for other in occupied:
		xs.append_array([other.position.x, other.end.x, other.position.x - size.x, other.end.x + gap, other.position.x - size.x - gap])
		ys.append_array([other.position.y, other.end.y, other.position.y - size.y, other.end.y + gap, other.position.y - size.y - gap])
	xs.shuffle()
	ys.shuffle()
	for y in ys:
		if y < area.position.y or y > limit.y:
			continue
		for x in xs:
			if x >= area.position.x and x <= limit.x and _obstacle_fits(Rect2(Vector2(x, y), size), area, occupied):
				return Vector2(x, y)
	return Vector2.INF

func _clear_enemies_under_obstacles() -> void:
	for enemy in enemies:
		if not enemy.visible:
			continue
		enemy.navigation_timer = 0.0
		enemy.path.clear()
		for item in obstacles:
			if enemy.bounds().intersects(item.bounds()):
				enemy.defeat()
				break

func _update_dimensions() -> void:
	for item in enemies:
		item.dimensions = Vector2(enemy_width, enemy_height)
		item.navigation_timer = 0.0
		var rect: Rect2 = item.bounds()
		rect.position -= item.position
		item.position = item.position.clamp(-rect.position, get_viewport_rect().size - rect.end)
	_sync_obstacles()

func restart_game() -> void:
	score = 0
	_clear_victory_scene()
	combo_shot_active = false
	combo_hits = 0
	piercing = false
	_update_combo_label()
	damage_feedback.clear()
	castle_shake_remaining = 0.0
	$Castle.offset = Vector2.ZERO
	_cancel_swipe()
	for enemy in enemies:
		enemy.queue_free()
	enemies.clear()
	particles.clear()
	fireball_visual.clear()
	fx_halos.clear()
	fx_halo_layer.queue_redraw()
	for pose in enemy_outcomes:
		pose.visual.queue_free()
	enemy_outcomes.clear()
	trail_segments.clear()
	lives = MAX_LIVES
	wave_number = 0
	_reset_stage_progress()
	wave_remaining = 0.0
	if _enemy_mode_active():
		_show_stage_banner()
	pending_enemies = 0
	pending_types.clear()
	spawn_remaining = 0.0
	reset_puck()
	_update_lives()

func _update_lives() -> void:
	_update_castle()
	final_score_label.visible = game_over_ready
	if game_over_ready:
		final_score_label.text = "Score  %d\nVague  %d" % [score, wave_number]

func _spawn_enemy(is_extra_life: bool = false, is_defender: bool = false, is_lancer: bool = false) -> bool:
	if not _enemy_mode_active():
		return false
	var enemy_script: Script = AtlasEnemyScript
	if is_lancer:
		enemy_script = LancierScript
	elif is_defender:
		enemy_script = DefenseurScript
	elif is_extra_life:
		enemy_script = EnemiScript
	var enemy = enemy_script.new()
	enemy.extra_life = is_extra_life
	enemy.dimensions = Vector2(enemy_width, enemy_height)
	var local: Rect2 = enemy.bounds()
	local.position -= enemy.position
	for attempt in 100:
		var candidate := Vector2(randf_range(-local.position.x, get_viewport_rect().size.x - local.end.x), -local.position.y)
		if not enemy._free(candidate, obstacles, enemies):
			continue
		enemy.position = candidate
		if enemy is DefenseurScript and not enemy is LancierScript:
			enemy.chain_reaction = chain_reaction
			enemy.chain_contact.connect(_chain_contact.bind(enemy))
		if enemy is AtlasEnemyScript:
			enemy.defeated.connect(_atlas_enemy_defeated.bind(enemy))
		else:
			enemy.defeated.connect(func(at: Vector2) -> void: _spawn_enemy_fire(at))
		$Enemies.add_child(enemy)
		enemies.append(enemy)
		return true
	enemy.free()
	return false

func _update_enemies(delta: float) -> void:
	for index in range(enemies.size() - 1, -1, -1):
		if not enemies[index].visible:
			enemies[index].queue_free()
			enemies.remove_at(index)
	if not _enemy_mode_active() or lives <= 0:
		return
	_resolve_chain_contacts()
	_advance_wave_schedule(delta)
	if lives >= MAX_LIVES and pending_types.has(1):
		pending_types = pending_types.filter(func(kind: int) -> bool: return kind != 1)
		pending_enemies = pending_types.size()
	spawn_remaining -= delta
	if pending_enemies > 0 and spawn_remaining <= 0:
		if _spawn_enemy(pending_types[0] == 1, pending_types[0] == 2, pending_types[0] == 3):
			pending_types.pop_front()
			pending_enemies = pending_types.size()
		spawn_remaining = 0.35
	for enemy in enemies:
		if enemy == dragged_object or not enemy.visible or (enemy is DefenseurScript and enemy.shield_break_remaining > 0.0):
			continue
		if enemy is DefenseurScript and not enemy is LancierScript:
			enemy.chain_reaction = chain_reaction
		enemy.advance(delta, _enemy_speed(enemy), get_viewport_rect().size, castle_hit_line() - (enemy.bounds().end.y - enemy.position.y), obstacles, enemies)
		if not enemy.visible:
			continue
		if enemy_touches_zone(enemy) or enemy.bounds().end.y >= castle_hit_line() - 1.0:
			if enemy is AtlasEnemyScript:
				enemy.victorious = true
			enemy.defeat()
			if not enemy.extra_life:
				lives = maxi(0, lives - 1)
				damage_feedback.trigger()
				castle_shake_remaining = CASTLE_SHAKE_TIME
				_advance_castle_shake(0.0)
			_update_lives()
			if lives == 0:
				_cancel_swipe()
				break

	if lives > 0:
		_resolve_chain_contacts()

func _advance_wave_schedule(delta: float) -> void:
	if stage_waiting_for_clear:
		if pending_enemies == 0 and enemies.is_empty() and enemy_outcomes.is_empty():
			stage_waiting_for_clear = false
			stage_number += 1
			stage_wave_count = 0
			_sync_obstacles(true)
			_show_stage_banner()
		return
	if stage_banner_remaining > 0.0:
		stage_banner_remaining = maxf(0.0, stage_banner_remaining - delta)
		if stage_banner_remaining > 0.000001:
			return
		stage_banner_remaining = 0.0
		stage_label.hide()
	wave_remaining -= delta
	if wave_remaining <= 0:
		wave_number += 1
		stage_wave_count += 1
		stage_waiting_for_clear = stage_wave_count >= int(waves_per_stage)
		for index in int(wave_size):
			pending_types.append(0)
		for index in int(defenders_per_wave):
			pending_types.append(2)
		for index in int(lancers_per_wave):
			pending_types.append(3)
		if lives < MAX_LIVES and wave_number % maxi(1, int(extra_life_every_waves)) == 0:
			# One extra bonus at a random slot within this wave's arrivals.
			pending_types.insert(randi_range(maxi(0, pending_types.size() - int(wave_size)), pending_types.size()), 1)
		pending_enemies = pending_types.size()
		wave_remaining = _stage_wave_interval()

func _stage_wave_interval() -> float:
	if stage_wave_count == 0:
		return wave_interval
	var interval_steps := int(waves_per_stage) - 2
	# The last gap ends at the final wave. Two-wave stages have only that gap.
	var progress := clampf(float(stage_wave_count - 1) / interval_steps, 0.0, 1.0) if interval_steps > 0 else 1.0
	return wave_interval / lerpf(1.0, stage_end_wave_frequency, progress)

func _show_stage_banner() -> void:
	wave_remaining = 0.0
	stage_banner_remaining = stage_banner_duration
	stage_label.text = "Stage %d" % stage_number
	stage_label.show()

func _reset_stage_progress() -> void:
	stage_number = 1
	stage_wave_count = 0
	stage_waiting_for_clear = false
	stage_banner_remaining = 0.0
	stage_label.hide()

func _register_bounce() -> bool:
	if puck_life_active:
		bounce_count += 1
		if bounce_life > 0 and bounce_count >= int(bounce_life):
			_explode_puck()
			return true
	return false

func _explode_puck() -> void:
	var at := puck_position
	fireball_visual.burst(at, puck_radius)
	if piercing:
		_add_fx_halo(at, puck_radius * 2.8, 0.28, Color(1.0, 0.53, 0.2, 0.85))
	for index in 32:
		particles.append({"position": at, "velocity": Vector2.from_angle(randf() * TAU) * randf_range(70, 220), "life": randf_range(0.3, 0.6), "color": Color("ff9650")})
	puck_exploded = true
	reset_puck()

func _reset_enemy_mode() -> void:
	_clear_victory_scene()
	if is_instance_valid(dragged_object) and dragged_object in enemies:
		_cancel_swipe()
	for enemy in enemies:
		enemy.queue_free()
	enemies.clear()
	pending_enemies = 0
	pending_types.clear()
	wave_remaining = 0.0
	spawn_remaining = 0.0
	wave_number = 0
	_reset_stage_progress()
	lives = MAX_LIVES
	damage_feedback.clear()
	_update_lives()

func _enemy_mode_active() -> bool:
	return wave_size > 0 or defenders_per_wave > 0 or lancers_per_wave > 0

func _enemy_speed(enemy: Node2D) -> float:
	if enemy is LancierScript:
		return enemy_speed * lancer_speed_multiplier
	if enemy is DefenseurScript:
		return enemy_speed * defender_speed_multiplier
	if enemy.extra_life:
		return enemy_speed * extra_life_speed_multiplier
	return enemy_speed

func _add_toggle(box: VBoxContainer, caption: String, property: String) -> void:
	var field := CheckButton.new()
	field.text = caption
	var saved: Variant = debug_settings.get_value("debug", property, get(property))
	field.button_pressed = saved if saved is bool else bool(get(property))
	set(property, field.button_pressed)
	debug_settings.set_value("debug", property, field.button_pressed)
	setting_fields[property] = field
	field.toggled.connect(func(enabled: bool) -> void:
		set(property, enabled)
		queue_redraw()
		debug_settings.set_value("debug", property, enabled)
		_save_debug_settings()
	)
	box.add_child(field)

func _chain_contact(other: Node2D, defender: Node2D) -> void:
	if not chain_reaction or not defender.visible or not other.visible:
		return
	defender.defeat()
	other.defeat()
	_add_score(2)
	if combo_chain_from_puck:
		_register_combo_hits(2)

func _resolve_chain_contacts() -> void:
	if not chain_reaction:
		return
	for defender in enemies:
		if not defender.visible or not defender is DefenseurScript or defender is LancierScript:
			continue
		for other in enemies:
			if other == defender or not other.visible:
				continue
			var other_bounds: Rect2 = other.contact_bounds() if other is DefenseurScript else other.bounds()
			if defender.contact_bounds().grow(1.0).intersects(other_bounds):
				_chain_contact(other, defender)
				break

func _start_combo_shot() -> void:
	_finish_combo_shot()
	combo_previous_hits = combo_hits
	combo_previous_piercing = piercing
	combo_hits = 0
	combo_shot_committed = false
	combo_shot_active = true
	_update_combo_label()

func _register_combo_hits(count: int) -> void:
	if not combo_shot_active:
		return
	var previous_hits := combo_hits
	combo_hits += count
	if previous_hits < 3 and combo_hits >= 3:
		_activate_combo_power()
	_update_combo_label()
	queue_redraw()

func _activate_combo_power() -> void:
	if not piercing:
		damage_feedback.trigger_combo()
	piercing = true
	_add_fx_halo(puck_position, puck_radius * 2.4, 0.16, Color(1.0, 0.86, 0.56, 0.52))
	_update_combo_label()
	queue_redraw()

func _finish_combo_shot() -> void:
	if not combo_shot_active:
		return
	if combo_shot_committed:
		piercing = combo_hits >= 3
	else:
		piercing = combo_previous_piercing
		combo_hits = combo_previous_hits
	combo_shot_active = false
	_update_combo_label()
	queue_redraw()

func _update_combo_label() -> void:
	damage_feedback.set_combo_active(piercing)
	if not is_instance_valid(combo_label):
		return
	combo_label.text = "%d hits combo !" % combo_hits
	combo_label.visible = combo_hits >= 2

func _commit_combo_shot() -> void:
	if combo_shot_active:
		combo_shot_committed = true

func _atlas_enemy_defeated(_at: Vector2, enemy: Node2D) -> void:
	if dragged_object == enemy:
		_cancel_swipe()
	var pose: Dictionary = enemy.outcome_pose()
	pose.victorious = enemy.victorious
	_add_pose_visual(pose)
	enemy_outcomes.append(pose)

func _add_pose_visual(pose: Dictionary) -> void:
	var visual := Node2D.new()
	visual.position = pose.position
	var rect: Rect2 = pose.rect
	rect.position -= visual.position
	visual.draw.connect(func() -> void:
		AtlasEnemyScript.draw_shadow(visual, rect)
	)
	var sprite := Sprite2D.new()
	sprite.texture = pose.texture
	sprite.centered = false
	sprite.position = rect.position
	sprite.scale = rect.size / sprite.texture.get_size()
	visual.add_child(sprite)
	$Enemies.add_child(visual)
	pose.visual = visual
	pose.sprite = sprite
	pose.sprite_rest_y = rect.position.y

func _spawn_enemy_fire(at: Vector2, castle_hit: bool = false) -> void:
	var burst_scale := 1.55 if castle_hit else 1.0
	_add_fx_halo(at, 52.0 * burst_scale, 0.28, Color(1.0, 0.52, 0.17, 0.62))
	if is_instance_valid(dragged_object) and not dragged_object.visible:
		_cancel_swipe()
	for index in (52 if castle_hit else 36):
		var duration := randf_range(0.25, 0.62)
		particles.append({
			"position": at,
			"velocity": Vector2.from_angle(randf() * TAU) * randf_range(45, 205) * burst_scale,
			"life": duration,
			"fire_duration": duration,
			"radius": randf_range(2.5, 6.0) * burst_scale,
		})

func _record_trail(start: Vector2, end: Vector2) -> void:
	if start.distance_squared_to(end) < 0.25:
		return
	if trail_segments.size() >= TRAIL_SEGMENT_LIMIT:
		trail_segments.pop_front()
	trail_segments.append({"start": start, "end": end, "time": trail_clock, "piercing": piercing})

func _draw_puck_trail() -> void:
	if trail_segments.is_empty():
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for segment in trail_segments:
		var remaining := 1.0 - clampf((trail_clock - segment.time) / TRAIL_DURATION, 0.0, 1.0)
		var color := FIREBALL_COMBO if segment.piercing else FIREBALL_ORANGE
		color.a = (0.72 if segment.piercing else 0.48) * remaining * remaining
		points.append(segment.start)
		points.append(segment.end)
		colors.append(color)
	draw_multiline_colors(points, colors, clampf(puck_radius * 0.65, 3.0, 26.0), true)

func _add_score(points: int) -> void:
	if lives > 0:
		score += points

func _begin_victory_scene() -> void:
	game_over_ready = true
	velocity = Vector2.ZERO
	_finish_combo_shot()
	combo_label.hide()
	var fallback = AtlasEnemyScript.new()
	for enemy in enemies:
		if not enemy.visible:
			continue
		var actor = enemy if enemy is AtlasEnemyScript else fallback
		actor.position = enemy.position
		actor.dimensions = enemy.dimensions
		actor.victorious = true
		var pose: Dictionary = actor.outcome_pose()
		var rect: Rect2 = pose.rect
		var screen := get_viewport_rect().size
		rect.position = rect.position.clamp(Vector2.ZERO, screen - rect.size)
		pose.rect = rect
		pose.phase = victory_poses.size() * 0.8
		_add_pose_visual(pose)
		victory_poses.append(pose)
		enemy.hide()
	fallback.free()
	_update_lives()

func _clear_victory_scene() -> void:
	game_over_ready = false
	victory_time = 0.0
	for pose in victory_poses:
		pose.visual.queue_free()
	victory_poses.clear()

func _break_defender_shield(defender: Node2D) -> bool:
	var index := enemies.find(defender)
	if index < 0:
		return false
	var soldier = AtlasEnemyScript.new()
	soldier.dimensions = defender.dimensions
	soldier.position = defender.position
	# Keep the sprite's feet at the old defender's front edge.
	soldier.position.y += defender.bounds().end.y - soldier.bounds().end.y
	var peers := enemies.duplicate()
	peers.erase(defender)
	var placement := _find_soldier_placement(soldier, peers)
	if not placement.is_finite():
		soldier.free()
		return false
	soldier.position = placement
	soldier.defeated.connect(_atlas_enemy_defeated.bind(soldier))
	if dragged_object == defender:
		_cancel_swipe()
	defender.hide()
	defender.queue_free()
	$Enemies.add_child(soldier)
	enemies[index] = soldier
	return true

func _find_soldier_placement(soldier: Node2D, peers: Array) -> Vector2:
	var rect: Rect2 = soldier.bounds()
	rect.position -= soldier.position
	var lower := -rect.position
	var upper := get_viewport_rect().size - rect.end
	var desired := soldier.position.clamp(lower, upper)
	if soldier._free(desired, obstacles, peers):
		return desired

	# Check alongside nearby blockers using their edges and the new footprint.
	var xs := [desired.x]
	var ys := [desired.y]
	var reach := rect.size.x * 1.5
	var search := Rect2(desired + rect.position, rect.size).grow(reach)
	for blocker in obstacles + peers:
		if not blocker.visible:
			continue
		var bounds: Rect2 = blocker.bounds()
		if not search.intersects(bounds):
			continue
		xs.append(bounds.position.x - rect.end.x - 0.2)
		xs.append(bounds.end.x - rect.position.x + 0.2)
		ys.append(bounds.position.y - rect.end.y - 0.2)
		ys.append(bounds.end.y - rect.position.y + 0.2)
	var best := Vector2.INF
	var best_distance := reach * reach
	for y in ys:
		for x in xs:
			var candidate := Vector2(x, y).clamp(lower, upper)
			var distance := candidate.distance_squared_to(desired)
			if distance < best_distance and soldier._free(candidate, obstacles, peers):
				best = candidate
				best_distance = distance
	return best

func _update_broken_shields(delta: float) -> void:
	for index in enemies.size():
		var defender = enemies[index]
		if not defender.visible or not defender is DefenseurScript or defender.shield_hits < 2:
			continue
		if defender.shield_break_remaining > 0.0:
			defender.shield_break_remaining = maxf(0.0, defender.shield_break_remaining - delta)
			if defender.shield_break_remaining > 0.000001:
				continue
			defender.shield_break_remaining = 0.0
			defender.queue_redraw()
			_spawn_shield_particles(Vector2(defender.position.x, defender.bounds().end.y), Vector2.DOWN, true)
		defender.shield_conversion_retry -= delta
		if defender.shield_conversion_retry <= 0.0 and not _break_defender_shield(defender):
			# Keep moving unshielded and try again as the crowd clears.
			defender.shield_conversion_retry = 0.1

func _spawn_shield_particles(at: Vector2, normal: Vector2, fragments: bool) -> void:
	if fragments:
		_add_fx_halo(at, 30.0, 0.19, Color(1.0, 0.69, 0.34, 0.45))
	else:
		_add_fx_halo(at, 19.0, 0.13, Color(1.0, 0.82, 0.38, 0.72))
	for index in (12 if fragments else 6):
		var duration := randf_range(0.18, 0.33) if fragments else randf_range(0.08, 0.18)
		var spread := PI if fragments else 0.9
		particles.append({
			"position": at,
			"velocity": normal.rotated(randf_range(-spread, spread)) * randf_range(30, 115),
			"life": duration,
			"radius": randf_range(2.0, 3.2) if fragments else randf_range(0.9, 1.8),
			"duration": duration,
			"color": Color("cbd9e5") if fragments else Color("fff2a1"),
		})

func _load_castle_states() -> void:
	for capture in CASTLE_METADATA.data.captures:
		var box: Dictionary = capture.bbox
		var texture := AtlasTexture.new()
		texture.atlas = CASTLE_ATLAS
		texture.region = Rect2(box.x, box.y, box.width, box.height)
		texture.filter_clip = true
		castle_states[capture.name] = texture
		castle_reference_width = maxf(castle_reference_width, texture.get_width())

func _update_castle() -> void:
	var state := MAX_LIVES + 1 - clampi(lives, 0, MAX_LIVES)
	var castle: Sprite2D = $Castle
	castle.texture = castle_states["Castle_%02d" % state]
	var screen := get_viewport_rect().size
	var factor := screen.x / castle_reference_width
	castle.scale = Vector2.ONE * factor
	castle.position = Vector2(screen.x * 0.5, screen.y + castle_visual_offset_y - castle.texture.get_height() * factor * 0.5)

func _add_fx_halo(at: Vector2, radius: float, duration: float, color: Color) -> void:
	if fx_halos.size() >= FX_HALO_LIMIT:
		fx_halos.pop_front()
	fx_halos.append({"position": at, "radius": radius, "duration": duration, "remaining": duration, "color": color})
	fx_halo_layer.queue_redraw()

func _advance_fx_halos(delta: float) -> void:
	if fx_halos.is_empty():
		return
	for index in range(fx_halos.size() - 1, -1, -1):
		fx_halos[index].remaining -= delta
		if fx_halos[index].remaining <= 0.0:
			fx_halos.remove_at(index)
	fx_halo_layer.queue_redraw()

func _draw_fx_halos() -> void:
	if piercing:
		var radius := puck_radius * 1.95
		var size := Vector2.ONE * radius * 2.0
		fx_halo_layer.draw_texture_rect(FX_HALO, Rect2(puck_position - size * 0.5, size), false, Color(1.0, 0.42, 0.10, 0.75))
	for halo in fx_halos:
		var remaining: float = halo.remaining / halo.duration
		var extent := Vector2.ONE * float(halo.radius) * lerpf(1.23, 0.8, remaining)
		var tint: Color = halo.color
		tint.a *= remaining * remaining
		fx_halo_layer.draw_texture_rect(FX_HALO, Rect2(halo.position - extent, extent * 2.0), false, tint)

func castle_hit_line() -> float:
	return get_viewport_rect().size.y - castle_hit_height

func _advance_castle_shake(delta: float) -> void:
	if castle_shake_remaining <= 0.0:
		return
	castle_shake_remaining = maxf(0.0, castle_shake_remaining - delta)
	var strength := castle_shake_remaining / CASTLE_SHAKE_TIME
	var castle: Sprite2D = $Castle
	castle.offset = Vector2(cos(strength * TAU * 3.0) * 5.0, sin(strength * TAU * 4.0) * 2.0) * strength / castle.scale.x

func _begin_guided_return() -> void:
	var inward := spawn_point() - puck_position
	var entry_speed := maxf(0.0, velocity.dot(inward.normalized()))
	return_start = puck_position
	return_elapsed = 0.0
	return_duration = clampf(inward.length() / (155.0 + entry_speed * 0.45), 0.16, 0.5)
	# A monotone Hermite curve starts with the incoming speed toward the center
	# (within the no-overshoot limit) and has zero speed at the destination.
	return_slope = clampf(entry_speed * return_duration / maxf(inward.length(), 0.001), 0.0, 3.0)
	return_active = true
	return_armed = false
	shot_in_flight = false
	_finish_combo_shot()
	_cancel_swipe()

func _advance_guided_return(delta: float) -> void:
	var before := puck_position
	return_elapsed = minf(return_elapsed + delta, return_duration)
	var t := return_elapsed / return_duration
	var inverse := 1.0 - t
	var progress := t * t * (3.0 - 2.0 * t) + return_slope * t * inverse * inverse
	var destination := spawn_point()
	puck_position = return_start.lerp(destination, progress)
	var derivative := 6.0 * t * inverse + return_slope * inverse * (1.0 - 3.0 * t)
	velocity = (destination - return_start) * (derivative / return_duration)
	_record_trail(before, puck_position)
	if t >= 1.0:
		return_active = false
		velocity = Vector2.ZERO

func _update_fireball_look() -> void:
	var selected = fireball_atlas if fireball_look_sprite else fireball_particles
	if selected == fireball_visual:
		return
	fireball_visual.clear()
	fireball_visual.hide()
	fireball_visual = selected
	fireball_visual.show()
