extends CharacterBody3D
class_name PlayerController

signal ammo_changed(current: int, reserve: int, max_ammo: int, is_reloading: bool)
signal weapon_changed(weapon_id: int, weapon_data: Dictionary)
signal grenade_changed(active_type: int, frag_count: int, smoke_count: int)
signal reload_progress_changed(progress: float)
signal ads_changed(is_aiming: bool, has_scope: bool)
signal crouch_changed(is_crouching: bool)
signal crosshair_spread_changed(spread: float)
signal hitmarker_triggered(is_bullseye: bool)
signal target_hovered(hovered: bool)
signal interact_prompt_changed(visible: bool, label: String, accent: Color)

const WALK_SPEED := 5.6
const SPRINT_SPEED := 8.1
const CROUCH_SPEED := 3.2
const JUMP_VELOCITY := 5.9
const GRAVITY := 15.5
const ACCEL := 18.0
const DECEL := 14.0

const PITCH_MIN := -0.95
const PITCH_MAX := 0.85
const ARC_POINTS := 18

@export var move_bounds := Vector2(22.0, 18.0)

var yaw := 0.0
var pitch := -0.04
var _target_yaw := 0.0
var _target_pitch := -0.04
var _recoil_pitch_offset := 0.0
var _shake_amount := 0.0

var is_aiming := false
var is_crouching := false
var is_firing_input := false
var _fire_just_pressed := false

# Weapon & inventory state
var current_weapon_id: int = WeaponData.WeaponId.ASSAULT_RIFLE
var _pending_weapon_id := -1
var _switch_timer := 0.0
var _switch_duration := 0.34
var _switch_swapped := false
var _mag_ammo: Dictionary = {}
var _reserve_ammo: Dictionary = {}
var is_reloading := false
var _reload_timer := 0.0
var _reload_duration := 1.35

# Grenade state
var active_grenade_type: int = WeaponData.GrenadeType.FRAG
var grenade_counts: Dictionary = {
	WeaponData.GrenadeType.FRAG: 3,
	WeaponData.GrenadeType.SMOKE: 3,
}
var _grenade_aiming := false
var _grenade_charge := 0.0
var _grenade_throw_anim := 0.0
var _arc_dots: Array[MeshInstance3D] = []

var _move_input := Vector2.ZERO
var _fire_cooldown := 0.0
var _recoil_kick := 0.0
var _spread := 0.01
var _hovering_target := false
var _desktop_mouse_captured := false
var _sprint_desktop := false

var _active_table: WeaponTable = null
var _active_slot_idx := -1
var _last_prompt_label := ""
var _last_prompt_visible := false

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var soldier: SoldierVisual = $SoldierVisual
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

var _fx_parent: Node3D


func _ready() -> void:
	yaw = rotation.y
	_target_yaw = yaw
	pitch = -0.04
	_target_pitch = pitch
	add_to_group("player")
	_fx_parent = get_parent()
	spring_arm.add_excluded_object(get_rid())

	# Duplicate CapsuleShape3D so height changes never mutate shared resource
	if collision_shape.shape is CapsuleShape3D:
		collision_shape.shape = collision_shape.shape.duplicate()

	_reset_inventory()
	_build_grenade_arc()
	GameManager.round_reset.connect(_on_round_reset)

	_emit_weapon_and_ammo()
	grenade_changed.emit(active_grenade_type, grenade_counts[WeaponData.GrenadeType.FRAG], grenade_counts[WeaponData.GrenadeType.SMOKE])
	crosshair_spread_changed.emit(_spread)


func _reset_inventory() -> void:
	for wid in WeaponData.ORDER:
		var wd := WeaponData.get_weapon(wid)
		_mag_ammo[wid] = int(wd["mag_size"])
		_reserve_ammo[wid] = int(wd["reserve_max"])
	grenade_counts[WeaponData.GrenadeType.FRAG] = 3
	grenade_counts[WeaponData.GrenadeType.SMOKE] = 3
	is_reloading = false
	_reload_timer = 0.0
	if soldier != null:
		soldier.cancel_reload_anim()
	_switch_timer = 0.0
	_pending_weapon_id = -1
	_grenade_aiming = false
	_grenade_charge = 0.0
	_set_arc_visible(false)
	reload_progress_changed.emit(0.0)


