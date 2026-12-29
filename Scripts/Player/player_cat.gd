extends CharacterBody3D

enum NavigationMode { CURRENT, SENGOKU, SYBERIA, CALL_OF_THE_SEA }
const NAVIGATION_NAMES := ["Current", "Sengoku", "Syberia", "Call of the Sea"]

const FearReturnPath = preload("res://Scripts/Player/fear_return_path.gd")

const TraumaRadiusVisualScript: Script = preload("res://Scripts/Trauma/trauma_radius_visual.gd")

@onready var cat_animation_player: AnimationPlayer = get_node_or_null("cat/AnimationPlayer")
@onready var cat_model: Node3D = get_node_or_null("cat")
@onready var cat_skeleton: Skeleton3D = get_node_or_null("cat/Armature/Skeleton3D")

signal fear_changed(fear: float, calmness: float, state: String, is_critical: bool)
signal trauma_avoidance_changed(is_active: bool, blocked_zone_name: String, radius_visible: bool)
signal movement_blocked(details: Dictionary)
signal jump_started(position: Vector3)
signal navigation_mode_changed(mode: NavigationMode)

@export var speed: float = 5.0
@export_range(1.0, 5.0, 0.1) var run_speed_multiplier: float = 1.7
@export var hold_threshold: float = 0.2
## Leave empty for the original flat-ground controls. Multi-storey levels can
## put walkable floors on a separate layer, so scenery never intercepts clicks.
@export_flags_3d_physics var floor_pick_mask: int = 0
@export var jump_velocity: float = 4.5
@export var gravity: float = 18.0
@export var max_fear: float = 100.0
@export var fear_per_scare: float = 25.0
@export var restore_quarter_amount: float = 25.0
@export var purr_restore_amount: float = 10.0
@export var purr_restore_cooldown: float = 3.0
@export var can_purr_restore: bool = true
@export var critical_recovery_delay: float = 0.35
@export_range(0.1, 30.0, 0.1) var trauma_block_radius: float = 4.0:
	set(value):
		trauma_block_radius = maxf(0.1, value)
		if is_instance_valid(temporary_trauma_radius):
			temporary_trauma_radius.call("set_radius", trauma_block_radius)
@export var flee_speed: float = 8.0
@export var hiding_recovery_rate: float = 25.0
@export var minimum_hiding_time: float = 1.0
@export var interaction_fallback_range: float = 4.0
@export var movement_debug_enabled: bool = false

var last_movement_blockage: Dictionary = {}
var _movement_debug_last_key: String = ""
var _movement_debug_last_time: int = 0

var target_position: Vector3
var moving: bool = false
var is_running: bool = false
var mouse_down: bool = false
var hold_time: float = 0.0
var _keep_mouse_target_until_motion: bool = false
var _held_cursor: Vector2
var navigation_mode := NavigationMode.CURRENT
var _navigation_label: Label
var _navigation_hint: Label
var _navigation_timer: Timer
var _mouse_captured := false
## Set by CatEyes while Q shows the world from the cat's head.
var looking_through_eyes := false
var _steering := false
var purr_tween: Tween
var fear: float = 0.0
var is_critical_fear: bool = false
var move_speed_multiplier: float = 1.0
var last_recovery_transform: Transform3D
var level_start_transform: Transform3D
var controls_locked: bool = false
var fear_recovery_phase: String = ""
var flee_path: PackedVector3Array = PackedVector3Array()
var flee_destination: Vector3
var flee_retry_left: float = 0.0
var hiding_time: float = 0.0
var _normal_billboard_scale: Vector3 = Vector3.ONE
var cat_vision_manager: Node
var positive_restore_block_time: float = 0.0
var purr_restore_cooldown_left: float = 0.0
var has_active_trauma_avoidance: bool = false
var current_trauma_zone: Node = null
var blocked_zone_name: String = "none"
var last_fear_source_position: Vector3
var temporary_trauma_radius: Node = null
var trauma_warning_cooldown: float = 0.0
var fallback_interactable: Node3D = null
var interaction_candidates: Array[Node3D] = []
var interaction_trigger_candidates: Array[Area3D] = []
var fallback_trigger: Area3D = null

