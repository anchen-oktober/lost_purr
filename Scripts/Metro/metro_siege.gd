extends Node

## Each rank bars the full platform. A purr creates a temporary opening.
## Only crossing it dispels the rank and breaks its hold on the owner.
## Each next rank closes sooner and strikes more often. A frightened cat at a
## walk needs 2.2 s from the edge of RANGE, so keep every window above that.
const WINDOWS := [3.4, 2.9, 2.4]
const PERIODS := [2.15, 1.8, 1.5]
const DRAIN := [.3, .6, .9]
const RANGE := 4.9
@onready var cat := $"../PlayerCat"
@onready var sound := $"../Sound"
@onready var vision := $"../CatVisionManager"
@onready var bench := $"../Station/Terminus/RescueBench"
@onready var man := $"../Station/Terminus/RescueBench/Owner/Torso"
@onready var ranks: Array[Node] = $"../Station/Terminus/Ranks".get_children()
var active := false
var cleared := 0
var gap := 0.
var time := 0.
var next_strike := .82
var recoil := 0.
var tendrils := ImmediateMesh.new()
var pulse: MeshInstance3D
var waiting := false
var drain := 0.
var stare := 0.
var hurt := 0.
var shaken: Camera3D
var vignette := TextureRect.new()
var cloth: Array[Node]
@onready var head: Node3D = man.get_node("Head")
@onready var warmth: OmniLight3D = bench.get_node("Warmth")
@onready var glow: OmniLight3D = bench.get_node("Glow")

func _ready() -> void:
	var shade := MeshInstance3D.new()
	shade.mesh = tendrils
	shade.name = "Grasp"
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade.material_override = ink
	bench.add_child(shade)
	shade.top_level = true
	shade.global_transform = Transform3D.IDENTITY
	pulse = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .94
	ring.outer_radius = 1.
	pulse.mesh = ring
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffdf91")
	pulse.material_override = glow
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bench.add_child(pulse)
	pulse.hide()
	cloth = man.get_parent().find_children("*","MeshInstance3D",true,false)
	for rank in ranks:
		for body in rank.get_node("Figures").get_children():
			body.set_meta("facing",body.rotation.y)
	_create_vignette()

func _create_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Hurt"
	layer.layer = 7
	add_child(layer)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([.42,1.])
	fade.colors = PackedColorArray([Color(.05,0.,.01,0.),Color(.05,0.,.01,.94)])
	var edge := GradientTexture2D.new()
	edge.gradient = fade
	edge.fill = GradientTexture2D.FILL_RADIAL
	edge.fill_from = Vector2(.5,.5)
	edge.fill_to = Vector2(1.,1.)
	vignette.texture = edge
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.
	layer.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func front() -> Node3D:
	return ranks[cleared] if active and cleared<ranks.size() else null

func _process(delta: float) -> void:
	hurt = move_toward(hurt,0.,delta*1.7)
	vignette.modulate.a = hurt
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(shaken) and (shaken!=camera or hurt<=0.):
		shaken.h_offset = 0.
		shaken.v_offset = 0.
		shaken = null
	if hurt>0. and camera!=null:
		shaken = camera
		var push := hurt*hurt*.2
		camera.h_offset = push*sin(time*71.)
		camera.v_offset = push*cos(time*57.)

func restore(count: int, was_open: bool) -> void:
	cleared = clampi(count,0,ranks.size())
	for i in cleared:
		ranks[i].hide()
		ranks[i].get_node("Block/Shape").set_deferred("disabled",true)
	if cleared == ranks.size():
		_release()
	elif was_open:
		_open_gap()

func _distance() -> float:
	if cleared==ranks.size():
		return INF
	return ranks[cleared].global_position.x - cat.global_position.x

func can_push() -> bool:
	return active and cat.position.z>=73. and _distance()<=RANGE and gap<=0.

func push() -> void:
	if not can_push():
		return
	_open_gap()
	pulse.global_position = cat.global_position-Vector3.UP*.29
	pulse.scale = Vector3.ONE*.14
	pulse.transparency = 0.
	pulse.show()
	var ring := create_tween().set_parallel()
	ring.tween_property(pulse,"scale",Vector3(5.65,1.,5.65),.68)
	ring.tween_property(pulse,"transparency",1.,.7)
	ring.chain().tween_callback(pulse.hide)
	sound.cue("pipe",cat.global_position,-9.,.62)
	next_strike = maxf(next_strike,1.25)

func _open_gap() -> void:
	gap = WINDOWS[cleared]
	ranks[cleared].get_node("Block/Shape").set_deferred("disabled",true)

func _cross() -> void:
	var rank := ranks[cleared]
	_tear(rank)
	cleared += 1
	gap = 0.
	stare = 1.25
	next_strike = maxf(next_strike,.9)
	if cleared==ranks.size():
		_release()
	SaveManager.request_save()

func _tear(rank: Node3D) -> void:
	sound.cue("tear",rank.global_position+Vector3.UP*1.5,-3.)
	rank.get_node("Warning").light_energy = 0.
	var shreds := rank.get_node("Figures").find_children("*","MeshInstance3D",true,false)
	var rip := create_tween()
	rip.tween_method(func(t: float) -> void:
		for shred in shreds:
			shred.set_instance_shader_parameter("torn",t)
	,0.,1.,.55)
	rip.tween_callback(rank.hide)

