extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://main.tscn").instantiate()
	game.settings_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.obstacle_count = 0
	game._update_dimensions()
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game.friction = 0
	game.enemy_hit_life = 0
	game._spawn_enemy(false, false, true)
	var lancer = game.enemies.back()
	lancer.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 390)
	game.velocity = Vector2(0, -1000)
	game.puck_life_active = true
	game._physics_process(0.01)
	assert(game.puck_exploded and lancer.visible, "Pike destroys frontal puck and survives")
	assert(lancer.position == Vector2(216, 300), "Pike impact causes no recoil")
	game.puck_position = Vector2(216, 390)
	game.velocity = Vector2(0, -1000)
	game.piercing = true
	game._physics_process(0.01)
	assert(not game.puck_exploded and not lancer.visible and game.velocity.y < 0, "Red puck pierces pike and destroys lancer without rebound")
	game._spawn_enemy(false, false, true)
	lancer = game.enemies.back()
	lancer.position = Vector2(216, 300)
	game.puck_position = Vector2(156, 300)
	game.velocity = Vector2(1000, 0)
	game.puck_life_active = true
	game._start_combo_shot()
	game._physics_process(0.01)
	assert(not lancer.visible and game.combo_hits == 1, "Side hit kills lancer and counts for combo")
	game._spawn_enemy(false, false, true)
	lancer = game.enemies.back()
	lancer.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 240)
	game.velocity = Vector2(0, 1000)
	game._physics_process(0.01)
	assert(not lancer.visible, "Rear hit kills lancer")
	game._spawn_enemy(false, false, true)
	lancer = game.enemies.back()
	lancer.position = Vector2(216, 100)
	var blocker = game.ObstacleScript.new()
	blocker.position = Vector2(216, 400)
	for frame in 1800:
		lancer.advance(1.0 / 60, 100, Vector2(432, 768), 738, [blocker], [])
		assert(not lancer.contact_bounds().intersects(blocker.bounds()), "Lancer body and pike avoid obstacle")
		if lancer.position.y >= 650:
			break
	assert(lancer.position.y >= 650, "Lancer anticipates and passes obstacle")
	blocker.free()
	game.enemy_speed = 100
	game.lancer_speed_multiplier = 1.5
	assert(game._enemy_speed(lancer) == 150, "Lancer speed uses common base")
	game.wave_size = 0
	game.defenders_per_wave = 0
	game.lancers_per_wave = 2
	game.restart_game()
	game.spawn_remaining = 1000
	game._update_enemies(game.stage_banner_duration)
	assert(game.pending_types.count(3) == 2 and game.lives_label.visible, "Lancer-only waves keep life system active")
	game.free()
	print("PASS: lancer frontal lethality, no recoil, red puck, side/rear kills, obstacle avoidance, speed and waves")
	quit()
