extends Control
## Desafio Relâmpago: o máximo de contas em 60 segundos. Acertos seguidos valem mais.

const DURACAO := 60.0

var pontos := 0
var acertos := 0
var combo := 0
var tempo := DURACAO
var rodando := false
var prob: Dictionary = {}
var entrada := ""

var _lbl_tempo: Label
var _barra: BarraPixel
var _lbl_pontos: Label
var _lbl_combo: Label
var _lbl_pergunta: Label
var _visor: Label
var _area_resposta: VBoxContainer
var _feedback: Label
var _centro: VBoxContainer
var _botoes_opcao: Array = []
var _t := 0.0


func _ready() -> void:
	theme = Jogo.tema
	Som.musica("musica_batalha")
	var fundo := TextureRect.new()
	fundo.texture = load("res://assets/batalha/observatorio.png")
	fundo.stretch_mode = TextureRect.STRETCH_SCALE
	fundo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var veu := ColorRect.new()
	veu.color = Color(0.02, 0.01, 0.06, 0.55)
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veu)
	_simbolos()
	_montar()
	_contagem()


func _simbolos() -> void:
	var lista := ["π", "√", "∞", "Σ", "+", "×", "÷", "=", "x", "²", "%", "θ"]
	for i in 16:
		var l := Jogo.rotulo(lista[i % lista.size()], Color(0.6, 0.9, 1.0, 0.14), true, true)
		l.position = Vector2(randf_range(10, 930), randf_range(10, 520))
		add_child(l)
		var tw := l.create_tween().set_loops()
		var d := randf_range(4.0, 8.0)
		tw.tween_property(l, "position:y", l.position.y - 26, d).set_trans(Tween.TRANS_SINE)
		tw.tween_property(l, "position:y", l.position.y, d).set_trans(Tween.TRANS_SINE)


func _montar() -> void:
	var topo := PanelContainer.new()
	topo.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.06, 0.05, 0.11, 0.92), Color("6ff3ff"), 5, 2, Vector4(12, 6, 12, 6)))
	topo.position = Vector2(20, 14)
	topo.custom_minimum_size = Vector2(920, 0)
	add_child(topo)
	var vt := VBoxContainer.new()
	vt.add_theme_constant_override("separation", 4)
	topo.add_child(vt)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 20)
	vt.add_child(linha)
	var titulo := Jogo.rotulo("⚡ DESAFIO RELÂMPAGO", Color("6ff3ff"), true, true)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(titulo)
	_lbl_pontos = Jogo.rotulo("Pontos: 0", Color("ffd84a"), true, true)
	linha.add_child(_lbl_pontos)
	_lbl_tempo = Jogo.rotulo("60 s", Color("ffffff"), true, true)
	linha.add_child(_lbl_tempo)
	_barra = BarraPixel.new()
	_barra.custom_minimum_size = Vector2(890, 10)
	vt.add_child(_barra)
	_barra.definir(DURACAO, DURACAO, false)
	vt.add_child(Jogo.rotulo("Recorde: %d   •   Acertos seguidos valem mais pontos!   •   Errar tira 3 segundos." % Jogo.recorde_desafio, Color("cfd8ff")))
	_lbl_combo = Jogo.rotulo("", Color("ff9a2a"), true, true)
	_lbl_combo.position = Vector2(40, 120)
	_lbl_combo.add_theme_color_override("font_outline_color", Color("1a1026"))
	_lbl_combo.add_theme_constant_override("outline_size", 4)
	add_child(_lbl_combo)
	var caixa := PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.07, 0.06, 0.12, 0.95), Color("c9a44a"), 6, 3, Vector4(16, 12, 16, 12)))
	caixa.position = Vector2(150, 160)
	caixa.custom_minimum_size = Vector2(660, 0)
	add_child(caixa)
	_centro = VBoxContainer.new()
	_centro.add_theme_constant_override("separation", 10)
	caixa.add_child(_centro)
	_lbl_pergunta = Jogo.rotulo("Prepare-se!", Color("ffffff"), false, true)
	_lbl_pergunta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_pergunta.custom_minimum_size = Vector2(620, 0)
	_centro.add_child(_lbl_pergunta)
	_area_resposta = VBoxContainer.new()
	_area_resposta.add_theme_constant_override("separation", 8)
	_centro.add_child(_area_resposta)
	_feedback = Jogo.rotulo("", Color("ffffff"), true, true)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.custom_minimum_size = Vector2(620, 0)
	_centro.add_child(_feedback)


