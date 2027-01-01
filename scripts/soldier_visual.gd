extends Node3D
class_name SoldierVisual

var torso_pivot: Node3D
var head_pivot: Node3D
var arms_pivot: Node3D
var left_leg: Node3D
var right_leg: Node3D
var rifle_node: Node3D
var muzzle_point: Node3D
var muzzle_flash: Node3D
var muzzle_light: OmniLight3D

var _anim_time := 0.0
var _flash_timer := 0.0
var _crouch_blend := 0.0
var _ads_blend := 0.0


func _ready() -> void:
	_build_soldier()


func _make_mat(color: Color, roughness: float = 0.78, metallic: float = 0.05, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(1.5, 1.5, 1.5)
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


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_soldier() -> void:
	var camo_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/textures/camo_soldier.png"):
		camo_tex = load("res://assets/textures/camo_soldier.png")

	var mat_uniform := _make_mat(Color(0.85, 0.85, 0.8), 0.88, 0.02, camo_tex)
	var mat_vest := _make_mat(Color(0.27, 0.25, 0.20), 0.82, 0.08)
	var mat_strap := _make_mat(Color(0.18, 0.17, 0.14), 0.85, 0.05)
	var mat_boots := _make_mat(Color(0.16, 0.14, 0.12), 0.72, 0.12)
	var mat_skin := _make_mat(Color(0.76, 0.58, 0.44), 0.65, 0.0)
	var mat_helmet := _make_mat(Color(0.32, 0.34, 0.25), 0.62, 0.18)
	var mat_visor := _make_mat(Color(0.10, 0.16, 0.22), 0.18, 0.75)
	var mat_gun := _make_mat(Color(0.15, 0.16, 0.18), 0.42, 0.55)
	var mat_gun_tan := _make_mat(Color(0.48, 0.42, 0.32), 0.58, 0.18)
	var mat_accent := _make_mat(Color(0.92, 0.68, 0.18), 0.45, 0.25)

	# --- LEGS ---
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.14, 0.82, 0.0)
	add_child(left_leg)
	_add_box(left_leg, Vector3(0.19, 0.42, 0.21), Vector3(0, -0.20, 0), mat_uniform)
	_add_box(left_leg, Vector3(0.20, 0.12, 0.08), Vector3(0, -0.39, -0.09), mat_vest) # knee pad
	_add_box(left_leg, Vector3(0.16, 0.34, 0.18), Vector3(0, -0.55, 0.01), mat_uniform)
	_add_box(left_leg, Vector3(0.17, 0.14, 0.29), Vector3(0, -0.75, -0.05), mat_boots)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.14, 0.82, 0.0)
	add_child(right_leg)
	_add_box(right_leg, Vector3(0.19, 0.42, 0.21), Vector3(0, -0.20, 0), mat_uniform)
	_add_box(right_leg, Vector3(0.20, 0.12, 0.08), Vector3(0, -0.39, -0.09), mat_vest)
	_add_box(right_leg, Vector3(0.16, 0.34, 0.18), Vector3(0, -0.55, 0.01), mat_uniform)
	_add_box(right_leg, Vector3(0.17, 0.14, 0.29), Vector3(0, -0.75, -0.05), mat_boots)

	# --- TORSO ---
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0.0, 0.84, 0.0)
	add_child(torso_pivot)

	# Pelvis & tactical belt
	_add_box(torso_pivot, Vector3(0.42, 0.14, 0.26), Vector3(0, 0.04, 0), mat_uniform)
	_add_box(torso_pivot, Vector3(0.46, 0.08, 0.30), Vector3(0, 0.09, 0), mat_strap)
	_add_box(torso_pivot, Vector3(0.10, 0.10, 0.08), Vector3(-0.20, 0.07, -0.11), mat_vest)
	_add_box(torso_pivot, Vector3(0.10, 0.10, 0.08), Vector3(0.20, 0.07, -0.11), mat_vest)

	# Chest + Plate Carrier
	_add_box(torso_pivot, Vector3(0.44, 0.48, 0.26), Vector3(0, 0.33, 0), mat_uniform)
	_add_box(torso_pivot, Vector3(0.40, 0.38, 0.32), Vector3(0, 0.34, 0), mat_vest)
	# Mag pouches front
	for px in [-0.11, 0.0, 0.11]:
		_add_box(torso_pivot, Vector3(0.085, 0.15, 0.07), Vector3(px, 0.24, -0.17), mat_strap)
	# Subtle yellow squad patch on back & chest
	_add_box(torso_pivot, Vector3(0.14, 0.06, 0.02), Vector3(0, 0.43, 0.17), mat_accent)
	# Tactical Backpack
	_add_box(torso_pivot, Vector3(0.32, 0.36, 0.18), Vector3(0, 0.36, 0.22), mat_vest)
	_add_box(torso_pivot, Vector3(0.24, 0.16, 0.08), Vector3(0, 0.28, 0.33), mat_strap)
	# Radio antenna
	_add_cyl(torso_pivot, 0.008, 0.012, 0.38, Vector3(-0.14, 0.65, 0.24), mat_gun)

	# Shoulder pads
	_add_box(torso_pivot, Vector3(0.16, 0.16, 0.22), Vector3(-0.28, 0.49, 0.0), mat_vest)
	_add_box(torso_pivot, Vector3(0.16, 0.16, 0.22), Vector3(0.28, 0.49, 0.0), mat_vest)

	# --- HEAD ---
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 0.59, 0)
	torso_pivot.add_child(head_pivot)

	_add_cyl(head_pivot, 0.07, 0.08, 0.10, Vector3(0, 0.03, 0), mat_skin)
	_add_box(head_pivot, Vector3(0.23, 0.24, 0.24), Vector3(0, 0.17, 0), mat_skin)
	# Tactical Helmet
	_add_box(head_pivot, Vector3(0.28, 0.17, 0.29), Vector3(0, 0.25, 0.01), mat_helmet)
	_add_box(head_pivot, Vector3(0.29, 0.05, 0.31), Vector3(0, 0.20, -0.02), mat_helmet)
	_add_box(head_pivot, Vector3(0.08, 0.05, 0.05), Vector3(0, 0.27, -0.15), mat_gun) # NVG mount
	# Goggles / Visor
	_add_box(head_pivot, Vector3(0.22, 0.08, 0.06), Vector3(0, 0.17, -0.12), mat_visor)
	# Comms headset cups
	_add_box(head_pivot, Vector3(0.05, 0.10, 0.10), Vector3(-0.14, 0.16, 0.01), mat_strap)
	_add_box(head_pivot, Vector3(0.05, 0.10, 0.10), Vector3(0.14, 0.16, 0.01), mat_strap)

	# --- ARMS + RIFLE ---
	arms_pivot = Node3D.new()
	arms_pivot.position = Vector3(0.0, 0.45, 0.0)
	torso_pivot.add_child(arms_pivot)

	# Right arm (trigger arm)
	_add_box(arms_pivot, Vector3(0.13, 0.13, 0.30), Vector3(0.27, -0.03, -0.12), mat_uniform, Vector3(12, 8, 0))
	_add_box(arms_pivot, Vector3(0.11, 0.11, 0.28), Vector3(0.23, -0.06, -0.32), mat_uniform, Vector3(6, 12, 0))
	_add_box(arms_pivot, Vector3(0.09, 0.09, 0.10), Vector3(0.19, -0.05, -0.44), mat_strap) # glove

	# Left arm (support foregrip)
	_add_box(arms_pivot, Vector3(0.13, 0.13, 0.32), Vector3(-0.24, -0.05, -0.14), mat_uniform, Vector3(16, -24, 0))
	_add_box(arms_pivot, Vector3(0.11, 0.11, 0.36), Vector3(-0.02, -0.07, -0.44), mat_uniform, Vector3(4, -38, 0))
	_add_box(arms_pivot, Vector3(0.09, 0.09, 0.10), Vector3(0.15, -0.06, -0.60), mat_strap) # glove

	# Tactical Carbine Rifle
	rifle_node = Node3D.new()
	rifle_node.position = Vector3(0.20, -0.03, -0.44)
	arms_pivot.add_child(rifle_node)

	# Stock
	_add_box(rifle_node, Vector3(0.055, 0.11, 0.24), Vector3(0, 0.01, 0.24), mat_gun_tan)
	_add_box(rifle_node, Vector3(0.065, 0.13, 0.04), Vector3(0, -0.005, 0.36), mat_gun)
	# Receiver
	_add_box(rifle_node, Vector3(0.075, 0.11, 0.34), Vector3(0, 0.03, 0.0), mat_gun)
	# Handguard
	_add_box(rifle_node, Vector3(0.068, 0.088, 0.30), Vector3(0, 0.035, -0.28), mat_gun_tan)
	# Magazine
	_add_box(rifle_node, Vector3(0.048, 0.18, 0.08), Vector3(0, -0.09, -0.08), mat_gun, Vector3(-14, 0, 0))
	# Pistol grip
	_add_box(rifle_node, Vector3(0.045, 0.12, 0.055), Vector3(0, -0.07, 0.10), mat_gun, Vector3(18, 0, 0))
	# Barrel + suppressor/brake
	_add_cyl(rifle_node, 0.018, 0.02, 0.36, Vector3(0, 0.04, -0.52), mat_gun, Vector3(90, 0, 0))
	_add_cyl(rifle_node, 0.026, 0.026, 0.09, Vector3(0, 0.04, -0.71), mat_strap, Vector3(90, 0, 0))
	# Top Holo Optic
	_add_box(rifle_node, Vector3(0.052, 0.065, 0.10), Vector3(0, 0.115, 0.0), mat_gun)
	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.albedo_color = Color(0.25, 1.0, 0.45)
	_add_box(rifle_node, Vector3(0.018, 0.018, 0.01), Vector3(0, 0.12, 0.048), dot_mat)

	# Muzzle anchor
	muzzle_point = Node3D.new()
	muzzle_point.position = Vector3(0, 0.04, -0.78)
	rifle_node.add_child(muzzle_point)

	# Muzzle flash (crossed glowing quads)
	muzzle_flash = Node3D.new()
	muzzle_flash.position = Vector3(0, 0.04, -0.82)
	muzzle_flash.visible = false
	rifle_node.add_child(muzzle_flash)

	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color = Color(1.0, 0.85, 0.32, 0.95)
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var q1 := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	q1.mesh = qm
	q1.material_override = fmat
	muzzle_flash.add_child(q1)

	var q2 := MeshInstance3D.new()
	var qm2 := QuadMesh.new()
	qm2.size = Vector2(0.28, 0.40)
	q2.mesh = qm2
	q2.rotation_degrees = Vector3(0, 90, 0)
	q2.material_override = fmat
	muzzle_flash.add_child(q2)

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0, 0.04, -0.84)
	muzzle_light.light_color = Color(1.0, 0.78, 0.35)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 6.0
	rifle_node.add_child(muzzle_light)


