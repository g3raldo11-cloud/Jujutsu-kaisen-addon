extends Node
## Opções do jogo (19.2 / 19.4) e mapa de entradas (4.7 / 4.8).
## Tudo é salvo em user://settings.cfg. As teclas são remapeáveis.

signal changed
## Emitido quando o estilo visual (retrô / moderno) é trocado.
signal style_changed

const SAVE_PATH := "user://settings.cfg"

# Valores padrão. As chaves são usadas pela tela de opções.
var values := {
	# Câmera
	"fov": 90.0,
	"mouse_sens": 2.0,
	"pad_sens": 2.5,
	"pad_deadzone": 0.15,
	"invert_y": false,
	"head_bob": 1.0,
	"shake": 1.0,
	"tilt": true,
	"whirl_spin": false,
	# Controles
	"dodge_scheme": "space",   # "space" (toque esquiva / segurar salta) ou "alt"
	# Gráficos
	"visual_style": "retro",   # "retro" (PS1: pixels grandes, cores de 15 bits) ou "moderno"
	"retro_lines": 240,        # resolução vertical do estilo retrô (180, 240 ou 360)
	"crt": true,               # linhas de TV de tubo no estilo retrô
	"quality": 2,              # 0 baixa, 1 média, 2 alta, 3 ultra
	"render_scale": 1.0,
	"vsync": true,
	"fullscreen": false,
	"fxaa": false,
	"volumetric_fog": false,
	"film_grain": true,
	# Áudio (0..1)
	"vol_master": 0.9,
	"vol_music": 0.6,
	"vol_sfx": 0.9,
	"vol_ambience": 0.7,
	"vol_voice": 0.9,
	"vol_ui": 0.7,
	# Jogo
	"difficulty": "portador",
	"damage_numbers": false,
	"hints": true,
	"barks": true,
	"subtitles": false,
	"suspicion_icons": true,
	"day_length_min": 48.0,
	# Acessibilidade
	"thick_outlines": false,
	"reduce_fx": false,
	"slow_mode": false,
	"hud_scale": 1.0,
}

# Mapa padrão de teclado/mouse. Cada ação tem uma lista de eventos descritos como
# ["key", KEY_*] (tecla física), ["mouse", MOUSE_BUTTON_*].
const DEFAULT_KEYS := {
	"move_forward": [["key", KEY_W], ["key", KEY_UP]],
	"move_back": [["key", KEY_S], ["key", KEY_DOWN]],
	"move_left": [["key", KEY_A], ["key", KEY_LEFT]],
	"move_right": [["key", KEY_D], ["key", KEY_RIGHT]],
	"attack": [["mouse", MOUSE_BUTTON_LEFT]],
	"block": [["mouse", MOUSE_BUTTON_RIGHT]],
	"sprint": [["key", KEY_SHIFT]],
	"dodge": [["key", KEY_SPACE]],
	"jump": [["key", KEY_SPACE]],
	"dodge_alt": [["key", KEY_ALT]],
	"crouch_toggle": [["key", KEY_C]],
	"crouch_hold": [["key", KEY_CTRL]],
	"interact": [["key", KEY_E]],
	"ability_1": [["key", KEY_Q]],
	"ability_2": [["key", KEY_F]],
	"ability_3": [["key", KEY_Z]],
	"ability_4": [["key", KEY_X]],
	"ability_5": [["key", KEY_V]],
	"belt_1": [["key", KEY_1]],
	"belt_2": [["key", KEY_2]],
	"belt_3": [["key", KEY_3]],
	"belt_4": [["key", KEY_4]],
	"belt_next": [["mouse", MOUSE_BUTTON_WHEEL_DOWN]],
	"belt_prev": [["mouse", MOUSE_BUTTON_WHEEL_UP]],
	"throw_stone": [["key", KEY_G]],
	"torch": [["key", KEY_T]],
	"swap_weapons": [["key", KEY_H]],
	"lock_on": [["mouse", MOUSE_BUTTON_MIDDLE]],
	"inventory": [["key", KEY_TAB]],
	"skills": [["key", KEY_K]],
	"character": [["key", KEY_P]],
	"map": [["key", KEY_M]],
	"journal": [["key", KEY_J]],
	"pause": [["key", KEY_ESCAPE]],
	"debug_console": [["key", KEY_F1], ["key", KEY_QUOTELEFT]],
}

