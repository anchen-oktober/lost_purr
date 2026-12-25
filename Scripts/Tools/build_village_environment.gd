extends SceneTree
## Bake the Village terrain, masks and planting from the existing level layout.
## godot --headless --path . --script res://Scripts/Tools/build_village_environment.gd
## Use --placement-report with an ungraded --source-layout scene to export
## the local transforms needed to fit existing props after changing the relief.

const OUTPUT := "res://Scenes/Environment/Village/"
const SHARED := "res://Scenes/Environment/Shared/"
const TEXTURES := "res://Art/3D/Environment/Shared/Textures/"
const MIN_COORD := -256
const SPAN := 512
const SIDE := SPAN + 1
const CHUNK := 64
const MASK_SIZE := 1024
const CELL := 12.0

# Outlines traced from the height reference. The axes intersect at (757, 317),
# and the north-south lanes at x = -88.6, 62.4 and 162.3 set the image scale.
const NORTH := [Vector2(197, -25), Vector2(380, -163), Vector2(955, -187),
	Vector2(1400, -51), Vector2(1361, 238), Vector2(1270, 272), Vector2(1041, 273),
	Vector2(916, 277), Vector2(758, 279), Vector2(578, 275), Vector2(536, 284),
	Vector2(499, 314), Vector2(477, 337), Vector2(469, 375), Vector2(443, 395),
	Vector2(435, 461), Vector2(397, 479), Vector2(365, 479), Vector2(349, 409),
	Vector2(326, 360), Vector2(266, 341), Vector2(222, 302), Vector2(197, 241),
	Vector2(182, 151), Vector2(186, 46)]
const WEST := [Vector2(188, 349), Vector2(247, 343), Vector2(302, 348),
	Vector2(338, 372), Vector2(346, 405), Vector2(362, 440), Vector2(363, 480),
	Vector2(342, 518), Vector2(330, 572), Vector2(296, 591), Vector2(241, 590),
	Vector2(193, 582), Vector2(155, 563), Vector2(135, 524), Vector2(127, 470),
	Vector2(137, 422), Vector2(160, 373)]
const EAST := [Vector2(1043, 624), Vector2(1047, 575), Vector2(1066, 533),
	Vector2(1100, 504), Vector2(1144, 491), Vector2(1187, 479), Vector2(1204, 457),
	Vector2(1213, 388), Vector2(1238, 345), Vector2(1284, 332), Vector2(1345, 348),
	Vector2(1383, 416), Vector2(1396, 495), Vector2(1367, 621), Vector2(1306, 705),
	Vector2(1231, 728), Vector2(1184, 739), Vector2(1117, 736), Vector2(1074, 720),
	Vector2(1047, 691)]
const HILL_PATH := [Vector2(98, 130), Vector2(105, 134), Vector2(112, 135),
	Vector2(119, 132), Vector2(122, 122), Vector2(123, 111), Vector2(128, 105),
	Vector2(134, 104), Vector2(142, 109), Vector2(150, 113), Vector2(156, 113)]


class Footprint:
	var center: Vector2
	var along: Vector2
	var across: Vector2
	var half_size: Vector2
	var bounds: Rect2
	var height: float
	var node: MeshInstance3D

	func _init(origin: Vector2, x_axis: Vector2, z_axis: Vector2, size: Vector2) -> void:
		center = origin
		along = x_axis.normalized()
		across = z_axis.normalized()
		half_size = size * Vector2(x_axis.length(), z_axis.length()) * 0.5
		var extent := along.abs() * half_size.x + across.abs() * half_size.y
		bounds = Rect2(center - extent, extent * 2.0)

	func distance_to(p: Vector2) -> float:
		var offset := p - center
		var q := Vector2(absf(offset.dot(along)), absf(offset.dot(across))) - half_size
		return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0)


var rng := RandomNumberGenerator.new()
var outline_noise := FastNoiseLite.new()
var ground_noise := FastNoiseLite.new()
var level: Node3D
var houses: Array[Footprint] = []
var fences: Array[Footprint] = []
var garages: Array[Footprint] = []
var terrace_rows: Dictionary = {}
var lamp_positions: Array[Vector2] = []
var vegetation_clearance: Dictionary = {}
var path_clearance: Dictionary = {}
var north_outline: PackedVector2Array
var west_outline: PackedVector2Array
var east_outline: PackedVector2Array
var hill_distances := PackedFloat32Array([0.0])
var hill_path_start := 0.0
var hill_path_end := 0.0
var heights := PackedFloat32Array()
var land_use: Image
var planted_trees: Array[Vector2] = []
var planting: Node3D
var crowns: Dictionary = {}
var bake_failed := false


func _initialize() -> void:
	build.call_deferred()


func build() -> void:
	rng.seed = 715824
	outline_noise.seed = 438
	outline_noise.frequency = 0.025
	ground_noise.seed = 1319
	ground_noise.frequency = 0.09
	north_outline = world_outline(NORTH)
	west_outline = world_outline(WEST)
	east_outline = world_outline(EAST)
	for i in HILL_PATH.size() - 1:
		hill_distances.append(hill_distances[-1] + HILL_PATH[i].distance_to(HILL_PATH[i + 1]))
	hill_path_start = relief(HILL_PATH[0])
	hill_path_end = relief(HILL_PATH[-1])
	var layout_path := "res://Scenes/Levels/Village.tscn"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--source-layout="):
			layout_path = argument.trim_prefix("--source-layout=")
	var layout := load(layout_path) as PackedScene
	if layout == null:
		printerr("Cannot read Village layout: ", layout_path)
		quit(1)
		return
	level = layout.instantiate()
	collect_layout()
	bake_heights()
	bake_planting()
	land_use.generate_mipmaps()
	var mask := ImageTexture.create_from_image(land_use)
	save_resource(mask, "VillageLandUse.res")
	var material := make_ground_material(mask)
	bake_terrain(material)
	bake_facade_texture()
	save_scene(planting, "VillageVegetation.scn")
	if "--placement-report" in OS.get_cmdline_user_args():
		write_placement_report()
	if not bake_failed:
		print("VILLAGE_ENVIRONMENT_BAKED trees=", planted_trees.size(), " terrain=", SIDE, "×", SIDE)
	planting.free()
	level.free()
	quit(1 if bake_failed else 0)


