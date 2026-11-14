extends Node
## Procedural-audio playback and speed-reactive mix.
## One-shot files are generated into assets/audio by tools/generate_audio.py.
## Missing files degrade silently so the project still boots during asset edits.

const SFX_NAMES := [
	"ui_hover", "ui_click", "ui_back",
	"shift_1", "shift_2", "shift_3", "shift_fail", "downshift",
	"swing_1", "swing_2", "swing_3", "heavy_swing", "hit_flesh", "hit_heavy",
	"parry", "player_hurt", "enemy_die", "projectile_fire", "projectile_impact",
	"shield", "overclock", "phase_dash", "shockwave", "grapple", "discharge",
	"boss_roar", "alarm", "heal", "checkpoint", "portal", "shutdown",
]

const LOOP_NAMES := ["ambient_hum", "wind_loop"]
const MUSIC_PATH := "res://assets/audio/main_theme.mp3"

var _sfx_cache: Dictionary = {}
var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_index := 0
var _wind: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _music: AudioStreamPlayer
var _current_track := "none"
var _wind_target_db := -40.0
var _hum_target_db := -34.0
var _master_scale := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_buses()
	_load_audio()
	_setup_players()
	_current_track = "none"


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), -5.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), -1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), -3.0)


func _load_audio() -> void:
	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStream:
				_streams[sfx_name] = stream
	for loop_name in LOOP_NAMES:
		var path := "res://assets/audio/%s.wav" % loop_name
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStream:
				_streams[loop_name] = stream
				if stream is AudioStreamWAV:
					stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
					stream.loop_begin = 0
					stream.loop_end = stream.data.size() / (4 if stream.stereo else 2)
	# The hand-authored main theme is the one continuous music bed. Mark the
	# imported MP3 as looping at runtime so import defaults cannot restart it.
	if ResourceLoader.exists(MUSIC_PATH):
		var theme = load(MUSIC_PATH)
		if theme is AudioStreamMP3:
			theme.loop = true
			theme.loop_offset = 0.0
			_streams["main_theme"] = theme
		elif theme is AudioStream:
			_streams["main_theme"] = theme


func _setup_players() -> void:
	for i in 18:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_pool.append(p)
	_wind = _make_loop_player("wind_loop", "Ambience", -40.0)
	_hum = _make_loop_player("ambient_hum", "Ambience", -34.0)
	_music = AudioStreamPlayer.new()
	_music.name = "MainTheme"
	_music.bus = "Music"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	_music.volume_db = -7.0
	add_child(_music)
	if _streams.has("main_theme"):
		_music.stream = _streams["main_theme"]
		_music.play()
		_current_track = "main"
	if _wind != null:
		_wind.play()
	if _hum != null:
		_hum.play()


func _make_loop_player(stream_name: String, bus: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.volume_db = db
	if _streams.has(stream_name):
		p.stream = _streams[stream_name]
	add_child(p)
	return p


func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(sfx_name):
		return
	var p := _pool[_pool_index]
	_pool_index = (_pool_index + 1) % _pool.size()
	if p.playing:
		p.stop()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.play()


func play_ui_hover() -> void:
	play_sfx("ui_hover", -11.0, _rng.randf_range(0.98, 1.04))


func play_ui_click() -> void:
	play_sfx("ui_click", -5.0, _rng.randf_range(0.98, 1.02))


func play_ui_back() -> void:
	play_sfx("ui_back", -6.0, 0.94)


func play_shift(gear: int) -> void:
	var key := "shift_%d" % clampi(gear, 1, 3)
	play_sfx(key, -2.0, 0.97 + float(gear) * 0.035)
	play_sfx("shutdown", -17.0, 1.6 + float(gear) * 0.1)


func play_shift_fail() -> void:
	play_sfx("shift_fail", -8.0, _rng.randf_range(0.92, 1.02))


func play_downshift() -> void:
	play_sfx("downshift", -6.0, _rng.randf_range(0.93, 1.05))


func play_music(track: String, _fade: float = 1.2) -> void:
	# One seamless looping main theme across menu, gameplay, boss and shutdown.
	# Never restart it on state changes; only make sure the stream is alive.
	_current_track = "main"
	if _music != null and _music.stream != null and not _music.playing:
		_music.play()
	if track == "":
		_current_track = "main"


func set_speed(gear: int, speed: float, max_speed: float = 84.0) -> void:
	var ratio := clampf(speed / max_speed, 0.0, 1.25)
	_wind_target_db = lerpf(-44.0, -5.0, clampf((ratio - 0.10) / 0.85, 0.0, 1.0))
	_hum_target_db = lerpf(-38.0, -22.0, clampf(float(gear) / 6.0, 0.0, 1.0))
	if _wind:
		_wind.pitch_scale = 0.7 + ratio * 0.7
	if _hum:
		_hum.pitch_scale = 0.85 + float(gear) * 0.09


func set_menu_mix(menu: bool) -> void:
	_wind_target_db = -50.0 if menu else -30.0
	_hum_target_db = -42.0 if menu else -30.0


func set_master_scale(value: float) -> void:
	_master_scale = clampf(value, 0.0, 1.0)


func _process(delta: float) -> void:
	if _wind:
		_wind.volume_db = move_toward(_wind.volume_db, _wind_target_db, delta * 30.0)
	if _hum:
		_hum.volume_db = move_toward(_hum.volume_db, _hum_target_db, delta * 18.0)
