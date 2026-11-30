extends Control
## Palco: fundo, personagens, caixa de texto (máquina de escrever), plaquinha colorida, escolhas,
## menu rápido (Auto, Pular, Histórico, Salvar, Carregar, Opções), Ciúmetro e efeitos de cena.
## Quem manda é o Roteiro (DlgMotor): o palco pede o próximo evento e mostra.

signal _cg_fechado

const CENA_MAPA := preload("res://cenas/mapa_do_bairro.tscn")
const CENA_BILHETE := preload("res://cenas/bilhete.tscn")
const PainelHistorico := preload("res://ui/painel_historico.gd")
const PainelOpcoes := preload("res://ui/painel_opcoes.gd")
const PainelSlots := preload("res://ui/painel_slots.gd")
const PainelDebug := preload("res://ui/painel_debug.gd")
const ICONES := {"♥": "coracao", "♪": "nota", "★": "estrela"}
const CORES_FLASH := {"branco": Color.WHITE, "preto": Color.BLACK, "vermelho": Color("d7263d"), "rosa": Color("e8506e")}

var _fundo: TextureRect
var _camada_sprites: Control
var _sprites := {}
var _caixa: Panel
var _plaquinha: PanelContainer
var _nome: Label
var _texto: RichTextLabel
var _indicador: Label
var _menu_rapido: HBoxContainer
var _botoes_rapidos := {}
var _escolhas: VBoxContainer
var _ciumetro: Ciumetro
var _overlay: Control

var _esperando := ""                 # fala, escolha, mapa, bilhete, cg
var _ocupado := false
var _digitando := false
var _chars := 0.0
var _total := 0
var _fala: Dictionary = {}
var _ja_lida := false
var _auto := false
var _pulando := false
var _tempo := 0.0
var _ultimo_blip := 0
var _ui_escondida := false
var _glitch_nomes := false


func _ready() -> void:
	name = "Palco"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_montar()
	_restaurar_palco()
	_seguir()


# ================================================================ montagem

func _montar() -> void:
	_fundo = TextureRect.new()
	_fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fundo.texture = Placeholder.fundo_gerado("preto")
	add_child(_fundo)
	_camada_sprites = Control.new()
	_camada_sprites.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camada_sprites.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_camada_sprites)

	_caixa = Panel.new()
	_caixa.position = Vector2(16, 262)
	_caixa.size = Vector2(608, 90)
	_caixa.add_theme_stylebox_override("panel", Tema.caixa(Color(Tema.CREME, 0.95), Tema.CARAMELO, 8, 2, 8))
	_caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caixa)
	_texto = RichTextLabel.new()
	_texto.position = Vector2(12, 12)
	_texto.size = Vector2(584, 70)
	_texto.bbcode_enabled = true
	_texto.scroll_active = false
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto.add_theme_font_size_override("normal_font_size", 16)
	_texto.add_theme_font_size_override("bold_font_size", 16)
	_texto.add_theme_constant_override("line_separation", 2)
	_caixa.add_child(_texto)
	_indicador = Tema.rotulo("v", 16, Tema.ROSA, true)
	_indicador.position = Vector2(590, 66)
	_indicador.visible = false
	_caixa.add_child(_indicador)

	_plaquinha = PanelContainer.new()
	_plaquinha.position = Vector2(28, 246)
	_plaquinha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nome = Tema.rotulo("", 16, Tema.CREME, true)
	_plaquinha.add_child(_nome)
	_plaquinha.visible = false
	add_child(_plaquinha)

	_menu_rapido = HBoxContainer.new()
	_menu_rapido.position = Vector2(318, 248)
	_menu_rapido.add_theme_constant_override("separation", 3)
	add_child(_menu_rapido)
	for chave in ["Auto", "Pular", "Histórico", "Salvar", "Carregar", "Opções"]:
		var b := Tema.botao(chave, 8)
		b.custom_minimum_size = Vector2(48, 12)
		b.pressed.connect(_menu.bind(chave))
		_menu_rapido.add_child(b)
		_botoes_rapidos[chave] = b
	# alinhado pela direita com a caixa de texto (o tamanho depende da fonte)
	_menu_rapido.position.x = 624.0 - _menu_rapido.get_combined_minimum_size().x

	_escolhas = VBoxContainer.new()
	_escolhas.position = Vector2(150, 70)
	_escolhas.size = Vector2(340, 170)
	_escolhas.alignment = BoxContainer.ALIGNMENT_CENTER
	_escolhas.add_theme_constant_override("separation", 6)
	add_child(_escolhas)

	_ciumetro = Ciumetro.new()
	_ciumetro.position = Vector2(6, 4)
	add_child(_ciumetro)


