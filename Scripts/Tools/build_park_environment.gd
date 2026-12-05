extends SceneTree
const OUT = "res://Scenes/Environment/Park/"
const VEG = "res://Scenes/Environment/Shared/Vegetation/"
var rng := RandomNumberGenerator.new()
var routes: Array = []
var flat_spots := [Vector3(-122,98,14),Vector3(-80,55,35),Vector3(-15,-40,13),Vector3(12,-55,13),Vector3(38,-71,11),Vector3(62,42,20),Vector3(133,102,18),Vector3(0,0,12),Vector3(42,24,10)]
var protect := [Vector3(-108,76,5),Vector3(-87,50,5),Vector3(-65,34,5),Vector3(-62,20,5),Vector3(-28,-32,5),Vector3(-12,-53,5),Vector3(10,-60,5),Vector3(30,-48,5),Vector3(42,-46,5),Vector3(58,-66,5),Vector3(74,-47,5),Vector3(66,48,6),Vector3(110,89,5)]
var environment: Node3D
var plant_root: Node3D
var occupied: Array[Vector2] = []
var canopy_instances: Array = []
var road_mask: Texture2D

func _initialize():
 rng.seed=741285
 setup_routes()
 build_road_mask()
 environment=Node3D.new(); environment.name="ParkEnvironment"
 var terrain=group(environment,"Terrain",environment)
 var paths=group(environment,"Paths",environment)
 var water=group(environment,"Water",environment)
 var props=group(environment,"Props",environment)
 var benches=group(props,"Benches",environment)
 var zones=group(environment,"StoryZones",environment)
 create_terrain(terrain)
 create_paths(paths)
 create_water(water)
 make_planting()
 add_benches(benches)
 add_oak(props)
 for item in [["Entry",Vector2(-122,98)],["Playground",Vector2(-80,55)],["Labyrinth",Vector2(-8,-35)],["AbandonedPark",Vector2(72,-55)],["OldOak",Vector2(62,42)]]:
  var m=Marker3D.new();m.name=item[0];zones.add_child(m);m.owner=environment;m.position=Vector3(item[1].x,height_at(item[1]),item[1].y)
 var pack=PackedScene.new();var err=pack.pack(environment)
 if err==OK: err=ResourceSaver.save(pack,OUT+"ParkLandscape.tscn")
 print("LANDSCAPE_RESULT ",err," routes=",routes.size()," trees=",occupied.size())
 environment.free();quit(0 if err==OK else 1)

func setup_routes():
 add_route("Main_Entry_Playground",[[-122,98],[-108,83],[-96,72],[-85,64],[-67,61],[-49,56],[-30,51]],7.5)
 add_route("Main_To_Labyrinth",[[-30,51],[-14,49],[1,40],[8,28],[10,13],[3,1],[-7,-12],[-15,-25],[-28,-32]],7.0)
 add_route("Labyrinth_To_Pond",[[-28,-32],[-23,-45],[-12,-53],[1,-53],[10,-60],[22,-60],[30,-48],[42,-46],[50,-40]],6.0)
 add_route("Pond_To_Oak",[[50,-40],[61,-31],[75,-30],[90,-25],[100,-13],[98,2],[91,18],[78,30],[68,32],[57,35]],6.0)
 add_route("Oak_To_Exit",[[57,35],[60,30],[71,30],[79,37],[80,49],[87,57],[98,69],[110,89],[122,96],[133,102]],7.0)
 add_route("Playground_Loop",[[-108,83],[-115,65],[-112,43],[-101,30],[-84,26],[-65,29],[-49,38],[-45,52],[-49,56]],5.0)
 add_route("West_Outer_Loop",[[-115,65],[-131,49],[-137,19],[-130,-9],[-110,-27],[-82,-34],[-55,-29],[-28,-32]],4.5)
 add_route("Entry_Dead_End",[[-108,83],[-110,101],[-96,113],[-80,112]],4.4)
 add_route("Playground_Dead_End",[[-101,30],[-113,17],[-115,8]],4.4)
 add_route("Maze_South_Loop",[[-30,51],[-18,35],[-4,29],[11,32],[24,21],[30,5],[24,-9],[13,-15],[2,-15],[-7,-12]],4.3)
 add_route("Maze_East_Loop",[[10,13],[22,9],[36,10],[44,-2],[38,-16],[25,-23],[11,-21],[3,-29],[10,-40],[22,-39],[30,-48]],4.3)
 add_route("Maze_Dead_End",[[24,-9],[33,-7],[37,-10]],3.8)
 add_route("Pond_Outer_Loop",[[50,-40],[48,-54],[52,-68],[63,-77],[79,-78],[92,-70],[98,-56],[94,-42],[90,-25]],4.8)
 add_route("Pond_West_Spur",[[52,-68],[43,-72],[38,-71]],4.2)
 add_route("Oak_Loop",[[57,35],[52,35],[44,37],[41,48],[49,57],[61,60],[75,54],[80,49]],4.5)
 add_route("Eastern_Return",[[98,2],[119,8],[135,26],[140,48],[130,72],[110,89]],4.5)

