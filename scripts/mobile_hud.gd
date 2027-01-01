extends CanvasLayer
class_name MobileHUD

@export var player_path: NodePath

var player: PlayerController

var joystick: VirtualJoystick
var crosshair: Crosshair
var score_label: Label
var stats_label: Label
var timer_label: Label
var ammo_label: Label
var mode_btn: Button
var popup_label: Label
var reload_bar: ProgressBar

var btn_fire: Control
var btn_aim: Button
var btn_reload: Button
var btn_jump: Button
var btn_crouch: Button
var btn_settings: Button

var settings_panel: PanelContainer
var sens_slider: HSlider
var sens_val_label: Label
var chk_aim_assist: CheckButton
var chk_auto_fire: CheckButton
var chk_mute: CheckButton

var results_panel: PanelContainer
var results_summary: Label

var _look_finger_id := -1
var _fire_finger_id := -1
var _popup_timer := 0.0
var _fire_btn_pressed := false


func _ready() -> void:
	_build_ui()

	if not player_path.is_empty():
		player = get_node_or_null(player_path) as PlayerController
	if player == null:
		var found := get_tree().get_first_node_in_group("player")
		if found is PlayerController:
			player = found

	if player != null:
		player.ammo_changed.connect(_on_ammo_changed)
		player.reload_progress_changed.connect(_on_reload_progress)
		player.ads_changed.connect(_on_ads_changed)
		player.crouch_changed.connect(_on_crouch_changed)
		player.crosshair_spread_changed.connect(_on_spread_changed)
		player.hitmarker_triggered.connect(_on_hitmarker)
		player.target_hovered.connect(_on_target_hovered)

	GameManager.stats_changed.connect(_refresh_stats)
	GameManager.target_scored.connect(_on_target_scored)
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.drill_finished.connect(_on_drill_finished)
	GameManager.settings_changed.connect(_refresh_settings_ui)

	_refresh_stats()
	_refresh_mode_button()
	_refresh_settings_ui()


func _process(delta: float) -> void:
	if _popup_timer > 0.0:
		_popup_timer -= delta
		popup_label.modulate.a = clampf(_popup_timer / 0.45, 0.0, 1.0)
		popup_label.offset_top -= delta * 24.0
		popup_label.offset_bottom -= delta * 24.0
		if _popup_timer <= 0.0:
			popup_label.visible = false


func _input(event: InputEvent) -> void:
	# Multi-touch handler for camera look drag AND drag-capable fire button
	if settings_panel.visible or results_panel.visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			# Check Fire button first (generous hit zone)
			if _fire_finger_id == -1 and _is_inside_control(btn_fire, event.position, 14.0):
				_fire_finger_id = event.index
				_fire_btn_pressed = true
				if player != null:
					player.set_firing(true)
				btn_fire.queue_redraw()
				return

			# Skip if joystick already owns this finger or if touch is on top HUD / action buttons
			if joystick != null and joystick.is_tracking_finger(event.index):
				return
			if _is_inside_control(btn_aim, event.position, 6.0) or \
			   _is_inside_control(btn_reload, event.position, 6.0) or \
			   _is_inside_control(btn_jump, event.position, 6.0) or \
			   _is_inside_control(btn_crouch, event.position, 6.0) or \
			   _is_inside_control(btn_settings, event.position, 8.0) or \
			   _is_inside_control(mode_btn, event.position, 8.0):
				return

			# Right side (or anywhere outside joystick zone) turns camera
			var vp_size := get_viewport().get_visible_rect().size
			if _look_finger_id == -1 and event.position.x > vp_size.x * 0.32:
				_look_finger_id = event.index
		else:
			if event.index == _fire_finger_id:
				_fire_finger_id = -1
				_fire_btn_pressed = false
				if player != null:
					player.set_firing(false)
				btn_fire.queue_redraw()
			if event.index == _look_finger_id:
				_look_finger_id = -1

	elif event is InputEventScreenDrag:
		if event.index == _look_finger_id and player != null:
			player.add_look_delta(event.relative)
		elif event.index == _fire_finger_id and player != null:
			# Allow subtle aim tracking while holding the FIRE thumb!
			player.add_look_delta(event.relative * 0.85)


func _is_inside_control(ctrl: Control, pos: Vector2, pad: float = 0.0) -> bool:
	if ctrl == null or not ctrl.is_visible_in_tree():
		return false
	var r := ctrl.get_global_rect().grow(pad)
	return r.has_point(pos)


