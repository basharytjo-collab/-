extends Node3D
class_name ImpactFX

var _timer := 0.75
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D


func setup(pos: Vector3, normal: Vector3, color: Color = Color(1.0, 0.78, 0.25), sparks: bool = true) -> void:
	global_position = pos + normal * 0.025
	var pscale := GameManager.get_particle_scale()

	# Scorch / impact flash disc
	_ring = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.20, 0.20) if sparks else Vector2(0.14, 0.14)
	_ring.mesh = quad
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = color if sparks else Color(0.18, 0.16, 0.14, 0.78)
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring.material_override = _ring_mat
	add_child(_ring)

	if absf(normal.dot(Vector3.UP)) > 0.98:
		_ring.rotation_degrees.x = -90.0
	else:
		_ring.look_at(global_position + normal, Vector3.UP)

	# Mobile-friendly CPUParticles3D spark/debris burst scaled by graphics preset
	var spark_amt := maxi(int(round((12 if sparks else 7) * pscale)), 3)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = spark_amt
	p.lifetime = 0.36
	p.direction = normal if normal.length_squared() > 0.01 else Vector3.UP
	p.spread = 58.0
	p.initial_velocity_min = 2.6 if sparks else 1.3
	p.initial_velocity_max = 6.8 if sparks else 3.4
	p.gravity = Vector3(0.0, -9.8, 0.0)
	var pm := BoxMesh.new()
	pm.size = Vector3(0.032, 0.032, 0.09) if sparks else Vector3(0.045, 0.045, 0.045)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = color
	pm.material = pmat
	p.mesh = pm
	add_child(p)
	p.emitting = true

	# Soft dust puff for realism on concrete/sand/target hits
	if pscale >= 0.7:
		var puff := CPUParticles3D.new()
		puff.one_shot = true
		puff.explosiveness = 0.88
		puff.amount = maxi(int(round(4 * pscale)), 2)
		puff.lifetime = 0.55
		puff.direction = normal if normal.length_squared() > 0.01 else Vector3.UP
		puff.spread = 42.0
		puff.initial_velocity_min = 0.6
		puff.initial_velocity_max = 1.6
		puff.gravity = Vector3(0.0, 0.4, 0.0)
		puff.scale_amount_min = 0.6
		puff.scale_amount_max = 1.4
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 6
		sm.rings = 4
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.76, 0.72, 0.65, 0.42)
		sm.material = smat
		puff.mesh = sm
		add_child(puff)
		puff.emitting = true


func _process(delta: float) -> void:
	_timer -= delta
	if _ring_mat != null and _timer < 0.45:
		_ring_mat.albedo_color.a = clampf(_timer / 0.45, 0.0, 1.0) * 0.8
	if _timer <= 0.0:
		queue_free()