func add_route(label:String, coords:Array, width:float):
 var curve=Curve2D.new();curve.bake_interval=1.4
 var points: Array[Vector2]=[]
 for a in coords: points.append(Vector2(a[0],a[1]))
 for i in points.size():
  var tangent=Vector2.ZERO
  if i>0 and i<points.size()-1: tangent=(points[i+1]-points[i-1])*0.16
  elif i==0: tangent=(points[1]-points[0])*0.23
  else: tangent=(points[i]-points[i-1])*0.23
  curve.add_point(points[i],-tangent,tangent)
 routes.append({"name":label,"curve":curve,"points":curve.get_baked_points(),"width":width})

func near_route(p:Vector2, extra:float=0.0)->bool:
 for r in routes:
  var pts:PackedVector2Array=r.points
  for i in range(0,pts.size(),2):
   if p.distance_squared_to(pts[i]) < pow(r.width*0.5+extra+1.3,2): return true
 return false

func pond_radius(p:Vector2)->float:
 var d=p-Vector2(72,-55); var a=atan2(d.y/16.0,d.x/21.0)
 var wav=1.0+0.08*sin(3*a+0.6)+0.05*sin(5*a-1.0)
 return Vector2(d.x/21.0,d.y/16.0).length()/wav

func smooth(a:float,b:float,x:float)->float:
 var t=clampf((x-a)/(b-a),0.0,1.0);return t*t*(3.0-2.0*t)

func height_at(p:Vector2)->float:
 var h=1.25*sin(p.x*0.027+0.4)*cos(p.y*0.024)+0.65*sin(p.x*0.047+p.y*0.037)+0.18*cos(p.y*0.09-p.x*0.034)
 h+=3.5*exp(-p.distance_squared_to(Vector2(-100,-75))/1500.0)+3.3*exp(-p.distance_squared_to(Vector2(120,-85))/1400.0)+2.6*exp(-p.distance_squared_to(Vector2(15,85))/1600.0)
 for spot in flat_spots:
  var d=p.distance_to(Vector2(spot.x,spot.y));h*=smooth(spot.z,spot.z+16.0,d)
 var pr=pond_radius(p)
 if pr<1.28: h=lerpf(-2.2,h,smooth(0.58,1.28,pr))
 return h

func group(parent:Node,label:String,owner:Node)->Node3D:
 var n=Node3D.new();n.name=label;parent.add_child(n);n.owner=owner;return n

func build_road_mask():
 var img=Image.create(640,560,false,Image.FORMAT_R8)
 img.fill(Color.BLACK)
 for r in routes:
  var pts:PackedVector2Array=r.points
  var radius:float=r.width*0.5+1.8
  var pixel_radius=int(ceil(radius*2.0))
  for p in pts:
   var cx=int(round((p.x+160.0)*2.0));var cz=int(round((p.y+140.0)*2.0))
   for dz in range(-pixel_radius,pixel_radius+1):
    var z=cz+dz
    if z<0 or z>=560:continue
    for dx in range(-pixel_radius,pixel_radius+1):
     var x=cx+dx
     if x<0 or x>=640:continue
     var distance=Vector2(dx,dz).length()*0.5
     var weight=1.0-smooth(radius-2.1,radius,distance)
     if weight>img.get_pixel(x,z).r:img.set_pixel(x,z,Color(weight,0,0))
 var tex=ImageTexture.create_from_image(img)
 var path=OUT+"ParkRoadMask.res"
 ResourceSaver.save(tex,path);tex.take_over_path(path);road_mask=tex

