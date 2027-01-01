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


func _ready() -> void:
	_init_materials()
	_build_ground_and_perimeter()
	_build_firing_deck()
	_build_cover_courtyard()
	_build_watchtower()
	_build_distance_markers()
	_build_targets()


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _make_mat(color: Color, roughness: float = 0.85, metallic: float = 0.05, tex: Texture2D = null, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = uv_scale
	return m


func _init_materials() -> void:
	_mat_sand = _make_mat(Color(1.0, 0.96, 0.88), 0.95, 0.0, _load_tex("res://assets/textures/ground_sand.png"), Vector3(26, 26, 1))
	_mat_concrete = _make_mat(Color(0.92, 0.91, 0.88), 0.86, 0.02, _load_tex("res://assets/textures/ground_concrete.png"), Vector3(12, 6, 1))
	_mat_crate = _make_mat(Color(1.0, 0.95, 0.88), 0.84, 0.0, _load_tex("res://assets/textures/crate_wood.png"), Vector3.ONE)
	_mat_hazard = _make_mat(Color(1.0, 1.0, 1.0), 0.68, 0.12, _load_tex("res://assets/textures/hazard_stripe.png"), Vector3(10, 1, 1))
	_mat_steel = _make_mat(Color(0.26, 0.29, 0.33), 0.45, 0.68)
	_mat_sandbag = _make_mat(Color(0.72, 0.63, 0.45), 0.95, 0.0)
	_mat_wall = _make_mat(Color(0.74, 0.70, 0.62), 0.90, 0.02)
	_mat_roof = _make_mat(Color(0.32, 0.36, 0.28), 0.75, 0.20)
	_mat_drum_red = _make_mat(Color(0.72, 0.22, 0.18), 0.52, 0.35)
	_mat_drum_olive = _make_mat(Color(0.30, 0.36, 0.24), 0.55, 0.32)
	_mat_ridge = _make_mat(Color(0.76, 0.62, 0.44), 0.98, 0.0)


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


func _add_drum(pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, 0.5, 0)
	add_child(body)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.32
	cm.height = 1.0
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.32
	cs.height = 1.0
	col.shape = cs
	body.add_child(col)


func _build_ground_and_perimeter() -> void:
	# Main desert floor
	_add_solid_box(Vector3(160, 0.6, 160), Vector3(0, -0.3, -15), _mat_sand)

	# Concrete perimeter range walls
	_add_solid_box(Vector3(54, 4.2, 1.4), Vector3(0, 2.1, -48), _mat_wall) # backstop berm wall
	_add_solid_box(Vector3(1.4, 3.6, 72), Vector3(-26, 1.8, -12), _mat_wall) # left wall
	_add_solid_box(Vector3(1.4, 3.6, 72), Vector3(26, 1.8, -12), _mat_wall) # right wall
	_add_solid_box(Vector3(54, 3.0, 1.4), Vector3(0, 1.5, 22), _mat_wall) # rear wall

	# Earthen backstop berm slope behind long-range targets
	_add_decor_box(Vector3(52, 6.2, 9.0), Vector3(0, 1.2, -52), _mat_ridge, Vector3(22, 0, 0))

	# Distant scenic desert mountain ridges around horizon
	var ridge_data := [
		[Vector3(-42, 6, -78), Vector3(44, 16, 22), Vector3(0, 14, 0)],
		[Vector3(2, 9, -86), Vector3(56, 22, 24), Vector3(0, -6, 0)],
		[Vector3(48, 7, -74), Vector3(46, 18, 22), Vector3(0, -18, 0)],
		[Vector3(-68, 6, -24), Vector3(22, 15, 76), Vector3(0, 10, 0)],
		[Vector3(68, 7, -18), Vector3(22, 17, 74), Vector3(0, -10, 0)],
	]
	for rd in ridge_data:
		_add_decor_box(rd[1], rd[0], _mat_ridge, rd[2])


func _build_firing_deck() -> void:
	# Concrete firing pad
	_add_decor_box(Vector3(46, 0.08, 16), Vector3(0, 0.04, 11), _mat_concrete)
	# Yellow-black hazard firing line curb
	_add_decor_box(Vector3(46, 0.10, 0.65), Vector3(0, 0.05, 3.0), _mat_hazard)

	# Overhead shade canopy behind player start
	for px in [-14.0, -5.0, 5.0, 14.0]:
		_add_solid_box(Vector3(0.28, 4.2, 0.28), Vector3(px, 2.1, 17.5), _mat_steel)
		_add_solid_box(Vector3(0.28, 4.2, 0.28), Vector3(px, 2.1, 12.2), _mat_steel)
	_add_decor_box(Vector3(31.0, 0.22, 7.2), Vector3(0, 4.25, 14.8), _mat_roof, Vector3(4, 0, 0))

	# Firing lane sandbag low cover (player can crouch behind or walk around!)
	for lx in [-11.5, -3.5, 4.5, 12.5]:
		_add_solid_box(Vector3(2.8, 0.72, 0.75), Vector3(lx, 0.36, 4.8), _mat_sandbag)
		_add_decor_box(Vector3(2.5, 0.32, 0.62), Vector3(lx, 0.84, 4.8), _mat_sandbag)


func _build_cover_courtyard() -> void:
	# Midfield crates & barriers for testing 360-degree movement and cover shooting
	_add_solid_box(Vector3(1.6, 1.4, 1.6), Vector3(-13.5, 0.7, -3.5), _mat_crate)
	_add_solid_box(Vector3(1.2, 1.1, 1.2), Vector3(-11.8, 0.55, -2.8), _mat_crate, Vector3(0, 18, 0))
	_add_solid_box(Vector3(1.2, 1.1, 1.2), Vector3(-13.4, 1.95, -3.5), _mat_crate, Vector3(0, -12, 0))

	_add_solid_box(Vector3(3.4, 1.05, 0.7), Vector3(-5.2, 0.525, -4.5), _mat_wall)
	_add_solid_box(Vector3(3.4, 1.05, 0.7), Vector3(6.0, 0.525, -6.0), _mat_wall)

	_add_solid_box(Vector3(1.5, 1.3, 1.5), Vector3(13.8, 0.65, -2.5), _mat_crate, Vector3(0, 10, 0))
	_add_drum(Vector3(12.2, 0.0, -3.6), _mat_drum_red)
	_add_drum(Vector3(11.4, 0.0, -2.9), _mat_drum_olive)
	_add_drum(Vector3(-8.2, 0.0, 0.5), _mat_drum_red)
	_add_drum(Vector3(-7.4, 0.0, 1.1), _mat_drum_olive)

	# Lane stripes painted toward the range
	for sx in [-12.0, -4.0, 4.0, 12.0]:
		_add_decor_box(Vector3(0.16, 0.04, 42.0), Vector3(sx, 0.02, -19.0), _mat_hazard)


func _build_watchtower() -> void:
	var tx := 20.5
	var tz := 6.0
	for ox in [-1.6, 1.6]:
		for oz in [-1.6, 1.6]:
			_add_solid_box(Vector3(0.28, 5.2, 0.28), Vector3(tx + ox, 2.6, tz + oz), _mat_steel)
	# Platform deck & booth walls
	_add_decor_box(Vector3(4.0, 0.28, 4.0), Vector3(tx, 5.1, tz), _mat_concrete)
	_add_decor_box(Vector3(4.0, 1.0, 0.16), Vector3(tx, 5.75, tz - 1.9), _mat_wall)
	_add_decor_box(Vector3(0.16, 1.0, 4.0), Vector3(tx - 1.9, 5.75, tz), _mat_wall)
	_add_decor_box(Vector3(4.0, 1.0, 0.16), Vector3(tx, 5.75, tz + 1.9), _mat_wall)
	# Roof posts & roof
	for ox in [-1.8, 1.8]:
		for oz in [-1.8, 1.8]:
			_add_decor_box(Vector3(0.14, 2.2, 0.14), Vector3(tx + ox, 6.3, tz + oz), _mat_steel)
	_add_decor_box(Vector3(4.6, 0.22, 4.6), Vector3(tx, 7.5, tz), _mat_roof)


func _build_distance_markers() -> void:
	var marks := [
		[-15.0, "15M"],
		[-25.0, "25M"],
		[-38.0, "40M"],
	]
	for m in marks:
		var z_pos: float = m[0]
		var txt: String = m[1]
		# Ground painted line
		_add_decor_box(Vector3(48.0, 0.04, 0.25), Vector3(0, 0.02, z_pos + 1.6), _mat_hazard)
		# Left & right signposts
		for side in [-18.5, 18.5]:
			_add_decor_box(Vector3(0.14, 2.0, 0.14), Vector3(side, 1.0, z_pos + 1.2), _mat_steel)
			_add_decor_box(Vector3(2.1, 0.72, 0.12), Vector3(side, 2.0, z_pos + 1.2), _mat_steel)
			var lbl := Label3D.new()
			lbl.text = txt
			lbl.font_size = 72
			lbl.pixel_size = 0.008
			lbl.modulate = Color(1.0, 0.86, 0.24)
			lbl.position = Vector3(side, 2.0, z_pos + 1.32)
			add_child(lbl)


func _add_static_target(pos: Vector3, style: int, knock_down: bool = false, sc: float = 1.0) -> void:
	var t := TargetBase.new()
	t.style = style
	t.knock_down_on_hit = knock_down
	t.target_scale = sc
	t.position = pos
	add_child(t)


func _add_moving_target(pos: Vector3, style: int, range_x: float, speed: float, phase: float, knock_down: bool = false, sc: float = 1.0) -> void:
	# Build steel rail track on ground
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
	# --- 15m STATIC CLOSE RANGE ---
	_add_static_target(Vector3(-12.0, 0.0, -15.0), TargetBase.TargetStyle.BULLSEYE, false, 1.0)
	_add_static_target(Vector3(-4.0, 0.0, -15.0), TargetBase.TargetStyle.SILHOUETTE, true, 1.0)
	_add_static_target(Vector3(4.0, 0.0, -15.0), TargetBase.TargetStyle.BULLSEYE, false, 1.0)
	_add_static_target(Vector3(12.0, 0.0, -15.0), TargetBase.TargetStyle.SILHOUETTE, true, 1.0)

	# --- 25m MOVING RAIL TARGETS ---
	_add_moving_target(Vector3(-7.0, 0.0, -24.5), TargetBase.TargetStyle.SILHOUETTE, 5.2, 1.35, 0.0, true, 1.05)
	_add_moving_target(Vector3(7.0, 0.0, -27.0), TargetBase.TargetStyle.BULLSEYE, 5.6, 1.65, 1.8, false, 1.08)

	# Flanking static targets at 25m
	_add_static_target(Vector3(-16.0, 0.0, -25.5), TargetBase.TargetStyle.BULLSEYE, false, 1.15)
	_add_static_target(Vector3(16.0, 0.0, -25.5), TargetBase.TargetStyle.SILHOUETTE, true, 1.12)

	# --- 40m LONG RANGE PRECISION & FAST RAIL ---
	_add_static_target(Vector3(-11.0, 0.0, -38.0), TargetBase.TargetStyle.BULLSEYE, false, 1.35)
	_add_static_target(Vector3(11.0, 0.0, -38.0), TargetBase.TargetStyle.BULLSEYE, false, 1.35)
	_add_moving_target(Vector3(0.0, 0.0, -36.5), TargetBase.TargetStyle.BULLSEYE, 7.5, 2.05, 0.7, false, 1.25)

	# --- OVERHEAD MOVING DRONES ---
	_add_drone_target(Vector3(-7.5, 6.2, -20.0), Vector2(5.2, 2.0), 0.85, 0.78, 0.0, 1.05)
	_add_drone_target(Vector3(8.0, 7.4, -29.0), Vector2(6.5, 2.4), 1.0, 0.92, 2.1, 1.12)
	_add_drone_target(Vector3(0.0, 8.8, -36.0), Vector2(8.5, 1.8), 0.9, 0.65, 4.0, 1.20)
