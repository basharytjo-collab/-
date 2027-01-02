extends Node

signal stats_changed
signal target_scored(points: int, label: String, color: Color, is_bullseye: bool)
signal mode_changed(new_mode: int)
signal round_reset
signal drill_finished(final_score: int, accuracy: float, is_best: bool)
signal settings_changed
signal graphics_changed
signal hud_layout_changed
signal notification_requested(text: String, color: Color)

enum GameMode {
	FREE_PRACTICE = 0,
	DRILL_60 = 1,
	MOVING_ONLY = 2,
}

enum GraphicsPreset {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
	ULTRA = 3,
}

const SAVE_PATH: String = "user://tactical_range_save.cfg"
const DRILL_DURATION: float = 60.0

var mode: int = GameMode.FREE_PRACTICE
var score: int = 0
var best_score_drill: int = 0
var shots_fired: int = 0
var shots_hit: int = 0
var streak: int = 0
var max_streak: int = 0
var time_left: float = DRILL_DURATION
var drill_active: bool = false
var ui_paused: bool = false

var _timer_emit_accum: float = 0.0

# Graphics preferences
var graphics_preset: int = GraphicsPreset.HIGH
var shadows_enabled: bool = true
var texture_quality: int = 2 # 0=Low, 1=Med, 2=High, 3=Native
var fps_cap: int = 60 # 0=Unlimited, 30/45/60/90/120

# Control preferences
var look_sensitivity: float = 0.24
var ads_sensitivity_mult: float = 0.52
var camera_smoothing: float = 0.35 # 0.0=instant, 0.9=very smooth
var invert_y: bool = false
var auto_fire: bool = false
var aim_assist: bool = true

# Custom HUD layout: control_id -> { "pos": Vector2, "scale": float, "opacity": float }
var hud_layout: Dictionary = {}


func _ready() -> void:
	_load_save()
	apply_fps_cap()


func _process(delta: float) -> void:
	if mode == GameMode.DRILL_60 and drill_active and not ui_paused:
		time_left -= delta
		_timer_emit_accum += delta
		if time_left <= 0.0:
			time_left = 0.0
			drill_active = false
			var acc: float = get_accuracy()
			var is_best: bool = false
			if score > best_score_drill:
				best_score_drill = score
				is_best = true
				_save_data()
			SoundFX.play_beep()
			stats_changed.emit()
			drill_finished.emit(score, acc, is_best)
		elif _timer_emit_accum >= 0.1:
			_timer_emit_accum = 0.0
			stats_changed.emit()


func set_ui_paused(paused: bool) -> void:
	ui_paused = paused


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
	_timer_emit_accum = 0.0
	if mode == GameMode.DRILL_60:
		drill_active = true
	round_reset.emit()
	stats_changed.emit()


func register_shot() -> void:
	if mode == GameMode.DRILL_60 and not drill_active:
		return
	shots_fired += 1
	stats_changed.emit()


func register_miss() -> void:
	if mode == GameMode.DRILL_60 and not drill_active:
		return
	streak = 0
	stats_changed.emit()


func register_hit(base_points: int, label: String, color: Color, is_bullseye: bool, is_moving: bool) -> void:
	if mode == GameMode.DRILL_60 and not drill_active:
		return
	shots_hit += 1
	streak += 1
	if streak > max_streak:
		max_streak = streak
	var mult: float = 1.0 + minf(float(streak - 1) * 0.1, 1.0)
	var total: int = int(round(float(base_points) * mult))
	score += total
	SoundFX.play_hit(is_bullseye, is_moving)
	var txt: String = "+%d  %s" % [total, label]
	if streak >= 3:
		txt += " x%.1f" % mult
	target_scored.emit(total, txt, color, is_bullseye)
	stats_changed.emit()


func notify(text: String, color: Color = Color(0.96, 0.88, 0.42)) -> void:
	notification_requested.emit(text, color)


func get_accuracy() -> float:
	if shots_fired <= 0:
		return 0.0
	return clampf(float(shots_hit) / float(shots_fired) * 100.0, 0.0, 100.0)


func get_particle_scale() -> float:
	match graphics_preset:
		GraphicsPreset.LOW:
			return 0.45
		GraphicsPreset.MEDIUM:
			return 0.75
		GraphicsPreset.HIGH:
			return 1.0
		_:
			return 1.25


func apply_fps_cap() -> void:
	Engine.max_fps = fps_cap