func _on_round_reset() -> void:
	_reset_inventory()
	_recoil_pitch_offset = 0.0
	_recoil_kick = 0.0
	_emit_weapon_and_ammo()
	grenade_changed.emit(active_grenade_type, grenade_counts[WeaponData.GrenadeType.FRAG], grenade_counts[WeaponData.GrenadeType.SMOKE])


func _build_grenade_arc() -> void:
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.055
	dot_mesh.height = 0.11
	dot_mesh.radial_segments = 8
	dot_mesh.rings = 4
	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_mat.albedo_color = Color(1.0, 0.84, 0.28, 0.85)

	var parent_node: Node = _fx_parent if _fx_parent != null else self
	for i in range(ARC_POINTS):
		var mi := MeshInstance3D.new()
		mi.mesh = dot_mesh
		mi.material_override = dot_mat
		mi.visible = false
		parent_node.call_deferred("add_child", mi)
		_arc_dots.append(mi)


func _set_arc_visible(vis: bool) -> void:
	for d in _arc_dots:
		if is_instance_valid(d):
			d.visible = vis


func _update_grenade_arc() -> void:
	var origin := _get_grenade_spawn_pos()
	var vel := _get_grenade_launch_velocity()
	var g := GrenadeProjectile.GRAVITY
	var step_t := 0.085
	for i in range(_arc_dots.size()):
		var d := _arc_dots[i]
		if not is_instance_valid(d):
			continue
		var t := float(i + 1) * step_t
		var p := origin + vel * t + Vector3(0.0, -0.5 * g * t * t, 0.0)
		d.global_position = p
		d.scale = Vector3.ONE * lerpf(1.15, 0.55, float(i) / float(ARC_POINTS))
		d.visible = (p.y >= 0.05)


func _get_grenade_spawn_pos() -> Vector3:
	return camera_pivot.global_position + (-camera.global_transform.basis.z * 0.45) + camera.global_transform.basis.x * 0.28 + Vector3(0, 0.08, 0)


func _get_grenade_launch_velocity() -> Vector3:
	var gdata := WeaponData.get_grenade(active_grenade_type)
	var spd: float = float(gdata["throw_speed"])
	var dir := (-camera.global_transform.basis.z + Vector3(0.0, 0.28, 0.0)).normalized()
	return dir * spd + velocity * 0.25


func _emit_weapon_and_ammo() -> void:
	var wd := WeaponData.get_weapon(current_weapon_id)
	weapon_changed.emit(current_weapon_id, wd)
	ammo_changed.emit(int(_mag_ammo.get(current_weapon_id, 0)), int(_reserve_ammo.get(current_weapon_id, 0)), int(wd["mag_size"]), is_reloading)


func set_move_input(vec: Vector2) -> void:
	_move_input = vec.limit_length(1.0)


func add_look_delta(delta_px: Vector2) -> void:
	var sens := GameManager.look_sensitivity
	if is_aiming:
		sens *= GameManager.ads_sensitivity_mult
		if WeaponData.get_weapon(current_weapon_id)["has_scope"]:
			sens *= 0.45
	if _hovering_target and GameManager.aim_assist:
		sens *= 0.72
	_target_yaw -= deg_to_rad(delta_px.x * sens)
	var y_sign := -1.0 if GameManager.invert_y else 1.0
	_target_pitch = clampf(_target_pitch - deg_to_rad(delta_px.y * sens * y_sign), PITCH_MIN, PITCH_MAX)


func add_camera_shake(amount: float) -> void:
	_shake_amount = minf(_shake_amount + amount, 0.24)


func set_firing(firing: bool) -> void:
	if firing and not is_firing_input:
		_fire_just_pressed = true
	is_firing_input = firing


func set_aiming(aiming: bool) -> void:
	if is_aiming == aiming:
		return
	is_aiming = aiming
	var has_scope: bool = bool(WeaponData.get_weapon(current_weapon_id)["has_scope"])
	ads_changed.emit(is_aiming, has_scope)