func _style_tactical_btn(btn: Button, bg: Color, border: Color, radius: int = 28) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.set_border_width_all(2)
	n.set_corner_radius_all(radius)
	btn.add_theme_stylebox_override("normal", n)

	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.lightened(0.18)
	p.border_color = Color(1.0, 0.82, 0.25, 0.95)
	btn.add_theme_stylebox_override("pressed", p)

	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.08)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	btn.focus_mode = Control.FOCUS_NONE


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP LEFT STATS CARD ---
	var stats_box := PanelContainer.new()
	stats_box.position = Vector2(18, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.10, 0.14, 0.62)
	sb.border_color = Color(0.96, 0.76, 0.24, 0.65)
	sb.border_width_left = 4
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	stats_box.add_theme_stylebox_override("panel", sb)
	stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats_box)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 2)
	stats_box.add_child(svb)

	score_label = Label.new()
	score_label.text = "SCORE: 0"
	score_label.add_theme_font_size_override("font_size", 22)
	score_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	svb.add_child(score_label)

	stats_label = Label.new()
	stats_label.text = "ACC: 0%  |  STREAK: 0"
	stats_label.add_theme_font_size_override("font_size", 14)
	stats_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	svb.add_child(stats_label)

	# --- TOP CENTER TIMER (for 60s Drill) ---
	timer_label = Label.new()
	timer_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_label.offset_left = -90
	timer_label.offset_right = 90
	timer_label.offset_top = 14
	timer_label.offset_bottom = 56
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 30)
	timer_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	timer_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	timer_label.add_theme_constant_override("shadow_offset_y", 2)
	timer_label.visible = false
	root.add_child(timer_label)

	# --- TOP RIGHT MODE + SETTINGS ---
	var top_right := HBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -260
	top_right.offset_right = -18
	top_right.offset_top = 16
	top_right.offset_bottom = 66
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 10)
	root.add_child(top_right)

	mode_btn = Button.new()
	mode_btn.custom_minimum_size = Vector2(142, 46)
	mode_btn.add_theme_font_size_override("font_size", 15)
	_style_tactical_btn(mode_btn, Color(0.10, 0.14, 0.19, 0.72), Color(0.95, 0.75, 0.25, 0.7), 10)
	mode_btn.pressed.connect(_on_mode_btn_pressed)
	top_right.add_child(mode_btn)

	btn_settings = Button.new()
	btn_settings.text = "SET"
	btn_settings.custom_minimum_size = Vector2(68, 46)
	btn_settings.add_theme_font_size_override("font_size", 15)
	_style_tactical_btn(btn_settings, Color(0.10, 0.14, 0.19, 0.72), Color(0.75, 0.82, 0.90, 0.6), 10)
	btn_settings.pressed.connect(func():
		SoundFX.play_beep()
		settings_panel.visible = not settings_panel.visible
	)
	top_right.add_child(btn_settings)

	# --- CENTER CROSSHAIR & POPUP ---
	crosshair = Crosshair.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -48
	crosshair.offset_top = -48
	crosshair.offset_right = 48
	crosshair.offset_bottom = 48
	root.add_child(crosshair)

	reload_bar = ProgressBar.new()
	reload_bar.set_anchors_preset(Control.PRESET_CENTER)
	reload_bar.offset_left = -52
	reload_bar.offset_right = 52
	reload_bar.offset_top = 34
	reload_bar.offset_bottom = 44
	reload_bar.max_value = 1.0
	reload_bar.show_percentage = false
	reload_bar.visible = false
	var rbg := StyleBoxFlat.new()
	rbg.bg_color = Color(0, 0, 0, 0.55)
	rbg.set_corner_radius_all(4)
	var rfill := StyleBoxFlat.new()
	rfill.bg_color = Color(0.98, 0.78, 0.22)
	rfill.set_corner_radius_all(4)
	reload_bar.add_theme_stylebox_override("background", rbg)
	reload_bar.add_theme_stylebox_override("fill", rfill)
	root.add_child(reload_bar)

	popup_label = Label.new()
	popup_label.set_anchors_preset(Control.PRESET_CENTER)
	popup_label.offset_left = -160
	popup_label.offset_right = 160
	popup_label.offset_top = -95
	popup_label.offset_bottom = -55
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_label.add_theme_font_size_override("font_size", 22)
	popup_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	popup_label.add_theme_constant_override("shadow_offset_y", 2)
	popup_label.visible = false
	root.add_child(popup_label)

	# --- BOTTOM CENTER AMMO BADGE ---
	var ammo_box := PanelContainer.new()
	ammo_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ammo_box.offset_left = -74
	ammo_box.offset_right = 74
	ammo_box.offset_top = -62
	ammo_box.offset_bottom = -16
	var ab := StyleBoxFlat.new()
	ab.bg_color = Color(0.07, 0.10, 0.14, 0.65)
	ab.border_color = Color(0.85, 0.88, 0.92, 0.35)
	ab.set_border_width_all(1)
	ab.set_corner_radius_all(10)
	ammo_box.add_theme_stylebox_override("panel", ab)
	ammo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ammo_box)

	ammo_label = Label.new()
	ammo_label.text = "30 / 30"
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_label.add_theme_font_size_override("font_size", 22)
	ammo_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	ammo_box.add_child(ammo_label)

	# --- BOTTOM LEFT VIRTUAL ANALOG JOYSTICK ---
	joystick = VirtualJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 34
	joystick.offset_bottom = -28
	joystick.offset_right = 234
	joystick.offset_top = -228
	joystick.value_changed.connect(func(vec: Vector2):
		if player != null:
			player.set_move_input(vec)
	)
	root.add_child(joystick)

	# --- BOTTOM RIGHT TOUCH ACTION ARC ---
	var right_anchor := Control.new()
	right_anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_anchor.offset_left = -310
	right_anchor.offset_top = -290
	right_anchor.offset_right = 0
	right_anchor.offset_bottom = 0
	right_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_anchor)

	# Custom-drawn large primary FIRE button (handles multi-touch + drag-aiming!)
	btn_fire = Control.new()
	btn_fire.position = Vector2(166, 134)
	btn_fire.size = Vector2(114, 114)
	btn_fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_fire.draw.connect(_draw_fire_button)
	right_anchor.add_child(btn_fire)

	# AIM (ADS) Button
	btn_aim = Button.new()
	btn_aim.text = "AIM"
	btn_aim.position = Vector2(180, 44)
	btn_aim.size = Vector2(78, 72)
	btn_aim.add_theme_font_size_override("font_size", 18)
	_style_tactical_btn(btn_aim, Color(0.10, 0.14, 0.19, 0.65), Color(0.88, 0.92, 0.96, 0.55), 36)
	btn_aim.pressed.connect(func():
		if player != null:
			player.toggle_ads()
	)
	right_anchor.add_child(btn_aim)

	# RELOAD Button
	btn_reload = Button.new()
	btn_reload.text = "RLD"
	btn_reload.position = Vector2(74, 184)
	btn_reload.size = Vector2(72, 68)
	btn_reload.add_theme_font_size_override("font_size", 16)
	_style_tactical_btn(btn_reload, Color(0.10, 0.14, 0.19, 0.65), Color(0.88, 0.92, 0.96, 0.5), 34)
	btn_reload.pressed.connect(func():
		if player != null:
			player.trigger_reload()
	)
	right_anchor.add_child(btn_reload)

	# JUMP Button
	btn_jump = Button.new()
	btn_jump.text = "JMP"
	btn_jump.position = Vector2(88, 92)
	btn_jump.size = Vector2(70, 66)
	btn_jump.add_theme_font_size_override("font_size", 16)
	_style_tactical_btn(btn_jump, Color(0.10, 0.14, 0.19, 0.65), Color(0.88, 0.92, 0.96, 0.5), 33)
	btn_jump.pressed.connect(func():
		if player != null:
			player.trigger_jump()
	)
	right_anchor.add_child(btn_jump)

	# CROUCH Button
	btn_crouch = Button.new()
	btn_crouch.text = "CRH"
	btn_crouch.position = Vector2(4, 184)
	btn_crouch.size = Vector2(60, 60)
	btn_crouch.add_theme_font_size_override("font_size", 14)
	_style_tactical_btn(btn_crouch, Color(0.10, 0.14, 0.19, 0.62), Color(0.88, 0.92, 0.96, 0.45), 30)
	btn_crouch.pressed.connect(func():
		if player != null:
			player.toggle_crouch()
	)
	right_anchor.add_child(btn_crouch)

	# --- SETTINGS OVERLAY PANEL ---
	settings_panel = _build_settings_panel()
	settings_panel.visible = false
	root.add_child(settings_panel)

	# --- DRILL RESULTS OVERLAY ---
	results_panel = _build_results_panel()
	results_panel.visible = false
	root.add_child(results_panel)


