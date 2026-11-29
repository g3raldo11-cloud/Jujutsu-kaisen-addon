extends Node
## Estado global de "Duelo no Tempo": progresso, salvamento, tema visual e transições.

const ARQUIVO_SAVE := "user://duelo_no_tempo.json"

var salas: Dictionary = {}
var moveis: Dictionary = {}
var personagens: Dictionary = {}

var fonte: Font
var fonte_negrito: Font
var fonte_2x: Font
var fonte_2x_negrito: Font
var tema: Theme

# ---------------------------------------------------------------- progresso
var nivel := 1
var xp := 0
var hp := 1
var derrotados: Array = []
var itens: Dictionary = {}
var golpes: Dictionary = {}
var sala_atual := "laboratorio"
var opcoes := {"respostas": "digitar", "cronometro": true, "som": true, "musica": true}
var jogo_zerado := false
var moedas := 0
var roupas: Array = ["classico"]
var roupa_atual := "classico"
var conquistas: Array = []
var recorde_desafio := 0
var descobertos: Dictionary = {}
var acertos_quiz := 0

signal moedas_mudaram
signal conquista_ganha(id: String)

# ---------------------------------------------------------------- comunicação entre cenas
var inimigo_atual := ""
var mensagens: Array = []      # avisos mostrados ao voltar para o mundo
var tile_retorno := Vector2i(-1, -1)

var _transicao: ColorRect
var _faixas: Control
var _camada: CanvasLayer
var _avisos: VBoxContainer


func _ready() -> void:
	salas = _ler_json("res://dados/salas.json")
	moveis = _ler_json("res://dados/moveis.json")
	personagens = _ler_json("res://dados/personagens.json")
	fonte = load("res://assets/fontes/pixel.fnt")
	fonte_negrito = load("res://assets/fontes/pixel_negrito.fnt")
	fonte_2x = load("res://assets/fontes/pixel_2x.fnt")
	fonte_2x_negrito = load("res://assets/fontes/pixel_2x_negrito.fnt")
	_criar_tema()
	get_tree().root.theme = tema
	novo_jogo()
	_criar_camada_transicao()


func _ler_json(caminho: String) -> Dictionary:
	var f := FileAccess.open(caminho, FileAccess.READ)
	if f == null:
		push_error("Não consegui abrir " + caminho)
		return {}
	var dados = JSON.parse_string(f.get_as_text())
	return dados if dados is Dictionary else {}


# ================================================================ regras
func hp_max() -> int:
	return 52 + nivel * 8


func ataque() -> int:
	return 11 + nivel * 2


func defesa() -> int:
	return 10 + nivel * 2


func xp_para_subir() -> int:
	return 40 + (nivel - 1) * 25


func ganhar_xp(qtd: int) -> int:
	xp += qtd
	var subiu := 0
	while xp >= xp_para_subir():
		xp -= xp_para_subir()
		nivel += 1
		subiu += 1
	if subiu > 0:
		hp = hp_max()
	return subiu


func curar_tudo() -> void:
	hp = hp_max()


func novo_jogo() -> void:
	nivel = 1
	xp = 0
	derrotados = []
	itens = Dados.ITENS_INICIAIS.duplicate()
	golpes = Dados.GOLPES_INICIAIS.duplicate()
	sala_atual = "laboratorio"
	jogo_zerado = false
	moedas = 0
	roupas = ["classico"]
	roupa_atual = "classico"
	conquistas = []
	recorde_desafio = 0
	descobertos = {}
	acertos_quiz = 0
	hp = hp_max()
	mensagens = []
	tile_retorno = Vector2i(-1, -1)


# ================================================================ moedas, roupas e conquistas
func ganhar_moedas(n: int) -> void:
	if n == 0:
		return
	moedas = maxi(0, moedas + n)
	moedas_mudaram.emit()


func gastar_moedas(n: int) -> bool:
	if moedas < n:
		return false
	moedas -= n
	moedas_mudaram.emit()
	return true


func caminho_sprite_aluno() -> String:
	if roupa_atual == "classico" or not ResourceLoader.exists("res://assets/personagens/aluno_%s.png" % roupa_atual):
		return "res://assets/personagens/aluno.png"
	return "res://assets/personagens/aluno_%s.png" % roupa_atual


func desbloquear(id: String) -> bool:
	if conquistas.has(id) or not Dados.CONQUISTAS.has(id):
		return false
	conquistas.append(id)
	var c: Dictionary = Dados.CONQUISTAS[id]
	ganhar_moedas(int(c.moedas))
	avisar("CONQUISTA: %s  (+%d moedas)" % [c.nome, int(c.moedas)], Color("ffd84a"))
	Som.tocar("nivel")
	conquista_ganha.emit(id)
	salvar()
	return true


## Marca um objeto como descoberto. Retorna true na primeira vez.
func descobrir(chave: String) -> bool:
	if descobertos.has(chave):
		return false
	descobertos[chave] = true
	if descobertos.size() >= 12:
		desbloquear("curioso")
	return true


