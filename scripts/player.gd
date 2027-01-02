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
signal nearby_loot_changed(items: Array[Dictionary])

const WALK_SPEED: float = 5.6
const SPRINT_SPEED: float = 8.1
const CROUCH_SPEED: float = 3.2
const COMBAT_SPEED_MULT: float = 0.62
const JUMP_VELOCITY: float = 5.9
const GRAVITY: float = 15.5
const ACCEL: float = 18.0
const DECEL: float = 14.0

const MOVE_IDLE_THRESHOLD: float = 0.1
const RUN_ENTER_THRESHOLD: float = 0.7
const RUN_EXIT_THRESHOLD: float = 0.62

const PITCH_MIN: float = -0.95
const PITCH_MAX: float = 0.85
const ARC_POINTS: int = 18

@export var move_bounds: Vector2 = Vector2(22.0, 18.0)

var yaw: float = 0.0
var pitch: float = -0.04
var _target_yaw: float = 0.0
var _target_pitch: float = -0.04
var _character_yaw: float = 0.0
var _fire_facing_timer: float = 0.0
var _recoil_pitch_offset: float = 0.0
var _shake_amount: float = 0.0

var is_aiming: bool = false
var is_crouching: bool = false
var is_firing_input: bool = false
var _fire_just_pressed: bool = false

# Weapon & inventory state
var current_weapon_id: int = WeaponData.WeaponId.ASSAULT_RIFLE
var _pending_weapon_id: int = -1
var _switch_timer: float = 0.0
var _switch_duration: float = 0.26
var _switch_swapped: bool = true
var _mag_ammo: Dictionary = {}
var _reserve_ammo: Dictionary = {}
var is_reloading: bool = false
var _reload_timer: float = 0.0
var _reload_duration: float = 1.35

# Grenade state
var active_grenade_type: int = WeaponData.GrenadeType.FRAG
var grenade_counts: Dictionary = {
	WeaponData.GrenadeType.FRAG: 3,
	WeaponData.GrenadeType.SMOKE: 3,
}
var _grenade_aiming: bool = false
var _grenade_charge: float = 0.0
var _grenade_throwing: bool = false
var _grenade_throw_elapsed: float = 0.0
var _grenade_throw_duration: float = 1.78
var _grenade_release_time: float = 0.96
var _grenade_pending_spawn: bool = false
var _grenade_pending_type: int = WeaponData.GrenadeType.FRAG
var _grenade_throw_anim: float = 0.0
var _arc_dots: Array[MeshInstance3D] = []

var _move_input: Vector2 = Vector2.ZERO
var _move_magnitude: float = 0.0
var _is_running: bool = false
var _fire_cooldown: float = 0.0
var _recoil_kick: float = 0.0
var _spread: float = 0.01
var _hovering_target: bool = false
var _desktop_mouse_captured: bool = false
var _sprint_desktop: bool = false

var _active_table: WeaponTable = null
var _active_slot_idx: int = -1
var _last_prompt_label: String = ""
var _last_prompt_visible: bool = false
var _loot_drawer_open: bool = false
var _footstep_timer: float = 0.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var soldier: SoldierVisual = $SoldierVisual
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

var _fx_parent: Node3D


func _ready() -> void:
	yaw = rotation.y
	_target_yaw = yaw
	_character_yaw = rotation.y
	rotation.y = 0.0
	soldier.rotation.y = _character_yaw
	camera_pivot.rotation_order = EULER_ORDER_YXZ
	pitch = -0.04
	_target_pitch = pitch
	add_to_group("player")
	_fx_parent = get_parent() as Node3D
	spring_arm.add_excluded_object(get_rid())

	# Duplicate CapsuleShape3D so height changes never mutate shared resource
	if collision_shape.shape is CapsuleShape3D:
		collision_shape.shape = collision_shape.shape.duplicate() as CapsuleShape3D

	_reset_inventory()
	_build_grenade_arc()
	GameManager.round_reset.connect(_on_round_reset)

	_emit_weapon_and_ammo()
	grenade_changed.emit(active_grenade_type, int(grenade_counts[WeaponData.GrenadeType.FRAG]), int(grenade_counts[WeaponData.GrenadeType.SMOKE]))
	crosshair_spread_changed.emit(_spread)


