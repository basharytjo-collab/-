extends Node3D
class_name GrenadeProjectile

const GRAVITY: float = 18.0
const BOUNCE_DAMP: float = 0.44
const RADIUS: float = 0.08

var grenade_type: int = WeaponData.GrenadeType.FRAG
var _velocity: Vector3 = Vector3.ZERO
var _spin_axis: Vector3 = Vector3(1.0, 0.4, 0.2).normalized()
var _fuse: float = 2.2
var _detonated: bool = false
var _detonate_on_impact: bool = false
var _custom_blast_radius: float = -1.0
var _life_after: float = 0.0
var _smoke_duration: float = 10.5
var _visual: Node3D
var _bounces: int = 0
var _flash_light: OmniLight3D
var _shockwave: MeshInstance3D
var _shock_mat: StandardMaterial3D


func launch(start_pos: Vector3, initial_velocity: Vector3, gtype: int) -> void:
	grenade_type = gtype
	_detonate_on_impact = false
	_custom_blast_radius = -1.0
	global_position = start_pos
	_velocity = initial_velocity
	var gdata: Dictionary = WeaponData.get_grenade(gtype)
	_fuse = float(gdata["fuse"])
	_smoke_duration = float(gdata.get("smoke_duration", 10.5))
	var mats: Dictionary = WeaponTable.create_weapon_materials()
	_visual = WeaponTable.build_grenade_model(gtype, mats)
	add_child(_visual)
	_spin_axis = Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized()
	if _spin_axis.length_squared() < 0.01:
		_spin_axis = Vector3.RIGHT


func launch_launcher_round(start_pos: Vector3, initial_velocity: Vector3, blast_radius: float = -1.0) -> void:
	grenade_type = WeaponData.GrenadeType.FRAG
	_detonate_on_impact = true
	_custom_blast_radius = blast_radius
	global_position = start_pos
	_velocity = initial_velocity
	_fuse = 5.0
	_visual = _build_launcher_round_visual()
	add_child(_visual)
	if _velocity.length_squared() > 0.01:
		var fwd: Vector3 = _velocity.normalized()
		var up_ref: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
		_visual.look_at(global_position + fwd, up_ref)


func _build_launcher_round_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mats: Dictionary = WeaponTable.create_weapon_materials()
	var body_mat: Material = mats["olive"] as Material
	var brass_mat: Material = mats["brass"] as Material
	var band_mat: Material = mats["frag_band"] as Material

	# Compact 40mm explosive grenade shell (oriented forward along -Z)
	var body: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.042
	cyl.bottom_radius = 0.042
	cyl.height = 0.14
	cyl.radial_segments = 10
	body.mesh = cyl
	body.material_override = body_mat
	body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(body)

	var nose: MeshInstance3D = MeshInstance3D.new()
	var cone: SphereMesh = SphereMesh.new()
	cone.radius = 0.042
	cone.height = 0.088
	cone.radial_segments = 10
	cone.rings = 5
	nose.mesh = cone
	nose.material_override = band_mat
	nose.position = Vector3(0.0, 0.0, -0.072)
	root.add_child(nose)

	var base: MeshInstance3D = MeshInstance3D.new()
	var bcyl: CylinderMesh = CylinderMesh.new()
	bcyl.top_radius = 0.045
	bcyl.bottom_radius = 0.045
	bcyl.height = 0.032
	bcyl.radial_segments = 10
	base.mesh = bcyl
	base.material_override = brass_mat
	base.position = Vector3(0.0, 0.0, 0.072)
	base.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(base)

	return root


func _physics_process(delta: float) -> void:
	if _detonated:
		_life_after += delta
		if grenade_type == WeaponData.GrenadeType.FRAG:
			if _flash_light != null:
				_flash_light.light_energy = maxf(0.0, 12.0 * (1.0 - _life_after / 0.22))
			if _shockwave != null and _shock_mat != null:
				var t: float = clampf(_life_after / 0.34, 0.0, 1.0)
				var s: float = lerpf(0.4, 7.2, t)
				_shockwave.scale = Vector3.ONE * s
				_shock_mat.albedo_color.a = (1.0 - t) * 0.45
				if t >= 1.0:
					_shockwave.visible = false
			if _life_after > 2.2:
				queue_free()
		else:
			if _life_after > _smoke_duration + 3.0:
				queue_free()
		return

	_fuse -= delta
	if _fuse <= 0.0:
		_detonate()
		return

	# Swept ballistic physics step (prevents tunneling on mobile frame drops)
	_velocity.y -= GRAVITY * delta
	var next_pos: Vector3 = global_position + _velocity * delta
	var vel_dir: Vector3 = _velocity.normalized() if _velocity.length_squared() > 0.0001 else Vector3.DOWN
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, next_pos + vel_dir * RADIUS)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if player_node is CollisionObject3D:
		q.exclude = [(player_node as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(q)

	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		var nrm: Vector3 = hit["normal"] as Vector3
		global_position = hit_pos + nrm * RADIUS
		if _detonate_on_impact:
			_detonate()
			return
		var speed: float = _velocity.length()
		if speed > 1.2:
			_velocity = _velocity.bounce(nrm) * BOUNCE_DAMP
			if _bounces < 4:
				SoundFX.play_grenade_bounce()
			_bounces += 1
		else:
			_velocity = Vector3.ZERO
	else:
		global_position = next_pos

	# Floor safeguard
	if global_position.y < RADIUS:
		global_position.y = RADIUS
		if _detonate_on_impact:
			_detonate()
			return
		if absf(_velocity.y) > 0.8:
			_velocity.y = absf(_velocity.y) * BOUNCE_DAMP
			_velocity.x *= 0.72
			_velocity.z *= 0.72
			SoundFX.play_grenade_bounce()
		else:
			_velocity = Vector3.ZERO

	if _visual != null and _velocity.length_squared() > 0.2:
		if _detonate_on_impact:
			var fwd: Vector3 = _velocity.normalized()
			var up_ref: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			_visual.look_at(global_position + fwd, up_ref)
		else:
			_visual.rotate(_spin_axis, delta * minf(_velocity.length() * 1.4, 14.0))


func _detonate() -> void:
	_detonated = true
	if grenade_type == WeaponData.GrenadeType.FRAG:
		_spawn_frag_explosion()
	else:
		_spawn_smoke_cloud()


func _spawn_frag_explosion() -> void:
	if _visual != null:
		_visual.visible = false
	SoundFX.play_explosion()
	var pscale: float = GameManager.get_particle_scale()
	var gdata: Dictionary = WeaponData.get_grenade(WeaponData.GrenadeType.FRAG)
	var blast_r: float = _custom_blast_radius if _custom_blast_radius > 0.0 else float(gdata["blast_radius"])

	# Brief flash light
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.72, 0.28)
	_flash_light.light_energy = 12.0
	_flash_light.omni_range = 16.0
	add_child(_flash_light)

	# Expanding shockwave sphere
	_shockwave = MeshInstance3D.new()
	var sw_mesh: SphereMesh = SphereMesh.new()
	sw_mesh.radius = 1.0
	sw_mesh.height = 2.0
	sw_mesh.radial_segments = 16
	sw_mesh.rings = 10
	_shockwave.mesh = sw_mesh
	_shock_mat = StandardMaterial3D.new()
	_shock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shock_mat.albedo_color = Color(1.0, 0.85, 0.55, 0.45)
	_shockwave.material_override = _shock_mat
	add_child(_shockwave)

	# Fireball burst
	var fire: CPUParticles3D = CPUParticles3D.new()
	fire.one_shot = true
	fire.explosiveness = 0.92
	fire.amount = maxi(int(round(24.0 * pscale)), 10)
	fire.lifetime = 0.55
	fire.direction = Vector3.UP
	fire.spread = 180.0
	fire.initial_velocity_min = 2.5
	fire.initial_velocity_max = 8.0
	fire.gravity = Vector3(0.0, 2.2, 0.0)
	fire.scale_amount_min = 0.7
	fire.scale_amount_max = 1.8
	var fmesh: SphereMesh = SphereMesh.new()
	fmesh.radius = 0.34
	fmesh.height = 0.68
	fmesh.radial_segments = 8
	fmesh.rings = 5
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(1.0, 0.52, 0.14, 0.88)
	fmesh.material = fmat
	fire.mesh = fmesh
	add_child(fire)
	fire.emitting = true

	# Dark smoke plume
	var smoke: CPUParticles3D = CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.82
	smoke.amount = maxi(int(round(20.0 * pscale)), 8)
	smoke.lifetime = 1.75
	smoke.direction = Vector3.UP
	smoke.spread = 72.0
	smoke.initial_velocity_min = 1.4
	smoke.initial_velocity_max = 5.0
	smoke.gravity = Vector3(0.0, 1.8, 0.0)
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.8
	var smesh: SphereMesh = SphereMesh.new()
	smesh.radius = 0.42
	smesh.height = 0.84
	smesh.radial_segments = 8
	smesh.rings = 5
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.22, 0.21, 0.20, 0.65)
	smesh.material = smat
	smoke.mesh = smesh
	add_child(smoke)
	smoke.emitting = true

	# Sparks / debris shards
	var sparks: CPUParticles3D = CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = maxi(int(round(26.0 * pscale)), 10)
	sparks.lifetime = 0.72
	sparks.direction = Vector3.UP
	sparks.spread = 110.0
	sparks.initial_velocity_min = 6.0
	sparks.initial_velocity_max = 15.0
	sparks.gravity = Vector3(0.0, -14.0, 0.0)
	var dmesh: BoxMesh = BoxMesh.new()
	dmesh.size = Vector3(0.06, 0.06, 0.16)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.82, 0.26)
	dmesh.material = dmat
	sparks.mesh = dmesh
	add_child(sparks)
	sparks.emitting = true

	# Hit nearby targets & drones!
	var targets: Array[Node] = get_tree().get_nodes_in_group("targets")
	for t: Node in targets:
		if t is Node3D and t.has_method("on_explosion_hit"):
			var t3d: Node3D = t as Node3D
			var dist: float = global_position.distance_to(t3d.global_position + Vector3(0.0, 1.0, 0.0))
			if dist <= blast_r:
				t3d.on_explosion_hit(global_position, blast_r)

	# Camera shake proportional to proximity
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if player_node is Node3D and player_node.has_method("add_camera_shake"):
		var p3d: Node3D = player_node as Node3D
		var pd: float = global_position.distance_to(p3d.global_position)
		if pd < 26.0:
			var amt: float = clampf(1.0 - pd / 26.0, 0.0, 1.0) * 0.18
			p3d.add_camera_shake(amt)


func _spawn_smoke_cloud() -> void:
	SoundFX.play_smoke_hiss()
	var pscale: float = GameManager.get_particle_scale()
	var smoke: CPUParticles3D = CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.12
	smoke.amount = maxi(int(round(46.0 * pscale)), 18)
	smoke.lifetime = 3.4
	smoke.preprocess = 0.1
	smoke.direction = Vector3.UP
	smoke.spread = 82.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 2.6
	smoke.gravity = Vector3(0.0, 0.45, 0.0)
	smoke.damping_min = 0.8
	smoke.damping_max = 1.6
	smoke.scale_amount_min = 1.3
	smoke.scale_amount_max = 3.4
	var smesh: SphereMesh = SphereMesh.new()
	smesh.radius = 0.56
	smesh.height = 1.05
	smesh.radial_segments = 8
	smesh.rings = 5
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.84, 0.86, 0.88, 0.52)
	smesh.material = smat
	smoke.mesh = smesh
	add_child(smoke)
	smoke.emitting = true

	# Secondary low dense ground plume
	var low: CPUParticles3D = CPUParticles3D.new()
	low.one_shot = true
	low.explosiveness = 0.18
	low.amount = maxi(int(round(28.0 * pscale)), 12)
	low.lifetime = _smoke_duration * 0.55
	low.direction = Vector3(0.4, 0.25, 0.2).normalized()
	low.spread = 140.0
	low.initial_velocity_min = 0.4
	low.initial_velocity_max = 1.8
	low.gravity = Vector3(0.0, 0.15, 0.0)
	low.scale_amount_min = 1.6
	low.scale_amount_max = 3.2
	low.mesh = smesh
	add_child(low)
	low.emitting = true