func toggle_ads() -> void:
	set_aiming(not is_aiming)


func toggle_crouch() -> void:
	is_crouching = not is_crouching
	crouch_changed.emit(is_crouching)


func trigger_jump() -> void:
	if is_on_floor():
		if is_crouching:
			is_crouching = false
			crouch_changed.emit(false)
		velocity.y = JUMP_VELOCITY
		SoundFX.play_jump()
		if soldier != null:
			soldier.trigger_jump_anim()


func trigger_reload() -> void:
	var wd := WeaponData.get_weapon(current_weapon_id)
	var max_mag: int = int(wd["mag_size"])
	var cur_mag: int = int(_mag_ammo.get(current_weapon_id, 0))
	var res: int = int(_reserve_ammo.get(current_weapon_id, 0))
	if is_reloading or _switch_timer > 0.0 or cur_mag >= max_mag:
		return
	if res <= 0:
		# Allow infinite range refill if player empties reserve far from table
		_reserve_ammo[current_weapon_id] = int(wd["reserve_max"])
	is_reloading = true
	_reload_duration = float(wd["reload_time"])
	_reload_timer = _reload_duration
	SoundFX.play_reload(current_weapon_id)
	if soldier != null:
		soldier.trigger_reload_anim(_reload_duration)
	ammo_changed.emit(cur_mag, int(_reserve_ammo[current_weapon_id]), max_mag, true)


func equip_weapon(weapon_id: int) -> void:
	if not WeaponData.WEAPONS.has(weapon_id):
		return
	if weapon_id == current_weapon_id and _switch_timer <= 0.0:
		return
	is_reloading = false
	_reload_timer = 0.0
	if soldier != null:
		soldier.cancel_reload_anim()
	reload_progress_changed.emit(0.0)
	_grenade_aiming = false
	_grenade_charge = 0.0
	_set_arc_visible(false)

	_pending_weapon_id = weapon_id
	var wd := WeaponData.get_weapon(weapon_id)
	_switch_duration = float(wd["switch_time"])
	_switch_timer = _switch_duration
	_switch_swapped = false
	SoundFX.play_weapon_switch()


func cycle_weapon() -> void:
	var idx := WeaponData.ORDER.find(current_weapon_id)
	var next_id: int = WeaponData.ORDER[(idx + 1) % WeaponData.ORDER.size()]
	equip_weapon(next_id)


func toggle_grenade_type() -> void:
	active_grenade_type = WeaponData.GrenadeType.SMOKE if active_grenade_type == WeaponData.GrenadeType.FRAG else WeaponData.GrenadeType.FRAG
	grenade_changed.emit(active_grenade_type, grenade_counts[WeaponData.GrenadeType.FRAG], grenade_counts[WeaponData.GrenadeType.SMOKE])
	SoundFX.play_beep()
	var gdata := WeaponData.get_grenade(active_grenade_type)
	GameManager.notify("Selected: %s" % gdata["name"], gdata["accent"])


func begin_grenade_aim() -> void:
	if _grenade_throw_anim > 0.0:
		return
	var count: int = int(grenade_counts.get(active_grenade_type, 0))
	if count <= 0:
		SoundFX.play_empty()
		GameManager.notify("Out of grenades! Restock at Armory Table", Color(1.0, 0.45, 0.32))
		return
	_grenade_aiming = true
	_grenade_charge = 0.0
	set_firing(false)
	SoundFX.play_grenade_pin()
	_set_arc_visible(true)


func release_grenade() -> void:
	if not _grenade_aiming:
		return
	_grenade_aiming = false
	_set_arc_visible(false)
	var count: int = int(grenade_counts.get(active_grenade_type, 0))
	if count <= 0:
		_grenade_charge = 0.0
		return
	grenade_counts[active_grenade_type] = count - 1
	grenade_changed.emit(active_grenade_type, grenade_counts[WeaponData.GrenadeType.FRAG], grenade_counts[WeaponData.GrenadeType.SMOKE])
	_grenade_throw_anim = 0.01
	_grenade_charge = 0.0
	SoundFX.play_grenade_throw()

	var parent_node: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent_node != null:
		var proj := GrenadeProjectile.new()
		parent_node.add_child(proj)
		proj.launch(_get_grenade_spawn_pos(), _get_grenade_launch_velocity(), active_grenade_type)


