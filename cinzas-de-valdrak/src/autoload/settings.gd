## Opções do jogo (seção 19 e 17.9). Salvas em user://settings.json.
## Outros sistemas leem com Settings.g("secao", "chave") e reagem a Events.settings_changed.
extends Node

const PATH := "user://settings.json"

const DEFAULTS := {
	"graphics": {
		"fullscreen": false, "vsync": true, "fps_limit": 60, "quality": "medium", "shadows": true,
		"view_distance": 140.0, "outlines": true, "fog": true, "particles": 1.0, "internal_res": 270,
		"vertex_snap": 0.3, "dithering": true, "palette": "default", "brightness": 1.0, "gamma": 1.0,
	},
	"camera": {"fov": 90.0, "head_bob": 1.0, "shake": 1.0, "strafe_tilt": true},
	"controls": {
		"mouse_sens": 2.0, "invert_y": false, "mouse_smoothing": false, "pad_sens_x": 2.5, "pad_sens_y": 2.0, "deadzone": 0.15,
		"vibration": true, "aim_assist": 0.4, "lock_on": true, "toggle_sprint": false, "toggle_crouch": true,
		"toggle_aim": false, "toggle_block": false, "dodge_scheme": "space", "bindings": {},
	},
	"audio": {"master": 0.8, "music": 0.6, "sfx": 0.8, "voice": 0.9, "ui": 0.7, "ambience": 0.7, "captions": false},
	"game": {
		"difficulty": "bearer", "damage_numbers": false, "quest_markers": true, "player_voice": true,
		"language": "pt_BR", "subtitles": true, "subtitle_size": 1.0, "tutorial_hints": true, "enemy_alert_icons": true,
	},
	"interface": {"ui_scale": 1.0, "minimal_hud": false, "hud_opacity": 1.0, "compass": true, "enemy_bars": true},
	"accessibility": {
		"colorblind": "off", "thick_outlines": false, "outline_color": "#120E12", "reduce_effects": false,
		"pause_on_menu": true, "slow_mode": false, "sound_indicators": false,
	},
}

var data: Dictionary = {}


func _init() -> void:
	data = DEFAULTS.duplicate(true)
	load_file()


func _ready() -> void:
	apply()


func g(section: String, key: String, fallback: Variant = null) -> Variant:
	var s: Dictionary = data.get(section, {})
	if s.has(key):
		return s[key]
	if DEFAULTS.has(section) and DEFAULTS[section].has(key):
		return DEFAULTS[section][key]
	return fallback


func gf(section: String, key: String) -> float:
	return float(g(section, key, 0.0))


func gb(section: String, key: String) -> bool:
	return bool(g(section, key, false))


func set_v(section: String, key: String, value: Variant, save_now: bool = true) -> void:
	if not data.has(section):
		data[section] = {}
	data[section][key] = value
	apply()
	if save_now:
		save_file()
	Events.settings_changed.emit()


func load_file() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for section in parsed.keys():
		if data.has(section) and typeof(parsed[section]) == TYPE_DICTIONARY:
			for key in parsed[section].keys():
				data[section][key] = parsed[section][key]


func save_file() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func reset_section(section: String) -> void:
	if DEFAULTS.has(section):
		data[section] = DEFAULTS[section].duplicate(true)
		apply()
		save_file()
		Events.settings_changed.emit()


func apply() -> void:
	if not is_inside_tree():
		return
	var win := get_window()
	if DisplayServer.get_name() != "headless":
		var fs: bool = gb("graphics", "fullscreen")
		var want := Window.MODE_EXCLUSIVE_FULLSCREEN if fs else Window.MODE_WINDOWED
		if win.mode != want and not (not fs and win.mode == Window.MODE_MAXIMIZED):
			win.mode = want
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if gb("graphics", "vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(g("graphics", "fps_limit"))
	Engine.time_scale = 0.75 if gb("accessibility", "slow_mode") else 1.0
	var bus_names := {"master": "Master", "music": "Music", "sfx": "SFX", "voice": "Voice", "ui": "UI", "ambience": "Ambience"}
	for bus in bus_names.keys():
		var idx := AudioServer.get_bus_index(bus_names[bus])
		if idx >= 0:
			var v: float = gf("audio", bus)
			AudioServer.set_bus_volume_db(idx, linear_to_db(max(v, 0.0001)))
			AudioServer.set_bus_mute(idx, v <= 0.001)
	var scale: float = clamp(gf("interface", "ui_scale"), 0.8, 1.5)
	win.content_scale_factor = scale
	RenderingServer.global_shader_parameter_set("g_vertex_snap", gf("graphics", "vertex_snap"))
	RenderingServer.global_shader_parameter_set("g_dither", 1.0 if gb("graphics", "dithering") else 0.0)


func difficulty() -> Dictionary:
	var d: String = str(g("game", "difficulty"))
	return DB.cfg("difficulty." + d, DB.cfg("difficulty.bearer", {}))