func _ready() -> void:
	add_to_group("player")
	_create_navigation_hud()
	is_running = Input.is_key_pressed(KEY_SHIFT)
	if OS.has_feature("debug") and "--movement-debug" in OS.get_cmdline_user_args():
		movement_debug_enabled = true
	if movement_debug_enabled:
		get_tree().debug_collisions_hint = true
	target_position = global_position
	level_start_transform = global_transform
	last_recovery_transform = level_start_transform
	last_fear_source_position = global_position
	call_deferred("_cache_interaction_candidates")
	_update_fear_state()
	var calm_manager: Node = get_node_or_null("/root/CatCalmManager")
	if calm_manager != null and calm_manager.has_method("register_player"):
		calm_manager.call("register_player", self)	
	if cat_animation_player != null:
		var walk_animation = cat_animation_player.get_animation("Walk_cat")
		if walk_animation != null:
			walk_animation.loop_mode = Animation.LOOP_LINEAR
		else:
			push_warning("Анимация Walk_cat не найдена!")
	else:
		print("AnimationPlayer не найден!")

func _create_navigation_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "NavigationHUD"
	hud.layer = 8
	add_child(hud)
	# Match the camera shortcut in the upper left, below the main menu button.
	_navigation_hint = Label.new()
	_navigation_hint.name = "NavigationHint"
	_navigation_hint.position = Vector2(24, 110)
	_navigation_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_navigation_hint.add_theme_font_size_override("font_size", 18)
	_navigation_hint.add_theme_color_override("font_color", Color.WHITE)
	_navigation_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_navigation_hint.add_theme_constant_override("shadow_offset_x", 1)
	_navigation_hint.add_theme_constant_override("shadow_offset_y", 1)
	hud.add_child(_navigation_hint)
	_update_navigation_hint()

	_navigation_label = Label.new()
	hud.add_child(_navigation_label)
	_navigation_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_navigation_label.offset_top = 36
	_navigation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_navigation_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_navigation_label.add_theme_font_size_override("font_size", 24)
	_navigation_label.add_theme_constant_override("outline_size", 5)
	_navigation_label.hide()
	_navigation_timer = Timer.new()
	_navigation_timer.one_shot = true
	_navigation_timer.timeout.connect(_navigation_label.hide)
	hud.add_child(_navigation_timer)

func _update_navigation_hint() -> void:
	_navigation_hint.text = "Навигация — %s  [N]" % NAVIGATION_NAMES[navigation_mode]

func _uses_keyboard() -> bool:
	return looking_through_eyes or navigation_mode in [NavigationMode.SENGOKU, NavigationMode.CALL_OF_THE_SEA]

func is_first_person() -> bool:
	return looking_through_eyes or navigation_mode == NavigationMode.CALL_OF_THE_SEA

func _refresh_model_visibility() -> void:
	var first_person := is_first_person()
	if cat_model != null:
		cat_model.visible = not first_person
	var glow := get_node_or_null("CatBehindWallsGlow") as Sprite3D
	if glow != null:
		glow.set_physics_process(not first_person)
		if first_person:
			glow.hide()

func set_looking_through_eyes(enabled: bool) -> void:
	if looking_through_eyes == enabled:
		return
	looking_through_eyes = enabled
	# A route chosen by a click carries on, a held button or key does not.
	if mouse_down or _steering:
		mouse_down = false
		moving = false
		target_position = global_position
		_stop_horizontal_movement()
	_steering = false
	if not moving:
		_stop_walk_animation()
	_refresh_model_visibility()

func _capture_mouse(capture: bool) -> void:
	if capture == _mouse_captured:
		return
	_mouse_captured = capture
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE

func _exit_tree() -> void:
	_capture_mouse(false)

