extends Node
## GameState: variáveis da partida (dia, rota, afetos, ciúme, flags), ações de entrada e nome do jogador.

var estado := DlgEstado.new()


func _ready() -> void:
	estado.usuario = _usuario_do_sistema()
	_criar_acoes()


func _usuario_do_sistema() -> String:
	for chave in ["USERNAME", "USER", "LOGNAME"]:
		var v := OS.get_environment(chave).strip_edges()
		if v != "" and v != "root":
			return v
	return "jogador"


func obter(nome: String) -> Variant:
	return estado.obter(nome)


func definir(nome: String, valor: Variant) -> void:
	estado.definir(nome, valor)


func _criar_acoes() -> void:
	_acao("avancar", [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER])
	_acao("menu", [KEY_ESCAPE])
	_acao("esconder_ui", [KEY_H])
	_acao("debug", [KEY_F1])


func _acao(nome: String, teclas: Array) -> void:
	if InputMap.has_action(nome):
		return
	InputMap.add_action(nome)
	for k in teclas:
		var ev := InputEventKey.new()
		ev.keycode = k
		InputMap.action_add_event(nome, ev)
