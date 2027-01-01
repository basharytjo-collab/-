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


func _build_target() -> void:
	visual_pivot = Node3D.new()
	visual_pivot.scale = Vector3.ONE * target_scale
	add_child(visual_pivot)

	var mat_hull := StandardMaterial3D.new()
	mat_hull.albedo_color = Color(0.16, 0.20, 0.24)
	mat_hull.metallic = 0.65
	mat_hull.roughness = 0.35

	var mat_core := StandardMaterial3D.new()
	mat_core.albedo_color = Color(1.0, 0.24, 0.18)
	mat_core.emission_enabled = true
	mat_core.emission = Color(1.0, 0.28, 0.16)
	mat_core.emission_energy_multiplier = 1.2

	var mat_ring := StandardMaterial3D.new()
	mat_ring.albedo_color = Color(0.95, 0.78, 0.22)
	mat_ring.roughness = 0.4

	var mat_rotor := StandardMaterial3D.new()
	mat_rotor.albedo_color = Color(0.32, 0.88, 1.0, 0.72)
	mat_rotor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_rotor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Central body & glowing core
	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.36
	bm.height = 0.42
	body.mesh = bm
	body.material_override = mat_hull
	visual_pivot.add_child(body)
	_flash_meshes.append(body)

	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.21
	cm.height = 0.42
	core.mesh = cm
	core.position = Vector3(0, 0, 0.22)
	core.material_override = mat_core
	visual_pivot.add_child(core)
	_flash_meshes.append(core)

	# 4 arms + spinning rotors
	var arm_offsets := [
		Vector3(0.58, 0.08, 0.42),
		Vector3(-0.58, 0.08, 0.42),
		Vector3(0.58, 0.08, -0.42),
		Vector3(-0.58, 0.08, -0.42),
	]
	for off in arm_offsets:
		var arm := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(0.10, 0.06, 0.76)
		arm.mesh = ab
		arm.position = off * 0.5
		arm.look_at_from_position(off * 0.5, off, Vector3.UP)
		arm.material_override = mat_ring
		visual_pivot.add_child(arm)

		var rotor := Node3D.new()
		rotor.position = off + Vector3(0, 0.09, 0)
		visual_pivot.add_child(rotor)
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new()
		blm.size = Vector3(0.56, 0.015, 0.08)
		blade.mesh = blm
		blade.material_override = mat_rotor
		rotor.add_child(blade)
		_rotors.append(rotor)

	var col := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.72 * target_scale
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
		r.rotation.y += delta * 24.0

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_flash_emission(false)


func on_bullet_hit(_world_hit_pos: Vector3, _world_normal: Vector3) -> bool:
	if _hidden_by_mode or _destroyed:
		return false

	_destroyed = true
	_respawn_timer = 2.6
	visible = false
	collision_layer = 0
	collision_mask = 0
	GameManager.register_hit(240, "DRONE!", Color(0.35, 0.94, 1.0), true, true)
	return true
