extends Node3D
class_name BulletTracer

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _life: float = 0.09
var _max_life: float = 0.09
var _base_alpha: float = 0.9


func setup(from_pos: Vector3, to_pos: Vector3, is_hit: bool = false, tint: Color = Color(1.0, 0.86, 0.36, 0.92), width: float = 0.024) -> void:
	var dist: float = from_pos.distance_to(to_pos)
	if dist < 0.08:
		queue_free()
		return

	_mesh = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = width * 0.35
	cm.bottom_radius = width * 0.72
	cm.height = minf(dist, 55.0)
	cm.radial_segments = 6
	_mesh.mesh = cm
	_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if is_hit:
		_mat.albedo_color = Color(tint.r * 1.55, tint.g * 1.55, tint.b * 1.45, 0.95)
		_base_alpha = 0.95
	else:
		_mat.albedo_color = Color(tint.r * 1.38, tint.g * 1.32, tint.b * 1.25, 0.78)
		_base_alpha = 0.78
	_mat.albedo_color.a = _base_alpha
	_mesh.material_override = _mat
	add_child(_mesh)

	var start: Vector3 = from_pos
	var end: Vector3 = to_pos
	if dist > 55.0:
		end = from_pos + (to_pos - from_pos).normalized() * 55.0
	global_position = start.lerp(end, 0.5)
	look_at(end, Vector3.UP)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if _mat != null:
		var a: float = clampf(_life / _max_life, 0.0, 1.0)
		_mat.albedo_color.a = a * _base_alpha