func _reset_inventory() -> void:
	for wid_var: Variant in WeaponData.ORDER:
		var wid: int = int(wid_var)
		var wd: Dictionary = WeaponData.get_weapon(wid)
		_mag_ammo[wid] = int(wd["mag_size"])
		_reserve_ammo[wid] = int(wd["reserve_max"])
	grenade_counts[WeaponData.GrenadeType.FRAG] = 3
	grenade_counts[WeaponData.GrenadeType.SMOKE] = 3
	is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = 0.0
	_fire_facing_timer = 0.0
	if soldier != null:
		soldier.cancel_reload_anim()
		soldier.cancel_grenade_anim()
		soldier.reset_weapon_action_fx()
	_switch_timer = 0.0
	_switch_swapped = true
	_pending_weapon_id = -1
	_grenade_aiming = false
	_grenade_charge = 0.0
	_grenade_throwing = false
	_grenade_throw_elapsed = 0.0
	_grenade_pending_spawn = false
	_grenade_throw_anim = 0.0
	_is_running = false
	_set_arc_visible(false)
	reload_progress_changed.emit(0.0)


func _on_round_reset() -> void:
	_reset_inventory()
	_recoil_pitch_offset = 0.0
	_recoil_kick = 0.0
	_emit_weapon_and_ammo()
	grenade_changed.emit(active_grenade_type, int(grenade_counts[WeaponData.GrenadeType.FRAG]), int(grenade_counts[WeaponData.GrenadeType.SMOKE]))


func _build_grenade_arc() -> void:
	var dot_mesh: SphereMesh = SphereMesh.new()
	dot_mesh.radius = 0.055
	dot_mesh.height = 0.11
	dot_mesh.radial_segments = 8
	dot_mesh.rings = 4
	var dot_mat: StandardMaterial3D = StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_mat.albedo_color = Color(1.0, 0.84, 0.28, 0.85)

	var parent_node: Node = _fx_parent if _fx_parent != null else self
	for i: int in range(ARC_POINTS):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = dot_mesh
		mi.material_override = dot_mat
		mi.visible = false
		parent_node.call_deferred("add_child", mi)
		_arc_dots.append(mi)


func _set_arc_visible(vis: bool) -> void:
	for d: MeshInstance3D in _arc_dots:
		if is_instance_valid(d):
			d.visible = vis


func _update_grenade_arc() -> void:
	var origin: Vector3 = _get_grenade_spawn_pos()
	var vel: Vector3 = _get_grenade_launch_velocity()
	var g: float = GrenadeProjectile.GRAVITY
	var step_t: float = 0.085
	for i: int in range(_arc_dots.size()):
		var d: MeshInstance3D = _arc_dots[i]
		if not is_instance_valid(d):
			continue
		var t: float = float(i + 1) * step_t
		var p: Vector3 = origin + vel * t + Vector3(0.0, -0.5 * g * t * t, 0.0)
		d.global_position = p
		d.scale = Vector3.ONE * lerpf(1.15, 0.55, float(i) / float(ARC_POINTS))
		d.visible = (p.y >= 0.05)


func _get_grenade_spawn_pos() -> Vector3:
	return camera_pivot.global_position + (-camera.global_transform.basis.z * 0.45) + camera.global_transform.basis.x * 0.28 + Vector3(0.0, 0.08, 0.0)


func _get_grenade_launch_velocity() -> Vector3:
	var gdata: Dictionary = WeaponData.get_grenade(active_grenade_type)
	var spd: float = float(gdata["throw_speed"])
	var dir: Vector3 = (-camera.global_transform.basis.z + Vector3(0.0, 0.28, 0.0)).normalized()
	return dir * spd + velocity * 0.25


func _emit_weapon_and_ammo() -> void:
	var wd: Dictionary = WeaponData.get_weapon(current_weapon_id)
	weapon_changed.emit(current_weapon_id, wd)
	ammo_changed.emit(int(_mag_ammo.get(current_weapon_id, 0)), int(_reserve_ammo.get(current_weapon_id, 0)), int(wd["mag_size"]), is_reloading)


func set_move_input(vec: Vector2, analog_mag: float = -1.0) -> void:
	_move_input = vec.limit_length(1.0)
	if analog_mag >= 0.0:
		_move_magnitude = clampf(analog_mag, 0.0, 1.0)
	else:
		_move_magnitude = _move_input.length()


func add_look_delta(delta_px: Vector2) -> void:
	var sens: float = GameManager.look_sensitivity
	if is_aiming:
		sens *= GameManager.ads_sensitivity_mult
		if bool(WeaponData.get_weapon(current_weapon_id)["has_scope"]):
			sens *= 0.45
	if _hovering_target and GameManager.aim_assist:
		sens *= 0.72
	_target_yaw -= deg_to_rad(delta_px.x * sens)
	var y_sign: float = -1.0 if GameManager.invert_y else 1.0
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
	if is_crouching:
		_is_running = false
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
	start_reload()


