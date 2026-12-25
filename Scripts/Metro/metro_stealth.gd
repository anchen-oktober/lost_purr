extends Node

const REACH := 5.55
const HALF_ANGLE := .54
const SEGMENTS := 19
@onready var cat := $"../PlayerCat"
@onready var vision := $"../CatVisionManager"
@onready var sound := $"../Sound"
var watchers: Array[Node3D] = []
var shelters: Array[Node3D] = []
var refuges: Array[Node3D] = []
var time := 0.
var footfall := .0
var seen := false
var hidden := false
var cooldown := 0.
var cone_timer := 0.
var landing := -1
var breath_wait := 0.

func _ready() -> void:
	for node in get_tree().get_nodes_in_group("metro_watcher"):
		if not get_parent().is_ancestor_of(node):
			continue
		watchers.append(node)
		node.set_meta("home",node.position)
		node.set_meta("heading",node.rotation.y)
		node.set_meta("listening",0.)
		var cone := MeshInstance3D.new()
		cone.name = "Sight"
		cone.mesh = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(1.,.31,.21,.21)
		cone.material_override = mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.hide()
		node.add_child(cone)
	for node in get_tree().get_nodes_in_group("metro_shelter"):
		if get_parent().is_ancestor_of(node):
			shelters.append(node)
	for node in get_tree().get_nodes_in_group("metro_refuge"):
		if get_parent().is_ancestor_of(node):
			refuges.append(node)

func in_cover() -> bool:
	for bench in shelters:
		var p := bench.to_local(cat.global_position)
		if absf(p.x)<2.38 and absf(p.z)<.77 and p.y<.89:
			return true
	var pos: Vector3 = cat.global_position
	return pos.x>=17.8 and pos.x<=26.2 and pos.z>2. and pos.z<3.6

func hear(at: Vector3, reach: float, duration := 1.65, pipe := false) -> void:
	for watcher in watchers:
		var d := at - watcher.global_position
		if pipe:
			if watcher.get_parent().name != "Platform":
				continue
			d = Vector3.FORWARD
		elif d.length() > reach or absf(d.y) > 1.65 or watcher.get_meta("distracted",false):
			continue
		if not pipe and watcher.get_meta("listening")<=0.:
			_breathe(watcher,-13.)
		watcher.set_meta("listening",duration)
		watcher.set_meta("distracted",pipe)
		watcher.set_meta("angle",atan2(d.x,d.z))

func _breathe(watcher: Node3D, gain: float) -> void:
	if breath_wait>0.:
		return
	breath_wait = 2.6
	sound.cue("gasp",watcher.global_position+Vector3.UP*2.,gain,.86+.2*sin(time*7.))

func _physics_process(delta: float) -> void:
	if JournalManager.is_scene_input_blocked() or GameManager.is_loading_level:
		return
	time += delta
	cone_timer -= delta
	cooldown -= delta
	breath_wait -= delta
	hidden = in_cover()
	var pos: Vector3 = cat.global_position
	_update_landing(pos)
	for site in refuges:
		if site.global_position.distance_to(pos)<1.62:
			hidden = true
			if cat.last_recovery_transform.origin.distance_to(site.global_position)>1.:
				cat.set_recovery_point(Transform3D(Basis.IDENTITY,site.global_position+Vector3.UP*.46),true)
				SaveManager.request_save()
			if cat.fear > 0 and cooldown <= 0.:
				cat.restore_fear(minf(8.,cat.fear))
				cooldown = .4
	if cat.is_on_floor():
		footfall -= cat.get_position_delta().length()
		if footfall<=0 and cat.get_position_delta().length()>.005:
			footfall = 1.03 if cat.is_running else 1.42
			sound.cue("step",pos,-16. if cat.is_running else -30.)
			if not hidden:
				hear(pos,8. if cat.is_running else 1.85,.98)
	var was_seen := seen
	seen = false
	for i in watchers.size():
		var watcher := watchers[i]
		_patrol(watcher,i,delta)
		var d := pos - watcher.global_position
		var close := d.length()<18. and absf(d.y)<1.65
		var cone := watcher.get_node("Sight") as MeshInstance3D
		cone.visible = close and vision.is_cat_vision_enabled
		if cone.visible and cone_timer <= 0:
			_draw_cone(watcher,cone.mesh)
		if not close or hidden:
			continue
		d.y = 0
		if d.length()<=REACH and d.normalized().dot(watcher.global_basis.z)>cos(HALF_ANGLE):
			if _range_to_wall(watcher,d.normalized())+.02 >= d.length():
				if not was_seen and not seen:
					_breathe(watcher,-5.)
				seen = true
	if seen and cooldown<=0.:
		cat.apply_fear_damage(10.)
		cooldown = .68
	if cone_timer <= 0:
		cone_timer = .085