func ground_color(p:Vector2)->Color:
 var noise=0.5+0.24*sin(p.x*0.045)*cos(p.y*0.052)+0.2*sin(p.x*0.083+p.y*0.067)
 var entry=1.0-smooth(28.0,95.0,p.distance_to(Vector2(-122,98)))
 var meadow=clampf(0.22+entry*0.65+noise*0.3,0.0,0.95)
 var litter=clampf((noise-0.2)*0.75+(0.23 if p.y< -20 else 0.0)-entry*0.3,0.0,0.95)
 var wet=1.0-smooth(0.88,1.25,pond_radius(p))
 return Color(meadow,litter,wet,1.0)

func create_terrain(parent:Node3D):
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for iz in 140:
  for ix in 160:
   var x=-160.0+ix*2.0;var z=-140.0+iz*2.0
   var a=Vector2(x,z);var b=Vector2(x+2,z);var c=Vector2(x,z+2);var d=Vector2(x+2,z+2)
   for p in [a,b,c,b,d,c]:
    st.set_color(ground_color(p));st.set_uv(p*0.12);st.add_vertex(Vector3(p.x,height_at(p),p.y))
 st.generate_normals();var mesh=st.commit()
 var mat=ShaderMaterial.new();mat.shader=load("res://Art/3D/Environment/Park/Materials/park_ground.gdshader")
 mat.set_shader_parameter("forest_floor",load("res://Art/3D/Environment/Shared/Textures/forest_floor/forest_floor_diff_1k.jpg"))
 mat.set_shader_parameter("leaf_litter",load("res://Art/3D/Environment/Shared/Textures/leaves_forest_ground/leaves_forest_ground_diff_1k.jpg"))
 mat.set_shader_parameter("gravel",load("res://Art/3D/Environment/Shared/Textures/gravel_floor/gravel_floor_diff_1k.jpg"))
 mat.set_shader_parameter("route_mask",road_mask)
 var visual=MeshInstance3D.new();visual.name="GroundSurface";parent.add_child(visual);visual.owner=environment;visual.mesh=mesh;visual.material_override=mat
 var body=StaticBody3D.new();body.name="TerrainCollision";parent.add_child(body);body.owner=environment;body.collision_layer=1;body.collision_mask=0
 var collider=CollisionShape3D.new();collider.name="SurfaceCollision";body.add_child(collider);collider.owner=environment;collider.shape=mesh.create_trimesh_shape()


func create_paths(parent:Node3D):
 var mat=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.roughness=1.0;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 for r in routes:
  var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var pts:PackedVector2Array=r.points
  for i in pts.size()-1:
   var a=pts[i];var b=pts[i+1];var dir=(b-a).normalized();var side=Vector2(-dir.y,dir.x)
   var half:float=r.width*0.5
   for band in 3:
    var off=[-half-1.5,-half,half,half+1.5]
    var alpha=[0.0,0.96,0.96,0.0]
    for pair in [[0,band],[1,band],[0,band+1],[0,band+1],[1,band],[1,band+1]]:
     var base=a if pair[0]==0 else b;var p=base+side*off[pair[1]]
     st.set_color(Color(0.58,0.48,0.34,alpha[pair[1]]));st.add_vertex(Vector3(p.x,height_at(p)+0.075,p.y))
  st.generate_normals();var mesh=st.commit()
  var node=MeshInstance3D.new();node.name=r.name;parent.add_child(node);node.owner=environment;node.mesh=mesh;node.material_override=mat;node.visible=false

