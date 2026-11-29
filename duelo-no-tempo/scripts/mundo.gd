extends Node2D
## Mundo isométrico (estilo hotel em pixel): laboratório e as salas de cada época.

var sala_id := ""
var dados: Dictionary
var largura := 0
var profundidade := 0

var sala: Node2D
var objetos: Node2D
var cursor: Sprite2D
var camera: Camera2D
var jogador: Avatar
var npcs := {}
var astar := AStarGrid2D.new()
var bloqueado := {}
var maquinas: Array = []        # tiles da máquina do tempo / plataforma
var ui: Control
var janela_atual: Control
var chat: LineEdit
var hud_nivel: Label
var hud_vida: BarraPixel
var hud_xp: BarraPixel
var hud_vitorias: Label
var baloes: Array = []
var _acao_id := 0
var _ambiente_t := 6.0
var moveis_info: Array = []      # [{id, tiles, no, sprite}]
var hud_moedas: Label
var _passeio := {}               # id do matemático -> {casa, t}
var _luzes := {}


func _ready() -> void:
	sala_id = Jogo.sala_atual
	if not Jogo.salas.has(sala_id):
		sala_id = "laboratorio"
	dados = Jogo.salas[sala_id]
	if sala_id == "laboratorio" and Jogo.hp < Jogo.hp_max():
		Jogo.curar_tudo()
		Jogo.mensagens.append("Você descansou no laboratório. Energia cheia!")
	Som.musica("musica_exploracao")
	_montar_sala()
	_montar_ui()
	Jogo.salvar()
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree():
		_mostrar_mensagens()


# ================================================================ SALA
func _montar_sala() -> void:
	largura = int(dados.tam[0])
	profundidade = int(dados.tam[1])
	sala = Node2D.new()
	add_child(sala)
	var casca := Sprite2D.new()
	casca.texture = load("res://assets/salas/%s.png" % sala_id)
	casca.centered = false
	var org: Array = dados.casca.origem
	casca.position = -Vector2(float(org[0]), float(org[1]))
	sala.add_child(casca)
	cursor = Sprite2D.new()
	cursor.texture = load("res://assets/ui/cursor.png")
	cursor.centered = false
	cursor.offset = Vector2(-33, -1)
	cursor.visible = false
	sala.add_child(cursor)
	objetos = Node2D.new()
	objetos.y_sort_enabled = true
	sala.add_child(objetos)
	astar.region = Rect2i(0, 0, largura, profundidade)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for m in dados.moveis:
		_colocar_movel(m)
	for n in dados.npcs:
		_colocar_npc(n)
	var inicio := Vector2i(int(dados.inicio[0]), int(dados.inicio[1]))
	if Jogo.tile_retorno.x >= 0 and _livre(Jogo.tile_retorno):
		inicio = Jogo.tile_retorno
	jogador = Avatar.new()
	objetos.add_child(jogador)
	jogador.configurar("aluno", inicio, "SE")
	camera = Camera2D.new()
	var img: Array = dados.casca.img
	camera.position = casca.position + Vector2(float(img[0]), float(img[1])) / 2.0 + Vector2(0, 14)
	add_child(camera)
	camera.make_current()


func _colocar_movel(m: Dictionary) -> void:
	var mid: String = m.id
	var t: Array = m.t
	var meta: Dictionary = Jogo.moveis[mid]
	var w := int(meta.w)
	var d := int(meta.d)
	var no := Node2D.new()
	no.position = Jogo.tile_para_tela(float(t[0]) + w / 2.0, float(t[1]) + d / 2.0)
	var s := Sprite2D.new()
	s.texture = load("res://assets/moveis/%s.png" % mid)
	s.centered = false
	var anc := Vector2(float(meta.ancora[0]), float(meta.ancora[1]))
	s.position = Jogo.tile_para_tela(float(t[0]), float(t[1])) - anc - no.position
	no.add_child(s)
	objetos.add_child(no)
	var andavel := mid == "plataforma_tempo"
	var tiles: Array = []
	for i in w:
		for j in d:
			var tt := Vector2i(int(t[0]) + i, int(t[1]) + j)
			tiles.append(tt)
			if mid in ["maquina_tempo", "plataforma_tempo"]:
				maquinas.append(tt)
			if not andavel:
				_bloquear(tt)
	if Dados.INTERACOES.has(mid):
		moveis_info.append({"id": mid, "tiles": tiles, "no": no, "sprite": s})
	if mid == "maquina_tempo":
		# brilho pulsante no portal
		var b := Sprite2D.new()
		b.texture = load("res://assets/ui/brilho.png")
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		b.material = mat
		b.modulate = Color(0.45, 0.95, 1.0, 0.55)
		b.scale = Vector2(1.6, 1.6)
		b.position = Vector2(0, -52)
		no.add_child(b)
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "modulate:a", 0.25, 1.1)
		tw.tween_property(b, "modulate:a", 0.6, 1.1)


func _colocar_npc(n: Dictionary) -> void:
	var a := Avatar.new()
	objetos.add_child(a)
	var t := Vector2i(int(n.t[0]), int(n.t[1]))
	a.configurar(n.id, t, n.dir)
	a.brilho_olhos = not Jogo.venceu(n.id)
	if Jogo.venceu(n.id):
		a.definir_marcador("vencido")
	elif not Jogo.pode_desafiar(n.id):
		a.definir_marcador("trancado")
	else:
		a.definir_marcador("desafio")
	npcs[n.id] = a
	_passeio[n.id] = {"casa": t, "t": randf_range(3.0, 8.0)}
	a.velocidade = 62.0
	_bloquear(t)


func _bloquear(t: Vector2i) -> void:
	if astar.is_in_boundsv(t):
		astar.set_point_solid(t, true)
		bloqueado[t] = true


func _livre(t: Vector2i) -> bool:
	return astar.is_in_boundsv(t) and not bloqueado.has(t)