func world_outline(points: Array) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for point: Vector2 in points:
		outline.append((point - Vector2(757, 317)) / 2.585)
	return outline


func outline_distance(p: Vector2, outline: PackedVector2Array) -> float:
	var closest := INF
	for i in outline.size():
		var edge := Geometry2D.get_closest_point_to_segment(p, outline[i], outline[(i + 1) % outline.size()])
		closest = minf(closest, p.distance_squared_to(edge))
	return sqrt(closest) * (1.0 if Geometry2D.is_point_in_polygon(p, outline) else -1.0)


func relief(p: Vector2) -> float:
	var drift := outline_noise.get_noise_2dv(p) * 3.1
	var north := 0.0
	var west := 0.0
	var east := 0.0
	if p.y < 78.0 and p.x > -249.0:
		var d := outline_distance(p, north_outline) + drift
		north = 5.0 * smoothstep(-15.0, 16.0, d)
	if p.x < -135.0 and p.y > -7.0 and p.y < 125.0:
		var d := outline_distance(p, west_outline) + drift
		west = 12.0 * smoothstep(-12.0, 27.0, d)
		# Blend the foot of the slope into the service lane at the chase.
		var approach := Geometry2D.get_closest_point_to_segment(p, Vector2(-150, 90), Vector2(-140, 108))
		west *= smoothstep(5.0, 21.0, p.distance_to(approach))
	if p.x > 83.0 and p.y > -13.0 and p.y < 196.0:
		var d := outline_distance(p, east_outline) + drift
		east = 25.0 * smoothstep(-19.0, 44.0, d)
		# The existing road stays in a shallow cut below the wooded shoulder.
		var lane := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(103, 84), Vector2(103, 147)))
		east -= minf(east, 2.0) * 0.65 * (1.0 - smoothstep(0.0, 24.0, lane))
	var h := maxf(north, maxf(west, east))
	# Small folds on the slopes vanish at the level yards and contour targets.
	var band := 5.0 if h <= 5.0 else (12.0 if h <= 12.0 and west >= east else 25.0)
	var detail := sin(PI * clampf(h / band, 0.0, 1.0))
	return clampf(h + detail * ground_noise.get_noise_2dv(p) * 0.62, 0.0, maxf(band, h))


func bake_heights() -> void:
	var grading := {}
	for house in houses:
		house.height = relief(house.center)
		if not terrace_rows.has(house.node.get_parent().get_parent()):
			index_footprint(grading, house, 5.6)
	for row: Array in terrace_rows.values():
		var bounds: Rect2 = row[0].bounds
		for house: Footprint in row:
			bounds = bounds.merge(house.bounds)
		var pad := Footprint.new(bounds.get_center(), Vector2.RIGHT, Vector2.DOWN, bounds.size)
		pad.height = relief(pad.center)
		for house: Footprint in row:
			house.height = pad.height
		index_footprint(grading, pad, 5.6)
	heights.resize(SIDE * SIDE)
	for row in SIDE:
		for column in SIDE:
			var p := Vector2(column + MIN_COORD, row + MIN_COORD)
			var h := relief(p)
			if p.x > 82.0 and p.x < 172.0 and p.y > 88.0 and p.y < 152.0:
				h = grade_hill_path(p, h)
			var strongest := 0.0
			var weighted_height := 0.0
			var total_weight := 0.0
			for house: Footprint in grading.get(cell_at(p), []):
				var weight := 1.0 - smoothstep(0.35, 5.6, house.distance_to(p))
				strongest = maxf(weight, strongest)
				var influence := weight * weight * weight
				weighted_height += house.height * influence
				total_weight += influence
			heights[row * SIDE + column] = lerpf(h, weighted_height / total_weight, strongest) if total_weight > 0.0 else h
	smooth_hill_path_shoulders()


func grade_hill_path(p: Vector2, ungraded: float) -> float:
	var sum_height := 0.0
	var sum_weights := 0.0
	var influence := 0.0
	for i in HILL_PATH.size() - 1:
		var a: Vector2 = HILL_PATH[i]
		var b: Vector2 = HILL_PATH[i + 1]
		var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
		var weight := 1.0 - smoothstep(0.9, 15.5, p.distance_to(closest))
		var progress := hill_distances[i] + closest.distance_to(a)
		var elevation := lerpf(hill_path_start, hill_path_end, smoothstep(0.0, hill_distances[-1], progress))
		sum_height += elevation * weight * weight
		sum_weights += weight * weight
		influence = maxf(influence, weight)
	if sum_weights == 0.0:
		return ungraded
	var cut_and_fill := clampf(sum_height / sum_weights - ungraded, -3.8, 3.8)
	return ungraded + cut_and_fill * influence