func _draw_fire_button() -> void:
	var c := btn_fire.size * 0.5
	var r := 52.0
	var bg := Color(0.92, 0.34, 0.18, 0.88) if _fire_btn_pressed else Color(0.84, 0.24, 0.16, 0.62)
	var border := Color(1.0, 0.88, 0.38, 0.98) if _fire_btn_pressed else Color(1.0, 0.82, 0.62, 0.82)
	btn_fire.draw_circle(c, r + 4.0, Color(0, 0, 0, 0.34))
	btn_fire.draw_circle(c, r, bg)
	btn_fire.draw_arc(c, r, 0.0, TAU, 40, border, 3.5, true)
	# Bullet / target icon inside fire button
	var ic := Color(1, 1, 1, 0.95)
	btn_fire.draw_arc(c, 22.0, 0.0, TAU, 24, ic, 2.5, true)
	btn_fire.draw_circle(c, 5.5, ic)
	btn_fire.draw_line(c + Vector2(-28, 0), c + Vector2(-12, 0), ic, 2.8)
	btn_fire.draw_line(c + Vector2(12, 0), c + Vector2(28, 0), ic, 2.8)
	btn_fire.draw_line(c + Vector2(0, -28), c + Vector2(0, -12), ic, 2.8)
	btn_fire.draw_line(c + Vector2(0, 12), c + Vector2(0, 28), ic, 2.8)


