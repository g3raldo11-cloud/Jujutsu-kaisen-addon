extends Control
## Mapa da Vila Fermento (bíblia 3.2 e 5.5): a tarde é sua, escolha 1 de 5 lugares.
## Cada ponto mostra 0 a 3 coraçõezinhos pela faixa de afeto (sem números).

signal escolhido(local: String)

const PONTOS := {
	"balcao": Vector2(150, 132), "caixa": Vector2(262, 112), "cozinha": Vector2(206, 196),
	"lanhouse": Vector2(486, 222), "floricultura": Vector2(356, 132),
}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var caminho := "res://assets/ui/mapa_bairro.png"
	if ResourceLoader.exists(caminho):
		var t := TextureRect.new()
		t.texture = load(caminho)
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(t)
	else:
		add_child(_mapa_desenhado())
	var titulo := Tema.rotulo("A tarde é sua. Pra onde eu vou?", 16, Tema.MARROM, true)
	titulo.position = Vector2(16, 10)
	add_child(titulo)
	for local in PONTOS:
		_ponto(local, PONTOS[local])


func _mapa_desenhado() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var grama := ColorRect.new()
	grama.color = Color("b9d99b")
	grama.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(grama)
	for r in [Rect2(0, 160, 640, 26), Rect2(300, 0, 26, 360), Rect2(420, 186, 26, 174)]:
		var rua := ColorRect.new()
		rua.color = Color("d8cbb4")
		rua.position = r.position
		rua.size = r.size
		c.add_child(rua)
	var padaria := ColorRect.new()  # quarteirão da Doce Destino
	padaria.color = Color("f3c98b")
	padaria.position = Vector2(110, 86)
	padaria.size = Vector2(186, 70)
	c.add_child(padaria)
	var nome := Tema.rotulo("Panificadora Doce Destino", 8, Tema.MARROM)
	nome.position = Vector2(116, 88)
	c.add_child(nome)
	var praca := ColorRect.new()
	praca.color = Color("8fc47f")
	praca.position = Vector2(452, 196)
	praca.size = Vector2(150, 110)
	c.add_child(praca)
	var nome_praca := Tema.rotulo("Praça", 8, Tema.MARROM)
	nome_praca.position = Vector2(458, 198)
	c.add_child(nome_praca)
	return c


func _coracoes(afeto: int) -> String:
	if afeto >= 70:
		return "♥♥♥"
	if afeto >= 40:
		return "♥♥"
	if afeto >= 25:
		return "♥"
	return ""


func _ponto(local: String, pos: Vector2) -> void:
	var id: String = Elenco.LOCAIS[local]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos - Vector2(46, 18)
	b.custom_minimum_size = Vector2(92, 36)
	var cor := Elenco.cor(id)
	b.add_theme_stylebox_override("normal", Tema.caixa(cor, Tema.MARROM, 4, 2, 2))
	b.add_theme_stylebox_override("hover", Tema.caixa(cor.lightened(0.25), Tema.MARROM, 4, 2, 2))
	b.add_theme_stylebox_override("pressed", Tema.caixa(cor.darkened(0.2), Tema.MARROM, 4, 2, 2))
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Tema.CREME)
	b.add_theme_color_override("font_hover_color", Tema.CREME)
	b.text = "%s\n%s" % [Elenco.NOMES_LOCAIS[local], Elenco.nome(id)]
	b.pressed.connect(func() -> void:
		Audio.tocar_sfx("confirma")
		escolhido.emit(local))
	add_child(b)
	var c := _coracoes(int(GameState.obter(id)))
	if c != "":
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = pos + Vector2(-14, 18)
		r.size = Vector2(40, 12)
		r.text = c.replace("♥", "[img=8x8]res://assets/ui/icones/coracao.png[/img]")
		add_child(r)
