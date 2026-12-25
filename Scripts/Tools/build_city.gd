extends SceneTree

## Bake once from the project root. No mesh generation or SVG dependency in game.
## The plan uses the inner SVG layer, 10 drawing units = one metre.
const DIR := "res://Scenes/Environment/City/"
const MODELS := DIR+"Meshes/"
const ENV := "res://Scenes/Environment/"
const Street := preload("res://Scripts/Tools/City/street.gd")
const Landmarks := preload("res://Scripts/Tools/City/landmarks.gd")
var st := Street.new()
var lm := Landmarks.new()
var city := Node3D.new()
var library := {}
var surface := ShaderMaterial.new()
var ao := Image.create(1088,896,false,Image.FORMAT_L8)

func _initialize() -> void:
	seed(20261220)
	city.name = "District"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MODELS))
	surface.shader = load("res://Shaders/city_surface.gdshader")
	ao.fill(Color.WHITE)
	streets()
	architecture()
	lighting()
	market()
	home()
	stations()
	traffic()
	population()
	var contact_map := ImageTexture.create_from_image(ao)
	assert(ResourceSaver.save(contact_map,DIR+"Contact.res",ResourceSaver.FLAG_COMPRESS)==OK)
	contact_map.take_over_path(DIR+"Contact.res")
	surface.set_shader_parameter("contact",contact_map)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"Audio/"))
	preload("res://Scripts/Tools/City/sound.gd").new().bake(DIR+"Audio/")
	var scene := PackedScene.new()
	assert(scene.pack(city) == OK)
	assert(ResourceSaver.save(scene,DIR+"District.tscn") == OK)
	print("Baked city. ", library.size(), " model resources.")
	city.free()
	quit()

func place(parent: Node, node: Node3D, title: String, x := 0.0, z := 0.0, y := 0.0, yaw := 0.0) -> Node3D:
	node.name = title
	parent.add_child(node,true)
	node.owner = city
	node.position = Vector3(x,y,z)
	node.rotation.y = yaw
	return node

func group(title: String) -> Node3D:
	return place(city,Node3D.new(),title)

func store_mesh(title: String, mesh: Mesh) -> void:
	var path := MODELS+title+".res"
	assert(ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) == OK)
	mesh.take_over_path(path)
	library[title] = mesh

func model(parent: Node3D, key: String, x: float, z: float, yaw := 0.0, y := 0.0, title := "") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = library[key]
	node.material_override = surface
	place(parent,node,title if title else key,x,z,y,yaw)
	return node

