extends RefCounted

## Geometry for the station bake. Coordinates are in metres, colours in sRGB.
enum { PLAIN, STONE, TILE, WOOD, STEEL, FABRIC }

var surface := SurfaceTool.new()
var cube := BoxMesh.new()
var round_box := BoxMesh.new()
var ball := SphereMesh.new()
var tube := CylinderMesh.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	round_box.subdivide_width = 2
	round_box.subdivide_height = 2
	round_box.subdivide_depth = 2
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 18
	ball.rings = 10
	tube.radial_segments = 16
	tube.rings = 0

func _append(primitive: PrimitiveMesh, center: Vector3, size: Vector3, paint: String,
		finish: int, glow: float, basis: Basis, bevel := 0.0) -> void:
	var arrays := primitive.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var inner := size * 0.5 - Vector3.ONE * bevel
	for i in points.size():
		var p := points[i] * size
		var n := normals[i]
		if bevel > 0.0:
			var core := p.clamp(-inner, inner)
			n = (p - core).normalized()
			p = core + n * bevel
		else:
			n = (n / size).normalized()
		points[i] = center + basis * p
		normals[i] = basis * n
	surface.set_color(Color(paint))
	surface.set_uv(Vector2(glow, finish))
	for i in indices:
		surface.set_normal(normals[i])
		surface.add_vertex(points[i])

func box(x: float, y: float, z: float, w: float, h: float, d: float, color: String,
		finish := PLAIN, bevel := 0.0, glow := 0.0, angle := 0.0) -> void:
	var mesh := round_box if bevel > 0 else cube
	_append(mesh, Vector3(x,y,z), Vector3(w,h,d), color, finish, glow, Basis(Vector3.BACK,angle), bevel)

func oval(center: Vector3, radii: Vector3, color: String, glow := 0.0, tilt := 0.0) -> void:
	_append(ball,center,radii,color,PLAIN,glow,Basis(Vector3.BACK,tilt))

func rod(a: Vector3, b: Vector3, radius: float, color: String, taper := 1.0, glow := 0.0) -> void:
	tube.top_radius = radius * taper
	tube.bottom_radius = radius
	tube.height = a.distance_to(b)
	var finish := FABRIC if color in ["7f5841","26374b"] else STEEL
	_append(tube,(a+b)*.5,Vector3.ONE,color,finish,glow,Basis(Quaternion(Vector3.UP,(b-a).normalized())))

func finish() -> ArrayMesh:
	surface.index()
	var mesh := surface.commit()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh
