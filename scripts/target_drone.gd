extends TargetBase
class_name TargetDrone

@export var orbit_radius := Vector2(6.5, 2.2)
@export var bob_height := 0.85
@export var orbit_speed := 0.68
@export var phase_offset := 0.0

var _origin := Vector3.ZERO
var _time := 0.0
var _rotors: Array[Node3D] = []
var _respawn_timer := 0.0
var _destroyed := false


func _ready() -> void:
	is_moving_target = true
	super._ready()
	_origin = position
	_time = phase_offset


func _on_mode_changed(new_mode: int) -> void:
	_destroyed = false
	_respawn_timer = 0.0
	super._on_mode_changed(new_mode)


func _on_round_reset() -> void:
	_destroyed = false
	_respawn_timer = 0.0
	super._on_round_reset()


func _build_target() -> void:
	visual_pivot = Node3D.new()
	visual_pivot.scale = Vector3.ONE * target_scale
	add_child(visual_pivot)

	var mat_hull := StandardMaterial3D.new()
	mat_hull.albedo_color = Color(0.18, 0.21, 0.25)
	mat_hull.metallic = 0.72
	mat_hull.roughness = 0.34

	var mat_core := StandardMaterial3D.new()
	mat_core.albedo_color = Color(1.0, 0.24, 0.16)
	mat_core.emission_enabled = true
	mat_core.emission = Color(1.0, 0.28, 0.16)
	mat_core.emission_energy_multiplier = 1.15

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.92, 0.74, 0.20)
	mat_trim.roughness = 0.42

	var mat_rotor := StandardMaterial3D.new()
	mat_rotor.albedo_color = Color(0.32, 0.88, 1.0, 0.58)
	mat_rotor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_rotor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Sculpted fuselage + canopy shell
	var body := _add_sphere(visual_pivot, 0.38, 0.36, Vector3.ZERO, mat_hull)
	body.scale = Vector3(1.15, 0.85, 1.25)
	_flash_meshes.append(body)

	# Forward camera gimbal & glowing optical beacon
	var gimbal := _add_sphere(visual_pivot, 0.15, 0.28, Vector3(0, -0.06, 0.34), mat_hull)
	var lens := _add_sphere(visual_pivot, 0.095, 0.18, Vector3(0, -0.06, 0.42), mat_core)
	_flash_meshes.append(gimbal)
	_flash_meshes.append(lens)

	# Landing skids
	for sx in [-0.28, 0.28]:
		_add_cyl(visual_pivot, 0.018, 0.018, 0.62, Vector3(sx, -0.28, 0), mat_hull, Vector3(90, 0, 0))
		_add_cyl(visual_pivot, 0.016, 0.016, 0.24, Vector3(sx, -0.18, 0.16), mat_hull)
		_add_cyl(visual_pivot, 0.016, 0.016, 0.24, Vector3(sx, -0.18, -0.16), mat_hull)

	# 4 angled arms + shrouded rotor ducts + spinning blades
	var arm_offsets := [
		Vector3(0.60, 0.08, 0.44),
		Vector3(-0.60, 0.08, 0.44),
		Vector3(0.60, 0.08, -0.44),
		Vector3(-0.60, 0.08, -0.44),
	]
	for off in arm_offsets:
		var arm := MeshInstance3D.new()
		var ab := CylinderMesh.new()
		ab.top_radius = 0.032
		ab.bottom_radius = 0.038
		ab.height = 0.78
		ab.radial_segments = 12
		arm.mesh = ab
		arm.position = off * 0.5
		arm.look_at_from_position(off * 0.5, off, Vector3.UP)
		arm.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		arm.material_override = mat_trim
		visual_pivot.add_child(arm)

		# Protective shrouded duct ring
		var duct := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.28
		tor.outer_radius = 0.33
		tor.rings = 20
		tor.ring_segments = 8
		duct.mesh = tor
		duct.position = off + Vector3(0, 0.07, 0)
		duct.material_override = mat_hull
		visual_pivot.add_child(duct)

		var rotor := Node3D.new()
		rotor.position = off + Vector3(0, 0.08, 0)
		visual_pivot.add_child(rotor)
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new()
		blm.size = Vector3(0.54, 0.014, 0.068)
		blade.mesh = blm
		blade.material_override = mat_rotor
		rotor.add_child(blade)
		var blade2 := blade.duplicate() as MeshInstance3D
		blade2.rotation_degrees = Vector3(0, 90, 0)
		rotor.add_child(blade2)
		_rotors.append(rotor)

	var col := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.74 * target_scale
	col.shape = ss
	add_child(col)


func _process(delta: float) -> void:
	if _hidden_by_mode:
		return

	if _destroyed:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_destroyed = false
			visible = true
			collision_layer = 1
			collision_mask = 1
		return

	var mult := 1.35 if GameManager.mode == GameManager.GameMode.MOVING_ONLY else 1.0
	_time += delta * orbit_speed * mult
	position = _origin + Vector3(
		sin(_time) * orbit_radius.x,
		sin(_time * 2.0) * bob_height,
		cos(_time * 0.75) * orbit_radius.y
	)
	if visual_pivot != null:
		visual_pivot.rotation.z = cos(_time) * -0.18
	for r in _rotors:
		r.rotation.y += delta * 26.0

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_flash_emission(false)


func on_bullet_hit(_world_hit_pos: Vector3, _world_normal: Vector3, score_mult: float = 1.0) -> Dictionary:
	if _hidden_by_mode or _destroyed:
		return {"hit": false, "bullseye": false}

	_destroy_drone(int(round(240.0 * score_mult)), "DRONE!")
	return {"hit": true, "bullseye": true}


func on_explosion_hit(_blast_pos: Vector3, _blast_radius: float) -> void:
	if _hidden_by_mode or _destroyed:
		return
	_destroy_drone(280, "FRAG DRONE!")


func _destroy_drone(pts: int, label: String) -> void:
	_destroyed = true
	_respawn_timer = 2.6
	visible = false
	collision_layer = 0
	collision_mask = 0
	GameManager.register_hit(pts, label, Color(0.35, 0.94, 1.0), true, true)
