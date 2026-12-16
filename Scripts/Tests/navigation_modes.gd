extends SceneTree

# godot --headless --fixed-fps 60 --script res://Scripts/Tests/navigation_modes.gd -- --village-regression
const MODES := ["Current", "Sengoku", "Syberia", "Call of the Sea"]
const VIEWS := {"Village": 2, "Park": 3, "City": 2, "Metro": 2, "OtherWorld": 2}
var player: CharacterBody3D
var failures := 0
var context := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", context, " ", message)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _click(point: Vector2, down: bool, double := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	event.double_click = double
	root.push_input(event, true)

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _horizontal(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0, vector.z)

func _run() -> void:
	if "--village-regression" not in OS.get_cmdline_user_args():
		printerr("Use -- --village-regression to isolate journal progress")
		quit(2)
		return
	for level: String in VIEWS:
		if level == "Park":
			for i in 3:
				_tap(KEY_N)
			await root.get_node("GameManager").jump_to_level("park")
		else:
			if change_scene_to_file("res://Scenes/Levels/%s.tscn" % level) != OK:
				quit(2)
				return
			await scene_changed
		await _ticks(24)
		# Stop streaming audio early so the dummy driver can drain before unload.
		for audio in current_scene.find_children("*", "AudioStreamPlayer", true, false):
			audio.stop()
		player = current_scene.find_child("PlayerCat", true, false)
		if level == "Village":
			await create_timer(9.0).timeout
			_tap(KEY_N)
			_tap(KEY_N)
			var point := root.get_camera_3d().unproject_position(player.global_position + Vector3.RIGHT * 3.0)
			_click(point, true, true)
			_click(point, false)
			await _ticks(3)
			var quest := current_scene.find_child("Chapter1QuestManager", true, false)
			_check(quest.get_quest_state("Tutorial_01_Run") == 2, "Syberia run tutorial")
			_tap(KEY_N)
			_check(not player.get("moving") and not player.get("is_running"), "double click survived N")
			_tap(KEY_N)
		if level == "Park":
			_check(player.get("navigation_mode") == 3, "navigation lost on travel")
			_tap(KEY_E)
			_tap(KEY_E)
			_tap(KEY_N)
		await _ticks(3)
		var spawn := player.global_position
		var vision := current_scene.find_child("CatVisionManager", true, false)
		var label: Label = player.get("_navigation_label")
		var hint: Label = player.get_node("NavigationHUD/NavigationHint")
		for mode in MODES.size():
			for view in VIEWS[level]:
				context = "%s %s view %d" % [level, MODES[mode], view]
				print("TEST ", context)
				_check(get_nodes_in_group("player").size() == 1, "duplicate cat")
				_check(player.get("navigation_mode") == mode, "unexpected mode")
				_check(hint.is_visible_in_tree() and hint.text == "Навигация — %s  [N]" % MODES[mode], "navigation hint")
				var camera := root.get_camera_3d()
				var first_person := mode == 3
				_check(player.get_node("cat").visible != first_person, "cat visibility")
				_check((camera.global_position.distance_to(player.global_position) < 0.8) == first_person, "viewpoint")
				_key(KEY_Q, true)
				_check(vision.get("is_cat_vision_enabled"), "cat vision")
				_key(KEY_Q, false)
				_tap(KEY_R)
				_check(player.get("purr_tween") != null, "purr")
				if mode in [1, 3]:
					await _keyboard()
				else:
					await _pointer(mode == 2)
				var previous_mode: int = camera.get("camera_mode")
				_tap(KEY_C)
				await _ticks(28)
				_check(player.get("navigation_mode") == mode, "C changed navigation")
				_check(camera != root.get_camera_3d() or camera.get("camera_mode") != previous_mode, "C did not switch")
				player.global_position = spawn
				await _ticks(8)
			var selected := root.get_camera_3d()
			_tap(KEY_SPACE)
			_check(player.velocity.y > 0, "jump")
			_tap(KEY_N)
			_check(player.velocity.y > 0, "N cancelled jump")
			_check(root.get_camera_3d() == selected, "N changed camera")
			_check(not player.get("moving") and not player.get("mouse_down") and player.get("target_position") == player.global_position, "route reset")
			_check(label.visible and label.text == MODES[(mode + 1) % MODES.size()], "mode label")
			await _ticks(40)
			_check(absf(label.get_rect().get_center().x - root.get_visible_rect().get_center().x) < 1.0, "label alignment")
		await create_timer(2.5).timeout
		_check(not label.visible, "label timeout")
		_check(hint.is_visible_in_tree() and hint.text.contains("Current"), "navigation hint disappeared")
		if level in ["Village", "Park"]:
			_tap(KEY_C)
			_tap(KEY_N)
			_check(root.get_camera_3d() == current_scene.get_node("CameraRig").active_camera, "stale camera blend")
			for i in 3:
				_tap(KEY_N)
	unload_current_scene()
	await _ticks(5)
	print("NAVIGATION failures=", failures)
	quit(0 if failures == 0 else 1)

