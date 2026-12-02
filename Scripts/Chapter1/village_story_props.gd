extends Node
func build(chapter: Node, tracks: Node3D):
	var pole := MeshInstance3D.new()
	pole.name = "OBJ_BentCrashPole"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.08
	cylinder.bottom_radius = 0.11
	cylinder.height = 2.8
	pole.mesh = cylinder
	chapter.add_child(pole)
	pole.global_position = tracks.global_position + Vector3(2,1.2,1.5)
	pole.rotation.z = -0.55
	var gate := chapter.find_child("BLK_NeighborGate",true,false)
	var visual := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = gate.get_node("CollisionShape3D").shape.size
	visual.mesh = box
	gate.add_child(visual)
	var dark := Node3D.new()
	dark.name = "OBJ_DistantQuietSilhouette"
	dark.set_script(preload("res://Scripts/CatVision/cat_vision_object.gd"))
	chapter.add_child(dark)
	dark.global_position = chapter.find_child("M_RoadEnd",true,false).global_position + Vector3(0,0,-45)
	var shadow := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 3.0
	capsule.height = 25.0
	shadow.mesh = capsule
	shadow.position.y = 12.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("070811")
	shadow.material_override = material
	dark.add_child(shadow)
func trail(chapter: Node, route_id: String):
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Scripts/Chapter1/village_routes.json"))
	if not data.has(route_id): return
	var path := Node3D.new()
	path.name = "AuraPath_" + route_id
	path.set_script(preload("res://Scripts/CatVision/cat_vision_object.gd"))
	chapter.add_child(path)
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.15
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("64b9ef")
	material.emission_enabled = true
	material.emission = Color("438ac4")
	for index in range(0,data[route_id].size(),4):
		var coordinates: Array = data[route_id][index]
		var dot := MeshInstance3D.new()
		dot.mesh = sphere
		dot.material_override = material
		path.add_child(dot)
		dot.global_position = Vector3(coordinates[0],0.15,coordinates[2])
