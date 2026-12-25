extends SceneTree

## Run with godot --headless --script res://Scripts/Tools/build_metro.gd
## The game loads the baked Station.tscn. It never needs the drawing or this tool.
const Shapes = preload("res://Scripts/Tools/metro_shapes.gd")
const DIR := "res://Scenes/Environment/Metro/"
const INK := "10202c"
const IRON := "294353"
const PETROL := "27616c"
const JADE := "49838a"
const SILVER := "94b3b6"
const GOLD := "d29c59"
const LAMP := "ffda91"
const OAK := "a6663f"
const BLUE := "82d4ed"
const HALL := 1.5
const PLATFORM := -1.5
var root_node := Node3D.new()
var paint := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var silhouette := ShaderMaterial.new()
var spectre := ShaderMaterial.new()
var m := Shapes.new()
var models := {}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"Models"))
	root_node.name = "Station"
	paint.shader = load("res://Shaders/metro_finish.gdshader")
	paint.resource_local_to_scene = true
	glass.shader = load("res://Shaders/metro_glass.gdshader")
	silhouette.shader = load("res://Shaders/metro_shadow.gdshader")
	spectre.shader = silhouette.shader
	spectre.set_shader_parameter("wandering",true)
	_furniture()
	_people()
	_hall()
	_passage()
	_platform()
	_service_level()
	_terminus()
	var station := PackedScene.new()
	var error := station.pack(root_node)
	if error == OK:
		error = ResourceSaver.save(station,DIR+"Station.tscn")
	print("Station: ",models.size()," modular meshes. ",error_string(error))
	root_node.free()
	quit(error)

func put(parent: Node, node: Node3D, title: String, at := Vector3.ZERO, yaw := 0.) -> Node3D:
	node.name = title
	parent.add_child(node,true)
	node.owner = root_node
	node.position = at
	node.rotation.y = yaw
	return node

func group(parent: Node, title: String, at := Vector3.ZERO, yaw := 0.) -> Node3D:
	return put(parent,Node3D.new(),title,at,yaw)

func save_model(title: String) -> void:
	var mesh := m.finish()
	var path := DIR+"Models/"+title+".res"
	var error := ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error(error_string(error))
		quit(error)
	mesh.take_over_path(path)
	models[title] = mesh

func model(parent: Node, key: String, at := Vector3.ZERO, yaw := 0., title := "") -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = models[key]
	mesh.material_override = paint
	if key in ["Passenger","Hand","PipeArm"]:
		mesh.material_override = silhouette
	elif key in ["Quiet","Striker"]:
		mesh.material_override = spectre
	put(parent,mesh,title if title else key,at,yaw)
	return mesh

func pane(parent: Node, at: Vector3, size: Vector2) -> void:
	var window := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = size
	window.mesh = sheet
	window.material_override = glass
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(parent,window,"Glass",at)

