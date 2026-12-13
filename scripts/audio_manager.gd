# AudioManager — every sound is synthesised in code at startup.
# No audio files, nothing downloaded: a bike bell, pickup/delivery chimes,
# UI clicks and a gentle looping music bed of soft chords and plucks.
extends Node
class_name AudioManager

const SETTINGS_PATH: String = "user://settings.json"
const SAMPLE_RATE: int = 22050

var volume: float = 0.8  # legacy master 0..1, persisted
var muted: bool = false
const BUS_NAMES: Array[String] = ["Master", "Music", "SFX", "Ambience", "UI", "Voice"]
const BUS_DEFAULTS: Dictionary = {"Master": 0.8, "Music": 0.55, "SFX": 0.9,
	"Ambience": 0.7, "UI": 0.8, "Voice": 0.9}
# Which bus each named sound belongs on.
const SOUND_BUS: Dictionary = {"bell": "SFX", "pickup": "SFX", "deliver": "UI",
	"complete": "UI", "click": "UI", "gate": "SFX", "thud": "SFX", "music": "Music"}
var bus_volumes: Dictionary = BUS_DEFAULTS.duplicate()
var _ui_players: Array[AudioStreamPlayer] = []
var _voice_players: Array[AudioStreamPlayer] = []

var _music_player: AudioStreamPlayer
var _music_player_b: AudioStreamPlayer
var _music_tween: Tween
var _night_amount: float = 0.0
var _music_filter: AudioEffectLowPassFilter
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	_ensure_buses()
	_load_settings()
	_streams["bell"] = _tone([1568.0, 2093.0], 0.55, 0.5, 6.0)
	_streams["pickup"] = _melody([523.25, 659.25], 0.11, 0.4)
	_streams["deliver"] = _melody([659.25, 783.99, 1046.5], 0.13, 0.42)
	_streams["complete"] = _melody([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.16, 0.42)
	_streams["click"] = _tone([880.0], 0.07, 0.25, 18.0)
	_streams["gate"] = _melody([392.0, 523.25, 659.25], 0.18, 0.38)
	_streams["thud"] = _tone([90.0, 60.0], 0.18, 0.5, 14.0)
	_streams["music"] = music_stream("title")
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _streams["music"]
	_music_player.bus = "Music"
	add_child(_music_player)
	_music_player_b = AudioStreamPlayer.new()
	_music_player_b.bus = "Music"
	_music_player_b.volume_db = -80.0
	add_child(_music_player_b)
	_ensure_music_filter()
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)
	for i in 4:
		var ui_p := AudioStreamPlayer.new()
		ui_p.bus = "UI"
		add_child(ui_p)
		_ui_players.append(ui_p)
		var voice_p := AudioStreamPlayer.new()
		voice_p.bus = "Voice"
		add_child(voice_p)
		_voice_players.append(voice_p)
	_apply_volume()


# --- music themes (#47) -------------------------------------------------------
# Original synthesized loops, one per season plus title. Generated lazily
# (first use) and cached, so startup only pays for the title theme.
const MUSIC_THEMES: Dictionary = {
	"title": {"chords": [[130.81, 196.0, 261.63], [110.0, 164.81, 220.0],
		[87.31, 130.81, 174.61], [98.0, 146.83, 196.0]],
		"scale": [523.25, 587.33, 659.25, 783.99, 880.0],
		"pattern": [0, 2, 4, 2, 3, 4, 2, 1], "pluck": 1.5, "gain": 0.15},
	"spring": {"chords": [[146.83, 220.0, 293.66], [123.47, 185.0, 246.94],
		[98.0, 146.83, 196.0], [110.0, 164.81, 220.0]],
		"scale": [587.33, 659.25, 739.99, 880.0, 987.77],
		"pattern": [0, 2, 3, 4, 3, 2, 1, 2], "pluck": 1.5, "gain": 0.14},
	"summer": {"chords": [[164.81, 246.94, 329.63], [130.81, 196.0, 261.63],
		[110.0, 164.81, 220.0], [146.83, 220.0, 293.66]],
		"scale": [659.25, 783.99, 880.0, 987.77, 1174.66],
		"pattern": [4, 3, 2, 3, 4, 2, 1, 0], "pluck": 1.25, "gain": 0.14},
	"autumn": {"chords": [[110.0, 164.81, 220.0], [87.31, 130.81, 174.61],
		[98.0, 146.83, 196.0], [82.41, 123.47, 164.81]],
		"scale": [440.0, 523.25, 587.33, 659.25, 783.99],
		"pattern": [2, 1, 0, 1, 2, 3, 2, 1], "pluck": 2.0, "gain": 0.15},
	"winter": {"chords": [[98.0, 146.83, 196.0], [73.42, 110.0, 146.83],
		[87.31, 130.81, 174.61], [82.41, 123.47, 164.81]],
		"scale": [392.0, 440.0, 523.25, 587.33, 659.25],
		"pattern": [0, 1, 2, 1, 0, -1, 0, 1], "pluck": 2.0, "gain": 0.13},
}
var current_music_theme: String = "title"
var _music_cache: Dictionary = {}


func music_theme_names() -> Array:
	return MUSIC_THEMES.keys()


func music_stream(theme_name: String) -> AudioStreamWAV:
	if not MUSIC_THEMES.has(theme_name):
		theme_name = "title"
	if not _music_cache.has(theme_name):
		_music_cache[theme_name] = _music_loop(MUSIC_THEMES[theme_name])
	return _music_cache[theme_name]