# ================================================================ ENTRADA
func _tile_do_mouse() -> Vector2i:
	var p := sala.to_local(get_global_mouse_position())
	var uv := Jogo.tela_para_tile(p)
	return Vector2i(floori(uv.x), floori(uv.y))


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var t := _tile_do_mouse()
		if astar.is_in_boundsv(t):
			cursor.visible = true
			cursor.position = Jogo.tile_para_tela(t.x, t.y)
			cursor.modulate = Color(1, 1, 1, 1) if _livre(t) else Color(1, 0.6, 0.4, 0.8)
		else:
			cursor.visible = false
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if janela_atual and is_instance_valid(janela_atual):
			return
		_clique()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if janela_atual and is_instance_valid(janela_atual):
			if ev.keycode == KEY_ESCAPE:
				_fechar_janela()
			return
		var mapa := {KEY_UP: Vector2i(-1, -1), KEY_W: Vector2i(-1, -1), KEY_DOWN: Vector2i(1, 1), KEY_S: Vector2i(1, 1),
			KEY_LEFT: Vector2i(-1, 1), KEY_A: Vector2i(-1, 1), KEY_RIGHT: Vector2i(1, -1), KEY_D: Vector2i(1, -1)}
		if mapa.has(ev.keycode) and not chat.has_focus():
			_passo_teclado(mapa[ev.keycode])
		elif ev.keycode == KEY_ENTER and not chat.has_focus():
			chat.grab_focus()


func _passo_teclado(dir: Vector2i) -> void:
	if jogador.andando:
		return
	var alvo := jogador.tile + dir
	if not _livre(alvo):
		for alt in [Vector2i(dir.x, 0), Vector2i(0, dir.y)]:
			if _livre(jogador.tile + alt):
				alvo = jogador.tile + alt
				break
	if _livre(alvo):
		_acao_id += 1
		jogador.seguir([alvo])
	else:
		# encostou em algo: interage se for matemático ou máquina
		for id in npcs:
			if npcs[id].tile == jogador.tile + dir:
				_interagir_npc(id)
				return
		if (jogador.tile + dir) in maquinas:
			_abrir_maquina()


func _clique() -> void:
	var p := sala.to_local(get_global_mouse_position())
	for id in npcs:
		if npcs[id].area_clique().has_point(p):
			_ir_ate([npcs[id].tile], func(): _interagir_npc(id))
			return
	var t := _tile_do_mouse()
	if t in maquinas:
		_ir_ate(maquinas, func(): _abrir_maquina(), true)
		return
	var movel := _movel_clicado(p, t)
	if not movel.is_empty():
		_ir_ate(movel.tiles, func(): _interagir_movel(movel))
		return
	if _livre(t):
		_acao_id += 1
		var cam := astar.get_id_path(jogador.tile, t)
		if cam.size() > 1:
			cam.remove_at(0)
			jogador.seguir(Array(cam))


func _ir_ate(alvos: Array, acao: Callable, pode_pisar := false) -> void:
	_acao_id += 1
	var meu_id := _acao_id
	var melhor: Array = []
	var achou := false
	for a in alvos:
		if pode_pisar and _livre(a):
			if a == jogador.tile:
				acao.call()
				return
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var n: Vector2i = a + Vector2i(dx, dy)
				if n == jogador.tile:
					jogador.olhar_para(a)
					acao.call()
					return
				if not _livre(n):
					continue
				var cam := astar.get_id_path(jogador.tile, n)
				if cam.size() > 0 and (not achou or cam.size() < melhor.size()):
					melhor = Array(cam)
					achou = true
	if not achou:
		acao.call()
		return
	melhor.remove_at(0)
	jogador.seguir(melhor)
	if jogador.andando:
		await jogador.chegou
	if meu_id != _acao_id:
		return
	jogador.olhar_para(alvos[0])
	acao.call()


func _process(delta: float) -> void:
	_atualizar_baloes(delta)
	_passear(delta)
	_ambiente_t -= delta
	if _ambiente_t <= 0.0 and not npcs.is_empty():
		_ambiente_t = randf_range(9.0, 16.0)
		var ids := npcs.keys()
		var id: String = ids[randi() % ids.size()]
		var m: Dictionary = Dados.MATEMATICOS[id]
		_balao(m.curto, m.frase, npcs[id], Color(Dados.TIPOS[m.tipo].cor))
		npcs[id].falar(1.6)


# ================================================================ MATEMÁTICOS
func _interagir_npc(id: String) -> void:
	var m: Dictionary = Dados.MATEMATICOS[id]
	var a: Avatar = npcs[id]
	a.olhar_para(jogador.tile)
	a.falar(2.0)
	var venc := Jogo.venceu(id)
	var fala: String = m.fala_derrota if venc else m.fala
	if not Jogo.pode_desafiar(id):
		fala = "Só aceito duelar com quem já venceu os outros 9 matemáticos. Volte depois!"
	_balao(m.curto, fala, a, Color(Dados.TIPOS[m.tipo].cor))
	Som.tocar("clique")
	var tipo: Dictionary = Dados.TIPOS[m.tipo]
	var j := Jogo.janela(m.nome, Vector2(430, 0), Color(tipo.cor).darkened(0.25))
	var corpo: VBoxContainer = j.corpo
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	corpo.add_child(hb)
	hb.add_child(_retrato(id, 2, venc))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)
	info.add_child(Jogo.rotulo(m.datas + "  •  " + m.lugar, Color("4a4458")))
	var linha := HBoxContainer.new()
	linha.add_child(_selo_tipo(m.tipo))
	linha.add_child(Jogo.rotulo("  Nível %d%s" % [m.nivel, "  •  CHEFE FINAL" if m.chefe else ""], Color("1a1026"), true))
	info.add_child(linha)
	var balao := Jogo.rotulo("\"" + fala + "\"", Color("1a1026"))
	balao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	balao.custom_minimum_size = Vector2(300, 0)
	info.add_child(balao)
	var fraco := Jogo.rotulo("Fraco contra: " + Dados.TIPOS[_quem_vence(m.tipo)].nome, Color("2f6f2f"))
	info.add_child(fraco)
	var botoes := HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 6)
	botoes.alignment = BoxContainer.ALIGNMENT_END
	corpo.add_child(botoes)
	if Jogo.pode_desafiar(id):
		var duelar := Jogo.botao("Revanche!" if venc else "Duelar!", "vermelho")
		duelar.pressed.connect(func(): _iniciar_duelo(id))
		botoes.add_child(duelar)
	var curios := Jogo.botao("Curiosidade", "azul")
	curios.pressed.connect(func():
		var f: Array = m.fatos
		balao.text = "Sabia? " + str(f[randi() % f.size()])
		Som.tocar("clique"))
	botoes.add_child(curios)
	if venc:
		var carta := Jogo.botao("Ver carta", "amarelo")
		carta.pressed.connect(func(): _abrir_carta(id))
		botoes.add_child(carta)
	_abrir_janela(j.raiz)