func smooth_hill_path_shoulders() -> void:
	# Blend neighbouring parts of the switchback into the slope while keeping
	# the eastern summit and the streets outside the grading area intact.
	const AREA := Rect2i(86, 91, 84, 61)
	var next := heights.duplicate()
	for _pass_index in 12:
		for z in range(AREA.position.y, AREA.end.y):
			for x in range(AREA.position.x, AREA.end.x):
				var i := (z - MIN_COORD) * SIDE + x - MIN_COORD
				var edge := mini(mini(x - AREA.position.x, AREA.end.x - x), mini(z - AREA.position.y, AREA.end.y - z))
				var average := (heights[i - 1] + heights[i + 1] + heights[i - SIDE] + heights[i + SIDE]) * 0.25
				next[i] = lerpf(heights[i], average, 0.45 * smoothstep(0.0, 7.0, edge))
		var previous := heights
		heights = next
		next = previous


func height_at(p: Vector2) -> float:
	var grid := p - Vector2(MIN_COORD, MIN_COORD)
	var column := clampi(floori(grid.x), 0, SPAN - 1)
	var row := clampi(floori(grid.y), 0, SPAN - 1)
	var u := clampf(grid.x - column, 0.0, 1.0)
	var v := clampf(grid.y - row, 0.0, 1.0)
	var index := row * SIDE + column
	var a := heights[index]
	var b := heights[index + 1]
	var c := heights[index + SIDE]
	var d := heights[index + SIDE + 1]
	return a + u * (b - a) + v * (c - a) if u + v <= 1.0 else d + (1.0 - u) * (c - d) + (1.0 - v) * (b - d)


func build_mesh(start: Vector2i) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for z in CHUNK + 1:
		for x in CHUNK + 1:
			var p := Vector2(start + Vector2i(x, z))
			var h := height_at(p)
			var dx := (height_at(p + Vector2.RIGHT) - height_at(p + Vector2.LEFT)) * 0.5
			var dz := (height_at(p + Vector2.DOWN) - height_at(p + Vector2.UP)) * 0.5
			var n := Vector3(-dx, 1.0, -dz).normalized()
			var t := Vector3(1.0, dx, 0.0).normalized()
			var noise := outline_noise.get_noise_2dv(p)
			var dryness := clampf(0.13 + noise * 0.53 + h * 0.025, 0.0, 1.0)
			var litter := clampf(0.14 + noise * 0.46 + smoothstep(8.0, 21.0, h) * 0.43, 0.0, 0.75)
			var wet := clampf((ground_noise.get_noise_2dv(p) - 0.09) * 0.73, 0.0, 0.5)
			wet *= 1.0 - smoothstep(0.1, 4.0, h)
			vertices.append(Vector3(x, h, z))
			normals.append(n)
			tangents.append_array([t.x, t.y, t.z, -1.0])
			uv.append(p * 0.42)
			colors.append(Color(dryness, litter, wet))
	for z in CHUNK:
		for x in CHUNK:
			var a := z * (CHUNK + 1) + x
			var b := a + 1
			var c := a + CHUNK + 1
			indices.append_array([a, b, c, b, c + 1, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func bake_terrain(material: ShaderMaterial) -> void:
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	for z in range(MIN_COORD, MIN_COORD + SPAN, CHUNK):
		for x in range(MIN_COORD, MIN_COORD + SPAN, CHUNK):
			var patch := MeshInstance3D.new()
			patch.name = "Ground_%02d_%02d" % [(x - MIN_COORD) / CHUNK, (z - MIN_COORD) / CHUNK]
			patch.position = Vector3(x, 0, z)
			patch.mesh = build_mesh(Vector2i(x, z))
			patch.material_override = material
			add_owned(terrain, patch, terrain)
	add_crosswalk(terrain)
	save_scene(terrain, "VillageTerrain.scn")
	terrain.free()
	var collision := HeightMapShape3D.new()
	collision.map_width = SIDE
	collision.map_depth = SIDE
	collision.map_data = heights
	save_resource(collision, "VillageHeight.res")


func add_crosswalk(terrain: Node3D) -> void:
	var markings := SurfaceTool.new()
	markings.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint_material := StandardMaterial3D.new()
	paint_material.albedo_color = Color("c8baa1")
	paint_material.albedo_texture = load(TEXTURES + "worn_asphalt/worn_asphalt_rough_1k.jpg")
	paint_material.uv1_triplanar = true
	paint_material.roughness = 0.95
	markings.set_material(paint_material)
	for lane: Vector2 in [Vector2(-57.5, -52.75), Vector2(-51.2, -45.55)]:
		for stripe in range(-3, 4):
			var z := 99.39 + stripe * 0.48
			var corners := [Vector2(lane.x, z - 0.11), Vector2(lane.y, z - 0.11),
				Vector2(lane.x, z + 0.11), Vector2(lane.y, z + 0.11)]
			for i in [0, 1, 2, 1, 3, 2]:
				var p: Vector2 = corners[i]
				markings.set_normal(Vector3.UP)
				markings.add_vertex(Vector3(p.x, height_at(p) + 0.016, p.y))
	var crosswalk := MeshInstance3D.new()
	crosswalk.name = "CrosswalkMarkings"
	crosswalk.mesh = markings.commit()
	crosswalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_owned(terrain, crosswalk, terrain)


func make_ground_material(mask: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(OUTPUT + "village_ground.gdshader")
	var textures := {
		"forest_floor": "forest_floor/forest_floor_diff_1k.jpg",
		"leaf_litter": "leaves_forest_ground/leaves_forest_ground_diff_1k.jpg",
		"stony_soil": "stony_dirt_path/stony_dirt_path_albedo_roughness.png",
		"gravel": "gravel_floor/gravel_floor_diff_1k.jpg",
		"asphalt": "worn_asphalt/worn_asphalt_diff_1k.jpg",
		"soil_normal": "stony_dirt_path/stony_dirt_path_nor_gl_1k.jpg",
		"asphalt_normal": "worn_asphalt/worn_asphalt_nor_gl_1k.jpg",
	}
	for parameter: String in textures:
		material.set_shader_parameter(parameter, load(TEXTURES + textures[parameter]))
	material.set_shader_parameter("surface_mask", mask)
	save_resource(material, "VillageGround.tres")
	return material


func bake_facade_texture() -> void:
	# BoxMesh uses three columns and two rows for its six faces.
	const FACE := 128
	var atlas := Image.create_empty(3 * FACE, 2 * FACE, false, Image.FORMAT_RGBA8)
	for y in atlas.get_height():
		for x in atlas.get_width():
			var plaster := 0.88 + 0.067 * ground_noise.get_noise_2d(x * 3.3, y * 1.8)
			plaster -= 0.13 * smoothstep(107.0, FACE, y % FACE)
			atlas.set_pixel(x, y, Color(plaster, plaster * 0.97, plaster * 0.9))
	for face: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)]:
		for offset in [33, 95]:
			var center := face * FACE + Vector2i(offset, 56)
			atlas.fill_rect(Rect2i(center + Vector2i(-12, -22), Vector2i(25, 49)), Color("50453a"))
			atlas.fill_rect(Rect2i(center + Vector2i(-10, -20), Vector2i(21, 44)), Color("c5a786"))
			for row in 40:
				var pane := Color("b38c56").lerp(Color("624b39"), float(row) / 40.0)
				atlas.fill_rect(Rect2i(center + Vector2i(-8, row - 18), Vector2i(17, 1)), pane)
			atlas.fill_rect(Rect2i(center + Vector2i(0, -19), Vector2i(2, 42)), Color("bba080"))
			atlas.fill_rect(Rect2i(center + Vector2i(-9, 0), Vector2i(19, 2)), Color("bba080"))
			atlas.fill_rect(Rect2i(center + Vector2i(-13, 24), Vector2i(27, 4)), Color("75624d"))
	atlas.generate_mipmaps()
	save_resource(ImageTexture.create_from_image(atlas), "VillagePlaster.res")


func layout_transform(node: Node3D) -> Transform3D:
	var world := node.transform
	var parent := node.get_parent() as Node3D
	while parent != null:
		world = parent.transform * world
		parent = parent.get_parent() as Node3D
	return world


func footprint(mesh: MeshInstance3D) -> Footprint:
	var world := layout_transform(mesh)
	var aabb := mesh.get_aabb()
	var center := world * aabb.get_center()
	var shape := Footprint.new(Vector2(center.x, center.z), xz(world.basis.x), xz(world.basis.z),
		Vector2(aabb.size.x, aabb.size.z))
	shape.node = mesh
	return shape


func xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func cell_at(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())


func index_footprint(index: Dictionary, shape: Footprint, margin: float) -> void:
	var region := shape.bounds.grow(margin)
	var first := cell_at(region.position)
	var last := cell_at(region.end)
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, z)
			if not index.has(key):
				index[key] = []
			index[key].append(shape)


