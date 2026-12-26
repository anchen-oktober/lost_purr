class_name CatEyes
extends Camera3D

## The world from the cat's head while Q is held.
##
## One ordinary lens keeps houses and posts straight. A cat's 200 degrees do not
## fit on a screen without bending it, so the edges only blur and darken.

const EYES_SHADER := preload("res://Shaders/cat_eyes.gdshader")
const COLD_SHADER := preload("res://Shaders/cat_eyes_cold.gdshader")
## Where the head of the cat model is, relative to the body.
const EYE_HEIGHT := .03
const EYE_FORWARD := .2
const PITCH_LIMIT := deg_to_rad(75.)

## Field of view from the left to the right edge. Lines stay straight at any
## value, but above 105 things near the edges look stretched.
@export_range(60., 120., 1., "suffix:°") var field_of_view := 95.
@export_range(.0005, .01, .0001) var look_sensitivity := .0028
@export_range(0., 60., .5, "suffix:m") var sharp_distance := 14.
@export_range(0., .1, .005) var far_blur := .02
@export var close_time := .1
@export var open_time := .2

var player: CharacterBody3D
var camera_rig: Node3D
var wanted := false
var is_open := false

var _yaw := 0.
var _pitch := 0.
var _lids := 0.
var _stride := 0.
var _eye_point: Vector3
var _material := ShaderMaterial.new()
var _screen := ColorRect.new()
var _cold := ShaderMaterial.new()
var _cold_view := MeshInstance3D.new()
## See-through parts of the world and how they look without the cat's eyes.
var _scenery: Dictionary = {}
var _scenery_found := false

func _ready() -> void:
	process_priority = 10
	near = .03
	# Vision fog hides everything beyond this.
	far = 260.
	keep_aspect = KEEP_WIDTH
	fov = field_of_view
	current = false
	var sharpness := CameraAttributesPractical.new()
	sharpness.dof_blur_far_enabled = far_blur > 0.
	sharpness.dof_blur_far_distance = sharp_distance
	sharpness.dof_blur_far_transition = sharp_distance*3.
	sharpness.dof_blur_amount = far_blur
	attributes = sharpness
	_material.shader = EYES_SHADER
	_cold.shader = COLD_SHADER
	_cold.render_priority = Material.RENDER_PRIORITY_MIN
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2., 2.)
	sheet.material = _cold
	_cold_view.mesh = sheet
	_cold_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader stretches the quad over the screen wherever the camera looks.
	_cold_view.custom_aabb = AABB(Vector3.ONE*-1000., Vector3.ONE*2000.)
	_cold_view.hide()
	add_child(_cold_view)
	var layer := CanvasLayer.new()
	# Above the world, below every label and menu.
	layer.layer = -1
	add_child(layer)
	_screen.material = _material
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.hide()
	layer.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _input(event: InputEvent) -> void:
	if not is_open or JournalManager.is_scene_input_blocked():
		return
	if event is InputEventMouseMotion:
		_yaw = wrapf(_yaw-event.relative.x*look_sensitivity, -PI, PI)
		_pitch = clampf(_pitch-event.relative.y*look_sensitivity, -PITCH_LIMIT, PITCH_LIMIT)

func _process(delta: float) -> void:
	# Cutscenes, panic and loading own the camera.
	var should_open: bool = wanted and not player.controls_locked \
		and not JournalManager.is_player_control_locked() and not GameManager.is_loading_level
	if should_open != is_open:
		_lids = move_toward(_lids, 1., delta/close_time)
		if _lids >= 1.:
			if should_open:
				_open()
			else:
				_close()
	else:
		_lids = move_toward(_lids, 0., delta/open_time)
	_screen.visible = is_open or _lids > 0.
	_material.set_shader_parameter("lids", smoothstep(0., 1., _lids))
	if is_open:
		_follow(delta)