func set_music_theme(theme_name: String) -> void:
	if theme_name == current_music_theme and _music_player \
			and _music_player.stream == music_stream(theme_name):
		return
	current_music_theme = theme_name if MUSIC_THEMES.has(theme_name) else "title"
	if _music_player == null:
		return
	_streams["music"] = music_stream(current_music_theme)
	if not _music_player.playing and not _music_player_b.playing:
		_music_player.stream = _streams["music"]
		return
	# Crossfade: fade the idle player in, the current one out, then swap.
	var incoming := _music_player_b
	var outgoing := _music_player
	incoming.stream = _streams["music"]
	incoming.volume_db = -80.0
	incoming.play()
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", _music_level_db(), 2.5)
	_music_tween.tween_property(outgoing, "volume_db", -80.0, 2.5)
	_music_tween.chain().tween_callback(outgoing.stop)
	_music_player = incoming
	_music_player_b = outgoing


func _music_level_db() -> float:
	return lerpf(0.0, -7.0, _night_amount)


func _ensure_music_filter() -> void:
	var idx := AudioServer.get_bus_index("Music")
	if idx < 0:
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLowPassFilter:
			_music_filter = AudioServer.get_bus_effect(idx, i)
			return
	_music_filter = AudioEffectLowPassFilter.new()
	_music_filter.cutoff_hz = 6500.0
	AudioServer.add_bus_effect(idx, _music_filter)


func set_daypart(hour: float) -> void:
	# 0 = full day, 1 = deep night; smooth shoulders at dawn/dusk.
	var night := 0.0
	if hour < 5.5 or hour >= 20.0:
		night = 1.0
	elif hour < 7.5:
		night = 1.0 - (hour - 5.5) / 2.0
	elif hour >= 17.5:
		night = (hour - 17.5) / 2.5
	if absf(night - _night_amount) < 0.01:
		return
	_night_amount = clampf(night, 0.0, 1.0)
	if _music_filter:
		_music_filter.cutoff_hz = lerpf(6500.0, 1600.0, _night_amount)
	if _music_player and _music_player.playing:
		_music_player.volume_db = _music_level_db()


func start_music() -> void:
	if not _music_player.playing:
		_music_player.volume_db = _music_level_db()
		_music_player.play()


func play(sound_name: String) -> void:
	if muted or not _streams.has(sound_name):
		return
	var bus_name: String = SOUND_BUS.get(sound_name, "SFX")
	var pool: Array = _ui_players if bus_name == "UI" else \
		(_voice_players if bus_name == "Voice" else _sfx_players)
	for p in pool:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.bus = bus_name
			p.volume_db = 0.0
			p.play()
			return


func _ensure_buses() -> void:
	# The committed layout normally provides these; create any missing bus
	# at runtime too so a stripped layout can never silence the game.
	for bus_name in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func bus_index(bus_name: String) -> int:
	return AudioServer.get_bus_index(bus_name)


func set_bus_volume(bus_name: String, value: float) -> void:
	if not BUS_NAMES.has(bus_name):
		return
	bus_volumes[bus_name] = clampf(value, 0.0, 1.0)
	if bus_name == "Master":
		volume = bus_volumes[bus_name]
	_apply_volume()
	_save_settings()


func get_bus_volume(bus_name: String) -> float:
	return float(bus_volumes.get(bus_name, BUS_DEFAULTS.get(bus_name, 0.8)))


func set_volume(value: float) -> void:
	set_bus_volume("Master", value)


func set_muted(value: bool) -> void:
	muted = value
	_apply_volume()
	_save_settings()


func toggle_muted() -> bool:
	set_muted(not muted)
	return muted


func _apply_volume() -> void:
	for bus_name in BUS_NAMES:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx,
				linear_to_db(maxf(get_bus_volume(bus_name), 0.001)))
			AudioServer.set_bus_mute(idx, muted and bus_name == "Master")
	if _music_player:
		_music_player.volume_db = 0.0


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
		bus_volumes = BUS_DEFAULTS.duplicate()
		bus_volumes["Master"] = volume
		var saved_buses: Variant = parsed.get("bus_volumes", {})
		if typeof(saved_buses) == TYPE_DICTIONARY:
			for bus_name in BUS_NAMES:
				if saved_buses.has(bus_name):
					bus_volumes[bus_name] = clampf(float(saved_buses[bus_name]), 0.0, 1.0)
		volume = float(bus_volumes["Master"])


func _save_settings() -> void:
	# Merge into any existing settings so graphics/camera keys survive.
	var data: Dictionary = {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var existing := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if existing:
			var parsed: Variant = JSON.parse_string(existing.get_as_text())
			existing.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				data = parsed
	data["volume"] = volume
	data["muted"] = muted
	data["bus_volumes"] = bus_volumes
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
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


func _music_loop(theme: Dictionary) -> AudioStreamWAV:
	# 12 seconds: four soft chords with a sparse plucked melody. Slow
	# attack/release pads (sin^2 envelope per chord) so the loop is seamless.
	var seconds := 12.0
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var chords: Array = theme["chords"]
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
			samples[idx] += v / chords[c].size() * env * float(theme["gain"])
	var scale: Array = theme["scale"]
	var pattern: Array = theme["pattern"]
	var pluck: float = float(theme["pluck"])
	for n in pattern.size():
		if int(pattern[n]) < 0:
			continue
		var start := int(n * pluck * SAMPLE_RATE)
		var freq := float(scale[int(pattern[n]) % scale.size()])
		var length := int(1.8 * SAMPLE_RATE)
		for i in length:
			var idx := (start + i) % count
			var t := float(i) / SAMPLE_RATE
			samples[idx] += sin(TAU * freq * t) * exp(-2.2 * t) * 0.09
	return _wav(samples, true)
