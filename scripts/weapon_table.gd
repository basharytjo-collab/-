extends Node3D
class_name WeaponTable

# Slot dictionary keys: kind ("weapon" | "grenade"), item_id, label, accent, anchor, ring, local_pos
var slots: Array[Dictionary] = []
var _highlighted_idx: int = -1
var _pulse_time: float = 0.0
var _shared_mats: Dictionary = {}


static func _load_tex_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func create_weapon_materials() -> Dictionary:
	var metal_tex: Texture2D = _load_tex_safe("res://assets/textures/metal_matte.png")
	var metal_rough: Texture2D = _load_tex_safe("res://assets/textures/metal_matte_rough.png")
	var wood_tex: Texture2D = _load_tex_safe("res://assets/textures/crate_wood.png")

	var mat_gunmetal: StandardMaterial3D = StandardMaterial3D.new()
	mat_gunmetal.albedo_color = Color(0.24, 0.26, 0.29)
	mat_gunmetal.metallic = 0.78
	mat_gunmetal.roughness = 0.42
	if metal_tex != null:
		mat_gunmetal.albedo_texture = metal_tex
	if metal_rough != null:
		mat_gunmetal.roughness_texture = metal_rough

	var mat_polymer: StandardMaterial3D = StandardMaterial3D.new()
	mat_polymer.albedo_color = Color(0.11, 0.12, 0.13)
	mat_polymer.metallic = 0.12
	mat_polymer.roughness = 0.72

	var mat_tan: StandardMaterial3D = StandardMaterial3D.new()
	mat_tan.albedo_color = Color(0.46, 0.39, 0.29)
	mat_tan.metallic = 0.05
	mat_tan.roughness = 0.68

	var mat_olive: StandardMaterial3D = StandardMaterial3D.new()
	mat_olive.albedo_color = Color(0.27, 0.33, 0.21)
	mat_olive.metallic = 0.15
	mat_olive.roughness = 0.65

	var mat_wood: StandardMaterial3D = StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.55, 0.36, 0.22)
	mat_wood.roughness = 0.62
	if wood_tex != null:
		mat_wood.albedo_texture = wood_tex
		mat_wood.uv1_scale = Vector3(1.8, 1.8, 1.8)

	var mat_steel_bright: StandardMaterial3D = StandardMaterial3D.new()
	mat_steel_bright.albedo_color = Color(0.56, 0.59, 0.63)
	mat_steel_bright.metallic = 0.88
	mat_steel_bright.roughness = 0.28

	var mat_brass: StandardMaterial3D = StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.84, 0.68, 0.26)
	mat_brass.metallic = 0.85
	mat_brass.roughness = 0.30

	var mat_glass: StandardMaterial3D = StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.22, 0.56, 0.78, 0.62)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.metallic = 0.4
	mat_glass.roughness = 0.08

	var mat_dot_green: StandardMaterial3D = StandardMaterial3D.new()
	mat_dot_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_dot_green.albedo_color = Color(0.25, 1.0, 0.45)

	var mat_frag_band: StandardMaterial3D = StandardMaterial3D.new()
	mat_frag_band.albedo_color = Color(0.92, 0.72, 0.18)
	mat_frag_band.roughness = 0.45

	var mat_smoke_body: StandardMaterial3D = StandardMaterial3D.new()
	mat_smoke_body.albedo_color = Color(0.32, 0.35, 0.38)
	mat_smoke_body.metallic = 0.55
	mat_smoke_body.roughness = 0.45

	var mat_smoke_band: StandardMaterial3D = StandardMaterial3D.new()
	mat_smoke_band.albedo_color = Color(0.32, 0.72, 0.92)
	mat_smoke_band.roughness = 0.42

	var mat_red_shell: StandardMaterial3D = StandardMaterial3D.new()
	mat_red_shell.albedo_color = Color(0.76, 0.16, 0.14)
	mat_red_shell.roughness = 0.42

	return {
		"gunmetal": mat_gunmetal,
		"polymer": mat_polymer,
		"tan": mat_tan,
		"olive": mat_olive,
		"wood": mat_wood,
		"steel": mat_steel_bright,
		"brass": mat_brass,
		"glass": mat_glass,
		"dot_green": mat_dot_green,
		"frag_band": mat_frag_band,
		"smoke_body": mat_smoke_body,
		"smoke_band": mat_smoke_band,
		"red_shell": mat_red_shell,
	}