func collect_layout() -> void:
	land_use = Image.create_empty(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_RGBA8)
	land_use.fill(Color(0, 0, 0, 0))
	for parent_path in ["Blockout/Semi_detached", "Blockout/Terraced"]:
		for mesh: MeshInstance3D in level.get_node(parent_path).find_children("1st_floor", "MeshInstance3D"):
			var shape := footprint(mesh)
			houses.append(shape)
			if parent_path == "Blockout/Terraced":
				var terrace := mesh.get_parent().get_parent()
				if not terrace_rows.has(terrace):
					terrace_rows[terrace] = []
				terrace_rows[terrace].append(shape)
			index_footprint(vegetation_clearance, shape, 5.0)
			paint(shape, 2, 2.9, 0.73)
	for mesh: MeshInstance3D in level.get_node("Blockout/Semi_detached").find_children("garage_*", "MeshInstance3D"):
		var shape := footprint(mesh)
		garages.append(shape)
		index_footprint(vegetation_clearance, shape, 4.0)
		paint(shape, 2, 1.75, 0.68)
	for parent_path in ["Blockout/Fence_Semi_detached", "Blockout/Fence_Terraced"]:
		for mesh: MeshInstance3D in level.get_node(parent_path).find_children("*", "MeshInstance3D"):
			var shape := footprint(mesh)
			fences.append(shape)
			index_footprint(vegetation_clearance, shape, 5.0)
			paint(shape, 3, 1.35, 0.39)
	for node: Node3D in level.get_node("Village/StreetLamps").get_children():
		if node.visible:
			lamp_positions.append(xz(layout_transform(node).origin))
	for node: Node3D in level.get_node("Village/Trees").get_children():
		planted_trees.append(xz(layout_transform(node).origin))
	for mesh: MeshInstance3D in level.get_node("Blockout/Road/roadway").get_children():
		var shape := footprint(mesh)
		var short_side := minf(shape.half_size.x, shape.half_size.y) * 2.0
		if mesh.mesh is CylinderMesh:
			var material_channel := 1
			var radius := minf(shape.half_size.x, shape.half_size.y)
			paint(shape, material_channel, 0.65, 1.0, radius)
		else:
			paint(shape, 0 if short_side > 4.3 else 1, 0.78, 1.0)
		paint(shape, 3, 1.6, 0.26)
		index_footprint(vegetation_clearance, shape, 5.0)
	for mesh: MeshInstance3D in level.get_node("Blockout/Road/sidewalk").get_children():
		var shape := footprint(mesh)
		paint(shape, 1, 0.48, 0.94)
		index_footprint(vegetation_clearance, shape, 4.0)
	for mesh: MeshInstance3D in level.get_node("Blockout/Environment/Field").get_children():
		paint(footprint(mesh), 2, 0.4, 0.98)

	# Use the actual car lane endpoints for the crossing pavement and protect
	# the serialized chapter route from the trunks and tall undergrowth.
	var crossing := Footprint.new(Vector2(-51.5, 99.39), Vector2.RIGHT, Vector2.DOWN, Vector2(13, 28))
	paint(crossing, 0, 0.7, 1.0)
	index_footprint(vegetation_clearance, crossing, 5.0)
	var routes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Scripts/Chapter1/village_routes.json"))
	for route: Array in routes.values():
		for i in range(0, route.size(), 4):
			var point := Vector2(route[i][0], route[i][2])
			var corridor := Footprint.new(point, Vector2.RIGHT, Vector2.DOWN, Vector2(4.4, 4.4))
			index_footprint(path_clearance, corridor, 4.0)
	for i in HILL_PATH.size() - 1:
		var a: Vector2 = HILL_PATH[i]
		var b: Vector2 = HILL_PATH[i + 1]
		var axis := (b - a).normalized()
		var path := Footprint.new(a.lerp(b, 0.5), axis, axis.orthogonal(), Vector2(a.distance_to(b) + 1.2, 1.5))
		paint(path, 2, 0.8, 0.92)
		paint(path, 1, 0.45, 0.49)
		index_footprint(vegetation_clearance, path, 5.0)


