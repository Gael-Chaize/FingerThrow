extends "res://ennemi_atlas.gd"
class_name Defenseur

signal chain_contact(other: Node2D)
var chain_reaction := false
const SHIELD_ATLAS = preload("res://SOURCES/NPC/Shield.png")
const SHIELD_METADATA = preload("res://SOURCES/NPC/Shield.json")
static var shield_frames: Dictionary = {}
var shield_hits := 0
var shield_break_remaining := 0.0
var shield_conversion_retry := 0.0

func register_shield_hit() -> void:
	shield_hits += 1
	if shield_hits == 2:
		shield_break_remaining = 0.25
	queue_redraw()

func advance(delta: float, speed: float, screen: Vector2, goal_y: float, obstacles: Array, peers: Array) -> void:
	if not visible or _try_chain_contact(position, peers):
		return
	if speed <= 0:
		return
	navigation_timer -= delta
	var lookahead := maxf(110.0, speed * 1.1)
	var direction := Vector2.DOWN
	var travel := speed * delta
	var approach := bounds()
	approach.position.y = approach.end.y - 0.1
	approach.size.y = minf(lookahead, dimensions.y + 16.0)
	var peer_ahead := false
	if not chain_reaction:
		for peer in peers:
			if peer != self and peer.visible and approach.intersects(peer.bounds()):
				peer_ahead = true
				break
	if peer_ahead or not _segment_clear(position, position + Vector2.DOWN * lookahead, obstacles):
		if navigation_timer <= 0:
			# Keep chain reactions possible instead of routing around their targets.
			var traffic_ahead: Array = []
			if not chain_reaction:
				for peer in peers:
					if peer != self and peer.visible and peer.position.y >= position.y:
						traffic_ahead.append(peer)
			_plan_through_crowd(screen, goal_y, obstacles, traffic_ahead)
			navigation_timer = 0.3
		while not path.is_empty() and position.distance_to(path[0]) < 5:
			path.remove_at(0)
		if path.is_empty():
			var start := position
			if not chain_reaction:
				_try_crowd_step(travel, screen, obstacles, peers)
			_animate_motion(position - start, delta, screen, obstacles, peers)
			return
		var target := path[0]
		# Look ahead along the path for a visible waypoint to smooth the turn.
		for waypoint in path:
			if position.distance_to(waypoint) > lookahead:
				break
			if _segment_clear(position, waypoint, obstacles, peers if peer_ahead else []):
				target = waypoint
		direction = position.direction_to(target)
		travel = minf(travel, position.distance_to(target))
	else:
		path.clear()
		navigation_timer = 0.0
	var before := position
	var motion := direction * travel
	var steps := maxi(1, ceili(motion.length() / 4.0))
	for step in steps:
		var candidate := position + motion / steps
		candidate.x = clampf(candidate.x, dimensions.x * 0.5, screen.x - dimensions.x * 0.5)
		if _try_chain_contact(candidate, peers):
			return
		if _free(candidate, obstacles, peers):
			position = candidate
		else:
			# Slide around a corner when the diagonal step is still blocked.
			for axis in 2:
				var slide := position
				slide[axis] += motion[axis] / steps
				slide.x = clampf(slide.x, dimensions.x * 0.5, screen.x - dimensions.x * 0.5)
				if _try_chain_contact(slide, peers):
					return
				if _free(slide, obstacles, peers):
					position = slide
			# Keep the periodic replan deadline even when blocked.

	if not chain_reaction and position.distance_squared_to(before) < 0.000001:
		_try_crowd_step(travel, screen, obstacles, peers)
	_animate_motion(position - before, delta, screen, obstacles, peers)

func bounds() -> Rect2:
	return Rect2(position - dimensions * 0.5, dimensions)

func _segment_clear(start: Vector2, end: Vector2, obstacles: Array, peers: Array = []) -> bool:
	var footprint := _navigation_footprint()
	for obstacle in obstacles:
		if _segment_hits_bounds(start, end, obstacle.bounds(), footprint):
			return false
	var body := Rect2(-dimensions * 0.5, dimensions).grow(-0.1)
	for peer in peers:
		if peer != self and peer.visible and _segment_hits_bounds(start, end, peer.bounds(), body):
			return false
	return true