func set_navigation_mode(mode: NavigationMode) -> void:
	if navigation_mode == mode:
		return
	navigation_mode = mode
	mouse_down = false
	hold_time = 0.0
	_keep_mouse_target_until_motion = false
	moving = false
	is_running = false
	target_position = global_position
	_stop_horizontal_movement()
	_stop_walk_animation()
	_refresh_model_visibility()
	_capture_mouse(_uses_keyboard() and not JournalManager.is_scene_input_blocked())
	navigation_mode_changed.emit(mode)
	_update_navigation_hint()
	_navigation_label.text = NAVIGATION_NAMES[mode]
	_navigation_label.show()
	_navigation_timer.start(3.0)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_keep_mouse_target_until_motion = false
		if mouse_down:
			_held_cursor = event.position
	if OS.has_feature("debug") and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		movement_debug_enabled = not movement_debug_enabled
		get_tree().debug_collisions_hint = movement_debug_enabled
		print("[Movement] Diagnostics and collision shapes: ", movement_debug_enabled)
		get_viewport().set_input_as_handled()
		return
	if controls_locked or GameManager.is_loading_level:
		if event is InputEventMouseButton and event.pressed:
			_report_movement_blockage("logic", {"reason": "controls_locked", "phase": fear_recovery_phase})
		return

	if not _uses_keyboard() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if JournalManager.is_scene_input_blocked():
			_report_movement_blockage("logic", {"reason": "journal_input_blocked"})
			mouse_down = false
			moving = false
			_stop_horizontal_movement()
			return

		if event.pressed:
			_keep_mouse_target_until_motion = false
			mouse_down = true
			hold_time = 0.0
			_held_cursor = event.position
			if navigation_mode == NavigationMode.SYBERIA:
				is_running = event.double_click
			update_target_from_mouse(_held_cursor)
			moving = mouse_down
			if moving:
				_play_walk_animation()
		else:
			mouse_down = false

			if hold_time >= hold_threshold:
				moving = false
				_stop_walk_animation()
				if navigation_mode == NavigationMode.SYBERIA:
					is_running = false
				_stop_horizontal_movement()
				
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if (looking_through_eyes or navigation_mode != NavigationMode.SYBERIA) and (key_event.physical_keycode == KEY_SHIFT or key_event.keycode == KEY_SHIFT):
			# Running is intentionally independent from Cat Vision, which uses Q.
			is_running = key_event.pressed

		if not key_event.pressed or key_event.echo or JournalManager.is_scene_input_blocked():
			return

		if key_event.physical_keycode == KEY_N:
			set_navigation_mode(((navigation_mode + 1) % NavigationMode.size()) as NavigationMode)
			get_viewport().set_input_as_handled()
		elif key_event.physical_keycode == KEY_SPACE and is_on_floor():
			velocity.y = jump_velocity
			jump_started.emit(global_position)
		elif key_event.physical_keycode == KEY_F6:
			# Debug/test scare input.
			apply_fear_damage(fear_per_scare)
			get_viewport().set_input_as_handled()
		elif key_event.physical_keycode == KEY_F7:
			# Debug/test recovery cheat.
			restore_fear_quarter()
			get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	# A missed key-up event (for example after an alt-tab) must never leave the
	# cat running. Input state also keeps a held Shift working across level loads.
	if looking_through_eyes or navigation_mode != NavigationMode.SYBERIA:
		is_running = Input.is_key_pressed(KEY_SHIFT)
	var blocked := GameManager.is_loading_level or JournalManager.is_scene_input_blocked()
	_capture_mouse(_uses_keyboard() and not blocked)
	if positive_restore_block_time > 0.0:
		positive_restore_block_time = maxf(positive_restore_block_time - delta, 0.0)
	if purr_restore_cooldown_left > 0.0:
		purr_restore_cooldown_left = maxf(purr_restore_cooldown_left - delta, 0.0)
	if trauma_warning_cooldown > 0.0:
		trauma_warning_cooldown = maxf(trauma_warning_cooldown - delta, 0.0)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if not fear_recovery_phase.is_empty():
		_process_fear_recovery(delta)
		return

	if blocked:
		if moving or mouse_down:
			_report_movement_blockage("logic", {"reason": "controls_locked" if controls_locked else "journal_input_blocked"})
		mouse_down = false
		moving = false
		_stop_walk_animation()
		_stop_horizontal_movement()

	if controls_locked:
		_move_and_diagnose()
		return

	_update_interaction_fallback()

	if not blocked and _uses_keyboard():
		_update_keyboard_target()
	elif mouse_down:
		hold_time += delta
		update_target_from_mouse(_held_cursor)
		if navigation_mode == NavigationMode.SYBERIA and mouse_down:
			moving = true

	if moving:
		var direction: Vector3 = target_position - global_position
		direction.y = 0.0

		if direction.length() > 0.1:
			if move_speed_multiplier <= 0.0:
				_report_movement_blockage("logic", {"reason": "fear_speed_zero", "phase": fear_recovery_phase})
			direction = direction.normalized()
			
			var target_angle = atan2(direction.x, direction.z)
			cat_model.rotation.y = lerp_angle(
				cat_model.rotation.y,
				target_angle,
				10.0 * delta
			)
			
			var movement_speed_multiplier: float = move_speed_multiplier
			if is_running:
				movement_speed_multiplier *= run_speed_multiplier
			velocity.x = direction.x * speed * movement_speed_multiplier
			velocity.z = direction.z * speed * movement_speed_multiplier
			_play_walk_animation()
		else:
			_stop_horizontal_movement()
			moving = false
	else:
		_stop_horizontal_movement()

	_move_with_trauma_boundary(delta)
	if not moving:
		_stop_walk_animation()
		if navigation_mode == NavigationMode.SYBERIA and not mouse_down:
			is_running = false