func paint(shape: Footprint, channel: int, feather: float, amount: float, radius := 0.0) -> void:
	const PIXELS_PER_METRE := float(MASK_SIZE) / SPAN
	var region := shape.bounds.grow(feather + 0.5)
	var first := Vector2i(((region.position - Vector2.ONE * MIN_COORD) * PIXELS_PER_METRE).floor()).max(Vector2i.ZERO)
	var last := Vector2i(((region.end - Vector2.ONE * MIN_COORD) * PIXELS_PER_METRE).ceil()).min(Vector2i.ONE * MASK_SIZE)
	for y in range(first.y, last.y):
		for x in range(first.x, last.x):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / PIXELS_PER_METRE + Vector2.ONE * MIN_COORD
			var distance := p.distance_to(shape.center) - radius if radius > 0.0 else shape.distance_to(p)
			var strength := amount
			if radius > 0.0 and channel == 3:
				var grain := ground_noise.get_noise_2d(p.x * 4.3, p.y * 4.3)
				distance += grain * 0.96
				strength *= 0.74 + 0.36 * grain
			var value := strength * (1.0 - smoothstep(-feather * 0.35, feather, distance))
			var pixel := land_use.get_pixel(x, y)
			if value > pixel[channel]:
				pixel[channel] = value
				land_use.set_pixel(x, y, pixel)


func add_owned(parent: Node, child: Node, scene_root: Node) -> void:
	parent.add_child(child)
	child.owner = scene_root