func _restaurar_palco() -> void:
	var p: Dictionary = Roteiro.palco_estado
	if p.get("bg", "") != "":
		_fundo.texture = Placeholder.textura_fundo(p["bg"])
	if p.get("musica", "") != "":
		Audio.tocar_musica(p["musica"])
	for id in p.get("sprites", {}):
		var s: Dictionary = p["sprites"][id]
		_mostrar_sprite(id, s["emocao"], s["posicao"], "nenhum")


# ================================================================= laço

func _seguir() -> void:
	if _ocupado:
		return
	_ocupado = true
	while true:
		var ev := Roteiro.proximo()
		match ev["tipo"]:
			"fala", "narracao":
				_mostrar_fala(ev)
				break
			"escolha":
				_mostrar_escolhas(ev)
				break
			"mapa":
				_abrir_mapa(ev)
				break
			"bilhete":
				_abrir_bilhete()
				break
			"final":
				_ir_final(ev)
				break
			"cmd":
				await _executar(ev)
			"fim":
				push_warning("O roteiro acabou sem @final; voltando ao menu.")
				Transicao.trocar_cena("res://cenas/menu_principal.tscn")
				break
			"erro":
				push_error("Roteiro: " + str(ev["msg"]))
				_mostrar_fala({"tipo": "narracao", "texto": "[color=#d7263d]Erro no roteiro: %s[/color]" % ev["msg"], "id": ""})
				break
	_ocupado = false


func _process(delta: float) -> void:
	_ciumetro.definir(int(GameState.obter("ciume")))
	var mostrar := int(GameState.obter("dia")) >= 1 or bool(GameState.obter("mostrar_ciumetro"))
	_ciumetro.visible = mostrar and not _ui_escondida
	var pular := (_pulando or Input.is_key_pressed(KEY_CTRL)) and _overlay == null
	if _esperando != "fala":
		return
	if _digitando:
		if pular:
			_completar()
			return
		_chars += float(SaveSystem.opcao("velocidade_texto")) * delta
		var n := mini(int(_chars), _total)
		_texto.visible_characters = n
		if _fala["tipo"] == "fala" and n - _ultimo_blip >= 2:
			_ultimo_blip = n
			Audio.blip(_fala["personagem"])
		if n >= _total:
			_completar()
		return
	_tempo += delta
	if pular:
		if _ja_lida or not bool(SaveSystem.opcao("pular_so_lido")) or Roteiro.modo_demo:
			if _tempo >= 0.05:
				_avancar()
		else:
			_pulando = false
	elif _auto and _tempo >= float(SaveSystem.opcao("auto_segundos")) + _total * 0.02:
		_avancar()


func _unhandled_input(event: InputEvent) -> void:
	if _overlay != null:
		return
	if _ui_escondida and (event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed):
		_alternar_ui()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_clique()
			MOUSE_BUTTON_WHEEL_UP:
				_abrir(PainelHistorico.new())
			MOUSE_BUTTON_RIGHT:
				_alternar_ui()
	elif event.is_action_pressed("avancar"):
		_clique()
	elif event.is_action_pressed("menu"):
		_abrir_pausa()
	elif event.is_action_pressed("esconder_ui"):
		_alternar_ui()
	elif event.is_action_pressed("debug") and OS.is_debug_build():
		_abrir(PainelDebug.new())


