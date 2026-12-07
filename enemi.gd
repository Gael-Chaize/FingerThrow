class_name Enemi
extends Node2D

signal defeated(at: Vector2)
var extra_life := false
@export var dimensions := Vector2(60, 60):
	set(value):
		dimensions = value
		queue_redraw()
var navigation_timer := 0.0
var navigation_grid := AStarGrid2D.new()
var path := PackedVector2Array()
var wander_phase := randf() * TAU
var wander_time := 0.0
var sidestep_side := 0.0

func advance(delta: float, speed: float, screen: Vector2, goal_y: float, obstacles: Array, peers: Array) -> void:
	if not visible or speed <= 0.0:
		return
	var before := position
	wander_time += delta
	navigation_timer -= delta
	if navigation_timer <= 0.0:
		_plan_through_crowd(screen, goal_y, obstacles, peers)
		navigation_timer = randf_range(0.25, 0.45)
	while not path.is_empty() and position.distance_to(path[0]) < (0.5 if path.size() == 1 else 8.0):
		path.remove_at(0)
	if path.is_empty():
		_try_crowd_step(speed * delta, screen, obstacles, peers)
		return
	var direction := position.direction_to(path[0])
	direction.x += sin(wander_time * 3.1 + wander_phase) * 0.35
	for peer in peers:
		if peer == self or not peer.visible:
			continue
		var offset: Vector2 = position - peer.position
		var separation: float = (dimensions.x + peer.dimensions.x) * 0.65
		if offset.length() < separation and offset.length() > 0.01:
			direction.x += offset.normalized().x * (1.0 - offset.length() / separation) * 1.2
	var motion := direction.normalized() * speed * delta
	if path.size() == 1 and position.distance_to(path[0]) <= 8.0:
		# Snap toward the exit instead of steering past it due to wander.
		motion = position.move_toward(path[0], speed * delta) - position
	# Axis sliding and swept substeps prevent crossing rectangles or other enemies.
	var steps := maxi(1, ceili(motion.length() / 4.0))
	for step in steps:
		for axis in 2:
			var candidate := position
			candidate[axis] += motion[axis] / steps
			var limits := bounds()
			candidate.x = clampf(candidate.x, position.x - limits.position.x, screen.x + position.x - limits.end.x)
			if _free(candidate, obstacles, peers):
				position = candidate
			# A blocked step waits for the scheduled replan, not a grid rebuild every frame.

	if position.distance_squared_to(before) < 0.000001:
		_try_crowd_step(speed * delta, screen, obstacles, peers)

func _plan_through_crowd(screen: Vector2, goal_y: float, obstacles: Array, peers: Array) -> void:
	_rebuild_path(screen, goal_y, obstacles, peers)
	if path.is_empty() and not peers.is_empty():
		# Moving enemies can temporarily close every route on the grid.
		# Keep a route through the scenery and yield locally to the crowd.
		_rebuild_path(screen, goal_y, obstacles, [])

func _try_crowd_step(distance: float, screen: Vector2, obstacles: Array, peers: Array) -> void:
	if sidestep_side == 0.0:
		sidestep_side = 1.0 if position.x < screen.x * 0.5 else -1.0
	var stride := minf(distance, 4.0)
	var body := bounds()
	var minimum_x := position.x - body.position.x
	var maximum_x := screen.x + position.x - body.end.x
	for direction in [Vector2.DOWN, Vector2(sidestep_side, 1).normalized(), Vector2(-sidestep_side, 1).normalized(), Vector2(sidestep_side, 0), Vector2(-sidestep_side, 0)]:
		var candidate: Vector2 = position + direction * stride
		candidate.x = clampf(candidate.x, minimum_x, maximum_x)
		if candidate.distance_squared_to(position) > 0.000001 and _free(candidate, obstacles, peers):
			if not is_zero_approx(candidate.x - position.x):
				sidestep_side = signf(candidate.x - position.x)
			position = candidate
			return