func group(parent: Node3D, label: String, scene_root: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = label
	add_owned(parent, node, scene_root)
	return node


func save_resource(resource: Resource, filename: String) -> void:
	var path := OUTPUT + filename
	var result := ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		printerr("Could not save ", path, ": ", error_string(result))
		bake_failed = true
		return
	resource.take_over_path(path)


func save_scene(node: Node, filename: String) -> void:
	var scene := PackedScene.new()
	if scene.pack(node) != OK:
		printerr("Could not pack ", filename)
		bake_failed = true
		return
	save_resource(scene, filename)


func bake_planting() -> void:
	planting = Node3D.new()
	planting.name = "Vegetation"
	var trees := group(planting, "Trees", planting)
	var bushes := group(planting, "Bushes", planting)
	var grass := group(planting, "Grass", planting)
	var details := group(planting, "GroundDetails", planting)
	var orchard := group(trees, "GardensAndStreetTrees", planting)
	var woodland := group(trees, "WoodedSlopes", planting)
	var deciduous: Array[PackedScene] = [
		asset("Vegetation/Trees/AutumnSweetgum"),
		asset("Vegetation/Trees/GoldenBirch"),
		asset("Vegetation/Trees/ScarletOak"),
	]
	for house in houses:
		if rng.randf() > 0.52:
			continue
		for attempt in 4:
			var side := -1.0 if attempt % 2 == 0 else 1.0
			var offset := house.across * side * (house.half_size.y + rng.randf_range(2.8, 7.2))
			offset += house.along * rng.randf_range(-3.4, 3.4)
			var p := house.center + offset
			if plant_clear(p, 1.55, 4.5) and try_tree(p, 6.0):
				var species := deciduous[0] if rng.randf() < 0.63 else deciduous[rng.randi_range(1, 2)]
				place_tree(orchard, species, p, rng.randf_range(0.59, 0.92))
				break

	var pines: Array[Transform3D] = []
	for row in range(-205, 213, 6):
		for column in range(-239, 241, 6):
			var p := Vector2(column, row) + jitter(2.6)
			var height := height_at(p)
			var east_woods := p.x > 108.0 and height > 3.5
			var west_meadow := p.x < -151.0 and p.y > 1.0 and p.y < 115.0
			var outskirts := p.x < -167.0 or p.x > 174.0 or p.y < -110.0 or p.y > 177.0
			var cluster := smoothstep(-0.21, 0.36, outline_noise.get_noise_2d(p.x - 180, p.y + 80))
			var density := 0.025 + cluster * (0.14 if outskirts else 0.045)
			if west_meadow:
				density *= 0.65
			if east_woods:
				density = lerpf(0.48, 0.98, cluster) * smoothstep(2.5, 12.0, height)
			if rng.randf() > density or not plant_clear(p, 1.8, 4.3):
				continue
			if not try_tree(p, 5.9 if east_woods else 8.2):
				continue
			if east_woods and rng.randf() < 0.47:
				pines.append(plant_transform(p, rng.randf_range(2.75, 4.7)))
				continue
			var index := rng.randi_range(0, 2)
			if index == 2 and rng.randf() < 0.62:
				index = 1
			place_tree(woodland, deciduous[index], p, rng.randf_range(0.99, 1.65))
	add_pines(woodland, pines)
	add_autumn_crowns(trees)

	var shrubs := [
		asset("Vegetation/Bushes/Hawthorn"), asset("Vegetation/Bushes/LowBrush"),
		asset("Vegetation/Bushes/ParkShrub"), asset("Vegetation/Bushes/Thicket"),
	]
	var shrub_transforms: Array[Array] = [[], [], [], []]
	var tuft_transforms: Array[Transform3D] = []
	var fern_transforms: Array[Transform3D] = []
	var stone_transforms: Array[Transform3D] = []
	var branch_transforms: Array[Transform3D] = []
	var leaves_transforms: Array[Transform3D] = []
	for center in planted_trees:
		var high := height_at(center) > 8.0
		var litter := Footprint.new(center, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE * (7.0 if high else 5.0))
		paint(litter, 3, 1.55, rng.randf_range(0.46, 0.82), litter.half_size.x)
		for sample in (9 if high else 5):
			var p := center + jitter(5.5 if high else 3.65)
			if plant_clear(p, 0.18, 0.3):
				leaves_transforms.append(plant_transform(p, rng.randf_range(0.52, 1.3), 0.025))
			if not plant_clear(p, 0.72, 2.3):
				continue
			if sample % 3 == 0:
				shrub_transforms[rng.randi_range(0, 3)].append(plant_transform(p, rng.randf_range(0.73, 1.34)))
			else:
				fern_transforms.append(plant_transform(p, rng.randf_range(0.73, 1.45)))
	for shape in fences:
		var length := maxf(shape.half_size.x, shape.half_size.y) * 2.0
		if length < 2.5 or rng.randf() > 0.31:
			continue
		var along := shape.along if shape.half_size.x > shape.half_size.y else shape.across
		var side := along.orthogonal() * (-1.0 if rng.randf() < 0.5 else 1.0)
		for step in range(ceili(length / 2.4)):
			var p := shape.center + along * (-length * 0.42 + step * 2.15) + side * rng.randf_range(1.05, 1.55)
			if plant_clear(p, 0.52, 2.2):
				shrub_transforms[0 if step % 3 == 0 else 1].append(plant_transform(p, rng.randf_range(0.65, 0.91)))
				var leaf_patch := Footprint.new(p, along, side, Vector2(1.8, 1.05))
				paint(leaf_patch, 3, 0.55, 0.64)

	for row in range(-197, 213, 3):
		for column in range(-234, 233, 3):
			var p := Vector2(column, row) + jitter(1.87)
			var h := height_at(p)
			var patch := smoothstep(-0.39, 0.35, ground_noise.get_noise_2dv(p))
			var paving := mask_at(p)
			if paving.r > 0.14 or paving.g > 0.21 or not plant_clear(p, 0.08, -1.8):
				continue
			var density := 0.74 if h > 7.0 and p.x > 100.0 else 0.55
			if rng.randf() < patch * (density if paving.b < 0.24 else 0.27):
				var count := 3 if patch > 0.69 else 1
				for sample in count:
					var tuft := p + jitter(0.9)
					if plant_clear(tuft, 0.05, -1.6):
						tuft_transforms.append(plant_transform(tuft, rng.randf_range(0.63, 1.34 if h < 8.0 else 1.89)))
			if rng.randf() < (0.033 if h > 7.0 else 0.009):
				stone_transforms.append(plant_transform(p, rng.randf_range(0.42, 1.14), -0.035))
				if h > 7.0 and rng.randf() < 0.38:
					var fallen := plant_transform(p + jitter(0.45), rng.randf_range(0.09, 0.20), 0.05)
					fallen.basis = fallen.basis.rotated(Vector3.RIGHT, 1.47)
					branch_transforms.append(fallen)

	for i in shrubs.size():
		batch_asset(bushes, ["Hawthorn", "LowBrush", "Shrub", "Thicket"][i], shrubs[i], shrub_transforms[i])
	batch_asset(grass, "Tufts", asset("Vegetation/Grass/GrassTuft"), tuft_transforms)
	batch_asset(grass, "Ferns", asset("Vegetation/Grass/WoodlandFern"), fern_transforms)
	batch_asset(details, "Stones", asset("Rocks/FieldStone"), stone_transforms)
	batch_asset(details, "FallenBranches", asset("Vegetation/Trees/WeatheredSnag"), branch_transforms)
	batch_asset(details, "FallenLeaves", deciduous[1], leaves_transforms, &"FallenLeaves")

	var mossy_rocks: Array[Transform3D] = []
	for i in 135:
		var p := Vector2(rng.randf_range(120, 241), rng.randf_range(14, 147))
		if height_at(p) > 8.0 and plant_clear(p, 1.0, 2.0):
			mossy_rocks.append(plant_transform(p, rng.randf_range(0.38, 0.82), -0.11))
	batch_asset(details, "MossyRocks", asset("Rocks/WoodlandBoulder"), mossy_rocks)
	add_garden_details(details)


func plant_clear(p: Vector2, margin: float, route_margin: float) -> bool:
	for shape: Footprint in vegetation_clearance.get(cell_at(p), []):
		if shape.distance_to(p) <= margin:
			return false
	for shape: Footprint in path_clearance.get(cell_at(p), []):
		if shape.distance_to(p) < route_margin:
			return false
	if margin > 0.8:
		for lamp in lamp_positions:
			if p.distance_squared_to(lamp) < 5.8:
				return false
	return true


func try_tree(p: Vector2, spacing: float) -> bool:
	for old in planted_trees:
		if p.distance_squared_to(old) < spacing * spacing:
			return false
	planted_trees.append(p)
	return true


func jitter(radius: float) -> Vector2:
	return Vector2.from_angle(rng.randf_range(0, TAU)) * sqrt(rng.randf()) * radius


func mask_at(p: Vector2) -> Color:
	var pixel := Vector2i((p - Vector2.ONE * MIN_COORD) * (float(MASK_SIZE) / SPAN))
	return land_use.get_pixel(pixel.x, pixel.y)


func asset(path: String) -> PackedScene:
	return load(SHARED + path + ".tscn")


func plant_transform(p: Vector2, size: float, offset := 0.0) -> Transform3D:
	var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * size)
	return Transform3D(basis, Vector3(p.x, height_at(p) + offset, p.y))


