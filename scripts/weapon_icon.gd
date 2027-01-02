extends Control
class_name WeaponIcon

var icon_kind: String = "weapon" # "weapon" | "grenade"
var item_id: int = 0
var icon_color: Color = Color(0.95, 0.98, 1.0, 0.96)
var accent_color: Color = Color(1.0, 0.84, 0.30, 0.98)
var badge_count: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure_weapon(weapon_id: int, col: Color, acc: Color) -> void:
	icon_kind = "weapon"
	item_id = weapon_id
	icon_color = col
	accent_color = acc
	badge_count = -1
	queue_redraw()


func configure_grenade(grenade_type: int, col: Color, acc: Color, count: int = -1) -> void:
	icon_kind = "grenade"
	item_id = grenade_type
	icon_color = col
	accent_color = acc
	badge_count = count
	queue_redraw()


func _pt(nx: float, ny: float, origin: Vector2, draw_w: float, draw_h: float) -> Vector2:
	return Vector2(origin.x + nx * draw_w, origin.y + ny * draw_h)


func _poly(pts_norm: Array, origin: Vector2, draw_w: float, draw_h: float, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var arr: PackedVector2Array = PackedVector2Array()
	for p: Variant in pts_norm:
		var v: Vector2 = p as Vector2
		arr.append(_pt(v.x, v.y, origin, draw_w, draw_h) + offset)
	return arr


func _draw_poly_shadow(pts_norm: Array, origin: Vector2, draw_w: float, draw_h: float, col: Color, sh: Color) -> void:
	draw_colored_polygon(_poly(pts_norm, origin, draw_w, draw_h, Vector2(0.0, 1.4)), sh)
	draw_colored_polygon(_poly(pts_norm, origin, draw_w, draw_h), col)


func _draw_rect_shadow(nx: float, ny: float, nw: float, nh: float, origin: Vector2, draw_w: float, draw_h: float, col: Color, sh: Color) -> void:
	var r: Rect2 = Rect2(origin.x + nx * draw_w, origin.y + ny * draw_h, nw * draw_w, nh * draw_h)
	draw_rect(Rect2(r.position + Vector2(0.0, 1.3), r.size), sh)
	draw_rect(r, col)


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var pad_x: float = sz.x * 0.10
	var pad_y: float = sz.y * 0.16
	var draw_w: float = sz.x - pad_x * 2.0
	var draw_h: float = sz.y - pad_y * 2.0
	var origin: Vector2 = Vector2(pad_x, pad_y)
	var sh: Color = Color(0.0, 0.0, 0.0, 0.55)

	if icon_kind == "grenade":
		if item_id == WeaponData.GrenadeType.FRAG:
			_draw_frag_silhouette(sz * 0.5, minf(sz.x, sz.y) * 0.44, icon_color, accent_color, sh)
		else:
			_draw_smoke_silhouette(sz * 0.5, minf(sz.x, sz.y) * 0.44, icon_color, accent_color, sh)
		if badge_count >= 0:
			_draw_count_badge(badge_count, sz, accent_color)
		return

	match item_id:
		WeaponData.WeaponId.ASSAULT_RIFLE:
			_draw_assault_rifle(origin, draw_w, draw_h, icon_color, accent_color, sh)
		WeaponData.WeaponId.SNIPER_RIFLE:
			_draw_sniper_rifle(origin, draw_w, draw_h, icon_color, accent_color, sh)
		WeaponData.WeaponId.SHOTGUN:
			_draw_shotgun(origin, draw_w, draw_h, icon_color, accent_color, sh)
		WeaponData.WeaponId.PISTOL:
			_draw_pistol(origin, draw_w, draw_h, icon_color, accent_color, sh)
		WeaponData.WeaponId.GRENADE_LAUNCHER:
			_draw_grenade_launcher(origin, draw_w, draw_h, icon_color, accent_color, sh)


func _draw_assault_rifle(o: Vector2, w: float, h: float, col: Color, acc: Color, sh: Color) -> void:
	# Stock + buffer tube
	_draw_poly_shadow([Vector2(0.02, 0.34), Vector2(0.18, 0.34), Vector2(0.18, 0.58), Vector2(0.02, 0.64)], o, w, h, col, sh)
	_draw_rect_shadow(0.17, 0.38, 0.12, 0.11, o, w, h, col, sh)
	# Receiver + top rail + holographic optic
	_draw_rect_shadow(0.28, 0.30, 0.30, 0.24, o, w, h, col, sh)
	_draw_rect_shadow(0.36, 0.18, 0.13, 0.12, o, w, h, acc, sh)
	# Handguard + barrel + flash hider
	_draw_rect_shadow(0.57, 0.31, 0.24, 0.17, o, w, h, col, sh)
	_draw_rect_shadow(0.80, 0.36, 0.15, 0.08, o, w, h, col, sh)
	_draw_rect_shadow(0.93, 0.33, 0.05, 0.13, o, w, h, col, sh)
	# Front sight post
	_draw_poly_shadow([Vector2(0.75, 0.31), Vector2(0.79, 0.19), Vector2(0.82, 0.31)], o, w, h, col, sh)
	# Pistol grip
	_draw_poly_shadow([Vector2(0.28, 0.54), Vector2(0.35, 0.54), Vector2(0.31, 0.84), Vector2(0.22, 0.82)], o, w, h, col, sh)
	# Curved magazine
	_draw_poly_shadow([Vector2(0.46, 0.54), Vector2(0.55, 0.54), Vector2(0.60, 0.88), Vector2(0.50, 0.90)], o, w, h, col, sh)
	# Vertical foregrip
	_draw_rect_shadow(0.66, 0.48, 0.06, 0.22, o, w, h, col, sh)


func _draw_sniper_rifle(o: Vector2, w: float, h: float, col: Color, acc: Color, sh: Color) -> void:
	# Stock + cheek riser
	_draw_poly_shadow([Vector2(0.01, 0.40), Vector2(0.28, 0.40), Vector2(0.28, 0.62), Vector2(0.01, 0.72)], o, w, h, col, sh)
	_draw_rect_shadow(0.08, 0.31, 0.14, 0.09, o, w, h, col, sh)
	# Receiver / chassis + box mag + grip
	_draw_rect_shadow(0.27, 0.38, 0.29, 0.19, o, w, h, col, sh)
	_draw_poly_shadow([Vector2(0.27, 0.57), Vector2(0.34, 0.57), Vector2(0.29, 0.82), Vector2(0.21, 0.80)], o, w, h, col, sh)
	_draw_rect_shadow(0.42, 0.56, 0.09, 0.16, o, w, h, col, sh)
	# Telescopic scope & mounts
	_draw_rect_shadow(0.33, 0.29, 0.04, 0.10, o, w, h, col, sh)
	_draw_rect_shadow(0.48, 0.29, 0.04, 0.10, o, w, h, col, sh)
	_draw_poly_shadow([Vector2(0.26, 0.14), Vector2(0.32, 0.18), Vector2(0.50, 0.18), Vector2(0.58, 0.12), Vector2(0.58, 0.30), Vector2(0.50, 0.26), Vector2(0.32, 0.26), Vector2(0.26, 0.30)], o, w, h, acc, sh)
	# Long heavy barrel + muzzle brake
	_draw_rect_shadow(0.55, 0.41, 0.37, 0.08, o, w, h, col, sh)
	_draw_rect_shadow(0.91, 0.37, 0.08, 0.16, o, w, h, col, sh)
	# Folded bipod under barrel
	_draw_poly_shadow([Vector2(0.68, 0.50), Vector2(0.72, 0.50), Vector2(0.64, 0.84), Vector2(0.60, 0.84)], o, w, h, col, sh)


func _draw_shotgun(o: Vector2, w: float, h: float, col: Color, acc: Color, sh: Color) -> void:
	# Angled shotgun stock
	_draw_poly_shadow([Vector2(0.02, 0.44), Vector2(0.26, 0.38), Vector2(0.28, 0.58), Vector2(0.02, 0.78)], o, w, h, col, sh)
	# Receiver + bright side shell saddle accent
	_draw_rect_shadow(0.26, 0.32, 0.28, 0.24, o, w, h, col, sh)
	_draw_rect_shadow(0.33, 0.39, 0.13, 0.10, o, w, h, acc, sh)
	# Heavy barrel + magazine tube
	_draw_rect_shadow(0.53, 0.32, 0.42, 0.11, o, w, h, col, sh)
	_draw_rect_shadow(0.53, 0.46, 0.36, 0.09, o, w, h, col, sh)
	# Pump forend
	_draw_rect_shadow(0.58, 0.44, 0.19, 0.18, o, w, h, acc, sh)
	# Barrel clamp + front bead
	_draw_rect_shadow(0.84, 0.30, 0.04, 0.27, o, w, h, col, sh)
	_draw_rect_shadow(0.92, 0.26, 0.03, 0.07, o, w, h, acc, sh)


func _draw_pistol(o: Vector2, w: float, h: float, col: Color, acc: Color, sh: Color) -> void:
	# Compact centered sidearm proportions
	var po: Vector2 = Vector2(o.x + w * 0.14, o.y + h * 0.02)
	var pw: float = w * 0.72
	var ph: float = h * 0.96
	# Slide
	_draw_rect_shadow(0.16, 0.20, 0.64, 0.24, po, pw, ph, col, sh)
	# Micro red-dot optic
	_draw_rect_shadow(0.25, 0.08, 0.14, 0.12, po, pw, ph, acc, sh)
	# Threaded barrel tip
	_draw_rect_shadow(0.79, 0.25, 0.10, 0.12, po, pw, ph, col, sh)
	# Lower frame & under-rail light
	_draw_rect_shadow(0.20, 0.44, 0.56, 0.12, po, pw, ph, col, sh)
	_draw_rect_shadow(0.56, 0.56, 0.18, 0.09, po, pw, ph, acc, sh)
	# Angled grip
	_draw_poly_shadow([Vector2(0.18, 0.44), Vector2(0.40, 0.44), Vector2(0.32, 0.92), Vector2(0.10, 0.90)], po, pw, ph, col, sh)
	# Trigger guard outline
	var tg_pts: PackedVector2Array = PackedVector2Array([
		_pt(0.38, 0.56, po, pw, ph),
		_pt(0.52, 0.56, po, pw, ph),
		_pt(0.49, 0.70, po, pw, ph),
		_pt(0.35, 0.70, po, pw, ph),
	])
	draw_polyline(tg_pts, col, maxf(ph * 0.06, 1.8), true)


func _draw_grenade_launcher(o: Vector2, w: float, h: float, col: Color, acc: Color, sh: Color) -> void:
	# Collapsible stock
	_draw_rect_shadow(0.03, 0.34, 0.20, 0.11, o, w, h, col, sh)
	_draw_rect_shadow(0.02, 0.28, 0.06, 0.36, o, w, h, col, sh)
	# Rear pistol grip
	_draw_poly_shadow([Vector2(0.22, 0.48), Vector2(0.31, 0.48), Vector2(0.25, 0.84), Vector2(0.15, 0.81)], o, w, h, col, sh)
	# Receiver bridge + reflex sight
	_draw_rect_shadow(0.22, 0.28, 0.44, 0.14, o, w, h, col, sh)
	_draw_rect_shadow(0.32, 0.16, 0.12, 0.12, o, w, h, col, sh)
	# Signature chunky revolving 6-chamber drum cylinder
	var drum_r: Rect2 = Rect2(o.x + 0.34 * w, o.y + 0.34 * h, 0.24 * w, 0.44 * h)
	draw_rect(Rect2(drum_r.position + Vector2(0.0, 1.4), drum_r.size), sh)
	draw_rect(drum_r, acc)
	# Vertical flute lines across drum
	for i: int in range(1, 3):
		var lx: float = drum_r.position.x + drum_r.size.x * (float(i) / 3.0)
		draw_line(Vector2(lx, drum_r.position.y + 1.0), Vector2(lx, drum_r.end.y - 1.0), Color(0.10, 0.08, 0.08, 0.65), 1.8)
	# Short wide 40mm barrel + flared muzzle collar
	_draw_rect_shadow(0.57, 0.29, 0.28, 0.22, o, w, h, col, sh)
	_draw_rect_shadow(0.84, 0.25, 0.08, 0.30, o, w, h, col, sh)
	# Lower barrel shroud + vertical foregrip
	_draw_rect_shadow(0.57, 0.51, 0.22, 0.09, o, w, h, col, sh)
	_draw_rect_shadow(0.65, 0.58, 0.07, 0.25, o, w, h, col, sh)


func _draw_frag_silhouette(c: Vector2, r: float, col: Color, acc: Color, sh: Color) -> void:
	var bc: Vector2 = c + Vector2(-r * 0.04, r * 0.12)
	var off: Vector2 = Vector2(0.0, 1.2)
	draw_circle(bc + off, r * 0.68, sh)
	draw_circle(bc, r * 0.66, col)
	# Hazard band
	draw_line(bc + Vector2(-r * 0.64, -r * 0.04), bc + Vector2(r * 0.64, -r * 0.04), acc, maxf(r * 0.22, 2.4))
	# Fuse neck & spoon lever
	draw_rect(Rect2(bc.x - r * 0.22, bc.y - r * 0.94, r * 0.44, r * 0.34), col)
	var lever: PackedVector2Array = PackedVector2Array([
		Vector2(bc.x + r * 0.12, bc.y - r * 0.88),
		Vector2(bc.x + r * 0.72, bc.y - r * 0.46),
		Vector2(bc.x + r * 0.78, bc.y + r * 0.26),
	])
	draw_polyline(lever, col, maxf(r * 0.14, 1.8), true)
	draw_arc(Vector2(bc.x - r * 0.38, bc.y - r * 0.76), r * 0.20, 0.0, TAU, 12, acc, 1.8, true)


func _draw_smoke_silhouette(c: Vector2, r: float, col: Color, acc: Color, sh: Color) -> void:
	var body: Rect2 = Rect2(c.x - r * 0.44, c.y - r * 0.56, r * 0.88, r * 1.32)
	draw_rect(Rect2(body.position + Vector2(0.0, 1.2), body.size), sh)
	draw_rect(body, col)
	# Twin identification stripes
	draw_rect(Rect2(body.position.x, body.position.y + body.size.y * 0.22, body.size.x, body.size.y * 0.22), acc)
	draw_rect(Rect2(body.position.x, body.position.y + body.size.y * 0.70, body.size.x, body.size.y * 0.12), acc)
	# Fuse cap & pull ring
	draw_rect(Rect2(c.x - r * 0.22, body.position.y - r * 0.28, r * 0.44, r * 0.28), col)
	draw_arc(Vector2(c.x - r * 0.38, body.position.y - r * 0.14), r * 0.18, 0.0, TAU, 12, acc, 1.8, true)


func _draw_count_badge(count: int, sz: Vector2, acc: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var br: float = clampf(minf(sz.x, sz.y) * 0.26, 7.5, 11.0)
	var bc: Vector2 = Vector2(sz.x - br - 2.0, sz.y - br - 2.0)
	var bbg: Color = Color(0.08, 0.11, 0.15, 0.94) if count > 0 else Color(0.45, 0.12, 0.10, 0.94)
	draw_circle(bc, br, bbg)
	draw_arc(bc, br, 0.0, TAU, 16, acc if count > 0 else Color(1.0, 0.38, 0.28, 0.95), 1.5, true)
	var txt: String = str(count)
	var fsize: int = maxi(int(round(br * 1.15)), 9)
	var tsize: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	var tpos: Vector2 = Vector2(bc.x - tsize.x * 0.5, bc.y + fsize * 0.34)
	draw_string(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1.0, 1.0, 1.0, 0.98))