func start_reload() -> bool:
	var wd: Dictionary = WeaponData.get_weapon(current_weapon_id)
	var max_mag: int = int(wd["mag_size"])
	var cur_mag: int = int(_mag_ammo.get(current_weapon_id, 0))
	var res: int = int(_reserve_ammo.get(current_weapon_id, 0))
	if is_reloading or _switch_timer > 0.0 or _grenade_throwing or _grenade_aiming or cur_mag >= max_mag:
		return false
	if res <= 0:
		# Allow infinite range refill if player empties reserve far from table
		_reserve_ammo[current_weapon_id] = int(wd["reserve_max"])
	is_reloading = true
	_reload_duration = float(wd["reload_time"])
	_reload_timer = _reload_duration
	SoundFX.play_reload(current_weapon_id)
	if soldier != null:
		soldier.trigger_reload_anim(_reload_duration, is_crouching)
	reload_progress_changed.emit(0.002)
	ammo_changed.emit(cur_mag, int(_reserve_ammo[current_weapon_id]), max_mag, true)
	return true


func equip_weapon(weapon_id: int) -> void:
	if not WeaponData.WEAPONS.has(weapon_id):
		return
	if weapon_id == current_weapon_id and _switch_timer <= 0.0:
		return

	# Cleanly cancel reload, grenade, and prior weapon cooldown/recoil state
	is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = 0.0
	_fire_just_pressed = false
	_recoil_kick = 0.0
	_recoil_pitch_offset = 0.0
	reload_progress_changed.emit(0.0)
	_grenade_aiming = false
	_grenade_charge = 0.0
	_grenade_throwing = false
	_grenade_throw_elapsed = 0.0
	_grenade_pending_spawn = false
	_grenade_throw_anim = 0.0
	_set_arc_visible(false)

	# Commit new weapon immediately so rapid SWP taps, model swap, and HUD stay in sync
	current_weapon_id = weapon_id
	_pending_weapon_id = -1
	_switch_swapped = true
	var wd: Dictionary = WeaponData.get_weapon(weapon_id)
	_switch_duration = clampf(float(wd["switch_time"]) * 0.72, 0.16, 0.32)
	_switch_timer = _switch_duration

	var target_spread: float = float(wd["spread_ads"]) if is_aiming else (float(wd["spread_crouch"]) if is_crouching else float(wd["spread_hip"]))
	_spread = lerpf(_spread, target_spread, 0.65)

	if soldier != null:
		soldier.cancel_reload_anim()
		soldier.cancel_grenade_anim()
		soldier.reset_weapon_action_fx()
		soldier.set_equipped_weapon(current_weapon_id)

	_emit_weapon_and_ammo()
	ads_changed.emit(is_aiming, bool(wd["has_scope"]))
	SoundFX.play_weapon_switch()


func cycle_weapon() -> void:
	var idx: int = WeaponData.ORDER.find(current_weapon_id)
	var next_id: int = int(WeaponData.ORDER[(idx + 1) % WeaponData.ORDER.size()])
	equip_weapon(next_id)


func toggle_grenade_type() -> void:
	active_grenade_type = WeaponData.GrenadeType.SMOKE if active_grenade_type == WeaponData.GrenadeType.FRAG else WeaponData.GrenadeType.FRAG
	grenade_changed.emit(active_grenade_type, int(grenade_counts[WeaponData.GrenadeType.FRAG]), int(grenade_counts[WeaponData.GrenadeType.SMOKE]))
	SoundFX.play_beep()
	var gdata: Dictionary = WeaponData.get_grenade(active_grenade_type)
	GameManager.notify("Selected: %s" % String(gdata["name"]), gdata["accent"] as Color)


func begin_grenade_aim() -> void:
	if _grenade_throwing or _grenade_throw_anim > 0.0:
		return
	var count: int = int(grenade_counts.get(active_grenade_type, 0))
	if count <= 0:
		SoundFX.play_empty()
		GameManager.notify("Out of grenades! Restock at Armory Table", Color(1.0, 0.45, 0.32))
		return
	if is_reloading:
		is_reloading = false
		_reload_timer = 0.0
		if soldier != null:
			soldier.cancel_reload_anim()
		reload_progress_changed.emit(0.0)
		_emit_weapon_and_ammo()
	_grenade_aiming = true
	_grenade_charge = 0.0
	set_firing(false)
	SoundFX.play_grenade_pin()
	_set_arc_visible(true)


