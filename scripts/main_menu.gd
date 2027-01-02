extends Node3D

const GAME_SCENE_PATH: String = "res://scenes/main.tscn"
const AUDIO_SAVE_PATH: String = "user://audio_settings.cfg"
const BG_DARK: Color = Color(0.04, 0.055, 0.08, 1.0)
const ACCENT_GOLD: Color = Color(0.98, 0.76, 0.22, 1.0)
const ACCENT_CYAN: Color = Color(0.32, 0.76, 1.0, 1.0)

const CAM_BASE_POS: Vector3 = Vector3(0.05, 1.48, 3.62)
const CAM_LOOK_TARGET: Vector3 = Vector3(0.18, 1.12, 0.0)

var _sway_time: float = 0.0
var _transitioning: bool = false
var _master_volume: float = 1.0

var _stage: Node3D
var _soldier: SoldierVisual
var _camera: Camera3D
var _hud_layer: CanvasLayer
var _fade_rect: ColorRect
var _settings_overlay: Control
var _settings_panel: PanelContainer
var _sens_slider: HSlider
var _sens_value_label: Label
var _vol_slider: HSlider
var _vol_value_label: Label
var _mute_toggle: CheckButton
var _play_btn: Button
var _settings_btn: Button
var _quit_btn: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.set_ui_paused(false)

	_stage = get_node_or_null("HeroStage") as Node3D
	_camera = get_node_or_null("Camera3D") as Camera3D
	if _stage != null:
		_soldier = _stage.get_node_or_null("SoldierVisual") as SoldierVisual
	if _soldier != null:
		_soldier.rotation_degrees = Vector3(0.0, 156.0, 0.0)
		_soldier.set_equipped_weapon(WeaponData.WeaponId.ASSAULT_RIFLE)

	_load_master_volume()
	_apply_audio_settings()
	SoundFX.play_lobby_music()

	_build_lobby_environment()
	_build_ui_overlay()

	if _camera != null:
		_camera.position = CAM_BASE_POS
		_camera.look_at(CAM_LOOK_TARGET, Vector3.UP)

	# Smoothly fade in from the dark boot background
	_fade_rect.color = Color(BG_DARK.r, BG_DARK.g, BG_DARK.b, 1.0)
	_fade_rect.visible = true
	var fade_in: Tween = create_tween()
	fade_in.tween_property(_fade_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fade_in.tween_callback(_on_fade_in_complete)


func _on_fade_in_complete() -> void:
	if not _transitioning and _fade_rect != null:
		_fade_rect.visible = false


func _process(delta: float) -> void:
	_sway_time += delta

	# Gentle cinematic camera sway around the standing Y-Bot hero
	if _camera != null:
		var sx: float = sin(_sway_time * 0.30) * 0.22
		var sy: float = sin(_sway_time * 0.21) * 0.055
		var sz: float = cos(_sway_time * 0.17) * 0.08
		_camera.position = CAM_BASE_POS + Vector3(sx, sy, sz)
		_camera.look_at(CAM_LOOK_TARGET + Vector3(sx * 0.16, sy * 0.12, 0.0), Vector3.UP)

	# Keep rifle anchored cleanly to the Y-Bot's breathing Rifle Idle hands
	if _soldier != null:
		_soldier.animate(delta, 0.0, Vector3.ZERO, true, false, false, 0.0, 0.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			if _settings_overlay != null and _settings_overlay.visible:
				_close_settings()


func _build_lobby_environment() -> void:
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.055, 0.068, 0.092, 1.0)
	floor_mat.metallic = 0.22
	floor_mat.roughness = 0.72

	var floor_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(56.0, 56.0)
	floor_mesh_inst.mesh = floor_mesh
	floor_mesh_inst.material_override = floor_mat
	add_child(floor_mesh_inst)

	if _stage == null:
		_stage = Node3D.new()
		_stage.position = Vector3(0.85, 0.0, 0.0)
		add_child(_stage)

	# Multi-tiered circular tactical pedestal
	var ped_dark: StandardMaterial3D = StandardMaterial3D.new()
	ped_dark.albedo_color = Color(0.09, 0.11, 0.145, 1.0)
	ped_dark.metallic = 0.55
	ped_dark.roughness = 0.46

	var ped_top_mat: StandardMaterial3D = StandardMaterial3D.new()
	ped_top_mat.albedo_color = Color(0.14, 0.165, 0.205, 1.0)
	ped_top_mat.metallic = 0.62
	ped_top_mat.roughness = 0.36

	var gold_glow: StandardMaterial3D = StandardMaterial3D.new()
	gold_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_glow.albedo_color = Color(1.0, 0.78, 0.26, 1.0)

	var cyan_glow: StandardMaterial3D = StandardMaterial3D.new()
	cyan_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_glow.albedo_color = Color(0.28, 0.74, 1.0, 0.92)

	# Lower outer pedestal base
	_add_cylinder(_stage, 1.24, 1.36, 0.12, Vector3(0.0, 0.06, 0.0), ped_dark, 48)
	# Upper brushed platform
	_add_cylinder(_stage, 1.04, 1.12, 0.12, Vector3(0.0, 0.18, 0.0), ped_top_mat, 48)
	# Center recessed disc
	_add_cylinder(_stage, 0.86, 0.86, 0.015, Vector3(0.0, 0.242, 0.0), ped_dark, 40)

	# Subtle glowing amber halo ring framing the platform lip
	var ring_top: MeshInstance3D = MeshInstance3D.new()
	var torus_top: TorusMesh = TorusMesh.new()
	torus_top.inner_radius = 1.005
	torus_top.outer_radius = 1.045
	torus_top.rings = 48
	torus_top.ring_segments = 12
	ring_top.mesh = torus_top
	ring_top.material_override = gold_glow
	ring_top.position = Vector3(0.0, 0.238, 0.0)
	_stage.add_child(ring_top)

	# Subtle cool outer floor ring
	var ring_outer: MeshInstance3D = MeshInstance3D.new()
	var torus_outer: TorusMesh = TorusMesh.new()
	torus_outer.inner_radius = 1.48
	torus_outer.outer_radius = 1.505
	torus_outer.rings = 56
	torus_outer.ring_segments = 10
	ring_outer.mesh = torus_outer
	ring_outer.material_override = cyan_glow
	ring_outer.position = Vector3(0.0, 0.01, 0.0)
	_stage.add_child(ring_outer)

	# Moody industrial backdrop pillars for depth (GL Compatibility mobile-safe)
	var pillar_mat: StandardMaterial3D = StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.08, 0.10, 0.135, 1.0)
	pillar_mat.metallic = 0.28
	pillar_mat.roughness = 0.68

	var pillar_positions: Array[Vector3] = [
		Vector3(-2.6, 2.8, -5.8),
		Vector3(0.6, 3.2, -6.9),
		Vector3(3.4, 2.9, -5.4),
		Vector3(5.6, 2.6, -3.8),
	]
	for idx: int in range(pillar_positions.size()):
		var ppos: Vector3 = pillar_positions[idx]
		var pillar: MeshInstance3D = MeshInstance3D.new()
		var pbox: BoxMesh = BoxMesh.new()
		pbox.size = Vector3(1.15, ppos.y * 2.0, 0.55)
		pillar.mesh = pbox
		pillar.material_override = pillar_mat
		pillar.position = ppos
		pillar.rotation_degrees = Vector3(0.0, -14.0 if idx >= 2 else 10.0, 0.0)
		add_child(pillar)

		# Vertical accent light strip on every pillar edge
		var strip: MeshInstance3D = MeshInstance3D.new()
		var sbox: BoxMesh = BoxMesh.new()
		sbox.size = Vector3(0.04, ppos.y * 1.4, 0.05)
		strip.mesh = sbox
		strip.material_override = gold_glow if (idx % 2 == 1) else cyan_glow
		strip.position = Vector3(-0.46, 0.0, 0.29)
		pillar.add_child(strip)

	# Subtle tactical supply crates off to the back-right for silhouette interest
	var crate_mat: StandardMaterial3D = StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.11, 0.13, 0.155, 1.0)
	crate_mat.metallic = 0.18
	crate_mat.roughness = 0.78
	_add_box(self, Vector3(0.92, 0.62, 0.62), Vector3(3.05, 0.31, -2.0), Vector3(0.0, -28.0, 0.0), crate_mat)
	_add_box(self, Vector3(0.58, 0.44, 0.48), Vector3(2.96, 0.84, -2.05), Vector3(0.0, -12.0, 0.0), crate_mat)

	# Cool blue rim light behind hero (no shadow for mobile perf)
	var rim_light: OmniLight3D = OmniLight3D.new()
	rim_light.position = Vector3(2.35, 2.35, -1.65)
	rim_light.light_color = Color(0.30, 0.68, 1.0, 1.0)
	rim_light.light_energy = 3.2
	rim_light.omni_range = 8.5
	add_child(rim_light)

	# Warm amber pedestal accent uplight (no shadow)
	var warm_fill: OmniLight3D = OmniLight3D.new()
	warm_fill.position = Vector3(0.15, 0.68, 1.55)
	warm_fill.light_color = Color(1.0, 0.70, 0.26, 1.0)
	warm_fill.light_energy = 1.4
	warm_fill.omni_range = 4.8
	add_child(warm_fill)

	# Lightweight drifting atmospheric dust motes
	var motes: CPUParticles3D = CPUParticles3D.new()
	motes.position = Vector3(0.85, 1.2, -0.4)
	motes.amount = 26
	motes.lifetime = 5.5
	motes.preprocess = 2.5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(3.2, 1.8, 2.4)
	motes.direction = Vector3(0.15, 1.0, 0.05).normalized()
	motes.spread = 35.0
	motes.gravity = Vector3(0.0, 0.03, 0.0)
	motes.initial_velocity_min = 0.06
	motes.initial_velocity_max = 0.16
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.3
	var mote_mesh: SphereMesh = SphereMesh.new()
	mote_mesh.radius = 0.018
	mote_mesh.height = 0.036
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	var mote_mat: StandardMaterial3D = StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.albedo_color = Color(1.0, 0.88, 0.56, 0.42)
	mote_mesh.material = mote_mat
	motes.mesh = mote_mesh
	add_child(motes)