func _update_keyboard_target() -> void:
	# Read the visible camera every tick, including the intermediate poses of a C blend.
	var camera := get_viewport().get_camera_3d()
	var axes := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S))
	)
	if looking_through_eyes:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			axes.y = 1.0
		# Keep walking the clicked route until the player takes over.
		if axes.is_zero_approx() and not _steering:
			return
		_steering = not axes.is_zero_approx()
	moving = camera != null and not axes.is_zero_approx()
	target_position = global_position
	if moving:
		var forward := -camera.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		target_position += forward * axes.y + forward.cross(Vector3.UP) * axes.x

func _move_with_trauma_boundary(delta: float) -> void:
	var previous: Vector3 = global_position
	if has_active_trauma_avoidance:
		var center := Vector2(last_fear_source_position.x, last_fear_source_position.z)
		var from := Vector2(previous.x, previous.z)
		var to := from + Vector2(velocity.x, velocity.z) * delta
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, from, to)
		var radius: float = trauma_block_radius + 0.45
		if closest.distance_to(center) < radius and (from.distance_to(center) >= radius or to.distance_to(center) < from.distance_to(center)):
			_report_movement_blockage("logic", {"reason": "trauma_boundary", "zone": blocked_zone_name, "center": last_fear_source_position, "radius": radius})
			_stop_horizontal_movement()
			moving = false
			target_position = global_position
			_pulse_active_trauma_warning()
	_move_and_diagnose()
	if has_active_trauma_avoidance:
		var old_distance := Vector2(previous.x - last_fear_source_position.x, previous.z - last_fear_source_position.z).length()
		var new_distance := Vector2(global_position.x - last_fear_source_position.x, global_position.z - last_fear_source_position.z).length()
		if new_distance < trauma_block_radius + 0.45 and new_distance < old_distance:
			_report_movement_blockage("logic", {"reason": "trauma_boundary_rollback", "zone": blocked_zone_name, "center": last_fear_source_position, "radius": trauma_block_radius + 0.45})
			global_position.x = previous.x
			global_position.z = previous.z
			_stop_horizontal_movement()

func _move_and_diagnose() -> void:
	var requested := Vector3(velocity.x, 0.0, velocity.z)
	var previous: Vector3 = global_position
	move_and_slide()
	if not movement_debug_enabled or requested.length_squared() < 0.0001:
		return
	var actual := Vector3(global_position.x - previous.x, 0.0, global_position.z - previous.z)
	var expected: float = requested.length() * get_physics_process_delta_time()
	if actual.dot(requested.normalized()) >= expected * 0.5:
		return
	for index in range(get_slide_collision_count()):
		var contact: KinematicCollision3D = get_slide_collision(index)
		if contact.get_normal().dot(requested.normalized()) >= -0.05:
			continue
		var collider: Object = contact.get_collider()
		var details: Dictionary = {
			"reason": "slide_collision", "contact": contact.get_position(),
			"normal": contact.get_normal(), "rid": contact.get_collider_rid(),
			"shape_index": contact.get_collider_shape_index(),
		}
		if collider is Node:
			details["collider"] = str(collider.get_path())
		if collider is Node3D:
			details["collider_position"] = collider.global_position
			details["collider_visible"] = collider.is_visible_in_tree()
		var collider_shape: Object = contact.get_collider_shape()
		if collider_shape is Node:
			details["shape"] = str(collider_shape.get_path())
		if collider != null and collider.is_class("Terrain3D"):
			var spacing: float = float(collider.get("vertex_spacing"))
			var point: Vector3 = contact.get_position()
			details["terrain_cell"] = Vector2i(floori(point.x / spacing), floori(point.z / spacing))
		_report_movement_blockage("physics", details)

