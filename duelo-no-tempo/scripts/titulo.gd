extends Control
## Tela inicial: logo, história, opções e créditos.

const HISTORIA := "Você é um aluno apaixonado por matemática. Um dia, no porão da escola, encontrou uma máquina cheia de engrenagens e números brilhantes: uma MÁQUINA DO TEMPO!\n\nAo ligá-la, um portal se abriu para o passado... Viaje por épocas diferentes, desafie os maiores matemáticos da história para duelos de contas e prove que você é um gênio dos números!"

var _painel: Control
var _t := 0.0
var _aluno: Sprite2D
var _logo: TextureRect


func _ready() -> void:
	theme = Jogo.tema
	Som.musica("musica_exploracao")
	var fundo := TextureRect.new()
	fundo.texture = load("res://assets/batalha/observatorio.png")
	fundo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fundo.stretch_mode = TextureRect.STRETCH_SCALE
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var veu := ColorRect.new()
	veu.color = Color(0.03, 0.02, 0.08, 0.25)
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veu)
	_particulas()
	# máquina do tempo + aluno
	var maquina := Sprite2D.new()
	maquina.texture = load("res://assets/moveis/maquina_tempo.png")
	maquina.scale = Vector2(2, 2)
	maquina.position = Vector2(700, 380)
	add_child(maquina)
	var brilho := Sprite2D.new()
	brilho.texture = load("res://assets/ui/brilho.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	brilho.material = mat
	brilho.modulate = Color(0.45, 0.95, 1.0, 0.6)
	brilho.scale = Vector2(3.4, 3.4)
	brilho.position = Vector2(690, 330)
	add_child(brilho)
	var tw := brilho.create_tween().set_loops()
	tw.tween_property(brilho, "modulate:a", 0.25, 1.3)
	tw.tween_property(brilho, "modulate:a", 0.65, 1.3)
	_aluno = Sprite2D.new()
	if Jogo.tem_save():
		Jogo.carregar()
	_aluno.texture = load(Jogo.caminho_sprite_aluno())
	_aluno.hframes = int(Jogo.personagens["aluno"].quadros)
	_aluno.frame = 0
	_aluno.centered = false
	_aluno.offset = Vector2(-32, -100)
	_aluno.scale = Vector2(3, 3)
	_aluno.position = Vector2(540, 520)
	add_child(_aluno)
	_logo = TextureRect.new()
	_logo.texture = load("res://assets/ui/logo.png")
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo.position = Vector2(40, 24)
	add_child(_logo)
	var sub := Jogo.rotulo("Batalhas matemáticas através da história", Color("9fe8ff"), true, true)
	sub.position = Vector2(44, 24 + _logo.texture.get_height() + 6)
	add_child(sub)
	_menu()


func _particulas() -> void:
	var p := CPUParticles2D.new()
	p.amount = 60
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(500, 10)
	p.position = Vector2(480, 560)
	p.direction = Vector2(0, -1)
	p.spread = 20.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 45.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	p.color = Color(0.6, 0.9, 1.0, 0.8)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	if _aluno:
		_aluno.offset.y = -100 + sin(_t * 2.0) * 0.6
		_aluno.frame = 1 if fmod(_t, 3.7) < 0.15 else 0
	if _logo:
		_logo.position.y = 24 + sin(_t * 1.5) * 3.0


func _limpar() -> void:
	if _painel and is_instance_valid(_painel):
		_painel.queue_free()


func _caixa(pos: Vector2, larg: float) -> VBoxContainer:
	_limpar()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jogo.estilo(Color(0.06, 0.05, 0.11, 0.88), Color("c9a44a"), 5, 2, Vector4(14, 12, 14, 12)))
	p.position = pos
	p.custom_minimum_size = Vector2(larg, 0)
	add_child(p)
	_painel = p
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	return vb


func _menu() -> void:
	var vb := _caixa(Vector2(60, 250), 280)
	if Jogo.tem_save():
		var cont := Jogo.botao("CONTINUAR", "verde", true)
		cont.pressed.connect(_continuar)
		vb.add_child(cont)
	var novo := Jogo.botao("NOVO JOGO", "amarelo" if Jogo.tem_save() else "verde", true)
	novo.pressed.connect(_novo_jogo)
	vb.add_child(novo)
	var op := Jogo.botao("OPÇÕES", "azul", true)
	op.pressed.connect(_opcoes)
	vb.add_child(op)
	var cr := Jogo.botao("CRÉDITOS", "escuro", true)
	cr.pressed.connect(_creditos)
	vb.add_child(cr)
	for b in vb.get_children():
		(b as Button).custom_minimum_size = Vector2(250, 44)


func _continuar() -> void:
	Som.tocar("confirmar")
	Jogo.carregar()
	Jogo.tile_retorno = Vector2i(-1, -1)
	Jogo.trocar_cena("res://cenas/mundo.tscn", "portal")