func _quem_vence(tipo: String) -> String:
	for k in Dados.VENCE:
		if Dados.VENCE[k] == tipo:
			return k
	return tipo


func _iniciar_duelo(id: String) -> void:
	Som.tocar("confirmar")
	_fechar_janela()
	Jogo.inimigo_atual = id
	Jogo.tile_retorno = jogador.tile
	Jogo.salvar()
	Jogo.trocar_cena("res://cenas/batalha.tscn", "batalha")


func _retrato(id: String, escala := 2, revelado := true) -> Control:
	var meta: Dictionary = Jogo.personagens[id]
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/personagens/%s.png" % id)
	var qx := 0.0
	at.region = Rect2(qx + 12, 0, 40, 44)
	var moldura := PanelContainer.new()
	moldura.add_theme_stylebox_override("panel", Jogo.estilo(Color("2a2438"), Color("1a1026"), 3, 2, Vector4(2, 2, 2, 2)))
	var tr := TextureRect.new()
	tr.texture = at
	tr.custom_minimum_size = Vector2(40, 44) * escala
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not revelado:
		tr.modulate = Color(1, 1, 1)
	moldura.add_child(tr)
	return moldura


func _selo_tipo(tipo: String) -> Control:
	var t: Dictionary = Dados.TIPOS[tipo]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jogo.estilo(Color(t.cor), Color("1a1026"), 3, 1, Vector4(5, 1, 5, 1)))
	var l := Jogo.rotulo(t.nome.to_upper(), Color("ffffff"), true)
	p.add_child(l)
	return p


# ================================================================ MÁQUINA DO TEMPO
func _abrir_maquina() -> void:
	Som.tocar("confirmar")
	var j := Jogo.janela("MÁQUINA DO TEMPO", Vector2(470, 0), Color("1f7f8a"))
	var corpo: VBoxContainer = j.corpo
	var intro := Jogo.rotulo("Escolha uma época para viajar. Vencer matemáticos libera novas épocas!", Color("1a1026"))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corpo.add_child(intro)
	for sid in ["laboratorio", "grecia", "alexandria", "bagda", "pisa", "seculo19"]:
		if sid == sala_id:
			continue
		var s: Dictionary = Jogo.salas[sid]
		var linha := PanelContainer.new()
		linha.add_theme_stylebox_override("panel", Jogo.estilo(Color("e6e0d2"), Color("8a8494"), 3, 1, Vector4(6, 4, 6, 4)))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		linha.add_child(hb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(Jogo.rotulo(s.nome, Color("1a1026"), true))
		vb.add_child(Jogo.rotulo(str(s.epoca) + "  •  " + str(s.lugar), Color("4a4458")))
		if not s.npcs.is_empty():
			var nomes: Array = []
			var venc := 0
			for n in s.npcs:
				nomes.append(Dados.MATEMATICOS[n.id].curto)
				if Jogo.venceu(n.id):
					venc += 1
			vb.add_child(Jogo.rotulo("%s   (%d/%d vencidos)" % [", ".join(PackedStringArray(nomes)), venc, nomes.size()], Color("2f6f8e")))
		hb.add_child(vb)
		var b: Button
		if Jogo.sala_liberada(sid):
			b = Jogo.botao("Viajar!" if sid != "laboratorio" else "Voltar", "verde")
			b.pressed.connect(func(): _viajar(sid))
		else:
			var falta := int(s.requisito) - Jogo.derrotados.size()
			b = Jogo.botao("Falta vencer %d" % falta, "cinza")
			b.disabled = true
		b.custom_minimum_size = Vector2(96, 26)
		hb.add_child(b)
		corpo.add_child(linha)
	_abrir_janela(j.raiz)


func _viajar(sid: String) -> void:
	_fechar_janela()
	Jogo.sala_atual = sid
	Jogo.tile_retorno = Vector2i(-1, -1)
	if sid != "laboratorio":
		Jogo.mensagens.append("Você chegou: %s (%s)." % [Jogo.salas[sid].nome, Jogo.salas[sid].epoca])
	Jogo.salvar()
	Jogo.trocar_cena("res://cenas/mundo.tscn", "portal")


# ================================================================ INTERFACE
func _montar_ui() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 10
	add_child(camada)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Jogo.tema
	camada.add_child(ui)
	# info da sala (canto superior esquerdo)
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.08, 0.07, 0.14, 0.82), Color("c9a44a"), 4, 2, Vector4(8, 5, 8, 5)))
	info.position = Vector2(8, 8)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	info.add_child(vb)
	vb.add_child(Jogo.rotulo(dados.nome, Color("ffe08a"), true))
	vb.add_child(Jogo.rotulo(str(dados.epoca) + "  •  " + str(dados.lugar), Color("cfd8ff")))
	hud_vitorias = Jogo.rotulo("Matemáticos vencidos: %d/10" % Jogo.derrotados.size(), Color("9fe8a0"))
	vb.add_child(hud_vitorias)
	ui.add_child(info)
	# barra de baixo
	var barra := PanelContainer.new()
	barra.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.09, 0.1, 0.17, 0.94), Color("3a4466"), 0, 2, Vector4(6, 4, 6, 4)))
	barra.position = Vector2(0, 540 - 40)
	barra.size = Vector2(960, 40)
	ui.add_child(barra)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	barra.add_child(hb)
	var botoes := [["maquina", "Máquina do Tempo", func(): _ir_para_maquina()],
		["album", "Álbum de Matemáticos", func(): _abrir_album()],
		["mochila", "Mochila", func(): _abrir_mochila()],
		["loja", "Loja do Tempo", func(): _abrir_loja()],
		["roupa", "Guarda-roupa", func(): _abrir_loja("roupas")],
		["trofeu", "Conquistas", func(): _abrir_conquistas()],
		["ajuda", "Como jogar", func(): _abrir_ajuda()],
		["som" if Jogo.opcoes.som else "sem_som", "Som liga/desliga", null]]
	for b in botoes:
		var bt := TextureButton.new()
		bt.texture_normal = load("res://assets/ui/icone_%s.png" % b[0])
		bt.tooltip_text = b[1]
		bt.custom_minimum_size = Vector2(28, 28)
		bt.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		bt.focus_mode = Control.FOCUS_NONE
		if b[2] != null:
			bt.pressed.connect(b[2])
		else:
			bt.pressed.connect(func():
				Jogo.opcoes.som = not Jogo.opcoes.som
				Jogo.opcoes.musica = Jogo.opcoes.som
				bt.texture_normal = load("res://assets/ui/icone_%s.png" % ("som" if Jogo.opcoes.som else "sem_som"))
				Som.atualizar_musica()
				Jogo.salvar())
		bt.mouse_entered.connect(func(): Som.tocar("blip"))
		hb.add_child(bt)
	chat = LineEdit.new()
	chat.placeholder_text = "Diga algo (Enter)..."
	chat.custom_minimum_size = Vector2(230, 26)
	chat.max_length = 60
	chat.text_submitted.connect(_enviar_chat)
	hb.add_child(chat)
	var espaco := Control.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(espaco)
	var caixa_moedas := HBoxContainer.new()
	caixa_moedas.add_theme_constant_override("separation", 2)
	var ic_moeda := TextureRect.new()
	ic_moeda.texture = load("res://assets/ui/icone_moeda.png")
	ic_moeda.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	caixa_moedas.add_child(ic_moeda)
	hud_moedas = Jogo.rotulo("0", Color("ffd84a"), true, true)
	caixa_moedas.add_child(hud_moedas)
	caixa_moedas.tooltip_text = "Moedas do tempo: ganhe vencendo duelos, no Desafio Relâmpago e descobrindo objetos."
	hb.add_child(caixa_moedas)
	Jogo.moedas_mudaram.connect(_atualizar_hud)
	var status := VBoxContainer.new()
	status.add_theme_constant_override("separation", 2)
	hb.add_child(status)
	hud_nivel = Jogo.rotulo("", Color("ffffff"), true)
	status.add_child(hud_nivel)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 4)
	status.add_child(linha)
	hud_vida = BarraPixel.new()
	hud_vida.custom_minimum_size = Vector2(120, 8)
	linha.add_child(hud_vida)
	hud_xp = BarraPixel.new()
	hud_xp.usar_cores_vida = false
	hud_xp.cor_fixa = Color("5ab4ff")
	hud_xp.custom_minimum_size = Vector2(70, 8)
	linha.add_child(hud_xp)
	_atualizar_hud()