func _report_movement_blockage(kind: String, details: Dictionary) -> void:
	if not movement_debug_enabled:
		return
	details["kind"] = kind
	details["player_position"] = global_position
	details["target"] = target_position
	details["fear"] = fear
	last_movement_blockage = details
	var key: String = kind + str(details.get("reason", "")) + str(details.get("collider", ""))
	var now: int = Time.get_ticks_msec()
	if key == _movement_debug_last_key and now - _movement_debug_last_time < 1000:
		return
	_movement_debug_last_key = key
	_movement_debug_last_time = now
	movement_blocked.emit(details)
	print("[Movement] ", details)

func _update_interaction_fallback() -> void:
	if interaction_candidates.is_empty():
		_cache_interaction_candidates()

	var closest_interactable: Node3D = null
	var closest_distance: float = interaction_fallback_range
	for candidate in interaction_candidates:
		if not is_instance_valid(candidate):
			continue
		if candidate.has_method("is_interaction_available") and not bool(candidate.call("is_interaction_available")):
			continue
		var distance := global_position.distance_to(candidate.global_position)
		if distance <= closest_distance:
			closest_interactable = candidate
			closest_distance = distance

	if closest_interactable != fallback_interactable:
		if fallback_interactable != null:
			JournalManager.clear_nearby_object(fallback_interactable)
		fallback_interactable = closest_interactable
		if fallback_interactable != null:
			JournalManager.set_nearby_object(fallback_interactable)
	_update_interaction_trigger_fallback()

func _update_interaction_trigger_fallback() -> void:
	var closest_trigger: Area3D = null
	var closest_distance: float = interaction_fallback_range
	for trigger in interaction_trigger_candidates:
		if not is_instance_valid(trigger) or not trigger.can_process():
			continue
		var distance := global_position.distance_to(trigger.global_position)
		if distance <= closest_distance:
			closest_trigger = trigger
			closest_distance = distance

	if closest_trigger == fallback_trigger:
		return
	if fallback_trigger != null and is_instance_valid(fallback_trigger):
		fallback_trigger.call("_on_body_exited", self)
	fallback_trigger = closest_trigger
	if fallback_trigger != null:
		fallback_trigger.call("_on_body_entered", self)

func _cache_interaction_candidates() -> void:
	interaction_candidates.clear()
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return
	for node in current_scene.find_children("*", "Node3D", true, false):
		if node.has_method("interact") and node is Node3D:
			interaction_candidates.append(node as Node3D)
		if node is Area3D and node.is_in_group("LPTrigger"):
			interaction_trigger_candidates.append(node as Area3D)

func preserve_camera_movement_target() -> void:
	# A stationary held cursor must not redirect the cat when its camera changes.
	# A deliberate mouse movement or a new click resumes normal targeting.
	_keep_mouse_target_until_motion = mouse_down

func update_target_from_mouse(event_position: Vector2 = Vector2.INF) -> void:
	if _uses_keyboard() or _keep_mouse_target_until_motion:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return

	var mouse_pos: Vector2 = get_viewport().get_mouse_position() if event_position == Vector2.INF else event_position
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_direction: Vector3 = camera.project_ray_normal(mouse_pos)

	if navigation_mode == NavigationMode.SYBERIA or floor_pick_mask != 0:
		# Village has uneven terrain. Ignore the cat and trigger areas when picking.
		var mask := floor_pick_mask if floor_pick_mask != 0 else collision_mask
		var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_direction * camera.far, mask, [get_rid()])
		var space := get_world_3d().direct_space_state
		var hit := space.intersect_ray(query)
		if floor_pick_mask != 0 and hit.is_empty():
			# Heightfield rays can miss precisely where the triangles meet.
			var nudge := Vector3(0.012, 0.0, 0.017)
			query.from += nudge
			query.to += nudge
			hit = space.intersect_ray(query)
		target_position = hit.get("position", global_position)
		# Keep steering when holding the cursor past the edge of a narrow floor.
		if floor_pick_mask != 0 and hit.is_empty() and ray_direction.y < -0.001:
			target_position = ray_origin + ray_direction * ((global_position.y - ray_origin.y) / ray_direction.y)
	else:
		var ground_y: float = 0.0
		var distance: float = (ground_y - ray_origin.y) / ray_direction.y
		target_position = ray_origin + ray_direction * distance

	if _is_position_blocked_by_trauma(target_position):
		_report_movement_blockage("logic", {"reason": "trauma_target", "zone": blocked_zone_name, "center": last_fear_source_position, "radius": trauma_block_radius})
		mouse_down = false
		moving = false
		target_position = global_position
		_stop_horizontal_movement()
		_pulse_active_trauma_warning()