func _free(point: Vector2, obstacles: Array, peers: Array) -> bool:
	var rect := bounds().grow(-0.1)
	rect.position += point - position
	for item in obstacles:
		if rect.intersects(item.bounds()):
			return false
	for peer in peers:
		if peer != self and peer.visible and rect.intersects(peer.bounds()):
			return false
	return true

func _rebuild_path(screen: Vector2, goal_y: float, obstacles: Array, peers: Array) -> void:
	var grid := navigation_grid
	var layout := bounds()
	layout.position -= position
	var origin := -layout.position
	var columns := maxi(2, floori((screen.x - layout.size.x) / 16.0) + 1)
	var rows := maxi(2, ceili((goal_y - origin.y) / 16.0) + 1)
	grid.region = Rect2i(0, 0, columns, rows)
	grid.cell_size = Vector2((screen.x - layout.size.x) / (columns - 1), (goal_y - origin.y) / (rows - 1))
	grid.offset = origin
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region, false)
	# Rasterize expanded rectangles instead of testing every cell against every unit.
	var footprint := _navigation_footprint()
	for item in obstacles + peers:
		if item == self or (item in peers and not item.visible):
			continue
		var blocked: Rect2 = item.bounds()
		blocked = Rect2(blocked.position - footprint.end, blocked.size + footprint.size)
		var first := Vector2i(ceili((blocked.position.x - origin.x) / grid.cell_size.x), ceili((blocked.position.y - origin.y) / grid.cell_size.y))
		var last := Vector2i(floori((blocked.end.x - origin.x) / grid.cell_size.x), floori((blocked.end.y - origin.y) / grid.cell_size.y))
		var area := Rect2i(first, last - first + Vector2i.ONE).intersection(grid.region)
		if area.has_area():
			grid.fill_solid_region(area, true)
	var start := Vector2i(roundi((position.x - origin.x) / grid.cell_size.x), roundi((position.y - origin.y) / grid.cell_size.y))
	start = start.clamp(Vector2i.ZERO, Vector2i(columns - 1, rows - 1))
	grid.set_point_solid(start, false)
	path.clear()
	# Prefer the exit below this enemy, trying alternate lanes if blocked.
	var attempted_goals := 0
	for offset in columns:
		for sign_value in ([1] if offset == 0 else [-1, 1]):
			var x: int = start.x + offset * sign_value
			if x < 0 or x >= columns:
				continue
			var goal := Vector2i(x, rows - 1)
			if not grid.is_point_solid(goal):
				if not peers.is_empty() and attempted_goals >= 6:
					return
				attempted_goals += 1
				path = grid.get_point_path(start, goal)
				if not path.is_empty():
					path.remove_at(0)
					if path.is_empty():
						path.append(grid.get_point_position(goal))
					return

func bounds() -> Rect2:
	return Rect2(position - dimensions * 0.5, dimensions)

func contains(point: Vector2) -> bool:
	return visible and bounds().has_point(point)

func touches_circle(center: Vector2, radius: float) -> bool:
	var rect := bounds()
	return visible and center.distance_squared_to(center.clamp(rect.position, rect.end)) <= radius * radius

func defeat() -> void:
	if not visible:
		return
	hide()
	defeated.emit(position)

func _draw() -> void:
	var rect := Rect2(-dimensions * 0.5, dimensions)
	draw_rect(rect, Color("3aa66a") if extra_life else Color("df785b"))
	draw_rect(rect.grow(-4), Color("b8f5c8") if extra_life else Color("ffccb0"), false, 2)
	if extra_life:
		var arm := minf(dimensions.x, dimensions.y) * 0.22
		draw_line(Vector2(-arm, 0), Vector2(arm, 0), Color.WHITE, 4)
		draw_line(Vector2(0, -arm), Vector2(0, arm), Color.WHITE, 4)

func _navigation_footprint() -> Rect2:
	var rect := bounds()
	rect.position -= position
	return rect
