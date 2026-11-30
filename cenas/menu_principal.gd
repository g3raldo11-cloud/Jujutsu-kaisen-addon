extends Control
## Menu principal: Novo jogo, Continuar, Carregar, Galeria, Opções, Créditos, Sair (+ Demo do motor).

const PainelSlots := preload("res://ui/painel_slots.gd")
const PainelOpcoes := preload("res://ui/painel_opcoes.gd")
const POSE_MENU := {"mel": "feliz", "cida": "desconfiada", "geraldo": "gargalhada", "stef": "convencida", "edilaine": "sorriso"}

var _overlay: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := TextureRect.new()
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.texture = Placeholder.textura_fundo("padaria_manha")
	add_child(fundo)
	# foto de grupo: quem vem depois fica na frente
	for par in [["geraldo", 430], ["stef", 350], ["edilaine", 510], ["mel", 272], ["cida", 590]]:
		var id: String = par[0]
		var caminho := Elenco.caminho_sprite(id, POSE_MENU[id])
		if ResourceLoader.exists(caminho):
			var t := TextureRect.new()
			t.texture = load(caminho)
			t.position = Vector2(int(par[1]) - Elenco.SPRITE_W / 2, 0)
			add_child(t)
	var faixa := ColorRect.new()
	faixa.color = Color(Tema.CREME, 0.9)
	faixa.position = Vector2(0, 0)
	faixa.size = Vector2(214, 360)
	add_child(faixa)
	var titulo := Tema.rotulo("Doki Doki\nPadaria!", 32, Tema.ROSA, true)
	titulo.add_theme_color_override("font_outline_color", Tema.MARROM)
	titulo.add_theme_constant_override("outline_size", 4)
	titulo.position = Vector2(20, 16)
	add_child(titulo)
	var lista := VBoxContainer.new()
	lista.position = Vector2(24, 112)
	lista.add_theme_constant_override("separation", 5)
	add_child(lista)
	var itens: Array[String] = ["Novo jogo", "Continuar", "Carregar", "Galeria", "Opções", "Créditos", "Sair"]
	if not Roteiro.tem_no("prologo_inicio") or OS.is_debug_build():
		itens.insert(1, "Demo do motor")
	for item in itens:
		var b := Tema.botao(item, 16)
		b.custom_minimum_size = Vector2(166, 24)
		b.pressed.connect(_escolher.bind(item))
		if item == "Continuar":
			b.disabled = SaveSystem.slot_mais_recente() < 0
		lista.add_child(b)
	if bool(SaveSystem.persistente.get("final7_visto", false)):
		var cida := TextureRect.new()  # depois do Final 7, a Cida fica espiando
		var c := Elenco.caminho_sprite("cida", "desconfiada")
		if ResourceLoader.exists(c):
			cida.texture = load(c)
			cida.position = Vector2(480, 190)
			add_child(cida)
	var versao := Tema.rotulo("Fase 2 · motor + demo", 8, Tema.MARROM)
	versao.position = Vector2(24, 344)
	add_child(versao)
	Audio.tocar_musica("tema_menu")


func _escolher(item: String) -> void:
	Audio.tocar_sfx("confirma")
	match item:
		"Novo jogo":
			Roteiro.novo_jogo()
		"Demo do motor":
			Roteiro.iniciar_demo()
		"Continuar":
			var slot := SaveSystem.slot_mais_recente()
			if slot >= 0:
				Roteiro.carregar(slot)
		"Carregar":
			_abrir(PainelSlots.new(false))
		"Galeria":
			Transicao.trocar_cena("res://cenas/galeria.tscn")
		"Opções":
			_abrir(PainelOpcoes.new())
		"Créditos":
			Transicao.trocar_cena("res://cenas/creditos.tscn")
		"Sair":
			SaveSystem.salvar_persistente()
			get_tree().quit()


func _abrir(p: Control) -> void:
	if _overlay:
		_overlay.queue_free()
	_overlay = p
	add_child(p)
	p.fechado.connect(func() -> void: _overlay = null)