## Colour of the level's vision fog and how much of it lies over the picture.
func set_veil(color: Color, amount: float) -> void:
	_material.set_shader_parameter("veil", Color(color, amount))

## Danger has its own red palette, which must not be cooled.
func set_cold(amount: float) -> void:
	_cold.set_shader_parameter("amount", amount)

## The cold sheet cannot reach see-through scenery: leaves, roofs and path edges.
## Leaves become cut-out, which it does reach, and the rest gets a cold colour.
func _cool_scenery() -> void:
	if not _scenery_found:
		_scenery_found = true
		_find_scenery()
	for material: BaseMaterial3D in _scenery:
		if material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		else:
			var light := material.albedo_color.get_luminance()
			material.albedo_color = Color(light*.4, light*.95, light*1.6, material.albedo_color.a)

## Levels share these materials, so they must never stay changed.
func _restore_scenery() -> void:
	for material: BaseMaterial3D in _scenery:
		material.transparency = _scenery[material].transparency
		material.albedo_color = _scenery[material].color

func _find_scenery() -> void:
	for node in player.owner.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh != null:
			mesh = node.multimesh.mesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var material: Material = node.material_override
			if material == null:
				material = node.get_active_material(surface) if node is MeshInstance3D else mesh.surface_get_material(surface)
			if material is BaseMaterial3D and _is_scenery(material) and not _scenery.has(material):
				_scenery[material] = {"transparency": material.transparency, "color": material.albedo_color}

## Markers, trails and trigger zones glow or are made by scripts; scenery is not.
func _is_scenery(material: BaseMaterial3D) -> bool:
	return material.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS] \
		and material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED \
		and not material.emission_enabled and not material.resource_path.is_empty()

func _exit_tree() -> void:
	if is_open:
		_restore_scenery()

func close_now() -> void:
	_lids = 0.
	_screen.hide()
	if is_open:
		_close()

func _open() -> void:
	is_open = true
	if player.navigation_mode == player.NavigationMode.CALL_OF_THE_SEA:
		_yaw = camera_rig.active_camera._view_yaw
		_pitch = camera_rig.active_camera._view_pitch
	else:
		# Look where the cat is facing, not where the camera above it does.
		_yaw = wrapf(player.cat_model.rotation.y+PI, -PI, PI)
		_pitch = 0.
	_eye_point = _head()
	camera_rig.finish_transition()
	camera_rig.active_camera.is_rotating_with_mouse = false
	player.set_looking_through_eyes(true)
	make_current()
	_material.set_shader_parameter("seeing", 1.)
	_cold_view.show()
	_cool_scenery()
	_follow(0.)

func _close() -> void:
	is_open = false
	if player.navigation_mode == player.NavigationMode.CALL_OF_THE_SEA:
		camera_rig.active_camera._view_yaw = _yaw
		camera_rig.active_camera._view_pitch = _pitch
	player.set_looking_through_eyes(false)
	camera_rig.active_camera.update_camera_now()
	camera_rig.finish_transition()
	_material.set_shader_parameter("seeing", 0.)
	_cold_view.hide()
	_restore_scenery()

func _head() -> Vector3:
	return player.global_position+Vector3.UP*EYE_HEIGHT-Vector3(sin(_yaw), 0., cos(_yaw))*EYE_FORWARD

func _follow(delta: float) -> void:
	var head := _head()
	# Physics moves the cat in steps; a jump to a checkpoint must not glide.
	if delta <= 0. or _eye_point.distance_to(head) > 1.5:
		_eye_point = head
	_eye_point = _eye_point.lerp(head, 1.-exp(-28.*delta))
	var pace := Vector2(player.velocity.x, player.velocity.z).length() if player.is_on_floor() else 0.
	_stride += pace*delta*2.6
	var step := sin(_stride)*.011*clampf(pace/player.speed, 0., 1.)
	if not player.moving:
		player.cat_model.rotation.y = _yaw+PI
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, 0.)), _eye_point+Vector3.UP*step)