func release_grenade() -> void:
	if not _grenade_aiming or _grenade_throwing:
		return
	_grenade_aiming = false
	_set_arc_visible(false)
	var count: int = int(grenade_counts.get(active_grenade_type, 0))
	if count <= 0:
		_grenade_charge = 0.0
		return

	_grenade_throwing = true
	_grenade_throw_elapsed = 0.0
	_grenade_pending_spawn = true
	_grenade_pending_type = active_grenade_type
	_grenade_throw_anim = 0.01
	_grenade_charge = 0.0
	if soldier != null:
		_grenade_throw_duration = soldier.get_grenade_anim_duration()
		_grenade_release_time = soldier.get_grenade_release_time()
		soldier.trigger_grenade_anim()
	else:
		_grenade_throw_duration = 1.78
		_grenade_release_time = 0.96


func _spawn_pending_grenade() -> void:
	if not _grenade_pending_spawn:
		return
	_grenade_pending_spawn = false
	if soldier != null:
		soldier.set_grenade_released(true)
	var count: int = int(grenade_counts.get(_grenade_pending_type, 0))
	if count <= 0:
		return
	grenade_counts[_grenade_pending_type] = count - 1
	grenade_changed.emit(active_grenade_type, int(grenade_counts[WeaponData.GrenadeType.FRAG]), int(grenade_counts[WeaponData.GrenadeType.SMOKE]))
	SoundFX.play_grenade_throw()

	var parent_node: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent_node != null:
		var proj: GrenadeProjectile = GrenadeProjectile.new()
		parent_node.add_child(proj)
		var fallback_pos: Vector3 = _get_grenade_spawn_pos()
		var spawn_pos: Vector3 = fallback_pos
		if soldier != null:
			var hand_pos: Vector3 = soldier.get_right_hand_world_position()
			if hand_pos.distance_to(camera_pivot.global_position) < 2.2:
				spawn_pos = hand_pos + (-camera.global_transform.basis.z * 0.16)
		var gdata: Dictionary = WeaponData.get_grenade(_grenade_pending_type)
		var spd: float = float(gdata["throw_speed"])
		var dir: Vector3 = (-camera.global_transform.basis.z + Vector3(0.0, 0.28, 0.0)).normalized()
		proj.launch(spawn_pos, dir * spd + velocity * 0.25, _grenade_pending_type)


func cancel_grenade_aim() -> void:
	_grenade_aiming = false
	_grenade_charge = 0.0
	_set_arc_visible(false)


func interact_with_table() -> void:
	if _active_table == null or _active_slot_idx < 0:
		return
	pickup_table_slot(_active_slot_idx)


func pickup_table_slot(slot_idx: int) -> void:
	if _active_table == null or slot_idx < 0:
		return
	var info: Dictionary = _active_table.get_slot_info(slot_idx)
	if info.is_empty():
		return
	if String(info["kind"]) == "weapon":
		var wid: int = int(info["item_id"])
		var wd: Dictionary = WeaponData.get_weapon(wid)
		_mag_ammo[wid] = int(wd["mag_size"])
		_reserve_ammo[wid] = int(wd["reserve_max"])
		if wid == current_weapon_id:
			is_reloading = false
			if soldier != null:
				soldier.cancel_reload_anim()
			reload_progress_changed.emit(0.0)
			_emit_weapon_and_ammo()
			SoundFX.play_weapon_switch()
			GameManager.notify("Ammo Refilled: %s" % String(wd["name"]), wd["accent"] as Color)
		else:
			equip_weapon(wid)
			GameManager.notify("Equipped: %s" % String(wd["name"]), wd["accent"] as Color)
	else:
		var gt: int = int(info["item_id"])
		var gd: Dictionary = WeaponData.get_grenade(gt)
		grenade_counts[gt] = int(gd["max_carry"])
		active_grenade_type = gt
		grenade_changed.emit(active_grenade_type, int(grenade_counts[WeaponData.GrenadeType.FRAG]), int(grenade_counts[WeaponData.GrenadeType.SMOKE]))
		SoundFX.play_weapon_switch()
		GameManager.notify("Restocked: %s (x%d)" % [String(gd["name"]), int(grenade_counts[gt])], gd["accent"] as Color)


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.ui_paused:
		return

	if event is InputEventMouseMotion and _desktop_mouse_captured:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		add_look_delta(mm.relative * 1.1)
	elif event is InputEventMouseButton and _desktop_mouse_captured:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			set_firing(mb.pressed)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			set_aiming(mb.pressed)
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.echo:
			return
		if ke.keycode == KEY_G:
			if ke.pressed:
				begin_grenade_aim()
			else:
				release_grenade()
			return
		if not ke.pressed:
			return
		match ke.keycode:
			KEY_ESCAPE:
				_desktop_mouse_captured = not _desktop_mouse_captured
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _desktop_mouse_captured else Input.MOUSE_MODE_VISIBLE
			KEY_R:
				start_reload()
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
			KEY_5:
				equip_weapon(WeaponData.WeaponId.GRENADE_LAUNCHER)