func solid(parent: Node, pos: Vector3, size: Vector3, title := "Barrier", floor_layer := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 5 if floor_layer else 1
	body.collision_mask = 0
	put(parent,body,title,pos)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	put(body,collider,"Shape")
	return body

func light(parent: Node, at: Vector3, color: String, energy: float, radius: float, title := "Glow") -> OmniLight3D:
	var bulb := OmniLight3D.new()
	bulb.light_color = Color(color)
	bulb.light_energy = energy
	bulb.omni_range = radius
	bulb.omni_attenuation = 1.45
	bulb.light_specular = .45
	put(parent,bulb,title,at)
	return bulb

func sign_text(parent: Node, at: Vector3, text: String, height := .44, tint := "ffedc7", yaw := 0.) -> Label3D:
	var label := Label3D.new()
	label.font_size = 76
	label.pixel_size = height/76.
	label.text = text
	label.modulate = Color(tint)
	label.outline_size = 0
	label.double_sided = false
	put(parent,label,"Lettering",at,yaw)
	return label

func lamp(parent: Node, x: float, z: float, warm := true) -> void:
	var base := group(parent,"Sconce",Vector3(x,2.88,z))
	model(base,"Fixture")
	light(base,Vector3(0,-.42,.25),LAMP if warm else BLUE,3.1,7.5,"Flicker")

func shelter(parent: Node, x: float, z: float) -> void:
	model(parent,"Bench",Vector3(x,0,z)).add_to_group("metro_shelter",true)

func refuge(parent: Node, x: float, z: float) -> void:
	var base := group(parent,"Refuge",Vector3(x,0,z))
	base.add_to_group("metro_refuge",true)
	model(base,"Sanctuary")
	light(base,Vector3.UP*1.3,"ffb264",1.5,3.6)

func _furniture() -> void:
	for s in [-1,1]:
		for z in [-.58,.58]:
			m.rod(Vector3(s*1.99,0,z),Vector3(s*1.99,1.06,z*.86),.073,IRON)
			m.box(s*1.99,.07,z,.23,.14,.25,GOLD)
		m.box(s*1.99,1,0,.15,.16,1.42,IRON)
		m.box(s*1.99,1.43,-.59,.11,1.15,.09,IRON)
	for i in 5:
		m.box(0,1.08,(i-2)*.28,4.75,.13,.25,OAK if i%2 else "c2834e",m.WOOD,.027)
	for i in 3:
		m.box(0,1.4+i*.22,-.58,4.75,.185,.13,OAK,m.WOOD,.025)
	for x in [-2.06,2.06]:
		m.box(x,1.38,0,.12,.1,1.31,GOLD,m.STEEL,.027)
		m.box(x,1.23,.56,.1,.31,.09,IRON)
	save_model("Bench")
	m.box(0,0,0,2.15,.2,.47,IRON,m.STEEL,.05)
	m.box(0,-.04,.13,1.87,.16,.3,LAMP,0,.04,3.)
	for s in [-1,1]:
		m.box(s*.91,0,0,.06,.28,.52,GOLD)
	save_model("Fixture")
	# A forgotten blanket under a warm lamp. No symbol marks the refuge.
	m.box(0,.02,0,1.5,.04,1.08,"7a4a32",m.FABRIC,.018,.1,.14)
	m.box(.16,.05,-.1,1.12,.035,.74,"9a6240",m.FABRIC,.016,.14,-.09)
	save_model("Sanctuary")
	m.box(0,.56,0,3.1,1.12,.58,IRON,m.STEEL,.09)
	m.box(0,.16,0,3.18,.29,.64,INK)
	m.box(0,.74,0,3.12,.1,.595,GOLD)
	m.box(0,1.17,0,3.18,.21,.69,SILVER,m.STEEL,.075)
	m.box(-1.04,1.29,0,.53,.05,.44,INK)
	m.box(-1.04,1.325,0,.29,.024,.13,"fe6441",0,0,1.25)
	for i in 6:
		m.box(.23+i*.134,1.28,0,.058,.024,.33,IRON)
	m.rod(Vector3(-1.54,1.,0),Vector3(-1.9,1.,0),.1,GOLD)
	save_model("Turnstile")
	m.box(0,1.48,0,1.38,2.96,1.38,IRON,m.TILE,.11)
	for s in [-1,1]:
		m.box(s*.687,1.5,0,.04,2.7,.87,JADE,m.TILE)
		m.box(0,1.5,s*.687,.87,2.7,.04,JADE,m.TILE)
	for y in [.15,2.94]:
		m.box(0,y,0,1.68,.28,1.68,INK,m.STEEL,.06)
		m.box(0,y+.145,0,1.64,.05,1.64,GOLD)
	m.rod(Vector3(0,3.05,0),Vector3(0,3.34,0),.78,PETROL)
	m.rod(Vector3(0,3.34,0),Vector3(0,3.39,0),.68,LAMP,1.,1.1)
	save_model("Column")
	m.box(0,.65,0,5.7,1.3,2.4,PETROL,m.TILE)
	m.box(0,2.19,-1.12,5.7,2.28,.18,INK)
	m.box(0,1.29,1.14,5.75,.16,.45,GOLD,m.STEEL,.032)
	m.box(0,3.4,0,5.73,.64,2.5,IRON,m.STEEL,.04)
	m.box(0,3.1,1.255,5.6,.045,.04,LAMP,0,0,1.5)
	for x in [-2.77,2.77]:
		m.box(x,2.2,1.12,.13,2.3,.12,SILVER,m.STEEL)
		m.box(x,2.2,0,.16,2.3,2.25,IRON)
	save_model("Booth")
	for s in [-1,1]:
		m.box(s*1.99,.54,.28,.37,1.05,1.03,OAK,m.FABRIC,.14)
		m.box(s*.91,.52,.35,1.8,.37,1.03,"cd834d",m.FABRIC,.12)
		m.box(s*.91,1.04,-.21,1.82,1.15,.35,"ac5f42",m.FABRIC,.12)
	save_model("Sofa")
	m.oval(Vector3(.06,.016,0),Vector3(.24,.014,.125),"bea580",.31)
	m.box(-.225,.016,0,.13,.022,.214,"bea580",0,0,.31)
	save_model("Boot")

func _people() -> void:
	var dark := "09101d"
	var cloth := "142332"
	# The remembered gesture is repeated on the bench below.
	m.oval(Vector3(0,1.29,0),Vector3(.45,.65,.283),cloth,.06,-.12)
	m.oval(Vector3(.05,1.66,.02),Vector3(.56,.285,.27),cloth)
	m.rod(Vector3(.06,1.64,0),Vector3(.14,2.09,.07),.15,dark)
	m.oval(Vector3(.12,2.11,.085),Vector3(.245,.348,.264),dark,0,-.16)
	m.oval(Vector3(.09,2.24,.03),Vector3(.272,.27,.293),dark)
	m.oval(Vector3(.21,2.27,.12),Vector3(.235,.139,.23),dark,0,-.48)
	m.oval(Vector3(-.09,2.23,.1),Vector3(.15,.215,.19),dark,0,-.43)
	m.oval(Vector3(.18,2.14,.281),Vector3(.087,.115,.098),dark)
	m.oval(Vector3(0,1.83,0),Vector3(.384,.124,.32),cloth)
	for s in [-1,1]:
		var knee := Vector3(.22*s,.83,.71)
		m.rod(Vector3(.2*s,.85,0),knee,.194,INK,.82)
		m.rod(knee,Vector3(.23*s,.1,.77),.15,dark,.66)
		m.oval(Vector3(.26*s,.115,.9),Vector3(.135,.11,.264),dark)
	m.rod(Vector3(-.38,1.66,0),Vector3(-.5,1.13,.28),.15,cloth,.81)
	m.rod(Vector3(-.5,1.13,.28),Vector3(-.26,1.06,.63),.14,cloth,.67)
	m.oval(Vector3(-.5,1.13,.28),Vector3.ONE*.14,cloth)
	m.oval(Vector3(-.238,1.04,.73),Vector3(.139,.107,.148),dark)
	m.rod(Vector3(.38,1.65,0),Vector3(.55,1.15,.22),.15,cloth,.78)
	m.oval(Vector3(.55,1.15,.22),Vector3.ONE*.125,cloth)
	save_model("Passenger")
	m.rod(Vector3.ZERO,Vector3(.43,-.18,.28),.127,cloth,.67)
	m.oval(Vector3(.54,-.22,.29),Vector3(.194,.083,.12),dark,.12,-.28)
	save_model("Hand")
	# Long, empty coats with a thin blue edge, seen only through Cat Vision.
	for kind in ["Quiet","Striker"]:
		m.rod(Vector3(0,.03,0),Vector3(0,2.35,0),.54,dark,.58)
		m.oval(Vector3(0,2.26,0),Vector3(.477,.4,.31),cloth)
		m.oval(Vector3(.035,2.82,.13),Vector3(.264,.441,.28),dark,.12,-.13)
		for s in [-1,1]:
			if s<0 or kind=="Quiet":
				m.rod(Vector3(s*.388,2.4,0),Vector3(s*.55,.59,.26),.12,cloth,.4)
			m.rod(Vector3(s*.35,2.49,0),Vector3(s*.408,.24,.3),.014,BLUE,.17,.62)
		m.rod(Vector3(-.125,2.31,.29),Vector3(.08,2.58,.205),.02,BLUE,.5,1.)
		save_model(kind)
	m.rod(Vector3.ZERO,Vector3(.49,-.8,.32),.128,cloth,.68)
	m.rod(Vector3(.49,-.8,.32),Vector3(.84,-.83,.98),.088,dark,.53)
	m.oval(Vector3(.88,-.84,1.07),Vector3(.112,.098,.155),SILVER,.94)
	save_model("PipeArm")

func person(parent: Node, title: String, at: Vector3, yaw := 0.) -> Node3D:
	var body := group(parent,title,at,yaw)
	model(body,"Passenger")
	model(body,"Hand",Vector3(.55,1.15,.22))
	return body

func watcher(parent: Node, x: float, z: float, yaw: float) -> void:
	var base := group(parent,"Watcher",Vector3(x,0,z),yaw)
	base.add_to_group("metro_watcher",true)
	model(base,"Quiet").add_to_group("silent",true)

func stairs(parent: Node, title: String, x: float, z: float, width: float, depth: float, drop: float) -> void:
	var base := group(parent,title,Vector3(x,0,z))
	var steps := roundi(depth/.375)
	var length := Vector2(depth,drop).length()
	var slope := atan2(drop,depth)
	var ramp := solid(base,Vector3(0,-drop*.5-.16,depth*.5),Vector3(width,.32,length),"Ramp",true)
	ramp.rotation.x = slope
	for i in steps:
		var y := -drop*(i+.5)/steps
		var dz := depth*(i+.5)/steps
		m.box(0,y-.17,dz,width,.34,depth/steps,"516973",m.STONE)
		m.box(0,y+.002,dz+.154,width,.018,.052,SILVER,0,0,.21)
	for s in [-1,1]:
		var side: float = s * width*.5
		solid(base,Vector3(side,-.5,depth*.5),Vector3(.24,6,depth+.26))
		m.rod(Vector3(side,1.13,0),Vector3(side,1.13-drop,depth),.067,GOLD)
		for i in 5:
			var foot := Vector3(side,-drop*i/4.,depth*i/4.)
			m.rod(foot,foot+Vector3.UP*1.14,.066,SILVER)
	save_model(title)
	model(base,title)
	light(base,Vector3(0,1.65,depth*.5),BLUE,1.5,6.)

func floor_slab(parent: Node, x0: float, z0: float, x1: float, z1: float, tint: String) -> void:
	var center := Vector3((x1+x0)*.5,-.23,(z1+z0)*.5)
	solid(parent,center,Vector3(x1-x0,.46,z1-z0),"Floor",true)
	m.box(center.x,center.y,center.z,x1-x0,.46,z1-z0,tint,m.STONE)
	for z in [z0+.56,z1-.56]:
		m.box(center.x,.005,z,x1-x0,.01,.17,IRON)
		m.box(center.x,.01,z+.14,x1-x0,.01,.035,GOLD)

func wall(parent: Node, x: float, z: float, w: float, d: float, height := 3.65) -> void:
	solid(parent,Vector3(x,1.,z),Vector3(w,5.,d))
	m.box(x,height*.5-.6,z,w,height+1.16,d,IRON,m.TILE)
	m.box(x,height-.1,z,w+.04,.22,d+.04,INK)
	m.box(x,height-.235,z,w+.047,.039,d+.047,GOLD)
	m.box(x,.44,z,w+.081,.88,d+.081,PETROL,m.TILE)
	m.box(x,.91,z,w+.09,.073,d+.09,SILVER,m.STEEL)

func board(parent: Node, at: Vector3, width: float, text: String) -> void:
	m.box(at.x,at.y,at.z,width,.85,.12,INK,0,.045)
	m.box(at.x,at.y+.405,at.z,width,.056,.14,GOLD)
	sign_text(parent,at+Vector3.BACK*.072,text,.435)

func _hall() -> void:
	var hall := group(root_node,"Hall",Vector3.UP*HALL)
	var entry := group(root_node,"CityStairs",Vector3.UP*(HALL+1.2))
	stairs(entry,"EntrySteps",6,-4,6,4,1.2)
	solid(entry,Vector3(6,0,-4.2),Vector3(6,4,.4))
	m.box(6,.75,-5.36,38,5.1,2.5,IRON,m.TILE)
	m.box(6,1.48,-4.11,6,3.63,.15,INK)
	for i in 26:
		m.box(3.125+i*.23,1.48,-4.01,.049,3.13,.071,"4f7179",m.STEEL)
	for x in [2.55,9.45]:
		m.box(x,-.27,-2.17,.86,5.46,4.31,PETROL,m.TILE)
		m.box(x,2.46,-2.17,.94,.076,4.31,GOLD)
	for x in [-2,14]:
		m.box(x,.05,-2.16,8.23,3.7,4.31,IRON,m.TILE)
		m.box(x,1.91,-2.16,8.23,.11,4.31,INK)
	for y in [.3,2.18]:
		m.box(6,y,-3.945,6.3,.074,.1,GOLD)
	board(entry,Vector3(6,2.65,-4.03),7.6,"С Т А Р А Я     /     04")
	save_model("Vestibule")
	model(entry,"Vestibule")
	for x in [3.45,8.55]:
		light(entry,Vector3(x,1.64,-3.42),LAMP,2.04,4.)
	floor_slab(hall,0,0,64,13,"647d83")
	wall(hall,1.5,-.4,3,.8)
	wall(hall,36.5,-.4,55,.8)
	wall(hall,-.38,6.5,.76,13)
	wall(hall,64.38,6.5,.76,13)
	wall(hall,27,14.3,54,2.6,1.18)
	wall(hall,63,14.3,2,2.6,1.18)
	wall(hall,22,1,8,2)
	wall(hall,22,12,8,2,1.23)
	board(hall,Vector3(22,2.48,2.1),6.3,"ВХОД   →")
	board(hall,Vector3(42,2.63,.14),8.4,"КАССЫ    /    04   →")
	for x in [31,36]:
		solid(hall,Vector3(x,1.42,1.04),Vector3(2.6,2.84,1.8))
		m.box(x,1.42,1.04,2.6,2.84,1.8,PETROL,m.STEEL,.13)
		m.box(x,1.81,1.949,1.94,.97,.06,INK)
		m.box(x-.24,1.81,1.986,1.23,.68,.03,JADE,0,0,.23)
		m.box(x,.66,1.97,1.64,.15,.08,GOLD)
		for i in 7:
			m.box(x-.78+i*.25,2.56,1.95,.105,.34,.05,INK)
	save_model("TicketHall")
	model(hall,"TicketHall")
	for z in [4.25,6.12,8.35,10.28]:
		var turnstile := solid(hall,Vector3(22,.72,z),Vector3(3.17,1.44,.66),"Gate")
		model(turnstile,"Turnstile",Vector3.DOWN*.72)
	for x in [8,28,44,57]:
		lamp(hall,x,1.13,x!=28)
	for x in [14,33,51]:
		lamp(hall,x,12.23)
	for i in 3:
		var booth := solid(hall,Vector3(47.2+i*5.8,1.79,1.4),Vector3(5.7,3.58,2.52),"Cashier")
		model(booth,"Booth",Vector3.DOWN*1.79)
		pane(booth,Vector3(0,.42,1.18),Vector2(5.43,1.76))
		sign_text(booth,Vector3(0,1.61,1.27),"КАССА    0%d"%(i+1),.34)
	var memory := group(hall,"Reflection",Vector3(53,1.31,1.29))
	memory.scale = Vector3.ONE*.676
	model(memory,"Sofa")
	person(memory,"Owner",Vector3(0,0,.07))
	light(memory,Vector3(-1,1.34,1.62),"ffb562",2.64,4.74)
	light(memory,Vector3(.35,1.94,-1.04),"ffb366",2.34,3.64)
	memory.visible = false
	var prints := group(hall,"Footsteps")
	for i in 19:
		model(prints,"Boot",Vector3(6.7+i*.684,0,7.3+.26*(-1 if i%2 else 1)),.12*(-1 if i%2 else 1))
	refuge(hall,3,7)
	refuge(hall,55,10)
	shelter(hall,13,2.16)
	shelter(hall,37,10.98)
	watcher(hall,14.5,9.2,2.54)
	watcher(hall,29,5,.87)
	watcher(hall,41.3,9.66,-2.37)
	stairs(hall,"DownToPassage",58,13,8,HALL*4,HALL)

func _passage() -> void:
	var tunnel := group(root_node,"Passage")
	floor_slab(tunnel,3,19,62,27,"4e646f")
	wall(tunnel,28.5,17.45,51,3.1)
	wall(tunnel,2.57,23,.86,8)
	wall(tunnel,62.43,23,.86,8)
	wall(tunnel,4,28.42,2,2.84,1.04)
	wall(tunnel,37,28.42,50,2.84,1.04)
	board(tunnel,Vector3(10,2.38,19.12),9.4,"←    К ПОЕЗДАМ")
	board(tunnel,Vector3(40,2.91,19.1),6.25,"ПЕРЕХОД")
	for z in [19.47,26.6]:
		var start := 12. if z>22 else 5.
		var end := 60. if z>22 else 53.
		solid(tunnel,Vector3((start+end)*.5,.93,z),Vector3(end-start,1.86,.6))
		for y in [.73,1.44]:
			m.rod(Vector3(start,y,z),Vector3(end,y,z),.22,"788e96")
			m.rod(Vector3(start,y+.15,z+.14),Vector3(end,y+.15,z+.14),.022,SILVER,1.,.27)
			for i in range(int(start),int(end),2):
				m.rod(Vector3(i,y,z),Vector3(i+.13,y,z),.28,IRON)
	for x in [16,27,40,48]:
		m.rod(Vector3(x,1.42,19.5),Vector3(x,1.42,20.1),.14,GOLD)
		for i in 12:
			var a := TAU*i/12.
			var b := TAU*(i+1)/12.
			m.rod(Vector3(x+.52*cos(a),1.42+.52*sin(a),20.1),Vector3(x+.52*cos(b),1.42+.52*sin(b),20.1),.064,"cf6e44")
		for i in 3:
			m.box(x,1.42,20.1,.98,.054,.06,"cf6e44",0,0,0,PI*i/3.)
	save_model("Conduit")
	model(tunnel,"Conduit")
	for i in 27:
		m.box(0,1.57,(i-13)*.28,.17,3.14,.053,IRON)
	for y in [.23,1.6,2.92]:
		m.box(0,y,0,.22,.15,7.9,GOLD)
	save_model("Grille")
	var grate := solid(tunnel,Vector3(32,1.6,23),Vector3(.32,3.2,8.1),"Shutter")
	model(grate,"Grille",Vector3.DOWN*1.6)
	shelter(tunnel,21,25)
	refuge(tunnel,38,24.6)
	for x in [7,23,39,52]:
		lamp(tunnel,x,19.87,x!=23)
	for x in [15,30,58]:
		lamp(tunnel,x,26.46,false)
	for x in [16,27,40,48]:
		var body := group(tunnel,"Mimic",Vector3(x+1.23,0,21.05),PI)
		body.add_to_group("silent",true)
		body.add_to_group("metro_mimic",true)
		model(body,"Striker")
		model(body,"PipeArm",Vector3(.34,2.31,0))
	watcher(tunnel,47,21.86,.49)
	watcher(tunnel,28.5,24.85,-2.25)
	watcher(tunnel,15.6,21.5,1.04)
	stairs(tunnel,"DownToPlatform",8.5,27,7,6,-PLATFORM)

func _platform() -> void:
	var base := group(root_node,"Platform",Vector3.UP*PLATFORM)
	floor_slab(base,2,33,63,46,"6c8891")
	wall(base,3.5,31.66,3,2.68)
	wall(base,37.5,31.66,51,2.68)
	wall(base,1.5,39.5,1,13)
	wall(base,63.5,39.5,1,13)
	for x in [18,38,58]:
		board(base,Vector3(x,2.53,33.08),8.9,"НИЖНИЙ ЯРУС   →")
	m.box(32.5,.015,44.96,61,.03,.53,"daa455",m.STEEL)
	m.box(32.5,.009,45.86,61,.022,.14,"ffebae",0,0,.31)
	for i in 203:
		m.box(2.2+i*.3,.032,44.96,.09,.029,.35,"ffe2a6",0,0,.12)
	save_model("Island")
	model(base,"Island")
	for x in [16,26,36,46,56]:
		shelter(base,x,35.53)
		lamp(base,x-3.3,33.72)
		var pillar := solid(base,Vector3(x,1.69,39.48),Vector3(1.56,3.38,1.56),"Pillar")
		model(pillar,"Column",Vector3.DOWN*1.69)
		light(pillar,Vector3(0,.88,.94),BLUE,1.76,6.15)
		sign_text(pillar,Vector3(0,.34,.73),"04",.42)
	refuge(base,5.35,39.72)
	for i in 4:
		watcher(base,20.5+10*i,39.81,.39 if i%2==0 else -.39)


	# The disused upper platform ends at a gated service stair.
	wall(base,27.75,46.85,51.5,1.7,1.02)
	wall(base,62.25,46.85,1.5,1.7,1.02)
	for x in range(4,52,4):
		m.box(x,.57,46.01,3.3,.67,.17,INK)
		for j in 12:
			m.box(x-1.48+j*.27,.57,45.89,.065,.62,.07,SILVER,m.STEEL)
	for x in [53.68,61.32]:
		m.box(x,1.27,46,.26,2.54,.35,IRON,m.STEEL)
		m.box(x,2.55,46,.29,.22,.38,LAMP,0,.04,2.)
		light(base,Vector3(x,2,45.6),LAMP,1.91,5.)
	save_model("UpperEdge")
	model(base,"UpperEdge")
	stairs(base,"ToService",57.5,46,8,8,3.)

func _service_level() -> void:
	var duct := group(root_node,"Service",Vector3(0,-4.5,0))
	floor_slab(duct,3,54,62,64,"37454f")
	wall(duct,28.25,52,50.5,4,4.3)
	wall(duct,61.75,52,.5,4)
	wall(duct,2.5,59,1,10)
	wall(duct,62.5,59,1,10)
	wall(duct,4,65.2,2,2.4,1.05)
	wall(duct,37.5,65.2,49,2.4,1.05)
	board(duct,Vector3(9,3.03,54.08),8.6,"↓    СТАНЦИЯ    05")
	board(duct,Vector3(46,3.03,54.08),9.5,"←    СЛУЖЕБНЫЙ ХОД")
	# Two broken ducts force a turn through the machinery. Open on opposite sides.
	for x in [42.,25.]:
		var z := 56.43 if x>30 else 61.57
		solid(duct,Vector3(x,1.43,z),Vector3(3.2,2.86,5.))
		m.box(x,1.4,z,3.2,2.8,5.,IRON,m.STEEL,.09)
		for side in [-1,1]:
			m.box(x+side*1.47,2.86,z,.12,.12,5.,GOLD)
		for i in 10:
			m.box(x,2.82,z-1.95+i*.43,2.32,.1,.24,INK)
		for i in 3:
			m.rod(Vector3(x-.88+i*.88,.06,z+2.58),Vector3(x-.88+i*.88,2.57,z+2.58),.19,JADE)
			m.box(x-.88+i*.88,2.12,z+2.58,.59,.104,.52,"ef6036",0,0,1.25)
		light(duct,Vector3(x,1.34,z+(3. if x>30 else -3.)),"ef633c",2.3,4.8)
	for z in [54.29,63.76]:
		var start := 14. if z>60 else 4.
		var end := 61. if z>60 else 53.
		for y in [.64,1.16,1.77]:
			m.rod(Vector3(start,y,z),Vector3(end,y,z),.216,"506774")
			for x in range(int(start),int(end),3):
				m.rod(Vector3(x,y,z),Vector3(x+.15,y,z),.264,"b57847")
		solid(duct,Vector3((start+end)*.5,1.,z),Vector3(end-start,2.,.59))
	for x in [7,16,22,31,37,48,51]:
		m.box(x,1.91,54.42,.39,3.82,.78,PETROL,m.STEEL)
		m.box(x,3.57,54.53,.48,.27,.83,SILVER)
	for x in [8,20,33,47]:
		lamp(duct,x,55.15,x!=33)
	for x in [16,38,56]:
		lamp(duct,x,63.28,false)
	for p in [Vector2(49,61),Vector2(32,57),Vector2(17,58)]:
		for side in [-1,1]:
			m.box(p.x,.024,p.y+side*.313,1.07,.04,.14,"e5b671",0,0,.24)
			m.box(p.x-.63,.028,p.y+side*.155,.126,.044,.5,"e5b671",0,0,.24)
	save_model("Machinery")
	model(duct,"Machinery")
	refuge(duct,57.5,59)
	refuge(duct,10,59)
	watcher(duct,46.8,60.6,-.96)
	watcher(duct,31.7,58.4,.58)
	watcher(duct,19.,59.7,2.07)
	shelter(duct,36.8,62.)
	shelter(duct,18.6,55.91)
	stairs(duct,"ToTerminus",9,64,8,9,3.5)

func _terminus() -> void:
	var base := group(root_node,"Terminus",Vector3(0,-8.,0))
	floor_slab(base,3,73,63,86,"4f666e")
	wall(base,4,71.35,2,3.3,4.75)
	wall(base,38,71.35,50,3.3,4.75)
	wall(base,2.5,79.5,1,13)
	wall(base,63.5,79.5,1,13)
	solid(base,Vector3(33,1.52,86.17),Vector3(60,3.1,.34),"TrackEdge")
	m.box(33,.015,85.18,60,.032,.5,GOLD,m.STEEL)
	for i in 150:
		m.box(3.2+i*.4,.04,85.18,.18,.043,.26,LAMP,0,0,.34)
	m.box(33,-1.5,90,110,.53,8,INK)
	for i in 101:
		m.box(i-16,-1.19,90,.33,.19,5.25,"382f2b",m.WOOD)
	for z in [88.6,91.4]:
		m.box(33,-1.015,z,110,.23,.19,SILVER,m.STEEL)
	for x in [16,26,36,46,61]:
		m.box(x,2.25,73.26,.57,4.6,.61,PETROL,m.TILE)
		for y in [.52,3.95]:
			m.box(x,y,73.27,.74,.16,.8,GOLD)
	for x in [18,31]:
		board(base,Vector3(x+1.7,2.57,73.15),8.43,"05   /   КОНЕЧНАЯ")
	m.box(56,3.38,73.19,9.56,1.59,.33,INK,0,.084)
	for y in [2.58,4.19]:
		m.box(56,y,73.19,9.64,.062,.38,GOLD)
	sign_text(base,Vector3(56,3.65,73.39),"00:42     •     ПУТЬ  2",.46,"b0cfdb")
	sign_text(base,Vector3(56,3.06,73.39),"ПОСЛЕДНИЙ ПОЕЗД УШЁЛ",.46,"ffad68")
	for x in [14,25,38,44,50,62]:
		lamp(base,x,73.65,false)
	for x in [16,25]:
		var pillar := solid(base,Vector3(x,1.69,78.2),Vector3(1.56,3.38,1.56),"Pillar")
		model(pillar,"Column",Vector3.DOWN*1.69)
		light(pillar,Vector3(0,.88,.94),BLUE,1.65,6.)
	for x in [34.,42.,50.]:
		m.box(x,.009,79.5,.21,.013,12.98,INK)
		for side in [-1,1]:
			m.box(x+side*.19,.015,79.5,.045,.02,12.98,GOLD,m.STEEL)
		for z in [73.76,85.64]:
			m.box(x,.72,z,.48,1.44,.5,INK,m.STEEL,.048)
			m.box(x,1.24,z,.49,.15,.51,"ef6548",0,0,2.)
			light(base,Vector3(x,1.41,z),"f2734b",1.42,3.35)
	save_model("Terminus")
	model(base,"Terminus")
	refuge(base,10,80)
	refuge(base,28,82)
	shelter(base,21,75)
	_departing_train(base)
	_owner(base)
	var ranks := group(base,"Ranks")
	for x in [34.,42.,50.]:
		var rank := group(ranks,"Rank",Vector3(x,0,79.5))
		solid(rank,Vector3(0,1.55,0),Vector3(.81,3.1,13.1),"Block")
		var figures := group(rank,"Figures")
		for i in 5:
			var z := (i-2)*2.57
			var body := group(figures,"Attacker",Vector3(0,0,z),atan2(56.-x,-2.5-z))
			model(body,"Striker")
			var arm := model(body,"PipeArm",Vector3(.3,2.35,.11))
			arm.rotation.y = -.73
		light(rank,Vector3(0,2.29,0),"e36051",2.4,6.3,"Warning")

func _departing_train(base: Node) -> void:
	# The tail lamps pass the bench, then only the tracks remain.
	m.box(0,1.44,0,18.,3.6,5.91,PETROL,m.STEEL,.16)
	m.box(0,3.26,0,17.95,.32,5.84,IRON,m.STEEL,.12)
	m.box(0,.61,0,18.03,.24,5.99,GOLD,m.STEEL)
	m.box(0,-.53,0,17.47,.38,4.74,INK)
	for s in [-1,1]:
		m.box(-9.01,.55,s*2.17,.21,.42,.46,"ff4331",0,.073,4.)
		m.box(-9.02,1.96,s*1.65,.17,1.49,1.86,INK,0,.09)
	for i in 8:
		m.box(-7.7+i*2.21,1.91,-2.98,1.96,1.42,.11,INK,0,.048)
		m.box(-7.7+i*2.21,1.91,-3.05,1.73,1.24,.08,"63929b",0,.036,.52)
		m.box(-7.7+i*2.21,2.45,-3.11,1.61,.05,.067,LAMP,0,0,.84)
	save_model("LastTrain")
	var train := group(base,"LastTrain",Vector3(33,0,90))
	for i in 3:
		model(train,"LastTrain",Vector3(i*18.55,0,0))
	for s in [-1,1]:
		light(train,Vector3(-9.27,1.1,s*2.17),"ff4229",4.85,5.31)

func _owner(base: Node) -> void:
	var corner := group(base,"RescueBench",Vector3(56,0,77))
	model(corner,"Bench")
	solid(corner,Vector3(0,.56,0),Vector3(4.75,1.12,1.46),"Seat",true)
	solid(corner,Vector3(0,1.04,-.64),Vector3(4.75,2.08,.16),"Back")
	solid(corner,Vector3(0,1.,.73),Vector3(1.04,2.,.58),"Legs")
	light(corner,Vector3(1.48,3.7,.78),"ffbc73",5.5,8.7,"Warmth")
	light(corner,Vector3(-1.43,2.52,-1.6),"ffb761",3.35,5.14)
	model(corner,"Fixture",Vector3(0,4.5,-3.32))
	var man := group(corner,"Owner",Vector3(0,.0,0))
	var torso := group(man,"Torso",Vector3(0,1.3,0))
	var head := group(torso,"Head",Vector3(.07,1.02,.08))
	var coat := "7f5841"
	var wool := "c94f27"
	var skin := "cf8867"
	var hair := "302429"
	var denim := "26374b"
	# A worn coat, scarf and a satchel. The tapping arm has the same pivot
	# relative to the bench as in the ticket-window memory.
	for side in [-1,1]:
		var knee := Vector3(side*.24,1.22,.73)
		m.rod(Vector3(.21*side,1.28,0),knee,.214,denim,.85)
		m.oval(knee,Vector3(.18,.17,.18),denim)
		m.rod(knee,Vector3(side*.29,.18,.78),.166,denim,.71)
		m.oval(Vector3(.28*side,.155,.88),Vector3(.172,.142,.3),hair)
		m.box(side*.28,.064,.89,.35,.097,.59,INK,0,.035)
	save_model("TrouserLegs")
	model(man,"TrouserLegs")
	m.oval(Vector3(0,1.73,0),Vector3(.49,.654,.33),coat,0,-.12)
	m.oval(Vector3(.03,2.06,.0),Vector3(.56,.307,.32),coat)
	m.rod(Vector3(0,2.01,0),Vector3(.09,2.48,.075),.14,skin)
	save_model("Jacket")
	model(torso,"Jacket",Vector3.DOWN*1.3)
	m.oval(Vector3(.09,2.54,.12),Vector3(.293,.368,.286),skin,0,-.16)
	m.oval(Vector3(.06,2.73,.025),Vector3(.318,.259,.328),hair)
	m.oval(Vector3(.247,2.754,.217),Vector3(.203,.118,.164),hair,0,-.57)
	m.oval(Vector3(.094,2.488,.393),Vector3(.055,.068,.049),skin)
	for side in [-1,1]:
		m.oval(Vector3(.093+side*.12,2.522,.375),Vector3(.043,.016,.025),hair,0,side*.08)
		m.oval(Vector3(.093+side*.118,2.58,.37),Vector3(.061,.013,.023),hair,0,-side*.19)
		m.oval(Vector3(.095+side*.285,2.51,.105),Vector3(.05,.086,.042),skin)
	m.oval(Vector3(.093,2.365,.363),Vector3(.055,.012,.015),hair)
	save_model("Face")
	model(head,"Face",Vector3(-.07,-2.32,-.08))
	m.oval(Vector3(.04,2.25,.035),Vector3(.405,.142,.382),wool)
	m.oval(Vector3(.04,2.166,.094),Vector3(.414,.11,.321),"a73a23")
	m.box(-.081,1.914,.337,.22,.599,.12,wool,m.FABRIC,.046,0,-.235)
	m.rod(Vector3(-.38,2.08,0),Vector3(-.5,1.55,.28),.18,coat,.81)
	m.rod(Vector3(-.5,1.55,.28),Vector3(-.25,1.47,.66),.15,coat,.67)
	m.oval(Vector3(-.5,1.55,.28),Vector3.ONE*.15,coat)
	m.oval(Vector3(-.23,1.42,.76),Vector3(.132,.09,.137),skin)
	m.rod(Vector3(.38,2.09,0),Vector3(.55,1.59,.22),.166,coat,.78)
	m.oval(Vector3(.55,1.59,.22),Vector3.ONE*.13,coat)
	save_model("Owner")
	model(torso,"Owner",Vector3.DOWN*1.3)
	m.rod(Vector3.ZERO,Vector3(.43,-.18,.28),.132,coat,.67)
	m.oval(Vector3(.54,-.22,.29),Vector3(.194,.083,.12),skin,0,-.28)
	save_model("Sleeve")
	model(torso,"Sleeve",Vector3(.55,.29,.22),0,"Hand")
	m.box(-2.95,.49,0,1.06,.95,.59,"854431",m.FABRIC,.092)
	m.box(-2.95,.61,.27,1.08,.47,.13,"ad613d",m.FABRIC,.053)
	m.box(-2.95,.51,.35,.14,.176,.04,GOLD)
	m.box(-2.95,1.05,0,.46,.115,.129,hair)
	save_model("Satchel")
	model(corner,"Satchel")
	solid(corner,Vector3(-2.95,.49,0),Vector3(1.06,.98,.59))