func _contagem() -> void:
	for t in ["3", "2", "1", "JÁ!"]:
		_lbl_pergunta.text = t
		Som.tocar("clique" if t != "JÁ!" else "confirmar")
		await get_tree().create_timer(0.6).timeout
	rodando = true
	_proxima()


func _gerador() -> String:
	var lista := ["aritmetica", "aritmetica", "algebra", "geometria", "logica"]
	for id in Jogo.derrotados:
		lista.append(Dados.MATEMATICOS[id].gerador)
	return lista[randi() % lista.size()]


func _proxima() -> void:
	if not rodando:
		return
	var dif := clampi(1 + acertos / 3, 1, 8)
	prob = Problemas.gerar(_gerador(), dif)
	_lbl_pergunta.text = prob.texto
	entrada = ""
	for c in _area_resposta.get_children():
		c.queue_free()
	_botoes_opcao = []
	if Jogo.opcoes.respostas == "alternativas":
		var grade := GridContainer.new()
		grade.columns = 4
		grade.add_theme_constant_override("h_separation", 8)
		_area_resposta.add_child(grade)
		var i := 0
		for o in prob.opcoes:
			i += 1
			var b := Jogo.botao("%d) %d" % [i, int(o)], "escuro", true)
			b.custom_minimum_size = Vector2(148, 44)
			var val := int(o)
			b.pressed.connect(func(): _responder(str(val)))
			grade.add_child(b)
			_botoes_opcao.append(b)
	else:
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		_area_resposta.add_child(linha)
		var vis := PanelContainer.new()
		vis.add_theme_stylebox_override("panel", Jogo.estilo(Color("f4ecd8"), Color("c9a44a"), 4, 2, Vector4(10, 6, 10, 6)))
		vis.custom_minimum_size = Vector2(200, 50)
		_visor = Jogo.rotulo("_", Color("1a1026"), true, true)
		_visor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vis.add_child(_visor)
		linha.add_child(vis)
		var teclado := GridContainer.new()
		teclado.columns = 7
		teclado.add_theme_constant_override("h_separation", 4)
		teclado.add_theme_constant_override("v_separation", 4)
		linha.add_child(teclado)
		for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "−", "⌫", "OK"]:
			var b := Jogo.botao(k, "verde" if k == "OK" else ("vermelho" if k == "⌫" else "cinza"), true)
			b.custom_minimum_size = Vector2(52, 34)
			var kk: String = k
			b.pressed.connect(func(): _tecla(kk))
			teclado.add_child(b)


func _tecla(k: String) -> void:
	if not rodando:
		return
	Som.tocar("clique", -6.0)
	if k == "OK":
		_responder(entrada)
		return
	if k == "⌫":
		entrada = entrada.substr(0, maxi(0, entrada.length() - 1))
	elif k == "−":
		entrada = entrada.substr(1) if entrada.begins_with("-") else "-" + entrada
	elif entrada.length() < 7:
		entrada += k
	if _visor and is_instance_valid(_visor):
		_visor.text = entrada + "_"


