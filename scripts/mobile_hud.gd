extends CanvasLayer
class_name MobileHUD

@export var player_path: NodePath

var player: PlayerController

var root: Control
var joystick: AnalogJoystick
var crosshair: Crosshair
var scope_overlay: Control
var stats_box: PanelContainer
var score_label: Label
var stats_label: Label
var timer_label: Label
var ammo_label: Label
var weapon_name_label: Label
var frag_btn: Button
var smoke_btn: Button
var weapon_quick_btns: Dictionary = {}
var mode_btn: Button
var popup_label: Label
var toast_label: Label
var reload_bar: ProgressBar
var interact_banner: PanelContainer
var interact_label: Label

# Action buttons (all customizable in HUD editor!)
var btn_fire: Control
var btn_aim: Button
var btn_reload: Button
var btn_jump: Button
var btn_crouch: Button
var btn_grenade: Button
var btn_switch: Button
var btn_use: Button
var btn_settings: Button

var _custom_controls: Dictionary = {}
var _default_layout: Dictionary = {}
var _editing_layout: Dictionary = {}
var _customizer_active: bool = false
var _selected_ctrl_id: String = "fire"
var _dragging_ctrl_id: String = ""
var _drag_offset: Vector2 = Vector2.ZERO

# Customizer UI
var customizer_overlay: Control
var cust_selected_label: Label
var cust_scale_slider: HSlider
var cust_scale_val: Label
var cust_opacity_slider: HSlider
var cust_opacity_val: Label

# Settings UI
var settings_panel: PanelContainer
var _settings_tabs: Dictionary = {}
var _settings_tab_btns: Dictionary = {}
var _preset_btns: Dictionary = {}
var _tex_btns: Dictionary = {}
var _fps_btns: Dictionary = {}
var chk_shadows: CheckButton
var sens_slider: HSlider
var sens_val_label: Label
var ads_sens_slider: HSlider
var ads_sens_val_label: Label
var smooth_slider: HSlider
var smooth_val_label: Label
var chk_invert_y: CheckButton
var chk_aim_assist: CheckButton
var chk_auto_fire: CheckButton
var chk_mute: CheckButton

# Results UI
var results_panel: PanelContainer
var results_summary: Label

# Cached StyleBoxes to prevent per-toggle allocations
var _sb_aim_off: StyleBoxFlat
var _sb_aim_on: StyleBoxFlat
var _sb_crh_off: StyleBoxFlat
var _sb_crh_on: StyleBoxFlat
var _sb_tab_off: StyleBoxFlat
var _sb_tab_on: StyleBoxFlat

# Touch tracking
var _look_finger_id: int = -1
var _fire_finger_id: int = -1
var _grenade_finger_id: int = -1
var _fire_btn_pressed: bool = false
var _grenade_btn_pressed: bool = false
var _popup_timer: float = 0.0
var _toast_timer: float = 0.0

const CONTROL_LABELS: Dictionary = {
	"joystick": "JOYSTICK",
	"fire": "FIRE",
	"aim": "AIM (ADS)",
	"reload": "RELOAD",
	"jump": "JUMP",
	"crouch": "CROUCH",
	"grenade": "GRENADE",
	"switch": "SWAP WEAPON",
	"use": "INTERACT",
	"mode": "MODE BTN",
	"set": "SETTINGS BTN",
}


func _ready() -> void:
	_init_cached_styles()
	_build_ui()
	_register_default_layout()
	_apply_hud_layout(GameManager.hud_layout)

	if not player_path.is_empty():
		player = get_node_or_null(player_path) as PlayerController
	if player == null:
		var found: Node = get_tree().get_first_node_in_group("player")
		if found is PlayerController:
			player = found

	if player != null:
		player.ammo_changed.connect(_on_ammo_changed)
		player.weapon_changed.connect(_on_weapon_changed)
		player.grenade_changed.connect(_on_grenade_changed)
		player.reload_progress_changed.connect(_on_reload_progress)
		player.ads_changed.connect(_on_ads_changed)
		player.crouch_changed.connect(_on_crouch_changed)
		player.crosshair_spread_changed.connect(_on_spread_changed)
		player.hitmarker_triggered.connect(_on_hitmarker)
		player.target_hovered.connect(_on_target_hovered)
		player.interact_prompt_changed.connect(_on_interact_prompt_changed)

	GameManager.stats_changed.connect(_refresh_stats)
	GameManager.target_scored.connect(_on_target_scored)
	GameManager.mode_changed.connect(_on_mode_changed)
	GameManager.drill_finished.connect(_on_drill_finished)
	GameManager.settings_changed.connect(_refresh_settings_ui)
	GameManager.graphics_changed.connect(_apply_graphics_settings)
	GameManager.hud_layout_changed.connect(func(): _apply_hud_layout(GameManager.hud_layout))
	GameManager.notification_requested.connect(_show_toast)

	get_viewport().size_changed.connect(_on_viewport_resized)

	_refresh_stats()
	_refresh_mode_button()
	_refresh_settings_ui()
	_apply_graphics_settings()


func _init_cached_styles() -> void:
	_sb_aim_off = _make_style(Color(0.10, 0.14, 0.19, 0.68), Color(0.88, 0.92, 0.96, 0.56), 2, 34)
	_sb_aim_on = _make_style(Color(0.18, 0.56, 0.30, 0.88), Color(0.45, 1.0, 0.62, 0.95), 2, 34)
	_sb_crh_off = _make_style(Color(0.10, 0.14, 0.19, 0.66), Color(0.88, 0.92, 0.96, 0.50), 2, 30)
	_sb_crh_on = _make_style(Color(0.72, 0.54, 0.16, 0.88), Color(1.0, 0.88, 0.38, 0.95), 2, 30)
	_sb_tab_off = _make_style(Color(0.12, 0.16, 0.22, 0.85), Color(0.45, 0.54, 0.66, 0.45), 1, 8)
	_sb_tab_on = _make_style(Color(0.88, 0.66, 0.18, 0.92), Color(1.0, 0.88, 0.42, 0.98), 2, 8)


func _make_style(bg: Color, border: Color, border_w: int = 2, radius: int = 28) -> StyleBoxFlat:
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.set_border_width_all(border_w)
	n.set_corner_radius_all(radius)
	return n


func _style_tactical_btn(btn: Button, bg: Color, border: Color, radius: int = 28) -> void:
	var n: StyleBoxFlat = _make_style(bg, border, 2, radius)
	btn.add_theme_stylebox_override("normal", n)
	var p: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	p.bg_color = bg.lightened(0.18)
	p.border_color = Color(1.0, 0.82, 0.25, 0.95)
	btn.add_theme_stylebox_override("pressed", p)
	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.08)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	btn.focus_mode = Control.FOCUS_NONE


func _apply_btn_style(btn: Button, base: StyleBoxFlat) -> void:
	btn.add_theme_stylebox_override("normal", base)
	var p: StyleBoxFlat = base.duplicate() as StyleBoxFlat
	p.bg_color = base.bg_color.lightened(0.16)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("hover", p)


func _process(delta: float) -> void:
	if _popup_timer > 0.0:
		_popup_timer -= delta
		popup_label.modulate.a = clampf(_popup_timer / 0.45, 0.0, 1.0)
		popup_label.offset_top -= delta * 24.0
		popup_label.offset_bottom -= delta * 24.0
		if _popup_timer <= 0.0:
			popup_label.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast_label.modulate.a = clampf(_toast_timer / 0.4, 0.0, 1.0)
		if _toast_timer <= 0.0:
			toast_label.visible = false