func _update_landing(pos: Vector3) -> void:
	# The fear path searches locally. Never send the cat back around an entire
	# switchback, or through the shutter when approaching it from the city.
	var section := -1
	if pos.z>=1. and pos.z<=13.:
		section = 0
	elif pos.z>=19.7 and pos.z<=27.:
		section = 1
	elif pos.z>=34. and pos.z<=46.:
		section = 2
	elif pos.z>=54. and pos.z<=64.:
		section = 3
	elif pos.z>=73.:
		section = 4
	if section<0 or section==landing:
		return
	var previous := landing
	landing = section
	var saved_z: float = cat.last_recovery_transform.origin.z
	var floors := [Vector2(0,13),Vector2(19,27),Vector2(33,46),Vector2(54,64),Vector2(73,86)]
	if previous==-1 and saved_z>=floors[section].x and saved_z<=floors[section].y:
		return
	var point: Vector3
	match section:
		0: point = Vector3(3,1.96,7) if pos.x<30 else Vector3(55,1.96,10)
		1: point = Vector3(58,.46,22.9) if pos.x>32 else Vector3(8,.46,23.)
		2: point = Vector3(5.35,-1.04,39.72)
		3: point = Vector3(57.5,-4.04,59) if pos.x>32 else Vector3(10,-4.04,59)
		4: point = Vector3(10,-7.54,80)
	cat.set_recovery_point(Transform3D(Basis.IDENTITY,point))

func _patrol(watcher: Node3D, i: int, delta: float) -> void:
	var left: float = watcher.get_meta("listening")
	var angle: float = watcher.get_meta("heading")
	var phase := time*.84 + i*2.15
	if left > 0.:
		watcher.set_meta("listening",left-delta)
		angle = watcher.get_meta("angle")
	else:
		watcher.set_meta("distracted",false)
		angle += sin(phase)*1.24
		var home: Vector3 = watcher.get_meta("home")
		watcher.position.x = move_toward(watcher.position.x,home.x+sin(phase*.69)*1.27,delta*.85)
	watcher.rotation.y = lerp_angle(watcher.rotation.y,angle,1.-exp(-delta*6.))
	watcher.get_node("Quiet").scale.y = 1.+.03*sin(phase*2.)

func _range_to_wall(watcher: Node3D, dir: Vector3) -> float:
	var start := watcher.global_position + Vector3.UP*.68
	var ray := PhysicsRayQueryParameters3D.create(start,start+dir*REACH,1,[cat.get_rid()])
	var hit := watcher.get_world_3d().direct_space_state.intersect_ray(ray)
	return start.distance_to(hit.position) if not hit.is_empty() else REACH

func _draw_cone(watcher: Node3D, mesh: ImmediateMesh) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var center := Vector3.UP*.052
	for i in SEGMENTS+1:
		var dir := Vector3.BACK.rotated(Vector3.UP,lerpf(-HALF_ANGLE,HALF_ANGLE,float(i)/SEGMENTS))
		mesh.surface_add_vertex(center)
		mesh.surface_add_vertex(center + dir*_range_to_wall(watcher,watcher.global_basis*dir))
	mesh.surface_end()