func _build_settings_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -195
	p.offset_right = 195
	p.offset_top = -175
	p.offset_bottom = 175
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.16, 0.94)
	sb.border_color = Color(0.95, 0.76, 0.25, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	vb.add_child(title)

	var srow := HBoxContainer.new()
	vb.add_child(srow)
	var slbl := Label.new()
	slbl.text = "Touch Sensitivity"
	slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(slbl)
	sens_val_label = Label.new()
	sens_val_label.text = "0.24"
	srow.add_child(sens_val_label)

	sens_slider = HSlider.new()
	sens_slider.min_value = 0.08
	sens_slider.max_value = 0.60
	sens_slider.step = 0.02
	sens_slider.value = GameManager.look_sensitivity
	sens_slider.value_changed.connect(func(v: float):
		GameManager.set_sensitivity(v)
	)
	vb.add_child(sens_slider)

	chk_aim_assist = CheckButton.new()
	chk_aim_assist.text = "Aim Assist"
	chk_aim_assist.toggled.connect(func(v: bool): GameManager.set_aim_assist(v))
	vb.add_child(chk_aim_assist)

	chk_auto_fire = CheckButton.new()
	chk_auto_fire.text = "Auto-Fire on Target"
	chk_auto_fire.toggled.connect(func(v: bool): GameManager.set_auto_fire(v))
	vb.add_child(chk_auto_fire)

	chk_mute = CheckButton.new()
	chk_mute.text = "Mute Audio"
	chk_mute.toggled.connect(func(v: bool): GameManager.set_muted(v))
	vb.add_child(chk_mute)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	vb.add_child(brow)

	var reset_btn := Button.new()
	reset_btn.text = "RESET SCORE"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.custom_minimum_size = Vector2(0, 44)
	_style_tactical_btn(reset_btn, Color(0.24, 0.16, 0.14, 0.9), Color(0.9, 0.45, 0.35, 0.8), 10)
	reset_btn.pressed.connect(func():
		GameManager.reset_round()
		settings_panel.visible = false
	)
	brow.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "RESUME"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0, 44)
	_style_tactical_btn(close_btn, Color(0.18, 0.42, 0.24, 0.95), Color(0.45, 0.92, 0.55, 0.85), 10)
	close_btn.pressed.connect(func():
		SoundFX.play_beep()
		settings_panel.visible = false
	)
	brow.add_child(close_btn)

	return p


func _build_results_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -190
	p.offset_right = 190
	p.offset_top = -140
	p.offset_bottom = 140
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.16, 0.95)
	sb.border_color = Color(1.0, 0.80, 0.25, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)

	var title := Label.new()
	title.text = "60s DRILL COMPLETE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
	vb.add_child(title)

	results_summary = Label.new()
	results_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	results_summary.add_theme_font_size_override("font_size", 18)
	vb.add_child(results_summary)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	vb.add_child(brow)

	var retry := Button.new()
	retry.text = "RETRY"
	retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry.custom_minimum_size = Vector2(0, 46)
	_style_tactical_btn(retry, Color(0.18, 0.42, 0.24, 0.95), Color(0.45, 0.92, 0.55, 0.9), 10)
	retry.pressed.connect(func():
		results_panel.visible = false
		GameManager.set_mode(GameManager.GameMode.DRILL_60)
	)
	brow.add_child(retry)

	var free_btn := Button.new()
	free_btn.text = "FREE MODE"
	free_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	free_btn.custom_minimum_size = Vector2(0, 46)
	_style_tactical_btn(free_btn, Color(0.16, 0.24, 0.34, 0.95), Color(0.55, 0.78, 1.0, 0.85), 10)
	free_btn.pressed.connect(func():
		results_panel.visible = false
		GameManager.set_mode(GameManager.GameMode.FREE_PRACTICE)
	)
	brow.add_child(free_btn)

	return p