func set_graphics_preset(preset: int) -> void:
	graphics_preset = clampi(preset, 0, 3)
	match graphics_preset:
		GraphicsPreset.LOW:
			shadows_enabled = false
			texture_quality = 0
		GraphicsPreset.MEDIUM:
			shadows_enabled = true
			texture_quality = 1
		GraphicsPreset.HIGH:
			shadows_enabled = true
			texture_quality = 2
		GraphicsPreset.ULTRA:
			shadows_enabled = true
			texture_quality = 3
	_save_data()
	graphics_changed.emit()
	settings_changed.emit()


func set_shadows_enabled(enabled: bool) -> void:
	shadows_enabled = enabled
	_save_data()
	graphics_changed.emit()
	settings_changed.emit()


func set_texture_quality(q: int) -> void:
	texture_quality = clampi(q, 0, 3)
	_save_data()
	graphics_changed.emit()
	settings_changed.emit()


func set_fps_cap(cap: int) -> void:
	fps_cap = cap
	apply_fps_cap()
	_save_data()
	graphics_changed.emit()
	settings_changed.emit()


func set_sensitivity(value: float) -> void:
	look_sensitivity = clampf(value, 0.06, 0.65)
	_save_data()
	settings_changed.emit()


func set_ads_sensitivity_mult(value: float) -> void:
	ads_sensitivity_mult = clampf(value, 0.20, 1.0)
	_save_data()
	settings_changed.emit()


func set_camera_smoothing(value: float) -> void:
	camera_smoothing = clampf(value, 0.0, 0.90)
	_save_data()
	settings_changed.emit()


func set_invert_y(value: bool) -> void:
	invert_y = value
	_save_data()
	settings_changed.emit()


func set_muted(value: bool) -> void:
	SoundFX.set_muted(value)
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


func set_hud_layout(layout: Dictionary) -> void:
	hud_layout = layout.duplicate(true)
	_save_data()
	hud_layout_changed.emit()


func reset_hud_layout() -> void:
	hud_layout.clear()
	_save_data()
	hud_layout_changed.emit()


func _load_save() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score_drill = int(cfg.get_value("stats", "best_drill", 0))
		graphics_preset = int(cfg.get_value("graphics", "preset", GraphicsPreset.HIGH))
		shadows_enabled = bool(cfg.get_value("graphics", "shadows", true))
		texture_quality = int(cfg.get_value("graphics", "texture_quality", 2))
		fps_cap = int(cfg.get_value("graphics", "fps_cap", 60))

		look_sensitivity = float(cfg.get_value("settings", "sensitivity", 0.24))
		ads_sensitivity_mult = float(cfg.get_value("settings", "ads_sens_mult", 0.52))
		camera_smoothing = float(cfg.get_value("settings", "camera_smoothing", 0.35))
		invert_y = bool(cfg.get_value("settings", "invert_y", false))
		SoundFX.set_muted(bool(cfg.get_value("settings", "muted", false)))
		auto_fire = bool(cfg.get_value("settings", "auto_fire", false))
		aim_assist = bool(cfg.get_value("settings", "aim_assist", true))

		hud_layout.clear()
		if cfg.has_section("hud_layout"):
			for key: String in cfg.get_section_keys("hud_layout"):
				var val: Variant = cfg.get_value("hud_layout", key, null)
				if val is Dictionary:
					hud_layout[key] = val


func _save_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("stats", "best_drill", best_score_drill)
	cfg.set_value("graphics", "preset", graphics_preset)
	cfg.set_value("graphics", "shadows", shadows_enabled)
	cfg.set_value("graphics", "texture_quality", texture_quality)
	cfg.set_value("graphics", "fps_cap", fps_cap)

	cfg.set_value("settings", "sensitivity", look_sensitivity)
	cfg.set_value("settings", "ads_sens_mult", ads_sensitivity_mult)
	cfg.set_value("settings", "camera_smoothing", camera_smoothing)
	cfg.set_value("settings", "invert_y", invert_y)
	cfg.set_value("settings", "muted", SoundFX.muted)
	cfg.set_value("settings", "auto_fire", auto_fire)
	cfg.set_value("settings", "aim_assist", aim_assist)

	for key_var: Variant in hud_layout.keys():
		var key: String = String(key_var)
		cfg.set_value("hud_layout", key, hud_layout[key])

	cfg.save(SAVE_PATH)