func _release_all_touch_inputs() -> void:
	_fire_finger_id = -1
	_look_finger_id = -1
	_grenade_finger_id = -1
	_fire_btn_pressed = false
	_grenade_btn_pressed = false
	if btn_fire != null:
		btn_fire.queue_redraw()
	if joystick != null:
		joystick.force_release()
	if player != null:
		player.set_firing(false)
		player.cancel_grenade_aim()


func _set_overlay_open(open: bool) -> void:
	GameManager.set_ui_paused(open)
	if joystick != null:
		joystick.set_input_enabled(not open)
	if open:
		_release_all_touch_inputs()
		if player != null:
			player.set_desktop_mouse_captured(false)


func _on_viewport_resized() -> void:
	_register_default_layout()
	_apply_hud_layout(_editing_layout if _customizer_active else GameManager.hud_layout)


func _register_default_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 100 or vp.y < 100:
		vp = Vector2(1280, 720)
	var set_sz: Vector2 = Vector2(72, 46)
	var mode_sz: Vector2 = Vector2(154, 46)
	if btn_settings != null:
		set_sz = btn_settings.size.max(btn_settings.get_combined_minimum_size())
	if mode_btn != null:
		mode_sz = mode_btn.size.max(mode_btn.get_combined_minimum_size())
	var stats_right: float = 210.0
	if stats_box != null:
		var ssz: Vector2 = stats_box.size.max(stats_box.get_combined_minimum_size())
		stats_right = stats_box.position.x + ssz.x
	var set_x: float = maxf(vp.x - set_sz.x - 18.0, stats_right + 12.0)
	var set_y: float = 16.0
	var mode_x: float = set_x - mode_sz.x - 12.0
	var mode_y: float = 16.0
	if mode_x < stats_right + 12.0:
		mode_x = maxf(vp.x - mode_sz.x - 18.0, 4.0)
		mode_y = set_y + set_sz.y + 10.0
	# Well-spaced non-overlapping default mobile controls layout
	_default_layout = {
		"joystick": {"pos": Vector2(36, vp.y - 236), "scale": 1.0, "opacity": 0.95},
		"fire": {"pos": Vector2(vp.x - 148, vp.y - 166), "scale": 1.0, "opacity": 0.95},
		"aim": {"pos": Vector2(vp.x - 134, vp.y - 270), "scale": 1.0, "opacity": 0.92},
		"reload": {"pos": Vector2(vp.x - 246, vp.y - 110), "scale": 1.0, "opacity": 0.92},
		"jump": {"pos": Vector2(vp.x - 246, vp.y - 210), "scale": 1.0, "opacity": 0.92},
		"crouch": {"pos": Vector2(vp.x - 336, vp.y - 108), "scale": 1.0, "opacity": 0.92},
		"grenade": {"pos": Vector2(vp.x - 336, vp.y - 208), "scale": 1.0, "opacity": 0.92},
		"switch": {"pos": Vector2(vp.x - 238, vp.y - 304), "scale": 1.0, "opacity": 0.92},
		"use": {"pos": Vector2(vp.x * 0.5 - 64, vp.y - 196), "scale": 1.0, "opacity": 0.98},
		"mode": {"pos": Vector2(mode_x, mode_y), "scale": 1.0, "opacity": 0.94},
		"set": {"pos": Vector2(set_x, set_y), "scale": 1.0, "opacity": 0.94},
	}


func _get_effective_entry(ctrl_id: String, layout: Dictionary) -> Dictionary:
	var base: Dictionary = _default_layout.get(ctrl_id, {"pos": Vector2(100, 100), "scale": 1.0, "opacity": 1.0})
	if layout.has(ctrl_id) and layout[ctrl_id] is Dictionary:
		var custom: Dictionary = layout[ctrl_id]
		var pos = custom.get("pos", base["pos"])
		if pos is Vector2:
			return {
				"pos": pos,
				"scale": clampf(float(custom.get("scale", 1.0)), 0.6, 1.6),
				"opacity": clampf(float(custom.get("opacity", 1.0)), 0.2, 1.0),
			}
	return {"pos": base["pos"], "scale": float(base["scale"]), "opacity": float(base["opacity"])}


func _apply_hud_layout(layout: Dictionary) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 100 or vp.y < 100:
		vp = Vector2(1280, 720)
	var stats_rect: Rect2 = Rect2(Vector2(18, 14), Vector2(200, 60))
	if stats_box != null:
		stats_rect = Rect2(stats_box.position, stats_box.size.max(stats_box.get_combined_minimum_size())).grow(8.0)
	for ctrl_id in _custom_controls.keys():
		var ctrl: Control = _custom_controls[ctrl_id]
		var entry: Dictionary = _get_effective_entry(ctrl_id, layout)
		var sc: float = float(entry["scale"])
		var op: float = float(entry["opacity"])
		var pos: Vector2 = entry["pos"]
		ctrl.scale = Vector2(sc, sc)
		var eff_size: Vector2 = ctrl.size.max(ctrl.get_combined_minimum_size()) * sc
		pos.x = clampf(pos.x, 4.0, maxf(vp.x - eff_size.x - 4.0, 4.0))
		pos.y = clampf(pos.y, 4.0, maxf(vp.y - eff_size.y - 4.0, 4.0))
		if not _customizer_active and ctrl_id in ["set", "mode"]:
			var ctrl_rect: Rect2 = Rect2(pos, eff_size)
			if ctrl_rect.intersects(stats_rect):
				var def_pos: Vector2 = (_default_layout.get(ctrl_id, {}) as Dictionary).get("pos", pos)
				pos.x = clampf(def_pos.x, stats_rect.end.x + 8.0, maxf(vp.x - eff_size.x - 4.0, 4.0))
				pos.y = clampf(def_pos.y, 4.0, maxf(vp.y - eff_size.y - 4.0, 4.0))
		ctrl.position = pos
		ctrl.modulate.a = op


func _input(event: InputEvent) -> void:
	if _customizer_active:
		_handle_customizer_input(event)
		return

	if settings_panel.visible or results_panel.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			settings_panel.visible = false
			results_panel.visible = false
			_set_overlay_open(false)
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			# Primary Fire button (drag-capable!)
			if _fire_finger_id == -1 and _is_inside_control(btn_fire, event.position, 14.0):
				_fire_finger_id = event.index
				_fire_btn_pressed = true
				if player != null:
					player.set_firing(true)
				btn_fire.queue_redraw()
				return

			# Grenade hold-to-aim / release-to-throw button
			if _grenade_finger_id == -1 and _is_inside_control(btn_grenade, event.position, 10.0):
				_grenade_finger_id = event.index
				_grenade_btn_pressed = true
				if player != null:
					player.begin_grenade_aim()
				return

			if joystick != null and joystick.is_tracking_finger(event.index):
				return

			for cid in ["aim", "reload", "jump", "crouch", "switch", "use", "mode", "set"]:
				if _is_inside_control(_custom_controls.get(cid), event.position, 8.0):
					return
			for wb in weapon_quick_btns.values():
				if _is_inside_control(wb, event.position, 4.0):
					return
			if _is_inside_control(frag_btn, event.position, 4.0) or _is_inside_control(smoke_btn, event.position, 4.0):
				return

			# Right side / free screen drag turns camera
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			var joy_right: float = joystick.position.x + joystick.size.x * joystick.scale.x + 12.0
			if _look_finger_id == -1 and (event.position.x > maxf(vp_size.x * 0.28, joy_right)):
				_look_finger_id = event.index
		else:
			if event.index == _fire_finger_id:
				_fire_finger_id = -1
				_fire_btn_pressed = false
				if player != null:
					player.set_firing(false)
				btn_fire.queue_redraw()
			if event.index == _grenade_finger_id:
				_grenade_finger_id = -1
				_grenade_btn_pressed = false
				if player != null:
					player.release_grenade()
			if event.index == _look_finger_id:
				_look_finger_id = -1

	elif event is InputEventScreenDrag:
		if event.index == _look_finger_id and player != null:
			player.add_look_delta(event.relative)
		elif event.index == _fire_finger_id and player != null:
			player.add_look_delta(event.relative * 0.85)
		elif event.index == _grenade_finger_id and player != null:
			player.add_look_delta(event.relative * 0.72)


