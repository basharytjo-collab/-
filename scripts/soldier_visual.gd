extends Node3D
class_name SoldierVisual

var torso_pivot: Node3D
var head_pivot: Node3D
var arms_pivot: Node3D
var left_thigh: Node3D
var left_calf: Node3D
var right_thigh: Node3D
var right_calf: Node3D
var left_arm: Node3D
var right_arm: Node3D
var weapon_mount: Node3D
var held_grenade_root: Node3D
var muzzle_point: Node3D
var muzzle_flash: Node3D
var muzzle_light: OmniLight3D

var _weapon_models: Dictionary = {}
var _weapon_muzzles: Dictionary = {}
var _current_weapon_id: int = WeaponData.WeaponId.ASSAULT_RIFLE
var _held_frag: Node3D
var _held_smoke: Node3D

var _anim_time := 0.0
var _flash_timer := 0.0
var _crouch_blend := 0.0
var _ads_blend := 0.0
var _air_blend := 0.0
var _pistol_blend := 0.0


func _ready() -> void:
	_build_soldier()
	set_equipped_weapon(_current_weapon_id)


func _make_mat(color: Color, roughness: float = 0.78, metallic: float = 0.05, tex: Texture2D = null, normal_tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	if normal_tex != null:
		m.normal_enabled = true
		m.normal_texture = normal_tex
		m.normal_scale = 0.65
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cap(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 16
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = height
	sm.radial_segments = 18
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_soldier() -> void:
	var camo_tex: Texture2D = load("res://assets/textures/camo_soldier.png") if ResourceLoader.exists("res://assets/textures/camo_soldier.png") else null
	var camo_nrm: Texture2D = load("res://assets/textures/camo_soldier_normal.png") if ResourceLoader.exists("res://assets/textures/camo_soldier_normal.png") else null

	var mat_uniform := _make_mat(Color(0.92, 0.90, 0.86), 0.90, 0.02, camo_tex, camo_nrm)
	var mat_vest := _make_mat(Color(0.28, 0.25, 0.20), 0.85, 0.06)
	var mat_strap := _make_mat(Color(0.16, 0.15, 0.13), 0.84, 0.08)
	var mat_boots := _make_mat(Color(0.14, 0.12, 0.10), 0.68, 0.10)
	var mat_skin := _make_mat(Color(0.74, 0.56, 0.42), 0.66, 0.0)
	var mat_helmet := _make_mat(Color(0.30, 0.32, 0.23), 0.64, 0.15)
	var mat_visor := _make_mat(Color(0.08, 0.14, 0.20), 0.14, 0.82)
	var mat_gun := _make_mat(Color(0.16, 0.17, 0.19), 0.42, 0.62)
	var mat_accent := _make_mat(Color(0.92, 0.70, 0.20), 0.48, 0.22)

	# --- ARTICULATED LEGS (thigh + knee + calf + boot) ---
	left_thigh = Node3D.new()
	left_thigh.position = Vector3(-0.14, 0.84, 0.0)
	add_child(left_thigh)
	_add_cap(left_thigh, 0.098, 0.44, Vector3(0, -0.19, 0), mat_uniform)
	_add_box(left_thigh, Vector3(0.06, 0.14, 0.12), Vector3(-0.088, -0.18, 0.0), mat_vest) # cargo pocket
	left_calf = Node3D.new()
	left_calf.position = Vector3(0, -0.39, 0)
	left_thigh.add_child(left_calf)
	_add_sphere(left_calf, 0.082, 0.11, Vector3(0, 0.0, -0.055), mat_strap) # curved knee pad
	_add_cap(left_calf, 0.082, 0.40, Vector3(0, -0.19, 0.01), mat_uniform)
	_add_cap(left_calf, 0.078, 0.28, Vector3(0, -0.39, -0.055), mat_boots, Vector3(90, 0, 0)) # boot foot
	_add_cyl(left_calf, 0.082, 0.086, 0.13, Vector3(0, -0.33, 0.01), mat_boots) # boot cuff

	right_thigh = Node3D.new()
	right_thigh.position = Vector3(0.14, 0.84, 0.0)
	add_child(right_thigh)
	_add_cap(right_thigh, 0.098, 0.44, Vector3(0, -0.19, 0), mat_uniform)
	_add_box(right_thigh, Vector3(0.06, 0.14, 0.12), Vector3(0.088, -0.18, 0.0), mat_vest)
	right_calf = Node3D.new()
	right_calf.position = Vector3(0, -0.39, 0)
	right_thigh.add_child(right_calf)
	_add_sphere(right_calf, 0.082, 0.11, Vector3(0, 0.0, -0.055), mat_strap)
	_add_cap(right_calf, 0.082, 0.40, Vector3(0, -0.19, 0.01), mat_uniform)
	_add_cap(right_calf, 0.078, 0.28, Vector3(0, -0.39, -0.055), mat_boots, Vector3(90, 0, 0))
	_add_cyl(right_calf, 0.082, 0.086, 0.13, Vector3(0, -0.33, 0.01), mat_boots)

	# --- TORSO ---
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0.0, 0.86, 0.0)
	add_child(torso_pivot)

	# Pelvis & tactical battle belt
	_add_cyl(torso_pivot, 0.19, 0.20, 0.18, Vector3(0, 0.04, 0), mat_uniform)
	_add_cyl(torso_pivot, 0.215, 0.215, 0.075, Vector3(0, 0.08, 0), mat_strap)
	# Side pouches & drop-leg holster
	_add_cap(torso_pivot, 0.045, 0.14, Vector3(-0.21, 0.07, 0.0), mat_vest)
	_add_box(torso_pivot, Vector3(0.07, 0.18, 0.11), Vector3(0.22, -0.05, -0.01), mat_strap)

	# Upper torso (tapered athletic chest)
	_add_cyl(torso_pivot, 0.23, 0.19, 0.48, Vector3(0, 0.34, 0), mat_uniform)
	# Contoured Plate Carrier vest
	_add_box(torso_pivot, Vector3(0.37, 0.37, 0.30), Vector3(0, 0.35, 0), mat_vest)
	_add_cap(torso_pivot, 0.065, 0.32, Vector3(-0.14, 0.50, -0.02), mat_strap, Vector3(90, 0, 0)) # left strap
	_add_cap(torso_pivot, 0.065, 0.32, Vector3(0.14, 0.50, -0.02), mat_strap, Vector3(90, 0, 0)) # right strap
	# Front triple mag pouches
	for px in [-0.11, 0.0, 0.11]:
		_add_box(torso_pivot, Vector3(0.082, 0.145, 0.068), Vector3(px, 0.25, -0.175), mat_strap)
		_add_box(torso_pivot, Vector3(0.076, 0.032, 0.072), Vector3(px, 0.305, -0.175), mat_vest)
	# Subtle squad patch
	_add_box(torso_pivot, Vector3(0.12, 0.052, 0.016), Vector3(0, 0.44, 0.17), mat_accent)

	# Contoured Backpack + radio antenna
	_add_cap(torso_pivot, 0.135, 0.36, Vector3(0, 0.36, 0.20), mat_vest)
	_add_box(torso_pivot, Vector3(0.24, 0.20, 0.10), Vector3(0, 0.28, 0.29), mat_strap)
	_add_cyl(torso_pivot, 0.007, 0.012, 0.42, Vector3(-0.14, 0.66, 0.24), mat_gun)
	_add_cyl(torso_pivot, 0.012, 0.012, 0.03, Vector3(-0.14, 0.87, 0.24), mat_accent)

	# Rounded tactical shoulder pauldrons
	_add_sphere(torso_pivot, 0.115, 0.19, Vector3(-0.26, 0.50, 0.0), mat_vest)
	_add_sphere(torso_pivot, 0.115, 0.19, Vector3(0.26, 0.50, 0.0), mat_vest)

	# --- HEAD & CURVED TACTICAL HELMET ---
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 0.60, 0)
	torso_pivot.add_child(head_pivot)

	_add_cyl(head_pivot, 0.068, 0.078, 0.12, Vector3(0, 0.04, 0), mat_skin)
	_add_sphere(head_pivot, 0.118, 0.25, Vector3(0, 0.175, 0), mat_skin)
	# Balaclava lower face mask
	_add_sphere(head_pivot, 0.114, 0.14, Vector3(0, 0.135, -0.012), mat_strap)
	# Curved dome helmet
	_add_sphere(head_pivot, 0.148, 0.22, Vector3(0, 0.235, 0.008), mat_helmet)
	_add_cyl(head_pivot, 0.148, 0.154, 0.055, Vector3(0, 0.198, 0.006), mat_helmet)
	# NVG mount & side ARC rails
	_add_box(head_pivot, Vector3(0.068, 0.048, 0.046), Vector3(0, 0.262, -0.148), mat_gun)
	_add_box(head_pivot, Vector3(0.022, 0.026, 0.16), Vector3(-0.146, 0.205, 0.0), mat_strap)
	_add_box(head_pivot, Vector3(0.022, 0.026, 0.16), Vector3(0.146, 0.205, 0.0), mat_strap)
	# Curved visor goggles
	_add_cap(head_pivot, 0.042, 0.20, Vector3(0, 0.175, -0.105), mat_visor, Vector3(0, 0, 90))
	# Comms headset ear cups + mic boom
	_add_cyl(head_pivot, 0.048, 0.048, 0.045, Vector3(-0.136, 0.16, 0.01), mat_strap, Vector3(0, 0, 90))
	_add_cyl(head_pivot, 0.048, 0.048, 0.045, Vector3(0.136, 0.16, 0.01), mat_strap, Vector3(0, 0, 90))

	# --- ARMS + WEAPON MOUNT ---
	arms_pivot = Node3D.new()
	arms_pivot.position = Vector3(0.0, 0.47, 0.0)
	torso_pivot.add_child(arms_pivot)

	# Right arm (trigger arm)
	right_arm = Node3D.new()
	arms_pivot.add_child(right_arm)
	_add_cap(right_arm, 0.068, 0.30, Vector3(0.26, -0.02, -0.11), mat_uniform, Vector3(76, 8, 0))
	_add_cap(right_arm, 0.056, 0.28, Vector3(0.22, -0.05, -0.31), mat_uniform, Vector3(84, 10, 0))
	_add_sphere(right_arm, 0.052, 0.095, Vector3(0.19, -0.05, -0.44), mat_strap)

	# Left arm (support foregrip)
	left_arm = Node3D.new()
	arms_pivot.add_child(left_arm)
	_add_cap(left_arm, 0.068, 0.32, Vector3(-0.24, -0.04, -0.13), mat_uniform, Vector3(74, -24, 0))
	_add_cap(left_arm, 0.056, 0.34, Vector3(-0.02, -0.06, -0.42), mat_uniform, Vector3(86, -38, 0))
	_add_sphere(left_arm, 0.052, 0.095, Vector3(0.16, -0.06, -0.58), mat_strap)

	# Weapon mount (swaps all 4 weapons cleanly)
	weapon_mount = Node3D.new()
	weapon_mount.position = Vector3(0.20, -0.03, -0.44)
	arms_pivot.add_child(weapon_mount)

	var weapon_mats := WeaponTable.create_weapon_materials()
	for wid in WeaponData.ORDER:
		var built := WeaponTable.build_weapon_model(wid, weapon_mats)
		var wn: Node3D = built["node"]
		wn.visible = false
		weapon_mount.add_child(wn)
		_weapon_models[wid] = wn
		_weapon_muzzles[wid] = built["muzzle_local"]

	# Held grenade node (shown during throw wind-up)
	held_grenade_root = Node3D.new()
	held_grenade_root.position = Vector3(0.24, 0.05, -0.36)
	held_grenade_root.visible = false
	arms_pivot.add_child(held_grenade_root)
	_held_frag = WeaponTable.build_grenade_model(WeaponData.GrenadeType.FRAG, weapon_mats)
	_held_smoke = WeaponTable.build_grenade_model(WeaponData.GrenadeType.SMOKE, weapon_mats)
	held_grenade_root.add_child(_held_frag)
	held_grenade_root.add_child(_held_smoke)

	# Muzzle anchor & flash
	muzzle_point = Node3D.new()
	muzzle_point.position = Vector3(0, 0.042, -0.78)
	weapon_mount.add_child(muzzle_point)

	muzzle_flash = Node3D.new()
	muzzle_flash.position = Vector3(0, 0.042, -0.82)
	muzzle_flash.visible = false
	weapon_mount.add_child(muzzle_flash)

	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(1.0, 0.84, 0.34, 0.92)
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for deg in [0.0, 90.0]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.32, 0.36)
		q.mesh = qm
		q.rotation_degrees = Vector3(0, deg, 0)
		q.material_override = fmat
		muzzle_flash.add_child(q)

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0, 0.042, -0.84)
	muzzle_light.light_color = Color(1.0, 0.78, 0.36)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 6.5
	weapon_mount.add_child(muzzle_light)