func place_tree(parent: Node3D, species: PackedScene, p: Vector2, size: float) -> void:
	var tree := species.instantiate() as Node3D
	tree.transform = plant_transform(p, size, -0.06)
	tree.name = "%s_%03d" % [tree.name, parent.get_child_count() + 1]
	add_owned(parent, tree, planting)
	if not crowns.has(species):
		crowns[species] = []
	crowns[species].append(tree.transform)


func add_autumn_crowns(parent: Node3D) -> void:
	var autumn_crowns := group(parent, "AutumnCrowns", planting)
	for species: PackedScene in crowns:
		var model := species.instantiate() as Node3D
		var leaves := model.find_child("Leaves", true, false) as MeshInstance3D
		if leaves != null:
			# Park's foliage uses multiple rotated, double-sided cards. The
			# imported cards alone are nearly invisible from the overhead camera.
			var mesh := leaves.mesh.duplicate() as Mesh
			for surface in mesh.get_surface_count():
				var material := leaves.get_active_material(surface).duplicate() as StandardMaterial3D
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
				material.alpha_scissor_threshold = 0.18
				mesh.surface_set_material(surface, material)
			var transforms: Array[Transform3D] = []
			for t: Transform3D in crowns[species]:
				for layer in 3:
					var offset := Transform3D(Basis(Vector3.UP, TAU * layer / 3.0), Vector3.ZERO)
					transforms.append(t * offset)
			batch_mesh(autumn_crowns, model.name, mesh, layout_transform(leaves), transforms, 0.0)
		model.free()


func add_garden_details(parent: Node3D) -> void:
	var yards := group(parent, "GardenDetails", planting)
	var props := [load(OUTPUT + "Props/Planter.tscn"), load(OUTPUT + "Props/FirewoodStack.tscn"),
		load(OUTPUT + "Props/Pumpkin.tscn")]
	for house in houses:
		if rng.randf() > (0.41 if house.half_size.x > 3.4 else 0.14):
			continue
		for side: float in [-1.0, 1.0]:
			var p := house.center + house.across * side * (house.half_size.y + 1.35)
			p += house.along * rng.randf_range(-0.7, 0.7) * house.half_size.x
			if not plant_clear(p, 0.58, 2.3):
				continue
			var prop := props[rng.randi_range(0, props.size() - 1)].instantiate() as Node3D
			prop.name = "%s_%03d" % [prop.name, yards.get_child_count() + 1]
			prop.transform = plant_transform(p, rng.randf_range(0.7, 0.98))
			add_owned(yards, prop, planting)
			break
	for bed_z: float in [132.75, 136.5, 142.75, 146.5]:
		for x in range(-49, -29, 2):
			if rng.randf() < 0.6:
				var p := Vector2(x, bed_z) + jitter(0.37)
				var pumpkin := props[2].instantiate() as Node3D
				pumpkin.name = "Pumpkin_%03d" % (yards.get_child_count() + 1)
				pumpkin.transform = plant_transform(p, rng.randf_range(0.55, 0.85))
				add_owned(yards, pumpkin, planting)