func create_water(parent:Node3D):
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var center=Vector2(72,-55)
 var shore: Array[Vector2]=[]
 for i in 96:
  var a=float(i)*TAU/96.0
  var wobble=1.0+0.08*sin(3*a+0.6)+0.05*sin(5*a-1.0)
  var lo=0.6;var hi=1.28
  for step in 12:
   var mid=(lo+hi)*0.5
   var p=center+Vector2(cos(a)*21,sin(a)*16)*mid*wobble
   if height_at(p)<-0.78:lo=mid
   else:hi=mid
  shore.append(center+Vector2(cos(a)*21,sin(a)*16)*((lo+hi)*0.5)*wobble)
 for i in 96:
  for p in [center,shore[i],shore[(i+1)%96]]:st.add_vertex(Vector3(p.x,-0.78,p.y))
 st.generate_normals();var node=MeshInstance3D.new();node.name="PondSurface";parent.add_child(node);node.owner=environment;node.mesh=st.commit()
 var mat=ShaderMaterial.new();mat.shader=load("res://Art/3D/Environment/Park/Materials/park_water.gdshader");node.material_override=mat
 var marker=Marker3D.new();marker.name="FutureBridge";parent.add_child(marker);marker.owner=environment;marker.position=Vector3(72,-0.7,-55)

func reserved(p:Vector2, margin:float)->bool:
 if abs(p.x)>153 or abs(p.y)>133: return true
 if near_route(p,margin):return true
 if pond_radius(p)<1.25:return true
 if p.x > -112 and p.x < -44 and p.y > 26 and p.y < 82:return true
 if p.distance_to(Vector2(62,42))<19:return true
 for s in protect:
  if p.distance_to(Vector2(s.x,s.y))<s.z+margin:return true
 return false

func place(scene:PackedScene,parent:Node3D,label:String,p:Vector2,scale_value:float,owner:Node)->Node3D:
 var obj=scene.instantiate();obj.name=label;parent.add_child(obj);obj.owner=owner
 obj.position=Vector3(p.x,height_at(p),p.y);obj.rotation.y=rng.randf_range(0,TAU);obj.scale=Vector3.ONE*scale_value
 return obj

func make_planting():
 plant_root=Node3D.new();plant_root.name="ParkPlanting"
 var veg=group(plant_root,"Vegetation",plant_root)
 var trees=group(veg,"Trees",plant_root);var bushes=group(veg,"Bushes",plant_root);var grass=group(veg,"Grass",plant_root);var leaves=group(veg,"FallenLeaves",plant_root)
 var ts=[load(VEG+"Trees/ScarletOak.tscn"),load(VEG+"Trees/GoldenBirch.tscn"),load(VEG+"Trees/AutumnSweetgum.tscn")];var dead=load(VEG+"Trees/WeatheredSnag.tscn")
 for i in 2400:
  var p=Vector2(rng.randf_range(-150,150),rng.randf_range(-130,130))
  if occupied.size()>0 and rng.randf()<0.55:p=occupied[rng.randi_range(0,occupied.size()-1)]+Vector2(rng.randf_range(-23,23),rng.randf_range(-23,23))
  if reserved(p,5.0):continue
  var clear=true
  for old in occupied:
   if p.distance_squared_to(old)<64:clear=false;break
  if not clear:continue
  var abandoned=p.x>25 and p.y< -20
  var scene=dead if abandoned and rng.randf()<0.42 else ts[rng.randi_range(0,2)]
  var tree=place(scene,trees,"Tree_%03d"%i,p,rng.randf_range(1.45,2.05) if scene!=dead else rng.randf_range(1.0,1.5),plant_root)
  if scene!=dead: canopy_instances.append([scene,tree.transform])
  occupied.append(p)
 var bs=[load(VEG+"Bushes/ParkShrub.tscn"),load(VEG+"Bushes/Hawthorn.tscn"),load(VEG+"Bushes/LowBrush.tscn"),load(VEG+"Bushes/Thicket.tscn")]
 for i in 1300:
  var p=Vector2(rng.randf_range(-149,149),rng.randf_range(-129,129))
  if rng.randf()<0.58 and occupied.size()>0:p=occupied[rng.randi_range(0,occupied.size()-1)]+Vector2(rng.randf_range(-6,6),rng.randf_range(-6,6))
  if reserved(p,2.4):continue
  place(bs[rng.randi_range(0,3)],bushes,"Bush_%03d"%i,p,rng.randf_range(0.65,1.3),plant_root)
 # Dense hedge islands define the maze without obstructing its path corridors.
 var hedge=load(VEG+"Bushes/Thicket.tscn")
 var hedge_count=0
 for x in range(-42,48,3):
  for z in range(-58,30,3):
   var p=Vector2(x+rng.randf_range(-0.8,0.8),z+rng.randf_range(-0.8,0.8))
   if reserved(p,2.5) or not near_route(p,7.0):continue
   var obj=place(hedge,bushes,"MazeHedge_%03d"%hedge_count,p,rng.randf_range(0.85,1.2),plant_root)
   obj.scale.y*=1.65
   var body=StaticBody3D.new();body.name="HedgeCollider";obj.add_child(body);body.owner=plant_root;body.collision_layer=1;body.collision_mask=0
   var shape=CollisionShape3D.new();shape.name="Shape";body.add_child(shape);shape.owner=plant_root
   var capsule=CylinderShape3D.new();capsule.radius=0.7;capsule.height=1.3;shape.shape=capsule;shape.position.y=0.65
   hedge_count+=1
 # Shoreline plants and stones remain outside the water and walking route.
 var fern=load(VEG+"Grass/WoodlandFern.tscn");var stone=load("res://Scenes/Environment/Shared/Rocks/FieldStone.tscn")
 for i in 70:
  var a=TAU*i/70.0;var radius=rng.randf_range(1.08,1.20);var wobble=1.0+0.08*sin(3*a+0.6)+0.05*sin(5*a-1.0)
  var p=Vector2(72,-55)+Vector2(cos(a)*21,sin(a)*16)*radius*wobble
  if near_route(p,1.5):continue
  if i%5==0:
   place(stone,bushes,"ShoreStone_%02d"%i,p,rng.randf_range(0.8,1.3),plant_root)
  elif i%2==0:
   var reed=place(load(VEG+"Grass/GrassTuft.tscn"),grass,"ShoreGrass_%02d"%i,p,rng.randf_range(0.8,1.2),plant_root)
   reed.scale.y*=2.2
  else:
   place(fern,bushes,"ShoreFern_%02d"%i,p,rng.randf_range(0.8,1.6),plant_root)
 add_canopies(trees,plant_root)
 add_multimesh(grass,load(VEG+"Grass/GrassTuft.tscn"),24000,false)
 add_multimesh(grass,fern,2400,true)
 add_reeds(grass)
 add_leaf_patches(leaves)
 add_ground_leaf_assets(leaves)
 var packed=PackedScene.new();var err=packed.pack(plant_root)
 if err==OK:err=ResourceSaver.save(packed,OUT+"ParkPlanting.tscn")
 print("PLANTING_RESULT ",err," trees=",trees.get_child_count()," bushes=",bushes.get_child_count())
 plant_root.free()

