class_name CatVisionCharacter
extends Node3D

## Transforms one character while Cat Vision is on. Add it under any character
## and choose a form. NPC.tscn already creates its own.
## The manager drives every node of the group with set_cat_vision_amount().

const GROUP := "cat_vision_characters"
const AURA_SHADER := preload("res://Shaders/cat_vision_aura.gdshader")
const FIGURE_SHADER := preload("res://Shaders/cat_vision_figure.gdshader")
const TURN_TIME := 1.4

@export var form: Resource
## Empty means the parent. A path lets the node live outside a generated scene.
@export var character: NodePath
## Size of the aura in metres. Zero measures the character.
@export var size := Vector3.ZERO
## Middle of the aura above the character's origin, used with `size`.
@export var center := Vector3.ZERO
@export var trusted := false:
	set(value):
		trusted = value
		_refresh_model()

var _amount := 0.
var _trust := 0.
var _target: Node3D
var _shell: MeshInstance3D
var _light: OmniLight3D
var _aura := ShaderMaterial.new()
var _figure := ShaderMaterial.new()
var _tinted: Array[MeshInstance3D] = []
var _hidden: Dictionary = {}
var _model: Node3D
var _model_scene: PackedScene

func _ready() -> void:
	add_to_group(GROUP)
	_target = get_parent() as Node3D if character.is_empty() else get_node_or_null(character) as Node3D
	if _target == null or form == null:
		push_warning("CatVisionCharacter needs a character and a form: %s" % get_path())
		set_process(false)
		return
	_trust = 1. if trusted else 0.
	_aura.shader = AURA_SHADER
	_figure.shader = FIGURE_SHADER
	top_level = true
	hide()
	set_process(false)

func set_cat_vision_amount(amount: float) -> void:
	if _target == null or form == null:
		return
	var seen := amount > .02 and _target.is_visible_in_tree()
	_amount = amount if seen else 0.
	if seen == is_processing():
		return
	set_process(seen)
	visible = seen
	if seen:
		_trust = 1. if trusted else 0.
		if _shell == null:
			_build_aura()
		_tint(true)
		_refresh_model()
		_process(0.)
	else:
		_tint(false)
		_show_ordinary_look()

func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		queue_free()
		return
	global_transform = Transform3D(_target.global_basis.orthonormalized(), _target.global_position)
	_trust = move_toward(_trust, 1. if trusted else 0., delta/TURN_TIME)
	var color: Color = form.color_for(false).lerp(form.color_for(true), smoothstep(0., 1., _trust))
	var beat := .86+.14*sin(Time.get_ticks_msec()*.001*TAU*float(form.pulse))
	# The change of heart is a visible flare.
	var flare := 1.+1.3*sin(PI*_trust)
	var glow: float = _amount*beat*flare*form.brightness
	var aura_visible: bool = _model == null or form.aura_with_model
	_shell.visible = aura_visible
	_light.light_color = color
	_light.light_energy = 1.1*glow
	_aura.set_shader_parameter("color", color)
	_aura.set_shader_parameter("strength", glow)
	_figure.set_shader_parameter("color", color)
	_figure.set_shader_parameter("strength", glow)
	_figure.set_shader_parameter("amount", _amount)

func _build_aura() -> void:
	var box := AABB(center-size*.5, size) if size != Vector3.ZERO else _measure()
	var width := maxf(box.size.x, box.size.z)
	_shell = MeshInstance3D.new()
	_shell.name = "Aura"
	var ball := SphereMesh.new()
	ball.radius = .5
	ball.height = 1.
	_shell.mesh = ball
	_shell.material_override = _aura
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.scale = Vector3(width*1.5+.25, box.size.y*1.3+.25, width*1.5+.25)
	_shell.position = box.get_center()
	add_child(_shell)
	_light = OmniLight3D.new()
	_light.omni_range = 1.4+box.size.y*1.3
	_light.position = box.get_center()
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 30.
	_light.distance_fade_length = 12.
	add_child(_light)

## Bounds of everything the character shows, or of its body collision.
func _measure() -> AABB:
	var into := Transform3D(_target.global_basis.orthonormalized(), _target.global_position).affine_inverse()
	var box := AABB()
	for mesh in _meshes():
		var part := into*mesh.global_transform*mesh.get_aabb()
		box = part if not box.has_volume() else box.merge(part)
	if box.has_volume():
		return box
	for shape in _target.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() is PhysicsBody3D and shape.shape != null:
			return into*shape.global_transform*shape.shape.get_debug_mesh().get_aabb()
	return AABB(Vector3(-.3, 0., -.3), Vector3(.6, 1., .6))

func _meshes() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	var nodes := _target.find_children("*", "MeshInstance3D", true, false)
	nodes.push_front(_target)
	for node in nodes:
		# ImmediateMesh draws sight cones, which are not part of the body.
		if node is MeshInstance3D and node.mesh != null and not node.mesh is ImmediateMesh and not is_ancestor_of(node):
			found.append(node)
	return found

func _tint(enabled: bool) -> void:
	if enabled:
		for mesh in _meshes():
			if mesh.material_overlay == null:
				mesh.material_overlay = _figure
				_tinted.append(mesh)
		return
	for mesh in _tinted:
		if is_instance_valid(mesh) and mesh.material_overlay == _figure:
			mesh.material_overlay = null
	_tinted.clear()

func _refresh_model() -> void:
	if form == null or not is_processing():
		return
	var scene: PackedScene = form.model_for(trusted)
	if scene != _model_scene:
		if _model != null:
			_model.queue_free()
			_model = null
		_model_scene = scene
		if scene != null:
			_model = scene.instantiate() as Node3D
			add_child(_model)
	if _model == null:
		_show_ordinary_look()
		return
	# Layers leave `visible` to the story scripts.
	for node in _target.find_children("*", "GeometryInstance3D", true, false)+[_target]:
		if node is GeometryInstance3D and not is_ancestor_of(node) and not _hidden.has(node):
			_hidden[node] = node.layers
			node.layers = 0

func _show_ordinary_look() -> void:
	for node: Variant in _hidden:
		if is_instance_valid(node):
			node.layers = _hidden[node]
	_hidden.clear()
