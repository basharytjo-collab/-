extends Node3D
class_name ImpactFX

var _timer := 0.65


func setup(pos: Vector3, normal: Vector3, color: Color = Color(1.0, 0.78, 0.25), sparks: bool = true) -> void:
	global_position = pos + normal * 0.03

	# Bullet hole / ring flash
	var ring := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18) if sparks else Vector2(0.12, 0.12)
	ring.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = mat
	add_child(ring)

	if absf(normal.dot(Vector3.UP)) > 0.98:
		ring.rotation_degrees.x = -90.0
	else:
		ring.look_at(global_position + normal, Vector3.UP)

	# Mobile-friendly CPUParticles3D burst
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 10 if sparks else 6
	p.lifetime = 0.35
	p.direction = normal if normal.length_squared() > 0.01 else Vector3.UP
	p.spread = 58.0
	p.initial_velocity_min = 2.5 if sparks else 1.2
	p.initial_velocity_max = 6.5 if sparks else 3.2
	p.gravity = Vector3(0.0, -9.8, 0.0)
	var pm := BoxMesh.new()
	pm.size = Vector3(0.04, 0.04, 0.08)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = color
	pm.material = pmat
	p.mesh = pm
	add_child(p)
	p.emitting = true


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		queue_free()