func _release() -> void:
	active = false
	tendrils.clear_surfaces()
	man.rotation = Vector3.ZERO
	# Colour and warmth come back once nothing holds him.
	create_tween().tween_method(_drain_owner,drain,0.,1.3)

func _drain_owner(amount: float) -> void:
	drain = amount
	head.rotation.x = amount*.42
	for piece in cloth:
		piece.set_instance_shader_parameter("drained",amount*.92)
	warmth.light_energy = lerpf(5.5,1.5,amount)
	glow.light_energy = lerpf(3.35,.8,amount)

func _physics_process(delta: float) -> void:
	if not active or GameManager.is_loading_level:
		return
	var near: bool = cat.position.z>=72.
	if not near:
		return
	var free := not JournalManager.is_scene_input_blocked()
	if gap>0. and free:
		if _distance() < -1.06:
			_cross()
			if not active:
				return
		elif gap<=delta and _distance()>1.05:
			gap = 0.
			ranks[cleared].get_node("Block/Shape").set_deferred("disabled",false)
		else:
			# Don't close a collider onto the cat.
			gap = maxf(.01,gap-delta)
	time += delta
	recoil = move_toward(recoil,0.,delta*2.55)
	stare = maxf(0.,stare-delta)
	if not waiting:
		next_strike -= delta
	var attacking := cleared + (1 if gap>0. else 0)
	if next_strike<=0. and attacking<ranks.size():
		recoil = 1.
		next_strike = PERIODS[cleared]
		sound.cue("strike",man.global_position,-4.)
		if free and gap<=0. and _distance()<3.3:
			cat.apply_fear_damage(18.)
			sound.cue("strike",cat.global_position,-5.,.82)
			hurt = 1.
	_drain_owner(move_toward(drain,DRAIN[cleared],delta*.3))
	man.rotation.z = .105 + drain*.2 + .065*sin(time*3.) + recoil*.2
	man.rotation.x = .18 + recoil*.12
	warmth.light_energy *= 1.-recoil*.78
	tendrils.clear_surfaces()
	for i in range(cleared,ranks.size()):
		var rank: Node3D = ranks[i]
		var parting := i==cleared and gap>0.
		var bodies := rank.get_node("Figures").get_children()
		# 1 as the rank is thrown back, 0 as it is about to close.
		var hold := gap/float(WINDOWS[cleared]) if parting else 0.
		rank.get_node("Warning").light_energy = lerpf(2.6,.35,hold) if parting else 2.1+recoil*3.
		for j in bodies.size():
			var body: Node3D = bodies[j]
			var lean := sin(time*1.73+i+j)*.29
			var z := (j-2)*2.57
			var destination: float = [-5.9,-4.7,3.6,4.8,5.9][j] if parting else z
			body.position.z = move_toward(body.position.z,destination,delta*14.)
			body.position.x = lean+recoil*.32
			body.scale.y = move_toward(body.scale.y,1.12-.24*hold if parting else 1.+lean*.19,delta*3.3)
			# Forced aside, they bend away, then reach back for the cat.
			var facing: float = body.get_meta("facing")
			if parting or stare>0.:
				var to_cat: Vector3 = cat.global_position-body.global_position
				facing = atan2(to_cat.x,to_cat.z)
			body.rotation.y = lerp_angle(body.rotation.y,facing,1.-exp(-delta*9.))
			body.rotation.x = lerpf(body.rotation.x,lerpf(.5,-.34,hold) if parting else .18+recoil*.31,1.-exp(-delta*14.))
			body.get_node("PipeArm").rotation.x = lerpf(-1.05,-.3,hold) if parting else -.56+.19*lean-recoil*.22
			if not parting and j in [1,2,3]:
				var hand: Vector3 = body.get_node("PipeArm").to_global(Vector3(.88,-.84,1.07))
				_grasp(hand,man.to_global(Vector3(-.28,.73,.23)),float(i*4+j),i==ranks.size()-1)
		if not parting:
			# A visible curtain links the figures across the full collision width.
			_grasp(rank.global_position+Vector3(0,.38,-6.5),rank.global_position+Vector3(0,.38,6.5),float(i),true)

func _grasp(start: Vector3, finish: Vector3, phase: float, reaches: bool) -> void:
	var thickness := .077 + recoil*.049
	var reach := 1. if reaches else .2+recoil*.15
	tendrils.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in 25:
		var u := k/24.
		var p := start.lerp(finish,u*reach)
		var flutter := sin(PI*u)
		p.y += flutter*(.25+.24*sin(u*12.-time*4.+phase))
		p.z += flutter*.24*cos(u*8.-time*3.+phase)
		var color := Color("020313").lerp(Color("3c0d19"),recoil*.66)
		if vision.is_cat_vision_enabled:
			color = color.lerp(Color("ff8961"),.25+.35*pow(maxf(0.,cos(12.*u-7.*time)),6.))
		var offset := Vector3(.32,1.,.45)*thickness*(1.-.68*u)
		tendrils.surface_set_color(color)
		tendrils.surface_add_vertex(p-offset)
		tendrils.surface_add_vertex(p+offset)
	tendrils.surface_end()