func trigger_muzzle_flash() -> void:
	_flash_timer = 0.055
	if muzzle_flash != null:
		muzzle_flash.visible = true
		muzzle_flash.rotation.z = randf() * TAU
		var s := randf_range(0.85, 1.35)
		muzzle_flash.scale = Vector3(s, s, s)
	if muzzle_light != null:
		muzzle_light.light_energy = 3.2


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
	reload_progress: float
) -> void:
	if torso_pivot == null:
		return

	_anim_time += delta * (1.8 + speed_ratio * 9.5)
	_crouch_blend = lerpf(_crouch_blend, 1.0 if is_crouching else 0.0, minf(delta * 10.0, 1.0))
	_ads_blend = lerpf(_ads_blend, 1.0 if is_aiming else 0.0, minf(delta * 12.0, 1.0))

	# Update muzzle flash decay
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_flash.visible = false
			muzzle_light.light_energy = 0.0

	# Legs procedural swing
	var stride := sin(_anim_time) * 0.62 * speed_ratio
	if not is_grounded:
		left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.38, minf(delta * 10.0, 1.0))
		right_leg.rotation.x = lerpf(right_leg.rotation.x, -0.25, minf(delta * 10.0, 1.0))
	elif is_crouching:
		left_leg.rotation.x = lerpf(left_leg.rotation.x, -0.45 + stride * 0.55, minf(delta * 12.0, 1.0))
		right_leg.rotation.x = lerpf(right_leg.rotation.x, -0.45 - stride * 0.55, minf(delta * 12.0, 1.0))
	else:
		left_leg.rotation.x = lerpf(left_leg.rotation.x, stride, minf(delta * 14.0, 1.0))
		right_leg.rotation.x = lerpf(right_leg.rotation.x, -stride, minf(delta * 14.0, 1.0))

	# Subtle hip bob and crouch drop
	var bob := absf(sin(_anim_time)) * 0.05 * speed_ratio if is_grounded else 0.0
	var base_y := lerpf(0.84, 0.56, _crouch_blend)
	torso_pivot.position.y = base_y + bob

	# Lean slightly into movement direction
	var lean_z := clampf(-local_vel.x * 0.018, -0.10, 0.10)
	var lean_x := clampf(local_vel.z * 0.012, -0.07, 0.07)
	torso_pivot.rotation.z = lerpf(torso_pivot.rotation.z, lean_z, minf(delta * 8.0, 1.0))
	torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, lean_x - _crouch_blend * 0.12, minf(delta * 8.0, 1.0))

	# Head & arms follow vertical aim pitch
	var clamped_pitch := clampf(aim_pitch, -0.85, 0.85)
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, clamped_pitch * 0.65, minf(delta * 14.0, 1.0))
	arms_pivot.rotation.x = lerpf(arms_pivot.rotation.x, clamped_pitch + recoil_kick * 0.25, minf(delta * 18.0, 1.0))

	# Breathing & recoil kickback on rifle
	var breath := sin(_anim_time * 0.45) * 0.008 * (1.0 - _ads_blend * 0.6)
	var rifle_z := -0.44 + recoil_kick * 0.09 - _ads_blend * 0.04
	var rifle_y := -0.03 + breath + _ads_blend * 0.045
	var rifle_x := lerpf(0.20, 0.13, _ads_blend)

	if reload_progress > 0.0:
		var rel_dip := sin(reload_progress * PI)
		rifle_node.position = Vector3(rifle_x - rel_dip * 0.06, rifle_y - rel_dip * 0.12, rifle_z + rel_dip * 0.05)
		rifle_node.rotation = Vector3(-rel_dip * 0.72, rel_dip * 0.45, -rel_dip * 0.55)
	else:
		rifle_node.position = Vector3(rifle_x, rifle_y, rifle_z)
		rifle_node.rotation = Vector3(recoil_kick * 0.18, 0.0, 0.0)