func _handle_customizer_input(event: InputEvent) -> void:
	var pos: Vector2 = Vector2.ZERO
	var pressed: bool = false
	var is_press_ev: bool = false
	var is_drag_ev: bool = false

	if event is InputEventScreenTouch:
		pos = event.position
		pressed = event.pressed
		is_press_ev = true
	elif event is InputEventScreenDrag:
		pos = event.position
		is_drag_ev = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		pressed = event.pressed
		is_press_ev = true
	elif event is InputEventMouseMotion and _dragging_ctrl_id != "":
		pos = event.position
		is_drag_ev = true
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close_hud_customizer(false)
		return
	else:
		return

	# Let top customizer toolbar handle its own clicks
	var toolbar: Control = customizer_overlay.get_node_or_null("Toolbar") as Control
	if is_press_ev and pressed and toolbar != null and toolbar.get_global_rect().has_point(pos):
		return

	if is_press_ev:
		if pressed:
			# Pick topmost matching control
			var keys: Array = _custom_controls.keys()
			keys.reverse()
			for cid in keys:
				var ctrl: Control = _custom_controls[cid]
				if ctrl.get_global_rect().grow(8.0).has_point(pos):
					_select_customizer_control(cid)
					_dragging_ctrl_id = cid
					_drag_offset = pos - ctrl.position
					customizer_overlay.queue_redraw()
					get_viewport().set_input_as_handled()
					return
		else:
			_dragging_ctrl_id = ""
	elif is_drag_ev and _dragging_ctrl_id != "":
		var ctrl: Control = _custom_controls[_dragging_ctrl_id]
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var entry: Dictionary = _get_effective_entry(_dragging_ctrl_id, _editing_layout)
		var sc: float = float(entry["scale"])
		var eff_size: Vector2 = ctrl.size * sc
		var new_pos: Vector2 = pos - _drag_offset
		new_pos.x = clampf(new_pos.x, 4.0, maxf(vp.x - eff_size.x - 4.0, 4.0))
		new_pos.y = clampf(new_pos.y, 4.0, maxf(vp.y - eff_size.y - 4.0, 4.0))
		entry["pos"] = new_pos
		_editing_layout[_dragging_ctrl_id] = entry
		ctrl.position = new_pos
		customizer_overlay.queue_redraw()
		get_viewport().set_input_as_handled()


func _is_inside_control(ctrl: Control, pos: Vector2, pad: float = 0.0) -> bool:
	if ctrl == null or not ctrl.is_visible_in_tree():
		return false
	return ctrl.get_global_rect().grow(pad).has_point(pos)