func set_desktop_mouse_captured(captured: bool) -> void:
	_desktop_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	# Smooth damped camera rotation toward target yaw/pitch
	var smooth: float = GameManager.camera_smoothing
	if smooth <= 0.01:
		yaw = _target_yaw
		pitch = _target_pitch
	else:
		var damp_rate: float = lerpf(32.0, 6.5, smooth)
		var alpha: float = minf(delta * damp_rate, 1.0)
		yaw = lerpf(yaw, _target_yaw, alpha)
		pitch = lerpf(pitch, _target_pitch, alpha)

	var wd: Dictionary = WeaponData.get_weapon(current_weapon_id)
	# Smooth recoil recovery
	_recoil_pitch_offset = lerpf(_recoil_pitch_offset, 0.0, minf(delta * float(wd["recoil_recover"]), 1.0))
	_shake_amount = lerpf(_shake_amount, 0.0, minf(delta * 12.0, 1.0))

	if GameManager.ui_paused:
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 12.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 12.0, 1.0))
		return

	# Combine mobile analog stick with keyboard WASD
	var kb_input: Vector2 = Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var use_joystick: bool = _move_input.length_squared() > 0.0001
	var input_vec: Vector2 = _move_input if use_joystick else kb_input.limit_length(1.0)
	var input_mag: float = _move_magnitude if use_joystick else input_vec.length()
	_sprint_desktop = Input.is_action_pressed("sprint")

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	# Keep CharacterBody3D root unrotated so camera orbits freely around the player
	rotation.y = 0.0

	var basis_yaw: Basis = Basis(Vector3.UP, yaw)
	var move_dir: Vector3 = basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y)

	# Update fire facing timer first so speed, crouch lock, facing, and animations stay in sync
	if _fire_facing_timer > 0.0:
		_fire_facing_timer = maxf(_fire_facing_timer - delta, 0.0)
	var is_firing_combat: bool = is_firing_input or _fire_facing_timer > 0.0
	var in_combat_stance: bool = is_aiming or is_firing_combat

	# Walk vs Run hysteresis band [0.62, 0.70) prevents flickering near threshold
	if is_crouching or in_combat_stance or input_mag < MOVE_IDLE_THRESHOLD:
		_is_running = false
	elif _sprint_desktop:
		_is_running = true
	elif input_mag >= RUN_ENTER_THRESHOLD:
		_is_running = true
	elif input_mag <= RUN_EXIT_THRESHOLD:
		_is_running = false

	var crouch_locked: bool = is_crouching and in_combat_stance
	if crouch_locked:
		# STRICT CROUCH LOCK: stay firmly planted when crouched AND aiming or firing
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var max_speed: float = WALK_SPEED
		if is_crouching:
			max_speed = CROUCH_SPEED
		elif in_combat_stance:
			max_speed = WALK_SPEED * COMBAT_SPEED_MULT
		elif _is_running:
			max_speed = SPRINT_SPEED
		elif input_mag >= MOVE_IDLE_THRESHOLD:
			var walk_t: float = clampf((input_mag - MOVE_IDLE_THRESHOLD) / (0.65 - MOVE_IDLE_THRESHOLD), 0.0, 1.0)
			max_speed = lerpf(WALK_SPEED * 0.55, WALK_SPEED, walk_t)

		var target_vel: Vector3 = move_dir.normalized() * max_speed if move_dir.length_squared() > 0.0001 else Vector3.ZERO
		var rate: float = ACCEL if move_dir.length_squared() > 0.001 else DECEL
		velocity.x = lerpf(velocity.x, target_vel.x, minf(delta * rate, 1.0))
		velocity.z = lerpf(velocity.z, target_vel.z, minf(delta * rate, 1.0))

	move_and_slide()

	global_position.x = clampf(global_position.x, -move_bounds.x, move_bounds.x)
	global_position.z = clampf(global_position.z, -12.0, move_bounds.y)

	# Smoothly rotate character independently of the free-orbit camera
	var lock_to_aim: bool = in_combat_stance or _grenade_aiming or _grenade_throwing
	if lock_to_aim:
		_character_yaw = lerp_angle(_character_yaw, yaw, minf(delta * 16.0, 1.0))
	elif move_dir.length_squared() > 0.001:
		var move_yaw: float = atan2(-move_dir.x, -move_dir.z)
		_character_yaw = lerp_angle(_character_yaw, move_yaw, minf(delta * 11.0, 1.0))
	soldier.rotation.y = _character_yaw

	# Smooth collision height for crouch
	var cap: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
	if cap != null:
		var target_h: float = 1.24 if is_crouching else 1.78
		cap.height = lerpf(cap.height, target_h, minf(delta * 12.0, 1.0))
		collision_shape.position.y = cap.height * 0.5

	# Third-person free-orbit shoulder camera with recoil climb + subtle shake
	var eff_pitch: float = clampf(pitch + _recoil_pitch_offset, PITCH_MIN, PITCH_MAX)
	var shake_x: float = randf_range(-_shake_amount, _shake_amount)
	var shake_y: float = randf_range(-_shake_amount, _shake_amount)
	var target_pivot_y: float = 1.12 if is_crouching else 1.54
	camera_pivot.position.y = lerpf(camera_pivot.position.y, target_pivot_y, minf(delta * 10.0, 1.0))
	camera_pivot.rotation.x = eff_pitch + shake_y
	camera_pivot.rotation.y = yaw + shake_x

	var target_arm_len: float = float(wd["ads_arm_len"]) if is_aiming else 3.25
	var target_arm_x: float = float(wd["ads_arm_x"]) if is_aiming else 0.62
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm_len, minf(delta * 11.0, 1.0))
	spring_arm.position.x = lerpf(spring_arm.position.x, target_arm_x, minf(delta * 11.0, 1.0))

	var target_fov: float = float(wd["ads_fov"]) if is_aiming else 70.0
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 12.0, 1.0))

	# Weapon switch draw-up timer (model & HUD are already committed immediately)
	var switch_prog: float = 0.0
	if _switch_timer > 0.0:
		_switch_timer -= delta
		switch_prog = 1.0 - clampf(_switch_timer / maxf(_switch_duration, 0.05), 0.0, 1.0)
		if _switch_timer <= 0.0:
			_switch_timer = 0.0
			_pending_weapon_id = -1
			switch_prog = 0.0

	# Reload update
	if is_reloading:
		_reload_timer -= delta
		var rprog: float = 1.0 - clampf(_reload_timer / maxf(_reload_duration, 0.05), 0.0, 1.0)
		reload_progress_changed.emit(rprog)
		if _reload_timer <= 0.0:
			is_reloading = false
			var max_mag: int = int(wd["mag_size"])
			var cur_mag: int = int(_mag_ammo.get(current_weapon_id, 0))
			var res: int = int(_reserve_ammo.get(current_weapon_id, 0))
			var needed: int = max_mag - cur_mag
			var load_amt: int = mini(needed, res)
			_mag_ammo[current_weapon_id] = cur_mag + load_amt
			_reserve_ammo[current_weapon_id] = res - load_amt
			reload_progress_changed.emit(0.0)
			_emit_weapon_and_ammo()

	# Grenade charge / timed throw release synchronized with Toss Grenade.fbx
	if _grenade_aiming:
		_grenade_charge = minf(_grenade_charge + delta * 3.0, 1.0)
		_update_grenade_arc()
	if _grenade_throwing:
		_grenade_throw_elapsed += delta
		var timer_prog: float = clampf(_grenade_throw_elapsed / maxf(_grenade_throw_duration, 0.1), 0.0, 1.0)
		if soldier != null and soldier.is_grenade_anim_active():
			_grenade_throw_anim = maxf(soldier.get_grenade_progress(), timer_prog)
		else:
			_grenade_throw_anim = timer_prog

		if _grenade_pending_spawn and (_grenade_throw_anim >= SoldierVisual.GRENADE_RELEASE_FRAC or _grenade_throw_elapsed >= _grenade_release_time):
			_spawn_pending_grenade()

		var anim_done: bool = (soldier == null) or (not soldier.is_grenade_anim_active() and not _grenade_pending_spawn)
		if _grenade_throw_elapsed >= _grenade_throw_duration or (anim_done and _grenade_throw_elapsed >= _grenade_release_time + 0.12):
			_grenade_throwing = false
			_grenade_pending_spawn = false
			_grenade_throw_elapsed = 0.0
			_grenade_throw_anim = 0.0

	# Hover target check & interactive weapon table check
	_update_target_hover()
	_update_table_interaction()

	# Firing update
	if _fire_cooldown > 0.0:
		_fire_cooldown -= delta
	var is_auto: bool = bool(wd["auto"])
	var wants_fire: bool = false
	if not _grenade_aiming and not _grenade_throwing and _switch_timer <= 0.0:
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
	var in_sniper_scope: bool = is_aiming and bool(wd["has_scope"])
	soldier.visible = not in_sniper_scope

	# Rhythmic surface-aware footstep SFX synced to grounded horizontal velocity
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and h_speed > 0.45 and not crouch_locked:
		var step_interval: float = 0.44
		if is_crouching:
			step_interval = 0.58
		elif _is_running:
			step_interval = 0.30
		elif in_combat_stance:
			step_interval = 0.48
		else:
			step_interval = clampf(0.50 - (h_speed / WALK_SPEED) * 0.10, 0.36, 0.54)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			var on_concrete: bool = (global_position.z >= 3.0 and absf(global_position.x) <= 24.0)
			SoundFX.play_footstep(on_concrete, _is_running, is_crouching)
			_footstep_timer = step_interval
	else:
		_footstep_timer = minf(_footstep_timer, 0.08)

	# Animate soldier character
	var local_v: Vector3 = soldier.global_transform.basis.inverse() * velocity
	var rel_prog: float = clampf(1.0 - (_reload_timer / maxf(_reload_duration, 0.05)), 0.002, 1.0) if is_reloading else 0.0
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
		active_grenade_type,
		input_mag,
		_is_running,
		is_firing_combat
	)