func _novo_jogo() -> void:
	Som.tocar("confirmar")
	var vb := _caixa(Vector2(60, 200), 560)
	vb.add_child(Jogo.rotulo("A HISTÓRIA", Color("ffd84a"), true, true))
	var l := Jogo.rotulo(HISTORIA, Color("f4ecd8"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(530, 0)
	l.visible_ratio = 0.0
	vb.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "visible_ratio", 1.0, 4.0)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	var voltar := Jogo.botao("Voltar", "cinza")
	voltar.pressed.connect(func():
		Som.tocar("cancelar")
		_menu())
	hb.add_child(voltar)
	var comecar := Jogo.botao("LIGAR A MÁQUINA!", "verde", true)
	comecar.pressed.connect(func():
		var op := Jogo.opcoes.duplicate()
		Jogo.novo_jogo()
		Jogo.opcoes = op
		Jogo.mensagens = [
			"Este é o seu laboratório no porão da escola. A Máquina do Tempo está ligada!",
			"Clique na Máquina do Tempo (ou no ícone azul da barra de baixo) para escolher uma época. Comece pela Grécia Antiga!",
			"Nas épocas, clique em um matemático para conversar e duelar. Resolva as contas para atacar e para se defender!",
			"Dica: clique nos objetos das salas para descobrir segredos e ganhar moedas. O computador do laboratório tem o Desafio Relâmpago e a Loja do Tempo!",
		]
		Jogo.salvar()
		Jogo.trocar_cena("res://cenas/mundo.tscn", "portal"))
	hb.add_child(comecar)


func _opcoes() -> void:
	Som.tocar("confirmar")
	var vb := _caixa(Vector2(60, 220), 430)
	vb.add_child(Jogo.rotulo("OPÇÕES", Color("ffd84a"), true, true))
	vb.add_child(Jogo.rotulo("Como responder as contas:", Color("f4ecd8"), true))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)
	var b1 := Jogo.botao("Digitar a resposta", "verde" if Jogo.opcoes.respostas == "digitar" else "escuro")
	var b2 := Jogo.botao("4 alternativas", "verde" if Jogo.opcoes.respostas == "alternativas" else "escuro")
	b1.pressed.connect(func():
		Jogo.opcoes.respostas = "digitar"
		Jogo.salvar()
		_opcoes())
	b2.pressed.connect(func():
		Jogo.opcoes.respostas = "alternativas"
		Jogo.salvar()
		_opcoes())
	hb.add_child(b1)
	hb.add_child(b2)
	vb.add_child(Jogo.rotulo("Cronômetro nas contas:", Color("f4ecd8"), true))
	var hb2 := HBoxContainer.new()
	hb2.add_theme_constant_override("separation", 6)
	vb.add_child(hb2)
	var c1 := Jogo.botao("Ligado (críticos!)", "verde" if Jogo.opcoes.cronometro else "escuro")
	var c2 := Jogo.botao("Desligado (sem pressa)", "verde" if not Jogo.opcoes.cronometro else "escuro")
	c1.pressed.connect(func():
		Jogo.opcoes.cronometro = true
		Jogo.salvar()
		_opcoes())
	c2.pressed.connect(func():
		Jogo.opcoes.cronometro = false
		Jogo.salvar()
		_opcoes())
	hb2.add_child(c1)
	hb2.add_child(c2)
	vb.add_child(Jogo.rotulo("Som e música:", Color("f4ecd8"), true))
	var s := Jogo.botao("Ligados" if Jogo.opcoes.som else "Desligados", "verde" if Jogo.opcoes.som else "escuro")
	s.pressed.connect(func():
		Jogo.opcoes.som = not Jogo.opcoes.som
		Jogo.opcoes.musica = Jogo.opcoes.som
		Som.atualizar_musica()
		Jogo.salvar()
		_opcoes())
	vb.add_child(s)
	var voltar := Jogo.botao("Voltar", "cinza")
	voltar.pressed.connect(func():
		Som.tocar("cancelar")
		_menu())
	vb.add_child(voltar)


func _creditos() -> void:
	Som.tocar("confirmar")
	var vb := _caixa(Vector2(60, 210), 560)
	vb.add_child(Jogo.rotulo("CRÉDITOS", Color("ffd84a"), true, true))
	var t := "Jogo feito no Godot 4.\n\nToda a arte (personagens, móveis, salas e cenários) foi gerada por código em Python: os personagens e cenários são modelados em 3D e convertidos em pixel art, como no Dead Cells. As salas seguem o estilo isométrico dos hotéis em pixel.\n\nTextos históricos conferidos no MacTutor (Univ. de St Andrews) e na Britannica. Lendas aparecem marcadas com \"conta-se que\"."
	var l := Jogo.rotulo(t, Color("f4ecd8"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(530, 0)
	vb.add_child(l)
	var voltar := Jogo.botao("Voltar", "cinza")
	voltar.pressed.connect(func():
		Som.tocar("cancelar")
		_menu())
	vb.add_child(voltar)