func _build_ui() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- SNIPER SCOPE OVERLAY (behind crosshair/HUD) ---
	scope_overlay = Control.new()
	scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope_overlay.visible = false
	scope_overlay.draw.connect(_draw_sniper_scope)
	root.add_child(scope_overlay)

	# --- TOP LEFT STATS CARD ---
	stats_box = PanelContainer.new()
	stats_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	stats_box.position = Vector2(18, 14)
	var sb: StyleBoxFlat = _make_style(Color(0.06, 0.09, 0.13, 0.68), Color(0.96, 0.76, 0.24, 0.72), 0, 8)
	sb.border_width_left = 4
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	stats_box.add_theme_stylebox_override("panel", sb)
	stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats_box)

	var svb: VBoxContainer = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 1)
	stats_box.add_child(svb)

	score_label = Label.new()
	score_label.text = "SCORE: 0"
	score_label.add_theme_font_size_override("font_size", 21)
	score_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	svb.add_child(score_label)

	stats_label = Label.new()
	stats_label.text = "ACC: 0%  |  STREAK: 0"
	stats_label.add_theme_font_size_override("font_size", 13)
	stats_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	svb.add_child(stats_label)

	# --- TOP CENTER TIMER ---
	timer_label = Label.new()
	timer_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_label.offset_left = -90
	timer_label.offset_right = 90
	timer_label.offset_top = 14
	timer_label.offset_bottom = 54
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 30)
	timer_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	timer_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	timer_label.add_theme_constant_override("shadow_offset_y", 2)
	timer_label.visible = false
	root.add_child(timer_label)

	# --- TOP RIGHT CUSTOMIZABLE BUTTONS (MODE & SET) ---
	mode_btn = Button.new()
	mode_btn.custom_minimum_size = Vector2(154, 46)
	mode_btn.size = Vector2(154, 46)
	mode_btn.position = Vector2(1024, 16)
	mode_btn.add_theme_font_size_override("font_size", 14)
	_style_tactical_btn(mode_btn, Color(0.09, 0.13, 0.18, 0.78), Color(0.95, 0.75, 0.25, 0.72), 10)
	mode_btn.pressed.connect(_on_mode_btn_pressed)
	root.add_child(mode_btn)
	_custom_controls["mode"] = mode_btn

	btn_settings = Button.new()
	btn_settings.text = "SET"
	btn_settings.custom_minimum_size = Vector2(72, 46)
	btn_settings.size = Vector2(72, 46)
	btn_settings.position = Vector2(1190, 16)
	btn_settings.add_theme_font_size_override("font_size", 15)
	_style_tactical_btn(btn_settings, Color(0.09, 0.13, 0.18, 0.78), Color(0.75, 0.84, 0.94, 0.65), 10)
	btn_settings.pressed.connect(func():
		SoundFX.play_beep()
		_open_settings()
	)
	root.add_child(btn_settings)
	_custom_controls["set"] = btn_settings

	# --- CENTER CROSSHAIR, RELOAD BAR, POPUP, TOAST ---
	crosshair = Crosshair.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -52
	crosshair.offset_top = -52
	crosshair.offset_right = 52
	crosshair.offset_bottom = 52
	root.add_child(crosshair)

	reload_bar = ProgressBar.new()
	reload_bar.set_anchors_preset(Control.PRESET_CENTER)
	reload_bar.offset_left = -56
	reload_bar.offset_right = 56
	reload_bar.offset_top = 36
	reload_bar.offset_bottom = 46
	reload_bar.max_value = 1.0
	reload_bar.show_percentage = false
	reload_bar.visible = false
	reload_bar.add_theme_stylebox_override("background", _make_style(Color(0, 0, 0, 0.60), Color(1, 1, 1, 0.2), 1, 4))
	reload_bar.add_theme_stylebox_override("fill", _make_style(Color(0.98, 0.78, 0.22), Color(1, 0.9, 0.4), 0, 4))
	root.add_child(reload_bar)

	popup_label = Label.new()
	popup_label.set_anchors_preset(Control.PRESET_CENTER)
	popup_label.offset_left = -180
	popup_label.offset_right = 180
	popup_label.offset_top = -95
	popup_label.offset_bottom = -55
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_label.add_theme_font_size_override("font_size", 22)
	popup_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	popup_label.add_theme_constant_override("shadow_offset_y", 2)
	popup_label.visible = false
	root.add_child(popup_label)

	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_left = -220
	toast_label.offset_right = 220
	toast_label.offset_top = 64
	toast_label.offset_bottom = 96
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 17)
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	toast_label.add_theme_constant_override("shadow_offset_y", 2)
	toast_label.visible = false
	root.add_child(toast_label)

	# --- INTERACTION PROMPT BANNER (shown near Armory Table) ---
	interact_banner = PanelContainer.new()
	interact_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_banner.offset_left = -170
	interact_banner.offset_right = 170
	interact_banner.offset_top = -246
	interact_banner.offset_bottom = -208
	var ib_sb: StyleBoxFlat = _make_style(Color(0.06, 0.09, 0.14, 0.84), Color(1.0, 0.82, 0.24, 0.90), 2, 10)
	ib_sb.content_margin_left = 14
	ib_sb.content_margin_right = 14
	interact_banner.add_theme_stylebox_override("panel", ib_sb)
	interact_banner.visible = false
	interact_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(interact_banner)

	interact_label = Label.new()
	interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interact_label.add_theme_font_size_override("font_size", 15)
	interact_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	interact_banner.add_child(interact_label)

	# --- BOTTOM CENTER WEAPON / AMMO / GRENADE STRIP ---
	var bottom_bar: PanelContainer = PanelContainer.new()
	bottom_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_bar.offset_left = -196
	bottom_bar.offset_right = 196
	bottom_bar.offset_top = -84
	bottom_bar.offset_bottom = -12
	var bb_sb: StyleBoxFlat = _make_style(Color(0.06, 0.09, 0.13, 0.76), Color(0.84, 0.88, 0.94, 0.34), 1, 12)
	bb_sb.content_margin_left = 12
	bb_sb.content_margin_right = 12
	bb_sb.content_margin_top = 6
	bb_sb.content_margin_bottom = 6
	bottom_bar.add_theme_stylebox_override("panel", bb_sb)
	root.add_child(bottom_bar)

	var bvb: VBoxContainer = VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	bottom_bar.add_child(bvb)

	var info_row: HBoxContainer = HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 10)
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_child(info_row)

	weapon_name_label = Label.new()
	weapon_name_label.text = "M4A1 CARBINE"
	weapon_name_label.add_theme_font_size_override("font_size", 13)
	weapon_name_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.32))
	info_row.add_child(weapon_name_label)

	ammo_label = Label.new()
	ammo_label.text = "30 / 180"
	ammo_label.add_theme_font_size_override("font_size", 18)
	ammo_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	info_row.add_child(ammo_label)

	var quick_row: HBoxContainer = HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 6)
	quick_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_child(quick_row)

	for wid in WeaponData.ORDER:
		var wd: Dictionary = WeaponData.get_weapon(wid)
		var qb: Button = Button.new()
		qb.text = wd["short"]
		qb.custom_minimum_size = Vector2(46, 26)
		qb.add_theme_font_size_override("font_size", 12)
		_style_tactical_btn(qb, Color(0.11, 0.15, 0.21, 0.82), Color(0.65, 0.74, 0.86, 0.45), 6)
		qb.pressed.connect(func():
			if player != null:
				player.equip_weapon(wid)
		)
		quick_row.add_child(qb)
		weapon_quick_btns[wid] = qb

	frag_btn = Button.new()
	frag_btn.text = "F:3"
	frag_btn.custom_minimum_size = Vector2(52, 26)
	frag_btn.add_theme_font_size_override("font_size", 12)
	_style_tactical_btn(frag_btn, Color(0.32, 0.16, 0.12, 0.88), Color(0.96, 0.48, 0.24, 0.85), 6)
	frag_btn.pressed.connect(func():
		if player != null and player.active_grenade_type != WeaponData.GrenadeType.FRAG:
			player.toggle_grenade_type()
	)
	quick_row.add_child(frag_btn)

	smoke_btn = Button.new()
	smoke_btn.text = "S:3"
	smoke_btn.custom_minimum_size = Vector2(52, 26)
	smoke_btn.add_theme_font_size_override("font_size", 12)
	_style_tactical_btn(smoke_btn, Color(0.14, 0.22, 0.28, 0.85), Color(0.65, 0.84, 0.96, 0.65), 6)
	smoke_btn.pressed.connect(func():
		if player != null and player.active_grenade_type != WeaponData.GrenadeType.SMOKE:
			player.toggle_grenade_type()
	)
	quick_row.add_child(smoke_btn)

	# --- CUSTOMIZABLE TOUCH CONTROLS ---
	joystick = AnalogJoystick.new()
	joystick.size = Vector2(200, 200)
	joystick.value_changed.connect(func(vec: Vector2) -> void:
		if player != null:
			player.set_move_input(vec, joystick.get_magnitude())
	)
	root.add_child(joystick)
	_custom_controls["joystick"] = joystick

	btn_fire = Control.new()
	btn_fire.size = Vector2(114, 114)
	btn_fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_fire.draw.connect(_draw_fire_button)
	root.add_child(btn_fire)
	_custom_controls["fire"] = btn_fire

	btn_aim = Button.new()
	btn_aim.text = "AIM"
	btn_aim.size = Vector2(78, 72)
	btn_aim.add_theme_font_size_override("font_size", 17)
	_style_tactical_btn(btn_aim, Color(0.10, 0.14, 0.19, 0.68), Color(0.88, 0.92, 0.96, 0.56), 36)
	btn_aim.pressed.connect(func():
		if not _customizer_active and player != null:
			player.toggle_ads()
	)
	root.add_child(btn_aim)
	_custom_controls["aim"] = btn_aim

	btn_reload = Button.new()
	btn_reload.text = "RLD"
	btn_reload.size = Vector2(72, 68)
	btn_reload.add_theme_font_size_override("font_size", 15)
	_style_tactical_btn(btn_reload, Color(0.10, 0.14, 0.19, 0.68), Color(0.88, 0.92, 0.96, 0.52), 34)
	btn_reload.pressed.connect(func():
		if not _customizer_active and player != null:
			player.trigger_reload()
	)
	root.add_child(btn_reload)
	_custom_controls["reload"] = btn_reload

	btn_jump = Button.new()
	btn_jump.text = "JMP"
	btn_jump.size = Vector2(72, 68)
	btn_jump.add_theme_font_size_override("font_size", 15)
	_style_tactical_btn(btn_jump, Color(0.10, 0.14, 0.19, 0.68), Color(0.88, 0.92, 0.96, 0.52), 34)
	btn_jump.pressed.connect(func():
		if not _customizer_active and player != null:
			player.trigger_jump()
	)
	root.add_child(btn_jump)
	_custom_controls["jump"] = btn_jump

	btn_crouch = Button.new()
	btn_crouch.text = "CRH"
	btn_crouch.size = Vector2(68, 64)
	btn_crouch.add_theme_font_size_override("font_size", 14)
	_style_tactical_btn(btn_crouch, Color(0.10, 0.14, 0.19, 0.66), Color(0.88, 0.92, 0.96, 0.50), 32)
	btn_crouch.pressed.connect(func():
		if not _customizer_active and player != null:
			player.toggle_crouch()
	)
	root.add_child(btn_crouch)
	_custom_controls["crouch"] = btn_crouch

	btn_grenade = Button.new()
	btn_grenade.text = "GRN"
	btn_grenade.size = Vector2(68, 64)
	btn_grenade.add_theme_font_size_override("font_size", 14)
	_style_tactical_btn(btn_grenade, Color(0.38, 0.18, 0.12, 0.78), Color(1.0, 0.56, 0.24, 0.85), 32)
	btn_grenade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(btn_grenade)
	_custom_controls["grenade"] = btn_grenade

	btn_switch = Button.new()
	btn_switch.text = "SWP"
	btn_switch.size = Vector2(68, 56)
	btn_switch.add_theme_font_size_override("font_size", 14)
	_style_tactical_btn(btn_switch, Color(0.12, 0.18, 0.26, 0.74), Color(0.60, 0.82, 1.0, 0.68), 16)
	btn_switch.pressed.connect(func():
		if not _customizer_active and player != null:
			player.cycle_weapon()
	)
	root.add_child(btn_switch)
	_custom_controls["switch"] = btn_switch

	btn_use = Button.new()
	btn_use.text = "EQUIP"
	btn_use.size = Vector2(128, 48)
	btn_use.add_theme_font_size_override("font_size", 16)
	_style_tactical_btn(btn_use, Color(0.76, 0.54, 0.12, 0.92), Color(1.0, 0.90, 0.42, 0.98), 14)
	btn_use.visible = false
	btn_use.pressed.connect(func():
		if not _customizer_active and player != null:
			player.interact_with_table()
	)
	root.add_child(btn_use)
	_custom_controls["use"] = btn_use

	# --- OVERLAYS ---
	settings_panel = _build_settings_panel()
	settings_panel.visible = false
	root.add_child(settings_panel)

	results_panel = _build_results_panel()
	results_panel.visible = false
	root.add_child(results_panel)

	customizer_overlay = _build_hud_customizer_overlay()
	customizer_overlay.visible = false
	root.add_child(customizer_overlay)


