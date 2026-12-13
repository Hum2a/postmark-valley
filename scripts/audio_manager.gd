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
const VOICE_PROFILES: Dictionary = {
	"mabel": {"pitch": 330.0, "rate": 0.085, "warmth": 0.5},
	"tom": {"pitch": 145.0, "rate": 0.13, "warmth": 0.7},
	"priya": {"pitch": 265.0, "rate": 0.075, "warmth": 0.35},
}
const SURFACE_SOUND: Dictionary = {
	"road": {"smooth": 0.72, "gain": 0.20, "seed": 11},
	"grass": {"smooth": 0.90, "gain": 0.13, "seed": 12},
	"gravel": {"smooth": 0.25, "gain": 0.30, "seed": 13},
	"mud": {"smooth": 0.94, "gain": 0.18, "seed": 14},
	"snow": {"smooth": 0.82, "gain": 0.22, "seed": 15},
	"ice": {"smooth": 0.45, "gain": 0.12, "seed": 16},
}
const SOUND_BUS: Dictionary = {"bell": "SFX", "pickup": "SFX", "deliver": "UI",
	"complete": "UI", "click": "UI", "ui_hover": "UI", "ui_select": "UI", "ui_back": "UI", "ui_open": "UI", "ui_page": "UI", "delivery_jingle": "UI", "gate": "SFX", "thud": "SFX", "brake": "SFX", "music": "Music"}
var bus_volumes: Dictionary = BUS_DEFAULTS.duplicate()
var _ui_players: Array[AudioStreamPlayer] = []
var _voice_players: Array[AudioStreamPlayer] = []
var _tyre_player: AudioStreamPlayer
var _freewheel_player: AudioStreamPlayer
var _chain_player: AudioStreamPlayer
var _bike_surface: String = ""
var _brake_cooldown: float = 0.0
var _hover_cooldown_msec: int = 0
var _voice_queue: Array = []  # [person, syllables_left]
var _voice_timer: float = 0.0
var _voice_rng := RandomNumberGenerator.new()
var _ambience_players: Dictionary = {}
var ambience_targets: Dictionary = {}  # layer -> 0..1, for tests/UI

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
	_streams["ui_hover"] = _tone([1320.0], 0.05, 0.10, 24.0)
	_streams["ui_select"] = _melody([880.0, 1174.66], 0.07, 0.22)
	_streams["ui_back"] = _melody([783.99, 587.33], 0.08, 0.20)
	_streams["ui_open"] = _melody([659.25, 880.0], 0.09, 0.20)
	_streams["ui_page"] = _noise_loop(0.22, 0.35, 0.20, 31)
	for person in VOICE_PROFILES:
		_streams["voice_" + person] = _babble_blip(VOICE_PROFILES[person])
	_streams["delivery_jingle"] = _melody([783.99, 987.77, 1174.66, 1567.98], 0.11, 0.30)
	_streams["click"] = _streams["ui_select"]
	_streams["gate"] = _melody([392.0, 523.25, 659.25], 0.18, 0.38)
	_streams["thud"] = _tone([90.0, 60.0], 0.18, 0.5, 14.0)
	_streams["brake"] = _tone([2400.0, 3100.0], 0.45, 0.16, 4.0)
	_streams["freewheel"] = _tick_loop(18, 0.10)
	_streams["chain"] = _noise_loop(1.6, 0.55, 0.16, 41)
	_streams["baa"] = _baa_loop()
	_streams["chimney"] = _noise_loop(3.0, 0.30, 0.10, 33)
	_streams["hum"] = _hum_loop()
	_streams["amb_birds"] = _chirp_loop(8.0, 7, 2400.0, 0.10, 21)
	_streams["amb_insects"] = _chirp_loop(6.0, 42, 5200.0, 0.045, 22)
	_streams["amb_river"] = _noise_loop(3.0, 0.62, 0.30, 23)
	_streams["amb_wind"] = _noise_loop(4.0, 0.97, 0.55, 24)
	_streams["amb_rain"] = _noise_loop(2.5, 0.18, 0.20, 25)
	for surface in SURFACE_SOUND:
		var cfg: Dictionary = SURFACE_SOUND[surface]
		_streams["tyre_" + surface] = _noise_loop(2.0, cfg["smooth"],
			cfg["gain"], cfg["seed"])
	_streams["music"] = music_stream("title")
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _streams["music"]
	_music_player.bus = "Music"
	add_child(_music_player)
	_music_player_b = AudioStreamPlayer.new()
	_music_player_b.bus = "Music"
	_music_player_b.volume_db = -80.0
	add_child(_music_player_b)
	_ensure_master_limiter()
	_ensure_music_filter()
	for pair in [["tyre", "_tyre_player"], ["freewheel", "_freewheel_player"],
			["chain", "_chain_player"]]:
		var loop_p := AudioStreamPlayer.new()
		loop_p.bus = "SFX"
		loop_p.volume_db = -80.0
		add_child(loop_p)
		set(pair[1], loop_p)
	for layer in ["birds", "river", "wind", "rain", "insects"]:
		var amb_p := AudioStreamPlayer.new()
		amb_p.bus = "Ambience"
		amb_p.stream = _streams["amb_" + layer]
		amb_p.volume_db = -80.0
		add_child(amb_p)
		_ambience_players[layer] = amb_p
		ambience_targets[layer] = 0.0
	_freewheel_player.stream = _streams["freewheel"]
	_chain_player.stream = _streams["chain"]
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


