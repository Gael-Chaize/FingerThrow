extends SceneTree
func _initialize() -> void:
	call_deferred("run_benchmark")
func run_benchmark() -> void:
	seed(12345)
	var peers: Array = []
	var obstacle = load("res://obstacle.gd").new()
	obstacle.position = Vector2(216, 460)
	for index in 20:
		var unit = load("res://defenseur.gd" if index % 2 == 0 else "res://enemi.gd").new()
		unit.position = Vector2(50 + (index % 4) * 100, 40 + (index / 4) * 70)
		peers.append(unit)
	var times: Array[float] = []
	for frame in 180:
		var start := Time.get_ticks_usec()
		for unit in peers:
			unit.advance(1.0 / 60, 65, Vector2(432, 768), 738, [obstacle], peers)
		times.append((Time.get_ticks_usec() - start) / 1000.0)
	var total := 0.0
	for time in times:
		total += time
	times.sort()
	print("20 enemies CPU navigation: mean=%.2f ms p95=%.2f ms max=%.2f ms" % [total / times.size(), times[170], times.back()])
	for unit in peers:
		unit.free()
	obstacle.free()
	quit()