func _stop_horizontal_movement() -> void:
	velocity.x = 0.0
	velocity.z = 0.0

func _play_walk_animation() -> void:
	if cat_animation_player == null:
		return
	if not cat_animation_player.is_playing():
		cat_animation_player.play("Walk_cat")
	cat_animation_player.speed_scale = run_speed_multiplier if is_running else 1.0

func _stop_walk_animation() -> void:
	if cat_animation_player != null and cat_animation_player.current_animation == "Walk_cat":
		cat_animation_player.stop()
		if cat_skeleton != null:
			cat_skeleton.reset_bone_poses()

func apply_fear_damage(amount: float, source_node: Node = null) -> void:
	if is_critical_fear or amount <= 0.0:
		return

	# Continuous danger suspends passive healing through the existing recovery gate.
	positive_restore_block_time = maxf(positive_restore_block_time, 0.25)
	fear = clampf(fear + amount, 0.0, max_fear)
	_update_fear_state()

	if fear >= max_fear:
		_enter_critical_fear(source_node)

func restore_fear(amount: float) -> void:
	fear = clampf(fear - amount, 0.0, max_fear)
	_update_fear_state()

func restore_fear_quarter() -> void:
	restore_fear(restore_quarter_amount)

func restore_fear_by_purr() -> bool:
	if not can_purr_restore or is_critical_fear or purr_restore_cooldown_left > 0.0:
		return false

	restore_fear(purr_restore_amount)
	purr_restore_cooldown_left = purr_restore_cooldown
	return true

func can_receive_positive_restore() -> bool:
	return positive_restore_block_time <= 0.0 and not is_critical_fear

func recover_from_fear(amount: float = -1.0) -> void:
	if amount < 0.0:
		restore_fear(max_fear)
	else:
		restore_fear(amount)

func return_home_after_capture() -> void:
	_clear_trauma_avoidance()
	if fear_recovery_phase == "Hiding":
		var billboard := get_node_or_null("CatBillboard") as Sprite3D
		if billboard != null:
			billboard.scale = _normal_billboard_scale
	fear_recovery_phase = ""
	is_critical_fear = false
	controls_locked = false
	flee_path.clear()
	positive_restore_block_time = 0.0
	global_transform = level_start_transform
	target_position = global_position
	velocity = Vector3.ZERO
	moving = false
	mouse_down = false
	if is_instance_valid(cat_vision_manager):
		cat_vision_manager.call("set_cat_critical", false)
	restore_fear(max_fear)

func set_recovery_point(recovery_transform: Transform3D, restore_now: bool = false) -> void:
	last_recovery_transform = recovery_transform
	if restore_now:
		restore_fear_quarter()

func start_level(travel_state: Dictionary) -> void:
	# Movement, the safe point and any trauma zone belong to this map only.
	level_start_transform = global_transform
	last_recovery_transform = level_start_transform
	target_position = global_position
	moving = false
	mouse_down = false
	velocity = Vector3.ZERO
	fear = clampf(travel_state.get("fear", 0.0), 0.0, max_fear)
	purr_restore_cooldown_left = travel_state.get("purr_cooldown", 0.0)
	_update_fear_state()

func capture_progress(save_transform: Transform3D) -> Dictionary:
	return {
		"transform": save_transform,
		"model_rotation": cat_model.rotation,
		"calm": get_calmness(),
		"safe_point": last_recovery_transform,
	}

func restore_progress(data: Dictionary) -> void:
	global_transform = data["transform"]
	cat_model.rotation = data["model_rotation"]
	last_recovery_transform = data["safe_point"]
	target_position = global_position
	moving = false
	mouse_down = false
	velocity = Vector3.ZERO
	fear = clampf(max_fear - float(data["calm"]), 0.0, max_fear)
	_update_fear_state()

