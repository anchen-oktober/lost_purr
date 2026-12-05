@tool
extends MultiMeshInstance3D

@export_range(1, 1024) var leaf_count := 84:
	set(value):
		leaf_count = value
		_queue_rebuild()
@export_range(0.2, 15.0, 0.1, "suffix:m") var patch_radius := 2.2:
	set(value):
		patch_radius = value
		_queue_rebuild()
@export var scatter_seed := 31:
	set(value):
		scatter_seed = value
		_queue_rebuild()

const LEAF_COLORS := [
	Color(0.47, 0.29, 0.11),
	Color(0.55, 0.20, 0.08),
	Color(0.37, 0.25, 0.12),
	Color(0.57, 0.40, 0.15),
]

var _rebuild_queued := false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if is_inside_tree() and not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var scatter := MultiMesh.new()
	scatter.mesh = _make_leaf_mesh()
	scatter.transform_format = MultiMesh.TRANSFORM_3D
	scatter.use_colors = true
	scatter.instance_count = leaf_count

	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	for index in leaf_count:
		var heading := rng.randf_range(0.0, TAU)
		var radius := patch_radius * pow(rng.randf(), 0.72)
		var position_on_ground := Vector3(cos(heading) * radius, rng.randf_range(0.009, 0.018), sin(heading) * radius)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.55, 1.45))
		scatter.set_instance_transform(index, Transform3D(basis, position_on_ground))
		scatter.set_instance_color(index, LEAF_COLORS[rng.randi_range(0, LEAF_COLORS.size() - 1)])
	multimesh = scatter


func _make_leaf_mesh() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := PackedVector3Array([
		Vector3(0, 0, -0.089), Vector3(0.028, 0, -0.036),
		Vector3(0.039, 0, 0.01), Vector3(0.021, 0, 0.053), Vector3(0, 0, 0.072),
		Vector3(-0.024, 0, 0.043), Vector3(-0.032, 0, -0.017), Vector3(0, 0, -0.089),
	])
	for index in range(outline.size() - 1):
		for point in [Vector3(0, 0.008, 0), outline[index], outline[index + 1]]:
			builder.set_normal(Vector3.UP)
			builder.add_vertex(point)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.95
	builder.set_material(material)
	return builder.commit()
