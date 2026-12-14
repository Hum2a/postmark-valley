# AudioManager — every sound is synthesised in code at startup.
# No audio files, nothing downloaded: a bike bell, pickup/delivery chimes,
# UI clicks and a gentle looping music bed of soft chords and plucks.
extends Node
class_name AudioManager

# Captions (#265): emitted for the main cues so Main can show a text
# caption when the player has captions on. Fires even when muted —
# captions matter most exactly when the sound can't be heard.
signal caption_cue(text: String)

const CAPTIONS: Dictionary = {
	"bell": "[bell rings]",
	"pickup": "[parcels picked up]",
	"deliver": "[parcel delivered]",
	"complete": "[round complete]",
	"thud": "[bonk]",
	"gate": "[garden gate opens]",
}

const SETTINGS_PATH: String = "user://settings.json"
const SAMPLE_RATE: int = 22050

var volume: float = 0.8  # legacy master 0..1, persisted
var muted: bool = false
var current_surface: String = "road"  # sound hook for AU5 (MUD-164)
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
var _wind_player: AudioStreamPlayer
var wind_amount: float = 0.0  # 0..1, set from bike speed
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
	_music_player.bus = "Music"
	add_child(_music_player)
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


func _exit_tree() -> void:
	# Stop every player before teardown (#268). The music and wind loops
	# play forever, and a player still playing when the tree is freed keeps
	# its AudioStreamPlayback (and the stream it references) alive past
	# ObjectDB cleanup — exactly the 4 leaked instances (2 streams +
	# 2 playbacks) the autotest used to report at exit.
	for p in [_music_player, _wind_player] + _sfx_players + _ui_players + _voice_players:
		if p:
			p.stop()
			p.stream = null
	_streams.clear()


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


func play_surface(surface: String) -> void:
	# Hook for AU5 surface sounds: today a soft tick pitched per surface,
	# so the wiring exists and changes are audible but subtle.
	current_surface = surface
	var pitches := {"road": 900.0, "path": 700.0, "grass": 420.0,
		"gravel": 1300.0, "mud": 300.0, "snow": 520.0, "ice": 1600.0}
	if pitches.has(surface):
		_streams["surface"] = _tone([pitches[surface]], 0.06, 0.12, 30.0)
		play("surface")


func play(sound_name: String) -> void:
	if CAPTIONS.has(sound_name):
		caption_cue.emit(tr(CAPTIONS[sound_name]))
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