func cancel_grenade_aim() -> void:
	_grenade_aiming = false
	_grenade_charge = 0.0
	_set_arc_visible(false)


func interact_with_table() -> void:
	if _active_table == null or _active_slot_idx < 0:
		return
	var info := _active_table.get_slot_info(_active_slot_idx)
	if info.is_empty():
		return
	SoundFX.play_pickup()
	if info["kind"] == "weapon":
		var wid: int = int(info["item_id"])
		var wd := WeaponData.get_weapon(wid)
		_mag_ammo[wid] = int(wd["mag_size"])
		_reserve_ammo[wid] = int(wd["reserve_max"])
		if wid == current_weapon_id:
			is_reloading = false
			if soldier != null:
				soldier.cancel_reload_anim()
			reload_progress_changed.emit(0.0)
			_emit_weapon_and_ammo()
			GameManager.notify("Ammo Refilled: %s" % wd["name"], wd["accent"])
		else:
			equip_weapon(wid)
			GameManager.notify("Equipped: %s" % wd["name"], wd["accent"])
	else:
		var gt: int = int(info["item_id"])
		var gd := WeaponData.get_grenade(gt)
		grenade_counts[gt] = int(gd["max_carry"])
		active_grenade_type = gt
		grenade_changed.emit(active_grenade_type, grenade_counts[WeaponData.GrenadeType.FRAG], grenade_counts[WeaponData.GrenadeType.SMOKE])
		GameManager.notify("Restocked: %s (x%d)" % [gd["name"], grenade_counts[gt]], gd["accent"])


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.ui_paused:
		return

	if event is InputEventMouseMotion and _desktop_mouse_captured:
		add_look_delta(event.relative * 1.1)
	elif event is InputEventMouseButton and _desktop_mouse_captured:
		if event.button_index == MOUSE_BUTTON_LEFT:
			set_firing(event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			set_aiming(event.pressed)
	elif event is InputEventKey and not event.echo:
		if event.keycode == KEY_G:
			if event.pressed:
				begin_grenade_aim()
			else:
				release_grenade()
			return
		if not event.pressed:
			return
		match event.keycode:
			KEY_ESCAPE:
				_desktop_mouse_captured = not _desktop_mouse_captured
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _desktop_mouse_captured else Input.MOUSE_MODE_VISIBLE
			KEY_R:
				trigger_reload()
			KEY_C:
				toggle_crouch()
			KEY_SPACE:
				trigger_jump()
			KEY_E, KEY_F:
				interact_with_table()
			KEY_Q:
				toggle_grenade_type()
			KEY_1:
				equip_weapon(WeaponData.WeaponId.ASSAULT_RIFLE)
			KEY_2:
				equip_weapon(WeaponData.WeaponId.SNIPER_RIFLE)
			KEY_3:
				equip_weapon(WeaponData.WeaponId.SHOTGUN)
			KEY_4:
				equip_weapon(WeaponData.WeaponId.PISTOL)


func set_desktop_mouse_captured(captured: bool) -> void:
	_desktop_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	# Smooth damped camera rotation toward target yaw/pitch
	var smooth := GameManager.camera_smoothing
	if smooth <= 0.01:
		yaw = _target_yaw
		pitch = _target_pitch
	else:
		var damp_rate := lerpf(32.0, 6.5, smooth)
		var alpha := minf(delta * damp_rate, 1.0)
		yaw = lerpf(yaw, _target_yaw, alpha)
		pitch = lerpf(pitch, _target_pitch, alpha)

	var wd := WeaponData.get_weapon(current_weapon_id)
	# Smooth recoil recovery
	_recoil_pitch_offset = lerpf(_recoil_pitch_offset, 0.0, minf(delta * float(wd["recoil_recover"]), 1.0))
	_shake_amount = lerpf(_shake_amount, 0.0, minf(delta * 12.0, 1.0))

	if GameManager.ui_paused:
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 12.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 12.0, 1.0))
		return

	# Combine mobile analog stick with keyboard WASD
	var kb_input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var input_vec := _move_input if _move_input.length_squared() > 0.01 else kb_input.limit_length(1.0)
	_sprint_desktop = Input.is_action_pressed("sprint")

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	rotation.y = yaw

	var basis_yaw := Basis(Vector3.UP, yaw)
	var move_dir := (basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y))
	var input_mag := input_vec.length()

	var max_speed := WALK_SPEED
	if is_crouching:
		max_speed = CROUCH_SPEED
	elif is_aiming:
		max_speed = WALK_SPEED * 0.68
	elif input_mag > 0.88 or _sprint_desktop:
		max_speed = SPRINT_SPEED

	var target_vel := move_dir * max_speed
	var rate := ACCEL if move_dir.length_squared() > 0.001 else DECEL
	velocity.x = lerpf(velocity.x, target_vel.x, minf(delta * rate, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, minf(delta * rate, 1.0))

	move_and_slide()

	global_position.x = clampf(global_position.x, -move_bounds.x, move_bounds.x)
	global_position.z = clampf(global_position.z, -12.0, move_bounds.y)

	# Smooth collision height for crouch
	var cap := collision_shape.shape as CapsuleShape3D
	if cap != null:
		var target_h := 1.24 if is_crouching else 1.78
		cap.height = lerpf(cap.height, target_h, minf(delta * 12.0, 1.0))
		collision_shape.position.y = cap.height * 0.5

	# Third-person shoulder camera with recoil climb + subtle shake
	var eff_pitch := clampf(pitch + _recoil_pitch_offset, PITCH_MIN, PITCH_MAX)
	var shake_x := randf_range(-_shake_amount, _shake_amount)
	var shake_y := randf_range(-_shake_amount, _shake_amount)
	var target_pivot_y := 1.12 if is_crouching else 1.54
	camera_pivot.position.y = lerpf(camera_pivot.position.y, target_pivot_y, minf(delta * 10.0, 1.0))
	camera_pivot.rotation.x = eff_pitch + shake_y
	camera_pivot.rotation.y = shake_x

	var target_arm_len: float = float(wd["ads_arm_len"]) if is_aiming else 3.25
	var target_arm_x: float = float(wd["ads_arm_x"]) if is_aiming else 0.62
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm_len, minf(delta * 11.0, 1.0))
	spring_arm.position.x = lerpf(spring_arm.position.x, target_arm_x, minf(delta * 11.0, 1.0))

	var target_fov: float = float(wd["ads_fov"]) if is_aiming else 70.0
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 12.0, 1.0))

	# Weapon switch update
	var switch_prog := 0.0
	if _switch_timer > 0.0:
		_switch_timer -= delta
		switch_prog = 1.0 - clampf(_switch_timer / maxf(_switch_duration, 0.05), 0.0, 1.0)
		if not _switch_swapped and switch_prog >= 0.45 and _pending_weapon_id != -1:
			_switch_swapped = true
			current_weapon_id = _pending_weapon_id
			soldier.set_equipped_weapon(current_weapon_id)
			_emit_weapon_and_ammo()
			var new_wd := WeaponData.get_weapon(current_weapon_id)
			ads_changed.emit(is_aiming, bool(new_wd["has_scope"]))
		if _switch_timer <= 0.0:
			_switch_timer = 0.0
			_pending_weapon_id = -1
			switch_prog = 0.0

	# Reload update
	if is_reloading:
		_reload_timer -= delta
		var rprog := 1.0 - clampf(_reload_timer / maxf(_reload_duration, 0.05), 0.0, 1.0)
		reload_progress_changed.emit(rprog)
		if _reload_timer <= 0.0:
			is_reloading = false
			var max_mag: int = int(wd["mag_size"])
			var cur_mag: int = int(_mag_ammo.get(current_weapon_id, 0))
			var res: int = int(_reserve_ammo.get(current_weapon_id, 0))
			var needed := max_mag - cur_mag
			var load_amt := mini(needed, res)
			_mag_ammo[current_weapon_id] = cur_mag + load_amt
			_reserve_ammo[current_weapon_id] = res - load_amt
			reload_progress_changed.emit(0.0)
			_emit_weapon_and_ammo()

	# Grenade charge / throw animation update
	if _grenade_aiming:
		_grenade_charge = minf(_grenade_charge + delta * 3.0, 1.0)
		_update_grenade_arc()
	if _grenade_throw_anim > 0.0:
		_grenade_throw_anim += delta * 2.4
		if _grenade_throw_anim >= 1.0:
			_grenade_throw_anim = 0.0

	# Hover target check & interactive weapon table check
	_update_target_hover()
	_update_table_interaction()

	# Firing update
	if _fire_cooldown > 0.0:
		_fire_cooldown -= delta
	var is_auto: bool = bool(wd["auto"])
	var wants_fire := false
	if not _grenade_aiming and _grenade_throw_anim <= 0.0 and _switch_timer <= 0.0:
		if is_auto:
			wants_fire = is_firing_input or (GameManager.auto_fire and _hovering_target)
		else:
			wants_fire = _fire_just_pressed or (GameManager.auto_fire and _hovering_target)
	_fire_just_pressed = false

	if wants_fire and not is_reloading and _fire_cooldown <= 0.0:
		_try_fire()

	# Decay recoil & spread
	_recoil_kick = lerpf(_recoil_kick, 0.0, minf(delta * 15.0, 1.0))
	var base_spread: float = float(wd["spread_ads"]) if is_aiming else (float(wd["spread_crouch"]) if is_crouching else float(wd["spread_hip"]))
	var move_spread: float = input_mag * float(wd["spread_move"]) * (0.42 if is_aiming else 1.0)
	_spread = lerpf(_spread, base_spread + move_spread, minf(delta * 11.0, 1.0))
	crosshair_spread_changed.emit(_spread)

	# Hide soldier mesh when inside sniper scope
	var in_sniper_scope := is_aiming and bool(wd["has_scope"])
	soldier.visible = not in_sniper_scope

	# Animate soldier character
	var h_speed := Vector2(velocity.x, velocity.z).length()
	var local_v := global_transform.basis.inverse() * velocity
	var rel_prog := (1.0 - clampf(_reload_timer / maxf(_reload_duration, 0.05), 0.0, 1.0)) if is_reloading else 0.0
	soldier.animate(
		delta,
		clampf(h_speed / SPRINT_SPEED, 0.0, 1.0),
		local_v,
		is_on_floor(),
		is_crouching,
		is_aiming,
		eff_pitch,
		_recoil_kick,
		rel_prog,
		switch_prog,
		_grenade_charge if _grenade_aiming else 0.0,
		_grenade_throw_anim,
		active_grenade_type
	)


