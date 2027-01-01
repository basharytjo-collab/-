extends Node3D
class_name TrainingRange

var _mat_sand: StandardMaterial3D
var _mat_concrete: StandardMaterial3D
var _mat_crate: StandardMaterial3D
var _mat_hazard: StandardMaterial3D
var _mat_steel: StandardMaterial3D
var _mat_sandbag: StandardMaterial3D
var _mat_wall: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_drum_red: StandardMaterial3D
var _mat_drum_olive: StandardMaterial3D
var _mat_ridge: StandardMaterial3D
var _mat_ao: StandardMaterial3D

var _flag_mesh: MeshInstance3D
var _flag_time := 0.0
var weapon_table: WeaponTable


func _ready() -> void:
	_init_materials()
	_build_ground_and_perimeter()
	_build_firing_deck()
	_build_cover_courtyard()
	_build_watchtower()
	_build_distance_markers()
	_build_weapon_table()
	_build_targets()


func _process(delta: float) -> void:
	if _flag_mesh != null:
		_flag_time += delta * 3.2
		_flag_mesh.rotation.y = sin(_flag_time) * 0.22


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _make_mat(
	color: Color,
	roughness: float = 0.85,
	metallic: float = 0.05,
	tex: Texture2D = null,
	uv_scale: Vector3 = Vector3.ONE,
	normal_tex: Texture2D = null,
	rough_tex: Texture2D = null,
	normal_scale: float = 1.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = uv_scale
	if normal_tex != null:
		m.normal_enabled = true
		m.normal_texture = normal_tex
		m.normal_scale = normal_scale
	if rough_tex != null:
		m.roughness_texture = rough_tex
	return m


func _init_materials() -> void:
	_mat_sand = _make_mat(
		Color(0.96, 0.90, 0.82), 0.94, 0.0,
		_load_tex("res://assets/textures/ground_sand.png"), Vector3(24, 24, 1),
		_load_tex("res://assets/textures/ground_sand_normal.png"),
		_load_tex("res://assets/textures/ground_sand_rough.png"),
		0.75
	)
	_mat_concrete = _make_mat(
		Color(0.92, 0.91, 0.89), 0.86, 0.03,
		_load_tex("res://assets/textures/ground_concrete.png"), Vector3(11, 5, 1),
		_load_tex("res://assets/textures/ground_concrete_normal.png"),
		_load_tex("res://assets/textures/ground_concrete_rough.png"),
		0.85
	)
	_mat_crate = _make_mat(
		Color(0.96, 0.92, 0.86), 0.80, 0.04,
		_load_tex("res://assets/textures/crate_wood.png"), Vector3.ONE,
		_load_tex("res://assets/textures/crate_wood_normal.png"),
		_load_tex("res://assets/textures/crate_wood_rough.png"),
		0.95
	)
	_mat_hazard = _make_mat(
		Color(0.95, 0.95, 0.95), 0.72, 0.08,
		_load_tex("res://assets/textures/hazard_stripe.png"), Vector3(10, 1, 1)
	)
	_mat_steel = _make_mat(
		Color(0.32, 0.35, 0.39), 0.44, 0.78,
		_load_tex("res://assets/textures/metal_matte.png"), Vector3(2, 2, 1),
		null,
		_load_tex("res://assets/textures/metal_matte_rough.png")
	)
	_mat_sandbag = _make_mat(
		Color(0.94, 0.88, 0.76), 0.96, 0.0,
		_load_tex("res://assets/textures/sandbag_burlap.png"), Vector3(2, 1, 1),
		_load_tex("res://assets/textures/sandbag_burlap_normal.png"),
		null,
		0.90
	)
	_mat_wall = _make_mat(
		Color(0.76, 0.73, 0.67), 0.90, 0.02,
		_load_tex("res://assets/textures/ground_concrete.png"), Vector3(8, 1.5, 1),
		_load_tex("res://assets/textures/ground_concrete_normal.png"),
		null,
		0.65
	)
	_mat_roof = _make_mat(Color(0.28, 0.32, 0.25), 0.68, 0.35)
	_mat_drum_red = _make_mat(Color(0.68, 0.20, 0.16), 0.48, 0.42)
	_mat_drum_olive = _make_mat(Color(0.28, 0.34, 0.22), 0.52, 0.36)
	_mat_ridge = _make_mat(Color(0.68, 0.56, 0.42), 0.96, 0.0)

	_mat_ao = StandardMaterial3D.new()
	_mat_ao.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ao.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_ao.albedo_color = Color(0.0, 0.0, 0.0, 0.26)


func _add_contact_ao(pos: Vector3, size_xz: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size_xz
	mi.mesh = qm
	mi.position = Vector3(pos.x, 0.012, pos.z)
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.material_override = _mat_ao
	add_child(mi)


func _add_solid_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	add_child(body)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	return body


func _add_decor_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	add_child(mi)
	return mi


func _add_sandbag_wall(center: Vector3, width: float = 2.9, rows: int = 3) -> void:
	# Physical low-cover collider
	var body := StaticBody3D.new()
	body.position = center + Vector3(0, rows * 0.145, 0)
	add_child(body)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, rows * 0.29, 0.68)
	col.shape = bs
	body.add_child(col)

	_add_contact_ao(center, Vector2(width + 0.55, 1.2))

	# Smooth staggered burlap capsule bags
	var bag_mesh := CapsuleMesh.new()
	bag_mesh.radius = 0.155
	bag_mesh.height = 0.68
	bag_mesh.radial_segments = 14
	bag_mesh.rings = 6

	for r in range(rows):
		var count := 4 if r % 2 == 0 else 3
		var span := (count - 1) * 0.66
		for i in range(count):
			var mi := MeshInstance3D.new()
			mi.mesh = bag_mesh
			mi.material_override = _mat_sandbag
			var bx := -span * 0.5 + i * 0.66 + randf_range(-0.04, 0.04)
			var bz := randf_range(-0.04, 0.04)
			mi.position = center + Vector3(bx, 0.14 + r * 0.24, bz)
			mi.rotation_degrees = Vector3(0, randf_range(-5, 5), 90 + randf_range(-3, 3))
			mi.scale = Vector3(0.95, 1.0, 1.38) # flattened pillow shape
			add_child(mi)
			# Rear backing bag row for thickness
			var back := MeshInstance3D.new()
			back.mesh = bag_mesh
			back.material_override = _mat_sandbag
			back.position = center + Vector3(bx, 0.14 + r * 0.24, bz + 0.24)
			back.rotation_degrees = Vector3(0, randf_range(-4, 4), 90)
			back.scale = Vector3(0.92, 0.96, 1.22)
			add_child(back)


func _add_jersey_barrier(center: Vector3, length: float = 3.6) -> void:
	# Sloped concrete barrier with beveled upper wall
	_add_solid_box(Vector3(length, 0.36, 0.84), center + Vector3(0, 0.18, 0), _mat_wall)
	_add_solid_box(Vector3(length, 0.68, 0.42), center + Vector3(0, 0.70, 0), _mat_wall)
	_add_decor_box(Vector3(length, 0.12, 0.46), center + Vector3(0, 1.04, 0), _mat_hazard)
	_add_contact_ao(center, Vector2(length + 0.45, 1.35))


func _add_drum(pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, 0.5, 0)
	add_child(body)

	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.31
	cm.bottom_radius = 0.31
	cm.height = 1.0
	cm.radial_segments = 20
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)

	# Ribbed rolling hoops
	for hy in [-0.47, -0.16, 0.16, 0.47]:
		var hoop := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.295
		tor.outer_radius = 0.326
		tor.rings = 20
		tor.ring_segments = 8
		hoop.mesh = tor
		hoop.position = Vector3(0, hy, 0)
		hoop.material_override = mat
		body.add_child(hoop)

	# Top bung caps
	for cx in [-0.14, 0.12]:
		var cap := MeshInstance3D.new()
		var capm := CylinderMesh.new()
		capm.top_radius = 0.036
		capm.bottom_radius = 0.036
		capm.height = 0.035
		capm.radial_segments = 10
		cap.mesh = capm
		cap.position = Vector3(cx, 0.515, 0.04)
		cap.material_override = _mat_steel
		body.add_child(cap)

	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.32
	cs.height = 1.02
	col.shape = cs
	body.add_child(col)

	_add_contact_ao(pos, Vector2(0.95, 0.95))


