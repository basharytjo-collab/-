extends Control
class_name Crosshair

var spread: float = 0.0:
	set(v):
		if absf(spread - v) > 0.0002:
			spread = v
			_dirty = true

var is_aiming: bool = false:
	set(v):
		if is_aiming != v:
			is_aiming = v
			_dirty = true

var is_hovering: bool = false:
	set(v):
		if is_hovering != v:
			is_hovering = v
			_dirty = true

var weapon_id: int = WeaponData.WeaponId.ASSAULT_RIFLE:
	set(v):
		if weapon_id != v:
			weapon_id = v
			_dirty = true

var _hit_timer: float = 0.0
var _hit_bullseye: bool = false
var _dirty: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func trigger_hit(is_bullseye: bool) -> void:
	_hit_timer = 0.22 if is_bullseye else 0.14
	_hit_bullseye = is_bullseye
	_dirty = true


func _process(delta: float) -> void:
	if _hit_timer > 0.0:
		_hit_timer = maxf(_hit_timer - delta, 0.0)
		_dirty = true
	if _dirty:
		_dirty = false
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var col: Color = Color(1.0, 1.0, 1.0, 0.90)
	if is_hovering:
		col = Color(1.0, 0.34, 0.26, 0.96)
	elif is_aiming:
		col = Color(0.38, 1.0, 0.56, 0.95)
	var shadow: Color = Color(0.0, 0.0, 0.0, 0.58)

	if weapon_id == WeaponData.WeaponId.SHOTGUN:
		# Wide tactical circular spread ring for shotgun
		var rad: float = clampf(14.0 + spread * 340.0, 16.0, 44.0)
		draw_arc(c, rad, 0.0, TAU, 28, shadow, 4.0, true)
		draw_arc(c, rad, 0.0, TAU, 28, col, 2.0, true)
		draw_circle(c, 2.8, shadow)
		draw_circle(c, 1.8, col)
	elif weapon_id == WeaponData.WeaponId.GRENADE_LAUNCHER:
		# Range ladder + side brackets for arcing grenade launcher
		var half_w: float = 18.0 if is_aiming else 22.0
		var rung_widths: Array[float] = [half_w, half_w * 0.72, half_w * 0.48]
		for i: int in range(rung_widths.size()):
			var y_off: float = float(i) * 10.0
			var rw: float = rung_widths[i]
			var a: Vector2 = c + Vector2(-rw, y_off)
			var b: Vector2 = c + Vector2(rw, y_off)
			draw_line(a, b, shadow, 4.0)
			draw_line(a, b, col, 2.0)
		draw_circle(c, 3.2, shadow)
		draw_circle(c, 2.0, Color(1.0, 0.56, 0.20, 0.98))
		var left_x: float = c.x - half_w - 6.0
		var right_x: float = c.x + half_w + 6.0
		draw_line(Vector2(left_x, c.y - 8.0), Vector2(left_x, c.y + 8.0), shadow, 4.0)
		draw_line(Vector2(left_x, c.y - 8.0), Vector2(left_x, c.y + 8.0), col, 2.0)
		draw_line(Vector2(right_x, c.y - 8.0), Vector2(right_x, c.y + 8.0), shadow, 4.0)
		draw_line(Vector2(right_x, c.y - 8.0), Vector2(right_x, c.y + 8.0), col, 2.0)
	else:
		var gap: float = (5.0 if is_aiming else 9.0) + spread * 460.0
		var line_len: float = 10.0 if is_aiming else 12.0
		var thick: float = 2.4 if is_aiming else 2.1
		var dirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
		for d: Vector2 in dirs:
			var a: Vector2 = c + d * gap
			var b: Vector2 = c + d * (gap + line_len)
			draw_line(a, b, shadow, thick + 2.0)
			draw_line(a, b, col, thick)
		draw_circle(c, 3.0, shadow)
		draw_circle(c, 2.0, col)

	# Hitmarker X flash
	if _hit_timer > 0.0:
		var alpha: float = clampf(_hit_timer / 0.16, 0.0, 1.0)
		var hcol: Color = Color(1.0, 0.80, 0.16, alpha) if _hit_bullseye else Color(1.0, 1.0, 1.0, alpha)
		var inner: float = 6.0
		var outer: float = 19.0 if _hit_bullseye else 14.0
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var dir: Vector2 = Vector2(sx, sy).normalized()
				draw_line(c + dir * inner, c + dir * outer, hcol, 3.2 if _hit_bullseye else 2.4)
