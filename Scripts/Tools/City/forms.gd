extends RefCounted

## Offline mesh authoring. Colours are sRGB swatches. UV stores lamp intensity
## and a finish index used for metric surface detail in city_surface.gdshader.
const IRON := "23303a"
const BRASS := "bd8850"
const TRIM := "d2c4a5"
const WOOD := "854230"
const SHADE := "101926"
const GOLD := "ffba61"
const GLOW := "ffe2a1"
const GLASS := "305062"
const BRICK := 1
const PAVERS := 2
const ASPHALT := 3
const TIMBER := 4
const COPPER := 5
const PARK := 6

var frame := Transform3D.IDENTITY
var tool := SurfaceTool.new()
var colors := {}

func _init() -> void:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> ArrayMesh:
	tool.index()
	var mesh := tool.commit()
	frame = Transform3D.IDENTITY
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: String, light := 0.0, finish_id := 0) -> void:
	if not colors.has(paint):
		colors[paint] = Color(paint)
	tool.set_color(colors[paint])
	tool.set_uv(Vector2(light, finish_id))
	tool.set_normal(frame.basis * (b - a).cross(c - a).normalized())
	tool.add_vertex(frame * a)
	tool.add_vertex(frame * c)
	tool.add_vertex(frame * b)
	if c != d and a != d:
		tool.add_vertex(frame * a)
		tool.add_vertex(frame * d)
		tool.add_vertex(frame * c)

func box(x: float, y: float, z: float, w: float, h: float, depth: float, paint: String, light := 0.0, finish_id := 0, tilt := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(tilt)
	var p := Vector3(x,y,z)
	var u := basis.x * w * 0.5
	var v := basis.y * h * 0.5
	var t := basis.z * depth * 0.5
	face(p-u-v+t,p+u-v+t,p+u+v+t,p-u+v+t,paint,light,finish_id)
	face(p+u-v-t,p-u-v-t,p-u+v-t,p+u+v-t,paint,light,finish_id)
	face(p-u+v+t,p+u+v+t,p+u+v-t,p-u+v-t,paint,light,finish_id)
	face(p-u-v-t,p+u-v-t,p+u-v+t,p-u-v+t,paint,light,finish_id)
	face(p+u-v+t,p+u-v-t,p+u+v-t,p+u+v+t,paint,light,finish_id)
	face(p-u-v-t,p-u-v+t,p-u+v+t,p-u+v-t,paint,light,finish_id)

func rod(start: Vector3, end: Vector3, radius: float, paint: String, light := 0.0, sides := 8, end_radius := -1.0) -> void:
	var axis := start.direction_to(end)
	if axis.is_zero_approx(): return
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	if end_radius < 0.0: end_radius = radius
	var prev := u
	for i in range(1,sides+1):
		var angle := TAU*i/sides
		var next := u*cos(angle) + v*sin(angle)
		var a := start + prev*radius
		var b := start + next*radius
		var c := end + next*end_radius
		var d := end + prev*end_radius
		face(a,b,c,d,paint,light)
		face(b,a,start,start,paint,light)
		face(d,c,end,end,paint,light)
		prev = next

func disk(x: float, y: float, z: float, r: float, h: float, paint: String, light := 0.0, top := -1.0, sides := 16) -> void:
	rod(Vector3(x,y-h/2,z),Vector3(x,y+h/2,z),r,paint,light,sides,top)

func oval(p: Vector3, radii: Vector3, paint: String, light := 0.0, segments := 10) -> void:
	for j in 6:
		var t := PI*(j-3)/6.0
		var s := t + PI/6
		for i in segments:
			var u := TAU*i/segments
			var v := TAU*(i+1)/segments
			var a := p + radii*Vector3(cos(u)*cos(t),sin(t),sin(u)*cos(t))
			var b := p + radii*Vector3(cos(u)*cos(s),sin(s),sin(u)*cos(s))
			var c := p + radii*Vector3(cos(v)*cos(s),sin(s),sin(v)*cos(s))
			var d := p + radii*Vector3(cos(v)*cos(t),sin(t),sin(v)*cos(t))
			if j == 5: face(d,a,b,b,paint,light)
			else: face(a,b,c,d,paint,light)

## Rounded rectangular sections give seats, tins and car panels rolled edges.
func cushion(p: Vector3, dims: Vector3, radius: float, paint: String, light := 0.0) -> void:
	var points: Array[Vector3] = []
	for i in 4:
		var a := i*PI/2
		var center := Vector3(signf(cos(a+0.7))*(dims.x/2-radius),0,signf(sin(a+0.7))*(dims.z/2-radius))
		for k in 4:
			var t := a + k*PI/6
			points.append(center + Vector3(cos(t),0,sin(t))*radius)
	var r := minf(radius*0.45,dims.y*0.35)
	var v := Vector3.UP*dims.y/2
	var h := v - Vector3.UP*r
	var scale_xz := Vector3(1-2*r/dims.x,1,1-2*r/dims.z)
	for i in points.size():
		var a := points[i-1]
		var b := points[i]
		var c := a*scale_xz
		var d := b*scale_xz
		face(p+a-h,p+a+h,p+b+h,p+b-h,paint,light)
		face(p+a+h,p+c+v,p+d+v,p+b+h,paint,light)
		face(p+c-v,p+a-h,p+b-h,p+d-v,paint,light)
		face(p+d+v,p+c+v,p+v,p+v,paint,light)
		face(p+c-v,p+d-v,p-v,p-v,paint,light)

func arch(center: Vector3, width: float, rise: float, radius: float, paint: String, light := 0.0) -> void:
	var last := center + Vector3.RIGHT*width/2
	for i in range(1,21):
		var next := center + Vector3(width*cos(i*PI/20)/2,rise*sin(i*PI/20),0)
		rod(last,next,radius,paint,light)
		last = next

func cable(a: Vector3, b: Vector3, sag: float, bulbs := false) -> void:
	var last := a
	for i in range(1,17):
		var t := i/16.0
		var point := a.lerp(b,t) - Vector3.UP*(sag*4*t*(1-t))
		rod(last,point,0.021,IRON,0,5)
		if bulbs and i%2 == 1:
			disk(point.x,point.y-0.06,point.z,0.04,0.14,IRON)
			oval(point-Vector3.UP*0.18,Vector3.ONE*0.078,GLOW,3.5,6)
		last = point