func meshes(n:Node3D,t:Transform3D,out:Array):
 var next=t*n.transform
 if n is MeshInstance3D and n.mesh!=null:out.append([n.mesh,next,n.name])
 for c in n.get_children():
  if c is Node3D:meshes(c,next,out)

func append_transform(data:PackedFloat32Array,t:Transform3D):
 data.append_array(PackedFloat32Array([t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x,t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y,t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z]))

func add_canopies(parent:Node3D,owner:Node):
 var by_scene={}
 for entry in canopy_instances:
  var scene:PackedScene=entry[0]
  if not by_scene.has(scene):by_scene[scene]=[]
  by_scene[scene].append(entry[1])
 var index=0
 for scene in by_scene:
  var temp=scene.instantiate();var found=[];meshes(temp,Transform3D.IDENTITY,found)
  for item in found:
   if item[2]!="Leaves":continue
   var foliage:Mesh=item[0].duplicate()
   for surface in foliage.get_surface_count():
    var original=foliage.surface_get_material(surface)
    if original is BaseMaterial3D:
     var leaf_material=original.duplicate();leaf_material.cull_mode=BaseMaterial3D.CULL_DISABLED;leaf_material.alpha_scissor_threshold=0.25
     foliage.surface_set_material(surface,leaf_material)
   var transforms:Array=by_scene[scene]
   var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=foliage;mm.instance_count=transforms.size()*3
   var data=PackedFloat32Array()
   for i in transforms.size():
    for j in 3:
     append_transform(data,transforms[i]*Transform3D(Basis(Vector3.UP,TAU*j/3.0),Vector3.ZERO)*item[1])
   mm.buffer=data
   var node=MultiMeshInstance3D.new();node.name="FullAutumnCanopies_%d"%index;index+=1;parent.add_child(node);node.owner=owner;node.multimesh=mm;node.custom_aabb=AABB(Vector3(-180,-10,-160),Vector3(360,60,320));node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  temp.free()