func _update_table_interaction() -> void:
	if _active_table == null:
		var node := get_tree().get_first_node_in_group("weapon_tables")
		if node is WeaponTable:
			_active_table = node
	if _active_table == null:
		return

	var look_dir := -camera.global_transform.basis.z
	var slot_idx := _active_table.get_nearest_slot(global_position + Vector3(0, 1.0, 0), look_dir, 3.25)
	_active_slot_idx = slot_idx
	if slot_idx >= 0:
		var info := _active_table.get_slot_info(slot_idx)
		var lbl: String = info.get("label", "Interact")
		if not _last_prompt_visible or lbl != _last_prompt_label:
			_last_prompt_visible = true
			_last_prompt_label = lbl
			interact_prompt_changed.emit(true, lbl, info.get("accent", Color(1.0, 0.84, 0.3)))
	else:
		if _last_prompt_visible:
			_last_prompt_visible = false
			_last_prompt_label = ""
			interact_prompt_changed.emit(false, "", Color.WHITE)


func _update_target_hover() -> void:
	var hit := _raycast_center(0.0, 140.0)
	var hovering := false
	if not hit.is_empty():
		var col: Object = hit["collider"]
		if col != null and (col.is_in_group("targets") or (col.get_parent() != null and col.get_parent().is_in_group("targets"))):
			hovering = true
	if hovering != _hovering_target:
		_hovering_target = hovering
		target_hovered.emit(_hovering_target)


