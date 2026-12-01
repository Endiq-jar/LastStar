extends Node
## In-engine procedural RPG fantasy sound effects suite.
## Synthesizes high-fidelity 16-bit PCM WAV audio streams for map interactions,
## parchment scrolls, pins, regional ambiances, spells, waypoints, and UI cues.

const RATE := 22050.0

static var _instance: Node
var _cache: Dictionary = {}
var _player: AudioStreamPlayer


func _ready() -> void:
	name = "RPGAudio"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_instance = self
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.name = "RPGPlayer"
		_player.bus = "Master"
		_player.volume_db = -4.0
		add_child(_player)
	if _cache.is_empty():
		_bake_all_sounds()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _instance == self:
			_instance = null


static func instance() -> Node:
	return _instance


static func play(sound_id: String) -> void:
	if _instance == null:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			var existing := tree.root.get_node_or_null("RPGAudio")
			if existing != null:
				_instance = existing
			else:
				var node := Node.new()
				node.set_script(load("res://scripts/rpg_audio.gd"))
				tree.root.add_child(node)
				_instance = node
	if _instance != null and _instance.has_method("play_sound"):
		_instance.call("play_sound", sound_id)


func play_sound(sound_id: String) -> void:
	if _cache.is_empty():
		_bake_all_sounds()
	if not _cache.has(sound_id):
		return
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.name = "RPGPlayer"
		_player.bus = "Master"
		_player.volume_db = -4.0
		add_child(_player)
	_player.stream = _cache[sound_id]
	_player.play()


func stream(sound_id: String) -> AudioStreamWAV:
	if _cache.is_empty():
		_bake_all_sounds()
	return _cache.get(sound_id, null) as AudioStreamWAV


func _bake_all_sounds() -> void:
	# 1. Map & UI Interactions
	_cache["map_open"] = _synth_scroll_open()
	_cache["map_close"] = _synth_scroll_close()
	_cache["zoom_in"] = _synth_chime([659.25, 880.0, 1174.66], 0.25, 0.35, 6.0)
	_cache["zoom_out"] = _synth_chime([880.0, 659.25, 523.25], 0.25, 0.35, 6.0)
	_cache["pin_drop"] = _synth_pin_drop()
	_cache["marker_click"] = _synth_chime([784.0, 1046.5], 0.18, 0.38, 8.0)
	_cache["filter_toggle"] = _synth_click()
	_cache["player_focus"] = _synth_chime([523.25, 783.99, 1046.5, 1318.5], 0.45, 0.35, 4.0)

	# 2. Regional Biome Fantasy Chimes
	_cache["snow_chime"] = _synth_chime([1046.5, 1318.5, 1567.98, 2093.0], 0.65, 0.32, 3.0)
	_cache["savanna_chime"] = _synth_chime([329.63, 440.0, 554.37, 659.25], 0.60, 0.35, 3.5)
	_cache["valley_chime"] = _synth_chime([440.0, 523.25, 659.25, 880.0], 0.55, 0.35, 3.8)
	_cache["coastal_chime"] = _synth_water_splash()
	_cache["crystal_chime"] = _synth_chime([587.33, 739.99, 880.0, 1174.66], 0.70, 0.34, 2.5)
	_cache["forest_chime"] = _synth_chime([261.63, 392.0, 523.25, 659.25], 0.65, 0.36, 3.2)
	_cache["capital_chime"] = _synth_chime([293.66, 440.0, 587.33, 880.0], 0.65, 0.38, 3.0)
	_cache["fortress_chime"] = _synth_chime([146.83, 220.0, 293.66], 0.80, 0.45, 2.8)
	_cache["twilight_chime"] = _synth_chime([392.0, 466.16, 587.33, 783.99], 0.70, 0.32, 2.5)
	_cache["deep_chime"] = _synth_chime([110.0, 164.81, 220.0, 329.63], 0.90, 0.42, 2.2)
	_cache["starfall_chime"] = _synth_chime([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.85, 0.36, 2.0)
	_cache["evergloom_chime"] = _synth_chime([220.0, 261.63, 329.63, 440.0], 0.75, 0.34, 2.4)
	_cache["aetheris_chime"] = _synth_chime([659.25, 830.61, 987.77, 1318.5], 0.90, 0.35, 2.0)

	# 3. Waterbodies & Landmarks
	_cache["lake_splash"] = _synth_water_splash()
	_cache["waypoint_travel"] = _synth_chime([440.0, 554.37, 659.25, 880.0, 1108.73], 0.85, 0.38, 2.5)
	_cache["hollow_rune"] = _synth_chime([174.61, 261.63, 349.23], 0.75, 0.40, 2.2)


func _synth_chime(freqs: Array, duration: float, amp: float, decay_rate: float) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / RATE
		var env := exp(-t * decay_rate)
		var s := 0.0
		for k in range(freqs.size()):
			var f: float = freqs[k]
			s += sin(TAU * f * t) * (0.6 / (1.0 + float(k) * 0.4))
		s = clampf(s * amp * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	return wav


func _synth_scroll_open() -> AudioStreamWAV:
	var duration := 0.38
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in range(n):
		var t := float(i) / RATE
		var rustle := rng.randf_range(-1.0, 1.0) * exp(-t * 12.0) * 0.28
		var tone := (sin(TAU * 520.0 * t) + sin(TAU * 780.0 * t)) * exp(-t * 5.0) * 0.16
		var s := clampf(rustle + tone, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	return wav


func _synth_scroll_close() -> AudioStreamWAV:
	var duration := 0.28
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 54321
	for i in range(n):
		var t := float(i) / RATE
		var rustle := rng.randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.32
		var thud := sin(TAU * 180.0 * t) * exp(-t * 15.0) * 0.24
		var s := clampf(rustle + thud, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	return wav


func _synth_pin_drop() -> AudioStreamWAV:
	var duration := 0.22
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / RATE
		var click := sin(TAU * 1200.0 * t) * exp(-t * 35.0) * 0.40
		var knock := sin(TAU * 340.0 * t) * exp(-t * 22.0) * 0.35
		var s := clampf(click + knock, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	return wav


func _synth_click() -> AudioStreamWAV:
	var duration := 0.08
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / RATE
		var s := sin(TAU * 1400.0 * t) * exp(-t * 50.0) * 0.35
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	return wav


func _synth_water_splash() -> AudioStreamWAV:
	var duration := 0.45
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 98765
	for i in range(n):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0) * exp(-t * 8.0) * 0.35
		var drop1 := sin(TAU * (600.0 + t * 400.0) * t) * exp(-t * 12.0) * 0.25
		var drop2 := sin(TAU * (900.0 - t * 300.0) * t) * exp(-t * 15.0) * 0.20
		var s := clampf(noise + drop1 + drop2, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	return wav
