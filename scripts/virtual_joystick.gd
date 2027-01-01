extends Control
class_name VirtualJoystick

signal value_changed(vec: Vector2)

@export var outer_radius := 76.0
@export var knob_radius := 30.0
@export var deadzone := 0.12
@export var max_distance := 62.0

var output := Vector2.ZERO

var _finger_id := -1
var _base_center := Vector2.ZERO
var _knob_pos := Vector2.ZERO
var _active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_knob()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reset_knob()


func _reset_knob() -> void:
	_base_center = size * 0.5
	_knob_pos = _base_center
	output = Vector2.ZERO
	_active = false
	_finger_id = -1
	value_changed.emit(output)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var local_pos: Vector2 = te.position - global_position
		if te.pressed:
			# Grab any touch inside the joystick activation region on the left side
			if _finger_id == -1 and local_pos.distance_to(_base_center) <= outer_radius * 1.55:
				_finger_id = te.index
				_active = true
				_update_stick(local_pos)
		elif te.index == _finger_id:
			_reset_knob()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _finger_id and _active:
			var local_pos: Vector2 = de.position - global_position
			_update_stick(local_pos)


func is_tracking_finger(idx: int) -> bool:
	return _finger_id == idx


func _update_stick(local_pos: Vector2) -> void:
	var delta := local_pos - _base_center
	var dist := delta.length()
	if dist > max_distance:
		delta = delta.normalized() * max_distance
	_knob_pos = _base_center + delta

	var norm := delta / max_distance
	var mag := norm.length()
	if mag < deadzone:
		output = Vector2.ZERO
	else:
		var rescaled := (mag - deadzone) / (1.0 - deadzone)
		output = norm.normalized() * clampf(rescaled, 0.0, 1.0)
	value_changed.emit(output)
	queue_redraw()


func _draw() -> void:
	var c := _base_center
	var ring_col := Color(0.95, 0.78, 0.25, 0.78) if _active else Color(1.0, 1.0, 1.0, 0.42)
	var fill_col := Color(0.06, 0.09, 0.12, 0.42) if _active else Color(0.06, 0.09, 0.12, 0.28)

	# Outer translucent base
	draw_circle(c, outer_radius, fill_col)
	draw_arc(c, outer_radius, 0.0, TAU, 48, ring_col, 3.0, true)
	draw_arc(c, outer_radius * 0.56, 0.0, TAU, 36, Color(1, 1, 1, 0.14), 1.5, true)

	# Subtle N/S/E/W directional guide ticks
	for i in range(4):
		var ang := i * PI * 0.5
		var d := Vector2(cos(ang), sin(ang))
		draw_line(c + d * (outer_radius - 14.0), c + d * (outer_radius - 3.0), Color(1, 1, 1, 0.35), 2.5, true)

	# Active direction arc indicator
	if _active and output.length() > 0.15:
		var dir_ang := output.angle()
		draw_arc(c, outer_radius + 4.0, dir_ang - 0.55, dir_ang + 0.55, 16, Color(0.98, 0.74, 0.18, 0.9), 4.0, true)

	# Connecting stem shadow
	if _active:
		draw_line(c, _knob_pos, Color(0.98, 0.78, 0.25, 0.35), 8.0, true)

	# Inner thumb knob
	var knob_col := Color(0.95, 0.75, 0.22, 0.92) if _active else Color(0.90, 0.94, 0.98, 0.65)
	draw_circle(_knob_pos, knob_radius + 3.0, Color(0, 0, 0, 0.35))
	draw_circle(_knob_pos, knob_radius, knob_col)
	draw_circle(_knob_pos, knob_radius * 0.62, Color(0.14, 0.18, 0.22, 0.45))
	draw_arc(_knob_pos, knob_radius, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 2.0, true)