func _atualizar_hud() -> void:
	hud_nivel.text = "Nv. %d   Energia %d/%d" % [Jogo.nivel, Jogo.hp, Jogo.hp_max()]
	hud_vida.definir(Jogo.hp, Jogo.hp_max(), false)
	hud_xp.definir(Jogo.xp, Jogo.xp_para_subir(), false)
	hud_vitorias.text = "Matemáticos vencidos: %d/10" % Jogo.derrotados.size()
	if hud_moedas:
		hud_moedas.text = str(Jogo.moedas)


func _ir_para_maquina() -> void:
	if maquinas.is_empty():
		_abrir_maquina()
	else:
		_ir_ate(maquinas, func(): _abrir_maquina(), true)


func _abrir_janela(c: Control) -> void:
	if not is_inside_tree():
		return
	_fechar_janela()
	janela_atual = c
	ui.add_child(c)
	await get_tree().process_frame
	if is_inside_tree() and is_instance_valid(c):
		c.position = (Vector2(960, 500) - c.size) / 2.0
		c.pivot_offset = c.size / 2.0
		c.scale = Vector2(0.9, 0.9)
		var tw := c.create_tween()
		tw.tween_property(c, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fechar_janela() -> void:
	if janela_atual and is_instance_valid(janela_atual):
		janela_atual.queue_free()
	janela_atual = null


func _mostrar_mensagens() -> void:
	while is_inside_tree() and not Jogo.mensagens.is_empty():
		var texto: String = Jogo.mensagens.pop_front()
		var j := Jogo.janela("Aviso", Vector2(380, 0), Color("6a3fa0"))
		var l := Jogo.rotulo(texto, Color("1a1026"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(350, 0)
		j.corpo.add_child(l)
		var ok := Jogo.botao("OK", "verde")
		ok.size_flags_horizontal = Control.SIZE_SHRINK_END
		ok.custom_minimum_size = Vector2(70, 24)
		j.corpo.add_child(ok)
		var raiz: Control = j.raiz
		ok.pressed.connect(func():
			Som.tocar("confirmar")
			raiz.queue_free())
		_abrir_janela(raiz)
		Som.tocar("item")
		await raiz.tree_exited
	_atualizar_hud()


# ---------------------------------------------------------------- álbum
func _abrir_album() -> void:
	Som.tocar("confirmar")
	var j := Jogo.janela("ÁLBUM DE MATEMÁTICOS  (%d/10)" % Jogo.derrotados.size(), Vector2(560, 0), Color("a3672a"))
	var grade := GridContainer.new()
	grade.columns = 5
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	j.corpo.add_child(grade)
	for id in Dados.ORDEM:
		var m: Dictionary = Dados.MATEMATICOS[id]
		var venc := Jogo.venceu(id)
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(98, 128)
		var cor_t: Color = Dados.TIPOS[m.tipo].cor
		card.add_theme_stylebox_override("normal", Jogo.estilo(cor_t.darkened(0.55) if venc else Color("3a3448"), Color("1a1026"), 4, 2))
		card.add_theme_stylebox_override("hover", Jogo.estilo(cor_t.darkened(0.35) if venc else Color("4a4458"), Color("ffd84a"), 4, 2))
		card.add_theme_stylebox_override("pressed", Jogo.estilo(cor_t.darkened(0.6), Color("ffd84a"), 4, 2))
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vb)
		var r := _retrato(id, 2, venc)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not venc:
			r.modulate = Color(0, 0, 0, 0.85)
		vb.add_child(r)
		var nome := Jogo.rotulo(m.curto if venc else "???", Color("ffffff"), true)
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nome.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nome)
		card.pressed.connect(func():
			if venc:
				_abrir_carta(id)
			else:
				Som.tocar("erro", -6.0))
		card.mouse_entered.connect(func(): Som.tocar("blip"))
		grade.add_child(card)
	var dica := Jogo.rotulo("Vença os matemáticos para revelar suas cartas.", Color("4a4458"))
	j.corpo.add_child(dica)
	_abrir_janela(j.raiz)


func _abrir_carta(id: String) -> void:
	var m: Dictionary = Dados.MATEMATICOS[id]
	var t: Dictionary = Dados.TIPOS[m.tipo]
	var j := Jogo.janela(m.nome, Vector2(560, 0), Color(t.cor).darkened(0.3))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	j.corpo.add_child(hb)
	hb.add_child(_retrato(id, 3, true))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	vb.add_child(Jogo.rotulo(m.datas + "  •  " + m.lugar, Color("4a4458")))
	vb.add_child(_selo_tipo(m.tipo))
	var bio := Jogo.rotulo(m.bio, Color("1a1026"))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size = Vector2(390, 0)
	vb.add_child(bio)
	for f in m.fatos:
		var l := Jogo.rotulo("• " + str(f), Color("2f4f6f"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(390, 0)
		vb.add_child(l)
	var g: Dictionary = Dados.GOLPES[m.ensina]
	vb.add_child(Jogo.rotulo("Golpe aprendido: %s (%s, poder %d)" % [g.nome, Dados.TIPOS[g.tipo].nome, g.poder], Color("a33a3a"), true))
	_abrir_janela(j.raiz)


# ---------------------------------------------------------------- mochila
func _abrir_mochila() -> void:
	Som.tocar("confirmar")
	var j := Jogo.janela("MOCHILA", Vector2(400, 0), Color("c0702a"))
	var lista := VBoxContainer.new()
	j.corpo.add_child(lista)
	_preencher_mochila(lista)
	var golpes_t := Jogo.rotulo("Seus golpes:", Color("1a1026"), true)
	j.corpo.add_child(golpes_t)
	for tipo in ["aritmetica", "geometria", "algebra", "logica"]:
		var g: Dictionary = Dados.GOLPES[Jogo.golpe_do_tipo(tipo)]
		var linha := HBoxContainer.new()
		linha.add_child(_selo_tipo(tipo))
		linha.add_child(Jogo.rotulo("  %s  (poder %d)" % [g.nome, g.poder], Color("1a1026")))
		j.corpo.add_child(linha)
	_abrir_janela(j.raiz)


func _preencher_mochila(lista: VBoxContainer) -> void:
	for c in lista.get_children():
		c.queue_free()
	for item in Dados.ITENS:
		var qtd := int(Jogo.itens.get(item, 0))
		var d: Dictionary = Dados.ITENS[item]
		var hb := HBoxContainer.new()
		var l := Jogo.rotulo("%s  x%d\n%s" % [d.nome, qtd, d.desc], Color("1a1026") if qtd > 0 else Color("8a8494"))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(l)
		if int(d.cura) > 0:
			var usar := Jogo.botao("Usar", "verde")
			usar.disabled = qtd <= 0 or Jogo.hp >= Jogo.hp_max()
			usar.pressed.connect(func():
				Jogo.itens[item] = int(Jogo.itens[item]) - 1
				Jogo.hp = mini(Jogo.hp_max(), Jogo.hp + int(d.cura))
				Som.tocar("cura")
				_atualizar_hud()
				Jogo.salvar()
				_preencher_mochila(lista))
			hb.add_child(usar)
		lista.add_child(hb)


# ---------------------------------------------------------------- ajuda
func _abrir_ajuda() -> void:
	Som.tocar("confirmar")
	var j := Jogo.janela("COMO JOGAR", Vector2(520, 0), Color("2f8a4a"))
	for sec in Dados.AJUDA:
		j.corpo.add_child(Jogo.rotulo(sec[0], Color("2f6f8e"), true))
		var l := Jogo.rotulo(sec[1], Color("1a1026"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(490, 0)
		j.corpo.add_child(l)
	var ciclo := HBoxContainer.new()
	ciclo.add_theme_constant_override("separation", 4)
	for tipo in ["algebra", "geometria", "aritmetica", "logica", "algebra"]:
		ciclo.add_child(_selo_tipo(tipo))
		ciclo.add_child(Jogo.rotulo("→", Color("1a1026"), true))
	ciclo.get_child(ciclo.get_child_count() - 1).queue_free()
	j.corpo.add_child(ciclo)
	_abrir_janela(j.raiz)


# ================================================================ BALÕES DE CHAT
func _enviar_chat(texto: String) -> void:
	chat.text = ""
	chat.release_focus()
	texto = texto.strip_edges()
	if texto == "":
		return
	_balao("Você", texto, jogador, Color("e0832f"))
	jogador.falar(1.2)
	Som.tocar("texto")
	# os matemáticos reagem a algumas palavras
	var baixo := texto.to_lower()
	for id in npcs:
		var m: Dictionary = Dados.MATEMATICOS[id]
		if baixo.contains(m.curto.to_lower()) or baixo.contains("oi") or baixo.contains("olá"):
			var a: Avatar = npcs[id]
			await get_tree().create_timer(0.8).timeout
			_balao(m.curto, "Olá, viajante do tempo! " + m.frase, a, Color(Dados.TIPOS[m.tipo].cor))
			a.falar(1.5)
			break


func _balao(nome: String, texto: String, quem: Avatar, cor: Color) -> void:
	var linhas := ceili(float((nome.length() + texto.length()) * 6 + 30) / 320.0)
	for b in baloes:
		b.alvo_y -= 12.0 * linhas + 14.0
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jogo.estilo(Color("ffffff"), Color("1a1026"), 5, 2, Vector4(6, 3, 6, 3)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	p.add_child(hb)
	var cab := ColorRect.new()
	cab.color = cor
	cab.custom_minimum_size = Vector2(6, 10)
	hb.add_child(cab)
	hb.add_child(Jogo.rotulo(nome + ":", Color("1a1026"), true))
	var l := Jogo.rotulo(texto, Color("1a1026"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(mini(300, 7 * texto.length()), 0)
	hb.add_child(l)
	ui.add_child(p)
	var tela := get_viewport().get_canvas_transform() * quem.global_position
	var b := {"no": p, "x": tela.x, "alvo_y": tela.y - 132.0, "vida": 7.0}
	p.position = Vector2(tela.x, tela.y - 120.0)
	p.modulate.a = 0.0
	baloes.append(b)


func _atualizar_baloes(delta: float) -> void:
	var vivos: Array = []
	for b in baloes:
		var p: PanelContainer = b.no
		if not is_instance_valid(p):
			continue
		b.vida -= delta
		var x := clampf(b.x - p.size.x / 2.0, 4.0, 956.0 - p.size.x)
		p.position.x = x
		p.position.y = lerpf(p.position.y, b.alvo_y, 8.0 * delta)
		if b.vida < 1.0:
			p.modulate.a = maxf(0.0, b.vida)
		else:
			p.modulate.a = minf(1.0, p.modulate.a + delta * 6.0)
		if b.vida <= 0.0:
			p.queue_free()
		else:
			vivos.append(b)
	baloes = vivos


# ================================================================ OBJETOS INTERATIVOS
func _movel_clicado(p: Vector2, t: Vector2i) -> Dictionary:
	for info in moveis_info:
		if t in info.tiles:
			return info
	if _livre(t):
		return {}
	var melhor: Dictionary = {}
	var melhor_y := -INF
	for info in moveis_info:
		var s: Sprite2D = info.sprite
		var no: Node2D = info.no
		var r := Rect2(no.position + s.position, s.texture.get_size())
		if r.has_point(p) and no.position.y > melhor_y:
			melhor = info
			melhor_y = no.position.y
	return melhor


func _interagir_movel(info: Dictionary) -> void:
	var mid: String = info.id
	var dados_i: Dictionary = Dados.INTERACOES[mid]
	var efeito: String = dados_i.efeito
	var textos: Array = dados_i.textos
	var texto := ""
	if not textos.is_empty():
		texto = str(textos[randi() % textos.size()])
	var t0: Vector2i = info.tiles[0]
	var chave := "%s:%s:%d,%d" % [sala_id, mid, t0.x, t0.y]
	var no: Node2D = info.no
	Som.tocar("clique")
	match efeito:
		"computador":
			_abrir_computador()
		"guarda_roupa":
			_abrir_loja("roupas")
		"dormir":
			Jogo.curar_tudo()
			_atualizar_hud()
			Som.tocar("cura")
			_zzz(no)
		"livro":
			if texto == "":
				texto = "Você leu: " + str(Dados.CURIOSIDADES_LIVRO[randi() % Dados.CURIOSIDADES_LIVRO.size()])
			_sacudir(no)
		"eureka":
			_particulas(no.position + Vector2(0, -24), Color("7fd8ff"), 40, Vector2(0, -1), 70.0, 380.0, 0.9)
			Som.tocar("acerto")
			jogador.pular()
			Jogo.desbloquear("eureka")
		"balancar":
			_sacudir(no)
		"girar":
			_girar(no)
		"abaco":
			_pergunta_rapida()
		"luz":
			_alternar_luz(no)
		"coelhos":
			_soltar_coelhos(info)
			Jogo.desbloquear("coelhos")
		"brilho":
			_particulas(no.position + Vector2(0, -50), Color("ffe08a"), 24, Vector2(0, -1), 180.0, 60.0, 1.0)
			Som.tocar("item", -6.0)
		"maquina":
			_sacudir(no, true)
			_particulas(no.position + Vector2(0, -70), Color("cfd8e0"), 26, Vector2(0, -1), 40.0, -40.0, 1.6, 3.0)
			Som.tocar("confirmar", -4.0, 0.7)
		"lanche":
			Jogo.hp = mini(Jogo.hp_max(), Jogo.hp + 10)
			_atualizar_hud()
			Som.tocar("cura")
	if texto != "" and not (efeito in ["computador", "guarda_roupa", "abaco"]):
		_balao("Você", texto, jogador, Color("e0832f"))
		jogador.falar(1.4)
	if Jogo.descobrir(chave):
		Jogo.ganhar_moedas(2)
		_texto_flutuante(no.position + Vector2(0, -70), "+2 moedas!", Color("ffd84a"))
		Som.tocar("item", -4.0)
		jogador.pular()
		Jogo.salvar()


func _sacudir(no: Node2D, forte := false) -> void:
	var a := 0.09 if forte else 0.06
	var tw := no.create_tween()
	var vezes := 3 if forte else 1
	for i in vezes:
		tw.tween_property(no, "scale", Vector2(1.0 + a, 1.0 - a), 0.07)
		tw.tween_property(no, "scale", Vector2(1.0 - a * 0.6, 1.0 + a * 0.6), 0.07)
	tw.tween_property(no, "scale", Vector2.ONE, 0.12)


func _girar(no: Node2D) -> void:
	var tw := no.create_tween()
	for i in 3:
		tw.tween_property(no, "scale:x", -1.0, 0.09)
		tw.tween_property(no, "scale:x", 1.0, 0.09)


func _particulas(pos: Vector2, cor: Color, n: int, direcao: Vector2, espalhar: float, gravidade: float,
		vida: float, escala := 1.5) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.amount = n
	p.lifetime = vida
	p.explosiveness = 0.85
	p.direction = direcao
	p.spread = espalhar
	p.gravity = Vector2(0, gravidade)
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 140.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = escala
	p.texture = load("res://assets/ui/faisca.png")
	p.color = cor
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	sala.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _texto_flutuante(pos: Vector2, texto: String, cor: Color) -> void:
	var l := Jogo.rotulo(texto, cor, true)
	l.add_theme_color_override("font_outline_color", Color("1a1026"))
	l.add_theme_constant_override("outline_size", 3)
	l.position = pos - Vector2(28, 0)
	sala.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 34.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


func _zzz(no: Node2D) -> void:
	for i in 3:
		_texto_flutuante(no.position + Vector2(10 + i * 8, -40 - i * 6), "Z", Color("cfe6ff"))
		await get_tree().create_timer(0.35).timeout
	Jogo.avisar("Energia cheia depois do cochilo!", Color("6dff9e"))


func _alternar_luz(no: Node2D) -> void:
	if _luzes.has(no) and is_instance_valid(_luzes[no]):
		_luzes[no].queue_free()
		_luzes.erase(no)
		return
	var b := Sprite2D.new()
	b.texture = load("res://assets/ui/brilho.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	b.material = mat
	b.modulate = Color(1.0, 0.8, 0.4, 0.75)
	b.scale = Vector2(1.5, 1.5)
	b.position = Vector2(0, -52)
	no.add_child(b)
	_luzes[no] = b
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "modulate:a", 0.5, 0.5)
	tw.tween_property(b, "modulate:a", 0.8, 0.4)


func _soltar_coelhos(info: Dictionary) -> void:
	var no: Node2D = info.no
	var origem: Vector2i = info.tiles[0]
	var tex: Texture2D = load("res://assets/ui/coelho.png")
	var ondas := [1, 1, 2, 3, 5]
	_balao("Fibonacci", "Olha os coelhos! 1, 1, 2, 3, 5... cada mês é a soma dos dois anteriores!", jogador, Color("43d17a"))
	for k in ondas.size():
		var n: int = ondas[k]
		_texto_flutuante(no.position + Vector2(0, -56), str(n), Color("ffffff"))
		for i in n:
			var holder := Node2D.new()
			holder.position = Jogo.tile_para_tela(origem.x + 0.5, origem.y + 1.3) + Vector2(randf_range(-6, 6), 0)
			var c := Sprite2D.new()
			c.texture = tex
			c.hframes = 2
			c.centered = false
			c.offset = Vector2(-12, -21)
			holder.add_child(c)
			objetos.add_child(holder)
			_pular_coelho(holder, c)
		Som.tocar("blip", -4.0, 1.5)
		await get_tree().create_timer(0.7).timeout


func _pular_coelho(holder: Node2D, c: Sprite2D) -> void:
	for h in randi_range(5, 8):
		if not is_instance_valid(holder):
			return
		var alvo := holder.position + Vector2(randf_range(-42, 42), randf_range(-12, 26))
		var uv := Jogo.tela_para_tile(alvo)
		if uv.x < 0.4 or uv.y < 0.4 or uv.x > largura - 0.4 or uv.y > profundidade - 0.4:
			continue
		c.frame = 1
		var tw := holder.create_tween().set_parallel(true)
		tw.tween_property(holder, "position", alvo, 0.3)
		tw.tween_property(c, "position:y", -10.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(c, "position:y", 0.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		if not is_instance_valid(holder):
			return
		c.frame = 0
		await get_tree().create_timer(randf_range(0.15, 0.5)).timeout
	if is_instance_valid(holder):
		var tw2 := holder.create_tween()
		tw2.tween_property(holder, "modulate:a", 0.0, 0.5)
		tw2.tween_callback(holder.queue_free)


func _pergunta_rapida() -> void:
	var a := randi_range(3, 15)
	var b := randi_range(3, 15)
	var resp := a + b
	var j := Jogo.janela("ÁBACO", Vector2(360, 0), Color("a3672a"))
	j.corpo.add_child(Jogo.rotulo("Conta rápida no ábaco:", Color("4a4458")))
	j.corpo.add_child(Jogo.rotulo("%d + %d = ?" % [a, b], Color("1a1026"), true, true))
	var grade := HBoxContainer.new()
	grade.add_theme_constant_override("separation", 6)
	j.corpo.add_child(grade)
	var fb := Jogo.rotulo("Acerte para ganhar 1 moeda!", Color("4a4458"))
	j.corpo.add_child(fb)
	var botoes: Array = []
	for o in Problemas.opcoes(resp):
		var bt := Jogo.botao(str(o), "amarelo", true)
		bt.custom_minimum_size = Vector2(70, 40)
		var val := int(o)
		bt.pressed.connect(func():
			for x in botoes:
				x.disabled = true
			if val == resp:
				Som.tocar("acerto")
				fb.text = "Certo! +1 moeda. Clique no ábaco de novo para outra conta."
				fb.add_theme_color_override("font_color", Color("2f8a4a"))
				Jogo.ganhar_moedas(1)
				jogador.pular()
			else:
				Som.tocar("erro")
				fb.text = "Quase! %d + %d = %d." % [a, b, resp]
				fb.add_theme_color_override("font_color", Color("b03a3a")))
		grade.add_child(bt)
		botoes.append(bt)
	_abrir_janela(j.raiz)


# ================================================================ PASSEIO DOS MATEMÁTICOS
func _passear(delta: float) -> void:
	if janela_atual and is_instance_valid(janela_atual):
		return
	for id in npcs:
		var a: Avatar = npcs[id]
		var info: Dictionary = _passeio[id]
		var perto := Vector2(a.tile).distance_to(Vector2(jogador.tile)) <= 2.5
		if perto:
			if not a.andando:
				a.olhar_para(jogador.tile)
			continue
		if a.andando:
			continue
		info.t -= delta
		if info.t > 0.0:
			continue
		info.t = randf_range(5.0, 11.0)
		var casa: Vector2i = info.casa
		var opcoes: Array = []
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				var c := casa + Vector2i(dx, dy)
				if c != a.tile and c != jogador.tile and _livre(c):
					opcoes.append(c)
		if opcoes.is_empty():
			continue
		var destino: Vector2i = opcoes[randi() % opcoes.size()]
		astar.set_point_solid(a.tile, false)
		bloqueado.erase(a.tile)
		var cam := astar.get_id_path(a.tile, destino)
		if cam.size() < 2 or cam.size() > 5:
			_bloquear(a.tile)
			continue
		cam.remove_at(0)
		_bloquear(destino)
		a.seguir(Array(cam))


# ================================================================ LOJA, GUARDA-ROUPA, CONQUISTAS, COMPUTADOR
func _abrir_computador() -> void:
	var j := Jogo.janela("COMPUTADOR DO LABORATÓRIO", Vector2(400, 0), Color("2f6f8e"))
	j.corpo.add_child(Jogo.rotulo("DESAFIO RELÂMPAGO", Color("1a1026"), true, true))
	var l := Jogo.rotulo("Resolva o máximo de contas em 60 segundos! Acertos seguidos valem mais. Cada ponto vira uma moeda.", Color("1a1026"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(370, 0)
	j.corpo.add_child(l)
	j.corpo.add_child(Jogo.rotulo("Seu recorde: %d pontos" % Jogo.recorde_desafio, Color("a3672a"), true))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	j.corpo.add_child(hb)
	var jogar := Jogo.botao("JOGAR!", "verde", true)
	jogar.pressed.connect(func():
		Som.tocar("confirmar")
		_fechar_janela()
		Jogo.tile_retorno = jogador.tile
		Jogo.salvar()
		Jogo.trocar_cena("res://cenas/desafio.tscn", "fade"))
	hb.add_child(jogar)
	var loja := Jogo.botao("Loja do Tempo", "vermelho", true)
	loja.pressed.connect(func(): _abrir_loja())
	hb.add_child(loja)
	_abrir_janela(j.raiz)


func _abrir_loja(aba := "itens") -> void:
	Som.tocar("confirmar")
	var j := Jogo.janela("LOJA DO TEMPO", Vector2(580, 0), Color("b8312f"))
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 6)
	j.corpo.add_child(topo)
	var b_itens := Jogo.botao("Itens", "amarelo" if aba == "itens" else "cinza")
	b_itens.pressed.connect(func(): _abrir_loja("itens"))
	topo.add_child(b_itens)
	var b_roupas := Jogo.botao("Roupas", "amarelo" if aba == "roupas" else "cinza")
	b_roupas.pressed.connect(func(): _abrir_loja("roupas"))
	topo.add_child(b_roupas)
	var esp := Control.new()
	esp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(esp)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/icone_moeda.png")
	topo.add_child(ic)
	topo.add_child(Jogo.rotulo("%d moedas" % Jogo.moedas, Color("a3672a"), true, true))
	if aba == "itens":
		for item in Dados.PRECOS:
			var d: Dictionary = Dados.ITENS[item]
			var preco := int(Dados.PRECOS[item])
			var linha := PanelContainer.new()
			linha.add_theme_stylebox_override("panel", Jogo.estilo(Color("e6e0d2"), Color("8a8494"), 3, 1, Vector4(6, 4, 6, 4)))
			var hb := HBoxContainer.new()
			linha.add_child(hb)
			var info := Jogo.rotulo("%s  (você tem %d)\n%s" % [d.nome, int(Jogo.itens.get(item, 0)), d.desc], Color("1a1026"))
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info)
			var comprar := Jogo.botao("Comprar: %d" % preco, "verde")
			comprar.disabled = Jogo.moedas < preco
			comprar.pressed.connect(func():
				if Jogo.gastar_moedas(preco):
					Jogo.itens[item] = int(Jogo.itens.get(item, 0)) + 1
					Som.tocar("item")
					Jogo.salvar()
					_abrir_loja("itens"))
			hb.add_child(comprar)
			j.corpo.add_child(linha)
	else:
		var grade := GridContainer.new()
		grade.columns = 3
		grade.add_theme_constant_override("h_separation", 8)
		grade.add_theme_constant_override("v_separation", 8)
		j.corpo.add_child(grade)
		for rid in Dados.ROUPAS:
			var r: Dictionary = Dados.ROUPAS[rid]
			var card := PanelContainer.new()
			var vestindo: bool = Jogo.roupa_atual == rid
			card.add_theme_stylebox_override("panel", Jogo.estilo(Color("fff4d2") if vestindo else Color("e6e0d2"), Color("c9a44a") if vestindo else Color("8a8494"), 4, 2, Vector4(6, 4, 6, 6)))
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", 3)
			card.add_child(vb)
			var at := AtlasTexture.new()
			var caminho := "res://assets/personagens/aluno.png" if rid == "classico" else "res://assets/personagens/aluno_%s.png" % rid
			at.atlas = load(caminho)
			at.region = Rect2(8, 0, 48, 100)
			var tr := TextureRect.new()
			tr.texture = at
			tr.custom_minimum_size = Vector2(48, 100)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			vb.add_child(tr)
			var nome := Jogo.rotulo(r.nome, Color("1a1026"), true)
			nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(nome)
			var desc := Jogo.rotulo(r.desc, Color("4a4458"))
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.custom_minimum_size = Vector2(160, 0)
			desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(desc)
			var bt: Button
			if vestindo:
				bt = Jogo.botao("Vestindo", "cinza")
				bt.disabled = true
			elif Jogo.roupas.has(rid):
				bt = Jogo.botao("Vestir", "azul")
				bt.pressed.connect(func(): _vestir(rid))
			else:
				var preco := int(r.preco)
				bt = Jogo.botao("Comprar: %d" % preco, "verde")
				bt.disabled = Jogo.moedas < preco
				bt.pressed.connect(func():
					if Jogo.gastar_moedas(preco):
						Jogo.roupas.append(rid)
						Jogo.desbloquear("estilo")
						_vestir(rid))
			vb.add_child(bt)
			grade.add_child(card)
	_abrir_janela(j.raiz)


func _vestir(rid: String) -> void:
	Jogo.roupa_atual = rid
	Jogo.salvar()
	jogador.trocar_textura(Jogo.caminho_sprite_aluno())
	jogador.pular()
	Som.tocar("nivel")
	_particulas(jogador.position + Vector2(0, -50), Color("ffd84a"), 30, Vector2(0, -1), 180.0, 80.0, 1.0)
	_abrir_loja("roupas")


func _abrir_conquistas() -> void:
	Som.tocar("confirmar")
	var j := Jogo.janela("CONQUISTAS  (%d/%d)" % [Jogo.conquistas.size(), Dados.CONQUISTAS.size()], Vector2(500, 0), Color("a3672a"))
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 6)
	j.corpo.add_child(grade)
	for id in Dados.CONQUISTAS:
		var c: Dictionary = Dados.CONQUISTAS[id]
		var tem := Jogo.conquistas.has(id)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Jogo.estilo(Color("fff4d2") if tem else Color("dcd6c8"), Color("c9a44a") if tem else Color("8a8494"), 4, 2, Vector4(6, 4, 6, 4)))
		p.custom_minimum_size = Vector2(236, 0)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		p.add_child(hb)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/ui/icone_trofeu.png")
		ic.modulate = Color(1, 1, 1) if tem else Color(0.2, 0.2, 0.25, 0.6)
		hb.add_child(ic)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		hb.add_child(vb)
		vb.add_child(Jogo.rotulo(c.nome, Color("1a1026") if tem else Color("5a5468"), true))
		var d := Jogo.rotulo("%s  (+%d)" % [c.desc, int(c.moedas)], Color("4a4458"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(190, 0)
		vb.add_child(d)
		grade.add_child(p)
	_abrir_janela(j.raiz)
