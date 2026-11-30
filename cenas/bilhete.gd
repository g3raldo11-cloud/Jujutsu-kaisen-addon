extends Control
## Minigame "Bilhete no Saquinho" (bíblia 5.6): 8 rodadas, 4 palavras por rodada.
## Os chibis pulam quando gostam da palavra (pulo duplo com 3 pontos).

signal concluido(vencedor: String)

var _logica := BilheteLogica.new()
var _usadas: Array = []
var _escolhidas: Array = []
var _papel: Label
var _contador: Label
var _botoes: HBoxContainer
var _chibis := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_logica.carregar()
	_logica.rng.seed = int(GameState.obter("dia")) * 7919 + int(GameState.obter("mel")) + 13
	var fundo := ColorRect.new()
	fundo.color = Color(0.20, 0.12, 0.14, 0.88)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var titulo := Tema.rotulo("Bilhete no Saquinho", 32, Tema.CREME, true)
	titulo.position = Vector2(20, 8)
	add_child(titulo)
	var papel := Panel.new()
	papel.position = Vector2(170, 52)
	papel.size = Vector2(300, 150)
	papel.add_theme_stylebox_override("panel", Tema.caixa(Color("fbf1dc"), Tema.CARAMELO, 2, 2, 10))
	add_child(papel)
	_papel = Tema.rotulo("", 16, Tema.MARROM)
	_papel.position = Vector2(12, 10)
	_papel.size = Vector2(276, 130)
	_papel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	papel.add_child(_papel)
	_contador = Tema.rotulo("", 16, Tema.CREME)
	_contador.position = Vector2(480, 56)
	add_child(_contador)
	_botoes = HBoxContainer.new()
	_botoes.position = Vector2(40, 214)
	_botoes.size = Vector2(560, 30)
	_botoes.alignment = BoxContainer.ALIGNMENT_CENTER
	_botoes.add_theme_constant_override("separation", 10)
	add_child(_botoes)
	var x := 150
	for id in Elenco.PRETENDENTES:
		var c := TextureRect.new()
		var caminho := "res://assets/personagens/%s/%s_chibi.png" % [id, id]
		if ResourceLoader.exists(caminho):
			c.texture = load(caminho)
		c.position = Vector2(x, 300)
		c.size = Vector2(32, 32)
		add_child(c)
		_chibis[id] = c
		x += 72
	_rodada()


func _rodada() -> void:
	for b in _botoes.get_children():
		b.queue_free()
	if _escolhidas.size() >= BilheteLogica.RODADAS:
		_terminar()
		return
	_contador.text = "Palavra %d/%d" % [_escolhidas.size() + 1, BilheteLogica.RODADAS]
	for p in _logica.sortear_rodada(_usadas):
		var b := Tema.botao(p["texto"], 16)
		b.custom_minimum_size = Vector2(124, 28)
		b.pressed.connect(_escolher.bind(p))
		_botoes.add_child(b)


func _escolher(p: Dictionary) -> void:
	_escolhidas.append(p)
	_usadas.append(p["texto"])
	var palavras: Array[String] = []
	for e in _escolhidas:
		palavras.append(e["texto"])
	_papel.text = "  ".join(palavras)
	Audio.tocar_sfx("papel")
	for id in _chibis:
		var pts := BilheteLogica.pontos(p, id)
		if pts >= 2:
			_pular(_chibis[id], 2 if pts >= 3 else 1)
	_rodada()


func _pular(c: Control, vezes: int) -> void:
	var tw := create_tween()
	for i in vezes:
		tw.tween_property(c, "position:y", 286.0, 0.1)
		tw.tween_property(c, "position:y", 300.0, 0.12)
	Audio.tocar_sfx("pulo")


func _terminar() -> void:
	_contador.text = "Pronto!"
	var b := Tema.botao("Colocar no saquinho", 16)
	b.custom_minimum_size = Vector2(220, 28)
	b.pressed.connect(func() -> void:
		var v := BilheteLogica.vencedor(BilheteLogica.somar(_escolhidas), GameState.estado)
		concluido.emit(v))
	_botoes.add_child(b)