func _draw_fire_button() -> void:
	var c: Vector2 = btn_fire.size * 0.5
	var r: float = 52.0
	var bg: Color = Color(0.92, 0.34, 0.18, 0.90) if _fire_btn_pressed else Color(0.84, 0.24, 0.16, 0.66)
	var border: Color = Color(1.0, 0.88, 0.38, 0.98) if _fire_btn_pressed else Color(1.0, 0.82, 0.62, 0.85)
	btn_fire.draw_circle(c, r + 4.0, Color(0, 0, 0, 0.36))
	btn_fire.draw_circle(c, r, bg)
	btn_fire.draw_arc(c, r, 0.0, TAU, 40, border, 3.5, true)
	var ic: Color = Color(1, 1, 1, 0.96)
	btn_fire.draw_arc(c, 22.0, 0.0, TAU, 24, ic, 2.5, true)
	btn_fire.draw_circle(c, 5.5, ic)
	btn_fire.draw_line(c + Vector2(-28, 0), c + Vector2(-12, 0), ic, 2.8)
	btn_fire.draw_line(c + Vector2(12, 0), c + Vector2(28, 0), ic, 2.8)
	btn_fire.draw_line(c + Vector2(0, -28), c + Vector2(0, -12), ic, 2.8)
	btn_fire.draw_line(c + Vector2(0, 12), c + Vector2(0, 28), ic, 2.8)


func _draw_sniper_scope() -> void:
	var sz: Vector2 = scope_overlay.size
	var c: Vector2 = sz * 0.5
	var r: float = minf(sz.x, sz.y) * 0.42
	var black: Color = Color(0.02, 0.03, 0.04, 0.96)

	# Dark outer mask around circular lens using 4 thick rectangles + thick ring
	scope_overlay.draw_rect(Rect2(0, 0, sz.x, c.y - r), black)
	scope_overlay.draw_rect(Rect2(0, c.y + r, sz.x, sz.y - (c.y + r)), black)
	scope_overlay.draw_rect(Rect2(0, c.y - r, c.x - r, r * 2.0), black)
	scope_overlay.draw_rect(Rect2(c.x + r, c.y - r, sz.x - (c.x + r), r * 2.0), black)
	scope_overlay.draw_arc(c, r + 42.0, 0.0, TAU, 64, black, 90.0, true)
	scope_overlay.draw_arc(c, r, 0.0, TAU, 64, Color(0.08, 0.10, 0.12, 1.0), 6.0, true)

	# MIL-dot crosshair inside lens
	var line_col: Color = Color(0.08, 0.10, 0.12, 0.92)
	scope_overlay.draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), line_col, 1.6)
	scope_overlay.draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), line_col, 1.6)
	for i in range(-4, 5):
		if i == 0:
			continue
		var off: float = float(i) * (r * 0.16)
		scope_overlay.draw_line(Vector2(c.x + off, c.y - 6), Vector2(c.x + off, c.y + 6), line_col, 2.0)
		scope_overlay.draw_line(Vector2(c.x - 6, c.y + off), Vector2(c.x + 6, c.y + off), line_col, 2.0)
	scope_overlay.draw_circle(c, 3.2, Color(1.0, 0.22, 0.18, 0.95))


func _draw_customizer_overlay() -> void:
	var sz: Vector2 = customizer_overlay.size
	customizer_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.04, 0.08, 0.42))
	# Subtle placement grid
	var step: float = 64.0
	var gcol: Color = Color(1.0, 1.0, 1.0, 0.07)
	var x: float = step
	while x < sz.x:
		customizer_overlay.draw_line(Vector2(x, 0), Vector2(x, sz.y), gcol, 1.0)
		x += step
	var y: float = step
	while y < sz.y:
		customizer_overlay.draw_line(Vector2(0, y), Vector2(sz.x, y), gcol, 1.0)
		y += step

	# Draw bounding boxes around every customizable HUD element
	for cid in _custom_controls.keys():
		var ctrl: Control = _custom_controls[cid]
		var r: Rect2 = ctrl.get_global_rect().grow(4.0)
		var is_sel: bool = (String(cid) == _selected_ctrl_id)
		var col: Color = Color(1.0, 0.84, 0.24, 0.98) if is_sel else Color(0.45, 0.82, 1.0, 0.65)
		customizer_overlay.draw_rect(r, col, false, 3.0 if is_sel else 1.5)