func _keyboard() -> void:
	var camera := root.get_camera_3d()
	var start := player.global_position
	_key(KEY_W, true)
	await _ticks(4)
	var forward := _horizontal(-camera.global_basis.z).normalized()
	_check((player.global_position - start).dot(forward) > 0.05, "W movement")
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(210, 32)
	root.push_input(mouse, true)
	await _ticks(3)
	var turned := _horizontal(-camera.global_basis.z).normalized()
	_check(turned.dot(forward) < 0.9 and _horizontal(player.velocity).normalized().dot(turned) > 0.98, "mouse steering")
	_key(KEY_D, true)
	_key(KEY_SHIFT, true)
	await _ticks(2)
	_check(absf(_horizontal(player.velocity).length() - player.get("speed") * player.get("run_speed_multiplier")) < 0.25, "diagonal sprint")
	_key(KEY_SHIFT, false)
	_key(KEY_D, false)
	_key(KEY_W, false)
	await _ticks(2)
	_check(not player.get("moving"), "key release")
	_tap(KEY_J)
	_key(KEY_W, true)
	_tap(KEY_N)
	await _ticks(2)
	_check(not player.get("moving"), "journal lock")
	_key(KEY_W, false)
	_tap(KEY_J)
	await _ticks(2)

func _pointer(syberia: bool) -> void:
	var camera := root.get_camera_3d()
	var start := player.global_position
	var initial_yaw := camera.global_rotation.y
	var point := camera.unproject_position(start + camera.global_basis.x * 2.5 - Vector3.UP * 0.45)
	_key(KEY_SHIFT, true)
	_click(point, true)
	_click(point, false)
	await _ticks(3)
	_check(player.get("is_running") != syberia, "Shift")
	_check((player.global_position - start).dot(camera.global_basis.x) > 0.05, "click movement")
	_key(KEY_SHIFT, false)
	_click(point, true, true)
	_click(point, false)
	await _ticks(2)
	_check(player.get("is_running") == syberia, "double click")
	if syberia:
		_check(absf(angle_difference(initial_yaw, camera.global_rotation.y)) > 0.001, "no automatic framing")
	_click(point, true)
	var motion := InputEventMouseMotion.new()
	motion.position = camera.unproject_position(start - camera.global_basis.x * 2.5 - Vector3.UP * 0.45)
	motion.relative = motion.position - point
	root.push_input(motion, true)
	await _ticks(14)
	_check(player.velocity.dot(camera.global_basis.x) < -0.5, "held cursor did not change direction")
	_click(point, false)
	_check(not player.get("moving") and not player.get("is_running"), "hold release")
	if syberia:
		var right := InputEventMouseButton.new()
		right.button_index = MOUSE_BUTTON_RIGHT
		right.pressed = true
		root.push_input(right, true)
		# Both C views on a single Camera3D share their manual offset.
		var center: float = camera.get("_view_yaw")
		motion.relative = Vector2(-1200.0 if angle_difference(center, initial_yaw) < 0 else 1200.0, 0.0)
		root.push_input(motion, true)
		right.pressed = false
		root.push_input(right, true)
		await _ticks(2)
		var turn := absf(angle_difference(center, camera.global_rotation.y))
		_check(turn > 0.1 and turn <= deg_to_rad(30.1), "Syberia turn limit")