static func _w_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _w_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 16) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _w_cap(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	cap.radial_segments = 14
	cap.rings = 6
	mi.mesh = cap
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func build_weapon_model(weapon_id: int, mats: Dictionary) -> Dictionary:
	var root: Node3D = Node3D.new()
	var muzzle_local: Vector3 = Vector3(0.0, 0.04, -0.78)
	var m_gun: Material = mats["gunmetal"] as Material
	var m_poly: Material = mats["polymer"] as Material
	var m_tan: Material = mats["tan"] as Material
	var m_olive: Material = mats["olive"] as Material
	var m_wood: Material = mats["wood"] as Material
	var m_steel: Material = mats["steel"] as Material
	var m_brass: Material = mats["brass"] as Material
	var m_glass: Material = mats["glass"] as Material
	var m_dot: Material = mats["dot_green"] as Material
	var m_red: Material = mats["red_shell"] as Material
	var m_band: Material = mats["frag_band"] as Material

	match weapon_id:
		WeaponData.WeaponId.ASSAULT_RIFLE:
			# M4A1 Tactical Carbine (forward is -Z)
			_w_box(root, Vector3(0.046, 0.092, 0.19), Vector3(0.0, 0.015, 0.25), m_tan) # stock body
			_w_cap(root, 0.025, 0.18, Vector3(0.0, 0.056, 0.25), m_tan, Vector3(90.0, 0.0, 0.0)) # cheek rest
			_w_box(root, Vector3(0.056, 0.125, 0.032), Vector3(0.0, -0.002, 0.355), m_poly) # buttpad
			_w_cyl(root, 0.019, 0.019, 0.18, Vector3(0.0, 0.032, 0.16), m_gun, Vector3(90.0, 0.0, 0.0)) # buffer tube
			_w_box(root, Vector3(0.068, 0.105, 0.30), Vector3(0.0, 0.028, 0.0), m_gun) # receiver
			_w_box(root, Vector3(0.042, 0.022, 0.32), Vector3(0.0, 0.088, -0.01), m_poly) # top rail
			_w_box(root, Vector3(0.042, 0.072, 0.082), Vector3(0.0, -0.092, -0.082), m_gun, Vector3(-16.0, 0.0, 0.0)) # mag upper
			_w_box(root, Vector3(0.040, 0.115, 0.072), Vector3(0.0, -0.158, -0.112), m_poly, Vector3(-24.0, 0.0, 0.0)) # mag lower
			_w_cap(root, 0.022, 0.135, Vector3(0.0, -0.068, 0.088), m_poly, Vector3(20.0, 0.0, 0.0)) # grip
			# Handguard + vents + foregrip
			_w_cyl(root, 0.032, 0.034, 0.30, Vector3(0.0, 0.042, -0.28), m_tan, Vector3(90.0, 0.0, 0.0), 10)
			_w_box(root, Vector3(0.068, 0.026, 0.28), Vector3(0.0, 0.042, -0.28), m_poly) # side rail strip
			_w_cap(root, 0.018, 0.115, Vector3(0.0, -0.045, -0.29), m_poly, Vector3(6.0, 0.0, 0.0)) # vertical grip
			# Barrel & muzzle brake
			_w_cyl(root, 0.014, 0.016, 0.36, Vector3(0.0, 0.042, -0.53), m_gun, Vector3(90.0, 0.0, 0.0))
			_w_box(root, Vector3(0.026, 0.056, 0.036), Vector3(0.0, 0.058, -0.45), m_poly) # front sight block
			_w_cyl(root, 0.021, 0.021, 0.085, Vector3(0.0, 0.042, -0.71), m_poly, Vector3(90.0, 0.0, 0.0)) # flash hider
			# Holographic optic
			_w_box(root, Vector3(0.054, 0.066, 0.098), Vector3(0.0, 0.125, 0.01), m_poly)
			_w_box(root, Vector3(0.042, 0.042, 0.010), Vector3(0.0, 0.128, 0.058), m_glass)
			_w_box(root, Vector3(0.010, 0.010, 0.008), Vector3(0.0, 0.128, 0.056), m_dot)
			muzzle_local = Vector3(0.0, 0.042, -0.78)

		WeaponData.WeaponId.SNIPER_RIFLE:
			# M24 Precision Sniper Rifle with scope & bipod
			_w_box(root, Vector3(0.056, 0.11, 0.34), Vector3(0.0, 0.012, 0.25), m_wood) # rear stock
			_w_cap(root, 0.027, 0.15, Vector3(0.0, 0.072, 0.22), m_poly, Vector3(90.0, 0.0, 0.0)) # cheek riser
			_w_box(root, Vector3(0.060, 0.132, 0.036), Vector3(0.0, 0.006, 0.42), m_poly) # recoil pad
			_w_box(root, Vector3(0.062, 0.092, 0.38), Vector3(0.0, 0.028, -0.08), m_wood) # chassis forend
			_w_cyl(root, 0.024, 0.024, 0.28, Vector3(0.0, 0.062, -0.04), m_gun, Vector3(90.0, 0.0, 0.0)) # cylindrical action
			_w_box(root, Vector3(0.036, 0.08, 0.068), Vector3(0.0, -0.048, -0.08), m_poly) # box mag
			# Bolt handle
			_w_cyl(root, 0.007, 0.007, 0.065, Vector3(0.038, 0.062, 0.06), m_steel, Vector3(0.0, 0.0, 70.0))
			_w_cyl(root, 0.014, 0.014, 0.024, Vector3(0.068, 0.050, 0.06), m_poly, Vector3(0.0, 0.0, 70.0))
			# Heavy long fluted barrel + muzzle brake
			_w_cyl(root, 0.015, 0.020, 0.72, Vector3(0.0, 0.062, -0.52), m_gun, Vector3(90.0, 0.0, 0.0))
			_w_box(root, Vector3(0.042, 0.036, 0.095), Vector3(0.0, 0.062, -0.90), m_poly) # muzzle brake
			# High-magnification telescopic scope
			_w_cyl(root, 0.020, 0.020, 0.30, Vector3(0.0, 0.132, -0.05), m_poly, Vector3(90.0, 0.0, 0.0))
			_w_cyl(root, 0.034, 0.022, 0.12, Vector3(0.0, 0.132, -0.25), m_poly, Vector3(90.0, 0.0, 0.0)) # objective bell
			_w_cyl(root, 0.026, 0.020, 0.09, Vector3(0.0, 0.132, 0.13), m_poly, Vector3(90.0, 0.0, 0.0)) # eyepiece
			_w_cyl(root, 0.030, 0.030, 0.008, Vector3(0.0, 0.132, -0.312), m_glass, Vector3(90.0, 0.0, 0.0))
			_w_cyl(root, 0.011, 0.011, 0.024, Vector3(0.0, 0.158, -0.04), m_steel) # elevation turret
			# Scope mounts
			_w_box(root, Vector3(0.032, 0.056, 0.026), Vector3(0.0, 0.102, 0.02), m_gun)
			_w_box(root, Vector3(0.032, 0.056, 0.026), Vector3(0.0, 0.102, -0.14), m_gun)
			# Folded bipod legs
			_w_cyl(root, 0.009, 0.009, 0.24, Vector3(-0.048, -0.012, -0.44), m_gun, Vector3(84.0, 12.0, 0.0))
			_w_cyl(root, 0.009, 0.009, 0.24, Vector3(0.048, -0.012, -0.44), m_gun, Vector3(84.0, -12.0, 0.0))
			muzzle_local = Vector3(0.0, 0.062, -0.98)

		WeaponData.WeaponId.SHOTGUN:
			# M870 Tactical Pump Shotgun
			_w_cap(root, 0.028, 0.24, Vector3(0.0, -0.015, 0.24), m_poly, Vector3(78.0, 0.0, 0.0)) # angled stock
			_w_box(root, Vector3(0.056, 0.125, 0.032), Vector3(0.0, -0.030, 0.36), m_poly) # pad
			_w_box(root, Vector3(0.060, 0.10, 0.26), Vector3(0.0, 0.036, 0.0), m_gun) # receiver
			_w_box(root, Vector3(0.012, 0.038, 0.088), Vector3(0.030, 0.048, -0.01), m_steel) # bolt port
			# Side shell saddle (red 12-gauge shells)
			for i: int in range(4):
				_w_cyl(root, 0.011, 0.011, 0.068, Vector3(-0.038, 0.028, -0.06 + float(i) * 0.032), m_red)
				_w_cyl(root, 0.0115, 0.0115, 0.014, Vector3(-0.038, -0.005, -0.06 + float(i) * 0.032), m_brass)
			# Heavy barrel + magazine tube
			_w_cyl(root, 0.018, 0.020, 0.58, Vector3(0.0, 0.066, -0.40), m_gun, Vector3(90.0, 0.0, 0.0))
			_w_cyl(root, 0.016, 0.016, 0.50, Vector3(0.0, 0.024, -0.36), m_gun, Vector3(90.0, 0.0, 0.0))
			# Ribbed wood/tactical pump forend
			_w_cyl(root, 0.030, 0.030, 0.22, Vector3(0.0, 0.022, -0.32), m_wood, Vector3(90.0, 0.0, 0.0), 12)
			# Barrel clamp + brass front bead
			_w_box(root, Vector3(0.036, 0.082, 0.026), Vector3(0.0, 0.046, -0.58), m_poly)
			_w_cyl(root, 0.006, 0.006, 0.018, Vector3(0.0, 0.090, -0.66), m_brass)
			muzzle_local = Vector3(0.0, 0.066, -0.73)

		WeaponData.WeaponId.PISTOL:
			# M9 Tactical Sidearm with micro red-dot & rail light
			_w_box(root, Vector3(0.040, 0.048, 0.23), Vector3(0.0, 0.056, -0.08), m_gun) # slide
			_w_box(root, Vector3(0.034, 0.032, 0.22), Vector3(0.0, 0.020, -0.07), m_poly) # lower frame
			_w_cap(root, 0.021, 0.135, Vector3(0.0, -0.042, 0.018), m_poly, Vector3(18.0, 0.0, 0.0)) # grip
			_w_box(root, Vector3(0.038, 0.012, 0.048), Vector3(0.0, -0.096, 0.036), m_steel, Vector3(18.0, 0.0, 0.0)) # mag base
			_w_cyl(root, 0.011, 0.011, 0.072, Vector3(0.0, 0.054, -0.225), m_steel, Vector3(90.0, 0.0, 0.0)) # threaded barrel
			_w_cyl(root, 0.015, 0.015, 0.075, Vector3(0.0, -0.010, -0.14), m_poly, Vector3(90.0, 0.0, 0.0)) # rail flashlight
			# Micro red-dot optic
			_w_box(root, Vector3(0.032, 0.026, 0.042), Vector3(0.0, 0.094, -0.02), m_poly)
			_w_box(root, Vector3(0.024, 0.020, 0.006), Vector3(0.0, 0.094, 0.001), m_glass)
			_w_box(root, Vector3(0.007, 0.007, 0.006), Vector3(0.0, 0.094, 0.0), m_dot)
			muzzle_local = Vector3(0.0, 0.054, -0.29)

		WeaponData.WeaponId.GRENADE_LAUNCHER:
			# M32 Handheld 6-Round Revolving Grenade Launcher (mobile-optimized primitives)
			# Collapsible rifle-style stock & buttpad
			_w_cyl(root, 0.018, 0.018, 0.24, Vector3(0.0, 0.034, 0.22), m_gun, Vector3(90.0, 0.0, 0.0), 10)
			_w_box(root, Vector3(0.044, 0.085, 0.14), Vector3(0.0, 0.024, 0.28), m_poly)
			_w_box(root, Vector3(0.058, 0.132, 0.032), Vector3(0.0, 0.005, 0.36), m_poly)
			# Receiver frame & rear pistol grip
			_w_box(root, Vector3(0.078, 0.115, 0.20), Vector3(0.0, 0.026, 0.02), m_gun)
			_w_cap(root, 0.024, 0.14, Vector3(0.0, -0.068, 0.088), m_poly, Vector3(20.0, 0.0, 0.0))
			# Revolving 6-chamber cylinder drum + visible brass/olive 40mm chamber rims
			_w_cyl(root, 0.084, 0.084, 0.17, Vector3(0.0, 0.018, -0.135), m_gun, Vector3(90.0, 0.0, 0.0), 12)
			_w_cyl(root, 0.086, 0.086, 0.022, Vector3(0.0, 0.018, -0.065), m_poly, Vector3(90.0, 0.0, 0.0), 12)
			_w_cyl(root, 0.086, 0.086, 0.022, Vector3(0.0, 0.018, -0.205), m_poly, Vector3(90.0, 0.0, 0.0), 12)
			for i: int in range(6):
				var ang: float = TAU * float(i) / 6.0
				var cx: float = cos(ang) * 0.052
				var cy: float = 0.018 + sin(ang) * 0.052
				_w_cyl(root, 0.020, 0.020, 0.18, Vector3(cx, cy, -0.135), m_olive, Vector3(90.0, 0.0, 0.0), 8)
				_w_cyl(root, 0.021, 0.021, 0.016, Vector3(cx, cy, -0.048), m_brass, Vector3(90.0, 0.0, 0.0), 8)
			# Short wide 40mm barrel + flared muzzle collar
			_w_cyl(root, 0.036, 0.040, 0.30, Vector3(0.0, 0.052, -0.37), m_gun, Vector3(90.0, 0.0, 0.0), 12)
			_w_cyl(root, 0.046, 0.044, 0.045, Vector3(0.0, 0.052, -0.50), m_poly, Vector3(90.0, 0.0, 0.0), 12)
			_w_cyl(root, 0.041, 0.041, 0.018, Vector3(0.0, 0.052, -0.46), m_band, Vector3(90.0, 0.0, 0.0), 12)
			# Lower barrel shroud + vertical foregrip
			_w_box(root, Vector3(0.052, 0.036, 0.24), Vector3(0.0, 0.008, -0.33), m_poly)
			_w_cap(root, 0.021, 0.12, Vector3(0.0, -0.056, -0.34), m_poly, Vector3(8.0, 0.0, 0.0))
			# Top rail + compact reflex/leaf sight
			_w_box(root, Vector3(0.044, 0.022, 0.36), Vector3(0.0, 0.105, -0.14), m_poly)
			_w_box(root, Vector3(0.042, 0.048, 0.072), Vector3(0.0, 0.134, -0.04), m_poly)
			_w_box(root, Vector3(0.032, 0.030, 0.008), Vector3(0.0, 0.136, -0.002), m_glass)
			_w_box(root, Vector3(0.009, 0.009, 0.006), Vector3(0.0, 0.136, -0.004), m_dot)
			muzzle_local = Vector3(0.0, 0.052, -0.56)

	return {"node": root, "muzzle_local": muzzle_local}


static func build_grenade_model(gtype: int, mats: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	var m_steel: Material = mats["steel"] as Material
	var m_brass: Material = mats["brass"] as Material

	if gtype == WeaponData.GrenadeType.FRAG:
		var m_olive: Material = mats["olive"] as Material
		var m_band: Material = mats["frag_band"] as Material
		# Ribbed M67 spherical body
		var body: MeshInstance3D = MeshInstance3D.new()
		var sp: SphereMesh = SphereMesh.new()
		sp.radius = 0.068
		sp.height = 0.146
		sp.radial_segments = 16
		sp.rings = 10
		body.mesh = sp
		body.material_override = m_olive
		root.add_child(body)
		# Yellow hazard identification band
		_w_cyl(root, 0.070, 0.070, 0.016, Vector3(0.0, 0.018, 0.0), m_band, Vector3.ZERO, 16)
		# Top fuse neck & lever spoon
		_w_cyl(root, 0.024, 0.028, 0.046, Vector3(0.0, 0.088, 0.0), m_steel, Vector3.ZERO, 12)
		_w_box(root, Vector3(0.016, 0.095, 0.012), Vector3(0.045, 0.048, 0.0), m_steel, Vector3(0.0, 0.0, -24.0))
		# Pull ring
		_w_cyl(root, 0.020, 0.020, 0.006, Vector3(-0.028, 0.092, 0.014), m_brass, Vector3(90.0, 0.0, 0.0), 12)
	else:
		var m_body: Material = mats["smoke_body"] as Material
		var m_band: Material = mats["smoke_band"] as Material
		# Cylindrical smoke canister
		_w_cyl(root, 0.052, 0.052, 0.19, Vector3(0.0, 0.0, 0.0), m_body, Vector3.ZERO, 18)
		_w_cyl(root, 0.054, 0.054, 0.044, Vector3(0.0, 0.028, 0.0), m_band, Vector3.ZERO, 18)
		_w_cyl(root, 0.054, 0.054, 0.018, Vector3(0.0, -0.058, 0.0), m_band, Vector3.ZERO, 18)
		# Top fuse collar & spoon
		_w_cyl(root, 0.022, 0.026, 0.040, Vector3(0.0, 0.112, 0.0), m_steel, Vector3.ZERO, 12)
		_w_box(root, Vector3(0.014, 0.105, 0.010), Vector3(0.042, 0.070, 0.0), m_steel, Vector3(0.0, 0.0, -18.0))
		_w_cyl(root, 0.018, 0.018, 0.005, Vector3(-0.028, 0.116, 0.010), m_brass, Vector3(90.0, 0.0, 0.0), 12)

	return root


func _ready() -> void:
	_shared_mats = create_weapon_materials()
	_build_table_structure()
	_populate_items()


func _add_solid_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	add_child(body)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	return body


func _add_decor_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _w_box(self, size, pos, mat, rot_deg)


func _build_table_structure() -> void:
	var wood_tex: Texture2D = _load_tex_safe("res://assets/textures/crate_wood.png")
	var wood_nrm: Texture2D = _load_tex_safe("res://assets/textures/crate_wood_normal.png")
	var wood_rgh: Texture2D = _load_tex_safe("res://assets/textures/crate_wood_rough.png")

	var mat_top: StandardMaterial3D = StandardMaterial3D.new()
	mat_top.albedo_color = Color(0.68, 0.56, 0.44)
	mat_top.roughness = 0.72
	if wood_tex != null:
		mat_top.albedo_texture = wood_tex
		mat_top.uv1_scale = Vector3(2.8, 1.0, 1.0)
	if wood_nrm != null:
		mat_top.normal_enabled = true
		mat_top.normal_texture = wood_nrm
		mat_top.normal_scale = 0.8
	if wood_rgh != null:
		mat_top.roughness_texture = wood_rgh

	var mat_frame: StandardMaterial3D = _shared_mats["gunmetal"] as StandardMaterial3D
	var mat_mat: StandardMaterial3D = StandardMaterial3D.new()
	mat_mat.albedo_color = Color(0.11, 0.13, 0.15)
	mat_mat.roughness = 0.90

	var mat_accent: StandardMaterial3D = StandardMaterial3D.new()
	mat_accent.albedo_color = Color(0.92, 0.70, 0.20)
	mat_accent.roughness = 0.48

	var mat_light: StandardMaterial3D = StandardMaterial3D.new()
	mat_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_light.albedo_color = Color(1.0, 0.93, 0.78)

	# Heavy tabletop (4.5m x 1.04m at y=0.88) sized to fit 5 weapons + throwables cleanly
	_add_solid_box(Vector3(4.5, 0.08, 1.04), Vector3(0.0, 0.88, 0.0), mat_top)
	# Steel rim trim around tabletop
	_add_decor_box(Vector3(4.56, 0.095, 0.045), Vector3(0.0, 0.88, 0.52), mat_frame)
	_add_decor_box(Vector3(4.56, 0.095, 0.045), Vector3(0.0, 0.88, -0.52), mat_frame)
	_add_decor_box(Vector3(0.045, 0.095, 1.08), Vector3(-2.26, 0.88, 0.0), mat_frame)
	_add_decor_box(Vector3(0.045, 0.095, 1.08), Vector3(2.26, 0.88, 0.0), mat_frame)
	# Rubber armory mat on top
	_add_decor_box(Vector3(4.24, 0.016, 0.82), Vector3(0.0, 0.926, 0.0), mat_mat)
	# Subtle yellow edge strip
	_add_decor_box(Vector3(4.24, 0.012, 0.03), Vector3(0.0, 0.93, 0.42), mat_accent)

	# 4 Tubular steel legs + lower crossbars + leveling feet
	for lx: float in [-2.02, 2.02]:
		for lz: float in [-0.38, 0.38]:
			_w_cyl(self, 0.038, 0.038, 0.86, Vector3(lx, 0.43, lz), mat_frame)
			_w_cyl(self, 0.068, 0.072, 0.035, Vector3(lx, 0.018, lz), mat_frame)
		_w_cyl(self, 0.025, 0.025, 0.78, Vector3(lx, 0.24, 0.0), mat_frame, Vector3(90.0, 0.0, 0.0))
	_w_cyl(self, 0.026, 0.026, 4.04, Vector3(0.0, 0.24, -0.34), mat_frame, Vector3(0.0, 0.0, 90.0))

	# Under-table ammo crate storage shelf
	_add_decor_box(Vector3(3.96, 0.035, 0.68), Vector3(0.0, 0.26, 0.0), mat_top)
	_add_decor_box(Vector3(0.56, 0.34, 0.40), Vector3(-1.3, 0.44, 0.0), _shared_mats["olive"] as Material)
	_add_decor_box(Vector3(0.56, 0.34, 0.40), Vector3(1.15, 0.44, 0.0), _shared_mats["olive"] as Material)

	# Tactical rack overhead arch + subtle header sign
	for lx: float in [-2.10, 2.10]:
		_w_cyl(self, 0.028, 0.028, 1.25, Vector3(lx, 1.50, -0.44), mat_frame)
	_w_cyl(self, 0.024, 0.024, 4.24, Vector3(0.0, 2.12, -0.44), mat_frame, Vector3(0.0, 0.0, 90.0))
	_add_decor_box(Vector3(2.4, 0.28, 0.06), Vector3(0.0, 2.12, -0.40), mat_frame)
	_add_decor_box(Vector3(2.0, 0.035, 0.06), Vector3(0.0, 1.96, -0.36), mat_light)

	var sign_lbl: Label3D = Label3D.new()
	sign_lbl.text = "ARMORY  •  WEAPONS & THROWABLES"
	sign_lbl.font_size = 44
	sign_lbl.pixel_size = 0.0046
	sign_lbl.modulate = Color(1.0, 0.84, 0.32)
	sign_lbl.position = Vector3(0.0, 2.12, -0.355)
	add_child(sign_lbl)

	# Contact AO shadow patch under table
	var ao: MeshInstance3D = MeshInstance3D.new()
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(5.1, 1.7)
	ao.mesh = qm
	ao.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ao.position = Vector3(0.0, 0.008, 0.0)
	var aomat: StandardMaterial3D = StandardMaterial3D.new()
	aomat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aomat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aomat.albedo_color = Color(0.0, 0.0, 0.0, 0.30)
	ao.material_override = aomat
	add_child(ao)


func _create_slot_ring(pos: Vector3, radius: float, accent: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var tor: TorusMesh = TorusMesh.new()
	tor.inner_radius = radius - 0.022
	tor.outer_radius = radius
	tor.rings = 24
	tor.ring_segments = 8
	mi.mesh = tor
	mi.position = pos
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.32)
	mi.material_override = mat
	add_child(mi)
	return mi


func _add_gun_rack_stand(x_pos: float, mat: Material) -> void:
	_w_box(self, Vector3(0.05, 0.14, 0.24), Vector3(x_pos, 1.00, 0.08), mat)
	_w_box(self, Vector3(0.05, 0.20, 0.24), Vector3(x_pos, 1.03, -0.18), mat)


func _populate_items() -> void:
	var mat_rack: StandardMaterial3D = _shared_mats["polymer"] as StandardMaterial3D

	var weapon_entries: Array[Dictionary] = [
		{"wid": WeaponData.WeaponId.ASSAULT_RIFLE, "x": -1.72, "scale": 1.0, "rot": Vector3(0.0, -14.0, 18.0), "y": 1.13},
		{"wid": WeaponData.WeaponId.SNIPER_RIFLE, "x": -1.04, "scale": 0.90, "rot": Vector3(0.0, -10.0, 18.0), "y": 1.14},
		{"wid": WeaponData.WeaponId.SHOTGUN, "x": -0.34, "scale": 0.98, "rot": Vector3(0.0, -12.0, 18.0), "y": 1.13},
		{"wid": WeaponData.WeaponId.GRENADE_LAUNCHER, "x": 0.34, "scale": 0.95, "rot": Vector3(0.0, -14.0, 16.0), "y": 1.13},
		{"wid": WeaponData.WeaponId.PISTOL, "x": 0.96, "scale": 1.35, "rot": Vector3(0.0, -18.0, 12.0), "y": 1.08},
	]

	for entry: Dictionary in weapon_entries:
		var wid: int = int(entry["wid"])
		var wdata: Dictionary = WeaponData.get_weapon(wid)
		var x: float = float(entry["x"])
		var anchor: Node3D = Node3D.new()
		anchor.position = Vector3(x, float(entry["y"]), 0.02)
		anchor.rotation_degrees = entry["rot"] as Vector3
		anchor.scale = Vector3.ONE * float(entry["scale"])
		add_child(anchor)

		var built: Dictionary = build_weapon_model(wid, _shared_mats)
		anchor.add_child(built["node"] as Node3D)
		_add_gun_rack_stand(x, mat_rack)

		var lbl: Label3D = Label3D.new()
		lbl.text = String(wdata["short"])
		lbl.font_size = 38
		lbl.pixel_size = 0.0036
		lbl.modulate = wdata["accent"] as Color
		lbl.position = Vector3(x, 0.96, 0.43)
		lbl.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
		add_child(lbl)

		var ring: MeshInstance3D = _create_slot_ring(Vector3(x, 0.945, 0.06), 0.24, wdata["accent"] as Color)
		slots.append({
			"kind": "weapon",
			"item_id": wid,
			"label": "Equip %s" % String(wdata["name"]),
			"accent": wdata["accent"] as Color,
			"anchor": anchor,
			"ring": ring,
			"local_pos": Vector3(x, 1.05, 0.05),
		})

	# Grenade tray on right end of table
	_add_decor_box(Vector3(0.76, 0.05, 0.54), Vector3(1.62, 0.955, 0.02), mat_rack)
	var frag_data: Dictionary = WeaponData.get_grenade(WeaponData.GrenadeType.FRAG)
	var frag_anchor: Node3D = Node3D.new()
	frag_anchor.position = Vector3(1.44, 1.04, 0.02)
	add_child(frag_anchor)
	var frag_offsets: Array[Vector3] = [Vector3(0.0, 0.0, -0.10), Vector3(-0.09, 0.0, 0.09), Vector3(0.09, 0.0, 0.09)]
	for off: Vector3 in frag_offsets:
		var g: Node3D = build_grenade_model(WeaponData.GrenadeType.FRAG, _shared_mats)
		g.position = off
		frag_anchor.add_child(g)
	var frag_ring: MeshInstance3D = _create_slot_ring(Vector3(1.44, 0.99, 0.02), 0.19, frag_data["accent"] as Color)
	var frag_lbl: Label3D = Label3D.new()
	frag_lbl.text = "FRAG"
	frag_lbl.font_size = 34
	frag_lbl.pixel_size = 0.0034
	frag_lbl.modulate = frag_data["accent"] as Color
	frag_lbl.position = Vector3(1.44, 0.96, 0.43)
	frag_lbl.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
	add_child(frag_lbl)
	slots.append({
		"kind": "grenade",
		"item_id": WeaponData.GrenadeType.FRAG,
		"label": "Restock Frag Grenades",
		"accent": frag_data["accent"] as Color,
		"anchor": frag_anchor,
		"ring": frag_ring,
		"local_pos": Vector3(1.44, 1.04, 0.02),
	})

	var smoke_data: Dictionary = WeaponData.get_grenade(WeaponData.GrenadeType.SMOKE)
	var smoke_anchor: Node3D = Node3D.new()
	smoke_anchor.position = Vector3(1.80, 1.08, 0.02)
	add_child(smoke_anchor)
	var smoke_offsets: Array[Vector3] = [Vector3(0.0, 0.0, -0.09), Vector3(-0.08, 0.0, 0.09), Vector3(0.08, 0.0, 0.09)]
	for off: Vector3 in smoke_offsets:
		var g: Node3D = build_grenade_model(WeaponData.GrenadeType.SMOKE, _shared_mats)
		g.position = off
		smoke_anchor.add_child(g)
	var smoke_ring: MeshInstance3D = _create_slot_ring(Vector3(1.80, 0.99, 0.02), 0.19, smoke_data["accent"] as Color)
	var smoke_lbl: Label3D = Label3D.new()
	smoke_lbl.text = "SMOKE"
	smoke_lbl.font_size = 32
	smoke_lbl.pixel_size = 0.0034
	smoke_lbl.modulate = smoke_data["accent"] as Color
	smoke_lbl.position = Vector3(1.80, 0.96, 0.43)
	smoke_lbl.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
	add_child(smoke_lbl)
	slots.append({
		"kind": "grenade",
		"item_id": WeaponData.GrenadeType.SMOKE,
		"label": "Restock Smoke Grenades",
		"accent": smoke_data["accent"] as Color,
		"anchor": smoke_anchor,
		"ring": smoke_ring,
		"local_pos": Vector3(1.80, 1.04, 0.02),
	})


func _process(delta: float) -> void:
	_pulse_time += delta * 4.5
	for i: int in range(slots.size()):
		var ring: MeshInstance3D = slots[i]["ring"] as MeshInstance3D
		var mat: StandardMaterial3D = ring.material_override as StandardMaterial3D
		if mat == null:
			continue
		if i == _highlighted_idx:
			var pulse: float = 0.72 + sin(_pulse_time) * 0.24
			mat.albedo_color.a = pulse
			ring.scale = Vector3.ONE * (1.06 + sin(_pulse_time) * 0.05)
		else:
			mat.albedo_color.a = 0.20
			ring.scale = Vector3.ONE


func get_nearest_slot(world_pos: Vector3, look_dir: Vector3, max_dist: float = 3.2) -> int:
	var best_idx: int = -1
	var best_score: float = 9999.0
	var flat_look: Vector3 = look_dir.normalized()
	for i: int in range(slots.size()):
		var sp: Vector3 = to_global(slots[i]["local_pos"] as Vector3)
		var d: float = world_pos.distance_to(sp)
		if d > max_dist:
			continue
		var dir_to: Vector3 = (sp - world_pos).normalized()
		var align: float = clampf(flat_look.dot(dir_to), -1.0, 1.0)
		var score: float = d - align * 0.95
		if score < best_score:
			best_score = score
			best_idx = i
	_highlighted_idx = best_idx
	return best_idx


func clear_highlight() -> void:
	_highlighted_idx = -1


func get_nearby_slots(world_pos: Vector3, max_dist: float = 4.6) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var table_origin: Vector3 = global_position
	var flat_dist: float = Vector2(world_pos.x - table_origin.x, world_pos.z - table_origin.z).length()
	if flat_dist > max_dist + 1.4:
		return result
	var any_in_range: bool = false
	for i: int in range(slots.size()):
		var sp: Vector3 = to_global(slots[i]["local_pos"] as Vector3)
		if world_pos.distance_to(sp) <= max_dist:
			any_in_range = true
			break
	if not any_in_range:
		return result
	for i: int in range(slots.size()):
		var s: Dictionary = slots[i]
		result.append({
			"slot_idx": i,
			"kind": String(s["kind"]),
			"item_id": int(s["item_id"]),
			"label": String(s["label"]),
			"accent": s["accent"] as Color,
		})
	return result


func get_slot_info(idx: int) -> Dictionary:
	if idx >= 0 and idx < slots.size():
		return slots[idx]
	return {}