func _clique() -> void:
	if _esperando == "fala":
		_avancar()
	elif _esperando == "cg":
		_cg_fechado.emit()


func _avancar() -> void:
	if _digitando:
		_completar()
		return
	_esperando = ""
	_indicador.visible = false
	_seguir()


func _completar() -> void:
	_digitando = false
	_texto.visible_characters = -1
	_indicador.visible = true
	_tempo = 0.0


# ================================================================ falas

func _icones(texto: String) -> String:
	for c in ICONES:
		texto = texto.replace(c, "[img=8x8]res://assets/ui/icones/%s.png[/img]" % ICONES[c])
	return texto


func _mostrar_fala(ev: Dictionary) -> void:
	_fala = ev
	var nome := ""
	var cor := Tema.MARROM
	if ev["tipo"] == "fala":
		var id: String = ev["personagem"]
		nome = ev["nome"] if ev["nome"] != "" else Elenco.nome(id)
		if _glitch_nomes:
			nome = "CIDA"
		cor = Elenco.cor(id)
		if ev["emocao"] != "" and _sprites.has(id):
			_definir_emocao(_sprites[id], id, ev["emocao"])
			Roteiro.atualizar_emocao(id, ev["emocao"])
		_plaquinha.add_theme_stylebox_override("panel", Tema.caixa(cor, cor.darkened(0.35), 4, 2, 3))
		_nome.text = nome
		_plaquinha.visible = not _ui_escondida
		_plaquinha.reset_size()
	else:
		_plaquinha.visible = false
	var texto: String = ev["texto"]
	if ev["tipo"] == "narracao":
		texto = "[color=#6b4a3c]%s[/color]" % texto
	_texto.text = _icones(texto)
	_total = _texto.get_total_character_count()
	_texto.visible_characters = 0
	_chars = 0.0
	_ultimo_blip = 0
	_digitando = true
	_indicador.visible = false
	_esperando = "fala"
	var id_fala: String = ev.get("id", "")
	_ja_lida = id_fala != "" and SaveSystem.foi_lida(id_fala)
	if id_fala != "":
		SaveSystem.marcar_lida(id_fala)
	Roteiro.anotar_historico(nome, texto, cor)


func _mostrar_escolhas(ev: Dictionary) -> void:
	_pulando = false
	_esperando = "escolha"
	if ev["pergunta"] != "":
		_plaquinha.visible = false
		_texto.text = "[color=#6b4a3c]%s[/color]" % _icones(ev["pergunta"])
		_texto.visible_characters = -1
	for o in ev["opcoes"]:
		var b := Tema.botao(o["texto"], 16)
		b.custom_minimum_size = Vector2(340, 24)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_escolher.bind(int(o["indice"]), str(o["texto"])))
		_escolhas.add_child(b)
	Audio.tocar_sfx("clique")


func _escolher(indice: int, texto: String) -> void:
	for b in _escolhas.get_children():
		b.queue_free()
	Audio.tocar_sfx("confirma")
	Roteiro.anotar_historico("B3nny", "» " + texto, Elenco.cor("b3nny"))
	Roteiro.motor.escolher(indice)
	_esperando = ""
	_seguir()


# ============================================================ comandos