func add_multimesh(parent:Node3D,source:PackedScene,count:int,woodland:bool):
 var instance=source.instantiate();var found=[];meshes(instance,Transform3D.IDENTITY,found)
 var transforms:Array[Transform3D]=[]
 for i in count:
  var p=Vector2(rng.randf_range(-151,151),rng.randf_range(-131,131))
  if woodland and reserved(p,0.5):continue
  if not woodland and (near_route(p,0.0) or pond_radius(p)<1.02):continue
  if woodland and occupied.size()>0:
   p=occupied[rng.randi_range(0,occupied.size()-1)]+Vector2(rng.randf_range(-8,8),rng.randf_range(-8,8))
   if reserved(p,0.5):continue
  var s=rng.randf_range(1.0,1.8) if p.distance_to(Vector2(-122,98))<38 else rng.randf_range(1.4,2.8) * (1.25 if p.x>25 and p.y< -20 else 1.0)
  transforms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*s),Vector3(p.x,height_at(p),p.y)))
 for j in found.size():
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=found[j][0];mm.instance_count=transforms.size()
  var data=PackedFloat32Array()
  for i in transforms.size():append_transform(data,transforms[i]*found[j][1])
  mm.buffer=data
  var node=MultiMeshInstance3D.new();node.name=("Fern" if woodland else "Grass")+str(j);parent.add_child(node);node.owner=plant_root;node.multimesh=mm;node.custom_aabb=AABB(Vector3(-180,-10,-160),Vector3(360,40,320))
 instance.free()

func add_reeds(parent:Node3D):
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var leafmat=StandardMaterial3D.new();leafmat.albedo_color=Color(0.31,0.32,0.13);leafmat.cull_mode=BaseMaterial3D.CULL_DISABLED;leafmat.roughness=1.0;st.set_material(leafmat)
 for j in 5:
  var angle=TAU*j/5.0;var side=Vector3(cos(angle),0,sin(angle))*0.09;var tip=Vector3(cos(angle)*0.3,1.15+0.15*j,sin(angle)*0.3)
  for v in [-side,side,tip]:st.add_vertex(v)
 st.generate_normals();var mesh=st.commit()
 var headmat=StandardMaterial3D.new();headmat.albedo_color=Color(0.25,0.17,0.08);headmat.cull_mode=BaseMaterial3D.CULL_DISABLED
 st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(headmat)
 for j in 3:
  var angle=TAU*j/3.0;var side=Vector3(cos(angle),0,sin(angle))*0.07
  for v in [Vector3(0,1.2,0)-side,Vector3(0,1.2,0)+side,Vector3(0,1.65,0)+side,Vector3(0,1.2,0)-side,Vector3(0,1.65,0)+side,Vector3(0,1.65,0)-side]:st.add_vertex(v)
 st.generate_normals();st.commit(mesh)
 var transforms:Array=[]
 for i in 900:
  var a=rng.randf_range(0,TAU);var radius=rng.randf_range(0.96,1.12);var wobble=1.0+0.08*sin(3*a+0.6)+0.05*sin(5*a-1.0)
  var p=Vector2(72,-55)+Vector2(cos(a)*21,sin(a)*16)*radius*wobble
  if near_route(p,1.1):continue
  var scale_value=rng.randf_range(0.8,1.5)
  transforms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*scale_value),Vector3(p.x,height_at(p),p.y)))
 var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=transforms.size();var data=PackedFloat32Array()
 for t in transforms:append_transform(data,t)
 mm.buffer=data
 var node=MultiMeshInstance3D.new();node.name="PondReeds";parent.add_child(node);node.owner=plant_root;node.multimesh=mm;node.custom_aabb=AABB(Vector3(40,-5,-85),Vector3(64,10,60))

