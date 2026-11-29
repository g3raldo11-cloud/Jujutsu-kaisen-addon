extends Node2D
## Duelo matemático estilo "batalha de monstrinhos", com visual inspirado no Dead Cells
## (cenário escuro, brilhos, faíscas, tremor de tela e números de dano).

signal escolha(valor)
signal avancar

const SHADER_FLASH := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor : source_color = vec4(1.0);
void fragment() {
	vec4 c = COLOR;
	COLOR = vec4(mix(c.rgb, cor.rgb, flash), c.a);
}
"""

var id_inimigo := "tales"
var m: Dictionary
var nivel_inimigo := 1
var hp_inimigo := 1
var hp_max_inimigo := 1
var atk_inimigo := 10
var def_inimigo := 10
var revanche := false

var palco: Node2D
var fundo: Sprite2D
var inimigo: Sprite2D
var jogador: Sprite2D
var efeitos: Node2D
var brilhos_olhos: Array = []
var ui: Control
var texto: Label
var seta: Label
var menu: GridContainer
var caixa: PanelContainer
var info_inimigo: Dictionary = {}
var info_jogador: Dictionary = {}
var popup: PanelContainer
var flash_tela: ColorRect

var _t := 0.0
var _tremor := 0.0
var _regua := false
var _cafe := false
var _problema_ativo := false
var _problema: Dictionary = {}
var _entrada := ""
var _visor: Label
var _tempo := 0.0
var _tempo_max := 0.0
var _barra_tempo: BarraPixel
var _botoes_opcao: Array = []
var _base_inimigo := Vector2(700, 262)
var _base_jogador := Vector2(238, 606)
var _esperando_avanco := false
var _botao_voltar: Button

# diversão: combo, Golpe do Tempo, falas, dica, fase 2
var combo := 0
var energia := 0.0
var _erros := 0
var _fase2 := false
var _usou_dica := false
var _disse_pouca_vida := false
var _aura: Sprite2D
var _aura_inimigo: Sprite2D
var _rotulo_combo: Label
var _botao_especial: Button
var _balao_inimigo: PanelContainer
var _escurecer: ColorRect
var _dica_callable: Callable
var _botoes_quiz: Array = []


func _ready() -> void:
	id_inimigo = Jogo.inimigo_atual if Jogo.inimigo_atual != "" else "tales"
	m = Dados.MATEMATICOS[id_inimigo]
	nivel_inimigo = int(m.nivel)
	revanche = Jogo.venceu(id_inimigo)
	hp_max_inimigo = 46 + 16 * nivel_inimigo
	if m.chefe:
		hp_max_inimigo = int(hp_max_inimigo * 1.5)
	hp_inimigo = hp_max_inimigo
	atk_inimigo = 11 + 2 * nivel_inimigo
	def_inimigo = 10 + 2 * nivel_inimigo
	if Jogo.hp <= 0:
		Jogo.hp = Jogo.hp_max()
	Som.musica("musica_batalha")
	_montar_palco()
	_montar_ui()
	_fluxo()


# ================================================================ CENÁRIO
func _montar_palco() -> void:
	palco = Node2D.new()
	add_child(palco)
	fundo = Sprite2D.new()
	fundo.texture = load("res://assets/batalha/%s.png" % m.fundo)
	fundo.centered = false
	fundo.scale = Vector2(2, 2)
	palco.add_child(fundo)
	_particulas_ambiente()
	_simbolos_flutuantes()
	_escurecer = ColorRect.new()
	_escurecer.color = Color(0.02, 0.0, 0.06, 0.0)
	_escurecer.size = Vector2(960, 540)
	_escurecer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	palco.add_child(_escurecer)
	var plat_i := Sprite2D.new()
	plat_i.texture = load("res://assets/ui/plataforma_inimigo.png")
	plat_i.position = _base_inimigo + Vector2(0, 4)
	palco.add_child(plat_i)
	_brilho(palco, _base_inimigo + Vector2(0, 2), Color(Dados.TIPOS[m.tipo].cor), 3.2, 0.35, true)
	var plat_j := Sprite2D.new()
	plat_j.texture = load("res://assets/ui/plataforma_jogador.png")
	plat_j.position = Vector2(238, 432)
	palco.add_child(plat_j)
	inimigo = Sprite2D.new()
	inimigo.texture = load("res://assets/personagens/%s.png" % id_inimigo)
	inimigo.hframes = int(Jogo.personagens[id_inimigo].quadros)
	inimigo.frame = 7
	inimigo.centered = false
	inimigo.offset = Vector2(-32, -100)
	inimigo.scale = Vector2(2, 2)
	inimigo.position = _base_inimigo + Vector2(400, 0)
	inimigo.material = _material_flash()
	palco.add_child(inimigo)
	var cor_brilho := Color(Jogo.personagens[id_inimigo].cor_brilho)
	for i in 2:
		var s := _brilho(inimigo, Vector2.ZERO, cor_brilho, 0.22, 0.9, false)
		brilhos_olhos.append(s)
	jogador = Sprite2D.new()
	jogador.texture = load(Jogo.caminho_sprite_aluno())
	jogador.hframes = int(Jogo.personagens["aluno"].quadros)
	jogador.frame = 7
	jogador.centered = false
	jogador.offset = Vector2(-32, -100)
	jogador.scale = Vector2(3, 3)
	jogador.position = _base_jogador + Vector2(-420, 0)
	jogador.material = _material_flash()
	palco.add_child(jogador)
	_aura = _brilho(jogador, Vector2(0, -52), Color(1.0, 0.55, 0.15), 1.4, 0.0, false)
	_aura.show_behind_parent = true
	_aura_inimigo = _brilho(inimigo, Vector2(0, -50), Color(1.0, 0.82, 0.3), 1.5, 0.0, false)
	_aura_inimigo.show_behind_parent = true
	efeitos = Node2D.new()
	palco.add_child(efeitos)


func _material_flash() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER_FLASH
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _brilho(pai: Node, pos: Vector2, cor: Color, escala: float, alfa: float, pulsar: bool) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://assets/ui/brilho.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	s.modulate = Color(cor.r, cor.g, cor.b, alfa)
	s.scale = Vector2(escala, escala * 0.45) if pulsar else Vector2(escala, escala)
	s.position = pos
	pai.add_child(s)
	if pulsar:
		var tw := s.create_tween().set_loops()
		tw.tween_property(s, "modulate:a", alfa * 0.45, 1.2)
		tw.tween_property(s, "modulate:a", alfa, 1.2)
	return s


func _particulas_ambiente() -> void:
	var p := CPUParticles2D.new()
	p.amount = 46
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(500, 20)
	p.position = Vector2(480, 560)
	p.direction = Vector2(0.15, -1)
	p.spread = 25.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 38.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var quente: bool = m.fundo in ["grecia", "alexandria", "londres"]
	p.color = Color(1.0, 0.7, 0.35, 0.8) if quente else Color(0.6, 0.85, 1.0, 0.7)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.add_point(0.2, Color(1, 1, 1, 1))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = grad
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	palco.add_child(p)


func _simbolos_flutuantes() -> void:
	var simbolos := ["π", "√", "∞", "Σ", "+", "×", "÷", "=", "x", "²", "θ", "%"]
	for i in 10:
		var l := Label.new()
		l.text = simbolos[i % simbolos.size()]
		l.add_theme_font_override("font", Jogo.fonte_2x)
		l.add_theme_font_size_override("font_size", 24)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.10))
		l.position = Vector2(randf_range(20, 920), randf_range(30, 360))
		palco.add_child(l)
		var tw := l.create_tween().set_loops()
		var d := randf_range(5.0, 9.0)
		tw.tween_property(l, "position:y", l.position.y - 22, d).set_trans(Tween.TRANS_SINE)
		tw.tween_property(l, "position:y", l.position.y, d).set_trans(Tween.TRANS_SINE)


# ================================================================ INTERFACE
func _painel_escuro(borda := Color("c9a44a")) -> StyleBoxFlat:
	return Jogo.estilo(Color(0.06, 0.05, 0.11, 0.9), borda, 4, 2, Vector4(10, 6, 10, 6))


func _montar_ui() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 5
	add_child(camada)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Jogo.tema
	camada.add_child(ui)
	info_inimigo = _caixa_info(Vector2(18, 16), m.nome.to_upper(), nivel_inimigo, m.tipo, false)
	info_jogador = _caixa_info(Vector2(612, 300), "VOCÊ", Jogo.nivel, "", true)
	_atualizar_infos(false)
	caixa = PanelContainer.new()
	caixa.add_theme_stylebox_override("panel", _painel_escuro())
	caixa.position = Vector2(8, 412)
	caixa.size = Vector2(944, 120)
	caixa.custom_minimum_size = Vector2(944, 120)
	ui.add_child(caixa)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	caixa.add_child(hb)
	texto = Label.new()
	texto.add_theme_font_override("font", Jogo.fonte_2x)
	texto.add_theme_font_size_override("font_size", 24)
	texto.add_theme_color_override("font_color", Color("f4ecd8"))
	texto.add_theme_constant_override("line_spacing", 2)
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.custom_minimum_size = Vector2(560, 100)
	texto.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	hb.add_child(texto)
	menu = GridContainer.new()
	menu.columns = 2
	menu.add_theme_constant_override("h_separation", 8)
	menu.add_theme_constant_override("v_separation", 8)
	hb.add_child(menu)
	_botao_voltar = Jogo.botao("< Voltar (Esc)", "cinza")
	_botao_voltar.position = Vector2(24, 492)
	_botao_voltar.custom_minimum_size = Vector2(150, 26)
	_botao_voltar.visible = false
	_botao_voltar.pressed.connect(func(): escolha.emit(""))
	ui.add_child(_botao_voltar)
	_botao_especial = Jogo.botao("⚡ GOLPE DO TEMPO! (G)", "azul", true)
	_botao_especial.position = Vector2(24, 466)
	_botao_especial.custom_minimum_size = Vector2(330, 40)
	_botao_especial.visible = false
	_botao_especial.pressed.connect(func(): escolha.emit("especial"))
	ui.add_child(_botao_especial)
	_rotulo_combo = Jogo.rotulo("", Color("ffb43c"), true, true)
	_rotulo_combo.position = Vector2(300, 292)
	_rotulo_combo.add_theme_color_override("font_outline_color", Color("1a1026"))
	_rotulo_combo.add_theme_constant_override("outline_size", 4)
	_rotulo_combo.visible = false
	ui.add_child(_rotulo_combo)
	seta = Jogo.rotulo("▼", Color("ffd84a"), true, true)
	seta.position = Vector2(920, 500)
	seta.visible = false
	ui.add_child(seta)
	flash_tela = ColorRect.new()
	flash_tela.color = Color(1, 1, 1, 0)
	flash_tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash_tela)


func _caixa_info(pos: Vector2, nome: String, nivel: int, tipo: String, eh_jogador: bool) -> Dictionary:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _painel_escuro(Color("c9a44a") if eh_jogador else Color(Dados.TIPOS[tipo].cor)))
	p.position = pos
	p.custom_minimum_size = Vector2(330 if eh_jogador else 320, 0)
	ui.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	p.add_child(vb)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	vb.add_child(linha)
	var n := Jogo.rotulo(nome, Color("ffe08a"), true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(n)
	if tipo != "":
		var t: Dictionary = Dados.TIPOS[tipo]
		var selo := PanelContainer.new()
		selo.add_theme_stylebox_override("panel", Jogo.estilo(Color(t.cor), Color("0b0812"), 3, 1, Vector4(4, 0, 4, 0)))
		selo.add_child(Jogo.rotulo(t.nome.to_upper(), Color("ffffff"), true))
		linha.add_child(selo)
	var lv := Jogo.rotulo("Nv. %d" % nivel, Color("ffffff"), true)
	linha.add_child(lv)
	var l2 := HBoxContainer.new()
	l2.add_theme_constant_override("separation", 6)
	vb.add_child(l2)
	l2.add_child(Jogo.rotulo("PV", Color("ffcc44"), true))
	var barra := BarraPixel.new()
	barra.custom_minimum_size = Vector2(240, 10)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l2.add_child(barra)
	var d := {"painel": p, "barra": barra, "nivel": lv}
	if eh_jogador:
		var num := Jogo.rotulo("", Color("ffffff"), true)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vb.add_child(num)
		var xp := BarraPixel.new()
		xp.usar_cores_vida = false
		xp.cor_fixa = Color("5ab4ff")
		xp.custom_minimum_size = Vector2(300, 5)
		vb.add_child(xp)
		d["numeros"] = num
		d["xp"] = xp
		var le := HBoxContainer.new()
		le.add_theme_constant_override("separation", 6)
		vb.add_child(le)
		le.add_child(Jogo.rotulo("TEMPO ⚡", Color("6ff3ff"), true))
		var en := BarraPixel.new()
		en.usar_cores_vida = false
		en.cor_fixa = Color("6ff3ff")
		en.custom_minimum_size = Vector2(230, 7)
		en.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		le.add_child(en)
		d["energia"] = en
	return d


func _atualizar_infos(animar := true) -> void:
	info_inimigo.barra.definir(hp_inimigo, hp_max_inimigo, animar)
	info_jogador.barra.definir(Jogo.hp, Jogo.hp_max(), animar)
	info_jogador.numeros.text = "%d / %d" % [Jogo.hp, Jogo.hp_max()]
	info_jogador.xp.definir(Jogo.xp, Jogo.xp_para_subir(), animar)
	info_jogador.nivel.text = "Nv. %d" % Jogo.nivel
	info_jogador.energia.definir(energia, 100.0, animar)


# ================================================================ TEXTO
func dizer(t: String, esperar := true) -> void:
	texto.text = t
	texto.visible_ratio = 0.0
	var dur := clampf(t.length() * 0.022, 0.25, 1.6)
	var tw := create_tween()
	tw.tween_property(texto, "visible_ratio", 1.0, dur)
	var n := 0
	while tw.is_running():
		n += 1
		if n % 3 == 0:
			Som.tocar("texto", -8.0)
		await get_tree().process_frame
	if esperar:
		await _esperar_avanco(2.4 + t.length() * 0.015)


func _esperar_avanco(limite: float) -> void:
	seta.visible = true
	_esperando_avanco = true
	var tempo := 0.0
	while _esperando_avanco and tempo < limite:
		await get_tree().process_frame
		tempo += get_process_delta_time()
	_esperando_avanco = false
	seta.visible = false


func _unhandled_input(ev: InputEvent) -> void:
	if _problema_ativo:
		return
	var clicou: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	var tecla: bool = ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER, KEY_SPACE, KEY_Z, KEY_KP_ENTER]
	if (clicou or tecla) and _esperando_avanco:
		_esperando_avanco = false
		get_viewport().set_input_as_handled()
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_G and _botao_especial.visible:
		escolha.emit("especial")
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE and _botao_voltar.visible:
		escolha.emit("")
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and not _botoes_quiz.is_empty():
		var iq := -1
		match ev.keycode:
			KEY_1, KEY_KP_1: iq = 0
			KEY_2, KEY_KP_2: iq = 1
			KEY_3, KEY_KP_3: iq = 2
			KEY_4, KEY_KP_4: iq = 3
		if iq >= 0 and iq < _botoes_quiz.size():
			(_botoes_quiz[iq] as Button).pressed.emit()
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and menu.visible:
		var idx := -1
		match ev.keycode:
			KEY_1, KEY_KP_1: idx = 0
			KEY_2, KEY_KP_2: idx = 1
			KEY_3, KEY_KP_3: idx = 2
			KEY_4, KEY_KP_4: idx = 3
		if idx >= 0 and idx < menu.get_child_count():
			var b := menu.get_child(idx) as Button
			if b and not b.disabled:
				b.pressed.emit()


# ================================================================ FLUXO PRINCIPAL
func _fluxo() -> void:
	menu.visible = false
	await _entrada_em_cena()
	await dizer("%s quer duelar!" % m.nome.to_upper())
	await dizer("\"%s\"" % m.fala)
	while true:
		var acao: Dictionary = await _menu_principal()
		match acao.tipo:
			"golpe":
				await _turno_jogador(acao.golpe)
			"item":
				await _usar_item(acao.item)
			"analisar":
				await _analisar()
				continue
			"fugir":
				await _fugir()
				return
			"especial":
				await _golpe_do_tempo()
			"voltar":
				continue
		if hp_inimigo <= 0:
			await _vitoria()
			return
		await _turno_inimigo()
		if Jogo.hp <= 0:
			await _derrota()
			return


func _entrada_em_cena() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(inimigo, "position", _base_inimigo, 0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(jogador, "position", _base_jogador, 0.7).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tw.finished
	_brilho_flash(Color(Dados.TIPOS[m.tipo].cor), 0.35)
	Som.tocar("desafio")


func _menu_principal() -> Dictionary:
	texto.text = "O que você vai fazer?"
	texto.visible_ratio = 1.0
	_limpar_menu()
	menu.columns = 2
	var op := [["LUTAR", "vermelho", "lutar"], ["MOCHILA", "amarelo", "mochila"],
		["ANALISAR", "azul", "analisar"], ["FUGIR", "escuro", "fugir"]]
	for o in op:
		var b := Jogo.botao(o[0], o[1], true)
		b.custom_minimum_size = Vector2(168, 46)
		var v: String = o[2]
		b.pressed.connect(func(): escolha.emit(v))
		menu.add_child(b)
	menu.visible = true
	_botao_especial.visible = energia >= 100.0
	var r = await escolha
	_botao_especial.visible = false
	Som.tocar("clique")
	if r == "especial":
		return {"tipo": "especial"}
	if r == "lutar":
		var g = await _menu_golpes()
		if g == "":
			return {"tipo": "voltar"}
		return {"tipo": "golpe", "golpe": g}
	elif r == "mochila":
		var it = await _menu_mochila()
		if it == "":
			return {"tipo": "voltar"}
		return {"tipo": "item", "item": it}
	elif r == "analisar":
		return {"tipo": "analisar"}
	return {"tipo": "fugir"}


func _limpar_menu() -> void:
	for c in menu.get_children():
		menu.remove_child(c)
		c.queue_free()


func _menu_golpes() -> String:
	texto.text = "Escolha um golpe:"
	_limpar_menu()
	menu.columns = 2
	for tipo in ["aritmetica", "geometria", "algebra", "logica"]:
		var gid := Jogo.golpe_do_tipo(tipo)
		var g: Dictionary = Dados.GOLPES[gid]
		var mult := Dados.multiplicador(tipo, m.tipo)
		var marca := "  ×2!" if mult > 1.0 else ("  ×½" if mult < 1.0 else "")
		var b := Jogo.botao("%s%s\n%s • poder %d" % [g.nome, marca, Dados.TIPOS[tipo].nome, g.poder], "escuro")
		var cor: Color = Dados.TIPOS[tipo].cor
		b.add_theme_stylebox_override("normal", Jogo.estilo(cor.darkened(0.55), cor, 4, 2))
		b.add_theme_stylebox_override("hover", Jogo.estilo(cor.darkened(0.3), Color("ffffff"), 4, 2))
		b.add_theme_stylebox_override("pressed", Jogo.estilo(cor.darkened(0.65), cor, 4, 2))
		b.custom_minimum_size = Vector2(168, 46)
		b.tooltip_text = g.desc
		b.pressed.connect(func(): escolha.emit(gid))
		menu.add_child(b)
	_botao_voltar.visible = true
	var r = await escolha
	_botao_voltar.visible = false
	Som.tocar("clique")
	return str(r)


func _menu_mochila() -> String:
	texto.text = "Mochila: escolha um item."
	_limpar_menu()
	menu.columns = 2
	for item in Dados.ITENS:
		var qtd := int(Jogo.itens.get(item, 0))
		var d: Dictionary = Dados.ITENS[item]
		var b := Jogo.botao("%s x%d" % [d.nome, qtd], "amarelo")
		b.custom_minimum_size = Vector2(168, 40)
		b.tooltip_text = d.desc
		b.disabled = qtd <= 0
		var it: String = item
		b.pressed.connect(func(): escolha.emit(it))
		menu.add_child(b)
	_botao_voltar.visible = true
	var r = await escolha
	_botao_voltar.visible = false
	Som.tocar("clique")
	return str(r)


# ================================================================ TURNOS
func _turno_jogador(gid: String) -> void:
	menu.visible = false
	var g: Dictionary = Dados.GOLPES[gid]
	var nome_g: String = g.nome.to_upper()
	await dizer("Você usou %s%s" % [nome_g, "" if nome_g.ends_with("!") else "!"], false)
	await get_tree().create_timer(0.35).timeout
	var prob := Problemas.gerar(g.gerador, nivel_inimigo)
	var tempo := 0.0
	if Jogo.opcoes.cronometro:
		tempo = maxf(18.0, 30.0 - nivel_inimigo)
	var res: Dictionary = await _resolver(prob, g.nome, Color(Dados.TIPOS[g.tipo].cor), tempo, "ATAQUE")
	if not res.acertou:
		_quebrar_combo()
		await _animar_ataque(jogador, inimigo, Color(Dados.TIPOS[g.tipo].cor), true)
		_falar_inimigo(_reacao("errou"))
		await dizer("Errou a conta... o golpe falhou!")
		return
	var mult := Dados.multiplicador(g.tipo, m.tipo)
	var critico: bool = res.rapido
	_somar_combo(20.0 + (15.0 if critico else 0.0))
	var dano := (float(g.poder) * float(Jogo.ataque()) / float(def_inimigo)) * 0.45 + 3.0
	dano *= mult * randf_range(0.9, 1.0)
	if critico:
		dano *= 1.5
	if _cafe:
		dano *= 1.5
		_cafe = false
	dano *= 1.0 + 0.1 * mini(combo - 1, 5)
	var final := maxi(1, roundi(dano))
	await _animar_ataque(jogador, inimigo, Color(Dados.TIPOS[g.tipo].cor), false, critico)
	hp_inimigo = maxi(0, hp_inimigo - final)
	_numero_dano(inimigo.position + Vector2(0, -150), final, critico)
	_atualizar_infos()
	_reagir_ao_dano(critico)
	await get_tree().create_timer(0.45).timeout
	if combo >= 3:
		await dizer("COMBO x%d! Seus acertos seguidos dão +%d%% de dano!" % [combo, 10 * mini(combo - 1, 5)])
	if critico:
		await dizer("ACERTO CRÍTICO! Resposta super rápida!")
	if mult > 1.0:
		await dizer("É super eficaz! " + Dados.MOTIVO_VANTAGEM[g.tipo])
	elif mult < 1.0:
		await dizer("Não é muito eficaz...")
	await _checar_fase_dois()


func _turno_inimigo() -> void:
	menu.visible = false
	var golpe: Array = m.golpes[randi() % m.golpes.size()]
	inimigo.frame = 8
	var nome_golpe := str(golpe[0]).to_upper()
	await dizer("%s usou %s%s" % [m.curto.to_upper(), nome_golpe, "" if nome_golpe.ends_with("!") else "!"], false)
	await get_tree().create_timer(0.3).timeout
	var prob := Problemas.gerar(m.gerador, nivel_inimigo)
	var tempo := 0.0
	if Jogo.opcoes.cronometro:
		tempo = maxf(16.0, 24.0 - nivel_inimigo * 0.5)
		if _fase2:
			tempo -= 3.0
	var res: Dictionary = await _resolver(prob, "contra " + str(golpe[0]), Color("ff6a5a"), tempo, "DEFESA")
	var dano := (float(golpe[1]) * float(atk_inimigo) / float(Jogo.defesa())) * 0.45 + 3.0
	dano *= randf_range(0.85, 1.0)
	if _fase2:
		dano *= 1.15
	if res.acertou:
		dano *= 0.25
		_somar_combo(10.0)
	else:
		_quebrar_combo()
	var final := maxi(1, roundi(dano))
	await _animar_ataque(inimigo, jogador, Color(Jogo.personagens[id_inimigo].cor_brilho), false, false)
	inimigo.frame = 7
	Jogo.hp = maxi(0, Jogo.hp - final)
	_numero_dano(jogador.position + Vector2(10, -260), final, false)
	_atualizar_infos()
	await get_tree().create_timer(0.4).timeout
	if res.acertou:
		_falar_inimigo(_reacao("defendeu"))
		await dizer("Você se defendeu! Levou só %d de dano." % final)
	else:
		_falar_inimigo(_reacao("acertou_voce"))
		await dizer("Ai! Você levou %d de dano." % final)


func _usar_item(item: String) -> void:
	menu.visible = false
	var d: Dictionary = Dados.ITENS[item]
	Jogo.itens[item] = int(Jogo.itens.get(item, 0)) - 1
	Som.tocar("item")
	match item:
		"suco", "pao_de_queijo":
			var antes := Jogo.hp
			Jogo.hp = mini(Jogo.hp_max(), Jogo.hp + int(d.cura))
			Som.tocar("cura")
			_brilho_flash(Color(0.4, 1.0, 0.5), 0.3)
			_atualizar_infos()
			await dizer("Você usou %s e recuperou %d de energia!" % [d.nome, Jogo.hp - antes])
		"regua":
			_regua = true
			await dizer("Você usou a Régua Mágica! A próxima conta terá alternativas.")
		"cafe":
			_cafe = true
			await dizer("Você tomou um Café Turbo! O próximo acerto vai causar mais dano!")


func _analisar() -> void:
	menu.visible = false
	var fraco := ""
	for k in Dados.VENCE:
		if Dados.VENCE[k] == m.tipo:
			fraco = Dados.TIPOS[k].nome
	await dizer("%s • %s • tipo %s." % [m.nome, m.datas, Dados.TIPOS[m.tipo].nome])
	await dizer("Fraco contra %s! PV: %d/%d." % [fraco, hp_inimigo, hp_max_inimigo])
	var f: Array = m.fatos
	await dizer("Sabia? " + str(f[randi() % f.size()]))


func _fugir() -> void:
	menu.visible = false
	await dizer("Você correu de volta para a máquina do tempo!")
	Jogo.salvar()
	Jogo.trocar_cena("res://cenas/mundo.tscn", "fade")


func _vitoria() -> void:
	menu.visible = false
	Som.parar_musica()
	await _derrubar(inimigo)
	await dizer("%s foi derrotado!" % m.nome.to_upper())
	await dizer("\"%s\"" % m.fala_derrota)
	Som.tocar("vitoria")
	var xp := 30 + 22 * nivel_inimigo
	if revanche:
		xp = int(xp * 0.4)
	var antes_nivel := Jogo.nivel
	var subiu := Jogo.ganhar_xp(xp)
	_atualizar_infos()
	await dizer("Você ganhou %d de experiência!" % xp)
	var moedas := (20 + 8 * nivel_inimigo) if not revanche else (6 + 2 * nivel_inimigo)
	Jogo.ganhar_moedas(moedas)
	Som.tocar("item")
	await dizer("Você ganhou %d moedas do tempo!" % moedas)
	await _pergunta_bonus()
	if subiu > 0:
		Som.tocar("nivel")
		_brilho_flash(Color(1.0, 0.9, 0.4), 0.4)
		await dizer("Você subiu para o NÍVEL %d! Energia recuperada!" % Jogo.nivel)
	if _erros == 0:
		Jogo.desbloquear("perfeito")
	if not revanche:
		Jogo.derrotados.append(id_inimigo)
		Jogo.desbloquear("primeira_vitoria")
		if ["tales", "pitagoras", "euclides", "arquimedes"].all(func(x): return Jogo.derrotados.has(x)):
			Jogo.desbloquear("grecia")
		if Jogo.derrotados.size() >= 10:
			Jogo.desbloquear("todos")
		if Jogo.aprender_golpe(m.ensina):
			Som.tocar("nivel")
			await dizer("Você aprendeu o golpe %s!" % Dados.GOLPES[m.ensina].nome.to_upper())
		var premio: String = m.premio
		Jogo.itens[premio] = int(Jogo.itens.get(premio, 0)) + 1
		Som.tocar("item")
		await dizer("%s te deu: %s!" % [m.curto, Dados.ITENS[premio].nome])
		await dizer("Carta de %s desbloqueada no Álbum!" % m.curto)
		Jogo.mensagens.append("Nova carta no Álbum: %s! Abra o Álbum na barra de baixo para ler a história." % m.nome)
		var total := Jogo.derrotados.size()
		for sid in ["alexandria", "bagda", "pisa", "seculo19"]:
			var req := int(Jogo.salas[sid].requisito)
			if total == req:
				Jogo.mensagens.append("A Máquina do Tempo agora alcança: %s (%s)!" % [Jogo.salas[sid].nome, Jogo.salas[sid].epoca])
		if total == 9 and not Jogo.venceu("gauss"):
			Jogo.mensagens.append("Gauss, o Príncipe da Matemática, aceitou seu desafio! Ele espera por você no Século XIX.")
		if id_inimigo == "gauss":
			Jogo.jogo_zerado = true
			Jogo.mensagens.append("PARABÉNS! Você venceu os 10 matemáticos da história e virou uma lenda da matemática! Continue jogando para treinar com revanches.")
	Jogo.salvar()
	Jogo.trocar_cena("res://cenas/mundo.tscn", "fade")


func _derrota() -> void:
	menu.visible = false
	Som.parar_musica()
	Som.tocar("derrota")
	var tw := create_tween()
	tw.tween_property(jogador, "modulate", Color(0.4, 0.4, 0.5, 0.0), 0.8)
	await tw.finished
	await dizer("Você ficou sem energia...")
	await dizer("\"%s\"" % m.fala_vitoria)
	await dizer("A Máquina do Tempo te puxou de volta para o laboratório!")
	Jogo.curar_tudo()
	Jogo.sala_atual = "laboratorio"
	Jogo.tile_retorno = Vector2i(-1, -1)
	Jogo.mensagens.append("Treine mais e tente de novo! Dica: use golpes do tipo que vence %s (veja ANALISAR)." % m.curto)
	Jogo.salvar()
	Jogo.trocar_cena("res://cenas/mundo.tscn", "portal")


# ================================================================ PROBLEMA (popup)
func _resolver(prob: Dictionary, titulo: String, cor: Color, tempo: float, rotulo_tipo: String) -> Dictionary:
	_problema = prob
	_entrada = ""
	_botoes_opcao = []
	_usou_dica = false
	var alternativas: bool = Jogo.opcoes.respostas == "alternativas" or _regua
	_regua = false
	popup = PanelContainer.new()
	popup.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.07, 0.06, 0.12, 0.97), cor, 6, 3, Vector4(14, 10, 14, 12)))
	popup.position = Vector2(150, 40)
	popup.custom_minimum_size = Vector2(660, 0)
	ui.add_child(popup)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	popup.add_child(vb)
	var topo := HBoxContainer.new()
	vb.add_child(topo)
	var t1 := Jogo.rotulo(rotulo_tipo + " • " + titulo, cor.lightened(0.3), true)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(t1)
	var dica_topo := "Acerte para se defender!"
	if rotulo_tipo == "GOLPE DO TEMPO":
		dica_topo = "Cada acerto é um golpe!"
	elif rotulo_tipo == "ATAQUE":
		dica_topo = "Rápido = CRÍTICO!" if tempo > 0.0 else "Acerte para causar dano!"
	var tempo_l := Jogo.rotulo(dica_topo, Color("ffd84a"), true)
	topo.add_child(tempo_l)
	_barra_tempo = BarraPixel.new()
	_barra_tempo.custom_minimum_size = Vector2(620, 8)
	_barra_tempo.usar_cores_vida = true
	_barra_tempo.visible = tempo > 0.0
	vb.add_child(_barra_tempo)
	var q := Jogo.rotulo(prob.texto, Color("ffffff"), false, true)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size = Vector2(620, 0)
	vb.add_child(q)
	var feedback := Jogo.rotulo("", Color("ffffff"), true, true)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size = Vector2(620, 0)
	if alternativas:
		_criar_opcoes(vb, prob)
	else:
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		vb.add_child(linha)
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
		var linha_dica := HBoxContainer.new()
		linha_dica.add_theme_constant_override("separation", 10)
		vb.add_child(linha_dica)
		var instr := Jogo.rotulo("Digite com o teclado (Enter confirma, − para negativo) ou clique nos botões.", Color("9a94aa"))
		instr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha_dica.add_child(instr)
		var dica := Jogo.botao("Dica: 4 opções (H)", "amarelo")
		dica.tooltip_text = "Mostra 4 alternativas, mas sem acerto crítico."
		linha_dica.add_child(dica)
		var usar_dica := func():
			if not _problema_ativo or _usou_dica:
				return
			_usou_dica = true
			Som.tocar("item")
			linha.visible = false
			linha_dica.visible = false
			_visor = null
			_criar_opcoes(vb, prob, vb.get_children().find(linha) + 1)
		dica.pressed.connect(usar_dica)
		_dica_callable = usar_dica
	vb.add_child(feedback)
	popup.pivot_offset = Vector2(330, 120)
	popup.scale = Vector2(0.85, 0.85)
	var tw := popup.create_tween()
	tw.tween_property(popup, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tempo = tempo
	_tempo_max = tempo
	if tempo > 0.0:
		_barra_tempo.definir(tempo, tempo, false)
	_problema_ativo = true
	var resp = await escolha
	_problema_ativo = false
	var acertou := false
	var txt := str(resp)
	if txt != "__tempo__" and txt.is_valid_int():
		acertou = int(txt) == int(prob.resposta)
	var rapido := acertou and tempo > 0.0 and (_tempo / _tempo_max) > 0.55 and not _usou_dica
	for b in _botoes_opcao:
		b.disabled = true
	if acertou:
		Som.tocar("acerto")
		feedback.text = "CORRETO!" + ("  ⚡ CRÍTICO!" if rapido else "")
		feedback.add_theme_color_override("font_color", Color("6dff9e"))
		_brilho_flash(Color(0.4, 1.0, 0.6), 0.18)
	else:
		Som.tocar("erro")
		var motivo := "O tempo acabou! " if txt == "__tempo__" else "Ops! "
		feedback.text = "%sA resposta era %d.\n%s" % [motivo, int(prob.resposta), prob.explicacao]
		feedback.add_theme_color_override("font_color", Color("ff8a7a"))
		_tremer(4.0)
	await get_tree().create_timer(0.1).timeout
	await _esperar_avanco(1.4 if acertou else 6.0)
	var tw2 := popup.create_tween()
	tw2.tween_property(popup, "modulate:a", 0.0, 0.15)
	await tw2.finished
	popup.queue_free()
	return {"acertou": acertou, "rapido": rapido}


func _criar_opcoes(vb: VBoxContainer, prob: Dictionary, posicao := -1) -> void:
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 10)
	grade.add_theme_constant_override("v_separation", 8)
	vb.add_child(grade)
	if posicao >= 0:
		vb.move_child(grade, posicao)
	var i := 0
	_botoes_opcao = []
	for o in prob.opcoes:
		i += 1
		var b := Jogo.botao("%d)  %d" % [i, int(o)], "escuro", true)
		b.custom_minimum_size = Vector2(300, 44)
		var val := int(o)
		b.pressed.connect(func(): _responder(str(val)))
		grade.add_child(b)
		_botoes_opcao.append(b)
	var ajuda := Jogo.rotulo("Clique na resposta ou aperte 1, 2, 3 ou 4.", Color("9a94aa"))
	vb.add_child(ajuda)
	vb.move_child(ajuda, grade.get_index() + 1)


func _tecla(k: String) -> void:
	if not _problema_ativo:
		return
	Som.tocar("clique", -4.0)
	if k == "OK":
		_responder(_entrada)
		return
	if k == "⌫":
		_entrada = _entrada.substr(0, maxi(0, _entrada.length() - 1))
	elif k == "−":
		if _entrada.begins_with("-"):
			_entrada = _entrada.substr(1)
		else:
			_entrada = "-" + _entrada
	elif _entrada.length() < 7:
		_entrada += k
	if _visor and is_instance_valid(_visor):
		_visor.text = (_entrada if _entrada != "" else "") + "_"


func _responder(valor: String) -> void:
	if not _problema_ativo:
		return
	if valor == "" or valor == "-":
		Som.tocar("erro", -10.0)
		return
	_problema_ativo = false
	escolha.emit(valor)


func _input(ev: InputEvent) -> void:
	if not _problema_ativo or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k: int = ev.keycode
	if not _botoes_opcao.is_empty():
		var mapa := {KEY_1: 0, KEY_2: 1, KEY_3: 2, KEY_4: 3, KEY_KP_1: 0, KEY_KP_2: 1, KEY_KP_3: 2, KEY_KP_4: 3}
		if mapa.has(k):
			var b: Button = _botoes_opcao[mapa[k]]
			b.pressed.emit()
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
	elif k == KEY_H and _dica_callable.is_valid():
		_dica_callable.call()
	else:
		return
	get_viewport().set_input_as_handled()


# ================================================================ EFEITOS
func _process(delta: float) -> void:
	_t += delta
	if inimigo:
		var bob := sin(_t * 2.2) * 2.0
		inimigo.offset.y = -100 + bob * 0.5
		var olhos: Array = Jogo.personagens[id_inimigo].olhos["ataque" if inimigo.frame == 8 else "SW"]
		for i in 2:
			var s: Sprite2D = brilhos_olhos[i]
			var p: Array = olhos[i]
			s.position = Vector2(float(p[0]), float(p[1])) + inimigo.offset
			var pulso := 0.12 + 0.03 * sin(_t * 5.0 + i)
			s.scale = Vector2(pulso, pulso)
	if jogador:
		jogador.offset.y = -100 + sin(_t * 1.8 + 1.0) * 0.7
	if _tremor > 0.0:
		_tremor = maxf(0.0, _tremor - delta * 30.0)
		palco.position = Vector2(randf_range(-_tremor, _tremor), randf_range(-_tremor, _tremor))
	else:
		palco.position = Vector2.ZERO
	if _problema_ativo and _tempo_max > 0.0:
		_tempo -= delta
		_barra_tempo.definir(maxf(_tempo, 0.0), _tempo_max, false)
		if _tempo <= 0.0:
			_problema_ativo = false
			escolha.emit("__tempo__")


func _tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)


func _brilho_flash(cor: Color, alfa: float) -> void:
	flash_tela.color = Color(cor.r, cor.g, cor.b, alfa)
	var tw := create_tween()
	tw.tween_property(flash_tela, "color:a", 0.0, 0.35)


func _flash_sprite(s: Sprite2D, cor := Color.WHITE) -> void:
	var mat := s.material as ShaderMaterial
	mat.set_shader_parameter("cor", cor)
	mat.set_shader_parameter("flash", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v): mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.3)


func _animar_ataque(de: Sprite2D, para: Sprite2D, cor: Color, falhou: bool, critico := false) -> void:
	var origem := de.position + (Vector2(60, -276) if de == jogador else Vector2(-30, -110))
	var destino := para.position + (Vector2(0, -110) if para == inimigo else Vector2(20, -250))
	if de == jogador:
		jogador.frame = 22
	var avanco := Vector2(30, -18) if de == jogador else Vector2(-30, 14)
	var tw := create_tween()
	tw.tween_property(de, "position", de.position + avanco, 0.12).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(de, "position", de.position, 0.2).set_trans(Tween.TRANS_QUAD)
	Som.tocar("confirmar", -6.0, 0.8)
	# orbe brilhante com rastro
	var orbe := Node2D.new()
	orbe.position = origem
	efeitos.add_child(orbe)
	var nucleo := _brilho(orbe, Vector2.ZERO, cor, 0.9, 1.0, false)
	var miolo := _brilho(orbe, Vector2.ZERO, Color(1, 1, 1), 0.35, 1.0, false)
	var rastro := CPUParticles2D.new()
	rastro.amount = 40
	rastro.lifetime = 0.45
	rastro.local_coords = false
	rastro.gravity = Vector2.ZERO
	rastro.initial_velocity_min = 4
	rastro.initial_velocity_max = 30
	rastro.spread = 180
	rastro.scale_amount_min = 2.0
	rastro.scale_amount_max = 4.0
	rastro.color = cor
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rastro.material = mat
	orbe.add_child(rastro)
	var simbolo := Jogo.rotulo(["+", "×", "√", "π", "∞", "Σ"][randi() % 6], Color("ffffff"), true, true)
	simbolo.position = Vector2(-8, -14)
	orbe.add_child(simbolo)
	var meio := (origem + destino) / 2.0 + Vector2(0, -90)
	var dur := 0.45
	var tw2 := create_tween()
	tw2.tween_method(func(t: float):
		var a := origem.lerp(meio, t)
		var b := meio.lerp(destino if not falhou else destino + Vector2(140, -60), t)
		orbe.position = a.lerp(b, t), 0.0, 1.0, dur)
	await tw2.finished
	if falhou:
		var tw3 := create_tween()
		tw3.tween_property(orbe, "modulate:a", 0.0, 0.2)
		await tw3.finished
		orbe.queue_free()
		jogador.frame = 7
		return
	# impacto
	Som.tocar("critico" if critico else "golpe")
	_faiscas(destino, cor, 40 if critico else 24)
	_flash_sprite(para)
	_tremer(10.0 if critico else 6.0)
	if critico:
		Engine.time_scale = 0.35
		await get_tree().create_timer(0.12, true, false, true).timeout
		Engine.time_scale = 1.0
	nucleo.queue_free()
	miolo.queue_free()
	simbolo.queue_free()
	rastro.emitting = false
	var tw4 := create_tween()
	tw4.tween_property(para, "position", para.position + (Vector2(16, -6) if para == inimigo else Vector2(-16, 8)), 0.06)
	tw4.tween_property(para, "position", para.position, 0.12)
	await get_tree().create_timer(0.5).timeout
	orbe.queue_free()
	jogador.frame = 7


func _faiscas(pos: Vector2, cor: Color, n: int) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 260.0
	p.texture = load("res://assets/ui/faisca.png")
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = cor.lightened(0.3)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	efeitos.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	var anel := _brilho(efeitos, pos, cor, 0.6, 1.0, false)
	var tw := anel.create_tween().set_parallel(true)
	tw.tween_property(anel, "scale", Vector2(3.2, 3.2), 0.35)
	tw.tween_property(anel, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(anel.queue_free)


func _numero_dano(pos: Vector2, valor: int, critico: bool) -> void:
	var l := Jogo.rotulo(("-%d!" if critico else "-%d") % valor, Color("ffe066") if critico else Color("ffffff"), true, true)
	l.add_theme_color_override("font_outline_color", Color("1a1026"))
	l.add_theme_constant_override("outline_size", 4)
	l.position = pos
	l.pivot_offset = Vector2(20, 12)
	l.scale = Vector2(1.6, 1.6) if critico else Vector2(1.2, 1.2)
	palco.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 40, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.25)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(l.queue_free)


func _derrubar(s: Sprite2D) -> void:
	Som.tocar("golpe", 0.0, 0.6)
	_flash_sprite(s, Color(1, 1, 1))
	for b in brilhos_olhos:
		b.visible = false
	s.frame = 4
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "position:y", s.position.y + 40, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(s, "modulate:a", 0.0, 0.6)
	await tw.finished


# ================================================================ DIVERSÃO: combo, falas, Golpe do Tempo
func _somar_combo(ganho_energia: float) -> void:
	combo += 1
	var antes := energia
	energia = minf(100.0, energia + ganho_energia)
	_atualizar_combo()
	_atualizar_infos()
	if combo >= 5:
		Jogo.desbloquear("combo5")
	if antes < 100.0 and energia >= 100.0:
		Som.tocar("nivel")
		Jogo.avisar("⚡ GOLPE DO TEMPO PRONTO! Aparece no menu (tecla G).", Color("6ff3ff"))


func _quebrar_combo() -> void:
	_erros += 1
	if combo >= 3:
		Jogo.avisar("Combo perdido!", Color("ff8a7a"))
	combo = 0
	_atualizar_combo()


func _atualizar_combo() -> void:
	if combo >= 2:
		_rotulo_combo.text = "COMBO x%d" % combo
		_rotulo_combo.visible = true
		var cor := Color("ffd84a") if combo < 4 else (Color("ff9a2a") if combo < 6 else Color("ff4a3a"))
		_rotulo_combo.add_theme_color_override("font_color", cor)
		_rotulo_combo.pivot_offset = Vector2(60, 12)
		_rotulo_combo.scale = Vector2(1.5, 1.5)
		var tw := _rotulo_combo.create_tween()
		tw.tween_property(_rotulo_combo, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_rotulo_combo.visible = false
	var alvo := clampf((combo - 1) * 0.2, 0.0, 0.85)
	var tw2 := _aura.create_tween()
	tw2.tween_property(_aura, "modulate:a", alvo, 0.3)


func _reacao(tipo: String) -> String:
	var proprias: Array = Dados.PROVOCACOES.get(id_inimigo, [])
	if tipo in ["apanhou", "acertou_voce", "pouca_vida"] and not proprias.is_empty() and randf() < 0.45:
		return str(proprias[randi() % proprias.size()])
	var lista: Array = Dados.REACOES.get(tipo, ["..."])
	return str(lista[randi() % lista.size()])


func _reagir_ao_dano(critico: bool) -> void:
	if hp_inimigo <= 0:
		return
	if not _disse_pouca_vida and hp_inimigo < hp_max_inimigo * 0.3:
		_disse_pouca_vida = true
		_falar_inimigo(_reacao("pouca_vida"))
	else:
		_falar_inimigo(_reacao("critico" if critico else "apanhou"))


func _falar_inimigo(texto: String) -> void:
	if _balao_inimigo and is_instance_valid(_balao_inimigo):
		_balao_inimigo.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jogo.estilo(Color("ffffff"), Color("1a1026"), 5, 2, Vector4(6, 3, 6, 3)))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	p.add_child(hb)
	var faixa := ColorRect.new()
	faixa.color = Dados.TIPOS[m.tipo].cor
	faixa.custom_minimum_size = Vector2(6, 10)
	hb.add_child(faixa)
	hb.add_child(Jogo.rotulo(m.curto + ":", Color("1a1026"), true))
	hb.add_child(Jogo.rotulo(texto, Color("1a1026")))
	ui.add_child(p)
	_balao_inimigo = p
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	p.position = Vector2(clampf(inimigo.position.x - p.size.x / 2.0, 8.0, 952.0 - p.size.x), inimigo.position.y - 236.0)
	p.pivot_offset = p.size / 2.0
	p.scale = Vector2(0.6, 0.6)
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(p.queue_free)


func _checar_fase_dois() -> void:
	if not m.chefe or _fase2 or hp_inimigo <= 0 or hp_inimigo > hp_max_inimigo / 2:
		return
	_fase2 = true
	Som.tocar("desafio")
	_tremer(16.0)
	_brilho_flash(Color(1.0, 0.85, 0.3), 0.7)
	var tw := _aura_inimigo.create_tween().set_loops()
	tw.tween_property(_aura_inimigo, "modulate:a", 0.9, 0.6)
	tw.tween_property(_aura_inimigo, "modulate:a", 0.45, 0.6)
	_falar_inimigo("Chega de brincadeira! Agora é sério!")
	await dizer("%s FICOU SÉRIO! Os ataques dele ficaram mais fortes e o tempo mais curto!" % m.curto.to_upper())


func _tipo_vantagem() -> String:
	for k in Dados.VENCE:
		if Dados.VENCE[k] == m.tipo:
			return k
	return "aritmetica"


func _calc_dano(poder: float, mult: float) -> int:
	var d := (poder * float(Jogo.ataque()) / float(def_inimigo)) * 0.45 + 3.0
	return maxi(1, roundi(d * mult * randf_range(0.9, 1.0)))


func _golpe_do_tempo() -> void:
	menu.visible = false
	energia = 0.0
	_atualizar_infos()
	Jogo.desbloquear("golpe_tempo")
	Som.tocar("portal")
	_brilho_flash(Color(0.5, 1.0, 1.0), 0.65)
	var tw := create_tween()
	tw.tween_property(_escurecer, "color:a", 0.6, 0.4)
	var tw_aura := _aura.create_tween()
	tw_aura.tween_property(_aura, "modulate", Color(0.45, 1.0, 1.0, 1.0), 0.4)
	await dizer("GOLPE DO TEMPO! O tempo desacelera... resolva 3 contas seguidas!")
	var tipo := _tipo_vantagem()
	var g: Dictionary = Dados.GOLPES[Jogo.golpe_do_tipo(tipo)]
	var cor: Color = Dados.TIPOS[tipo].cor
	var mult := Dados.multiplicador(tipo, m.tipo)
	var restante := 30.0 if Jogo.opcoes.cronometro else 0.0
	var acertos := 0
	for i in 3:
		if hp_inimigo <= 0:
			break
		var prob := Problemas.gerar(g.gerador, maxi(1, nivel_inimigo - 2))
		var res: Dictionary = await _resolver(prob, "Rajada %d de 3" % (i + 1), Color("6ff3ff"), restante, "GOLPE DO TEMPO")
		if restante > 0.0:
			restante = maxf(6.0, _tempo)
		if res.acertou:
			acertos += 1
			combo += 1
			_atualizar_combo()
			var dano := _calc_dano(float(g.poder) * 0.6, mult)
			await _animar_ataque(jogador, inimigo, cor, false, true)
			hp_inimigo = maxi(0, hp_inimigo - dano)
			_numero_dano(inimigo.position + Vector2(randf_range(-30, 30), -160), dano, true)
			_atualizar_infos()
		else:
			_quebrar_combo()
			await _animar_ataque(jogador, inimigo, cor, true)
	if acertos == 3 and hp_inimigo > 0:
		await dizer("RAJADA PERFEITA! EXPLOSÃO DO TEMPO!", false)
		var dano_final := _calc_dano(float(g.poder) * 0.9, mult)
		Som.tocar("critico")
		_brilho_flash(Color(1, 1, 1), 0.8)
		_faiscas(inimigo.position + Vector2(0, -110), Color("6ff3ff"), 70)
		_flash_sprite(inimigo)
		_tremer(18.0)
		hp_inimigo = maxi(0, hp_inimigo - dano_final)
		_numero_dano(inimigo.position + Vector2(0, -190), dano_final, true)
		_atualizar_infos()
		await get_tree().create_timer(0.6).timeout
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(_escurecer, "color:a", 0.0, 0.5)
	tw2.tween_property(_aura, "modulate", Color(1.0, 0.55, 0.15, clampf((combo - 1) * 0.2, 0.0, 0.85)), 0.5)
	_reagir_ao_dano(true)
	await dizer("O Golpe do Tempo acertou %d de 3!" % acertos)
	await _checar_fase_dois()


func _pergunta_bonus() -> void:
	var q: Array = Dados.QUIZ.get(id_inimigo, [])
	if q.is_empty():
		return
	await dizer("PERGUNTA BÔNUS! Acerte para ganhar mais moedas.")
	var opcoes: Array = [q[1], q[2], q[3], q[4]]
	opcoes.shuffle()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.07, 0.06, 0.12, 0.97), Color("ffd84a"), 6, 3, Vector4(14, 10, 14, 12)))
	p.position = Vector2(170, 60)
	p.custom_minimum_size = Vector2(620, 0)
	ui.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	vb.add_child(Jogo.rotulo("PERGUNTA BÔNUS sobre " + m.curto, Color("ffd84a"), true))
	var titulo := Jogo.rotulo(str(q[0]), Color("ffffff"), false, true)
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.custom_minimum_size = Vector2(590, 0)
	vb.add_child(titulo)
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 10)
	grade.add_theme_constant_override("v_separation", 8)
	vb.add_child(grade)
	var botoes: Array = []
	var idx := 0
	for o in opcoes:
		idx += 1
		var b := Jogo.botao("%d) %s" % [idx, str(o)], "escuro", true)
		b.custom_minimum_size = Vector2(290, 44)
		var val := str(o)
		b.pressed.connect(func(): escolha.emit(val))
		grade.add_child(b)
		botoes.append(b)
	_botoes_quiz = botoes
	var resp = await escolha
	_botoes_quiz = []
	for b in botoes:
		b.disabled = true
	var certo := str(resp) == str(q[1])
	var fb := Jogo.rotulo("", Color("ffffff"), true, true)
	vb.add_child(fb)
	if certo:
		Som.tocar("acerto")
		fb.text = "CORRETO! +15 moedas"
		fb.add_theme_color_override("font_color", Color("6dff9e"))
		Jogo.ganhar_moedas(15)
		Jogo.acertos_quiz += 1
		if Jogo.acertos_quiz >= 5:
			Jogo.desbloquear("historiador")
	else:
		Som.tocar("erro")
		fb.text = "Quase! A resposta era: %s" % str(q[1])
		fb.add_theme_color_override("font_color", Color("ff8a7a"))
	await _esperar_avanco(2.5)
	p.queue_free()