func _build_settings_panel() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -280
	p.offset_right = 280
	p.offset_top = -225
	p.offset_bottom = 225
	var sb: StyleBoxFlat = _make_style(Color(0.07, 0.10, 0.15, 0.96), Color(0.95, 0.76, 0.25, 0.88), 2, 14)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	p.add_theme_stylebox_override("panel", sb)

	var main_vb: VBoxContainer = VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 12)
	p.add_child(main_vb)

	var title: Label = Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	main_vb.add_child(title)

	# Tabs row
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	main_vb.add_child(tab_row)
	for tid in ["GRAPHICS", "CONTROLS", "HUD", "GAME"]:
		var tb: Button = Button.new()
		tb.text = tid
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 38)
		tb.focus_mode = Control.FOCUS_NONE
		tb.pressed.connect(func(): _switch_settings_tab(tid))
		tab_row.add_child(tb)
		_settings_tab_btns[tid] = tb

	# Content area
	var tab_container: Control = Control.new()
	tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.custom_minimum_size = Vector2(0, 265)
	main_vb.add_child(tab_container)

	# --- GRAPHICS TAB ---
	var gvb: VBoxContainer = VBoxContainer.new()
	gvb.set_anchors_preset(Control.PRESET_FULL_RECT)
	gvb.add_theme_constant_override("separation", 12)
	tab_container.add_child(gvb)
	_settings_tabs["GRAPHICS"] = gvb

	var plbl: Label = Label.new()
	plbl.text = "Graphics Preset"
	gvb.add_child(plbl)
	var prow: HBoxContainer = HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	gvb.add_child(prow)
	var pnames: Array[String] = ["LOW", "MEDIUM", "HIGH", "ULTRA"]
	for i in range(4):
		var b: Button = Button.new()
		b.text = pnames[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			SoundFX.play_beep()
			GameManager.set_graphics_preset(i)
		)
		prow.add_child(b)
		_preset_btns[i] = b

	chk_shadows = CheckButton.new()
	chk_shadows.text = "Enable Real-Time Shadows"
	chk_shadows.toggled.connect(func(v: bool): GameManager.set_shadows_enabled(v))
	gvb.add_child(chk_shadows)

	var tlbl: Label = Label.new()
	tlbl.text = "Texture Resolution"
	gvb.add_child(tlbl)
	var trow: HBoxContainer = HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	gvb.add_child(trow)
	var tnames: Array[String] = ["LOW", "MED", "HIGH", "NATIVE"]
	for i in range(4):
		var b: Button = Button.new()
		b.text = tnames[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			SoundFX.play_beep()
			GameManager.set_texture_quality(i)
		)
		trow.add_child(b)
		_tex_btns[i] = b

	var flbl: Label = Label.new()
	flbl.text = "FPS Cap"
	gvb.add_child(flbl)
	var frow: HBoxContainer = HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	gvb.add_child(frow)
	for cap in [30, 45, 60, 90, 120, 0]:
		var b: Button = Button.new()
		b.text = "MAX" if cap == 0 else str(cap)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			SoundFX.play_beep()
			GameManager.set_fps_cap(cap)
		)
		frow.add_child(b)
		_fps_btns[cap] = b

	# --- CONTROLS TAB ---
	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.set_anchors_preset(Control.PRESET_FULL_RECT)
	cvb.add_theme_constant_override("separation", 8)
	tab_container.add_child(cvb)
	_settings_tabs["CONTROLS"] = cvb

	var srow: Dictionary = _make_slider_row("Look Sensitivity", 0.06, 0.65, 0.02, func(v: float): GameManager.set_sensitivity(v))
	cvb.add_child(srow["row"])
	sens_slider = srow["slider"]
	sens_val_label = srow["label"]
	cvb.add_child(sens_slider)

	var arow: Dictionary = _make_slider_row("ADS Sensitivity Mult", 0.20, 1.0, 0.05, func(v: float): GameManager.set_ads_sensitivity_mult(v))
	cvb.add_child(arow["row"])
	ads_sens_slider = arow["slider"]
	ads_sens_val_label = arow["label"]
	cvb.add_child(ads_sens_slider)

	var smrow: Dictionary = _make_slider_row("Camera / ADS Smoothing", 0.0, 0.90, 0.05, func(v: float): GameManager.set_camera_smoothing(v))
	cvb.add_child(smrow["row"])
	smooth_slider = smrow["slider"]
	smooth_val_label = smrow["label"]
	cvb.add_child(smooth_slider)

	chk_invert_y = CheckButton.new()
	chk_invert_y.text = "Invert Y-Axis"
	chk_invert_y.toggled.connect(func(v: bool): GameManager.set_invert_y(v))
	cvb.add_child(chk_invert_y)

	chk_aim_assist = CheckButton.new()
	chk_aim_assist.text = "Aim Assist Slowdown"
	chk_aim_assist.toggled.connect(func(v: bool): GameManager.set_aim_assist(v))
	cvb.add_child(chk_aim_assist)

	chk_auto_fire = CheckButton.new()
	chk_auto_fire.text = "Auto-Fire on Target"
	chk_auto_fire.toggled.connect(func(v: bool): GameManager.set_auto_fire(v))
	cvb.add_child(chk_auto_fire)

	# --- HUD TAB ---
	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hvb.add_theme_constant_override("separation", 14)
	tab_container.add_child(hvb)
	_settings_tabs["HUD"] = hvb

	var hdesc: Label = Label.new()
	hdesc.text = "Customize your mobile touch controls:\nDrag any button or joystick to move it, resize it,\nand adjust transparency. Changes save automatically."
	hdesc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdesc.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	hvb.add_child(hdesc)

	var open_cust: Button = Button.new()
	open_cust.text = "OPEN HUD CUSTOMIZER"
	open_cust.custom_minimum_size = Vector2(0, 56)
	open_cust.add_theme_font_size_override("font_size", 17)
	_style_tactical_btn(open_cust, Color(0.82, 0.60, 0.14, 0.95), Color(1.0, 0.90, 0.42, 0.98), 10)
	open_cust.pressed.connect(func():
		SoundFX.play_beep()
		_open_hud_customizer()
	)
	hvb.add_child(open_cust)

	var reset_hud: Button = Button.new()
	reset_hud.text = "RESET HUD TO DEFAULT"
	reset_hud.custom_minimum_size = Vector2(0, 44)
	_style_tactical_btn(reset_hud, Color(0.28, 0.16, 0.14, 0.92), Color(0.92, 0.48, 0.36, 0.85), 10)
	reset_hud.pressed.connect(func():
		SoundFX.play_beep()
		GameManager.reset_hud_layout()
		_show_toast("HUD layout reset to default", Color(0.96, 0.84, 0.32))
	)
	hvb.add_child(reset_hud)

	# --- GAME / AUDIO TAB ---
	var mvb: VBoxContainer = VBoxContainer.new()
	mvb.set_anchors_preset(Control.PRESET_FULL_RECT)
	mvb.add_theme_constant_override("separation", 14)
	tab_container.add_child(mvb)
	_settings_tabs["GAME"] = mvb

	chk_mute = CheckButton.new()
	chk_mute.text = "Mute All Audio"
	chk_mute.toggled.connect(func(v: bool): GameManager.set_muted(v))
	mvb.add_child(chk_mute)

	var mlbl: Label = Label.new()
	mlbl.text = "Training Mode"
	mvb.add_child(mlbl)
	var mrow: HBoxContainer = HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 10)
	mvb.add_child(mrow)
	for pair in [["FREE", GameManager.GameMode.FREE_PRACTICE], ["60s DRILL", GameManager.GameMode.DRILL_60], ["MOVING", GameManager.GameMode.MOVING_ONLY]]:
		var mb: Button = Button.new()
		mb.text = pair[0]
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 42)
		_style_tactical_btn(mb, Color(0.14, 0.22, 0.32, 0.92), Color(0.62, 0.82, 1.0, 0.75), 8)
		var mval: int = pair[1]
		mb.pressed.connect(func():
			GameManager.set_mode(mval)
			_close_settings()
		)
		mrow.add_child(mb)

	var reset_score: Button = Button.new()
	reset_score.text = "RESET CURRENT ROUND"
	reset_score.custom_minimum_size = Vector2(0, 44)
	_style_tactical_btn(reset_score, Color(0.28, 0.16, 0.14, 0.92), Color(0.92, 0.48, 0.36, 0.85), 10)
	reset_score.pressed.connect(func():
		GameManager.reset_round()
		_close_settings()
	)
	mvb.add_child(reset_score)

	# Bottom close button
	var close_btn: Button = Button.new()
	close_btn.text = "RESUME"
	close_btn.custom_minimum_size = Vector2(0, 44)
	_style_tactical_btn(close_btn, Color(0.18, 0.46, 0.26, 0.95), Color(0.45, 0.95, 0.56, 0.88), 10)
	close_btn.pressed.connect(func():
		SoundFX.play_beep()
		_close_settings()
	)
	main_vb.add_child(close_btn)

	_switch_settings_tab("GRAPHICS")
	return p


func _make_slider_row(label_text: String, min_v: float, max_v: float, step_v: float, on_change: Callable) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var vlbl: Label = Label.new()
	vlbl.text = "0.00"
	row.add_child(vlbl)

	var sl: HSlider = HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value_changed.connect(on_change)
	return {"row": row, "label": vlbl, "slider": sl}


func _switch_settings_tab(tab_id: String) -> void:
	for tid in _settings_tabs.keys():
		_settings_tabs[tid].visible = (tid == tab_id)
		_apply_btn_style(_settings_tab_btns[tid], _sb_tab_on if tid == tab_id else _sb_tab_off)


func _open_settings() -> void:
	_refresh_settings_ui()
	settings_panel.visible = true
	results_panel.visible = false
	_set_overlay_open(true)