func set_equipped_weapon(weapon_id: int) -> void:
	_current_weapon_id = weapon_id
	for wid in _weapon_models.keys():
		(_weapon_models[wid] as Node3D).visible = (wid == weapon_id)
	if _weapon_muzzles.has(weapon_id):
		var ml: Vector3 = _weapon_muzzles[weapon_id]
		if muzzle_point != null:
			muzzle_point.position = ml
		if muzzle_flash != null:
			muzzle_flash.position = ml + Vector3(0, 0, -0.04)
		if muzzle_light != null:
			muzzle_light.position = ml + Vector3(0, 0, -0.06)


func trigger_muzzle_flash(strength: float = 1.0) -> void:
	_flash_timer = 0.055
	if muzzle_flash != null:
		muzzle_flash.visible = true
		muzzle_flash.rotation.z = randf() * TAU
		var s := randf_range(0.85, 1.30) * strength
		muzzle_flash.scale = Vector3(s, s, s)
	if muzzle_light != null:
		muzzle_light.light_energy = 2.6 * strength


func get_muzzle_world_position() -> Vector3:
	if muzzle_point != null:
		return muzzle_point.global_position
	return global_position + Vector3(0.2, 1.3, -0.8)


func animate(
	delta: float,
	speed_ratio: float,
	local_vel: Vector3,
	is_grounded: bool,
	is_crouching: bool,
	is_aiming: bool,
	aim_pitch: float,
	recoil_kick: float,
	reload_progress: float,
	switch_progress: float = 0.0,
	grenade_charge: float = 0.0,
	grenade_throw_anim: float = 0.0,
	active_grenade_type: int = 0
) -> void:
	if torso_pivot == null:
		return

	_anim_time += delta * (1.7 + speed_ratio * 9.8)
	_crouch_blend = lerpf(_crouch_blend, 1.0 if is_crouching else 0.0, minf(delta * 10.0, 1.0))
	_ads_blend = lerpf(_ads_blend, 1.0 if is_aiming else 0.0, minf(delta * 12.0, 1.0))
	_air_blend = lerpf(_air_blend, 0.0 if is_grounded else 1.0, minf(delta * 10.0, 1.0))
	_pistol_blend = lerpf(_pistol_blend, 1.0 if _current_weapon_id == WeaponData.WeaponId.PISTOL else 0.0, minf(delta * 12.0, 1.0))

	# Decay muzzle flash
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_flash.visible = false
			muzzle_light.light_energy = 0.0

	# Blended leg stride with realistic knee flexion
	var swing := sin(_anim_time)
	var swing_opp := sin(_anim_time + PI)
	var stand_l_hip := swing * 0.68 * speed_ratio
	var stand_r_hip := swing_opp * 0.68 * speed_ratio
	var stand_l_knee := maxf(0.0, -cos(_anim_time)) * 0.92 * speed_ratio
	var stand_r_knee := maxf(0.0, -cos(_anim_time + PI)) * 0.92 * speed_ratio

	var crouch_l_hip := -0.62 + swing * 0.42 * speed_ratio
	var crouch_r_hip := -0.62 + swing_opp * 0.42 * speed_ratio
	var crouch_l_knee := 1.08 + maxf(0.0, -cos(_anim_time)) * 0.35 * speed_ratio
	var crouch_r_knee := 1.08 + maxf(0.0, -cos(_anim_time + PI)) * 0.35 * speed_ratio

	var target_l_hip := lerpf(stand_l_hip, crouch_l_hip, _crouch_blend)
	var target_r_hip := lerpf(stand_r_hip, crouch_r_hip, _crouch_blend)
	var target_l_knee := lerpf(stand_l_knee, crouch_l_knee, _crouch_blend)
	var target_r_knee := lerpf(stand_r_knee, crouch_r_knee, _crouch_blend)

	# Airborne pose blend
	target_l_hip = lerpf(target_l_hip, 0.35, _air_blend)
	target_r_hip = lerpf(target_r_hip, -0.30, _air_blend)
	target_l_knee = lerpf(target_l_knee, 0.62, _air_blend)
	target_r_knee = lerpf(target_r_knee, 0.38, _air_blend)

	var l_rate := minf(delta * 14.0, 1.0)
	left_thigh.rotation.x = lerpf(left_thigh.rotation.x, target_l_hip, l_rate)
	right_thigh.rotation.x = lerpf(right_thigh.rotation.x, target_r_hip, l_rate)
	left_calf.rotation.x = lerpf(left_calf.rotation.x, target_l_knee, l_rate)
	right_calf.rotation.x = lerpf(right_calf.rotation.x, target_r_knee, l_rate)

	# Hip bob, counter-twist, and directional lean
	var bob := absf(sin(_anim_time)) * 0.052 * speed_ratio * (1.0 - _air_blend)
	var base_y := lerpf(0.86, 0.56, _crouch_blend)
	torso_pivot.position.y = base_y + bob
	var hip_twist := sin(_anim_time) * 0.065 * speed_ratio * (1.0 - _ads_blend * 0.7)
	torso_pivot.rotation.y = lerpf(torso_pivot.rotation.y, hip_twist, minf(delta * 10.0, 1.0))

	var lean_z := clampf(-local_vel.x * 0.020, -0.11, 0.11)
	var lean_x := clampf(local_vel.z * 0.014, -0.08, 0.08)
	torso_pivot.rotation.z = lerpf(torso_pivot.rotation.z, lean_z, minf(delta * 8.0, 1.0))
	torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, lean_x - _crouch_blend * 0.14, minf(delta * 8.0, 1.0))

	# Head & arms follow aim pitch
	var clamped_pitch := clampf(aim_pitch, -0.92, 0.85)
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, clamped_pitch * 0.62, minf(delta * 14.0, 1.0))
	var head_idle_yaw := sin(_anim_time * 0.25) * 0.05 * (1.0 - _ads_blend) * (1.0 - speed_ratio)
	head_pivot.rotation.y = lerpf(head_pivot.rotation.y, head_idle_yaw, minf(delta * 6.0, 1.0))

	# Grenade wind-up & throw override
	var show_grenade := grenade_charge > 0.01 or grenade_throw_anim > 0.01
	held_grenade_root.visible = show_grenade
	_held_frag.visible = (active_grenade_type == WeaponData.GrenadeType.FRAG)
	_held_smoke.visible = (active_grenade_type == WeaponData.GrenadeType.SMOKE)
	weapon_mount.visible = (not show_grenade) or (grenade_throw_anim > 0.68)

	if show_grenade:
		var throw_pitch := 0.0
		if grenade_throw_anim > 0.01:
			var snap := sin(grenade_throw_anim * PI)
			throw_pitch = lerpf(0.65, -0.58, clampf(grenade_throw_anim * 1.4, 0.0, 1.0))
			held_grenade_root.position = Vector3(0.26, 0.08 + snap * 0.22, -0.32 - grenade_throw_anim * 0.25)
		else:
			throw_pitch = 0.52 * grenade_charge
			held_grenade_root.position = Vector3(0.26, 0.12 + grenade_charge * 0.14, -0.22 + grenade_charge * 0.16)
		arms_pivot.rotation.x = lerpf(arms_pivot.rotation.x, clamped_pitch + throw_pitch, minf(delta * 16.0, 1.0))
		arms_pivot.rotation.z = lerpf(arms_pivot.rotation.z, -0.14 if grenade_throw_anim > 0.01 else 0.12, minf(delta * 12.0, 1.0))
		return

	arms_pivot.rotation.z = lerpf(arms_pivot.rotation.z, 0.0, minf(delta * 12.0, 1.0))
	arms_pivot.rotation.x = lerpf(arms_pivot.rotation.x, clamped_pitch + recoil_kick * 0.22, minf(delta * 18.0, 1.0))

	# Pistol vs Rifle stance offset
	var breath := sin(_anim_time * 0.42) * 0.008 * (1.0 - _ads_blend * 0.72)
	var base_rx := lerpf(0.20, 0.12, _pistol_blend)
	var base_rz := lerpf(-0.44, -0.56, _pistol_blend)
	var rifle_x := lerpf(base_rx, 0.11, _ads_blend)
	var rifle_y := -0.03 + breath + _ads_blend * 0.055
	var rifle_z := base_rz + recoil_kick * 0.085 - _ads_blend * 0.035

	# Subtle arm shift for pistol two-hand grip
	left_arm.position.x = lerpf(0.0, 0.09, _pistol_blend)
	right_arm.position.z = lerpf(0.0, -0.05, _pistol_blend)

	# Blend weapon switch & reload animations cleanly
	if switch_progress > 0.001:
		var dip := sin(switch_progress * PI)
		weapon_mount.position = Vector3(rifle_x + dip * 0.06, rifle_y - dip * 0.28, rifle_z + dip * 0.12)
		weapon_mount.rotation = Vector3(-dip * 0.92, dip * 0.25, -dip * 0.32)
	elif reload_progress > 0.001:
		var dip := sin(reload_progress * PI)
		var rack := maxf(0.0, sin((reload_progress - 0.65) / 0.35 * PI)) if reload_progress > 0.65 else 0.0
		weapon_mount.position = Vector3(rifle_x - dip * 0.07, rifle_y - dip * 0.14, rifle_z + dip * 0.06 + rack * 0.06)
		weapon_mount.rotation = Vector3(-dip * 0.74, dip * 0.48, -dip * 0.56)
	else:
		weapon_mount.position = Vector3(rifle_x, rifle_y, rifle_z)
		weapon_mount.rotation = Vector3(recoil_kick * 0.16, 0.0, 0.0)