func _segment_hits_bounds(start: Vector2, end: Vector2, rect: Rect2, footprint: Rect2) -> bool:
	var low := rect.position - footprint.end
	var high := rect.end - footprint.position
	var motion := end - start
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		if is_zero_approx(motion[axis]):
			if start[axis] <= low[axis] or start[axis] >= high[axis]:
				return false
			continue
		var first := (low[axis] - start[axis]) / motion[axis]
		var last := (high[axis] - start[axis]) / motion[axis]
		enter = maxf(enter, minf(first, last))
		leave = minf(leave, maxf(first, last))
		if enter >= leave:
			return false
	return true

func _free(point: Vector2, obstacles: Array, peers: Array) -> bool:
	# Include the shield and a small margin when planning around scenery.
	var rect := contact_bounds().grow(4.0)
	rect.position += point - position
	for item in obstacles:
		if rect.intersects(item.bounds()):
			return false
	var body := Rect2(point - dimensions * 0.5, dimensions).grow(-0.1)
	for peer in peers:
		if peer != self and peer.visible and body.intersects(peer.bounds()):
			return false
	return true

func shield_contact(center: Vector2, radius: float) -> Dictionary:
	if not visible or shield_hits >= 2 or center.y < position.y + dimensions.y * 0.5 - 2.0:
		return {}
	var shield_y := position.y + dimensions.y * 0.5 + 5.0
	var closest := Vector2(clampf(center.x, position.x - dimensions.x * 0.5 - 4.0, position.x + dimensions.x * 0.5 + 4.0), shield_y)
	var offset := center - closest
	var distance := offset.length()
	if distance > radius + 3.0:
		return {}
	var normal := offset.normalized() if distance > 0.001 else Vector2.DOWN
	if normal.y < 0:
		normal = Vector2.DOWN
	return {"normal": normal, "depth": radius + 3.0 - distance}

func touches_circle(center: Vector2, radius: float) -> bool:
	return super.touches_circle(center, radius) or not shield_contact(center, radius).is_empty()

func recoil(obstacles: Array, peers: Array, distance: float = 12.0) -> void:
	navigation_timer = 0.0
	path.clear()
	var steps := ceili(maxf(0.0, distance))
	for step in steps:
		var candidate := position + Vector2.UP * minf(1.0, distance - step)
		if _try_chain_contact(candidate, peers):
			return
		if candidate.y < dimensions.y * 0.5 or not _free(candidate, obstacles, []):
			break
		if not _free(candidate, obstacles, peers):
			break
		position = candidate

func _draw() -> void:
	_draw_equipped_body()
	if shield_hits >= 2 and shield_break_remaining <= 0.0:
		return
	if shield_frames.is_empty():
		for capture in SHIELD_METADATA.data.captures:
			var box: Dictionary = capture.bbox
			var texture := AtlasTexture.new()
			texture.atlas = SHIELD_ATLAS
			texture.region = Rect2(box.x, box.y, box.width, box.height)
			texture.filter_clip = true
			shield_frames[capture.name] = {"texture": texture, "pivot": Vector2(capture.pivot.x, capture.pivot.y)}
	var frame: Dictionary = shield_frames["Shield_%02d" % (mini(shield_hits, 2) + 1)]
	var reference: AtlasTexture = shield_frames["Shield_01"].texture
	var factor := dimensions.x * 0.86 / reference.get_width()
	var mount := Vector2(0, dimensions.y * 0.5 - dimensions.x * 0.28)
	var rect := Rect2(mount - Vector2(frame.pivot) * factor, frame.texture.get_size() * factor)
	draw_texture_rect(frame.texture, rect, false)

func _try_chain_contact(candidate: Vector2, peers: Array) -> bool:
	if not chain_reaction:
		return false
	var rect := contact_bounds()
	rect.position += candidate - position
	for peer in peers:
		var other_bounds: Rect2 = peer.contact_bounds() if peer.has_method("contact_bounds") else peer.bounds()
		if peer != self and peer.visible and rect.grow(1.0).intersects(other_bounds):
			chain_contact.emit(peer)
			return not visible
	return false

func contact_bounds() -> Rect2:
	# The shield extends nine pixels beyond the body's lower face.
	var rect := bounds()
	if shield_hits < 2:
		rect.size.y += 9.0
	return rect

func _navigation_footprint() -> Rect2:
	var footprint := contact_bounds().grow(4.0)
	footprint.position -= position
	return footprint

func _draw_equipped_body() -> void:
	var front := dimensions.y * 0.5
	_draw_body(front - frame_bounds(frame_name, mirrored).end.y)
