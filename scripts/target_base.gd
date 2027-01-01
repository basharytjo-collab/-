extends AnimatableBody3D
class_name TargetBase

enum TargetStyle {
	BULLSEYE = 0,
	SILHOUETTE = 1,
}

@export var style: int = TargetStyle.BULLSEYE
@export var is_moving_target := false
@export var knock_down_on_hit := false
@export var respawn_delay := 2.4
@export var target_scale := 1.0

var visual_pivot: Node3D
var hit_center_local := Vector3(0.0, 1.35, 0.0)
var _flash_meshes: Array[MeshInstance3D] = []
var _flash_timer := 0.0
var _wobble_angle := 0.0
var _wobble_vel := 0.0
var _down_timer := 0.0
var _is_down := false
var _hidden_by_mode := false
var _bullseye_tex: Texture2D
var _original_y := 0.0


func _ready() -> void:
	sync_to_physics = false
	add_to_group("targets")
	_original_y = global_position.y
	if ResourceLoader.exists("res://assets/textures/target_bullseye.png"):
		_bullseye_tex = load("res://assets/textures/target_bullseye.png")
	_build_target()
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.round_reset.connect(_on_round_reset)
	_on_mode_changed(GameManager.mode)


func _on_round_reset() -> void:
	_is_down = false
	_down_timer = 0.0
	_wobble_angle = 0.0
	_wobble_vel = 0.0
	if visual_pivot != null:
		visual_pivot.rotation.x = 0.0
	if not _hidden_by_mode:
		visible = true
		collision_layer = 1
		collision_mask = 1


func _on_mode_changed(new_mode: int) -> void:
	_hidden_by_mode = (new_mode == GameManager.GameMode.MOVING_ONLY and not is_moving_target)
	_is_down = false
	_down_timer = 0.0
	visible = not _hidden_by_mode
	collision_layer = 0 if _hidden_by_mode else 1
	collision_mask = 0 if _hidden_by_mode else 1


func _process(delta: float) -> void:
	if _hidden_by_mode:
		return

	# Spring wobble recovery
	var spring_k := 88.0
	var damp := 10.5
	var target_ang := -PI * 0.47 if _is_down else 0.0
	_wobble_vel += ((target_ang - _wobble_angle) * spring_k - _wobble_vel * damp) * delta
	_wobble_angle += _wobble_vel * delta
	if visual_pivot != null:
		visual_pivot.rotation.x = _wobble_angle

	if _is_down:
		_down_timer -= delta
		if _down_timer <= 0.0:
			_is_down = false
			collision_layer = 1
			collision_mask = 1

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_flash_emission(false)