func _add_cylinder(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, segs: int) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _make_style(bg: Color, border: Color, border_w: int = 2, radius: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


func _style_button(btn: Button, bg: Color, border: Color, font_col: Color, radius: int = 12, border_w: int = 2) -> void:
	var normal: StyleBoxFlat = _make_style(bg, border, border_w, radius)
	var hover: StyleBoxFlat = _make_style(bg.lightened(0.10), border.lightened(0.10), border_w, radius)
	var pressed: StyleBoxFlat = _make_style(bg.darkened(0.10), ACCENT_GOLD, border_w + 1, radius)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.84, 1.0))
	btn.focus_mode = Control.FOCUS_NONE


func _build_ui_overlay() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	# Subtle left-edge vignette gradient so title & buttons stay crisp on all mobile screens
	var vignette: TextureRect = TextureRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.025, 0.036, 0.056, 0.86),
		Color(0.025, 0.036, 0.056, 0.44),
		Color(0.025, 0.036, 0.056, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	vignette.texture = gtex
	root.add_child(vignette)

	# Left-side margin container for title + primary action stack
	var left_anchor: Control = Control.new()
	left_anchor.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_anchor.offset_left = 56.0
	left_anchor.offset_right = 476.0
	left_anchor.offset_top = 48.0
	left_anchor.offset_bottom = -48.0
	left_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_anchor)

	var main_col: VBoxContainer = VBoxContainer.new()
	main_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_col.add_theme_constant_override("separation", 18)
	main_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_anchor.add_child(main_col)

	# Title Block
	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 6)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_col.add_child(title_box)

	var tag_row: HBoxContainer = HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 10)
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(tag_row)

	var accent_bar: ColorRect = ColorRect.new()
	accent_bar.color = ACCENT_GOLD
	accent_bar.custom_minimum_size = Vector2(28.0, 4.0)
	accent_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_child(accent_bar)

	var eyebrow: Label = Label.new()
	eyebrow.text = "MOBILE TACTICAL SHOOTER"
	eyebrow.add_theme_font_size_override("font_size", 13)
	eyebrow.add_theme_color_override("font_color", Color(0.96, 0.80, 0.34, 0.94))
	eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_child(eyebrow)

	var title_label: Label = Label.new()
	title_label.text = "ميدان الرماية"
	title_label.text_direction = Control.TEXT_DIRECTION_RTL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_label.add_theme_font_size_override("font_size", 50)
	title_label.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 1.0))
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.78))
	title_label.add_theme_constant_override("shadow_offset_x", 0)
	title_label.add_theme_constant_override("shadow_offset_y", 4)
	title_label.add_theme_constant_override("line_spacing", 4)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(title_label)

	var divider: ColorRect = ColorRect.new()
	divider.color = Color(1.0, 1.0, 1.0, 0.16)
	divider.custom_minimum_size = Vector2(240.0, 2.0)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(divider)

	# Flexible spacer pushing buttons cleanly into comfortable lower-left thumb zone
	var mid_spacer: Control = Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_col.add_child(mid_spacer)

	# Action Buttons
	var btn_col: VBoxContainer = VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 14)
	btn_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_col.add_child(btn_col)

	_play_btn = Button.new()
	_play_btn.text = "PLAY"
	_play_btn.custom_minimum_size = Vector2(290.0, 68.0)
	_play_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_play_btn.add_theme_font_size_override("font_size", 24)
	_style_button(_play_btn, Color(0.88, 0.62, 0.12, 0.96), Color(1.0, 0.88, 0.42, 0.98), Color(0.06, 0.08, 0.10, 1.0), 12, 2)
	_play_btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.07, 1.0))
	_play_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.05, 0.07, 1.0))
	_play_btn.pressed.connect(_on_play_pressed)
	btn_col.add_child(_play_btn)

	_settings_btn = Button.new()
	_settings_btn.text = "SETTINGS"
	_settings_btn.custom_minimum_size = Vector2(252.0, 56.0)
	_settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_settings_btn.add_theme_font_size_override("font_size", 18)
	_style_button(_settings_btn, Color(0.10, 0.14, 0.20, 0.84), Color(0.58, 0.72, 0.88, 0.56), Color(0.95, 0.98, 1.0, 0.98), 10, 2)
	_settings_btn.pressed.connect(_on_settings_pressed)
	btn_col.add_child(_settings_btn)

	_quit_btn = Button.new()
	_quit_btn.text = "QUIT"
	_quit_btn.custom_minimum_size = Vector2(252.0, 50.0)
	_quit_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_quit_btn.add_theme_font_size_override("font_size", 16)
	_style_button(_quit_btn, Color(0.18, 0.09, 0.10, 0.76), Color(0.86, 0.38, 0.34, 0.58), Color(0.98, 0.86, 0.84, 0.96), 10, 1)
	_quit_btn.pressed.connect(_on_quit_pressed)
	btn_col.add_child(_quit_btn)

	# Bottom-right subtle version badge
	var ver_badge: PanelContainer = PanelContainer.new()
	ver_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver_badge.offset_left = -124.0
	ver_badge.offset_right = -24.0
	ver_badge.offset_top = -52.0
	ver_badge.offset_bottom = -20.0
	ver_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v_sb: StyleBoxFlat = _make_style(Color(0.05, 0.07, 0.11, 0.62), Color(0.75, 0.84, 0.94, 0.26), 1, 8)
	v_sb.content_margin_left = 10.0
	v_sb.content_margin_right = 10.0
	v_sb.content_margin_top = 4.0
	v_sb.content_margin_bottom = 4.0
	ver_badge.add_theme_stylebox_override("panel", v_sb)
	root.add_child(ver_badge)

	var ver_label: Label = Label.new()
	ver_label.text = _get_version_string()
	ver_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ver_label.add_theme_font_size_override("font_size", 13)
	ver_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95, 0.80))
	ver_badge.add_child(ver_label)

	# Top-right quick Audio Mute toggle button
	var mute_btn: Button = Button.new()
	mute_btn.name = "QuickMuteBtn"
	mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mute_btn.offset_left = -124.0
	mute_btn.offset_right = -24.0
	mute_btn.offset_top = 24.0
	mute_btn.offset_bottom = 66.0
	mute_btn.text = "MUTE" if SoundFX.muted else "AUDIO"
	mute_btn.add_theme_font_size_override("font_size", 14)
	_style_button(mute_btn, Color(0.10, 0.14, 0.20, 0.78), Color(0.75, 0.84, 0.94, 0.45), ACCENT_GOLD if not SoundFX.muted else Color(0.96, 0.42, 0.36), 10, 1)
	mute_btn.pressed.connect(func() -> void:
		var next_muted: bool = not SoundFX.muted
		GameManager.set_muted(next_muted)
		_apply_audio_settings()
		_refresh_settings_controls()
		mute_btn.text = "MUTE" if next_muted else "AUDIO"
		_style_button(mute_btn, Color(0.10, 0.14, 0.20, 0.78), Color(0.75, 0.84, 0.94, 0.45), ACCENT_GOLD if not next_muted else Color(0.96, 0.42, 0.36), 10, 1)
		if not next_muted:
			SoundFX.play_beep()
	)
	root.add_child(mute_btn)

	# Settings Modal Popup
	_settings_overlay = _build_settings_popup()
	_settings_overlay.visible = false
	root.add_child(_settings_overlay)

	# Full-screen transition fade rect (above UI)
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(BG_DARK.r, BG_DARK.g, BG_DARK.b, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	root.add_child(_fade_rect)


func _build_settings_popup() -> Control:
	var overlay: Control = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var dimmer: Button = Button.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.flat = true
	dimmer.focus_mode = Control.FOCUS_NONE
	var dim_sb: StyleBoxFlat = _make_style(Color(0.015, 0.022, 0.036, 0.68), Color(0, 0, 0, 0), 0, 0)
	dimmer.add_theme_stylebox_override("normal", dim_sb)
	dimmer.add_theme_stylebox_override("hover", dim_sb)
	dimmer.add_theme_stylebox_override("pressed", dim_sb)
	dimmer.pressed.connect(_close_settings)
	overlay.add_child(dimmer)

	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.offset_left = -245.0
	_settings_panel.offset_right = 245.0
	_settings_panel.offset_top = -175.0
	_settings_panel.offset_bottom = 175.0
	var psb: StyleBoxFlat = _make_style(Color(0.07, 0.10, 0.15, 0.96), Color(0.98, 0.76, 0.24, 0.85), 2, 14)
	psb.content_margin_left = 26.0
	psb.content_margin_right = 26.0
	psb.content_margin_top = 22.0
	psb.content_margin_bottom = 22.0
	_settings_panel.add_theme_stylebox_override("panel", psb)
	overlay.add_child(_settings_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_settings_panel.add_child(vb)

	var header: Label = Label.new()
	header.text = "SETTINGS"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", ACCENT_GOLD)
	vb.add_child(header)

	var hdiv: ColorRect = ColorRect.new()
	hdiv.color = Color(1.0, 1.0, 1.0, 0.14)
	hdiv.custom_minimum_size = Vector2(0.0, 1.0)
	vb.add_child(hdiv)

	# Camera Sensitivity
	var sens_header: HBoxContainer = HBoxContainer.new()
	vb.add_child(sens_header)
	var sens_lbl: Label = Label.new()
	sens_lbl.text = "Camera Sensitivity"
	sens_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_lbl.add_theme_font_size_override("font_size", 16)
	sens_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99))
	sens_header.add_child(sens_lbl)

	_sens_value_label = Label.new()
	_sens_value_label.add_theme_font_size_override("font_size", 16)
	_sens_value_label.add_theme_color_override("font_color", ACCENT_GOLD)
	sens_header.add_child(_sens_value_label)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.06
	_sens_slider.max_value = 0.65
	_sens_slider.step = 0.02
	_sens_slider.custom_minimum_size = Vector2(0.0, 28.0)
	_sens_slider.value_changed.connect(_on_sensitivity_changed)
	vb.add_child(_sens_slider)

	# Master Volume
	var vol_header: HBoxContainer = HBoxContainer.new()
	vb.add_child(vol_header)
	var vol_lbl: Label = Label.new()
	vol_lbl.text = "Master Volume"
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_lbl.add_theme_font_size_override("font_size", 16)
	vol_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99))
	vol_header.add_child(vol_lbl)

	_vol_value_label = Label.new()
	_vol_value_label.add_theme_font_size_override("font_size", 16)
	_vol_value_label.add_theme_color_override("font_color", ACCENT_CYAN)
	vol_header.add_child(_vol_value_label)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.custom_minimum_size = Vector2(0.0, 28.0)
	_vol_slider.value_changed.connect(_on_volume_changed)
	vb.add_child(_vol_slider)

	# Mute Audio Toggle
	_mute_toggle = CheckButton.new()
	_mute_toggle.text = "Mute Audio"
	_mute_toggle.focus_mode = Control.FOCUS_NONE
	_mute_toggle.add_theme_font_size_override("font_size", 16)
	_mute_toggle.toggled.connect(_on_mute_toggled)
	vb.add_child(_mute_toggle)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var back_btn: Button = Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(0.0, 48.0)
	back_btn.add_theme_font_size_override("font_size", 17)
	_style_button(back_btn, Color(0.16, 0.24, 0.34, 0.94), Color(0.62, 0.80, 0.98, 0.72), Color(0.96, 0.98, 1.0, 1.0), 10, 2)
	back_btn.pressed.connect(_close_settings)
	vb.add_child(back_btn)

	_refresh_settings_controls()
	return overlay


