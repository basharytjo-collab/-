extends CharacterBody3D
class_name PlayerController

signal ammo_changed(current: int, max_ammo: int, is_reloading: bool)
signal reload_progress_changed(progress: float)
signal ads_changed(is_aiming: bool)
signal crouch_changed(is_crouching: bool)
signal crosshair_spread_changed(spread: float)
signal hitmarker_triggered(is_bullseye: bool)
signal target_hovered(hovered: bool)

const WALK_SPEED := 5.6
const SPRINT_SPEED := 8.0
const CROUCH_SPEED := 3.2
const JUMP_VELOCITY := 5.8
const GRAVITY := 15.5
const ACCEL := 18.0
const DECEL := 14.0

const MAX_AMMO := 30
const FIRE_RATE := 0.125 # seconds between shots
const RELOAD_TIME := 1.35

const PITCH_MIN := -0.95
const PITCH_MAX := 0.85

@export var move_bounds := Vector2(22.0, 18.0)

var yaw := 0.0
var pitch := -0.05
var is_aiming := false
var is_crouching := false
var is_firing_input := false
var ammo := MAX_AMMO
var is_reloading := false

var _move_input := Vector2.ZERO
var _fire_cooldown := 0.0
var _reload_timer := 0.0
var _recoil_kick := 0.0
var _spread := 0.0
var _hovering_target := false
var _desktop_mouse_captured := false
var _sprint_desktop := false

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var soldier: SoldierVisual = $SoldierVisual
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

var _fx_parent: Node3D


func _ready() -> void:
	yaw = rotation.y
	add_to_group("player")
	_fx_parent = get_parent()
	spring_arm.add_excluded_object(get_rid())
	ammo_changed.emit(ammo, MAX_AMMO, false)
	crosshair_spread_changed.emit(0.0)


func set_move_input(vec: Vector2) -> void:
	_move_input = vec.limit_length(1.0)


func add_look_delta(delta_px: Vector2) -> void:
	var sens := GameManager.look_sensitivity * (0.52 if is_aiming else 1.0)
	if _hovering_target and GameManager.aim_assist:
		sens *= 0.72
	yaw -= deg_to_rad(delta_px.x * sens)
	var y_sign := -1.0 if GameManager.invert_y else 1.0
	pitch = clampf(pitch - deg_to_rad(delta_px.y * sens * y_sign), PITCH_MIN, PITCH_MAX)


func set_firing(firing: bool) -> void:
	is_firing_input = firing


func set_aiming(aiming: bool) -> void:
	if is_aiming == aiming:
		return
	is_aiming = aiming
	ads_changed.emit(is_aiming)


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


func trigger_reload() -> void:
	if is_reloading or ammo >= MAX_AMMO:
		return
	is_reloading = true
	_reload_timer = RELOAD_TIME
	SoundFX.play_reload()
	ammo_changed.emit(ammo, MAX_AMMO, true)


func _unhandled_input(event: InputEvent) -> void:
	# Desktop fallback controls for testing in editor or PC
	if event is InputEventMouseMotion and _desktop_mouse_captured:
		add_look_delta(event.relative * 1.1)
	elif event is InputEventMouseButton and _desktop_mouse_captured:
		if event.button_index == MOUSE_BUTTON_LEFT:
			set_firing(event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			set_aiming(event.pressed)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_desktop_mouse_captured = not _desktop_mouse_captured
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _desktop_mouse_captured else Input.MOUSE_MODE_VISIBLE
		elif event.keycode == KEY_R:
			trigger_reload()
		elif event.keycode == KEY_C:
			toggle_crouch()
		elif event.keycode == KEY_SPACE:
			trigger_jump()


func _physics_process(delta: float) -> void:
	# Combine mobile analog stick with optional keyboard WASD
	var kb_input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var input_vec := _move_input if _move_input.length_squared() > 0.01 else kb_input.limit_length(1.0)
	_sprint_desktop = Input.is_action_pressed("sprint")

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	# Rotate soldier to face aiming yaw
	rotation.y = yaw

	# Compute camera-relative horizontal movement
	var basis_yaw := Basis(Vector3.UP, yaw)
	var move_dir := (basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y))
	var input_mag := input_vec.length()

	var max_speed := WALK_SPEED
	if is_crouching:
		max_speed = CROUCH_SPEED
	elif is_aiming:
		max_speed = WALK_SPEED * 0.72
	elif input_mag > 0.88 or _sprint_desktop:
		max_speed = SPRINT_SPEED

	var target_vel := move_dir * max_speed
	var rate := ACCEL if move_dir.length_squared() > 0.001 else DECEL
	velocity.x = lerpf(velocity.x, target_vel.x, minf(delta * rate, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, minf(delta * rate, 1.0))

	move_and_slide()

	# Keep player inside the safe training ground bounds
	global_position.x = clampf(global_position.x, -move_bounds.x, move_bounds.x)
	global_position.z = clampf(global_position.z, -14.0, move_bounds.y)

	# Smooth collision height for crouch
	var cap := collision_shape.shape as CapsuleShape3D
	if cap != null:
		var target_h := 1.25 if is_crouching else 1.78
		cap.height = lerpf(cap.height, target_h, minf(delta * 12.0, 1.0))
		collision_shape.position.y = cap.height * 0.5

	# Update third-person shoulder camera
	var target_pivot_y := 1.12 if is_crouching else 1.54
	camera_pivot.position.y = lerpf(camera_pivot.position.y, target_pivot_y, minf(delta * 10.0, 1.0))
	camera_pivot.rotation.x = pitch

	var target_arm_len := 1.68 if is_aiming else 3.25
	var target_arm_x := 0.50 if is_aiming else 0.62
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm_len, minf(delta * 11.0, 1.0))
	spring_arm.position.x = lerpf(spring_arm.position.x, target_arm_x, minf(delta * 11.0, 1.0))

	var target_fov := 45.0 if is_aiming else 70.0
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 11.0, 1.0))

	# Reload update
	if is_reloading:
		_reload_timer -= delta
		reload_progress_changed.emit(1.0 - clampf(_reload_timer / RELOAD_TIME, 0.0, 1.0))
		if _reload_timer <= 0.0:
			is_reloading = false
			ammo = MAX_AMMO
			reload_progress_changed.emit(0.0)
			ammo_changed.emit(ammo, MAX_AMMO, false)

	# Check if crosshair is hovering a target (for aim assist & auto-fire)
	_update_target_hover()

	# Firing update
	if _fire_cooldown > 0.0:
		_fire_cooldown -= delta
	var wants_fire := is_firing_input or (GameManager.auto_fire and _hovering_target)
	if wants_fire and not is_reloading and _fire_cooldown <= 0.0:
		_try_fire()

	# Decay recoil & spread
	_recoil_kick = lerpf(_recoil_kick, 0.0, minf(delta * 16.0, 1.0))
	var base_spread := 0.0025 if is_aiming else (0.007 if is_crouching else 0.011)
	var move_spread := input_mag * (0.004 if is_aiming else 0.012)
	_spread = lerpf(_spread, base_spread + move_spread, minf(delta * 10.0, 1.0))
	crosshair_spread_changed.emit(_spread)

	# Animate soldier mesh
	var h_speed := Vector2(velocity.x, velocity.z).length()
	var local_v := global_transform.basis.inverse() * velocity
	var rel_prog := (1.0 - clampf(_reload_timer / RELOAD_TIME, 0.0, 1.0)) if is_reloading else 0.0
	soldier.animate(delta, clampf(h_speed / SPRINT_SPEED, 0.0, 1.0), local_v, is_on_floor(), is_crouching, is_aiming, pitch, _recoil_kick, rel_prog)