# Ações que podem ser remapeadas na tela de opções (ordem de exibição).
const REBINDABLE := [
	"move_forward", "move_back", "move_left", "move_right", "attack", "block", "sprint",
	"dodge", "crouch_toggle", "crouch_hold", "interact", "ability_1", "ability_2",
	"ability_3", "ability_4", "ability_5", "belt_1", "belt_2", "belt_3", "belt_4",
	"throw_stone", "torch", "lock_on", "inventory", "skills", "character",
]

var custom_keys := {}  # action -> [ [tipo, código], ... ] (sobrescreve o padrão)
var _applied_style := ""
var _applied_hud := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	# Testes: "-- --moderno" ou "-- --retro" escolhem o estilo sem salvar.
	var args := OS.get_cmdline_user_args()
	if "--moderno" in args:
		values.visual_style = "moderno"
	elif "--retro" in args:
		values.visual_style = "retro"
	_build_input_map()
	apply()


# ---------------------------------------------------------------- persistência
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for k in values.keys():
		if cfg.has_section_key("opcoes", k):
			values[k] = cfg.get_value("opcoes", k)
	if cfg.has_section_key("teclas", "custom"):
		var c = cfg.get_value("teclas", "custom")
		if c is Dictionary:
			custom_keys = c


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in values.keys():
		cfg.set_value("opcoes", k, values[k])
	cfg.set_value("teclas", "custom", custom_keys)
	cfg.save(SAVE_PATH)


func get_value(key: String, default = null):
	return values.get(key, default)


func set_value(key: String, value) -> void:
	values[key] = value
	apply()
	changed.emit()


# ---------------------------------------------------------------- aplicação
func apply() -> void:
	# Áudio (os barramentos são criados pelo AudioManager)
	_set_bus_volume("Master", values.vol_master)
	_set_bus_volume("Music", values.vol_music)
	_set_bus_volume("SFX", values.vol_sfx)
	_set_bus_volume("Ambience", values.vol_ambience)
	_set_bus_volume("Voice", values.vol_voice)
	_set_bus_volume("UI", values.vol_ui)
	# Janela
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
		var want_fs: bool = values.fullscreen
		var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if want_fs != is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_fs else DisplayServer.WINDOW_MODE_WINDOWED)
	var vp := get_viewport()
	var retro := is_retro()
	if vp:
		# No estilo retrô o 3D é desenhado em meia resolução e depois pixelizado.
		vp.scaling_3d_scale = 0.5 if retro else clampf(float(values.render_scale), 0.5, 1.0)
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (values.fxaa and not retro) else Viewport.SCREEN_SPACE_AA_DISABLED
		# Interface sem filtro de textura no retrô: pixels (e fontes em pixel) nítidos.
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST if retro else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	var lines := float(values.retro_lines)
	RenderingServer.global_shader_parameter_set("retro_snap", lines if retro else 0.0)
	RenderingServer.global_shader_parameter_set("retro_px", (1080.0 / lines) if retro else 0.0)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("set_retro"):
		audio.set_retro(retro)
	Engine.time_scale = base_time_scale()
	# Escala da interface (80% a 150%): afeta só os elementos 2D.
	var hs := clampf(float(values.hud_scale), 0.8, 1.5)
	if is_inside_tree():
		get_tree().root.content_scale_factor = hs
	# Fontes em pixel dependem da escala real da tela; o estilo troca o tema todo.
	var style := String(values.visual_style)
	if _applied_style != "" and (style != _applied_style or absf(hs - _applied_hud) > 0.001):
		call_deferred("_refresh_ui", style != _applied_style)
	_applied_style = style
	_applied_hud = hs


func _refresh_ui(style_switched: bool) -> void:
	if not is_inside_tree():
		return
	UITheme.refresh(get_tree().root)
	if style_switched:
		style_changed.emit()


func is_retro() -> bool:
	return String(values.get("visual_style", "retro")) == "retro"


func base_time_scale() -> float:
	return 0.75 if values.slow_mode else 1.0


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(float(linear), 0.0001)))
	AudioServer.set_bus_mute(idx, float(linear) <= 0.001)


func difficulty() -> String:
	return String(values.difficulty)


# ---------------------------------------------------------------- entradas
func _make_event(desc: Array) -> InputEvent:
	match String(desc[0]):
		"key":
			var e := InputEventKey.new()
			e.physical_keycode = int(desc[1])
			return e
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(desc[1])
			return m
		"pad_button":
			var b := InputEventJoypadButton.new()
			b.button_index = int(desc[1])
			return b
		"pad_axis":
			var a := InputEventJoypadMotion.new()
			a.axis = int(desc[1])
			a.axis_value = float(desc[2])
			return a
	return null


func _add_action(action: String, deadzone := 0.2) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, deadzone)


