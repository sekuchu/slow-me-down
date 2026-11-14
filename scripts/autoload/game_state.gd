extends Node
## Persistent run state, settings, checkpoints, and records.
## This autoload survives scene changes and is the only writer of user:// data.

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const PROGRESS_PATH := "user://progress.cfg"
const WAVE_SCORES_PATH := "user://wave_scores.cfg"
const VERSION := "1.0.0-pixel"
const SETTINGS_VERSION := 3
const SAVE_VERSION := 2
const START_POSITION := Vector3(0.0, 0.05, 220.0)

const DEFAULT_SETTINGS := {
	"mouse_sensitivity": 1.0,
	"fov": 90.0,
	"motion": 1.0,
	"shake": 1.0,
	"master_volume": 0.8,
	"fullscreen": false,
	"invert_y": false,
	"show_fps": false,
	"pixel_size": 1.0,
}

var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var run_active := false
var checkpoint_stage := "corridor"
var checkpoint_position := START_POSITION
var run_time := 0.0
var kills := 0
var deaths := 0
var best_time := 0.0
var total_runs := 0
var wins := 0
var automation_mode := false
var last_death_reason := ""
var wave_scores: Array = []
var last_wave_rank := -1
var last_wave_score := 0


func _ready() -> void:
	load_settings()
	load_progress()
	load_wave_scores()
	apply_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for key in DEFAULT_SETTINGS.keys():
		settings[key] = cfg.get_value("settings", key, DEFAULT_SETTINGS[key])
	var version := int(cfg.get_value("settings", "settings_version", 0))
	if version < SETTINGS_VERSION:
		# The pixel/scale redesign needs the wider 90-degree baseline; the later
		# presentation pass fixes the pixelation at 1 px and removes the slider.
		# Migrate once, preserving every other preference.
		settings["fov"] = DEFAULT_SETTINGS["fov"]
		settings["pixel_size"] = 1.0
		cfg.set_value("settings", "settings_version", SETTINGS_VERSION)
		cfg.save(SETTINGS_PATH)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in settings.keys():
		cfg.set_value("settings", key, settings[key])
	cfg.set_value("settings", "settings_version", SETTINGS_VERSION)
	cfg.save(SETTINGS_PATH)
	settings_changed.emit()


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	apply_settings()
	save_settings()


func apply_settings() -> void:
	var volume := clampf(float(settings.get("master_volume", 0.8)), 0.0001, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	if DisplayServer.get_name() == "headless":
		return
	var want_fullscreen := bool(settings.get("fullscreen", false))
	var mode := DisplayServer.window_get_mode()
	var is_fullscreen := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if want_fullscreen != is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROGRESS_PATH) != OK:
		return
	var save_version := int(cfg.get_value("run", "save_version", 0))
	if save_version >= SAVE_VERSION:
		run_active = bool(cfg.get_value("run", "active", false))
		checkpoint_stage = String(cfg.get_value("run", "stage", "corridor"))
		checkpoint_position = cfg.get_value("run", "position", START_POSITION)
		run_time = float(cfg.get_value("run", "time", 0.0))
		kills = int(cfg.get_value("run", "kills", 0))
		deaths = int(cfg.get_value("run", "deaths", 0))
	else:
		# Old checkpoints point into the retired small level; keeping them would
		# drop the player inside new geometry. Records are still preserved.
		run_active = false
		checkpoint_stage = "corridor"
		checkpoint_position = START_POSITION
		run_time = 0.0
		kills = 0
		deaths = 0
	best_time = float(cfg.get_value("records", "best_time", 0.0))
	total_runs = int(cfg.get_value("records", "total_runs", 0))
	wins = int(cfg.get_value("records", "wins", 0))


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("run", "save_version", SAVE_VERSION)
	cfg.set_value("run", "active", run_active)
	cfg.set_value("run", "stage", checkpoint_stage)
	cfg.set_value("run", "position", checkpoint_position)
	cfg.set_value("run", "time", run_time)
	cfg.set_value("run", "kills", kills)
	cfg.set_value("run", "deaths", deaths)
	cfg.set_value("records", "best_time", best_time)
	cfg.set_value("records", "total_runs", total_runs)
	cfg.set_value("records", "wins", wins)
	cfg.save(PROGRESS_PATH)


func begin_new_run() -> void:
	run_active = true
	checkpoint_stage = "corridor"
	checkpoint_position = START_POSITION
	run_time = 0.0
	kills = 0
	deaths = 0
	total_runs += 1
	last_death_reason = ""
	save_progress()


func save_checkpoint(stage: String, position: Vector3, elapsed: float) -> void:
	checkpoint_stage = stage
	checkpoint_position = position
	run_time = elapsed
	if run_active:
		save_progress()


func record_death(reason: String) -> void:
	deaths += 1
	last_death_reason = reason
	save_progress()


func finish_run() -> void:
	if not run_active:
		return
	run_active = false
	wins += 1
	if best_time <= 0.0 or run_time < best_time:
		best_time = run_time
	save_progress()


func abandon_to_menu() -> void:
	if run_active:
		save_progress()


func has_continue() -> bool:
	return run_active


func load_wave_scores() -> void:
	wave_scores = []
	var cfg := ConfigFile.new()
	if cfg.load(WAVE_SCORES_PATH) != OK:
		return
	var stored = cfg.get_value("scores", "entries", [])
	if stored is Array:
		for entry in stored:
			if entry is Dictionary:
				wave_scores.append(entry)
	_sort_wave_scores()


func save_wave_scores() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "format", 1)
	cfg.set_value("scores", "entries", wave_scores)
	cfg.save(WAVE_SCORES_PATH)


func record_wave_score(wave: int, kill_count: int, seconds: float) -> int:
	var entry := {
		"wave": maxi(1, wave),
		"kills": maxi(0, kill_count),
		"time": maxf(0.0, seconds),
		"date": Time.get_date_string_from_system(),
	}
	wave_scores.append(entry)
	_sort_wave_scores()
	last_wave_score = int(entry["wave"])
	last_wave_rank = wave_scores.find(entry) + 1
	if wave_scores.size() > 10:
		wave_scores.resize(10)
	if last_wave_rank > 10:
		last_wave_rank = -1
	save_wave_scores()
	return last_wave_rank


func _sort_wave_scores() -> void:
	wave_scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var aw := int(a.get("wave", 0))
		var bw := int(b.get("wave", 0))
		if aw != bw:
			return aw > bw
		var ak := int(a.get("kills", 0))
		var bk := int(b.get("kills", 0))
		if ak != bk:
			return ak > bk
		return float(a.get("time", 999999.0)) < float(b.get("time", 999999.0))
	)


func clear_wave_scores() -> void:
	wave_scores.clear()
	last_wave_rank = -1
	last_wave_score = 0
	save_wave_scores()


func reset_records() -> void:
	best_time = 0.0
	total_runs = 0
	wins = 0
	run_active = false
	checkpoint_stage = "corridor"
	checkpoint_position = START_POSITION
	run_time = 0.0
	kills = 0
	deaths = 0
	clear_wave_scores()
	save_progress()


func format_time(seconds: float) -> String:
	if seconds <= 0.0:
		return "--:--.--"
	var mins := int(seconds / 60.0)
	var secs := fmod(seconds, 60.0)
	return "%02d:%05.2f" % [mins, secs]
