extends Node3D
class_name BulletTracer

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _life := 0.08
var _max_life := 0.08


func setup(from_pos: Vector3, to_pos: Vector3, is_hit: bool = false) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.05:
		queue_free()
		return

	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.025, dist)
	_mesh.mesh = box

	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if is_hit:
		_mat.albedo_color = Color(1.0, 0.88, 0.35, 0.92)
	else:
		_mat.albedo_color = Color(1.0, 0.95, 0.65, 0.72)
	_mesh.material_override = _mat
	add_child(_mesh)

	global_position = from_pos.lerp(to_pos, 0.5)
	look_at(to_pos, Vector3.UP)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if _mat != null:
		var a := clampf(_life / _max_life, 0.0, 1.0)
		_mat.albedo_color.a = a * 0.9