func _refresh_settings_controls() -> void:
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(GameManager.look_sensitivity)
	if _sens_value_label != null:
		_sens_value_label.text = "%.2f" % GameManager.look_sensitivity
	if _vol_slider != null:
		_vol_slider.set_value_no_signal(_master_volume)
	if _vol_value_label != null:
		_vol_value_label.text = "%d%%" % int(round(_master_volume * 100.0))
	if _mute_toggle != null:
		_mute_toggle.set_pressed_no_signal(SoundFX.muted)


func _on_play_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	SoundFX.play_beep()
	SoundFX.fade_out_lobby_music(0.45)
	_play_btn.disabled = true
	_settings_btn.disabled = true
	_quit_btn.disabled = true
	_fade_rect.color = Color(BG_DARK.r, BG_DARK.g, BG_DARK.b, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_rect.visible = true
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_load_game_scene)


func _load_game_scene() -> void:
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_settings_pressed() -> void:
	if _transitioning:
		return
	SoundFX.play_beep()
	_refresh_settings_controls()
	_settings_overlay.visible = true
	if _settings_panel != null:
		_settings_panel.pivot_offset = _settings_panel.size * 0.5
		_settings_panel.scale = Vector2(0.94, 0.94)
		_settings_panel.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_settings_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_settings_panel, "modulate:a", 1.0, 0.14)


