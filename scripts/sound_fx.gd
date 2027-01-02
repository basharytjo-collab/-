extends Node

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 14

var muted: bool = false

var _players: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0

var _wav_ar: AudioStreamWAV
var _wav_sniper: AudioStreamWAV
var _wav_shotgun: AudioStreamWAV
var _wav_pistol: AudioStreamWAV
var _wav_launcher: AudioStreamWAV
var _wav_hit: AudioStreamWAV
var _wav_bullseye: AudioStreamWAV
var _wav_reload: AudioStreamWAV
var _wav_switch: AudioStreamWAV
var _wav_empty: AudioStreamWAV
var _wav_jump: AudioStreamWAV
var _wav_beep: AudioStreamWAV
var _wav_pickup: AudioStreamWAV
var _wav_pin: AudioStreamWAV
var _wav_throw: AudioStreamWAV
var _wav_bounce: AudioStreamWAV
var _wav_explosion: AudioStreamWAV
var _wav_smoke: AudioStreamWAV


func _ready() -> void:
	for i: int in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_wav_ar = _make_gunshot(0.22, 165.0, 48.0, 36.0, 0.35, 0.90)
	_wav_sniper = _make_gunshot(0.46, 130.0, 32.0, 18.0, 0.55, 1.15)
	_wav_shotgun = _make_gunshot(0.36, 110.0, 36.0, 22.0, 0.65, 1.12)
	_wav_pistol = _make_gunshot(0.16, 220.0, 75.0, 48.0, 0.25, 0.72)
	_wav_launcher = _make_launcher_thump()
	_wav_hit = _make_hit_ping(680.0, 1020.0, 0.14)
	_wav_bullseye = _make_hit_ping(1180.0, 1760.0, 0.24)
	_wav_reload = _make_reload()
	_wav_switch = _make_switch()
	_wav_empty = _make_click(0.05, 920.0)
	_wav_jump = _make_jump()
	_wav_beep = _make_beep(880.0, 0.08)
	_wav_pickup = _make_pickup()
	_wav_pin = _make_click(0.08, 1680.0)
	_wav_throw = _make_whoosh(0.22)
	_wav_bounce = _make_click(0.06, 540.0)
	_wav_explosion = _make_explosion()
	_wav_smoke = _make_smoke_hiss()


func _play_stream(stream: AudioStreamWAV, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if muted or stream == null or _players.is_empty():
		return
	var chosen: AudioStreamPlayer = null
	for i: int in range(POOL_SIZE):
		var idx: int = (_pool_idx + i) % POOL_SIZE
		if not _players[idx].playing:
			chosen = _players[idx]
			_pool_idx = (idx + 1) % POOL_SIZE
			break
	if chosen == null:
		chosen = _players[_pool_idx]
		_pool_idx = (_pool_idx + 1) % POOL_SIZE
	chosen.stream = stream
	chosen.volume_db = volume_db
	chosen.pitch_scale = pitch_scale
	chosen.play()


func play_gunshot() -> void:
	play_weapon_shot(WeaponData.WeaponId.ASSAULT_RIFLE)


func play_weapon_shot(weapon_id: int) -> void:
	match weapon_id:
		WeaponData.WeaponId.SNIPER_RIFLE:
			_play_stream(_wav_sniper, -1.5, randf_range(0.96, 1.03))
		WeaponData.WeaponId.SHOTGUN:
			_play_stream(_wav_shotgun, -2.0, randf_range(0.94, 1.04))
		WeaponData.WeaponId.PISTOL:
			_play_stream(_wav_pistol, -4.5, randf_range(0.95, 1.08))
		WeaponData.WeaponId.GRENADE_LAUNCHER:
			_play_stream(_wav_launcher, -1.0, randf_range(0.95, 1.05))
		_:
			_play_stream(_wav_ar, -4.0, randf_range(0.94, 1.07))


func play_hit(is_bullseye: bool = false, is_moving: bool = false) -> void:
	if is_bullseye:
		_play_stream(_wav_bullseye, -3.0, randf_range(0.98, 1.06))
	else:
		var pitch: float = 1.15 if is_moving else 1.0
		_play_stream(_wav_hit, -4.5, pitch * randf_range(0.96, 1.04))


func play_reload(weapon_id: int = 0) -> void:
	var pitch: float = 1.0
	if weapon_id == WeaponData.WeaponId.PISTOL:
		pitch = 1.18
	elif weapon_id == WeaponData.WeaponId.SNIPER_RIFLE:
		pitch = 0.85
	elif weapon_id == WeaponData.WeaponId.GRENADE_LAUNCHER:
		pitch = 0.80
	_play_stream(_wav_reload, -5.0, pitch)


func play_weapon_switch() -> void:
	_play_stream(_wav_switch, -6.5, randf_range(0.95, 1.05))


func play_pickup() -> void:
	_play_stream(_wav_pickup, -5.5, 1.0)


func play_grenade_pin() -> void:
	_play_stream(_wav_pin, -5.5, randf_range(0.96, 1.06))


func play_grenade_throw() -> void:
	_play_stream(_wav_throw, -6.0, randf_range(0.92, 1.08))


func play_grenade_bounce() -> void:
	_play_stream(_wav_bounce, -7.5, randf_range(0.88, 1.18))


func play_explosion() -> void:
	_play_stream(_wav_explosion, -0.5, randf_range(0.94, 1.04))


func play_smoke_hiss() -> void:
	_play_stream(_wav_smoke, -6.0, randf_range(0.95, 1.05))


func play_empty() -> void:
	_play_stream(_wav_empty, -7.0, randf_range(0.95, 1.05))


func play_jump() -> void:
	_play_stream(_wav_jump, -10.0, randf_range(0.95, 1.05))


func play_beep() -> void:
	_play_stream(_wav_beep, -9.0, 1.0)


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var v: int = int(round(s * 32767.0))
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_gunshot(dur: float, f_start: float, f_end: float, crack_decay: float, lp_mix: float, punch_amp: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env_crack: float = exp(-t * crack_decay)
		var env_body: float = exp(-t * (12.0 if dur > 0.3 else 16.0))
		var noise: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, lp_mix)
		var punch: float = sin(TAU * lerpf(f_start, f_end, minf(t / 0.14, 1.0)) * t) * exp(-t * 18.0)
		var tail: float = lp * exp(-t * (5.2 if dur > 0.3 else 9.5)) * 0.42
		buf[i] = clampf(noise * env_crack * 0.85 + punch * punch_amp + tail * env_body, -1.0, 1.0)
	return _to_wav(buf)


func _make_launcher_thump() -> AudioStreamWAV:
	var dur: float = 0.34
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var freq: float = lerpf(118.0, 38.0, minf(t / 0.16, 1.0))
		var thump: float = sin(TAU * freq * t) * exp(-t * 13.0) * 1.15
		var noise: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.22)
		var puff: float = lp * exp(-t * 9.5) * 0.72
		var pop: float = noise * exp(-t * 62.0) * 0.42
		buf[i] = clampf(thump + puff + pop, -1.0, 1.0)
	return _to_wav(buf)