func solid(parent: Node3D, x: float, z: float, w: float, d: float, h: float, y := 0.0, tilt := 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	place(parent,body,"Solid",x,z,y+h*.5)
	body.rotation.x = tilt
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(w,h,d)
	shape.shape = bounds
	place(body,shape,"Collision")

func contact(x: float, z: float, w: float, d: float, radius := 1.7) -> void:
	for i in range(maxi(0,int((x-w/2-radius)*8)),mini(1088,ceili((x+w/2+radius)*8))):
		for j in range(maxi(0,int((z-d/2-radius)*8)),mini(896,ceili((z+d/2+radius)*8))):
			var offset := Vector2(maxf(0,absf((i+.5)/8-x)-w/2),maxf(0,absf((j+.5)/8-z)-d/2))
			var shade := lerpf(.25,1,smoothstep(-.14,radius,offset.length()))
			ao.set_pixel(i,j,Color.WHITE*minf(ao.get_pixel(i,j).r,shade))

func signboard(parent: Node3D, caption: String, pos: Vector3, size: float, color := "ffeac1", yaw := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 80
	label.outline_size = 2
	label.modulate = Color(color)
	label.pixel_size = size/80
	label.visibility_range_end = 47
	place(parent,label,"Lettering",pos.x,pos.z,pos.y,yaw)
	return label

func light(parent: Node3D, pos: Vector3, hue: String, power: float, radius: float) -> void:
	var bulb := OmniLight3D.new()
	bulb.light_color = Color(hue)
	bulb.light_energy = power
	bulb.omni_range = radius
	bulb.omni_attenuation = 1.35
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 23
	bulb.distance_fade_length = 10
	place(parent,bulb,"Glow",pos.x,pos.z,pos.y)

func slab(parent: Node3D, x1: float, z1: float, x2: float, z2: float) -> void:
	var x := (x1+x2)*.5
	var z := (z1+z2)*.5
	st.box(x,-.178,z,x2-x1,.36,z2-z1,"69777f",0,st.PAVERS)
	solid(parent,x,z,x2-x1,z2-z1,.5,-.5)

func streets() -> void:
	var ground := group("Pavement")
	# Cut real openings for both stairwells.
	slab(ground,-14,-14,150,12.7)
	slab(ground,-14,12.7,118.2,19.1)
	slab(ground,124.2,12.7,150,19.1)
	slab(ground,-14,19.1,150,83.3)
	slab(ground,-14,83.3,120.6,89.7)
	slab(ground,126.6,83.3,150,89.7)
	slab(ground,-14,89.7,150,126)
	solid(ground,-.25,56,.5,112,5)
	solid(ground,136.25,56,.5,112,5)
	solid(ground,68,-.25,136,.5,5)
	solid(ground,68,112.25,136,.5,5)
	st.box(7.97,.008,98.4,15.94,.011,32,"455641",0,st.PARK)
	st.box(9,.016,100,4.05,.012,26,"998378",0,st.PAVERS)
	st.box(12.7,.017,87.5,7.41,.018,4.08,"998378",0,st.PAVERS)
	road(20.6,94.3,36.8,false,[87.5])
	road(85.5,97.4,30.8,false,[97.4])
	road(86.5,27.1,56,false,[])
	road(41.05,40.7,82.1,true,[10.8,70.4])
	road(113.13,78.3,45.8,true,[106.0])
	store_mesh("Paving",st.finish())
	model(ground,"Paving",0,0)
	var trees := group("Planting")
	for p in [[2,90],[2.3,96],[5,92.5],[13.1,94.9],[13,98.8],[2.1,104.1],[5.6,108.5],[11.6,109],[14.4,106.2],[5.9,82.8],[1.9,84.2],[40.3,14.1],[72.5,15.7],[80.8,13.7],[25.8,14],[17.2,14.7],[13.4,30.1],[80,73.8],[113.9,96.9],[119.1,98.5],[127.9,86.5],[130.7,85.1],[124.6,39.9],[95.6,38.6],[95.3,43.5],[125,63.3],[57.1,99.1],[44,98.6],[61,99],[31,84],[56,32],[24,31],[79,68],[30,62],[92,61],[100,91],[115,71],[119,33],[105,33],[101,45],[127,54]]:
		var kind: String = ["GoldenBirch","ScarletOak","AutumnSweetgum"].pick_random()
		var tree := place(trees,load(ENV+"Shared/Vegetation/Trees/"+kind+".tscn").instantiate(),kind,p[0],p[1],0,randf()*TAU)
		tree.scale = Vector3.ONE*randf_range(.57,.78)
		contact(p[0],p[1],.51,.51)
		if p[0]<16 and p[1]>81:
			for i in 3:
				place(trees,load(ENV+"Shared/Vegetation/Bushes/ParkShrub.tscn").instantiate(),"Shrub",p[0]+randf_range(-1,1),p[1]+randf_range(-1,1),0,randf()*TAU)
	for p in [[5,101],[26,33],[96,41],[121,43],[129,88],[108,51],[64,76],[102,32],[108,93]]:
		place(trees,load(ENV+"Park/Furniture/CastIronBench.tscn").instantiate(),"Bench",p[0],p[1],0,PI/2 if p[0]<10 else 0.0)
	st.gate()
	store_mesh("ParkGate",st.finish())
	var gate := model(trees,"ParkGate",9,94.6)
	signboard(gate,"П А Р К",Vector3(0,4.15,.14),.414)
	for s in [-1,1]: solid(gate,s*2.62,0,1,1,3.75)

func road(x: float, z: float, length: float, horizontal: bool, zebra: Array) -> void:
	st.frame = Transform3D(Basis(Vector3.UP,PI/2 if horizontal else 0.0),Vector3(x,0,z))
	st.box(0,.015,0,8.6,.022,length,"394756",0,st.ASPHALT)
	for s in [-1,1]:
		st.box(s*4.38,.043,0,.249,.11,length,"a89f8e")
		st.box(s*3.94,.028,0,.072,.009,length,"c8c6af")
		for i in int(length):
			st.box(s*4.38,.1,i-length/2,.252,.012,.021,"655b51")
	for i in range(1,int(length)-1,3):
		var at := i-length/2
		var clear := true
		for cross_point in zebra:
			if absf(at+(x if horizontal else z)-cross_point)<3.15: clear=false
		if clear: st.box(0,.032,at,.124,.009,1.57,"dfd4b6")
	for point in zebra:
		for i in 8:
			st.box(i-3.5,.034,point-(x if horizontal else z),.61,.012,4.38,"e6dec6")
	st.frame = Transform3D.IDENTITY

func architecture() -> void:
	var houses := group("Facades")
	var footprints := [
		[11,11,180,85],[206,11,249,85],[471,11,146,85],[633,11,177,85],[11,113,38,232],
		[170,225,89,67],[373,226,84,71],[376,310,76,31],[581,229,170,58],[578,300,69,18],
		[11,459,37,164],[11,636,37,123],[161,544,39,110],[387,465,52,212],[295,652,81,25],
		[10,766,132,36],[276,979,182,128],[405,748,54,216],[403,685,56,52],
		[480,700,115,88],[481,802,114,139],[482,1026,154,81],[651,1026,147,81],
		[541,540,90,54],[778,465,98,35],[857,514,28,80],[708,688,113,12],[796,762,111,15],
		[754,868,33,50],[933,11,146,104],[1095,11,248,59],[935,124,138,118],[1084,210,62,32],
		[1278,85,65,149],[1318,250,25,235],[1317,497,26,227],[1055,371,139,89],
		[1036,581,93,41],[973,582,32,38],[1254,589,47,132],[920,943,131,61],
		[920,1018,156,89],[1092,1018,250,89],[1278,942,65,60]]
	for i in footprints.size():
		var p: Array = footprints[i]
		var w: float = p[2]*.1
		var d: float = p[3]*.1
		var x: float = p[0]*.1+w/2
		var z: float = p[1]*.1+d/2
		var floors := 1 if minf(w,d)<3.2 or i in [5,6,8,12,14,15,18,37] else randi_range(2,4)
		var key := "Tenement%02d"%i
		st.block(w,d,floors,i,i in [8,23,36])
		store_mesh(key,st.finish())
		var house := model(houses,key,x,z)
		solid(house,0,0,w+.15,d+.15,floors*3.1+.36)
		contact(x,z,w,d)
		if i in [8,23,36]:
			var nameplate := "Г А Р А Ж И" if i==8 else ("К Н И Г И" if i==23 else "А П Т Е К А")
			signboard(house,nameplate,Vector3(0,2.81,d*.5+.35),.47)
			for panel in 3:
				var cx := (panel-1)*w*.31
				st.box(cx,1.51,d/2+.096,w*.308,2.09,.19,st.IRON)
				st.box(cx,1.51,d/2+.204,w*.282,1.87,.055,"375260",.19)
				for j in 8 if i==8 else 1:
					st.box(cx,.73+j*.22,d/2+.25,w*.31,.055,.08,"86837a")
			var shop := "Storefront%d"%i
			store_mesh(shop,st.finish())
			model(house,shop,0,0)
	var rail := group("Railings")
	for p in [[3.6,94.6,6.1],[14,94.6,4.5],[3.2,35.4,6.4],[40.9,35.4,50],[78,35.4,7],
			[54.6,45.7,18],[103.3,25.4,24.4],[131.4,25.4,8.5],[122.8,73.3,25.5],[98.8,73.3,5.3],
			[45.1,25.2,10,true],[58,24.3,9.3,true],[37.8,56.2,21,true],[90.5,45.8,22,true],
			[55.5,67.4,9.5],[10.2,82.4,9.1],[25.8,92.6,3.4,true],[108,47.3,6.8]]:
		st.fence(p[2])
		var key := "Railing%02d"%rail.get_child_count()
		store_mesh(key,st.finish())
		var piece := model(rail,key,p[0],p[1],PI/2 if p.size()>3 else 0.0)
		solid(piece,0,0,p[2],.19,1.31)
	# Balanced route over the yard and the side of the garage.
	st.fence(15.4,1.57)
	st.box(0,1.6,0,15.55,.146,.51,"96704a",0,st.TIMBER)
	store_mesh("BalanceRail",st.finish())
	var balance := model(rail,"BalanceRail",44,19.2)
	solid(balance,0,0,15.55,.5,1.68)


func lighting() -> void:
	var lamps := group("Lanterns")
	var havens := group("Recovery")
	for safe in [true,false]:
		st.lamp(safe)
		store_mesh("MintLamp" if safe else "StreetLamp",st.finish())
	for p in [[13.2,104.1],[9.6,13.7],[76.2,46.3],[109.9,90.2]]:
		var refuge := model(havens,"MintLamp",p[0],p[1])
		light(refuge,Vector3(0,3.5,0),"76ffcf",5.8,7.4)
		solid(refuge,0,0,.29,.29,3.54)
	for p in [[6.34,94.6],[11.66,94.6],[14.8,86.4],[26.9,86.4],[35.4,93.7],[36,74],[23,68.9],[11.9,68],
			[11.96,57.9],[15.2,45.2],[6.7,35],[28.3,35.4],[36,20],[46.6,19.9],[66.9,32],[75,21],
			[74.6,45.3],[67.2,35.3],[53.5,52.4],[47,63],[62,66.2],[61.2,87.6],[69,95.6],[77,98.9],
			[90.9,85.3],[98,91],[103.3,73],[124.4,83],[129.4,91],[120,51.1],[108,34.2],[111,65],
			[96.7,57.8],[126.6,26.2],[115,19.5],[86,69],[102,48],[29.4,50.5],[79.6,55]]:
		var lamp := model(lamps,"StreetLamp",p[0],p[1])
		light(lamp,Vector3(0,3.5,0),"ffc073",6.1,8.8)
		solid(lamp,0,0,.22,.22,3.52)
	for a in [[5,5.2,48,37,4.5,48],[26,6.3,76,40,6,76],[14,4.4,67,29,5,67],[41,5.9,38,41,5.5,48],
			[67,4,35,75,4,45],[95,7,56,128,6,56],[97,6,34,97,5,48],[101,5.7,24,128,5,25]]:
		st.cable(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),1.26)
	store_mesh("OverheadLines",st.finish())
	model(lamps,"OverheadLines",0,0)

func market() -> void:
	var stalls := group("Market")
	for i in 3:
		st.stall(["c24932","397d75","bc7434"][i],i==0)
		store_mesh("Awning%d"%i,st.finish())
	for p in [[9,47.7,0],[14.6,47.7,0],[20.2,47.7,1],[25.8,47.7,2],[31.4,47.7,0],[6.6,54,0,1],[6.6,60,2,1],[14.4,55.3,1,-1],[14.4,62,0,-1],[27.7,54.2,2],[28.4,64,1],[106.7,92.3,2]]:
		var booth := model(stalls,"Awning%d"%p[2],p[0],p[1],p[3]*PI/2 if p.size()>3 else 0.0)
		solid(booth,0,0,4.57,2.5,2.85)
		light(booth,Vector3(0,2.17,1.87),"ffc378",2.25,5.1)
		contact(p[0],p[1],2.44 if p.size()>3 else 4.4,4.4 if p.size()>3 else 2.44)
	signboard(stalls,"Р Ы Б Н Ы Й    Р Я Д",Vector3(14.6,3.31,48.38),.54)
	lm.carton()
	store_mesh("Carton",lm.finish())
	for p in [[8.6,50.3],[9.83,50.6],[8.7,51.7],[30,70.6],[24,62],[36,64],[41,20.2],[35.35,19.2],[47,61.8],[53,63],[112,32],[110,69],[127,24]]:
		var crate := model(stalls,"Carton",p[0],p[1],randf_range(-.18,.18))
		solid(crate,0,0,1.23,1.08,1.24)
		contact(p[0],p[1],1.23,1.08,.62)
	st.car("e1cba4",true)
	store_mesh("OpenVan",st.finish())
	var van := model(stalls,"OpenVan",34.6,91,PI/2)
	solid(van,0,0,2.21,4.67,2.5)
	contact(34.6,91,4.73,2.08)
	light(van,Vector3(0,2.19,-2.57),"ffbc68",2.95,5)
	st.cable(Vector3(5,5.5,52),Vector3(21,5.1,50.1),1.42,true)
	st.cable(Vector3(20,5.3,51),Vector3(37.8,5.1,51),1.66,true)
	st.cable(Vector3(5,4.9,58),Vector3(16.3,4.9,58),1.29,true)
	store_mesh("MarketLights",st.finish())
	model(stalls,"MarketLights",0,0)

func home() -> void:
	var flat := group("Apartment")
	flat.position = Vector3(70.4,0,49.6)
	lm.apartment()
	store_mesh("Room",lm.finish())
	model(flat,"Room",0,0)
	for s in [-1,1]:
		solid(flat,s*3.18,-4,4.09,.45,3.4)
		solid(flat,s*5.17,-2.26,.23,3.65,3.4)
		solid(flat,s*5.17,3,.23,2.14,3.4)
	solid(flat,3.4,-3.24,1.94,.77,2.93)
	lm.chair()
	store_mesh("Armchair",lm.finish())
	var chair := model(flat,"Armchair",.59,-.53,-.26)
	solid(chair,0,0,2.1,1.88,.872)
	lm.table()
	store_mesh("LampAndKeys",lm.finish())
	var table := model(flat,"LampAndKeys",-1.73,-.94)
	solid(table,0,0,1.96,1.47,1.18)
	light(table,Vector3(.42,1.63,-.21),"ffb04d",4.3,6.9)
	light(flat,Vector3(.98,2.66,.21),"ffbb69",2.77,6.48)
	light(flat,Vector3(-2.88,2.51,-2.55),"ff995e",1.75,4.29)
	for p in [[-4,-2.65,.1],[-3.52,-1.11,-.21],[3.94,2.54,.31],[2.25,2.96,.041],[-3.93,2.94,.3],[4.1,-.78,-.05]]:
		var carton := model(flat,"Carton",p[0],p[1],p[2])
		solid(carton,0,0,1.26,1.1,1.32)
	# Low parapet facing the camera keeps the interior legible.
	st.box(0,.32,3.99,10.51,.64,.25,"863f2b",0,st.BRICK)
	st.box(0,.67,3.99,10.63,.08,.32,"cf9263")
	store_mesh("Sill",st.finish())
	model(flat,"Sill",0,0)
	solid(flat,0,3.99,10.51,.26,1.19)

func stations() -> void:
	var grates := group("Grates")
	lm.grate()
	store_mesh("Vent",lm.finish())
	for p in [[62,50.6],[49,56],[54,64.5],[66,69],[66,81.8],[67,96],[79,97.4],[92,86.6],[106,72],[119.5,55],[99,47],[99,31],[115.9,30.8],[121.2,22]]:
		model(grates,"Vent",p[0],p[1])
	for old in [true,false]:
		lm.station(old)
		var key := "OldStation" if old else "Central"
		store_mesh(key,lm.finish())
		var mouth := model(city,key,121.2 if old else 123.6,19.1 if old else 89.7)
		for k in [-1,1]:
			solid(mouth,k*3.29,-3.2,.58,6.64,4.62,-3)
			light(mouth,Vector3(k*2.85,2.38,.1),"6eacdb" if old else "ffdd93",2.81 if old else 6.5,7.71)
		signboard(mouth,"М",Vector3(0,5.6,-5.416),1.42,"c1c4b2" if old else "ff664e")
		signboard(mouth,"С Т А Р А Я" if old else "Ц Е Н Т Р А Л Ь Н А Я",Vector3(0,3.38,-5.2),.573 if old else .44)
		solid(mouth,0,-6.48,6,.25,6,-3)
		solid(mouth,0,-3.2,6,6.96,.32,-1.24-.32,-atan(.4125))
		light(mouth,Vector3(0,.86,-3.7),"7ba9b9" if old else "fff3bd",2.5 if old else 6.6,6.1)
		if old:
			for k in [-1,1]: solid(mouth,k*1.96,-.95,2.1,.14,2.74,-.39)
			lm.footprint()
			store_mesh("Boot",lm.finish())
			var steps := place(mouth,Node3D.new(),"Prints")
			for i in 10:
				model(steps,"Boot",.164 if i%2 else -.164,-1.4-i*.4,(-.11 if i%2 else .11),-(3+i)*.165).hide()

func traffic() -> void:
	var parked := group("Shelters")
	for i in 5:
		st.car(["b14636","38647a","d99843","728278","ded7ab"][i])
		store_mesh("Sedan%d"%i,st.finish())
	for p in [[29.2,93.7],[22.3,58.2],[48,32.8],[49.8,68.1],[72.8,86.7],[99.4,69.8],[119.5,48.5],[99.3,27.9]]:
		var car := model(parked,"Sedan%d"%(parked.get_child_count()%5),p[0],p[1],PI/2)
		contact(p[0],p[1],4.28,1.78,1.15)
		for k in [-1,1]: solid(car,0,k*1.51,1.94,.54,.76)
	var lanes := group("Traffic")
	# Each pair defines a one-way lane and the phase offset of its cars.
	for path in [[18.52,115,18.52,74],[22.68,74,22.68,115],[-4,38.6,81,38.6],[81,42.8,-4,42.8],
			[84.4,56,84.4,-4],[88.6,-4,88.6,56],[83.4,116,83.4,80],[87.6,80,87.6,116],
			[91,76.2,140,76.2],[140,80.4,91,80.4]]:
		var a := Vector3(path[0],0,path[1])
		var b := Vector3(path[2],0,path[3])
		var count := ceili(a.distance_to(b)/29)
		for i in count:
			var t := fmod(randf()*.17+float(i)/count,1.0)
			var pos := a.lerp(b,t)
			var car := model(lanes,"Sedan%d"%randi_range(0,4),pos.x,pos.z,atan2(b.x-a.x,b.z-a.z))
			car.set_meta("start",a)
			car.set_meta("end",b)
			light(car,Vector3(0,.7,2.87),"ffdd97",1.62,3.84)

func population() -> void:
	st.leg()
	store_mesh("Leg",st.finish())
	for i in 7:
		st.walker(i,i%3!=1)
		store_mesh("Commuter%d"%i,st.finish())
	var crowd := group("Crowd")
	for route in [[15.1,91.8,15.1,83.3,3],[27.5,78,27.5,91,4],[11.22,52.7,11.22,67,4],
			[34,45.55,17,45.55,5],[24,66.4,24,52.2,4],[9,34,32,34,5],[67,34.4,53,34.4,4],
			[52.6,61,64,61,3],[78,99.8,62,99.8,4],[93,89,120,89.7,7],
			[128,92,120.8,90.3,4],[123.5,90.7,123.5,84,7],[124,71.5,107,71.5,6],[122.2,67,122.2,53,4]]:
		var steps: bool = route[3]==84
		var shop: bool = route[1]==61
		for j in route[4]:
			var shift := Vector3(randf_range(-2.3,2.3) if steps else (randf_range(-.53,.53) if route[0]==route[2] else 0.0),0,0 if steps or shop else randf_range(-.53,.53))
			var a := Vector3(route[0],0,route[1])+shift
			var b := Vector3(route[2],-2.27 if steps else 0.0,route[3])+shift
			if not steps and j%2: 
				var temp := a
				a = b
				b = temp
			var p := a.lerp(b,(j+.3)/route[4])
			var human := place(crowd,Node3D.new(),"Walker",p.x,p.z,p.y,atan2(b.x-a.x,b.z-a.z))
			model(human,"Commuter%d"%randi_range(0,6),0,0,0,0,"Coat")
			model(human,"Leg",-.14,0,0,.85,"Left")
			model(human,"Leg",.14,0,0,.85,"Right")
			human.set_meta("start",a)
			human.set_meta("end",b)
			human.set_meta("speed",randf_range(1.17,1.96))
			if shop: human.set_meta("reflection",true)
			if a.x>90 and j%2==1: human.set_meta("empty",true)
	st.quiet()
	store_mesh("Silent",st.finish())
	var watchers := group("Silent")
	for p in [[29.2,74.8,3],[13.7,58.2,0],[36.6,59.1,0],[6.8,28.2,2],[36.7,15.4,3],[55.3,27.7,0],
			[72,19.8,2],[61.6,37.4,0],[52.6,61.2,2],[77.6,57.6,0],[70.7,78.2,1],[79.3,68.6,0],
			[79.9,94.6,1],[91.8,88.6,2],[108.1,64.6,1],[123.4,57.5,0],[95.2,48.2,2],[123,44.3,1]]:
		var watcher := model(watchers,"Silent",p[0],p[1],randf()*TAU)
		watcher.set_meta("patrol",float(p[2]))
		watcher.add_to_group("silent",true)
		watcher.hide()
	var vigil := group("Vigil")
	for p in [[97,37],[100,34],[101,29],[105,32],[108,29],[111,32],[114.5,28.3],[118,31.6],[124,28.7],[119.3,26],[123.7,25],[118,22],[124,21]]:
		var watcher := model(vigil,"Silent",p[0],p[1],atan2(121.2-p[0],17.0-p[1]))
		watcher.add_to_group("silent",true)
		watcher.hide()
	var windows := group("WindowWatchers")
	for p in [[52.9,78.99],[55.1,94.35],[101,100.67],[104.6,62.55],[109.8,46.32],[118.5,46.32]]:
		var watcher := model(windows,"Silent",p[0],p[1],0,3.48)
		watcher.scale = Vector3(.88,.72,.42)
	windows.hide()