func _update_table_interaction() -> void:
	if _active_table == null:
		var node: Node = get_tree().get_first_node_in_group("weapon_tables")
		if node is WeaponTable:
			_active_table = node as WeaponTable
	if _active_table == null:
		return

	var look_dir: Vector3 = -camera.global_transform.basis.z
	var slot_idx: int = _active_table.get_nearest_slot(global_position + Vector3(0.0, 1.0, 0.0), look_dir, 3.6)
	_active_slot_idx = slot_idx
	if slot_idx >= 0:
		var info: Dictionary = _active_table.get_slot_info(slot_idx)
		var lbl: String = String(info.get("label", "Interact"))
		if not _last_prompt_visible or lbl != _last_prompt_label:
			_last_prompt_visible = true
			_last_prompt_label = lbl
			interact_prompt_changed.emit(true, lbl, info.get("accent", Color(1.0, 0.84, 0.3)) as Color)
	else:
		if _last_prompt_visible:
			_last_prompt_visible = false
			_last_prompt_label = ""
			interact_prompt_changed.emit(false, "", Color.WHITE)

	var nearby_items: Array[Dictionary] = _active_table.get_nearby_slots(global_position + Vector3(0.0, 1.0, 0.0), 4.6)
	var is_near: bool = not nearby_items.is_empty()
	if is_near != _loot_drawer_open:
		_loot_drawer_open = is_near
		nearby_loot_changed.emit(nearby_items)