func _add_crate(size: Vector3, pos: Vector3, rot_y: float = 0.0) -> void:
	_add_solid_box(size, pos, _mat_crate, Vector3(0, rot_y, 0))
	if pos.y < size.y * 0.65:
		_add_contact_ao(Vector3(pos.x, 0, pos.z), Vector2(size.x + 0.45, size.z + 0.45))


func _add_mesa(pos: Vector3, r_bot: float, r_top: float, height: float, rot_y: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.position = pos + Vector3(0, height * 0.5 - 1.5, 0)
	mi.rotation_degrees = Vector3(0, rot_y, 0)
	mi.material_override = _mat_ridge
	add_child(mi)


func _build_ground_and_perimeter() -> void:
	# Main desert floor
	_add_solid_box(Vector3(180, 0.6, 180), Vector3(0, -0.3, -15), _mat_sand)

	# Concrete perimeter range walls with top coping caps
	_add_solid_box(Vector3(54, 4.4, 1.4), Vector3(0, 2.2, -48), _mat_wall)
	_add_decor_box(Vector3(54.4, 0.25, 1.65), Vector3(0, 4.45, -48), _mat_concrete)

	_add_solid_box(Vector3(1.4, 3.8, 72), Vector3(-26, 1.9, -12), _mat_wall)
	_add_decor_box(Vector3(1.65, 0.22, 72.4), Vector3(-26, 3.85, -12), _mat_concrete)

	_add_solid_box(Vector3(1.4, 3.8, 72), Vector3(26, 1.9, -12), _mat_wall)
	_add_decor_box(Vector3(1.65, 0.22, 72.4), Vector3(26, 3.85, -12), _mat_concrete)

	_add_solid_box(Vector3(54, 3.2, 1.4), Vector3(0, 1.6, 22), _mat_wall)

	# Smooth earthen backstop berm behind targets
	_add_mesa(Vector3(-16, 0, -56), 24, 14, 9.5, 12)
	_add_mesa(Vector3(0, 0, -58), 28, 17, 11.5, -5)
	_add_mesa(Vector3(17, 0, -55), 24, 14, 9.2, -16)

	# Distant sculpted desert mesas around horizon (no bare cubes!)
	_add_mesa(Vector3(-56, 0, -82), 36, 18, 22, 18)
	_add_mesa(Vector3(-12, 0, -96), 44, 24, 30, -8)
	_add_mesa(Vector3(42, 0, -86), 38, 18, 24, 22)
	_add_mesa(Vector3(-76, 0, -28), 34, 16, 21, 9)
	_add_mesa(Vector3(76, 0, -22), 34, 15, 22, -14)


func _build_firing_deck() -> void:
	# Concrete firing pad
	_add_decor_box(Vector3(48, 0.08, 16), Vector3(0, 0.04, 11), _mat_concrete)
	# Hazard firing line curb (at z = 3.0m)
	_add_decor_box(Vector3(48, 0.10, 0.65), Vector3(0, 0.05, 3.0), _mat_hazard)

	# Overhead shade canopy behind player start with steel trusses & corrugated panels
	for px in [-14.0, -5.0, 5.0, 14.0]:
		_add_solid_box(Vector3(0.28, 4.3, 0.28), Vector3(px, 2.15, 17.6), _mat_steel)
		_add_solid_box(Vector3(0.28, 4.3, 0.28), Vector3(px, 2.15, 12.2), _mat_steel)
		_add_decor_box(Vector3(0.54, 0.12, 0.54), Vector3(px, 0.09, 17.6), _mat_concrete)
		_add_decor_box(Vector3(0.54, 0.12, 0.54), Vector3(px, 0.09, 12.2), _mat_concrete)
		_add_decor_box(Vector3(0.18, 0.24, 5.8), Vector3(px, 4.18, 14.9), _mat_steel)

	_add_decor_box(Vector3(31.4, 0.16, 7.2), Vector3(0, 4.36, 14.9), _mat_roof, Vector3(3.5, 0, 0))
	for rx in range(-14, 15, 4):
		_add_decor_box(Vector3(0.14, 0.22, 7.3), Vector3(float(rx), 4.46, 14.9), _mat_steel, Vector3(3.5, 0, 0))

	# Firing lane stacked burlap sandbag walls (smooth capsules!)
	for lx in [-11.5, -3.5, 4.5, 12.5]:
		_add_sandbag_wall(Vector3(lx, 0.0, 4.8), 2.85, 3)


func _build_cover_courtyard() -> void:
	# Midfield crates, Jersey barriers, and ribbed steel drums
	_add_crate(Vector3(1.6, 1.4, 1.6), Vector3(-13.5, 0.7, -3.5), 0)
	_add_crate(Vector3(1.2, 1.1, 1.2), Vector3(-11.8, 0.55, -2.8), 18)
	_add_crate(Vector3(1.2, 1.1, 1.2), Vector3(-13.4, 1.95, -3.5), -12)

	_add_jersey_barrier(Vector3(-5.2, 0.0, -4.5), 3.6)
	_add_jersey_barrier(Vector3(6.2, 0.0, -6.0), 3.6)

	_add_crate(Vector3(1.5, 1.3, 1.5), Vector3(13.8, 0.65, -2.5), 10)
	_add_drum(Vector3(12.2, 0.0, -3.6), _mat_drum_red)
	_add_drum(Vector3(11.4, 0.0, -2.9), _mat_drum_olive)
	_add_drum(Vector3(-8.2, 0.0, 0.5), _mat_drum_red)
	_add_drum(Vector3(-7.4, 0.0, 1.1), _mat_drum_olive)

	# Firing lane guide stripes
	for sx in [-12.0, -4.0, 4.0, 12.0]:
		_add_decor_box(Vector3(0.14, 0.03, 42.0), Vector3(sx, 0.015, -18.0), _mat_hazard)


func _build_watchtower() -> void:
	var tx := 20.5
	var tz := 6.0
	for ox in [-1.6, 1.6]:
		for oz in [-1.6, 1.6]:
			_add_solid_box(Vector3(0.28, 5.2, 0.28), Vector3(tx + ox, 2.6, tz + oz), _mat_steel)
	# Cross-bracing struts
	_add_decor_box(Vector3(0.10, 4.4, 0.10), Vector3(tx, 2.6, tz + 1.6), _mat_steel, Vector3(0, 0, 38))
	_add_decor_box(Vector3(0.10, 4.4, 0.10), Vector3(tx, 2.6, tz + 1.6), _mat_steel, Vector3(0, 0, -38))
	_add_decor_box(Vector3(0.10, 4.4, 0.10), Vector3(tx - 1.6, 2.6, tz), _mat_steel, Vector3(38, 0, 0))
	_add_decor_box(Vector3(0.10, 4.4, 0.10), Vector3(tx - 1.6, 2.6, tz), _mat_steel, Vector3(-38, 0, 0))

	# Platform deck & booth walls
	_add_decor_box(Vector3(4.2, 0.28, 4.2), Vector3(tx, 5.1, tz), _mat_concrete)
	_add_decor_box(Vector3(4.0, 1.0, 0.16), Vector3(tx, 5.75, tz - 1.9), _mat_wall)
	_add_decor_box(Vector3(0.16, 1.0, 4.0), Vector3(tx - 1.9, 5.75, tz), _mat_wall)
	_add_decor_box(Vector3(4.0, 1.0, 0.16), Vector3(tx, 5.75, tz + 1.9), _mat_wall)
	# Roof posts & sloped roof
	for ox in [-1.8, 1.8]:
		for oz in [-1.8, 1.8]:
			_add_decor_box(Vector3(0.14, 2.2, 0.14), Vector3(tx + ox, 6.3, tz + oz), _mat_steel)
	_add_decor_box(Vector3(4.8, 0.22, 4.8), Vector3(tx, 7.5, tz), _mat_roof, Vector3(4, 0, 0))

	# Flagpole + animated red range safety pennant
	_add_decor_box(Vector3(0.08, 2.6, 0.08), Vector3(tx - 1.8, 8.7, tz - 1.8), _mat_steel)
	_flag_mesh = _add_decor_box(Vector3(1.15, 0.56, 0.04), Vector3(tx - 1.2, 9.55, tz - 1.8), _mat_drum_red)


func _build_distance_markers() -> void:
	# Exact distances measured from firing line curb (z = 3.0m)
	var marks := [
		[-12.0, "15M"],
		[-22.0, "25M"],
		[-37.0, "40M"],
	]
	for m in marks:
		var z_pos: float = m[0]
		var txt: String = m[1]
		_add_decor_box(Vector3(48.0, 0.035, 0.26), Vector3(0, 0.018, z_pos + 1.4), _mat_hazard)
		for side in [-18.5, 18.5]:
			_add_decor_box(Vector3(0.14, 2.1, 0.14), Vector3(side, 1.05, z_pos + 1.2), _mat_steel)
			_add_decor_box(Vector3(2.2, 0.76, 0.12), Vector3(side, 2.05, z_pos + 1.2), _mat_steel)
			var lbl := Label3D.new()
			lbl.text = txt
			lbl.font_size = 72
			lbl.pixel_size = 0.008
			lbl.modulate = Color(1.0, 0.86, 0.24)
			lbl.position = Vector3(side, 2.05, z_pos + 1.32)
			add_child(lbl)


func _build_weapon_table() -> void:
	weapon_table = WeaponTable.new()
	weapon_table.position = Vector3(-2.6, 0.08, 7.6)
	weapon_table.rotation_degrees = Vector3(0, 22, 0)
	weapon_table.add_to_group("weapon_tables")
	add_child(weapon_table)


func _add_static_target(pos: Vector3, style: int, knock_down: bool = false, sc: float = 1.0) -> void:
	var t := TargetBase.new()
	t.style = style
	t.knock_down_on_hit = knock_down
	t.target_scale = sc
	t.position = pos
	add_child(t)


func _add_moving_target(pos: Vector3, style: int, range_x: float, speed: float, phase: float, knock_down: bool = false, sc: float = 1.0) -> void:
	_add_decor_box(Vector3(range_x * 2.0 + 1.8, 0.12, 0.42), Vector3(pos.x, 0.06, pos.z), _mat_steel)
	_add_decor_box(Vector3(range_x * 2.0 + 1.6, 0.05, 0.56), Vector3(pos.x, 0.025, pos.z), _mat_hazard)

	var t := TargetMoving.new()
	t.style = style
	t.move_range = range_x
	t.move_speed = speed
	t.phase_offset = phase
	t.knock_down_on_hit = knock_down
	t.target_scale = sc
	t.position = pos
	add_child(t)


func _add_drone_target(pos: Vector3, radius: Vector2, bob: float, speed: float, phase: float, sc: float = 1.0) -> void:
	var d := TargetDrone.new()
	d.orbit_radius = radius
	d.bob_height = bob
	d.orbit_speed = speed
	d.phase_offset = phase
	d.target_scale = sc
	d.position = pos
	add_child(d)


func _build_targets() -> void:
	# --- 15M STATIC CLOSE RANGE ---
	_add_static_target(Vector3(-12.0, 0.0, -12.0), TargetBase.TargetStyle.BULLSEYE, false, 1.0)
	_add_static_target(Vector3(-4.0, 0.0, -12.0), TargetBase.TargetStyle.SILHOUETTE, true, 1.0)
	_add_static_target(Vector3(4.0, 0.0, -12.0), TargetBase.TargetStyle.BULLSEYE, false, 1.0)
	_add_static_target(Vector3(12.0, 0.0, -12.0), TargetBase.TargetStyle.SILHOUETTE, true, 1.0)

	# --- 25M MOVING RAIL TARGETS ---
	_add_moving_target(Vector3(-7.0, 0.0, -22.0), TargetBase.TargetStyle.SILHOUETTE, 5.2, 1.35, 0.0, true, 1.05)
	_add_moving_target(Vector3(7.0, 0.0, -24.5), TargetBase.TargetStyle.BULLSEYE, 5.6, 1.65, 1.8, false, 1.08)

	# Flanking static targets at 25m
	_add_static_target(Vector3(-16.0, 0.0, -23.0), TargetBase.TargetStyle.BULLSEYE, false, 1.15)
	_add_static_target(Vector3(16.0, 0.0, -23.0), TargetBase.TargetStyle.SILHOUETTE, true, 1.12)

	# --- 40M LONG RANGE PRECISION & FAST RAIL ---
	_add_static_target(Vector3(-11.0, 0.0, -37.0), TargetBase.TargetStyle.BULLSEYE, false, 1.35)
	_add_static_target(Vector3(11.0, 0.0, -37.0), TargetBase.TargetStyle.BULLSEYE, false, 1.35)
	_add_moving_target(Vector3(0.0, 0.0, -35.5), TargetBase.TargetStyle.BULLSEYE, 7.5, 2.05, 0.7, false, 1.25)

	# --- OVERHEAD MOVING DRONES ---
	_add_drone_target(Vector3(-7.5, 6.2, -19.0), Vector2(5.2, 2.0), 0.85, 0.78, 0.0, 1.05)
	_add_drone_target(Vector3(8.0, 7.4, -28.0), Vector2(6.5, 2.4), 1.0, 0.92, 2.1, 1.12)
	_add_drone_target(Vector3(0.0, 8.8, -35.0), Vector2(8.5, 1.8), 0.9, 0.65, 4.0, 1.20)
