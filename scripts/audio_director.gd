extends Node3D
## Procedural ambience + one-shot SFX. Pre-bakes a seamless looping wind+bird
## buffer and cached chime/hit WAVs once at _ready() so zero CPU or heap work
## happens in _process() or during combat.

const RATE := 22050.0
const AMBIENCE_SECONDS := 12.0

var _wind: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _ui_chime_wav: AudioStreamWAV
var _switch_wav: AudioStreamWAV
var _waypoint_wav: AudioStreamWAV
var _hit_wav: AudioStreamWAV
var _sensor_wav: AudioStreamWAV
var _reaction_wav: AudioStreamWAV


func _ready() -> void:
	add_to_group("ambience")
	set_process(false)

	_wind = AudioStreamPlayer.new()
	_wind.name = "Wind"
	_wind.bus = "Ambience"
	_wind.volume_db = -17.0
	_wind.stream = _bake_ambience_loop()
	add_child(_wind)
	_wind.play()

	_sfx = AudioStreamPlayer.new()
	_sfx.name = "SFX"
	_sfx.bus = "SFX"
	_sfx.volume_db = -6.0
	add_child(_sfx)

	_ui_chime_wav = _chime([880.0, 1320.0], 0.18, 0.30)
	_switch_wav = _chime([660.0, 990.0, 1320.0], 0.26, 0.26)
	_waypoint_wav = _chime([523.0, 659.0, 784.0, 1046.0], 0.9, 0.32)
	_hit_wav = _noise_burst(0.08, 0.35)
	_sensor_wav = _chime([392.0, 523.25, 659.25, 1046.5], 0.65, 0.26)
	_reaction_wav = _chime([587.33, 739.99, 880.0, 1174.66], 0.42, 0.30)


func _bake_ambience_loop() -> AudioStreamWAV:
	var n := int(RATE * AMBIENCE_SECONDS)
	var fade := int(RATE * 1.0)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44221
	var noise_a := 0.0
	var noise_b := 0.0
	for i in range(n + fade):
		noise_a = lerpf(noise_a, rng.randf_range(-1.0, 1.0), 0.06)
		noise_b = lerpf(noise_b, rng.randf_range(-1.0, 1.0), 0.02)
		var phase := float(i) / RATE
		var gust := sin(phase * 0.24) * 0.35 + sin(phase * 0.071) * 0.3 + sin(phase * 0.6) * 0.12
		var wind := (noise_a * 0.65 + noise_b * 0.35) * (0.16 + gust * 0.12)
		var bird := 0.0
		var t := fmod(phase * 0.17, 1.0)
		if t < 0.02:
			bird = sin(phase * TAU * 1750.0) * exp(-t * 80.0) * 0.045
		var t2 := fmod(phase * 0.09 + 0.35, 1.0)
		if t2 < 0.012:
			bird += sin(phase * TAU * 2250.0) * exp(-t2 * 95.0) * 0.032
		raw[i] = clampf(wind + bird, -0.6, 0.6)

	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var s := raw[i]
		if i < fade:
			var w := float(i) / float(fade)
			s = lerpf(raw[n + i], s, w)
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(RATE)
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = n
	stream.data = data
	return stream


func play_ui_chime() -> void:
	_sfx.stream = _ui_chime_wav
	_sfx.play()


func play_switch() -> void:
	_sfx.stream = _switch_wav
	_sfx.play()


func play_waypoint() -> void:
	_sfx.stream = _waypoint_wav
	_sfx.play()


func play_hit() -> void:
	_sfx.stream = _hit_wav
	_sfx.play()


func play_sensor_ping() -> void:
	_sfx.stream = _sensor_wav
	_sfx.play()


func play_reaction() -> void:
	_sfx.stream = _reaction_wav
	_sfx.play()


func _chime(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / RATE
		var env := exp(-t * (4.0 / maxf(duration, 0.01)))
		var s := 0.0
		for k in range(freqs.size()):
			var f: float = freqs[k]
			s += sin(TAU * f * t) * (0.5 / (1.0 + float(k)))
		s = clampf(s * amp * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(RATE)
	stream.stereo = false
	stream.data = data
	return stream


func _noise_burst(duration: float, amp: float) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / RATE
		var env := exp(-t * 40.0)
		var s := clampf(randf_range(-1.0, 1.0) * amp * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(RATE)
	stream.stereo = false
	stream.data = data
	return stream