func _build_target() -> void:
	visual_pivot = Node3D.new()
	visual_pivot.scale = Vector3.ONE * target_scale
	add_child(visual_pivot)

	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.24, 0.27, 0.30)
	mat_steel.metallic = 0.72
	mat_steel.roughness = 0.40

	if style == TargetStyle.BULLSEYE:
		hit_center_local = Vector3(0.0, 1.45, 0.0) * target_scale

		# Welded steel H-stand base & cylindrical pole
		_add_box(visual_pivot, Vector3(0.95, 0.08, 0.14), Vector3(0, 0.04, 0.16), mat_steel)
		_add_box(visual_pivot, Vector3(0.95, 0.08, 0.14), Vector3(0, 0.04, -0.16), mat_steel)
		_add_box(visual_pivot, Vector3(0.16, 0.09, 0.56), Vector3(0, 0.045, 0), mat_steel)
		_add_cyl(visual_pivot, 0.046, 0.056, 1.15, Vector3(0, 0.62, -0.02), mat_steel)

		# Sleek circular target backing disc
		var board := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.72
		cm.bottom_radius = 0.72
		cm.height = 0.08
		cm.radial_segments = 32
		board.mesh = cm
		board.position = Vector3(0, 1.45, -0.01)
		board.rotation_degrees = Vector3(90, 0, 0)
		board.material_override = mat_steel
		visual_pivot.add_child(board)

		# Metallic beveled outer bezel torus
		var bezel := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.70
		tor.outer_radius = 0.76
		tor.rings = 32
		tor.ring_segments = 10
		bezel.mesh = tor
		bezel.position = Vector3(0, 1.45, 0.03)
		bezel.rotation_degrees = Vector3(90, 0, 0)
		bezel.material_override = mat_steel
		visual_pivot.add_child(bezel)

		# Transparent-edge circular bullseye face quad (zero square corners!)
		var disc_mat := StandardMaterial3D.new()
		disc_mat.roughness = 0.68
		disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		disc_mat.alpha_scissor_threshold = 0.5
		if _bullseye_tex != null:
			disc_mat.albedo_texture = _bullseye_tex
		else:
			disc_mat.albedo_color = Color(0.92, 0.24, 0.22)

		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.44, 1.44)
		face.mesh = qm
		face.position = Vector3(0, 1.45, 0.038)
		face.material_override = disc_mat
		visual_pivot.add_child(face)
		_flash_meshes.append(face)
		_flash_meshes.append(board)

		var col := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.74 * target_scale
		cs.height = 0.20 * target_scale
		col.shape = cs
		col.position = hit_center_local
		col.rotation_degrees = Vector3(90, 0, 0)
		add_child(col)
	else:
		# Contoured tactical humanoid steel silhouette
		hit_center_local = Vector3(0.0, 1.12, 0.0) * target_scale

		var mat_body := StandardMaterial3D.new()
		mat_body.albedo_color = Color(0.18, 0.23, 0.28)
		mat_body.metallic = 0.55
		mat_body.roughness = 0.48

		var mat_zone := StandardMaterial3D.new()
		mat_zone.albedo_color = Color(0.84, 0.22, 0.18)
		mat_zone.roughness = 0.46

		var mat_head := StandardMaterial3D.new()
		mat_head.albedo_color = Color(0.92, 0.74, 0.20)
		mat_head.roughness = 0.44

		# Hinged steel base
		_add_box(visual_pivot, Vector3(0.82, 0.08, 0.46), Vector3(0, 0.04, 0), mat_steel)
		_add_cyl(visual_pivot, 0.045, 0.055, 0.65, Vector3(0, 0.34, 0), mat_steel)

		# Smooth contoured torso + shoulders
		var torso := _add_cap(visual_pivot, 0.34, 0.96, Vector3(0, 1.05, 0), mat_body)
		torso.scale = Vector3(1.08, 1.0, 0.26)
		# Chest vital ring zone
		var chest := _add_cyl(visual_pivot, 0.17, 0.17, 0.12, Vector3(0, 1.16, 0.025), mat_zone, Vector3(90, 0, 0))
		# Rounded armored head plate
		var head := _add_sphere(visual_pivot, 0.19, 0.40, Vector3(0, 1.72, 0), mat_head)
		head.scale = Vector3(1.0, 1.0, 0.38)
		_flash_meshes.append(torso)
		_flash_meshes.append(chest)
		_flash_meshes.append(head)

		var col_t := CollisionShape3D.new()
		var bt := BoxShape3D.new()
		bt.size = Vector3(0.76 * target_scale, 0.98 * target_scale, 0.22 * target_scale)
		col_t.shape = bt
		col_t.position = Vector3(0, 1.05, 0) * target_scale
		add_child(col_t)

		var col_h := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.22 * target_scale
		col_h.shape = sh
		col_h.position = Vector3(0, 1.72, 0) * target_scale
		add_child(col_h)


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = 18
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cap(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 16
	cm.rings = 6
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = height
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _set_flash_emission(enabled: bool) -> void:
	for m in _flash_meshes:
		var mat := m.material_override as StandardMaterial3D
		if mat != null:
			mat.emission_enabled = enabled
			if enabled:
				mat.emission = Color(1.0, 0.88, 0.42)
				mat.emission_energy_multiplier = 1.4


func on_bullet_hit(world_hit_pos: Vector3, _world_normal: Vector3, score_mult: float = 1.0) -> Dictionary:
	if _hidden_by_mode or _is_down:
		return {"hit": false, "bullseye": false}

	var local_hit := to_local(world_hit_pos)
	var is_bullseye := false
	var pts := 80
	var lbl := "HIT"
	var col := Color(0.96, 0.98, 1.0)

	if style == TargetStyle.BULLSEYE:
		var dx := (local_hit.x - hit_center_local.x) / maxf(target_scale, 0.1)
		var dy := (local_hit.y - hit_center_local.y) / maxf(target_scale, 0.1)
		var r := sqrt(dx * dx + dy * dy)
		if r < 0.18:
			pts = 200
			lbl = "BULLSEYE!"
			col = Color(1.0, 0.84, 0.22)
			is_bullseye = true
		elif r < 0.40:
			pts = 120
			lbl = "INNER"
			col = Color(1.0, 0.56, 0.24)
		else:
			pts = 75
			lbl = "HIT"
	else:
		var hy := local_hit.y / maxf(target_scale, 0.1)
		var hx := absf(local_hit.x / maxf(target_scale, 0.1))
		if hy > 1.50:
			pts = 250
			lbl = "HEADSHOT!"
			col = Color(1.0, 0.82, 0.18)
			is_bullseye = true
		elif hy > 0.96 and hy < 1.36 and hx < 0.19:
			pts = 150
			lbl = "CENTER"
			col = Color(1.0, 0.55, 0.24)
			is_bullseye = true
		else:
			pts = 90
			lbl = "BODY"

	if is_moving_target:
		pts += 50
		lbl = "MOVING " + lbl

	pts = maxi(int(round(float(pts) * score_mult)), 15)

	_flash_timer = 0.13
	_set_flash_emission(true)
	_wobble_vel = -11.5

	if knock_down_on_hit:
		_is_down = true
		_down_timer = respawn_delay
		collision_layer = 0
		collision_mask = 0

	GameManager.register_hit(pts, lbl, col, is_bullseye, is_moving_target)
	return {"hit": true, "bullseye": is_bullseye}


func on_explosion_hit(blast_pos: Vector3, blast_radius: float) -> void:
	if _hidden_by_mode or _is_down:
		return
	var dist := blast_pos.distance_to(global_position + Vector3(0, 1.0, 0))
	var falloff := clampf(1.0 - dist / maxf(blast_radius, 0.1), 0.3, 1.0)
	var pts := int(round(180.0 * falloff))
	_flash_timer = 0.22
	_set_flash_emission(true)
	_wobble_vel = -16.0
	if knock_down_on_hit:
		_is_down = true
		_down_timer = respawn_delay
		collision_layer = 0
		collision_mask = 0
	GameManager.register_hit(pts, "FRAG HIT!", Color(1.0, 0.56, 0.22), true, is_moving_target)