## Aviso que desce no topo da tela (funciona em qualquer cena).
func avisar(texto: String, cor := Color("9fe8ff")) -> void:
	if _avisos == null:
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", estilo(Color(0.07, 0.06, 0.13, 0.94), cor, 5, 2, Vector4(12, 6, 12, 6)))
	var l := rotulo(texto, cor, true)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.modulate.a = 0.0
	_avisos.add_child(p)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func sala_liberada(sid: String) -> bool:
	if not salas.has(sid):
		return false
	return derrotados.size() >= int(salas[sid].get("requisito", 0))


func pode_desafiar(mid: String) -> bool:
	if mid == "gauss":
		return derrotados.size() >= 9 or derrotados.has("gauss")
	return true


func venceu(mid: String) -> bool:
	return derrotados.has(mid)


func golpe_do_tipo(tipo: String) -> String:
	return golpes.get(tipo, Dados.GOLPES_INICIAIS[tipo])


func aprender_golpe(id_golpe: String) -> bool:
	var g: Dictionary = Dados.GOLPES[id_golpe]
	var atual: Dictionary = Dados.GOLPES[golpe_do_tipo(g.tipo)]
	if int(g.poder) > int(atual.poder):
		golpes[g.tipo] = id_golpe
		return true
	return false


# ================================================================ salvar / carregar
func tem_save() -> bool:
	return FileAccess.file_exists(ARQUIVO_SAVE)


func salvar() -> void:
	var dados := {
		"versao": 1, "nivel": nivel, "xp": xp, "hp": hp, "derrotados": derrotados, "itens": itens,
		"golpes": golpes, "sala": sala_atual, "opcoes": opcoes, "zerado": jogo_zerado,
		"moedas": moedas, "roupas": roupas, "roupa": roupa_atual, "conquistas": conquistas,
		"recorde": recorde_desafio, "descobertos": descobertos, "quiz": acertos_quiz,
	}
	var f := FileAccess.open(ARQUIVO_SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(dados, "\t"))


func carregar() -> bool:
	if not tem_save():
		return false
	var f := FileAccess.open(ARQUIVO_SAVE, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return false
	nivel = int(d.get("nivel", 1))
	xp = int(d.get("xp", 0))
	derrotados = d.get("derrotados", [])
	itens = d.get("itens", Dados.ITENS_INICIAIS.duplicate())
	for k in itens.keys():
		itens[k] = int(itens[k])
	golpes = d.get("golpes", Dados.GOLPES_INICIAIS.duplicate())
	sala_atual = str(d.get("sala", "laboratorio"))
	if not salas.has(sala_atual):
		sala_atual = "laboratorio"
	var op = d.get("opcoes", {})
	for k in op.keys():
		opcoes[k] = op[k]
	jogo_zerado = bool(d.get("zerado", false))
	moedas = int(d.get("moedas", 0))
	roupas = d.get("roupas", ["classico"])
	roupa_atual = str(d.get("roupa", "classico"))
	if not roupas.has(roupa_atual):
		roupa_atual = "classico"
	conquistas = d.get("conquistas", [])
	recorde_desafio = int(d.get("recorde", 0))
	descobertos = d.get("descobertos", {})
	acertos_quiz = int(d.get("quiz", 0))
	hp = clampi(int(d.get("hp", hp_max())), 1, hp_max())
	return true


func apagar_save() -> void:
	if tem_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ARQUIVO_SAVE))


# ================================================================ tema (interface estilo hotel em pixel)
func estilo(fundo: Color, borda: Color, raio := 3, larg_borda := 2, margem := Vector4(8, 5, 8, 5)) -> StyleBoxFlat:
	return TemaPixel.estilo(fundo, borda, raio, larg_borda, margem)


func _criar_tema() -> void:
	tema = load("res://assets/tema.tres") if ResourceLoader.exists("res://assets/tema.tres") else TemaPixel.criar()


func rotulo(texto: String, cor := Color("1a1026"), negrito := false, grande := false) -> Label:
	var l := Label.new()
	l.text = texto
	if grande:
		l.add_theme_font_override("font", fonte_2x_negrito if negrito else fonte_2x)
		l.add_theme_font_size_override("font_size", 24)
	else:
		l.add_theme_font_override("font", fonte_negrito if negrito else fonte)
		l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", cor)
	return l