func _update_target_hover() -> void:
	var hit := _raycast_center(0.0)
	var hovering := false
	if not hit.is_empty():
		var col: Object = hit["collider"]
		if col != null and (col.is_in_group("targets") or (col.get_parent() != null and col.get_parent().is_in_group("targets"))):
			hovering = true
	if hovering != _hovering_target:
		_hovering_target = hovering
		target_hovered.emit(_hovering_target)


func _try_fire() -> void:
	if ammo <= 0:
		SoundFX.play_empty()
		_fire_cooldown = 0.25
		trigger_reload()
		return

	ammo -= 1
	_fire_cooldown = FIRE_RATE
	_recoil_kick = 1.0
	_spread = minf(_spread + 0.006, 0.032)
	pitch = clampf(pitch + (0.008 if is_aiming else 0.015), PITCH_MIN, PITCH_MAX)

	SoundFX.play_gunshot()
	soldier.trigger_muzzle_flash()
	GameManager.register_shot()
	ammo_changed.emit(ammo, MAX_AMMO, false)

	var hit := _raycast_center(_spread)
	var muzzle_pos := soldier.get_muzzle_world_position()
	var end_pos := camera.global_position + (-camera.global_transform.basis.z) * 100.0
	var is_target_hit := false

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
			is_target_hit = true
			var is_bull: bool = target_node.on_bullet_hit(end_pos, normal)
			hitmarker_triggered.emit(is_bull)
			_spawn_impact(end_pos, normal, Color(1.0, 0.85, 0.25), true)
		else:
			GameManager.register_miss()
			_spawn_impact(end_pos, normal, Color(0.86, 0.78, 0.62), false)
	else:
		GameManager.register_miss()

	_spawn_tracer(muzzle_pos, end_pos, is_target_hit)

	if ammo == 0:
		trigger_reload()


func _raycast_center(spread_rad: float) -> Dictionary:
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	if spread_rad > 0.0001:
		var rx := randf_range(-spread_rad, spread_rad)
		var ry := randf_range(-spread_rad, spread_rad)
		fwd = (fwd + camera.global_transform.basis.x * rx + camera.global_transform.basis.y * ry).normalized()
	var to := origin + fwd * 120.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, to)
	q.exclude = [get_rid()]
	q.collide_with_areas = false
	q.collide_with_bodies = true
	return space.intersect_ray(q)


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3, is_hit: bool) -> void:
	var parent := _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent == null:
		return
	var tracer := BulletTracer.new()
	parent.add_child(tracer)
	tracer.setup(from_pos, to_pos, is_hit)


func _spawn_impact(pos: Vector3, normal: Vector3, color: Color, sparks: bool) -> void:
	var parent := _fx_parent if _fx_parent != null else get_tree().current_scene
	if parent == null:
		return
	var fx := ImpactFX.new()
	parent.add_child(fx)
	fx.setup(pos, normal, color, sparks)