func _close_settings() -> void:
	SoundFX.play_beep()
	if _settings_overlay != null:
		_settings_overlay.visible = false


func _on_quit_pressed() -> void:
	if _transitioning:
		return
	SoundFX.play_beep()
	get_tree().quit()


func _on_sensitivity_changed(value: float) -> void:
	GameManager.set_sensitivity(value)
	if _sens_value_label != null:
		_sens_value_label.text = "%.2f" % GameManager.look_sensitivity


func _on_volume_changed(value: float) -> void:
	_master_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	_save_master_volume()
	if _vol_value_label != null:
		_vol_value_label.text = "%d%%" % int(round(_master_volume * 100.0))


func _on_mute_toggled(muted: bool) -> void:
	GameManager.set_muted(muted)
	_apply_audio_settings()


func _apply_audio_settings() -> void:
	SoundFX.set_muted(SoundFX.muted)
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, SoundFX.muted or _master_volume <= 0.001)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(_master_volume, 0.0001)))


func _load_master_volume() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(AUDIO_SAVE_PATH) == OK:
		_master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	else:
		_master_volume = 1.0


func _save_master_volume() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "master_volume", _master_volume)
	cfg.save(AUDIO_SAVE_PATH)


func _get_version_string() -> String:
	var ver: String = String(ProjectSettings.get_setting("application/config/version", "1.2.0"))
	if FileAccess.file_exists("res://export_presets.cfg"):
		var presets: ConfigFile = ConfigFile.new()
		if presets.load("res://export_presets.cfg") == OK:
			for sec: String in presets.get_sections():
				if sec.ends_with(".options"):
					var preset_ver: String = String(presets.get_value(sec, "version/name", ""))
					if not preset_ver.is_empty():
						ver = preset_ver
						break
	return "v%s" % ver
