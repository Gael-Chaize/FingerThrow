extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var path := "res://.test_debug_settings.cfg"
	DirAccess.remove_absolute(path)
	var game = load("res://main.tscn").instantiate()
	game.settings_path = path
	root.add_child(game)
	game.set_physics_process(false)
	var expected := {}
	for property in game.setting_fields:
		if game.setting_fields[property] is BaseButton:
			game.setting_fields[property].button_pressed = not game.setting_fields[property].button_pressed
			expected[property] = game.setting_fields[property].button_pressed
			continue
		var field: SpinBox = game.setting_fields[property]
		field.value = field.max_value if field.value == field.min_value else field.min_value
		expected[property] = field.value
	assert(FileAccess.file_exists(path), "Settings file saved automatically")
	game.free()
	var relaunched = load("res://main.tscn").instantiate()
	relaunched.settings_path = path
	root.add_child(relaunched)
	relaunched.set_physics_process(false)
	for property in expected:
		if expected[property] is bool:
			assert(relaunched.get(property) == expected[property], "Restored toggle")
			assert(relaunched.setting_fields[property].button_pressed == expected[property], "Restored toggle UI")
			continue
		assert(is_equal_approx(relaunched.get(property), expected[property]), "Restored setting: " + property)
		assert(is_equal_approx(relaunched.setting_fields[property].value, expected[property]), "Restored UI: " + property)
	assert(relaunched.obstacles.size() == int(expected.obstacle_count), "Restored obstacle count")
	for item in relaunched.obstacles:
		assert(item.dimensions.is_equal_approx(item.sprite_texture.get_size() * (expected.obstacle_scale_percent / 100.0)), "Restored obstacle geometry")
	assert(relaunched.lives == 3, "Session starts fresh")
	relaunched.free()
	DirAccess.remove_absolute(path)
	print("PASS: all debug settings saved on edit and restored in a fresh scene, including UI and geometry")
	quit()