func _update_target_hover() -> void:
	var hit: Dictionary = _raycast_center(0.0, 140.0)
	var hovering: bool = false
	if not hit.is_empty():
		var col: Object = hit["collider"] as Object
		if col is Node:
			var col_node: Node = col as Node
			if col_node.is_in_group("targets") or (col_node.get_parent() != null and col_node.get_parent().is_in_group("targets")):
				hovering = true
	if hovering != _hovering_target:
		_hovering_target = hovering
		target_hovered.emit(_hovering_target)


func _try_fire() -> void:
	var wd: Dictionary = WeaponData.get_weapon(current_weapon_id)
	var cur_mag: int = int(_mag_ammo.get(current_weapon_id, 0))
	if cur_mag <= 0:
		SoundFX.play_empty()
		_fire_cooldown = 0.25
		start_reload()
		return

	cur_mag -= 1
	_mag_ammo[current_weapon_id] = cur_mag
	_fire_cooldown = float(wd["fire_rate"])
	_fire_facing_timer = 0.45
	_character_yaw = lerp_angle(_character_yaw, yaw, 0.42)
	soldier.rotation.y = _character_yaw
	_recoil_kick = float(wd["recoil_kick"])
	_spread = minf(_spread + float(wd["spread_shot_add"]), float(wd["spread_max"]))
	var climb: float = float(wd["recoil_climb_ads"]) if is_aiming else float(wd["recoil_climb"])
	_recoil_pitch_offset = minf(_recoil_pitch_offset + climb, 0.20)
	add_camera_shake(float(wd["shake"]))

	SoundFX.play_weapon_shot(current_weapon_id)
	soldier.trigger_fire_anim(is_crouching)
	soldier.trigger_muzzle_flash(clampf(float(wd["recoil_kick"]), 0.7, 1.5))
	GameManager.register_shot()
	ammo_changed.emit(cur_mag, int(_reserve_ammo.get(current_weapon_id, 0)), int(wd["mag_size"]), false)

	var pellets: int = int(wd["pellets"])
	var max_range: float = float(wd["range"])
	var score_mult: float = float(wd["score_mult"])
	var tracer_col: Color = wd["tracer_color"] as Color
	var tracer_w: float = float(wd["tracer_width"])
	var muzzle_pos: Vector3 = soldier.get_muzzle_world_position()

	if bool(wd.get("is_launcher", false)):
		var parent_node: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
		if parent_node != null:
			var proj: GrenadeProjectile = GrenadeProjectile.new()
			parent_node.add_child(proj)
			var cam_fwd: Vector3 = -camera.global_transform.basis.z
			var launch_spread_x: float = randf_range(-_spread, _spread)
			var launch_spread_y: float = randf_range(-_spread, _spread)
			var launch_dir: Vector3 = (cam_fwd + camera.global_transform.basis.x * launch_spread_x + camera.global_transform.basis.y * (launch_spread_y + 0.08)).normalized()
			var launch_speed: float = float(wd.get("launch_speed", 30.0))
			var blast_r: float = float(wd.get("blast_radius", 6.8))
			proj.launch_launcher_round(muzzle_pos + launch_dir * 0.22, launch_dir * launch_speed + velocity * 0.15, blast_r)
		if cur_mag == 0:
			start_reload()
		return

	var any_target_hit: bool = false
	var any_bullseye: bool = false

	for i: int in range(pellets):
		var hit: Dictionary = _raycast_center(_spread, max_range)
		var end_pos: Vector3 = camera.global_position + (-camera.global_transform.basis.z) * minf(max_range, 100.0)
		var this_hit: bool = false

		if not hit.is_empty():
			end_pos = hit["position"] as Vector3
			var normal: Vector3 = hit["normal"] as Vector3
			var col: Object = hit["collider"] as Object
			var target_node: Node = null
			if col is Node:
				var col_node: Node = col as Node
				if col_node.has_method("on_bullet_hit"):
					target_node = col_node
				elif col_node.get_parent() != null and col_node.get_parent().has_method("on_bullet_hit"):
					target_node = col_node.get_parent()

			if target_node != null:
				var res: Variant = target_node.on_bullet_hit(end_pos, normal, score_mult)
				if res is Dictionary and bool((res as Dictionary).get("hit", false)):
					this_hit = true
					any_target_hit = true
					if bool((res as Dictionary).get("bullseye", false)):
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
		start_reload()


func _raycast_center(spread_rad: float, max_dist: float = 140.0) -> Dictionary:
	var origin: Vector3 = camera.global_position
	var fwd: Vector3 = -camera.global_transform.basis.z
	if spread_rad > 0.0001:
		var rx: float = randf_range(-spread_rad, spread_rad)
		var ry: float = randf_range(-spread_rad, spread_rad)
		fwd = (fwd + camera.global_transform.basis.x * rx + camera.global_transform.basis.y * ry).normalized()
	var to: Vector3 = origin + fwd * max_dist
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, to)
	q.exclude = [get_rid()]
	q.collide_with_areas = false
	q.collide_with_bodies = true
	return space.intersect_ray(q)


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3, is_hit: bool, color: Color, width: float) -> void:
	var parent: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent == null:
		return
	var tracer: BulletTracer = BulletTracer.new()
	parent.add_child(tracer)
	tracer.setup(from_pos, to_pos, is_hit, color, width)


func _spawn_impact(pos: Vector3, normal: Vector3, color: Color, sparks: bool) -> void:
	var parent: Node = _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent == null:
		return
	var fx: ImpactFX = ImpactFX.new()
	parent.add_child(fx)
	fx.setup(pos, normal, color, sparks)