func _ensure_master_limiter() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx < 0:
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLimiter:
			return
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.threshold_db = -6.0
	AudioServer.add_bus_effect(idx, limiter)


func stream_peak(stream: AudioStreamWAV) -> float:
	var peak := 0
	var data := stream.data
	for i in range(0, data.size() - 1, 2):
		peak = maxi(peak, absi(data.decode_s16(i)))
	return float(peak) / 32767.0


func loudest_stream_peak() -> float:
	var loudest := 0.0
	for stream_name in _streams:
		loudest = maxf(loudest, stream_peak(_streams[stream_name]))
	return loudest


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
	if sound_name == "ui_hover":
		var now := Time.get_ticks_msec()
		if now - _hover_cooldown_msec < 70:
			return
		_hover_cooldown_msec = now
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


func make_positional(parent: Node, pos: Vector3, stream_name: String,
		bus_name: String, max_distance: float, volume_db: float = -8.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = _streams.get(stream_name)
	player.bus = bus_name
	player.max_distance = max_distance
	player.unit_size = 3.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.volume_db = volume_db
	player.position = pos
	parent.add_child(player)
	if not muted:
		player.play()
	return player


func _baa_loop() -> AudioStreamWAV:
	var seconds := 7.0
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for burst in [0.4, 3.1]:
		var start := int(burst * SAMPLE_RATE)
		var length := int(0.55 * SAMPLE_RATE)
		for i in length:
			var t := float(i) / SAMPLE_RATE
			var env := sin(PI * float(i) / float(length))
			var vibrato := 1.0 + 0.09 * sin(TAU * 22.0 * t)
			var v := sin(TAU * 215.0 * vibrato * t) \
				+ 0.5 * sin(TAU * 430.0 * vibrato * t) \
				+ 0.22 * sin(TAU * 645.0 * vibrato * t)
			samples[(start + i) % count] += v * env * 0.14
	return _wav(samples, true)


func _hum_loop() -> AudioStreamWAV:
	var seconds := 2.0
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var env := 0.65 + 0.35 * sin(TAU * 0.5 * t)
		samples[i] = (sin(TAU * 196.0 * t) + 0.4 * sin(TAU * 294.0 * t)) * env * 0.045
	return _wav(samples, true)


func play_voice(person_id: String, text: String) -> void:
	if muted or not VOICE_PROFILES.has(person_id):
		return
	var syllables := clampi(int(ceil(text.length() / 7.0)), 2, 18)
	_voice_queue = [person_id, syllables]
	_voice_timer = 0.0


func stop_voice() -> void:
	_voice_queue = []


func _process(delta: float) -> void:
	if _voice_queue.is_empty():
		return
	_voice_timer -= delta
	if _voice_timer > 0.0:
		return
	var person_id: String = _voice_queue[0]
	var profile: Dictionary = VOICE_PROFILES[person_id]
	for player in _voice_players:
		if not player.playing:
			player.stream = _streams["voice_" + person_id]
			player.bus = "Voice"
			player.pitch_scale = _voice_rng.randf_range(0.92, 1.1)
			player.volume_db = -4.0
			player.play()
			break
	_voice_queue[1] = int(_voice_queue[1]) - 1
	_voice_timer = float(profile["rate"]) * _voice_rng.randf_range(0.85, 1.25)
	if int(_voice_queue[1]) <= 0:
		_voice_queue = []


func _babble_blip(profile: Dictionary) -> AudioStreamWAV:
	var seconds := 0.11
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var pitch: float = profile["pitch"]
	var warmth: float = profile["warmth"]
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var env := sin(PI * float(i) / float(count))
		var wobble := 1.0 + 0.06 * sin(TAU * 9.0 * t)
		samples[i] = (sin(TAU * pitch * wobble * t)
			+ warmth * sin(TAU * pitch * 2.02 * wobble * t)
			+ 0.18 * sin(TAU * pitch * 3.1 * t)) * env * env * 0.30
	return _wav(samples)


func update_ambience(season: int, hour: float, pos: Vector3) -> void:
	# season: 0 spring, 1 summer, 2 autumn, 3 winter.
	var day := clampf(sin((hour - 6.0) / 12.0 * PI), 0.0, 1.0)
	var night := clampf(1.0 - day * 2.2, 0.0, 1.0)
	ambience_targets["birds"] = day * [0.85, 1.0, 0.35, 0.0][season]
	ambience_targets["insects"] = night * [0.25, 1.0, 0.4, 0.0][season]
	ambience_targets["rain"] = 0.55 if season == 0 else 0.0
	ambience_targets["wind"] = [0.35, 0.25, 0.6, 0.5][season]
	var river_dist := absf(pos.x + 32.0)
	ambience_targets["river"] = clampf(1.0 - river_dist / 34.0, 0.08, 1.0) \
		* (0.35 if season == 3 else 1.0)
	for layer in _ambience_players:
		var player: AudioStreamPlayer = _ambience_players[layer]
		var target: float = ambience_targets[layer]
		if target > 0.02 and not player.playing and not muted:
			player.play()
		player.volume_db = -80.0 if muted or target <= 0.02 \
			else lerpf(player.volume_db if player.volume_db > -79.0 else -42.0,
				lerpf(-34.0, -13.0, target), 0.04)


func update_bike_audio(speed: float, pedalling: bool, braking: bool,
		surface: String, delta: float) -> void:
	_brake_cooldown = maxf(0.0, _brake_cooldown - delta)
	var rolling := clampf(absf(speed) / 10.0, 0.0, 1.0)
	if surface != _bike_surface and _streams.has("tyre_" + surface):
		_bike_surface = surface
		_tyre_player.stream = _streams["tyre_" + surface]
		if not _tyre_player.playing:
			_tyre_player.play()
	_tyre_player.volume_db = -80.0 if muted or rolling < 0.03 \
		else lerpf(-26.0, -9.0, rolling)
	_tyre_player.pitch_scale = lerpf(0.7, 1.25, rolling)
	var coasting := rolling > 0.08 and not pedalling and not braking
	if coasting and not _freewheel_player.playing:
		_freewheel_player.play()
	_freewheel_player.volume_db = -80.0 if muted or not coasting \
		else lerpf(-24.0, -13.0, rolling)
	_freewheel_player.pitch_scale = lerpf(0.6, 1.6, rolling)
	if pedalling and rolling > 0.03 and not _chain_player.playing:
		_chain_player.play()
	_chain_player.volume_db = -80.0 if muted or not pedalling or rolling < 0.03 \
		else lerpf(-26.0, -16.0, rolling)
	if braking and absf(speed) > 2.5 and _brake_cooldown <= 0.0:
		play("brake")
		_brake_cooldown = 1.4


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


func _chirp_loop(seconds: float, chirps: int, base_freq: float,
		gain: float, seed_value: int) -> AudioStreamWAV:
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 104729
	for c in chirps:
		var start := int(rng.randf() * (seconds - 0.4) * SAMPLE_RATE)
		var length := int(rng.randf_range(0.08, 0.22) * SAMPLE_RATE)
		var f0 := base_freq * rng.randf_range(0.85, 1.2)
		var sweep := rng.randf_range(-0.25, 0.35)
		for i in length:
			var t := float(i) / SAMPLE_RATE
			var env := sin(PI * float(i) / float(length))
			var freq := f0 * (1.0 + sweep * float(i) / float(length))
			samples[(start + i) % count] += sin(TAU * freq * t) * env * gain
	return _wav(samples, true)


func _noise_loop(seconds: float, smoothing: float, gain: float,
		seed_value: int) -> AudioStreamWAV:
	# Deterministic filtered noise; crossfaded ends so it loops cleanly.
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var value := 0.0
	for i in count:
		value = lerpf(rng.randf_range(-1.0, 1.0), value, smoothing)
		samples[i] = value * gain
	var fade := int(0.08 * SAMPLE_RATE)
	for i in fade:
		var t := float(i) / float(fade)
		samples[i] = lerpf(samples[count - fade + i], samples[i], t)
	return _wav(samples, true)


func _tick_loop(ticks_per_second: int, gain: float) -> AudioStreamWAV:
	var seconds := 1.0
	var count := int(seconds * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for tick in ticks_per_second:
		var start := int(float(tick) / ticks_per_second * SAMPLE_RATE)
		for i in int(0.012 * SAMPLE_RATE):
			var t := float(i) / SAMPLE_RATE
			samples[(start + i) % count] += sin(TAU * 3400.0 * t) \
				* exp(-260.0 * t) * gain
	return _wav(samples, true)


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
