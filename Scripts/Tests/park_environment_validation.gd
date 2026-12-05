extends SceneTree
var park
func _initialize(): call_deferred("check")
func check():
 park=Node3D.new();park.name="Park";root.add_child(park)
 var env=load("res://Scenes/Environment/Park/ParkLandscape.tscn").instantiate();env.name="Environment";park.add_child(env)
 var plants=load("res://Scenes/Environment/Park/ParkPlanting.tscn").instantiate();plants.name="Planting";park.add_child(plants)
 await physics_frame
 await physics_frame
 var space=park.get_world_3d().direct_space_state
 var paths=park.get_node("Environment/Paths")
 var shape=SphereShape3D.new();shape.radius=0.4
 var samples=0;var blockers=[];var no_ground=[];var max_step=0.0
 var route_points=[]
 for path in paths.get_children():
  var verts=path.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  var last:Vector3
  var centers=[]
  for v in range(0,verts.size(),18):
   var pos=(verts[v+6]+verts[v+8])*0.5
   centers.append(Vector2(pos.x,pos.z))
   if v>0:max_step=maxf(max_step,abs(pos.y-last.y)/maxf(Vector2(pos.x-last.x,pos.z-last.z).length(),0.01))
   last=pos
   if v%90!=0:continue
   samples+=1
   var ray=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*3,pos-Vector3.UP*5,1)
   var hit=space.intersect_ray(ray)
   if hit.is_empty():
    ray=PhysicsRayQueryParameters3D.create(pos+Vector3(0.031,3,0.047),pos+Vector3(0.031,-5,0.047),1)
    hit=space.intersect_ray(ray)
    if hit.is_empty():no_ground.append([path.name,pos])
   var query=PhysicsShapeQueryParameters3D.new();query.shape=shape;query.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*0.65);query.collision_mask=1
   for result in space.intersect_shape(query,8):
    var body=result.collider
    if body.name!="TerrainCollision":blockers.append([path.name,pos,body.get_path()])
  route_points.append(centers)
 var reached={0:true};var changed=true
 while changed:
  changed=false
  for i in route_points.size():
   if reached.has(i):continue
   for j in reached.keys():
    var joins=false
    for a in route_points[i]:
     for b in route_points[j]:
      if a.distance_squared_to(b)<6.25:joins=true;break
     if joins:break
    if joins:reached[i]=true;changed=true;break
 print("ROUTE_CONNECTIVITY ",reached.size(),"/",route_points.size())
 print("PATH_CHECK samples=",samples," max_gradient=",max_step," ground_missing=",no_ground.size()," obstacles=",blockers.size())
 for b in blockers.slice(0,20):print("BLOCK ",b)
 for b in no_ground.slice(0,10):print("NO_GROUND ",b)
 print("COUNTS paths=",paths.get_child_count()," trees=",park.get_node("Planting/Vegetation/Trees").get_child_count()," bushes=",park.get_node("Planting/Vegetation/Bushes").get_child_count()," grass_meshes=",park.get_node("Planting/Vegetation/Grass").get_child_count()," benches=",park.get_node("Environment/Props/Benches").get_child_count())
 park.queue_free();quit(1 if no_ground.size()>0 or blockers.size()>0 or reached.size()!=route_points.size() or max_step>0.3 else 0)