func get_calmness() -> float:
	return maxf(0.0, max_fear - fear)

func get_fear_state() -> String:
	if fear_recovery_phase == "Hiding":
		return "Hiding"
	if is_critical_fear or fear >= max_fear:
		return "Critical"

	var calmness: float = get_calmness()
	if calmness > 75.0:
		return "Calm"
	if calmness > 50.0:
		return "Uneasy"
	if calmness >= 25.0:
		return "Scared"
	if calmness > 0.0:
		return "Panic"
	return "Critical"

func get_blocked_zone_name() -> String:
	return blocked_zone_name

func is_blocked_zone_radius_visible() -> bool:
	if not has_active_trauma_avoidance:
		return false
	if current_trauma_zone != null and current_trauma_zone.has_method("is_trauma_radius_visible"):
		return bool(current_trauma_zone.call("is_trauma_radius_visible"))
	return temporary_trauma_radius != null and bool(temporary_trauma_radius.call("is_radius_visible"))

func _update_fear_state() -> void:
	var calmness: float = get_calmness()
	if is_critical_fear:
		move_speed_multiplier = 0.0
	elif calmness > 75.0:
		move_speed_multiplier = 1.0
	elif calmness > 50.0:
		move_speed_multiplier = 0.85
	elif calmness >= 25.0:
		move_speed_multiplier = 0.7
	elif calmness > 0.0:
		move_speed_multiplier = 0.55
	else:
		move_speed_multiplier = 0.0

	fear_changed.emit(fear, calmness, get_fear_state(), is_critical_fear)

func _enter_critical_fear(_source_node: Node = null) -> void:
	if is_critical_fear:
		return
	_stop_walk_animation()
	last_fear_source_position = global_position
	_activate_trauma_avoidance(null)
	is_critical_fear = true
	controls_locked = true
	fear_recovery_phase = "Fleeing"
	mouse_down = false
	moving = false
	flee_destination = last_recovery_transform.origin
	flee_path = FearReturnPath.build(self, flee_destination)
	flee_retry_left = 1.0
	if is_instance_valid(cat_vision_manager):
		cat_vision_manager.call("set_cat_critical", true)
	_update_fear_state()
	print("[Fear] Fleeing to SafePoint ", flee_destination)

func _process_fear_recovery(delta: float) -> void:
	mouse_down = false
	moving = false
	if fear_recovery_phase == "Fleeing":
		var remaining := Vector2(global_position.x - flee_destination.x, global_position.z - flee_destination.z)
		if remaining.length() <= 0.25 and absf(global_position.y - flee_destination.y) < 1.0:
			_return_to_recovery_point()
			return
		while not flee_path.is_empty() and Vector2(flee_path[0].x - global_position.x, flee_path[0].z - global_position.z).length() <= 0.25:
			flee_path.remove_at(0)
		flee_retry_left -= delta
		if (flee_path.is_empty() or get_position_delta().length() < 0.005) and flee_retry_left <= 0.0:
			flee_path = FearReturnPath.build(self, flee_destination)
			flee_retry_left = 1.0
		_stop_horizontal_movement()
		if not flee_path.is_empty():
			var direction: Vector3 = flee_path[0] - global_position
			direction.y = 0.0
			var movement: Vector3 = direction.normalized() * minf(flee_speed, direction.length() / delta)
			velocity.x = movement.x
			velocity.z = movement.z
		else:
			_report_movement_blockage("logic", {"reason": "fear_return_path_empty", "destination": flee_destination})
		_move_and_diagnose()
	elif fear_recovery_phase == "Hiding":
		_stop_horizontal_movement()
		_move_and_diagnose()
		hiding_time += delta
		restore_fear(maxf(hiding_recovery_rate, 0.1) * delta)
		if fear <= 0.0 and hiding_time >= minimum_hiding_time:
			fear_recovery_phase = ""
			is_critical_fear = false
			controls_locked = false
			target_position = global_position
			var billboard := get_node_or_null("CatBillboard") as Sprite3D
			if billboard != null: billboard.scale = _normal_billboard_scale
			_update_fear_state()
			print("[Fear] Recovered; player control restored")

