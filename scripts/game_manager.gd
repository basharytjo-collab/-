extends Node

signal stats_changed
signal target_scored(points: int, label: String, color: Color, is_bullseye: bool)
signal mode_changed(new_mode: int)
signal drill_finished(final_score: int, accuracy: float, is_best: bool)
signal settings_changed

enum GameMode {
	FREE_PRACTICE = 0,
	DRILL_60 = 1,
	MOVING_ONLY = 2,
}

const SAVE_PATH := "user://tactical_range_save.cfg"
const DRILL_DURATION := 60.0

var mode: int = GameMode.FREE_PRACTICE
var score := 0
var best_score_drill := 0
var shots_fired := 0
var shots_hit := 0
var streak := 0
var max_streak := 0
var time_left := DRILL_DURATION
var drill_active := false

# Player preferences
var look_sensitivity := 0.24
var invert_y := false
var auto_fire := false
var aim_assist := true


func _ready() -> void:
	_load_save()


func _process(delta: float) -> void:
	if mode == GameMode.DRILL_60 and drill_active:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			drill_active = false
			var acc := get_accuracy()
			var is_best := false
			if score > best_score_drill:
				best_score_drill = score
				is_best = true
				_save_data()
			SoundFX.play_beep()
			drill_finished.emit(score, acc, is_best)
		stats_changed.emit()


func set_mode(new_mode: int) -> void:
	mode = new_mode
	reset_round()
	if mode == GameMode.DRILL_60:
		time_left = DRILL_DURATION
		drill_active = true
	else:
		drill_active = false
	SoundFX.play_beep()
	mode_changed.emit(mode)
	stats_changed.emit()


func reset_round() -> void:
	score = 0
	shots_fired = 0
	shots_hit = 0
	streak = 0
	max_streak = 0
	time_left = DRILL_DURATION
	if mode == GameMode.DRILL_60:
		drill_active = true
	stats_changed.emit()


func register_shot() -> void:
	if mode == GameMode.DRILL_60 and not drill_active:
		return
	shots_fired += 1
	stats_changed.emit()


func register_miss() -> void:
	streak = 0
	stats_changed.emit()


func register_hit(base_points: int, label: String, color: Color, is_bullseye: bool, is_moving: bool) -> void:
	if mode == GameMode.DRILL_60 and not drill_active:
		return
	shots_hit += 1
	streak += 1
	if streak > max_streak:
		max_streak = streak
	var mult := 1.0 + minf(float(streak - 1) * 0.1, 1.0)
	var total := int(round(float(base_points) * mult))
	score += total
	SoundFX.play_hit(is_bullseye, is_moving)
	var txt := "+%d  %s" % [total, label]
	if streak >= 3:
		txt += " x%.1f" % mult
	target_scored.emit(total, txt, color, is_bullseye)
	stats_changed.emit()


func get_accuracy() -> float:
	if shots_fired <= 0:
		return 0.0
	return clampf(float(shots_hit) / float(shots_fired) * 100.0, 0.0, 100.0)


func set_sensitivity(value: float) -> void:
	look_sensitivity = clampf(value, 0.08, 0.6)
	_save_data()
	settings_changed.emit()


func set_muted(value: bool) -> void:
	SoundFX.muted = value
	_save_data()
	settings_changed.emit()


func set_auto_fire(value: bool) -> void:
	auto_fire = value
	_save_data()
	settings_changed.emit()


func set_aim_assist(value: bool) -> void:
	aim_assist = value
	_save_data()
	settings_changed.emit()


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score_drill = int(cfg.get_value("stats", "best_drill", 0))
		look_sensitivity = float(cfg.get_value("settings", "sensitivity", 0.24))
		SoundFX.muted = bool(cfg.get_value("settings", "muted", false))
		auto_fire = bool(cfg.get_value("settings", "auto_fire", false))
		aim_assist = bool(cfg.get_value("settings", "aim_assist", true))


func _save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_drill", best_score_drill)
	cfg.set_value("settings", "sensitivity", look_sensitivity)
	cfg.set_value("settings", "muted", SoundFX.muted)
	cfg.set_value("settings", "auto_fire", auto_fire)
	cfg.set_value("settings", "aim_assist", aim_assist)
	cfg.save(SAVE_PATH)
