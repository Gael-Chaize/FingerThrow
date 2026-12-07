extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://main.tscn").instantiate()
	game.settings_path = ""
	game.lancers_per_wave = 0
	root.add_child(game)
	game.set_physics_process(false)
	var obstacle_script = preload("res://obstacle.gd")
	obstacle_script.variant_names()
	assert(is_equal_approx(obstacle_script.variants["Obstacle_01"].shadow_base_ratio, 106.0 / 153.0), "Shadow anchors to visible obstacle base")
	game.obstacle.position = Vector2(216, 384)
	game.obstacle.dimensions = Vector2(180, 90)
	game.defenders_per_wave = 0
	game.wave_remaining = 100.0
	game.enemy_speed = 0.0
	assert(game.in_shooting_zone(Vector2(216, 652)), "Spawn inside circle")
	assert(not game.in_shooting_zone(Vector2(60, 652)), "Old bottom band outside circle")
	assert(not game.in_shooting_zone(Vector2(140, 580)), "Bounding box corner outside circle")
	assert(game.puck_position.is_equal_approx(Vector2(216, 652)), "Initial puck at zone center")
	game.swipe_window_ms = 100.0
	game.samples.assign([
		{"time": 1.95, "duration": 0.05, "delta": Vector2(30, -40)},
		{"time": 2.0, "duration": 0.05, "delta": Vector2(30, -40)}
	])
	game._launch(2.0)
	assert(game.velocity.is_equal_approx(Vector2(600, -800)), "Averaged swipe velocity")
	game.velocity = Vector2.ZERO
	game.puck_position = Vector2(216, 652)
	game._begin_swipe(Vector2(100, 702))
	game.previous_time -= 0.1
	game._move_pointer(Vector2(330, 702))
	assert(game.velocity.x > 0 and is_zero_approx(game.velocity.y), "Swipe crossing shooting zone but missing puck still launches")
	game.velocity = Vector2.ZERO
	game._begin_swipe(Vector2(100, 100))
	game._move_pointer(Vector2(330, 100))
	assert(game.velocity == Vector2.ZERO, "Swipe missing shooting zone does nothing")
	game.samples.assign([{"time": 1.0, "duration": 0.02, "delta": Vector2(100, 0)}])
	game._launch(2.0)
	assert(game.velocity == Vector2.ZERO, "Stale samples ignored")
	game.reset_puck()
	game.puck_position = Vector2(31, 300)
	game.velocity = Vector2(-1000, 0)
	game.friction = 0
	game._physics_process(0.1)
	assert(game.velocity.x > 0 and game.puck_position.x >= game.puck_radius, "Wall rebound")
	game.puck_position = Vector2(100, 600)
	game.velocity = Vector2(100, 0)
	game.friction = 350
	game._physics_process(1.0)
	assert(game.velocity == Vector2.ZERO, "Friction stops puck")
	assert(game.puck_position.is_equal_approx(game.shooting_zone().get_center()), "Stopped puck respawns at zone center")
	game.spawn_bottom_percent = 20.0
	game.reset_puck()
	assert(game.puck_position.is_equal_approx(Vector2(216, 594.4)), "Respawn follows configured zone height")
	game._physics_process(0.1)
	assert(game.puck_position.is_equal_approx(Vector2(216, 594.4)), "Resting puck stays at spawn")
	game.spawn_bottom_percent = 12.5
	game.obstacle.position = Vector2(216, 384)
	game.puck_position = Vector2(216, 460)
	game.velocity = Vector2(0, -1000)
	game.friction = 0
	game._physics_process(0.05)
	assert(game.velocity.y > 0, "Obstacle reflects puck")
	assert(game.obstacle.circle_contact(game.puck_position, game.puck_radius).is_empty(), "Puck ejected from obstacle")
	game._begin_swipe(game.obstacle.position)
	game._move_pointer(Vector2(190, 390))
	assert(game.obstacle.position.is_equal_approx(Vector2(190, 390)), "Obstacle drag")
	game._end_swipe(Vector2(190, 390))
	assert(game.dragged_object == null, "Drag released")
	game.reset_puck()
	game.friction = 0
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(0, -50)}])
	game._launch(2.0)
	game._physics_process(0.03)
	assert(game.velocity.y < 0 and not game.return_armed, "No viscosity before leaving zone")
	game.puck_position = Vector2(216, 560)
	game._physics_process(0.01)
	assert(game.return_armed, "Viscosity armed outside circle")
	var before: Vector2 = game.velocity
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(50, 0)}])
	game._launch(2.0)
	assert(game.velocity == before, "Cannot shoot outside circle")
	game.puck_position = Vector2(216, 560)
	game.velocity = Vector2(0, 1000)
	game._physics_process(0.05)
	assert(game.velocity.y > 0 and game.velocity.y < 1000, "Circle entry brakes progressively")
	game._physics_process(1.0)
	assert(game.velocity == Vector2.ZERO and absf(game.puck_position.y - 652) < 0.5, "Fast central entry stops at circle midpoint")
	var resting_position: Vector2 = game.puck_position
	game._physics_process(0.1)
	assert(game.puck_position == resting_position, "No recenter after braking")
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(0, -50)}])
	game._launch(2.0)
	assert(game.velocity.y < 0 and not game.return_armed, "Can relaunch from circle")
	game.puck_position = Vector2(216, 560)
	game.return_armed = true
	game.velocity = Vector2(0, 100)
	game._physics_process(1.0)
	assert(game.velocity == Vector2.ZERO and game.puck_position.is_equal_approx(game.spawn_point()), "Slow entry reaches the center")
	game.reset_puck()
	game.puck_position = game.spawn_point() - Vector2(0, game.zone_radius() - 0.1)
	game.velocity = Vector2.ZERO
	game.shot_in_flight = true
	game.return_armed = true
	var return_start_y: float = game.puck_position.y
	game._physics_process(0.05)
	assert(game.return_active and game.velocity.y > 0 and game.puck_position.y > return_start_y, "Zero-speed entry accelerates toward center")
	game.reset_puck()
	assert(not game.return_active, "Reset clears braking")
	assert(not game.shot_in_flight and not game.return_armed, "Reset clears viscosity state")
	game.restart_game()
	assert(game.lives == 3 and game.enemies.is_empty(), "Restart restores three lives")
	assert(game.stage_label.visible and game.stage_label.text == "Stage 1", "Restart announces Stage 1")
	game._update_enemies(1.9)
	assert(game.wave_number == 0 and game.enemies.is_empty(), "First wave waits for opening banner")
	game._update_enemies(0.1)
	assert(game.enemies.size() == 1 and game.pending_enemies == 2, "Wave queues three staggered arrivals")
	game._update_enemies(0.4)
	game._update_enemies(0.4)
	assert(game.enemies.size() == 3, "Wave spawns multiple enemies")
	for enemy in game.enemies:
		assert(is_zero_approx(enemy.bounds().position.y), "Spawn at top edge")
		assert(not enemy.bounds().intersects(game.obstacle.bounds()), "Spawn avoids obstacle")
	var victim = game.enemies[0]
	assert(is_equal_approx(victim.frame_bounds("Static_001").size.x, game.enemy_width), "Static width sets sprite scale")
	assert(is_equal_approx(victim.frame_bounds("Walk_001").size.x / 206.0, game.enemy_width / 183.0), "Walk frame shares static scale")
	game.puck_position = victim.position
	game._physics_process(0.01)
	assert(not victim.visible and game.lives == 3, "Puck destroys enemy without life loss")
	assert(game.enemy_outcomes.size() == 1 and game.enemy_outcomes[0].texture.region.position == Vector2(438, 287), "Death pose uses authored atlas region")
	game.reset_puck()
	game._update_enemies(0.01)
	var arrival = game.enemies[0]
	arrival.position = Vector2(110, 652)
	game._update_enemies(0.01)
	assert(game.lives == 2 and not arrival.visible, "Enemy rectangle touching circle costs one life")
	game._update_enemies(0.01)
	assert(game.lives == 2, "Arrival counted once")
	assert(game.enemy_outcomes.size() == 2 and game.enemy_outcomes[1].texture.region.position == Vector2(2, 543), "Arrival plays victory pose")
	game._physics_process(0.125)
	assert(game.enemy_outcomes.size() == 2, "Outcome poses remain visible before a quarter second")
	game._physics_process(0.125)
	assert(game.enemy_outcomes.is_empty() and not game.particles.is_empty(), "Outcome poses explode after a quarter second")
	game.restart_game()
	game.wave_remaining = 1000
	game.obstacle.position = Vector2(216, 384)
	for index in 3:
		assert(game._spawn_enemy(), "Spawn AI test enemy")
		game.enemies[index].position = Vector2(140 + index * 80, 100)
	var reached := 0
	for frame in 1800:
		for enemy in game.enemies:
			if not enemy.visible:
				continue
			enemy.advance(1.0 / 60.0, 100, Vector2(432, 768), 577, [game.obstacle], game.enemies)
			assert(not enemy.bounds().grow(-0.2).intersects(game.obstacle.bounds()), "AI never crosses obstacle")
			for peer in game.enemies:
				if peer != enemy and peer.visible:
					assert(not enemy.bounds().grow(-0.2).intersects(peer.bounds()), "Enemies avoid one another")
			if enemy.position.y >= 576:
				enemy.hide()
				reached += 1
	assert(reached == 3, "All enemies navigate around obstacle to shooting zone")
	game.restart_game()
	game.wave_remaining = 1000
	assert(game._spawn_enemy(), "Spawn bottom target")
	var edge_enemy = game.enemies.back()
	edge_enemy.position = Vector2(38, game.castle_hit_line() - (edge_enemy.bounds().end.y - edge_enemy.position.y) - 0.4)
	game._update_enemies(0.01)
	assert(game.lives == 2, "Touching bottom outside circle costs a life")
	assert(game.damage_feedback.remaining > 0 and game.damage_feedback.flash.visible, "Life loss triggers red flash")
	assert(game.damage_feedback.camera.offset.length() > 0, "Life loss triggers camera shake")
	game.damage_feedback.advance(0.15)
	assert(game.damage_feedback.remaining > 0, "Feedback briefly persists")
	game.damage_feedback.advance(0.2)
	assert(not game.damage_feedback.flash.visible and game.damage_feedback.camera.offset == Vector2.ZERO, "Feedback fades and restores camera")
	game.restart_game()
	game.wave_remaining = 1000
	for index in 3:
		game._spawn_enemy()
		game.enemies.back().position = Vector2(60 + index * 100, 738)
	game._update_enemies(0.01)
	assert(game._spawn_enemy(), "A surviving enemy remains for the victory scene")
	assert(game.lives == 0, "Three arrivals cause game over")
	assert(not game.final_score_label.visible, "Final score waits for last explosion")
	game._physics_process(0.125)
	assert(not game.game_over_ready, "Victory pose delay stays active")
	game._physics_process(0.125)
	assert(game.final_score_label.visible and game.victory_poses.size() == 1, "Final score and survivor victory after explosion")
	var jump_y: float = game.victory_poses[0].sprite.position.y
	var shadow_y: float = game.victory_poses[0].visual.position.y
	game._physics_process(0.05)
	assert(game.victory_poses[0].sprite.position.y < jump_y, "Survivor does a small victory hop")
	assert(game.victory_poses[0].visual.position.y == shadow_y, "Victory shadow stays on the ground")
	game._update_enemies(30)
	assert(game.lives == 0 and game.pending_enemies == 0, "Game over stops waves")
	game.restart_game()
	game.wave_remaining = 1000
	game.bounce_life = 3
	game.enemy_hit_life = 1
	game.puck_life_active = true
	for index in 2:
		game.puck_position = Vector2(29, 650)
		game.velocity = Vector2(-100, 0)
		game._confine_puck()
	assert(game.bounce_count == 2 and not game.puck_exploded, "Two wall bounces preserve three-bounce life")
	game.puck_position = Vector2(216, 440)
	game.velocity = Vector2(0, -100)
	game._resolve_obstacle()
	assert(game.puck_exploded and game.puck_position == game.shooting_zone().get_center(), "Third bounce on obstacle explodes and respawns")
	assert(game.particles.size() == 32, "Puck burst emitted")
	game.puck_exploded = false
	game.bounce_life = 0
	game.enemy_hit_life = 2
	game.puck_life_active = true
	for index in 10:
		game._register_bounce()
	assert(game.bounce_count == 10 and not game.puck_exploded, "Zero bounce limit is unlimited")
	for index in 2:
		assert(game._spawn_enemy(), "Spawn contact target")
		var target = game.enemies.back()
		target.position = Vector2(70, 200)
		game.puck_position = target.position
		game.velocity = Vector2.ZERO
		game._physics_process(0.001)
		if index == 0:
			assert(game.enemy_hit_count == 1 and not game.puck_exploded, "First enemy touch preserves two-hit life")
	assert(game.puck_exploded and game.puck_position == game.shooting_zone().get_center(), "Second enemy touch explodes")
	game.puck_exploded = false
	game.bounce_life = 3
	game.enemy_hit_life = 1
	game.puck_life_active = true
	game._spawn_enemy()
	game.enemies.back().position = Vector2(70, 200)
	game.puck_position = Vector2(70, 200)
	game._physics_process(0.001)
	assert(game.puck_exploded, "One enemy hit limit explodes on first target")
	game.puck_exploded = false
	game.bounce_life = 0
	game.enemy_hit_life = 0
	game.puck_life_active = true
	game._spawn_enemy()
	game.enemies.back().position = Vector2(70, 200)
	game.puck_position = Vector2(70, 200)
	game._physics_process(0.001)
	assert(not game.puck_exploded and game.enemy_hit_count == 1, "Zero hit limit is unlimited")
	game.reset_puck()
	game.samples.assign([{"time": 2.0, "duration": 0.05, "delta": Vector2(0, -50)}])
	game._launch(2.0)
	assert(game.bounce_count == 0 and game.enemy_hit_count == 0, "New throw replenishes both counters")
	game.debug_panel.show()
	var frozen_position: Vector2 = game.puck_position
	var frozen_timer: float = game.wave_remaining
	var particle_life: float = game.particles[0]["life"]
	game._physics_process(2.0)
	assert(game.puck_position == frozen_position and game.wave_remaining == frozen_timer, "Debug pauses puck and waves")
	assert(game.particles[0]["life"] == particle_life, "Debug pauses particles")
	game.debug_panel.hide()
	game.restart_game()
	game.spawn_remaining = 1000
	game.extra_life_every_waves = 5
	game.wave_number = 4
	game._update_enemies(game.stage_banner_duration)
	assert(not game.pending_types.has(1), "No life bonus at full health")
	game.wave_number = 0
	game.lives = 2
	for wave in 5:
		game.wave_remaining = 0
		game._update_enemies(0.01)
		var bonuses: int = game.pending_types.count(1)
		assert(bonuses == (1 if wave == 4 else 0), "One green bonus every fifth wave")
	game.restart_game()
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game.enemy_hit_life = 0
	game.lives = 2
	game._spawn_enemy(true)
	var bonus = game.enemies.back()
	bonus.position = Vector2(70, 200)
	game.puck_position = bonus.position
	game._physics_process(0.001)
	assert(game.lives == 3 and not bonus.visible, "Green enemy restores up to three lives")
	game._physics_process(0.001)
	assert(game.lives == 3, "Green enemy awards life once")
	game._spawn_enemy(true)
	game.enemies.back().position = Vector2(70, 738)
	game._update_enemies(0.001)
	assert(game.lives == 3, "Missed bonus causes no damage")
	game.restart_game()
	game.wave_remaining = 1000
	game.enemy_speed = 100
	game.extra_life_speed_multiplier = 2
	game._spawn_enemy(false)
	game._spawn_enemy(true)
	for index in 2:
		var enemy = game.enemies[index]
		enemy.position = Vector2(60 + index * 300, 100)
		enemy.path = PackedVector2Array([Vector2(enemy.position.x, 500)])
		enemy.navigation_timer = 1000
		enemy.wander_time = 0
		enemy.wander_phase = 0
	var normal_start: Vector2 = game.enemies[0].position
	var bonus_start: Vector2 = game.enemies[1].position
	game._update_enemies(0.01)
	var normal_distance: float = game.enemies[0].position.distance_to(normal_start)
	var bonus_distance: float = game.enemies[1].position.distance_to(bonus_start)
	assert(absf(bonus_distance - normal_distance * 2) < 0.001, "Green enemy uses configured speed multiplier")
	game.restart_game()
	game.setting_fields["obstacle_count"].value = 10
	game.setting_fields["obstacle_scale_percent"].value = 30
	assert(game.obstacles.size() == 10, "Ten obstacles fit at the smaller scale")
	var area: Rect2 = game._obstacle_placement_area()
	assert(is_equal_approx(area.position.y, 3 * game._obstacle_unit()) and is_equal_approx(area.end.y, 768 - 2 * game._obstacle_unit()), "Band derives from top and bottom enemy units")
	var placed: Array[Rect2] = []
	for item in game.obstacles:
		assert(item.dimensions.is_equal_approx(item.sprite_texture.get_size() * 0.30), "Atlas scale sets the collision dimensions")
		assert(game._obstacle_fits(item.bounds(), area, placed), "Layout respects margins, spacing and non-overlap")
		placed.append(item.bounds())
	var samples: Array[Rect2] = [Rect2(100, 300, 30, 30)]
	assert(game._obstacle_fits(Rect2(130, 300, 30, 30), area, samples), "Exact contact is allowed")
	assert(not game._obstacle_fits(Rect2(120, 300, 30, 30), area, samples), "Overlap is rejected")
	assert(not game._obstacle_fits(Rect2(140, 300, 30, 30), area, samples), "Narrow gap is rejected")
	var empty_rects: Array[Rect2] = []
	for edge_x in [0.0, 402.0]:
		assert(game._obstacle_fits(Rect2(edge_x, 300, 30, 30), area, empty_rects), "Obstacle may touch either wall")
	for edge_x in [10.0, 392.0]:
		assert(not game._obstacle_fits(Rect2(edge_x, 300, 30, 30), area, empty_rects), "Narrow wall gap is rejected on either side")
	for edge_x in [game._obstacle_unit(), 402.0 - game._obstacle_unit()]:
		assert(game._obstacle_fits(Rect2(edge_x, 300, 30, 30), area, empty_rects), "Exactly one unit is a legal wall gap")
	var old_obstacle = game.obstacles[0]
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	game._input(enter)
	assert(game.obstacles[0] != old_obstacle, "Enter regenerates the layout during play")
	game.setting_fields["enemy_width"].value = 75
	assert(is_equal_approx(game._obstacle_placement_area().position.y, 3 * (75 + game.obstacle_padding)), "Changing enemy width reapplies margins")
	game.setting_fields["obstacle_top_units"].value = 10
	assert(game.obstacles.is_empty() and game.obstacle_count == 10, "Impossible band caps visible obstacles without losing the requested count")
	game.setting_fields["obstacle_top_units"].value = 3
	game.setting_fields["enemy_width"].value = 60
	game.setting_fields["obstacle_count"].value = 0
	assert(game.obstacles.is_empty(), "Zero obstacles supported")
	game.setting_fields["obstacle_count"].value = 1
	assert(game.obstacles.size() == 1, "Can add after removing all")
	game.setting_fields["obstacle_count"].value = 0
	game.setting_fields["wave_size"].value = 0
	assert(game.enemies.is_empty() and not game.lives_label.visible, "Zero enemies disables enemies and life HUD")
	game._update_enemies(100)
	assert(game.enemies.is_empty() and game.pending_enemies == 0, "Zero enemies disables all waves and green bonuses")
	game.restart_game()
	assert(not game.lives_label.visible, "Restart preserves disabled enemy mode")
	game.setting_fields["wave_size"].value = 3
	assert(game.lives_label.visible and game.lives == 3, "Reenabling enemies restores life HUD")
	game.restart_game()
	assert(game.waves_per_stage == 10 and game.stage_banner_duration == 2, "Default stage settings")
	assert(game.stage_end_wave_frequency == 2, "Default stage cadence doubles")
	game.stage_wave_count = 1
	assert(is_equal_approx(game._stage_wave_interval(), game.wave_interval), "First interval uses base cadence")
	game.stage_wave_count = 5
	assert(is_equal_approx(game._stage_wave_interval(), game.wave_interval / 1.5), "Mid-stage interval uses intermediate cadence")
	game.stage_wave_count = 9
	assert(is_equal_approx(game._stage_wave_interval(), game.wave_interval * 0.5), "Final wave is reached at twice the cadence")
	game.stage_wave_count = 0
	game.setting_fields["obstacle_count"].value = 1
	var stage_obstacle = game.obstacles[0]
	game.waves_per_stage = 2
	game.wave_size = 1
	game.enemy_speed = 0
	game._update_enemies(game.stage_banner_duration)
	assert(is_equal_approx(game.wave_remaining, game.wave_interval * 0.5), "Wave scheduler uses the stage cadence")
	game._update_enemies(game.wave_interval * 0.5 + 0.01)
	assert(game.wave_number == 2 and game.stage_waiting_for_clear, "Stage ends after final wave is queued")
	game._update_enemies(game.wave_interval * 2)
	assert(game.wave_number == 2 and not game.stage_label.visible, "Survivors hold the next stage")
	for enemy in game.enemies:
		enemy.defeat()
	game._physics_process(0.2)
	assert(not game.stage_label.visible, "Stage banner waits for end of enemy defeat poses")
	game._physics_process(0.1)
	assert(game.stage_label.visible and game.stage_label.text == "Stage 2", "Next stage is announced before its waves")
	assert(game.obstacles.size() == 1 and game.obstacles[0] != stage_obstacle, "Stage transition regenerates obstacles before the banner")
	game._update_enemies(1.9)
	assert(game.stage_label.visible and game.wave_number == 2, "No enemy spawn during banner")
	game._update_enemies(0.1)
	assert(not game.stage_label.visible and game.stage_number == 2 and game.wave_number == 3, "Next stage begins after banner")
	game.restart_game()
	assert(game.stage_number == 1 and game.stage_wave_count == 0 and game.stage_label.visible and game.stage_label.text == "Stage 1", "Restart resets stage progress")
	game.debug_panel.show()
	await process_frame
	assert(game.debug_panel.size.x <= 432, "Debug panel fits viewport")
	print("PASS: swipe averaging, swept contact, miss, stale samples, rebound, friction, debug width, obstacle collision, dragging, enemy hit, particles, shooting zone, waves, lives, AI navigation, game over, pause and puck life")
	quit()