func _return_to_recovery_point() -> void:
	# Arrival starts hiding; no teleport and no immediate control restoration.
	fear_recovery_phase = "Hiding"
	hiding_time = 0.0
	target_position = global_position
	velocity = Vector3.ZERO
	var billboard := get_node_or_null("CatBillboard") as Sprite3D
	if billboard != null:
		_normal_billboard_scale = billboard.scale
		billboard.scale = _normal_billboard_scale * Vector3(1.0, 0.6, 1.0)
	if is_instance_valid(cat_vision_manager):
		cat_vision_manager.call("set_cat_critical", false)
	_update_fear_state()
	print("[Fear] Arrived at SafePoint; hiding and recovering")

func _activate_trauma_avoidance(_source_node: Node) -> void:
	_clear_trauma_avoidance()
	has_active_trauma_avoidance = true
	current_trauma_zone = null
	blocked_zone_name = "last_fright"
	_show_temporary_trauma_radius()
	_emit_trauma_avoidance_changed()

func _clear_trauma_avoidance() -> void:
	if current_trauma_zone != null and current_trauma_zone.has_method("set_trauma_radius_visible"):
		current_trauma_zone.call("set_trauma_radius_visible", false)

	if temporary_trauma_radius != null:
		temporary_trauma_radius.call("set_trauma_radius_visible", false)
		temporary_trauma_radius.queue_free()
		temporary_trauma_radius = null

	has_active_trauma_avoidance = false
	current_trauma_zone = null
	blocked_zone_name = "none"
	_emit_trauma_avoidance_changed()

func _show_temporary_trauma_radius() -> void:
	temporary_trauma_radius = TraumaRadiusVisualScript.new()
	temporary_trauma_radius.name = "TemporaryTraumaRadius"
	get_parent().add_child(temporary_trauma_radius)
	temporary_trauma_radius.global_position = Vector3(last_fear_source_position.x, last_fear_source_position.y - 0.4, last_fear_source_position.z)
	temporary_trauma_radius.call("set_radius", trauma_block_radius)
	temporary_trauma_radius.call("set_trauma_radius_visible", true)

func _is_position_blocked_by_trauma(world_position: Vector3) -> bool:
	if not has_active_trauma_avoidance:
		return false

	if current_trauma_zone != null and current_trauma_zone.has_method("contains_world_position"):
		return bool(current_trauma_zone.call("contains_world_position", world_position))

	var flat_position: Vector3 = Vector3(world_position.x, 0.0, world_position.z)
	var flat_source: Vector3 = Vector3(last_fear_source_position.x, 0.0, last_fear_source_position.z)
	return flat_position.distance_to(flat_source) <= trauma_block_radius

func _pulse_active_trauma_warning() -> void:
	if trauma_warning_cooldown > 0.0:
		return

	trauma_warning_cooldown = 0.5
	if current_trauma_zone != null and current_trauma_zone.has_method("pulse_trauma_radius_warning"):
		current_trauma_zone.call("pulse_trauma_radius_warning")
	elif temporary_trauma_radius != null:
		temporary_trauma_radius.call("pulse_trauma_radius_warning")

func _emit_trauma_avoidance_changed() -> void:
	trauma_avoidance_changed.emit(has_active_trauma_avoidance, blocked_zone_name, is_blocked_zone_radius_visible())

func play_purr_effect() -> void:
	if purr_tween != null:
		purr_tween.kill()

	var cat_billboard: Sprite3D = get_node_or_null("CatBillboard") as Sprite3D
	var cat_light: OmniLight3D = get_node_or_null("CatTrackingLight") as OmniLight3D
	purr_tween = create_tween()
	purr_tween.set_parallel(true)

	if cat_billboard != null:
		cat_billboard.scale = Vector3.ONE
		purr_tween.tween_property(cat_billboard, "scale", Vector3(1.08, 1.08, 1.08), 0.28)
		purr_tween.chain().tween_property(cat_billboard, "scale", Vector3.ONE, 0.38)

	if cat_light != null:
		var base_energy: float = cat_light.light_energy
		purr_tween.tween_property(cat_light, "light_energy", base_energy + 0.35, 0.25)
		purr_tween.chain().tween_property(cat_light, "light_energy", base_energy, 0.55)
