extends Painel
## Debug (F1, só em build de debug): mexe em dia, afetos, ciúme, flags e pula pra qualquer nó.

var _campos := {}
var _flags: TextEdit
var _no: LineEdit


func _init() -> void:
	super("Debug")
	var grade := GridContainer.new()
	grade.columns = 6
	conteudo.add_child(grade)
	for chave in ["dia", "mel", "cida", "geraldo", "stef", "edilaine", "ciume", "flertes_fora"]:
		grade.add_child(Tema.rotulo(chave, 8))
		var e := LineEdit.new()
		e.text = str(GameState.obter(chave))
		e.custom_minimum_size = Vector2(52, 18)
		e.add_theme_font_size_override("font_size", 16)
		grade.add_child(e)
		_campos[chave] = e
	grade.add_child(Tema.rotulo("rota", 8))
	var rota := LineEdit.new()
	rota.text = str(GameState.obter("rota"))
	rota.custom_minimum_size = Vector2(80, 18)
	grade.add_child(rota)
	_campos["rota"] = rota
	conteudo.add_child(Tema.rotulo("Flags (uma por linha: nome = valor)", 8))
	_flags = TextEdit.new()
	_flags.custom_minimum_size = Vector2(520, 90)
	var linhas: Array[String] = []
	for k in GameState.estado.vars:
		var v: Variant = GameState.estado.vars[k]
		if typeof(v) == TYPE_BOOL and v:
			linhas.append("%s = true" % k)
	_flags.text = "\n".join(linhas)
	conteudo.add_child(_flags)
	var linha := HBoxContainer.new()
	conteudo.add_child(linha)
	var aplicar := Tema.botao("Aplicar", 8)
	aplicar.pressed.connect(_aplicar)
	linha.add_child(aplicar)
	_no = LineEdit.new()
	_no.placeholder_text = "id do nó"
	_no.custom_minimum_size = Vector2(160, 18)
	linha.add_child(_no)
	var ir := Tema.botao("Ir pro nó", 8)
	ir.pressed.connect(func() -> void:
		_aplicar()
		if Roteiro.ir_para(_no.text.strip_edges()):
			fechar_painel())
	linha.add_child(ir)
	var ing := Tema.botao("Dar 5 ingredientes", 8)
	ing.pressed.connect(func() -> void:
		for id in Elenco.INGREDIENTES:
			SaveSystem.registrar_ingrediente(id))
	linha.add_child(ing)
	var fin := Tema.botao("Marcar finais 1-5", 8)
	fin.pressed.connect(func() -> void:
		for n in [1, 2, 3, 4, 5]:
			SaveSystem.registrar_final(n, ""))
	linha.add_child(fin)


func _aplicar() -> void:
	for chave in _campos:
		var t: String = (_campos[chave] as LineEdit).text.strip_edges()
		if chave == "rota":
			GameState.definir(chave, t)
		elif t.is_valid_int():
			GameState.definir(chave, int(t))
	for l in _flags.text.split("\n", false):
		var partes := l.split("=")
		if partes.size() == 2:
			var v := partes[1].strip_edges()
			GameState.definir(partes[0].strip_edges(), true if v == "true" else (false if v == "false" else v))