func botao(texto: String, cor := "cinza", grande := false) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	var cores := {
		"cinza": [Color("efeae0"), Color("fff4d2"), Color("d6cdbb"), Color("1a1026")],
		"verde": [Color("5ec46a"), Color("7fdc8a"), Color("3f9a4a"), Color("0f1a10")],
		"azul": [Color("4a9ae0"), Color("6fb4f0"), Color("2f72b0"), Color("0b1426")],
		"vermelho": [Color("e05a5a"), Color("f07a7a"), Color("b03a3a"), Color("1e0b0b")],
		"amarelo": [Color("f2c43c"), Color("ffd86a"), Color("c99a20"), Color("1e160b")],
		"escuro": [Color("221c34"), Color("2f2848"), Color("181226"), Color("f2e8d0")],
	}
	var c: Array = cores.get(cor, cores["cinza"])
	var borda := Color("1a1026") if cor != "escuro" else Color("c9a44a")
	b.add_theme_stylebox_override("normal", estilo(c[0], borda))
	b.add_theme_stylebox_override("hover", estilo(c[1], borda))
	b.add_theme_stylebox_override("pressed", estilo(c[2], borda))
	b.add_theme_stylebox_override("disabled", estilo(Color("6a6478"), Color("2a2438")))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, c[3] if cor in ["cinza", "amarelo"] else Color("ffffff"))
	b.add_theme_color_override("font_disabled_color", Color("b8b4c4"))
	if grande:
		b.add_theme_font_override("font", fonte_2x_negrito)
		b.add_theme_font_size_override("font_size", 24)
	else:
		b.add_theme_font_override("font", fonte_negrito)
		b.add_theme_font_size_override("font_size", 12)
	b.mouse_entered.connect(func(): Som.tocar("blip"))
	return b


## Janela no estilo dos hotéis em pixel: cabeçalho colorido, título e botão de fechar.
func janela(titulo: String, tamanho: Vector2, cor_titulo := Color("2f6f8e")) -> Dictionary:
	var raiz := PanelContainer.new()
	raiz.custom_minimum_size = tamanho
	raiz.add_theme_stylebox_override("panel", estilo(Color("f3efe6"), Color("1a1026"), 5, 2, Vector4(0, 0, 0, 0)))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	raiz.add_child(vbox)
	var topo := PanelContainer.new()
	topo.add_theme_stylebox_override("panel", estilo(cor_titulo, Color("1a1026"), 4, 0, Vector4(8, 4, 4, 4)))
	vbox.add_child(topo)
	var hb := HBoxContainer.new()
	topo.add_child(hb)
	var t := rotulo(titulo, Color("ffffff"), true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(t)
	var fechar := botao("X", "vermelho")
	fechar.custom_minimum_size = Vector2(22, 18)
	hb.add_child(fechar)
	var margem := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 8)
	margem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(margem)
	var corpo := VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 6)
	margem.add_child(corpo)
	fechar.pressed.connect(func():
		Som.tocar("cancelar")
		raiz.queue_free())
	return {"raiz": raiz, "corpo": corpo, "fechar": fechar}


# ================================================================ transições
func _criar_camada_transicao() -> void:
	_camada = CanvasLayer.new()
	_camada.layer = 100
	add_child(_camada)
	_transicao = ColorRect.new()
	_transicao.color = Color(0.04, 0.04, 0.08, 0)
	_transicao.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transicao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada.add_child(_transicao)
	_faixas = Control.new()
	_faixas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_faixas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_faixas.set_script(preload("res://scripts/faixas.gd"))
	_camada.add_child(_faixas)
	_avisos = VBoxContainer.new()
	_avisos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avisos.position = Vector2(230, 10)
	_avisos.custom_minimum_size = Vector2(500, 0)
	_avisos.alignment = BoxContainer.ALIGNMENT_BEGIN
	_avisos.add_theme_constant_override("separation", 4)
	_camada.add_child(_avisos)


func trocar_cena(caminho: String, efeito := "fade") -> void:
	_transicao.mouse_filter = Control.MOUSE_FILTER_STOP
	if efeito == "batalha":
		Som.tocar("desafio")
		await _faixas.fechar(0.7)
	elif efeito == "portal":
		Som.tocar("portal")
		_transicao.color = Color(0.7, 1.0, 1.0, 0)
		var tw0 := create_tween()
		tw0.tween_property(_transicao, "color:a", 1.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw0.finished
	else:
		_transicao.color = Color(0.04, 0.04, 0.08, 0)
		var tw := create_tween()
		tw.tween_property(_transicao, "color:a", 1.0, 0.3)
		await tw.finished
	get_tree().change_scene_to_file(caminho)
	await get_tree().process_frame
	await get_tree().process_frame
	if efeito == "batalha":
		await _faixas.abrir(0.5)
	else:
		var tw2 := create_tween()
		tw2.tween_property(_transicao, "color:a", 0.0, 0.45 if efeito == "portal" else 0.3)
		await tw2.finished
		_transicao.color = Color(0.04, 0.04, 0.08, 0)
	_transicao.mouse_filter = Control.MOUSE_FILTER_IGNORE


func tela_para_tile(p: Vector2) -> Vector2:
	var u := (p.x / 32.0 + p.y / 16.0) / 2.0
	var v := (p.y / 16.0 - p.x / 32.0) / 2.0
	return Vector2(u, v)


func tile_para_tela(u: float, v: float) -> Vector2:
	return Vector2((u - v) * 32.0, (u + v) * 16.0)
