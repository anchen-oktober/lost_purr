extends SceneTree

# godot --headless --fixed-fps 60 --script res://Scripts/Tests/level_transitions.gd -- --village-regression
var failures := 0
var game: Node
var player: CharacterBody3D
var hud: CanvasLayer

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", game.current_level_id, " ", message)

func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		root.push_input(event, true)

func _travel(level_id: String) -> void:
	await game.change_level(level_id)
	player = current_scene.find_child("PlayerCat", true, false)
	hud = current_scene.find_child("CatStatusHUD", true, false)
	var spawn := current_scene.find_child(game.current_spawn_name, true, false) as Marker3D
	_check(game.current_level_id == level_id and get_nodes_in_group("player").size() == 1, "level or player")
	# Metro starts slightly above a flight of stairs.
	_check(player.global_position.distance_to(spawn.global_position) < 0.4, "spawn")
	_check(player.last_recovery_transform.origin.is_equal_approx(spawn.global_position), "foreign safe point")
	_check(not player.moving and not player.mouse_down and player.velocity.slide(Vector3.UP).length() < 0.02, "movement carried over")
	_check(hud.get_node("FearDebugLabel").is_visible_in_tree(), "hidden fear indicator")

func _check_fear(amount: float, speed: float) -> void:
	var calm := root.get_node("CatCalmManager")
	_check(player.fear == amount and player.move_speed_multiplier == speed, "fear or speed")
	_check(calm.player_cat == player and calm.get_calm() == 100.0 - amount, "calm manager")
	_check(hud.player_cat == player and hud.current_fear == amount, "fear HUD")

func _run() -> void:
	if "--village-regression" not in OS.get_cmdline_user_args():
		printerr("Use -- --village-regression to isolate journal progress")
		quit(2)
		return
	# Exercise MainScene's container path without starting a save session.
	game = root.get_node("GameManager")
	var scene := Node3D.new()
	var container := Node3D.new()
	container.name = "LevelContainer"
	scene.add_child(container)
	root.add_child(scene)
	current_scene = scene

	await _travel("city")
	_check_fear(0.0, 1.0)
	_tap(KEY_F6)
	_tap(KEY_F6)
	_check_fear(50.0, 0.7)
	_tap(KEY_R)
	_check_fear(40.0, 0.85)
	var initial_camera := root.get_camera_3d().name
	_tap(KEY_C)
	_tap(KEY_N)
	await create_timer(0.5).timeout
	var selected := root.get_camera_3d().name
	_check(selected != initial_camera and player.navigation_mode == 1, "C or N did not switch")
	player.moving = true
	player.mouse_down = true
	player.target_position += Vector3.RIGHT
	player.velocity = Vector3.RIGHT
	for level_id in ["metro", "other_world"]:
		await _travel(level_id)
		_check(player.navigation_mode == 1 and root.get_camera_3d().name == selected, "lost C or N selection")
		_check_fear(40.0, 0.85)
		if level_id == "metro":
			_check(player.purr_restore_cooldown_left > 0.0, "purr cooldown reset")
			_tap(KEY_R)
			_check_fear(40.0, 0.85)

	var vision := current_scene.find_child("CatVisionManager", true, false)
	_check(vision.is_cat_vision_forced and vision.is_cat_vision_enabled, "OtherWorld vision")
	_tap(KEY_F7)
	_check_fear(15.0, 1.0)
	for i in 4:
		_tap(KEY_F6)
	_check(player.is_critical_fear and player.controls_locked and hud.is_fear_critical, "critical fear")
	for i in 300:
		await physics_frame
		if not player.is_critical_fear:
			break
	_check_fear(0.0, 1.0)
	_check(not player.controls_locked and player.is_blocked_zone_radius_visible(), "recovery at spawn")
	await _travel("city")
	_check(current_scene.find_child("TemporaryTraumaRadius", true, false) == null, "trauma radius leaked")
	_check_fear(0.0, 1.0)
	unload_current_scene()
	await process_frame
	print("LEVEL_TRANSITIONS failures=", failures)
	quit(1 if failures else 0)