func _close_settings() -> void:
	settings_panel.visible = false
	_set_overlay_open(false)


func _build_hud_customizer_overlay() -> Control:
	var ov: Control = Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.draw.connect(_draw_customizer_overlay)

	var bar: PanelContainer = PanelContainer.new()
	bar.name = "Toolbar"
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -380
	bar.offset_right = 380
	bar.offset_top = 12
	bar.offset_bottom = 112
	var sb: StyleBoxFlat = _make_style(Color(0.06, 0.09, 0.14, 0.94), Color(1.0, 0.82, 0.25, 0.95), 2, 12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", sb)
	ov.add_child(bar)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	bar.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)

	cust_selected_label = Label.new()
	cust_selected_label.text = "DRAG ANY CONTROL  •  SELECTED: FIRE"
	cust_selected_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cust_selected_label.add_theme_font_size_override("font_size", 15)
	cust_selected_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	top.add_child(cust_selected_label)

	var reset_btn: Button = Button.new()
	reset_btn.text = "RESET"
	reset_btn.custom_minimum_size = Vector2(82, 34)
	_style_tactical_btn(reset_btn, Color(0.28, 0.16, 0.14, 0.95), Color(0.92, 0.46, 0.36, 0.9), 8)
	reset_btn.pressed.connect(func():
		_editing_layout.clear()
		_apply_hud_layout(_editing_layout)
		_select_customizer_control(_selected_ctrl_id)
		ov.queue_redraw()
	)
	top.add_child(reset_btn)

	var cancel_btn: Button = Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.custom_minimum_size = Vector2(86, 34)
	_style_tactical_btn(cancel_btn, Color(0.16, 0.20, 0.26, 0.95), Color(0.75, 0.82, 0.92, 0.8), 8)
	cancel_btn.pressed.connect(func(): _close_hud_customizer(false))
	top.add_child(cancel_btn)

	var save_btn: Button = Button.new()
	save_btn.text = "SAVE"
	save_btn.custom_minimum_size = Vector2(86, 34)
	_style_tactical_btn(save_btn, Color(0.18, 0.52, 0.28, 0.98), Color(0.45, 0.96, 0.58, 0.95), 8)
	save_btn.pressed.connect(func(): _close_hud_customizer(true))
	top.add_child(save_btn)

	var sl_row: HBoxContainer = HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 14)
	vb.add_child(sl_row)

	var sc_lbl: Label = Label.new()
	sc_lbl.text = "Scale"
	sl_row.add_child(sc_lbl)
	cust_scale_slider = HSlider.new()
	cust_scale_slider.min_value = 0.60
	cust_scale_slider.max_value = 1.60
	cust_scale_slider.step = 0.05
	cust_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cust_scale_slider.value_changed.connect(_on_cust_scale_changed)
	sl_row.add_child(cust_scale_slider)
	cust_scale_val = Label.new()
	cust_scale_val.text = "1.00x"
	cust_scale_val.custom_minimum_size = Vector2(48, 0)
	sl_row.add_child(cust_scale_val)

	var op_lbl: Label = Label.new()
	op_lbl.text = "Opacity"
	sl_row.add_child(op_lbl)
	cust_opacity_slider = HSlider.new()
	cust_opacity_slider.min_value = 0.20
	cust_opacity_slider.max_value = 1.00
	cust_opacity_slider.step = 0.05
	cust_opacity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cust_opacity_slider.value_changed.connect(_on_cust_opacity_changed)
	sl_row.add_child(cust_opacity_slider)
	cust_opacity_val = Label.new()
	cust_opacity_val.text = "95%"
	cust_opacity_val.custom_minimum_size = Vector2(48, 0)
	sl_row.add_child(cust_opacity_val)

	return ov


func _open_hud_customizer() -> void:
	settings_panel.visible = false
	_customizer_active = true
	_editing_layout = GameManager.hud_layout.duplicate(true)
	btn_use.visible = true # Show contextual button while customizing so user can place it!
	customizer_overlay.visible = true
	root.move_child(customizer_overlay, root.get_child_count() - 1)
	_select_customizer_control("fire")
	customizer_overlay.queue_redraw()
	_set_overlay_open(true)


func _close_hud_customizer(save: bool) -> void:
	_customizer_active = false
	_dragging_ctrl_id = ""
	customizer_overlay.visible = false
	btn_use.visible = false
	if save:
		GameManager.set_hud_layout(_editing_layout)
		_show_toast("Custom HUD layout saved!", Color(0.45, 0.96, 0.56))
	else:
		_apply_hud_layout(GameManager.hud_layout)
	_set_overlay_open(false)


func _select_customizer_control(cid: String) -> void:
	_selected_ctrl_id = cid
	var entry: Dictionary = _get_effective_entry(cid, _editing_layout)
	cust_selected_label.text = "DRAG ANY CONTROL  •  SELECTED: %s" % CONTROL_LABELS.get(cid, cid.to_upper())
	cust_scale_slider.set_value_no_signal(float(entry["scale"]))
	cust_scale_val.text = "%.2fx" % float(entry["scale"])
	cust_opacity_slider.set_value_no_signal(float(entry["opacity"]))
	cust_opacity_val.text = "%d%%" % int(round(float(entry["opacity"]) * 100.0))


func _on_cust_scale_changed(v: float) -> void:
	var entry: Dictionary = _get_effective_entry(_selected_ctrl_id, _editing_layout)
	entry["scale"] = v
	_editing_layout[_selected_ctrl_id] = entry
	cust_scale_val.text = "%.2fx" % v
	_apply_hud_layout(_editing_layout)
	customizer_overlay.queue_redraw()


func _on_cust_opacity_changed(v: float) -> void:
	var entry: Dictionary = _get_effective_entry(_selected_ctrl_id, _editing_layout)
	entry["opacity"] = v
	_editing_layout[_selected_ctrl_id] = entry
	cust_opacity_val.text = "%d%%" % int(round(v * 100.0))
	_apply_hud_layout(_editing_layout)
	customizer_overlay.queue_redraw()


func _build_results_panel() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -195
	p.offset_right = 195
	p.offset_top = -145
	p.offset_bottom = 145
	var sb: StyleBoxFlat = _make_style(Color(0.07, 0.10, 0.15, 0.96), Color(1.0, 0.80, 0.25, 0.92), 3, 14)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	p.add_theme_stylebox_override("panel", sb)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)

	var title: Label = Label.new()
	title.text = "60s DRILL COMPLETE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
	vb.add_child(title)

	results_summary = Label.new()
	results_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	results_summary.add_theme_font_size_override("font_size", 18)
	vb.add_child(results_summary)

	var brow: HBoxContainer = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	vb.add_child(brow)

	var retry: Button = Button.new()
	retry.text = "RETRY"
	retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry.custom_minimum_size = Vector2(0, 46)
	_style_tactical_btn(retry, Color(0.18, 0.48, 0.26, 0.95), Color(0.45, 0.95, 0.56, 0.92), 10)
	retry.pressed.connect(func():
		results_panel.visible = false
		_set_overlay_open(false)
		GameManager.set_mode(GameManager.GameMode.DRILL_60)
	)
	brow.add_child(retry)

	var free_btn: Button = Button.new()
	free_btn.text = "FREE MODE"
	free_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	free_btn.custom_minimum_size = Vector2(0, 46)
	_style_tactical_btn(free_btn, Color(0.16, 0.24, 0.34, 0.95), Color(0.55, 0.78, 1.0, 0.85), 10)
	free_btn.pressed.connect(func():
		results_panel.visible = false
		_set_overlay_open(false)
		GameManager.set_mode(GameManager.GameMode.FREE_PRACTICE)
	)
	brow.add_child(free_btn)

	return p


