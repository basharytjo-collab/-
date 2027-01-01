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
	_on_mode_changed(GameManager.mode)


func _on_mode_changed(new_mode: int) -> void:
	_hidden_by_mode = (new_mode == GameManager.GameMode.MOVING_ONLY and not is_moving_target)
	visible = not _hidden_by_mode
	collision_layer = 0 if _hidden_by_mode else 1
	collision_mask = 0 if _hidden_by_mode else 1


func _process(delta: float) -> void:
	if _hidden_by_mode:
		return

	# Spring wobble recovery
	var spring_k := 85.0
	var damp := 10.5
	var target_ang := -PI * 0.47 if _is_down else 0.0
	_wobble_vel += ((target_ang - _wobble_angle) * spring_k - _wobble_vel * damp) * delta
	_wobble_angle += _wobble_vel * delta
	if visual_pivot != null:
		visual_pivot.rotation.x = _wobble_angle

	# Auto stand back up after knockdown
	if _is_down:
		_down_timer -= delta
		if _down_timer <= 0.0:
			_is_down = false

	# Flash pulse decay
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
	mat_steel.metallic = 0.65
	mat_steel.roughness = 0.42

	if style == TargetStyle.BULLSEYE:
		hit_center_local = Vector3(0.0, 1.45, 0.0) * target_scale

		# Stand base & pole
		_add_box(visual_pivot, Vector3(0.9, 0.10, 0.55), Vector3(0, 0.05, 0), mat_steel)
		_add_box(visual_pivot, Vector3(0.10, 1.15, 0.10), Vector3(0, 0.60, -0.02), mat_steel)

		# Circular target board
		var disc_mat := StandardMaterial3D.new()
		disc_mat.roughness = 0.65
		if _bullseye_tex != null:
			disc_mat.albedo_texture = _bullseye_tex
		else:
			disc_mat.albedo_color = Color(0.92, 0.24, 0.22)

		var board := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.72
		cm.bottom_radius = 0.72
		cm.height = 0.09
		cm.radial_segments = 24
		board.mesh = cm
		board.position = Vector3(0, 1.45, 0.0)
		board.rotation_degrees = Vector3(90, 0, 0)
		board.material_override = disc_mat
		visual_pivot.add_child(board)

		# Front flat textured quad facing +Z (toward shooter)
		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.42, 1.42)
		face.mesh = qm
		face.position = Vector3(0, 1.45, 0.052)
		face.material_override = disc_mat
		visual_pivot.add_child(face)
		_flash_meshes.append(face)
		_flash_meshes.append(board)

		# Rim frame
		var rim_mat := StandardMaterial3D.new()
		rim_mat.albedo_color = Color(0.18, 0.20, 0.22)
		rim_mat.roughness = 0.55
		_add_box(visual_pivot, Vector3(1.52, 0.08, 0.12), Vector3(0, 2.18, 0), rim_mat)
		_add_box(visual_pivot, Vector3(1.52, 0.08, 0.12), Vector3(0, 0.72, 0), rim_mat)

		# Collision shape
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.46 * target_scale, 1.46 * target_scale, 0.22 * target_scale)
		col.shape = bs
		col.position = hit_center_local
		add_child(col)
	else:
		# Tactical humanoid silhouette
		hit_center_local = Vector3(0.0, 1.12, 0.0) * target_scale

		var mat_body := StandardMaterial3D.new()
		mat_body.albedo_color = Color(0.20, 0.25, 0.30)
		mat_body.roughness = 0.58

		var mat_zone := StandardMaterial3D.new()
		mat_zone.albedo_color = Color(0.88, 0.24, 0.20)
		mat_zone.roughness = 0.45

		var mat_head := StandardMaterial3D.new()
		mat_head.albedo_color = Color(0.95, 0.78, 0.22)
		mat_head.roughness = 0.42

		# Hinged base
		_add_box(visual_pivot, Vector3(0.75, 0.09, 0.42), Vector3(0, 0.045, 0), mat_steel)
		_add_box(visual_pivot, Vector3(0.10, 0.65, 0.10), Vector3(0, 0.34, 0), mat_steel)

		# Torso
		var torso := _add_box(visual_pivot, Vector3(0.72, 0.94, 0.10), Vector3(0, 1.05, 0), mat_body)
		# Chest bullseye zone
		var chest := _add_box(visual_pivot, Vector3(0.32, 0.34, 0.12), Vector3(0, 1.14, 0.01), mat_zone)
		# Head plate
		var head := _add_box(visual_pivot, Vector3(0.34, 0.38, 0.10), Vector3(0, 1.72, 0), mat_head)
		_flash_meshes.append(torso)
		_flash_meshes.append(chest)
		_flash_meshes.append(head)

		# Collision shapes (torso + head)
		var col_t := CollisionShape3D.new()
		var bt := BoxShape3D.new()
		bt.size = Vector3(0.76 * target_scale, 0.98 * target_scale, 0.22 * target_scale)
		col_t.shape = bt
		col_t.position = Vector3(0, 1.05, 0) * target_scale
		add_child(col_t)

		var col_h := CollisionShape3D.new()
		var bh := BoxShape3D.new()
		bh.size = Vector3(0.40 * target_scale, 0.42 * target_scale, 0.22 * target_scale)
		col_h.shape = bh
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


func _set_flash_emission(enabled: bool) -> void:
	for m in _flash_meshes:
		var mat := m.material_override as StandardMaterial3D
		if mat != null:
			mat.emission_enabled = enabled
			if enabled:
				mat.emission = Color(1.0, 0.90, 0.45)
				mat.emission_energy_multiplier = 1.6


func on_bullet_hit(world_hit_pos: Vector3, _world_normal: Vector3) -> bool:
	if _hidden_by_mode or _is_down:
		return false

	var local_hit := to_local(world_hit_pos)
	var is_bullseye := false
	var pts := 80
	var lbl := "HIT"
	var col := Color(0.96, 0.98, 1.0)

	if style == TargetStyle.BULLSEYE:
		var dx := (local_hit.x - hit_center_local.x) / maxf(target_scale, 0.1)
		var dy := (local_hit.y - hit_center_local.y) / maxf(target_scale, 0.1)
		var r := sqrt(dx * dx + dy * dy)
		if r < 0.20:
			pts = 200
			lbl = "BULLSEYE!"
			col = Color(1.0, 0.84, 0.22)
			is_bullseye = true
		elif r < 0.42:
			pts = 120
			lbl = "INNER"
			col = Color(1.0, 0.56, 0.24)
		else:
			pts = 75
			lbl = "HIT"
	else:
		var hy := local_hit.y / maxf(target_scale, 0.1)
		var hx := absf(local_hit.x / maxf(target_scale, 0.1))
		if hy > 1.52:
			pts = 250
			lbl = "HEADSHOT!"
			col = Color(1.0, 0.82, 0.18)
			is_bullseye = true
		elif hy > 0.95 and hy < 1.34 and hx < 0.18:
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

	_flash_timer = 0.13
	_set_flash_emission(true)
	_wobble_vel = -11.5

	if knock_down_on_hit:
		_is_down = true
		_down_timer = respawn_delay

	GameManager.register_hit(pts, lbl, col, is_bullseye, is_moving_target)
	return is_bullseye
