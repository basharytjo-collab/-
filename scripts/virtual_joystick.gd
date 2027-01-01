extends Control
class_name AnalogJoystick

signal value_changed(vec: Vector2)

@export var outer_radius: float = 78.0
@export var knob_radius: float = 30.0
@export var deadzone: float = 0.12
@export var max_distance: float = 64.0

var output: Vector2 = Vector2.ZERO
var input_enabled: bool = true

var _finger_id: int = -1
var _base_center: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_knob()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reset_knob()


func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		force_release()


func force_release() -> void:
	if _active or _finger_id != -1 or output != Vector2.ZERO:
		_reset_knob()


func get_magnitude() -> float:
	return clampf(output.length(), 0.0, 1.0)


func _reset_knob() -> void:
	_base_center = size * 0.5
	_knob_pos = _base_center
	output = Vector2.ZERO
	_active = false
	_finger_id = -1
	value_changed.emit(output)
	queue_redraw()


func _screen_to_local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _input(event: InputEvent) -> void:
	if not visible or not input_enabled:
		return

	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pos: Vector2 = _screen_to_local(te.position)
		if te.pressed:
			if _finger_id == -1 and local_pos.distance_to(_base_center) <= outer_radius * 1.48:
				_finger_id = te.index
				_active = true
				_update_stick(local_pos)
		elif te.index == _finger_id:
			_reset_knob()
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		if de.index == _finger_id and _active:
			var local_pos: Vector2 = _screen_to_local(de.position)
			_update_stick(local_pos)


func is_tracking_finger(idx: int) -> bool:
	return _finger_id == idx


func _update_stick(local_pos: Vector2) -> void:
	var delta: Vector2 = local_pos - _base_center
	var dist: float = delta.length()
	if dist > max_distance:
		delta = delta.normalized() * max_distance
	_knob_pos = _base_center + delta

	var norm: Vector2 = delta / max_distance
	var mag: float = norm.length()
	if mag < deadzone:
		output = Vector2.ZERO
	else:
		var rescaled: float = (mag - deadzone) / (1.0 - deadzone)
		output = norm.normalized() * clampf(rescaled, 0.0, 1.0)
	value_changed.emit(output)
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = _base_center
	var ring_col: Color = Color(0.95, 0.78, 0.25, 0.85) if _active else Color(1.0, 1.0, 1.0, 0.45)
	var fill_col: Color = Color(0.05, 0.08, 0.12, 0.48) if _active else Color(0.05, 0.08, 0.12, 0.30)

	draw_circle(c, outer_radius, fill_col)
	draw_arc(c, outer_radius, 0.0, TAU, 48, ring_col, 3.0, true)
	draw_arc(c, outer_radius * 0.70, 0.0, TAU, 48, Color(0.95, 0.78, 0.25, 0.22), 1.5, true) # walk/run threshold ring
	draw_arc(c, outer_radius * 0.50, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.14), 1.5, true)

	for i: int in range(4):
		var ang: float = float(i) * PI * 0.5
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		draw_line(c + d * (outer_radius - 13.0), c + d * (outer_radius - 3.0), Color(1.0, 1.0, 1.0, 0.38), 2.5, true)

	if _active and output.length() > 0.1:
		var dir_ang: float = output.angle()
		draw_arc(c, outer_radius + 4.5, dir_ang - 0.55, dir_ang + 0.55, 16, Color(0.98, 0.74, 0.18, 0.92), 4.0, true)
		draw_line(c, _knob_pos, Color(0.98, 0.78, 0.25, 0.35), 8.0, true)

	var knob_col: Color = Color(0.95, 0.75, 0.22, 0.92) if _active else Color(0.90, 0.94, 0.98, 0.68)
	draw_circle(_knob_pos, knob_radius + 3.0, Color(0.0, 0.0, 0.0, 0.36))
	draw_circle(_knob_pos, knob_radius, knob_col)
	draw_circle(_knob_pos, knob_radius * 0.58, Color(0.14, 0.18, 0.22, 0.45))
	draw_arc(_knob_pos, knob_radius, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.85), 2.0, true)
