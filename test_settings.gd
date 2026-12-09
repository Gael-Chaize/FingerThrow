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
	relaunched._import_laptop_settings()
	relaunched.free()
	var mobile = load("res://main.tscn").instantiate()
	mobile.settings_path = path
	root.add_child(mobile)
	var snapshot := ConfigFile.new()
	assert(snapshot.load("res://mobile_debug_settings.cfg") == OK)
	for property in mobile.setting_fields:
		var value: Variant = snapshot.get_value("debug", property)
		if value is bool:
			assert(mobile.get(property) == value, "Imported laptop toggle: " + property)
		else:
			assert(is_equal_approx(mobile.get(property), float(value)), "Imported laptop setting: " + property)
	mobile.setting_fields["puck_radius"].value = 24.0
	mobile.free()
	var mobile_relaunched = load("res://main.tscn").instantiate()
	mobile_relaunched.settings_path = path
	root.add_child(mobile_relaunched)
	mobile_relaunched._import_laptop_settings()
	var saved := ConfigFile.new()
	assert(saved.load(path) == OK)
	assert(saved.get_value("debug", "puck_radius") == 24.0, "One-time import preserves later mobile edits")
	mobile_relaunched.free()
	DirAccess.remove_absolute(path)
	print("PASS: debug settings, geometry and one-time laptop import")
	quit()