func _on_mode_btn_pressed() -> void:
	results_panel.visible = false
	var next_mode := (GameManager.mode + 1) % 3
	GameManager.set_mode(next_mode)


func _refresh_mode_button() -> void:
	match GameManager.mode:
		GameManager.GameMode.FREE_PRACTICE:
			mode_btn.text = "MODE: FREE"
		GameManager.GameMode.DRILL_60:
			mode_btn.text = "MODE: 60s"
		GameManager.GameMode.MOVING_ONLY:
			mode_btn.text = "MODE: MOVING"
	timer_label.visible = (GameManager.mode == GameManager.GameMode.DRILL_60)


func _refresh_stats() -> void:
	score_label.text = "SCORE: %d" % GameManager.score
	stats_label.text = "ACC: %d%%  |  STREAK: %d" % [int(round(GameManager.get_accuracy())), GameManager.streak]
	if GameManager.mode == GameManager.GameMode.DRILL_60:
		timer_label.text = "%.1fs" % maxf(GameManager.time_left, 0.0)
		timer_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.36, 0.28) if GameManager.time_left <= 10.0 else Color(1.0, 0.92, 0.45)
		)


func _refresh_settings_ui() -> void:
	sens_slider.set_value_no_signal(GameManager.look_sensitivity)
	sens_val_label.text = "%.2f" % GameManager.look_sensitivity
	chk_aim_assist.set_pressed_no_signal(GameManager.aim_assist)
	chk_auto_fire.set_pressed_no_signal(GameManager.auto_fire)
	chk_mute.set_pressed_no_signal(SoundFX.muted)


func _on_ammo_changed(current: int, max_ammo: int, is_reloading: bool) -> void:
	if is_reloading:
		ammo_label.text = "RELOAD..."
		ammo_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	else:
		ammo_label.text = "%d / %d" % [current, max_ammo]
		var col := Color(1.0, 0.36, 0.28) if current <= 6 else Color(0.96, 0.98, 1.0)
		ammo_label.add_theme_color_override("font_color", col)


func _on_reload_progress(progress: float) -> void:
	reload_bar.visible = progress > 0.001
	reload_bar.value = progress


func _on_ads_changed(is_aiming: bool) -> void:
	crosshair.is_aiming = is_aiming
	if is_aiming:
		_style_tactical_btn(btn_aim, Color(0.20, 0.56, 0.30, 0.85), Color(0.45, 1.0, 0.62, 0.95), 36)
	else:
		_style_tactical_btn(btn_aim, Color(0.10, 0.14, 0.19, 0.65), Color(0.88, 0.92, 0.96, 0.55), 36)


func _on_crouch_changed(is_crouching: bool) -> void:
	if is_crouching:
		_style_tactical_btn(btn_crouch, Color(0.72, 0.54, 0.16, 0.85), Color(1.0, 0.88, 0.38, 0.95), 30)
	else:
		_style_tactical_btn(btn_crouch, Color(0.10, 0.14, 0.19, 0.62), Color(0.88, 0.92, 0.96, 0.45), 30)


func _on_spread_changed(spread: float) -> void:
	crosshair.spread = spread


func _on_hitmarker(is_bullseye: bool) -> void:
	crosshair.trigger_hit(is_bullseye)


func _on_target_hovered(hovered: bool) -> void:
	crosshair.is_hovering = hovered


func _on_target_scored(_points: int, label: String, color: Color, _is_bullseye: bool) -> void:
	popup_label.text = label
	popup_label.add_theme_color_override("font_color", color)
	popup_label.offset_top = -95
	popup_label.offset_bottom = -55
	popup_label.modulate.a = 1.0
	popup_label.visible = true
	_popup_timer = 0.85


func _on_mode_changed(_new_mode: int) -> void:
	_refresh_mode_button()
	_refresh_stats()


func _on_drill_finished(final_score: int, accuracy: float, is_best: bool) -> void:
	var best_txt := " (NEW BEST!)" if is_best else ""
	results_summary.text = "Score: %d%s\nBest: %d\nAccuracy: %d%%\nMax Streak: %d" % [
		final_score,
		best_txt,
		GameManager.best_score_drill,
		int(round(accuracy)),
		GameManager.max_streak,
	]
	results_panel.visible = true
