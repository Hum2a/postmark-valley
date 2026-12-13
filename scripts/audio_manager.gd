# AudioManager — every sound is synthesised in code at startup.
# No audio files, nothing downloaded: a bike bell, pickup/delivery chimes,
# UI clicks and a gentle looping music bed of soft chords and plucks.
extends Node
class_name AudioManager

const SETTINGS_PATH: String = "user://settings.json"
const SAMPLE_RATE: int = 22050

var volume: float = 0.8  # 0..1, persisted
var muted: bool = false

var _music_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var wind_amount: float = 0.0  # 0..1, set from bike speed
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	_load_settings()
	_streams["bell"] = _tone([1568.0, 2093.0], 0.55, 0.5, 6.0)
	_streams["pickup"] = _melody([523.25, 659.25], 0.11, 0.4)
	_streams["deliver"] = _melody([659.25, 783.99, 1046.5], 0.13, 0.42)
	_streams["complete"] = _melody([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.16, 0.42)
	_streams["click"] = _tone([880.0], 0.07, 0.25, 18.0)
	_streams["gate"] = _melody([392.0, 523.25, 659.25], 0.18, 0.38)
	_streams["tick"] = _tone([2400.0], 0.03, 0.16, 60.0)
	_streams["thud"] = _tone([90.0, 60.0], 0.18, 0.5, 14.0)
	_streams["music"] = _music_loop()
	_streams["wind"] = _wind_loop()
	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = _streams["wind"]
	_wind_player.volume_db = -80.0
	add_child(_wind_player)
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _streams["music"]
	add_child(_music_player)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_apply_volume()


func set_wind(amount: float) -> void:
	# Wind noise follows speed: silent in the village, a soft rush flat-out.
	wind_amount = clampf(amount, 0.0, 1.0)
	if _wind_player == null:
		return
	if wind_amount > 0.01 and not muted:
		if not _wind_player.playing:
			_wind_player.play()
		_wind_player.volume_db = linear_to_db(maxf(volume * 0.35 * wind_amount, 0.001))
	else:
		_wind_player.volume_db = -80.0


func _wind_loop() -> AudioStreamWAV:
	# Filtered noise, crossfaded so the loop point is inaudible.
	var seconds := 4.0
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for i in count:
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.08)
		var swell := 0.75 + 0.25 * sin(TAU * float(i) / float(count) * 2.0)
		samples[i] = lp * swell * 0.8
	var fade := SAMPLE_RATE / 2
	for i in fade:
		var t := float(i) / float(fade)
		samples[i] = lerpf(samples[count - fade + i], samples[i], t)
	return _wav(samples, true)


func start_music() -> void:
	if not _music_player.playing:
		_music_player.play()


func play(sound_name: String) -> void:
	if muted or not _streams.has(sound_name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.volume_db = linear_to_db(maxf(volume, 0.001))
			p.play()
			return


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	_save_settings()


func set_muted(value: bool) -> void:
	muted = value
	_apply_volume()
	_save_settings()


func toggle_muted() -> bool:
	set_muted(not muted)
	return muted


func _apply_volume() -> void:
	if _music_player:
		_music_player.volume_db = -80.0 if muted else linear_to_db(maxf(volume * 0.45, 0.001))


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		volume = clampf(float(parsed.get("volume", 0.8)), 0.0, 1.0)
		muted = bool(parsed.get("muted", false))


func _save_settings() -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"volume": volume, "muted": muted}))
		file.close()


# --- synthesis ---------------------------------------------------------------

func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


func _tone(freqs: Array, seconds: float, gain: float, decay: float) -> AudioStreamWAV:
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var env := exp(-decay * t)
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * t)
		samples[i] = v / freqs.size() * env * gain
	return _wav(samples)


func _melody(notes: Array, note_seconds: float, gain: float) -> AudioStreamWAV:
	var total := note_seconds * notes.size() + 0.35
	var count := int(total * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for n in notes.size():
		var start := int(n * note_seconds * SAMPLE_RATE)
		var freq := float(notes[n])
		for i in range(start, count):
			var t := float(i - start) / SAMPLE_RATE
			var env := exp(-5.0 * t)
			samples[i] += (sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t)) * env * gain * 0.75
	return _wav(samples)


func _music_loop() -> AudioStreamWAV:
	# 32 seconds: four soft chords (C – Am – F – G) with a sparse plucked
	# melody on top. Slow attack/release pads so the loop point is seamless.
	var seconds := 32.0
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var chords: Array = [
		[130.81, 196.0, 261.63, 329.63],
		[110.0, 164.81, 220.0, 261.63],
		[87.31, 130.81, 174.61, 220.0],
		[98.0, 146.83, 196.0, 246.94],
	]
	var chord_len := seconds / chords.size()
	for c in chords.size():
		var start := int(c * chord_len * SAMPLE_RATE)
		var length := int(chord_len * SAMPLE_RATE)
		for i in length:
			var idx := (start + i) % count
			var t := float(i) / SAMPLE_RATE
			var env := sin(PI * float(i) / float(length))
			env = env * env
			var v := 0.0
			for f in chords[c]:
				v += sin(TAU * float(f) * t) + 0.25 * sin(TAU * float(f) * 2.0 * t)
			samples[idx] += v / chords[c].size() * env * 0.16
	# Plucked melody: pentatonic, one note every 2 seconds, deterministic.
	var scale: Array = [523.25, 587.33, 659.25, 783.99, 880.0, 783.99, 659.25, 587.33]
	var pattern: Array = [0, 2, 4, 2, 5, 4, 2, 1, 0, 2, 3, 2, 4, 6, 4, 2]
	for n in pattern.size():
		var start := int(n * 2.0 * SAMPLE_RATE)
		var freq := float(scale[pattern[n] % scale.size()])
		var length := int(1.8 * SAMPLE_RATE)
		for i in length:
			var idx := (start + i) % count
			var t := float(i) / SAMPLE_RATE
			samples[idx] += sin(TAU * freq * t) * exp(-2.2 * t) * 0.10
	return _wav(samples, true)