func _executar(ev: Dictionary) -> void:
	var a: Array = ev["args"]
	match ev["nome"]:
		"bg":
			await _trocar_fundo(a[0], a[1] if a.size() > 1 else "fade")
		"musica":
			Audio.tocar_musica(a[0], float(a[1]) if a.size() > 1 else 1.0)
		"sfx":
			Audio.tocar_sfx(a[0])
		"mostrar":
			_mostrar_sprite(a[0], a[1], a[2], a[3] if a.size() > 3 else "fade")
		"esconder":
			_esconder(a[0])
		"tremer":
			await Transicao.tremer(float(a[0]) if a.size() > 0 else 4.0, float(a[1]) if a.size() > 1 else 0.4)
		"flash":
			var cor: Color = CORES_FLASH.get(a[0], Color.WHITE) if a.size() > 0 else Color.WHITE
			await Transicao.flash(cor, float(a[1]) if a.size() > 1 else 0.2)
		"esperar":
			if not _pulando and not Input.is_key_pressed(KEY_CTRL):
				await get_tree().create_timer(float(a[0])).timeout
		"glitch":
			await _glitch(a)
		"dia":
			await _vinheta_dia(int(a[0]))
			Roteiro.salvar(0)
		"cg":
			await _mostrar_cg(a[0])
		"ingrediente":
			_ingrediente(a[0])
		_:
			push_warning("Comando de palco desconhecido: @%s" % ev["nome"])


func _trocar_fundo(id: String, transicao: String) -> void:
	var tex := Placeholder.textura_fundo(id)
	if transicao == "corte" or _pulando:
		_fundo.texture = tex
		return
	if transicao == "flash":
		await Transicao.flash()
		_fundo.texture = tex
		return
	var novo := TextureRect.new()
	novo.set_anchors_preset(Control.PRESET_FULL_RECT)
	novo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	novo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	novo.texture = tex
	novo.modulate.a = 0.0
	add_child(novo)
	move_child(novo, 1)
	var tw := create_tween()
	tw.tween_property(novo, "modulate:a", 1.0, 0.4)
	await tw.finished
	_fundo.texture = tex
	novo.queue_free()