func _apply_graphics_settings() -> void:
	var scene_root: Node = get_parent()
	if scene_root == null:
		return
	var vp: Viewport = get_viewport()

	# Scale 3D resolution & mipmap bias based on graphics preset & texture resolution
	match GameManager.graphics_preset:
		GameManager.GraphicsPreset.LOW:
			vp.scaling_3d_scale = 0.72
		GameManager.GraphicsPreset.MEDIUM:
			vp.scaling_3d_scale = 0.85
		GameManager.GraphicsPreset.HIGH:
			vp.scaling_3d_scale = 1.0
		GameManager.GraphicsPreset.ULTRA:
			vp.scaling_3d_scale = 1.0

	match GameManager.texture_quality:
		0:
			vp.texture_mipmap_bias = 1.8
		1:
			vp.texture_mipmap_bias = 0.8
		2:
			vp.texture_mipmap_bias = 0.0
		_:
			vp.texture_mipmap_bias = -0.35

	var sun: DirectionalLight3D = scene_root.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = GameManager.shadows_enabled
		match GameManager.graphics_preset:
			GameManager.GraphicsPreset.LOW:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				sun.directional_shadow_max_distance = 45.0
				sun.shadow_blur = 0.8
			GameManager.GraphicsPreset.MEDIUM:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				sun.directional_shadow_max_distance = 62.0
				sun.shadow_blur = 1.2
			GameManager.GraphicsPreset.HIGH:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				sun.directional_shadow_max_distance = 82.0
				sun.shadow_blur = 1.6
			GameManager.GraphicsPreset.ULTRA:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				sun.directional_shadow_max_distance = 98.0
				sun.shadow_blur = 2.0

	var world_env: WorldEnvironment = scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.fog_enabled = (GameManager.graphics_preset >= GameManager.GraphicsPreset.MEDIUM)
		env.tonemap_exposure = 0.90


func _on_mode_btn_pressed() -> void:
	if _customizer_active:
		return
	results_panel.visible = false
	_set_overlay_open(false)
	var next_mode: int = (GameManager.mode + 1) % 3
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
	call_deferred("_on_viewport_resized")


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
	ads_sens_slider.set_value_no_signal(GameManager.ads_sensitivity_mult)
	ads_sens_val_label.text = "%.2fx" % GameManager.ads_sensitivity_mult
	smooth_slider.set_value_no_signal(GameManager.camera_smoothing)
	smooth_val_label.text = "%d%%" % int(round(GameManager.camera_smoothing * 100.0))
	chk_invert_y.set_pressed_no_signal(GameManager.invert_y)
	chk_aim_assist.set_pressed_no_signal(GameManager.aim_assist)
	chk_auto_fire.set_pressed_no_signal(GameManager.auto_fire)
	chk_mute.set_pressed_no_signal(SoundFX.muted)
	chk_shadows.set_pressed_no_signal(GameManager.shadows_enabled)

	for i in _preset_btns.keys():
		_apply_btn_style(_preset_btns[i], _sb_tab_on if i == GameManager.graphics_preset else _sb_tab_off)
	for i in _tex_btns.keys():
		_apply_btn_style(_tex_btns[i], _sb_tab_on if i == GameManager.texture_quality else _sb_tab_off)
	for cap in _fps_btns.keys():
		_apply_btn_style(_fps_btns[cap], _sb_tab_on if cap == GameManager.fps_cap else _sb_tab_off)


func _on_weapon_changed(weapon_id: int, weapon_data: Dictionary) -> void:
	weapon_name_label.text = weapon_data["name"]
	weapon_name_label.add_theme_color_override("font_color", weapon_data["accent"])
	crosshair.weapon_id = weapon_id
	for wid in weapon_quick_btns.keys():
		var qb: Button = weapon_quick_btns[wid]
		_apply_btn_style(qb, _sb_tab_on if wid == weapon_id else _sb_tab_off)


func _on_grenade_changed(active_type: int, frag_count: int, smoke_count: int) -> void:
	frag_btn.text = "F:%d" % frag_count
	smoke_btn.text = "S:%d" % smoke_count
	if active_type == WeaponData.GrenadeType.FRAG:
		_style_tactical_btn(frag_btn, Color(0.76, 0.30, 0.14, 0.96), Color(1.0, 0.84, 0.32, 0.98), 6)
		_style_tactical_btn(smoke_btn, Color(0.14, 0.20, 0.26, 0.80), Color(0.58, 0.78, 0.92, 0.45), 6)
	else:
		_style_tactical_btn(frag_btn, Color(0.24, 0.14, 0.12, 0.80), Color(0.88, 0.48, 0.28, 0.45), 6)
		_style_tactical_btn(smoke_btn, Color(0.22, 0.50, 0.70, 0.96), Color(1.0, 0.88, 0.40, 0.98), 6)


func _on_ammo_changed(current: int, reserve: int, _max_ammo: int, is_reloading: bool) -> void:
	if is_reloading:
		ammo_label.text = "RELOAD..."
		ammo_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.28))
	else:
		ammo_label.text = "%d / %d" % [current, reserve]
		var col: Color = Color(1.0, 0.36, 0.28) if current <= 2 else Color(0.96, 0.98, 1.0)
		ammo_label.add_theme_color_override("font_color", col)


func _on_reload_progress(progress: float) -> void:
	reload_bar.visible = progress > 0.001
	reload_bar.value = progress


func _on_ads_changed(is_aiming: bool, has_scope: bool) -> void:
	crosshair.is_aiming = is_aiming
	var show_scope: bool = is_aiming and has_scope
	scope_overlay.visible = show_scope
	if show_scope:
		scope_overlay.queue_redraw()
	crosshair.visible = not show_scope
	_apply_btn_style(btn_aim, _sb_aim_on if is_aiming else _sb_aim_off)


func _on_crouch_changed(is_crouching: bool) -> void:
	_apply_btn_style(btn_crouch, _sb_crh_on if is_crouching else _sb_crh_off)


func _on_spread_changed(spread: float) -> void:
	crosshair.spread = spread


func _on_hitmarker(is_bullseye: bool) -> void:
	crosshair.trigger_hit(is_bullseye)


func _on_target_hovered(hovered: bool) -> void:
	crosshair.is_hovering = hovered


func _on_interact_prompt_changed(vis: bool, label: String, accent: Color) -> void:
	if _customizer_active:
		return
	interact_banner.visible = vis
	btn_use.visible = vis
	if vis:
		interact_label.text = "[E]  %s" % label
		interact_label.add_theme_color_override("font_color", accent)


func _on_target_scored(_points: int, label: String, color: Color, _is_bullseye: bool) -> void:
	popup_label.text = label
	popup_label.add_theme_color_override("font_color", color)
	popup_label.offset_top = -95
	popup_label.offset_bottom = -55
	popup_label.modulate.a = 1.0
	popup_label.visible = true
	_popup_timer = 0.85


func _show_toast(text: String, color: Color) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", color)
	toast_label.modulate.a = 1.0
	toast_label.visible = true
	_toast_timer = 1.8


func _on_mode_changed(_new_mode: int) -> void:
	_refresh_mode_button()
	_refresh_stats()


func _on_drill_finished(final_score: int, accuracy: float, is_best: bool) -> void:
	var best_txt: String = " (NEW BEST!)" if is_best else ""
	results_summary.text = "Score: %d%s\nBest: %d\nAccuracy: %d%%\nMax Streak: %d" % [
		final_score,
		best_txt,
		GameManager.best_score_drill,
		int(round(accuracy)),
		GameManager.max_streak,
	]
	results_panel.visible = true
	_set_overlay_open(true)