func add_ground_leaf_assets(parent:Node3D):
 var source=load(VEG+"Trees/GoldenBirch.tscn").instantiate();var found=[];meshes(source,Transform3D.IDENTITY,found)
 for item in found:
  if item[2]!="FallenLeaves":continue
  var mesh:Mesh=item[0].duplicate()
  for surface in mesh.get_surface_count():
   var original=mesh.surface_get_material(surface)
   if original is BaseMaterial3D:
    var mat=original.duplicate();mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mesh.surface_set_material(surface,mat)
  var transforms:Array=[]
  for i in 2200:
   var p:Vector2
   if i%3==0:
    var r=routes[rng.randi_range(0,routes.size()-1)];var pts:PackedVector2Array=r.points;var k=rng.randi_range(0,pts.size()-2);var tangent=(pts[k+1]-pts[k]).normalized();var side=Vector2(-tangent.y,tangent.x)
    p=pts[k]+side*(float(r.width)*0.5+rng.randf_range(1.0,3.5))*(1 if rng.randf()<0.5 else -1)
   else:p=occupied[rng.randi_range(0,occupied.size()-1)]+Vector2(rng.randf_range(-8,8),rng.randf_range(-8,8))
   if abs(p.x)>158 or abs(p.y)>138 or pond_radius(p)<1.03:continue
   var sc=rng.randf_range(0.65,1.4)
   transforms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*sc),Vector3(p.x,height_at(p)+0.02,p.y))*item[1])
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=transforms.size();var data=PackedFloat32Array()
  for t in transforms:append_transform(data,t)
  mm.buffer=data
  var node=MultiMeshInstance3D.new();node.name="ImportedBirchLeafCarpet";parent.add_child(node);node.owner=plant_root;node.multimesh=mm;node.custom_aabb=AABB(Vector3(-180,-10,-160),Vector3(360,40,320));node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 source.free()

func add_leaf_patches(parent:Node3D):
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for p in [Vector3(-0.15,0,0),Vector3(0,0,0.3),Vector3(0.15,0,0),Vector3(-0.15,0,0),Vector3(0,-0.005,-0.3),Vector3(0.15,0,0)]:st.add_vertex(p)
 st.generate_normals();var mesh=st.commit();var mat=StandardMaterial3D.new();mat.albedo_color=Color(0.61,0.35,0.13);mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mesh.surface_set_material(0,mat)
 var tr:Array[Transform3D]=[]
 for i in 16000:
  if occupied.is_empty():break
  var p=occupied[rng.randi_range(0,occupied.size()-1)]+Vector2(rng.randf_range(-8,8),rng.randf_range(-8,8))
  if reserved(p,0.5):continue
  var s=rng.randf_range(0.5,1.6);tr.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*s),Vector3(p.x,height_at(p)+0.035,p.y)))
 var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=mesh;mm.instance_count=tr.size()
 var data=PackedFloat32Array()
 for t in tr:
  append_transform(data,t)
  var col=Color.from_hsv(rng.randf_range(0.055,0.14),rng.randf_range(0.55,0.85),rng.randf_range(0.35,0.75))
  data.append_array(PackedFloat32Array([col.r,col.g,col.b,col.a]))
 mm.buffer=data
 var node=MultiMeshInstance3D.new();node.name="AutumnLeafLitter";parent.add_child(node);node.owner=plant_root;node.multimesh=mm;node.custom_aabb=AABB(Vector3(-180,-10,-160),Vector3(360,40,320))

func add_benches(parent:Node3D):
 var scene=load("res://Scenes/Environment/Park/Furniture/CastIronBench.tscn")
 for item in [[-103,78,0.5],[-116,45,1.0],[-94,26,0.0],[-50,49,0.3],[-80,113,0.0],[-115,8,1.0],[-16,31,0.5],[39,-2,1.5],[-36,-34,0.2],[47,-58,1.5],[83,-82,0.0],[102,-57,1.5],[106,-7,1.3],[49,61,0.1],[89,61,0.8],[130,77,0.8]]:
  var p=Vector2(item[0],item[1]);var obj=scene.instantiate();obj.name="Bench_%02d"%parent.get_child_count();parent.add_child(obj);obj.owner=environment;obj.position=Vector3(p.x,height_at(p),p.y);obj.rotation.y=item[2]

func add_oak(parent:Node3D):
 var scene=load(VEG+"Trees/ScarletOak.tscn");var obj=place(scene,parent,"OldOak",Vector2(62,42),3.8,environment);obj.rotation.y=0.7
 canopy_instances.clear();canopy_instances.append([scene,obj.transform]);add_canopies(parent,environment)

