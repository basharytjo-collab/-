extends TargetBase
class_name TargetMoving

@export var move_axis := Vector3(1.0, 0.0, 0.0)
@export var move_range := 4.5
@export var move_speed := 1.4
@export var phase_offset := 0.0

var _origin := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	is_moving_target = true
	super._ready()
	_origin = position
	_time = phase_offset


func _process(delta: float) -> void:
	super._process(delta)
	if _hidden_by_mode:
		return
	var mult := 1.45 if GameManager.mode == GameManager.GameMode.MOVING_ONLY else 1.0
	_time += delta * move_speed * mult
	position = _origin + move_axis.normalized() * sin(_time) * move_range
