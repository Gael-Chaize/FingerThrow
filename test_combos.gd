extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://main.tscn").instantiate()
	game.settings_path = ""
	game.lancers_per_wave = 0
	root.add_child(game)
	game.set_physics_process(false)
	game.obstacle_count = 0
	game._update_dimensions()
	game.enemy_speed = 0
	game.wave_remaining = 1000
	game.friction = 0
	game.bounce_life = 0
	game.enemy_hit_life = 0
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(0, -50)}])
	game._launch(2.0)
	assert(game.combo_shot_active and not game.combo_label.visible, "New throw resets combo display")
	for index in 3:
		game._spawn_enemy()
		game.enemies.back().position = Vector2(70, 200)
		game.puck_position = Vector2(70, 200)
		game.velocity = Vector2.ZERO
		game._physics_process(0.001)
		assert(game.combo_hits == index + 1, "One combo hit per destroyed enemy")
		assert(game.combo_label.visible == (index >= 1), "Combo visible from second hit only")
		assert(game.piercing == (index == 2), "Third kill activates piercing")
	game._spawn_enemy(false, true)
	var defender = game.enemies.back()
	defender.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 370)
	game.velocity = Vector2(0, -1000)
	game.puck_life_active = true
	game._physics_process(0.01)
	assert(not defender.visible and game.velocity.y < 0, "Red puck pierces shield and kills directly")
	assert(game.bounce_count == 0 and game.combo_hits == 4, "Piercing shield uses hit count, no rebound")
	game.reset_puck()
	assert(game.piercing and not game.combo_shot_active, "Successful combo grants next throw buff")
	game._start_combo_shot()
	game._commit_combo_shot()
	assert(game.piercing and game.combo_hits == 0, "Next throw retains buff and starts new combo")
	game._register_combo_hits(2)
	game._finish_combo_shot()
	assert(not game.piercing, "Fewer than three hits fails to renew buff")
	game._start_combo_shot()
	game._commit_combo_shot()
	game._register_combo_hits(3)
	game._finish_combo_shot()
	assert(game.damage_feedback.flash.visible, "Gaining combo power flashes")
	assert(is_equal_approx(game.damage_feedback.combo_border.self_modulate.a, 0.25), "Border starts at 25 percent")
	game.damage_feedback.advance(0.36)
	assert(not game.damage_feedback.flash.visible, "Fullscreen flash expires")
	assert(is_equal_approx(game.damage_feedback.combo_border.self_modulate.a, 0.5), "Border peaks at 50 percent")
	game._start_combo_shot()
	game._commit_combo_shot()
	game._register_combo_hits(3)
	game._finish_combo_shot()
	assert(game.piercing and not game.damage_feedback.flash.visible, "Renewing combo power does not flash")
	game._start_combo_shot()
	game._commit_combo_shot()
	game._finish_combo_shot()
	game.damage_feedback.advance(0.13)
	assert(not game.piercing and game.damage_feedback.combo_border.visible, "Expired combo border fades")
	assert(is_equal_approx(game.damage_feedback.combo_border.self_modulate.a, 0.25), "Fade starts at the current intensity")
	game.damage_feedback.advance(0.14)
	assert(not game.damage_feedback.combo_border.visible, "Expired combo border disappears")
	game.restart_game()
	game.wave_remaining = 1000
	game._spawn_enemy(false, true)
	game._spawn_enemy()
	var ram = game.enemies[0]
	var target = game.enemies[1]
	ram.position = Vector2(216, 300)
	target.position = Vector2(216, 230)
	game.chain_reaction = true
	ram.chain_reaction = true
	game._start_combo_shot()
	game._commit_combo_shot()
	game.combo_chain_from_puck = true
	ram.recoil([], game.enemies, 32)
	game.combo_chain_from_puck = false
	assert(game.combo_hits == 2, "Puck-triggered chain counts both enemies")
	game.restart_game()
	assert(not game.piercing and game.combo_hits == 0 and not game.combo_label.visible, "Restart clears combo and buff")
	game.restart_game()
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game.piercing = true
	game.combo_hits = 3
	game.friction = 1000
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(0, -5)}])
	game._launch(2.0)
	assert(game.combo_shot_active and not game.combo_shot_committed, "Weak swipe is provisional")
	game._physics_process(0.5)
	assert(game.piercing and game.combo_hits == 3 and not game.combo_shot_active, "Uncommitted tiny shot preserves combo power")
	game.friction = 0
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(0, -50)}])
	game._launch(2.0)
	game._physics_process(0.12)
	assert(game.combo_shot_committed and not game.in_shooting_zone(game.puck_position), "Center exiting circle commits throw")
	game.reset_puck()
	assert(not game.piercing, "Valid missed throw consumes power")
	game.piercing = true
	game.puck_position = game.spawn_point()
	var point: Vector2 = game.puck_position
	game._begin_swipe(point + Vector2(0, 25))
	game.previous_time -= 0.05
	game._move_pointer(point + Vector2(0, -140))
	assert(game.velocity.y < 0 and game.shot_in_flight, "Swipe remains tracked outside shooting circle")
	game.free()
	print("PASS: combo thresholds, shield piercing, next-shot buff, renewal, expiration and chain attribution")
	quit()