func _build_input_map() -> void:
	for action in DEFAULT_KEYS.keys():
		_add_action(action)
		var list: Array = custom_keys.get(action, DEFAULT_KEYS[action])
		for d in list:
			var ev := _make_event(d)
			if ev:
				InputMap.action_add_event(action, ev)
	_build_pad_map()


## Controle (padrão Xbox). Botões de face têm ações próprias porque o LB
## transforma A/B/X/Y em atalhos de habilidade (ver player.gd).
func _build_pad_map() -> void:
	var dz: float = values.pad_deadzone
	var pad := {
		"move_forward": [["pad_axis", JOY_AXIS_LEFT_Y, -1.0]],
		"move_back": [["pad_axis", JOY_AXIS_LEFT_Y, 1.0]],
		"move_left": [["pad_axis", JOY_AXIS_LEFT_X, -1.0]],
		"move_right": [["pad_axis", JOY_AXIS_LEFT_X, 1.0]],
		"attack": [["pad_axis", JOY_AXIS_TRIGGER_RIGHT, 1.0]],
		"block": [["pad_axis", JOY_AXIS_TRIGGER_LEFT, 1.0]],
		"sprint": [["pad_button", JOY_BUTTON_LEFT_STICK]],
		"lock_on": [["pad_button", JOY_BUTTON_RIGHT_STICK]],
		"pause": [["pad_button", JOY_BUTTON_START]],
		"inventory": [["pad_button", JOY_BUTTON_BACK]],
		"belt_prev": [["pad_button", JOY_BUTTON_DPAD_LEFT]],
		"belt_next": [["pad_button", JOY_BUTTON_DPAD_RIGHT]],
		"throw_stone": [["pad_button", JOY_BUTTON_DPAD_DOWN]],
	}
	for action in pad.keys():
		for d in pad[action]:
			InputMap.action_add_event(action, _make_event(d))
	for a in ["look_left", "look_right", "look_up", "look_down", "pad_a", "pad_b", "pad_x", "pad_y", "pad_lb", "pad_rb"]:
		_add_action(a, dz)
	InputMap.action_add_event("look_left", _make_event(["pad_axis", JOY_AXIS_RIGHT_X, -1.0]))
	InputMap.action_add_event("look_right", _make_event(["pad_axis", JOY_AXIS_RIGHT_X, 1.0]))
	InputMap.action_add_event("look_up", _make_event(["pad_axis", JOY_AXIS_RIGHT_Y, -1.0]))
	InputMap.action_add_event("look_down", _make_event(["pad_axis", JOY_AXIS_RIGHT_Y, 1.0]))
	InputMap.action_add_event("pad_a", _make_event(["pad_button", JOY_BUTTON_A]))
	InputMap.action_add_event("pad_b", _make_event(["pad_button", JOY_BUTTON_B]))
	InputMap.action_add_event("pad_x", _make_event(["pad_button", JOY_BUTTON_X]))
	InputMap.action_add_event("pad_y", _make_event(["pad_button", JOY_BUTTON_Y]))
	InputMap.action_add_event("pad_lb", _make_event(["pad_button", JOY_BUTTON_LEFT_SHOULDER]))
	InputMap.action_add_event("pad_rb", _make_event(["pad_button", JOY_BUTTON_RIGHT_SHOULDER]))
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		InputMap.action_set_deadzone(a, dz)


## Troca a tecla principal de uma ação (remapeamento).
func rebind(action: String, event: InputEvent) -> void:
	var desc: Array = []
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		desc = ["key", code]
	elif event is InputEventMouseButton:
		desc = ["mouse", event.button_index]
	else:
		return
	custom_keys[action] = [desc]
	_build_input_map()
	save_settings()
	changed.emit()


func reset_keys() -> void:
	custom_keys.clear()
	_build_input_map()
	save_settings()
	changed.emit()


## Texto curto da primeira tecla de uma ação, para dicas ("[E] Abrir baú").
func key_label(action: String) -> String:
	if not InputMap.has_action(action):
		return "?"
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			return OS.get_keycode_string(code)
		if ev is InputEventMouseButton:
			match ev.button_index:
				MOUSE_BUTTON_LEFT: return "Mouse 1"
				MOUSE_BUTTON_RIGHT: return "Mouse 2"
				MOUSE_BUTTON_MIDDLE: return "Mouse 3"
				MOUSE_BUTTON_WHEEL_UP: return "Roda ↑"
				MOUSE_BUTTON_WHEEL_DOWN: return "Roda ↓"
			return "Mouse %d" % ev.button_index
	return "?"
