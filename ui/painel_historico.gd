extends Painel
## Histórico (backlog) das últimas falas.


func _init() -> void:
	super("Histórico")
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	conteudo.add_child(rolagem)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 6)
	rolagem.add_child(lista)
	for item in Roteiro.historico:
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.custom_minimum_size = Vector2(520, 0)
		r.add_theme_font_size_override("normal_font_size", 16)
		r.add_theme_font_size_override("bold_font_size", 16)
		var nome: String = item["nome"]
		var texto: String = item["texto"]
		r.text = ("[b][color=#%s]%s[/color][/b]\n" % [item["cor"], nome] if nome != "" else "") + texto
		lista.add_child(r)
	if Roteiro.historico.is_empty():
		lista.add_child(Tema.rotulo("Nada por aqui ainda."))
	rolagem.ready.connect(func() -> void: rolagem.scroll_vertical = 1000000, CONNECT_ONE_SHOT)
