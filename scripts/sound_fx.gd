extends Node

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 16

var muted: bool = false

var _players: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _music_player: AudioStreamPlayer
var _music_tween: Tween = null
var _music_base_db: float = -10.0

var _wav_lobby_music: AudioStreamWAV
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
var _wav_step_concrete: AudioStreamWAV
var _wav_step_sand: AudioStreamWAV
var _wav_step_crouch: AudioStreamWAV


func _ready() -> void:
	for i: int in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	_music_player.volume_db = _music_base_db
	add_child(_music_player)

	_wav_lobby_music = _make_lobby_ambient_loop()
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
	_wav_step_concrete = _make_footstep(false, false)
	_wav_step_sand = _make_footstep(true, false)
	_wav_step_crouch = _make_footstep(false, true)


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


func play_lobby_music() -> void:
	if _music_player == null or _wav_lobby_music == null:
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if _music_player.stream != _wav_lobby_music:
		_music_player.stream = _wav_lobby_music
	_music_player.volume_db = -32.0
	if not _music_player.playing:
		_music_player.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", _music_base_db, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_music_player.stream_paused = muted


func fade_out_lobby_music(duration: float = 0.65) -> void:
	if _music_player == null or not _music_player.playing:
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -42.0, maxf(duration, 0.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_music_tween.tween_callback(_stop_lobby_music_immediate)


func _stop_lobby_music_immediate() -> void:
	if _music_player != null:
		_music_player.stop()


func set_muted(value: bool) -> void:
	muted = value
	if _music_player != null:
		_music_player.stream_paused = value


func play_footstep(is_concrete: bool, is_sprinting: bool, is_crouching: bool) -> void:
	if is_crouching:
		_play_stream(_wav_step_crouch, -15.0, randf_range(0.86, 1.04))
		return
	var vol_db: float = -6.0 if is_sprinting else -9.8
	var pitch: float = randf_range(1.04, 1.18) if is_sprinting else randf_range(0.90, 1.08)
	if is_concrete:
		_play_stream(_wav_step_concrete, vol_db, pitch)
	else:
		_play_stream(_wav_step_sand, vol_db + 0.5, pitch)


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
		pitch = 1.22
	elif weapon_id == WeaponData.WeaponId.SNIPER_RIFLE:
		pitch = 0.84
	elif weapon_id == WeaponData.WeaponId.GRENADE_LAUNCHER:
		pitch = 0.78
	elif weapon_id == WeaponData.WeaponId.SHOTGUN:
		pitch = 0.90
	_play_stream(_wav_reload, -4.0, pitch)


func play_weapon_switch() -> void:
	_play_stream(_wav_switch, -5.0, randf_range(0.96, 1.06))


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


func _to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n: int = samples.size()
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 2)
	for i: int in range(n):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var v: int = int(round(s * 32767.0))
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


func _make_lobby_ambient_loop() -> AudioStreamWAV:
	# 8-second seamlessly looping tactical atmospheric pad (integer cycles -> click-free wrap)
	var dur: float = 8.0
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var phase_loop: float = t / dur
		# Warm D-minor tactical ambient chord bed with integer loop harmonics
		var bass: float = sin(TAU * 55.0 * t) * 0.24 + sin(TAU * 110.0 * t) * 0.12
		var pad_a: float = sin(TAU * 146.75 * t) * (0.10 + 0.05 * sin(TAU * 1.0 * phase_loop))
		var pad_b: float = sin(TAU * 174.5 * t) * (0.08 + 0.04 * cos(TAU * 2.0 * phase_loop))
		var pad_c: float = sin(TAU * 220.0 * t) * (0.07 + 0.04 * sin(TAU * 1.0 * phase_loop + 1.2))
		var pulse_env: float = pow(0.5 + 0.5 * sin(TAU * 4.0 * phase_loop - PI * 0.5), 4.0)
		var sub_pulse: float = sin(TAU * 73.375 * t) * pulse_env * 0.16
		var shimmer: float = sin(TAU * 329.625 * t) * (0.025 * (0.5 + 0.5 * sin(TAU * 3.0 * phase_loop)))
		# Gentle filtered wind air texture
		var air: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, air, 0.035)
		var sample: float = (bass + pad_a + pad_b + pad_c + sub_pulse + shimmer + lp * 0.28) * 0.62
		buf[i] = clampf(sample, -1.0, 1.0)
	return _to_wav(buf, true)


func _make_footstep(is_sand: bool, is_crouch: bool) -> AudioStreamWAV:
	var dur: float = 0.13 if is_sand else 0.10
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = randf_range(-1.0, 1.0)
		if is_sand:
			lp = lerpf(lp, noise, 0.30)
			var grit_env: float = sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 14.0)
			var thud_s: float = sin(TAU * lerpf(98.0, 42.0, minf(t / 0.055, 1.0)) * t) * exp(-t * 34.0) * 0.42
			buf[i] = clampf(thud_s + lp * grit_env * 0.72, -1.0, 1.0)
		elif is_crouch:
			lp = lerpf(lp, noise, 0.18)
			var soft_env: float = exp(-t * 28.0)
			var soft_thud: float = sin(TAU * lerpf(85.0, 44.0, minf(t / 0.05, 1.0)) * t) * exp(-t * 38.0) * 0.32
			buf[i] = clampf(soft_thud + lp * soft_env * 0.36, -1.0, 1.0)
		else:
			lp = lerpf(lp, noise, 0.42)
			var heel: float = sin(TAU * lerpf(140.0, 52.0, minf(t / 0.038, 1.0)) * t) * exp(-t * 42.0) * 0.72
			var slap: float = lp * exp(-t * 46.0) * 0.56
			var toe: float = sin(TAU * 92.0 * maxf(t - 0.032, 0.0)) * exp(-maxf(t - 0.032, 0.0) * 52.0) * (0.28 if t > 0.032 else 0.0)
			buf[i] = clampf(heel + slap + toe, -1.0, 1.0)
	return _to_wav(buf)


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
	# Crisp metallic holster/equip double-clack
	var dur: float = 0.17
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		if t < 0.055:
			s += (randf_range(-1.0, 1.0) * 0.40 + sin(TAU * 480.0 * t) * 0.60) * exp(-t * 82.0)
		elif t > 0.065:
			var t2: float = t - 0.065
			s += (randf_range(-1.0, 1.0) * 0.50 + sin(TAU * 1020.0 * t2) * 0.45 + sin(TAU * 1840.0 * t2) * 0.25) * exp(-t2 * 76.0)
		buf[i] = clampf(s * 0.78, -1.0, 1.0)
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
	# 3-stage mechanical reload: mag release -> mag insert slide -> bolt lock clack
	var dur: float = 0.46
	var n: int = int(SAMPLE_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		var noise: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.35)
		if t < 0.08:
			s += (noise * 0.45 + sin(TAU * 520.0 * t) * 0.55) * exp(-t * 58.0)
		if t > 0.14 and t < 0.25:
			var t2: float = t - 0.14
			s += (lp * 0.55 + sin(TAU * 820.0 * t2) * 0.50) * exp(-t2 * 44.0)
		if t > 0.29:
			var t3: float = t - 0.29
			s += (noise * 0.60 + sin(TAU * 1240.0 * t3) * 0.45 + sin(TAU * 620.0 * t3) * 0.35) * exp(-t3 * 52.0)
		buf[i] = clampf(s * 0.84, -1.0, 1.0)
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