func _try_fire() -> void:
	var wd := WeaponData.get_weapon(current_weapon_id)
	var cur_mag: int = int(_mag_ammo.get(current_weapon_id, 0))
	if cur_mag <= 0:
		SoundFX.play_empty()
		_fire_cooldown = 0.25
		trigger_reload()
		return

	cur_mag -= 1
	_mag_ammo[current_weapon_id] = cur_mag
	_fire_cooldown = float(wd["fire_rate"])
	_recoil_kick = float(wd["recoil_kick"])
	_spread = minf(_spread + float(wd["spread_shot_add"]), float(wd["spread_max"]))
	var climb: float = float(wd["recoil_climb_ads"]) if is_aiming else float(wd["recoil_climb"])
	_recoil_pitch_offset = minf(_recoil_pitch_offset + climb, 0.20)
	add_camera_shake(float(wd["shake"]))

	SoundFX.play_weapon_shot(current_weapon_id)
	soldier.trigger_fire_anim()
	soldier.trigger_muzzle_flash(clampf(float(wd["recoil_kick"]), 0.7, 1.5))
	GameManager.register_shot()
	ammo_changed.emit(cur_mag, int(_reserve_ammo.get(current_weapon_id, 0)), int(wd["mag_size"]), false)

	var pellets: int = int(wd["pellets"])
	var max_range: float = float(wd["range"])
	var score_mult: float = float(wd["score_mult"])
	var tracer_col: Color = wd["tracer_color"]
	var tracer_w: float = float(wd["tracer_width"])
	var muzzle_pos := soldier.get_muzzle_world_position()
	var any_target_hit := false
	var any_bullseye := false

	for i in range(pellets):
		var hit := _raycast_center(_spread, max_range)
		var end_pos := camera.global_position + (-camera.global_transform.basis.z) * minf(max_range, 100.0)
		var this_hit := false

		if not hit.is_empty():
			end_pos = hit["position"]
			var normal: Vector3 = hit["normal"]
			var col: Object = hit["collider"]
			var target_node: Node = null
			if col != null:
				if col.has_method("on_bullet_hit"):
					target_node = col
				elif col.get_parent() != null and col.get_parent().has_method("on_bullet_hit"):
					target_node = col.get_parent()

			if target_node != null:
				var res = target_node.on_bullet_hit(end_pos, normal, score_mult)
				if res is Dictionary and bool(res.get("hit", false)):
					this_hit = true
					any_target_hit = true
					if bool(res.get("bullseye", false)):
						any_bullseye = true
					_spawn_impact(end_pos, normal, Color(1.0, 0.85, 0.25), true)
				else:
					_spawn_impact(end_pos, normal, Color(0.84, 0.76, 0.62), false)
			else:
				_spawn_impact(end_pos, normal, Color(0.84, 0.76, 0.62), false)

		if i < 4 or this_hit:
			_spawn_tracer(muzzle_pos, end_pos, this_hit, tracer_col, tracer_w)

	if any_target_hit:
		hitmarker_triggered.emit(any_bullseye)
	else:
		GameManager.register_miss()

	if cur_mag == 0:
		trigger_reload()


func _raycast_center(spread_rad: float, max_dist: float = 140.0) -> Dictionary:
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	if spread_rad > 0.0001:
		var rx := randf_range(-spread_rad, spread_rad)
		var ry := randf_range(-spread_rad, spread_rad)
		fwd = (fwd + camera.global_transform.basis.x * rx + camera.global_transform.basis.y * ry).normalized()
	var to := origin + fwd * max_dist
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, to)
	q.exclude = [get_rid()]
	q.collide_with_areas = false
	q.collide_with_bodies = true
	return space.intersect_ray(q)


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3, is_hit: bool, color: Color, width: float) -> void:
	var parent: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent == null:
		return
	var tracer := BulletTracer.new()
	parent.add_child(tracer)
	tracer.setup(from_pos, to_pos, is_hit, color, width)


func _spawn_impact(pos: Vector3, normal: Vector3, color: Color, sparks: bool) -> void:
	var parent: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent == null:
		return
	var fx := ImpactFX.new()
	parent.add_child(fx)
	fx.setup(pos, normal, color, sparks)