func _make_explosion() -> AudioStreamWAV:
	var dur: float = 0.95
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.14)
		lp2 = lerpf(lp2, lp, 0.25)
		var sub: float = sin(TAU * lerpf(85.0, 24.0, minf(t / 0.45, 1.0)) * t) * exp(-t * 5.0)
		var blast: float = noise * exp(-t * 14.0) * 0.72
		var rumble: float = lp2 * exp(-t * 2.8) * 1.45
		buf[i] = clampf(sub * 0.9 + blast + rumble, -1.0, 1.0)
	return _to_wav(buf)


func _make_smoke_hiss() -> AudioStreamWAV:
	var dur: float = 0.9
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var prev: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(t / 0.08, 1.0) * exp(-maxf(t - 0.15, 0.0) * 2.1)
		var white: float = randf_range(-1.0, 1.0)
		var hp: float = white - prev * 0.7
		prev = white
		buf[i] = clampf(hp * env * 0.42, -1.0, 1.0)
	return _to_wav(buf)


func _make_whoosh(dur: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / dur, 0.0, 1.0))
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.08, 0.35, t / dur))
		buf[i] = clampf(lp * env * 0.7, -1.0, 1.0)
	return _to_wav(buf)


func _make_switch() -> AudioStreamWAV:
	var dur: float = 0.14
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		if t < 0.05:
			s += (randf_range(-1.0, 1.0) * 0.35 + sin(TAU * 420.0 * t) * 0.65) * exp(-t * 75.0)
		elif t > 0.06:
			var t2: float = t - 0.06
			s += (randf_range(-1.0, 1.0) * 0.45 + sin(TAU * 760.0 * t2) * 0.55) * exp(-t2 * 70.0)
		buf[i] = clampf(s * 0.7, -1.0, 1.0)
	return _to_wav(buf)


func _make_pickup() -> AudioStreamWAV:
	var dur: float = 0.18
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var f: float = 640.0 if t < 0.08 else 960.0
		var env: float = sin(PI * clampf(fmod(t, 0.09) / 0.09, 0.0, 1.0))
		buf[i] = sin(TAU * f * t) * env * 0.55
	return _to_wav(buf)


func _make_hit_ping(freq_a: float, freq_b: float, dur: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * (14.0 / maxf(dur, 0.08)))
		var tone: float = sin(TAU * freq_a * t) * 0.55 + sin(TAU * freq_b * t) * 0.35
		var tick: float = randf_range(-1.0, 1.0) * exp(-t * 95.0) * 0.45
		buf[i] = clampf((tone * env + tick) * 0.85, -1.0, 1.0)
	return _to_wav(buf)


func _make_reload() -> AudioStreamWAV:
	var dur: float = 0.36
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		if t < 0.07:
			s += (randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 520.0 * t) * 0.5) * exp(-t * 55.0)
		if t > 0.14 and t < 0.22:
			var t2: float = t - 0.14
			s += (randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 780.0 * t2) * 0.6) * exp(-t2 * 60.0)
		if t > 0.25:
			var t3: float = t - 0.25
			s += (randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 1120.0 * t3) * 0.45) * exp(-t3 * 70.0)
		buf[i] = clampf(s * 0.8, -1.0, 1.0)
	return _to_wav(buf)


func _make_click(dur: float, freq: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 90.0)
		buf[i] = (sin(TAU * freq * t) * 0.5 + randf_range(-1.0, 1.0) * 0.5) * env
	return _to_wav(buf)


func _make_jump() -> AudioStreamWAV:
	var dur: float = 0.14
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var f: float = lerpf(90.0, 175.0, t / dur)
		buf[i] = sin(TAU * f * t) * exp(-t * 20.0) * 0.6
	return _to_wav(buf)


func _make_beep(freq: float, dur: float) -> AudioStreamWAV:
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(t / dur, 0.0, 1.0))
		buf[i] = sin(TAU * freq * t) * env * 0.65
	return _to_wav(buf)