func _responder(valor: String) -> void:
	if not rodando or valor == "" or valor == "-":
		return
	if valor.is_valid_int() and int(valor) == int(prob.resposta):
		acertos += 1
		combo += 1
		var ganho := 1 + (1 if combo >= 3 else 0) + (1 if combo >= 6 else 0)
		pontos += ganho
		tempo = minf(DURACAO, tempo + 2.0)
		Som.tocar("acerto", -4.0)
		_feedback.text = "CERTO! +%d%s" % [ganho, "   COMBO!" if combo >= 3 else ""]
		_feedback.add_theme_color_override("font_color", Color("6dff9e"))
	else:
		combo = 0
		tempo -= 3.0
		Som.tocar("erro", -4.0)
		_feedback.text = "−3 s   (era %d)" % int(prob.resposta)
		_feedback.add_theme_color_override("font_color", Color("ff8a7a"))
		_tremer()
	_lbl_pontos.text = "Pontos: %d" % pontos
	if combo >= 3:
		_lbl_combo.text = "COMBO x%d" % combo
		_lbl_combo.pivot_offset = Vector2(60, 12)
		_lbl_combo.scale = Vector2(1.4, 1.4)
		var tw := _lbl_combo.create_tween()
		tw.tween_property(_lbl_combo, "scale", Vector2.ONE, 0.2)
	else:
		_lbl_combo.text = ""
	_proxima()


func _tremer() -> void:
	var tw := create_tween()
	for i in 4:
		tw.tween_property(self, "position", Vector2(randf_range(-6, 6), randf_range(-4, 4)), 0.03)
	tw.tween_property(self, "position", Vector2.ZERO, 0.03)


func _process(delta: float) -> void:
	_t += delta
	if not rodando:
		return
	tempo -= delta
	_barra.definir(maxf(tempo, 0.0), DURACAO, false)
	_lbl_tempo.text = "%d s" % ceili(maxf(tempo, 0.0))
	_lbl_tempo.add_theme_color_override("font_color", Color("ff6a5a") if tempo < 10.0 and int(_t * 4) % 2 == 0 else Color("ffffff"))
	if tempo <= 0.0:
		_fim()


func _input(ev: InputEvent) -> void:
	if not rodando or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k: int = ev.keycode
	if not _botoes_opcao.is_empty():
		var mapa := {KEY_1: 0, KEY_2: 1, KEY_3: 2, KEY_4: 3, KEY_KP_1: 0, KEY_KP_2: 1, KEY_KP_3: 2, KEY_KP_4: 3}
		if mapa.has(k):
			(_botoes_opcao[mapa[k]] as Button).pressed.emit()
			get_viewport().set_input_as_handled()
		return
	if k >= KEY_0 and k <= KEY_9:
		_tecla(str(k - KEY_0))
	elif k >= KEY_KP_0 and k <= KEY_KP_9:
		_tecla(str(k - KEY_KP_0))
	elif k in [KEY_MINUS, KEY_KP_SUBTRACT]:
		_tecla("−")
	elif k == KEY_BACKSPACE:
		_tecla("⌫")
	elif k in [KEY_ENTER, KEY_KP_ENTER]:
		_tecla("OK")
	else:
		return
	get_viewport().set_input_as_handled()


func _fim() -> void:
	rodando = false
	Som.parar_musica()
	Som.tocar("vitoria")
	var recorde := pontos > Jogo.recorde_desafio
	if recorde:
		Jogo.recorde_desafio = pontos
	Jogo.ganhar_moedas(pontos)
	if pontos >= 20:
		Jogo.desbloquear("desafio20")
	Jogo.salvar()
	for c in _area_resposta.get_children():
		c.queue_free()
	_lbl_combo.text = ""
	_lbl_pergunta.text = "TEMPO ESGOTADO!"
	_feedback.text = "Você fez %d pontos (%d contas certas).\n%s\nGanhou %d moedas!" % [
		pontos, acertos, "NOVO RECORDE!" if recorde else "Recorde: %d" % Jogo.recorde_desafio, pontos]
	_feedback.add_theme_color_override("font_color", Color("ffd84a"))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_centro.add_child(hb)
	var de_novo := Jogo.botao("Jogar de novo", "verde", true)
	de_novo.pressed.connect(func(): Jogo.trocar_cena("res://cenas/desafio.tscn", "fade"))
	hb.add_child(de_novo)
	var voltar := Jogo.botao("Voltar ao laboratório", "azul", true)
	voltar.pressed.connect(func(): Jogo.trocar_cena("res://cenas/mundo.tscn", "fade"))
	hb.add_child(voltar)
