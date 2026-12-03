## Mapa de controles (seções 4.7 e 4.8). Cria as ações no InputMap em tempo de execução
## e permite remapear teclado, mouse e controle (as trocas ficam em Settings.controls.bindings).
extends Node

const K := "key"
const M := "mouse"
const J := "joy"
const A := "axis"

## acao -> lista de [tipo, codigo, (valor do eixo)]
const DEFAULT := {
	"move_forward": [[K, KEY_W], [A, JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [[K, KEY_S], [A, JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [[K, KEY_A], [A, JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [[K, KEY_D], [A, JOY_AXIS_LEFT_X, 1.0]],
	"look_up": [[A, JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [[A, JOY_AXIS_RIGHT_Y, 1.0]],
	"look_left": [[A, JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [[A, JOY_AXIS_RIGHT_X, 1.0]],
	"attack": [[M, MOUSE_BUTTON_LEFT], [A, JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"block": [[M, MOUSE_BUTTON_RIGHT], [A, JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"sprint": [[K, KEY_SHIFT], [J, JOY_BUTTON_LEFT_STICK]],
	"dodge": [[K, KEY_SPACE], [J, JOY_BUTTON_B]],
	"jump": [[K, KEY_SPACE], [J, JOY_BUTTON_A]],
	"crouch": [[K, KEY_C]],
	"crouch_hold": [[K, KEY_CTRL]],
	"interact": [[K, KEY_E], [J, JOY_BUTTON_A]],
	"reload": [[K, KEY_R], [J, JOY_BUTTON_DPAD_UP]],
	"ability_1": [[K, KEY_Q]],
	"ability_2": [[K, KEY_F]],
	"ability_3": [[K, KEY_Z]],
	"ability_4": [[K, KEY_X]],
	"ability_5": [[K, KEY_V]],
	"ability_wheel": [[J, JOY_BUTTON_LEFT_SHOULDER]],
	"ability_use": [[J, JOY_BUTTON_RIGHT_SHOULDER]],
	"belt_1": [[K, KEY_1]],
	"belt_2": [[K, KEY_2]],
	"belt_3": [[K, KEY_3]],
	"belt_4": [[K, KEY_4]],
	"belt_next": [[M, MOUSE_BUTTON_WHEEL_DOWN], [J, JOY_BUTTON_DPAD_RIGHT]],
	"belt_prev": [[M, MOUSE_BUTTON_WHEEL_UP], [J, JOY_BUTTON_DPAD_LEFT]],
	"belt_use": [[J, JOY_BUTTON_X]],
	"lock_on": [[M, MOUSE_BUTTON_MIDDLE], [J, JOY_BUTTON_RIGHT_STICK]],
	"throw_stone": [[K, KEY_G], [J, JOY_BUTTON_DPAD_DOWN]],
	"torch": [[K, KEY_T]],
	"swap_weapons": [[K, KEY_H], [J, JOY_BUTTON_Y]],
	"inventory": [[K, KEY_TAB], [J, JOY_BUTTON_BACK]],
	"skills": [[K, KEY_K]],
	"character": [[K, KEY_P]],
	"map": [[K, KEY_M]],
	"journal": [[K, KEY_J]],
	"pause": [[K, KEY_ESCAPE], [J, JOY_BUTTON_START]],
	"debug_console": [[K, KEY_F1], [K, KEY_QUOTELEFT]],
	"quick_save": [[K, KEY_F5]],
	"screenshot": [[K, KEY_F12]],
	"ui_tab_next": [[K, KEY_E], [J, JOY_BUTTON_RIGHT_SHOULDER]],
	"ui_tab_prev": [[K, KEY_Q], [J, JOY_BUTTON_LEFT_SHOULDER]],
}

## Ações que podem ser remapeadas pela tela de opções (nome exibido).
const REBINDABLE := {
	"move_forward": "Frente", "move_back": "Trás", "move_left": "Esquerda", "move_right": "Direita",
	"attack": "Atacar", "block": "Bloquear / Mirar", "sprint": "Correr", "dodge": "Esquivar", "jump": "Pular",
	"crouch": "Agachar (alternar)", "crouch_hold": "Agachar (segurar)", "interact": "Interagir", "reload": "Recarregar / Tipo de flecha",
	"ability_1": "Habilidade 1", "ability_2": "Habilidade 2", "ability_3": "Habilidade 3", "ability_4": "Habilidade 4", "ability_5": "Habilidade 5",
	"belt_1": "Cinto 1", "belt_2": "Cinto 2", "belt_3": "Cinto 3", "belt_4": "Cinto 4", "lock_on": "Travar alvo",
	"throw_stone": "Arremessar pedra", "torch": "Tocha", "swap_weapons": "Trocar armas", "inventory": "Inventário",
	"skills": "Habilidades", "character": "Personagem", "map": "Mapa", "journal": "Diário",
}


func _ready() -> void:
	rebuild()
	Events.settings_changed.connect(_on_settings)


func _on_settings() -> void:
	rebuild()


func rebuild() -> void:
	var custom: Dictionary = Settings.g("controls", "bindings", {})
	var alt_dodge: bool = str(Settings.g("controls", "dodge_scheme")) == "alt"
	for action in DEFAULT.keys():
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		var dz := 0.5 if action.begins_with("look_") or action.begins_with("move_") else 0.4
		if action.begins_with("move_") or action.begins_with("look_"):
			dz = float(Settings.g("controls", "deadzone", 0.15))
		InputMap.add_action(action, dz)
		var list: Array = DEFAULT[action]
		if custom.has(action):
			list = custom[action] + _joy_only(list)
		elif alt_dodge and action == "dodge":
			list = [[K, KEY_ALT], [J, JOY_BUTTON_B]]
		for b in list:
			var ev := make_event(b)
			if ev:
				InputMap.action_add_event(action, ev)


func _joy_only(list: Array) -> Array:
	var out: Array = []
	for b in list:
		if b[0] == J or b[0] == A:
			out.append(b)
	return out


func make_event(b: Array) -> InputEvent:
	match b[0]:
		K:
			var e := InputEventKey.new()
			e.physical_keycode = int(b[1])
			return e
		M:
			var e := InputEventMouseButton.new()
			e.button_index = int(b[1])
			return e
		J:
			var e := InputEventJoypadButton.new()
			e.button_index = int(b[1])
			return e
		A:
			var e := InputEventJoypadMotion.new()
			e.axis = int(b[1])
			e.axis_value = float(b[2])
			return e
	return null


func binding_text(action: String) -> String:
	if not InputMap.has_action(action):
		return "?"
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.physical_keycode)
		if ev is InputEventMouseButton:
			match ev.button_index:
				MOUSE_BUTTON_LEFT: return "BE"
				MOUSE_BUTTON_RIGHT: return "BD"
				MOUSE_BUTTON_MIDDLE: return "BM"
				MOUSE_BUTTON_WHEEL_UP: return "Roda+"
				MOUSE_BUTTON_WHEEL_DOWN: return "Roda-"
	return "?"


func set_binding(action: String, ev: InputEvent) -> void:
	var b: Array = []
	if ev is InputEventKey:
		b = [K, ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode]
	elif ev is InputEventMouseButton:
		b = [M, ev.button_index]
	else:
		return
	var custom: Dictionary = Settings.g("controls", "bindings", {}).duplicate(true)
	custom[action] = [b]
	Settings.set_v("controls", "bindings", custom)


func reset_bindings() -> void:
	Settings.set_v("controls", "bindings", {})
