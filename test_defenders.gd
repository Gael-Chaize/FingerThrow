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
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game.friction = 0
	game.bounce_life = 3
	game.enemy_hit_life = 1
	game._spawn_enemy(false, true)
	var defender = game.enemies.back()
	defender.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 370)
	game.velocity = Vector2(0, -1000)
	game.puck_life_active = true
	game._physics_process(0.01)
	assert(defender.visible and game.velocity.y > 0, "Shield reflects frontal hit and survives")
	assert(defender.position.y < 300, "Shield impact pushes defender back")
	assert(game.bounce_count == 1 and game.enemy_hit_count == 0, "Shield uses rebound budget only")
	game._physics_process(0.01)
	assert(game.bounce_count == 1, "One shield hit counts once")
	defender.position = Vector2(216, 300)
	game.puck_position = Vector2(156, 300)
	game.velocity = Vector2(1000, 0)
	game._physics_process(0.01)
	assert(not defender.visible and game.puck_exploded, "Side destroys defender and uses enemy hit life")
	game._spawn_enemy(false, true)
	defender = game.enemies.back()
	defender.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 240)
	game.velocity = Vector2(0, 1000)
	game.puck_life_active = true
	game.enemy_hit_life = 0
	game._physics_process(0.01)
	assert(not defender.visible and game.enemy_hit_count == 1, "Rear hit destroys defender")
	game._spawn_enemy(false, true)
	defender = game.enemies.back()
	defender.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 370)
	game.velocity = Vector2(0, -1000)
	game.bounce_life = 1
	game.bounce_count = 0
	game.puck_life_active = true
	game._physics_process(0.01)
	assert(defender.visible and game.puck_exploded, "Shield exhausts rebound life and explodes puck")
	game.puck_exploded = false
	game.bounce_life = 0
	game.puck_position = Vector2(216, 370)
	game.velocity = Vector2(0, -1000)
	game.puck_life_active = true
	defender.position = Vector2(216, 300)
	game._physics_process(0.01)
	assert(not game.puck_exploded and defender.visible, "Unlimited rebound budget on shield")
	defender.position = Vector2(80, 100)
	defender.advance(1, 100, Vector2(432, 768), 738, [], [])
	assert(defender.position == Vector2(80, 200), "Defender descends straight")
	var blocker = game.ObstacleScript.new()
	blocker.position = Vector2(80, 290)
	defender.advance(1, 100, Vector2(432, 768), 738, [blocker], [])
	assert(defender.position.x != 80 and not defender.contact_bounds().intersects(blocker.bounds()), "Defender anticipates obstacle and starts turning")
	for frame in 1800:
		defender.advance(1.0 / 60, 100, Vector2(432, 768), 738, [blocker], [])
		assert(not defender.contact_bounds().intersects(blocker.bounds()), "Body and shield never cross obstacle")
		if defender.position.y >= 600:
			break
	assert(defender.position.y >= 600, "Defender passes obstacle and resumes descent")
	blocker.position = Vector2(216, 400)
	defender.position = Vector2(216, 100)
	defender.path.clear()
	defender.navigation_timer = 0
	for frame in 90:
		defender.advance(1.0 / 60, 100, Vector2(432, 768), 738, [blocker], [])
	assert(absf(defender.position.x - 216) > 5 and defender.contact_bounds().end.y < blocker.bounds().position.y - 20, "Anticipatory sidestep begins before contact")
	for frame in 1800:
		defender.advance(1.0 / 60, 100, Vector2(432, 768), 738, [blocker], [])
		assert(not defender.contact_bounds().intersects(blocker.bounds()), "Anticipation preserves shield clearance")
		if defender.position.y >= 650:
			break
	assert(defender.position.y >= 650, "Anticipatory path reaches below obstacle")
	blocker.free()
	game.restart_game()
	game.spawn_remaining = 1000
	game._update_enemies(game.stage_banner_duration)
	assert(game.pending_types.count(2) == 1, "One defender in each wave by default")
	game.setting_fields["wave_size"].value = 0
	game.setting_fields["defenders_per_wave"].value = 2
	assert(game._enemy_mode_active() and game.lives_label.visible, "Defender-only mode keeps lives active")
	game._update_enemies(0.01)
	game._update_enemies(0.4)
	assert(game.enemies.size() == 2, "Defender-only waves spawn configured count")
	for enemy in game.enemies:
		assert(enemy.get_script() == preload("res://defenseur.gd"), "No normal enemies in defender-only wave")
	game.enemies[0].position = Vector2(40, 738)
	game._update_enemies(0.01)
	assert(game.lives == 2, "Defender-only mode loses life at bottom")
	game.setting_fields["defenders_per_wave"].value = 0
	assert(not game._enemy_mode_active() and game.enemies.is_empty() and not game.lives_label.visible, "Both counts zero disables enemies and lives")
	game._update_enemies(100)
	assert(game.pending_enemies == 0, "Both zero stops all waves")
	game.setting_fields["defenders_per_wave"].value = 1
	game.wave_remaining = 1000
	game._spawn_enemy(false, true)
	var speed_target = game.enemies.back()
	speed_target.position = Vector2(80, 100)
	game.enemy_speed = 100
	game.defender_speed_multiplier = 0.5
	game._update_enemies(0.1)
	assert(speed_target.position.is_equal_approx(Vector2(80, 105)), "Defender uses half base speed")
	game.enemy_speed = 200
	game._update_enemies(0.1)
	assert(speed_target.position.is_equal_approx(Vector2(80, 115)), "Changing base speed scales defender speed")
	game.defender_speed_multiplier = 2
	game._update_enemies(0.1)
	assert(speed_target.position.is_equal_approx(Vector2(80, 155)), "Defender uses configured multiplier immediately")
	game.restart_game()
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game._spawn_enemy(false, true)
	game._spawn_enemy()
	var ram = game.enemies[0]
	var target = game.enemies[1]
	ram.position = Vector2(216, 300)
	target.position = Vector2(216, 230)
	ram.recoil([], game.enemies, 32)
	assert(ram.visible and target.visible, "Toggle off preserves enemies on collision")
	game.setting_fields["chain_reaction"].button_pressed = true
	ram.chain_reaction = game.chain_reaction
	ram.position = Vector2(216, 300)
	ram.recoil([], game.enemies, 32)
	assert(not ram.visible and not target.visible, "Recoil chain destroys defender and target")
	assert(game.lives == 3, "Chain reaction costs no player life")
	game._update_enemies(0.001)
	game._spawn_enemy(false, true)
	game._spawn_enemy(false, true)
	ram = game.enemies[0]
	target = game.enemies[1]
	ram.position = Vector2(216, 300)
	target.position = Vector2(216, 365)
	ram.advance(0.1, 100, Vector2(432, 768), 738, [], game.enemies)
	assert(not ram.visible and not target.visible, "Descending defender chain also hits another defender")
	game.restart_game()
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game._spawn_enemy(false, true)
	game._spawn_enemy(false, true)
	ram = game.enemies[0]
	target = game.enemies[1]
	ram.position = Vector2(216, 300)
	target.position = Vector2(216, 368)
	assert(not ram.bounds().intersects(target.bounds()), "Regression: bodies separated but shield touches")
	game._update_enemies(0.01)
	assert(not ram.visible and not target.visible, "Resting shield contact explodes even without movement")
	game._update_enemies(0.01)
	game._spawn_enemy(false, true)
	game._spawn_enemy(false, true)
	ram = game.enemies[0]
	target = game.enemies[1]
	ram.position = Vector2(216, 300)
	target.position = Vector2(276, 300)
	game.chain_reaction = false
	game._update_enemies(0.01)
	assert(ram.visible and target.visible, "Toggle off leaves already touching defenders alive")
	game.chain_reaction = true
	game._update_enemies(0.01)
	assert(not ram.visible and not target.visible, "Enabling toggle resolves defenders already blocked side by side")
	game.restart_game()
	game.wave_remaining = 1000
	game.enemy_speed = 0
	game.breakable_shields = true
	game.bounce_life = 3
	assert(game._spawn_enemy(false, true), "Spawn defender with breakable shield")
	var shielded = game.enemies.back()
	shielded.position = Vector2(216, 300)
	game.puck_position = Vector2(216, 370)
	game.velocity = Vector2(0, -1000)
	game.puck_life_active = true
	game._physics_process(0.01)
	assert(shielded.shield_hits == 1 and game.enemies.back() == shielded, "First hit cracks shield")
	assert(game.velocity.y > 0 and game.bounce_count == 1 and not game.particles.is_empty(), "First hit rebounds with sparks")
	game.puck_position = shielded.position + Vector2(0, 70)
	game.velocity = Vector2(0, -1000)
	game._physics_process(0.01)
	assert(shielded.shield_hits == 2 and game.bounce_count == 2, "Second hit shows broken shield and rebounds")
	game._update_broken_shields(0.24)
	assert(game.enemies.back() == shielded, "Broken sprite stays for a quarter second")
	game._update_broken_shields(0.01)
	var converted = game.enemies.back()
	assert(converted.get_script() == preload("res://ennemi_atlas.gd") and converted.position.y < 300, "Shield hit recoils and converts to ordinary soldier")
	assert(game.velocity.y > 0 and game.bounce_count == 2 and game.score == 0, "Shield break is a rebound, not a kill")
	game.restart_game()
	game.wave_remaining = 1000
	assert(game._spawn_enemy(false, true) and game._spawn_enemy(), "Spawn defender with a following soldier")
	var front = game.enemies[0]
	var follower = game.enemies[1]
	front.chain_reaction = false
	front.position = Vector2(34, 300)
	follower.position = Vector2(34, front.bounds().position.y - (follower.bounds().end.y - follower.position.y) - 3.0)
	front.recoil([], game.enemies, 12.0)
	assert(not front.bounds().intersects(follower.bounds()), "Recoil respects soldier behind")
	front.register_shield_hit()
	front.register_shield_hit()
	game._update_broken_shields(0.25)
	var replacement = game.enemies[0]
	assert(replacement != front and not replacement.bounds().intersects(follower.bounds()), "Larger replacement has clearance from following soldier at screen edge")
	game.restart_game()
	game.chain_reaction = false
	game.wave_remaining = 1000
	assert(game._spawn_enemy() and game._spawn_enemy(false, true) and game._spawn_enemy(false, false, true), "Spawn mixed queue")
	var stopped_soldier = game.enemies[0]
	var queued_defender = game.enemies[1]
	var queued_lancer = game.enemies[2]
	stopped_soldier.position = Vector2(365, 320)
	queued_defender.position = Vector2(365, 220)
	queued_lancer.position = Vector2(365, 153)
	var queue_obstacle = game.ObstacleScript.new()
	queue_obstacle.dimensions = Vector2(70, 65)
	queue_obstacle.position = Vector2(365, 460)
	for frame in 600:
		for unit in [queued_defender, queued_lancer]:
			unit.advance(1.0 / 60.0, 100, Vector2(432, 768), 738, [queue_obstacle], game.enemies)
			assert(not unit.bounds().grow(-0.2).intersects(stopped_soldier.bounds()), "Queue clears without crossing soldier")
			assert(not unit.contact_bounds().intersects(queue_obstacle.bounds()), "Queue clears without crossing scenery")
		if minf(queued_defender.position.y, queued_lancer.position.y) > 560:
			break
	assert(minf(queued_defender.position.y, queued_lancer.position.y) > 560, "Mixed queue detours around stopped soldier and obstacle")
	queue_obstacle.free()
	game.free()
	print("PASS: defender front reflection, recoil, side/rear vulnerability, both budgets, straight movement and wave spawning")
	quit()