func _criar_sprite(id: String) -> Control:
	var c := Control.new()
	c.size = Vector2(Elenco.SPRITE_W, Elenco.SPRITE_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("id", id)
	_camada_sprites.add_child(c)
	return c


func _definir_emocao(no: Control, id: String, emocao: String) -> void:
	for f in no.get_children():
		f.queue_free()
	var caminho := Elenco.caminho_sprite(id, emocao)
	if Elenco.tem_sprite(id) and ResourceLoader.exists(caminho):
		var t := TextureRect.new()
		t.texture = load(caminho)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		no.add_child(t)
	else:
		no.add_child(Placeholder.sprite(id, emocao))


func _mostrar_sprite(id: String, emocao: String, posicao: String, efeito: String) -> void:
	var no: Control = _sprites.get(id)
	var novo := no == null
	if novo:
		no = _criar_sprite(id)
		_sprites[id] = no
	_definir_emocao(no, id, emocao)
	var alvo := Vector2(float(Elenco.POSICOES.get(posicao, 320)) - Elenco.SPRITE_W / 2.0, 0.0)
	no.scale = Vector2.ONE
	if posicao == "close":  # dobra o tamanho com o rosto no meio da parte de cima da tela
		no.scale = Vector2(2, 2)
		_camada_sprites.move_child(no, -1)  # quem está de perto fica na frente
		var rosto: Vector2 = Elenco.ROSTO.get(id, Vector2(Elenco.SPRITE_W / 2.0, 70))
		alvo = Vector2(320.0 - rosto.x * 2.0, 130.0 - rosto.y * 2.0)
	if efeito == "nenhum" or _pulando:
		no.position = alvo
		return
	var tw := create_tween()
	if novo:
		match efeito:
			"desliza":
				no.position = Vector2(-260.0 if alvo.x < 200 else 660.0, alvo.y)
				tw.tween_property(no, "position", alvo, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			"pulo":
				no.position = alvo
				tw.tween_property(no, "position:y", alvo.y - 8, 0.1)
				tw.tween_property(no, "position:y", alvo.y, 0.12)
			_:
				no.position = alvo
				no.modulate.a = 0.0
				tw.tween_property(no, "modulate:a", 1.0, 0.25)
	else:
		tw.tween_property(no, "position", alvo, 0.25)
		if efeito == "pulo":
			tw.tween_property(no, "position:y", alvo.y - 8, 0.1)
			tw.tween_property(no, "position:y", alvo.y, 0.12)


func _esconder(id: String) -> void:
	var ids: Array = _sprites.keys() if id == "todos" else [id]
	for i in ids:
		var no: Control = _sprites.get(i)
		if no:
			_sprites.erase(i)
			var tw := create_tween()
			tw.tween_property(no, "modulate:a", 0.0, 0.2)
			tw.tween_callback(no.queue_free)


func _vinheta_dia(dia: int) -> void:
	if _pulando:
		return
	var fundo := ColorRect.new()
	fundo.color = Color(0.12, 0.07, 0.09, 0.0)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var l := Tema.rotulo(Elenco.texto_do_dia(dia), 32, Tema.CREME, true)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	fundo.add_child(l)
	var tw := create_tween()
	tw.tween_property(fundo, "color:a", 0.85, 0.3)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.1)
	tw.tween_property(fundo, "color:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3)
	await tw.finished
	fundo.queue_free()


func _mostrar_cg(id: String) -> void:
	if not Roteiro.modo_demo:
		SaveSystem.registrar_cg(id)
	var t := TextureRect.new()
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var caminho := "res://assets/cgs/%s.png" % id
	t.texture = load(caminho) if ResourceLoader.exists(caminho) else Placeholder.fundo_gerado("arraia_noite")
	t.modulate.a = 0.0
	add_child(t)
	if not ResourceLoader.exists(caminho):
		var l := Tema.rotulo("Ilustração: %s\n(arte provisória)" % id, 16, Tema.CREME, true)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.add_child(l)
	var tw := create_tween()
	tw.tween_property(t, "modulate:a", 1.0, 0.5)
	await tw.finished
	_esperando = "cg"
	await _cg_fechado
	_esperando = ""
	t.queue_free()


func _ingrediente(id: String) -> void:
	var n := 0
	if not Roteiro.modo_demo:
		n = SaveSystem.registrar_ingrediente(id)
	var info: Dictionary = Elenco.INGREDIENTES.get(id, {"nome": id})
	var aviso := PanelContainer.new()
	aviso.add_theme_stylebox_override("panel", Tema.caixa(Tema.ROSA, Tema.MARROM, 6, 2, 6))
	var texto := "Ingrediente secreto encontrado!" + (" (%d/5)" % n if n > 0 else "")
	var l := Tema.rotulo("%s\n%s" % [texto, info["nome"]], 16, Tema.CREME, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.add_child(l)
	aviso.position = Vector2(170, -60)
	add_child(aviso)
	Audio.tocar_sfx("ingrediente")
	var tw := create_tween()
	tw.tween_property(aviso, "position:y", 16.0, 0.3)
	tw.tween_interval(2.4)
	tw.tween_property(aviso, "position:y", -60.0, 0.3)
	tw.tween_callback(aviso.queue_free)


func _glitch(a: Array) -> void:
	var alvo: String = a[0] if a.size() > 0 else "tela"
	var forca := float(a[1]) if a.size() > 1 else 1.0
	var dur := float(a[2]) if a.size() > 2 else 0.6
	match alvo:
		"tela":
			await Transicao.glitch(forca, dur)
		"nomes":
			_glitch_nomes = true
			get_tree().create_timer(dur).timeout.connect(func() -> void: _glitch_nomes = false)
		"menu":
			for k in _botoes_rapidos:
				(_botoes_rapidos[k] as Button).text = "Cidar"
			get_tree().create_timer(dur).timeout.connect(func() -> void:
				for k in _botoes_rapidos:
					(_botoes_rapidos[k] as Button).text = k)
		"ciumetro":
			_ciumetro.glitch = true
			get_tree().create_timer(dur).timeout.connect(func() -> void: _ciumetro.glitch = false)
		"titulo":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_title("Doki Doki Padaria! — a Cida tá vendo")
				get_tree().create_timer(dur).timeout.connect(func() -> void:
					DisplayServer.window_set_title(ProjectSettings.get_setting("application/config/name")))
		"texto":
			var original := _caixa.position
			for i in int(dur / 0.05):
				_caixa.position = original + Vector2(randi_range(-2, 2), randi_range(-1, 1))
				await get_tree().create_timer(0.05).timeout
			_caixa.position = original


# ======================================================= mapa, bilhete, final

func _abrir_mapa(ev: Dictionary) -> void:
	_esperando = "mapa"
	_pulando = false
	Roteiro.salvar(0)
	var mapa := CENA_MAPA.instantiate()
	add_child(mapa)
	mapa.escolhido.connect(func(local: String) -> void:
		mapa.queue_free()
		Roteiro.motor.escolher_local(local, ev["prefixo"])
		_esperando = ""
		_seguir())


func _abrir_bilhete() -> void:
	_esperando = "bilhete"
	_pulando = false
	var b := CENA_BILHETE.instantiate()
	add_child(b)
	b.concluido.connect(func(vencedor: String) -> void:
		b.queue_free()
		Roteiro.motor.concluir_bilhete(vencedor)
		_esperando = ""
		_seguir())


func _ir_final(ev: Dictionary) -> void:
	var n := int(ev["numero"])
	if not Roteiro.modo_demo and n > 0:  # final 0 = fim da demo ou do conteúdo escrito até agora
		SaveSystem.registrar_final(n, str(ev["variacao"]))
	Roteiro.set_meta("final", {"numero": n, "variacao": ev["variacao"], "demo": Roteiro.modo_demo})
	Transicao.trocar_cena("res://cenas/tela_de_final.tscn")


# ======================================================= menus e painéis

func _menu(chave: String) -> void:
	match chave:
		"Auto":
			_auto = not _auto
			_pulando = false
		"Pular":
			_pulando = not _pulando
			_auto = false
		"Histórico":
			_abrir(PainelHistorico.new())
		"Salvar":
			_abrir(PainelSlots.new(true))
		"Carregar":
			_abrir(PainelSlots.new(false))
		"Opções":
			_abrir(PainelOpcoes.new())
	(_botoes_rapidos["Auto"] as Button).modulate = Color(1, 1, 0.6) if _auto else Color.WHITE
	(_botoes_rapidos["Pular"] as Button).modulate = Color(1, 1, 0.6) if _pulando else Color.WHITE


func _abrir(painel: Control) -> void:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = painel
	add_child(painel)
	if painel.has_signal("fechado"):
		painel.fechado.connect(func() -> void: _overlay = null)


func _abrir_pausa() -> void:
	var p := Painel.new("Pausa")
	for item in ["Voltar ao jogo", "Salvar", "Carregar", "Opções", "Histórico", "Menu principal", "Sair do jogo"]:
		var b := Tema.botao(item, 16)
		b.custom_minimum_size = Vector2(200, 24)
		b.pressed.connect(_pausa.bind(item, p))
		p.conteudo.add_child(b)
	_abrir(p)


func _pausa(item: String, p: Painel) -> void:
	match item:
		"Voltar ao jogo":
			p.fechar_painel()
		"Menu principal":
			p.fechar_painel()
			Audio.tocar_musica("parar")
			Transicao.trocar_cena("res://cenas/menu_principal.tscn")
		"Sair do jogo":
			SaveSystem.salvar_persistente()
			get_tree().quit()
		_:
			p.fechar_painel()
			_menu(item)


func _alternar_ui() -> void:
	_ui_escondida = not _ui_escondida
	for n in [_caixa, _menu_rapido, _escolhas]:
		n.visible = not _ui_escondida
	_plaquinha.visible = not _ui_escondida and _fala.get("tipo", "") == "fala" and _esperando == "fala"