func add_pines(parent: Node3D, transforms: Array[Transform3D]) -> void:
	var original := level.get_node("Village/Trees/PineTree_01")
	var trunk := original.get_node("Trunk") as MeshInstance3D
	var crown := original.get_node("Crown") as MeshInstance3D
	var bark := trunk.mesh.duplicate() as Mesh
	bark.surface_set_material(0, trunk.get_active_material(0))
	batch_mesh(parent, "ConiferTrunks", bark, trunk.transform, transforms)
	var foliage := crown.mesh.duplicate() as CylinderMesh
	foliage.radial_segments = 9
	foliage.rings = 1
	var green := (crown.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	for layer in 3:
		var tier := foliage.duplicate() as CylinderMesh
		var needles := green.duplicate() as StandardMaterial3D
		needles.albedo_color = [Color("34402b"), Color("46533a"), Color("586147")][layer]
		tier.material = needles
		var width: float = [1.08, 0.78, 0.50][layer]
		var origin := Vector3(0, 0.97 + layer * 0.42, 0)
		var pose := Transform3D(Basis.from_scale(Vector3(width, 0.83, width)), origin)
		batch_mesh(parent, "ConiferCrowns%d" % (layer + 1), tier, pose, transforms)
	var body := StaticBody3D.new()
	body.name = "ConiferTrunkCollision"
	body.collision_mask = 0
	add_owned(parent, body, planting)
	for t in transforms:
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		var size := t.basis.get_scale().x
		shape.radius = 0.11 * size
		shape.height = 0.8 * size
		collider.shape = shape
		collider.position = t.origin + Vector3.UP * shape.height * 0.46
		add_owned(body, collider, planting)


func batch_asset(parent: Node3D, label: String, source: PackedScene, transforms: Array, filter := &"") -> void:
	var instance := source.instantiate() as Node3D
	for node: MeshInstance3D in instance.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or (filter != &"" and filter != node.name):
			continue
		batch_mesh(parent, label + "_" + str(node.name), node.mesh, layout_transform(node), transforms)
	instance.free()


func batch_mesh(parent: Node3D, label: String, mesh: Mesh, pose: Transform3D, transforms: Array,
		visibility_end := -1.0) -> void:
	const TILE := 36.0
	var tiles := {}
	for t: Transform3D in transforms:
		var key := Vector2i((xz(t.origin) / TILE).floor())
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(t)
	for key: Vector2i in tiles:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = tiles[key].size()
		var anchor := Vector3(key.x * TILE, 0, key.y * TILE)
		var data := PackedFloat32Array()
		var bounds := AABB()
		for t: Transform3D in tiles[key]:
			var local := t * pose
			local.origin -= anchor
			var b := local.basis
			var o := local.origin
			data.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])
			var instance_bounds := local * mesh.get_aabb()
			bounds = instance_bounds if not bounds.has_volume() else bounds.merge(instance_bounds)
		# The renderer does not backfill per-instance setters during a headless bake.
		batch.buffer = data
		var node := MultiMeshInstance3D.new()
		node.name = "%s_%d_%d" % [label, key.x, key.y]
		node.position = anchor
		node.multimesh = batch
		node.custom_aabb = bounds.grow(0.08)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if parent.name == &"AutumnCrowns":
			node.lod_bias = 8.0
		if parent.name == &"WoodedSlopes":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif not is_zero_approx(visibility_end):
			node.visibility_range_end = 68.0 if parent.name == &"Bushes" else 46.0
			node.visibility_range_end_margin = 10.0
		add_owned(parent, node, planting)


func write_placement_report() -> void:
	var changes := {}
	var building_heights := {}
	for house in houses:
		var building := house.node.get_parent()
		building_heights[building] = house.height
		record_placement(changes, building, house.height)
	for garage in garages:
		var bounds := layout_transform(garage.node) * garage.node.get_aabb()
		var low := INF
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var corner := garage.center + garage.along * (garage.half_size.x * x)
				corner += garage.across * (garage.half_size.y * z)
				low = minf(low, height_at(corner))
		var parent_offset: float = building_heights.get(garage.node.get_parent(), 0.0)
		record_placement(changes, garage.node, low - bounds.position.y - parent_offset - 0.02)
	for shape in fences:
		var node := shape.node
		var axis := shape.along if shape.half_size.x > shape.half_size.y else shape.across
		var span := maxf(shape.half_size.x, shape.half_size.y)
		var start_y := height_at(shape.center - axis * span)
		var end_y := height_at(shape.center + axis * span)
		var slope := atan2(end_y - start_y, 2.0 * span)
		var grade := end_y - start_y
		var base_height := height_at(shape.center)
		for fraction: float in [-1.0, -0.5, 0.5, 1.0]:
			var sample := height_at(shape.center + axis * span * fraction) - grade * fraction * 0.5
			base_height = minf(base_height, sample)
		var local_box := node.get_aabb()
		var bottom := local_box.get_center()
		bottom.y = local_box.position.y
		var world_y := (layout_transform(node) * bottom).y
		record_placement(changes, node, base_height - world_y - 0.015, Vector3(axis.y, 0, -axis.x), slope)
	for path in ["Village/StreetLamps", "Village/Trees", "NPCs", "Interactables", "SpawnPoints", "Portals"]:
		for node: Node3D in level.get_node(path).get_children():
			var h := height_at(xz(layout_transform(node).origin))
			record_placement(changes, node, h)
	for section: Node3D in level.get_node("Chapter1").get_children():
		for child in section.get_children():
			if child is Node3D:
				record_placement(changes, child, height_at(xz(layout_transform(child).origin)))
	for actor: Node3D in level.get_node("Interactables/qute/angry").get_children():
		if actor is SilentWatcher:
			var origin := layout_transform(actor).origin
			record_placement(changes, actor, height_at(xz(origin)) + actor.surface_offset - origin.y)
	var directory := ProjectSettings.globalize_path("res://_codex_build")
	DirAccess.make_dir_recursive_absolute(directory)
	var output := FileAccess.open(directory.path_join("village_terrain_placements.json"), FileAccess.WRITE)
	if output == null:
		bake_failed = true
		printerr("Could not write the Village placement report")
		return
	output.store_string(JSON.stringify(changes))


func record_placement(changes: Dictionary, node: Node3D, offset: float, axis := Vector3.RIGHT, slope := 0.0) -> void:
	var parent := layout_transform(node.get_parent())
	var world := parent * node.transform
	world.origin.y += offset
	world.basis = world.basis.rotated(axis, slope)
	var local := parent.affine_inverse() * world
	var all := PackedFloat32Array()
	for v: Vector3 in [local.basis.x, local.basis.y, local.basis.z, local.origin]:
		all.append_array([v.x, v.y, v.z])
	changes[str(level.get_path_to(node))] = Array(all)
