extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 10

var muted := false

var _players: Array[AudioStreamPlayer] = []
var _pool_idx := 0

var _wav_gunshot: AudioStreamWAV
var _wav_hit: AudioStreamWAV
var _wav_bullseye: AudioStreamWAV
var _wav_reload: AudioStreamWAV
var _wav_empty: AudioStreamWAV
var _wav_jump: AudioStreamWAV
var _wav_beep: AudioStreamWAV


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_wav_gunshot = _make_gunshot()
	_wav_hit = _make_hit_ping(680.0, 1020.0, 0.14)
	_wav_bullseye = _make_hit_ping(1180.0, 1760.0, 0.24)
	_wav_reload = _make_reload()
	_wav_empty = _make_click(0.05, 920.0)
	_wav_jump = _make_jump()
	_wav_beep = _make_beep(880.0, 0.08)


func _play_stream(stream: AudioStreamWAV, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if muted or stream == null:
		return
	var p := _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


func play_gunshot() -> void:
	_play_stream(_wav_gunshot, -4.0, randf_range(0.94, 1.07))


func play_hit(is_bullseye: bool = false, is_moving: bool = false) -> void:
	if is_bullseye:
		_play_stream(_wav_bullseye, -3.0, randf_range(0.98, 1.06))
	else:
		var pitch := 1.15 if is_moving else 1.0
		_play_stream(_wav_hit, -4.5, pitch * randf_range(0.96, 1.04))


func play_reload() -> void:
	_play_stream(_wav_reload, -5.0, 1.0)


func play_empty() -> void:
	_play_stream(_wav_empty, -7.0, randf_range(0.95, 1.05))


func play_jump() -> void:
	_play_stream(_wav_jump, -10.0, randf_range(0.95, 1.05))


func play_beep() -> void:
	_play_stream(_wav_beep, -9.0, 1.0)


func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampf(samples[i], -1.0, 1.0)
		var v := int(round(s * 32767.0))
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_gunshot() -> AudioStreamWAV:
	var dur := 0.22
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env_crack := exp(-t * 36.0)
		var env_body := exp(-t * 16.0)
		var noise := randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.35)
		var punch := sin(TAU * lerpf(165.0, 48.0, minf(t / 0.12, 1.0)) * t) * exp(-t * 24.0)
		var tail := lp * exp(-t * 9.5) * 0.35
		buf[i] = clampf(noise * env_crack * 0.85 + punch * 0.9 + tail * env_body, -1.0, 1.0)
	return _to_wav(buf)


func _make_hit_ping(freq_a: float, freq_b: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * (14.0 / maxf(dur, 0.08)))
		var tone := sin(TAU * freq_a * t) * 0.55 + sin(TAU * freq_b * t) * 0.35
		var tick := randf_range(-1.0, 1.0) * exp(-t * 95.0) * 0.45
		buf[i] = clampf((tone * env + tick) * 0.85, -1.0, 1.0)
	return _to_wav(buf)


func _make_reload() -> AudioStreamWAV:
	var dur := 0.36
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		if t < 0.07:
			s += (randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 520.0 * t) * 0.5) * exp(-t * 55.0)
		if t > 0.14 and t < 0.22:
			var t2 := t - 0.14
			s += (randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 780.0 * t2) * 0.6) * exp(-t2 * 60.0)
		if t > 0.25:
			var t3 := t - 0.25
			s += (randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 1120.0 * t3) * 0.45) * exp(-t3 * 70.0)
		buf[i] = clampf(s * 0.8, -1.0, 1.0)
	return _to_wav(buf)


func _make_click(dur: float, freq: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 90.0)
		buf[i] = (sin(TAU * freq * t) * 0.5 + randf_range(-1.0, 1.0) * 0.5) * env
	return _to_wav(buf)


func _make_jump() -> AudioStreamWAV:
	var dur := 0.14
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var f := lerpf(90.0, 175.0, t / dur)
		buf[i] = sin(TAU * f * t) * exp(-t * 20.0) * 0.6
	return _to_wav(buf)


func _make_beep(freq: float, dur: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0))
		buf[i] = sin(TAU * freq * t) * env * 0.65
	return _to_wav(buf)
