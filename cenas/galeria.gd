extends Control
## Galeria (bíblia 5.9 e 14): CGs dos finais vistos e os 5 ingredientes secretos (os que faltam viram charada).

var _ampliada: TextureRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Tema.CREME
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var titulo := Tema.rotulo("Galeria", 32, Tema.ROSA, true)
	titulo.position = Vector2(20, 8)
	add_child(titulo)
	var voltar := Tema.botao("Voltar", 16)
	voltar.position = Vector2(560, 14)
	voltar.pressed.connect(func() -> void: Transicao.trocar_cena("res://cenas/menu_principal.tscn"))
	add_child(voltar)
	var grade := GridContainer.new()
	grade.columns = 4
	grade.position = Vector2(20, 52)
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	add_child(grade)
	var vistas: Array = SaveSystem.persistente.get("galeria", [])
	for id in Elenco.CGS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(144, 81)
		b.expand_icon = true
		var aberta: bool = id in vistas
		var caminho := "res://assets/cgs/%s.png" % id
		if aberta:
			b.icon = load(caminho) if ResourceLoader.exists(caminho) else Placeholder.fundo_gerado("arraia_noite")
			b.text = "" if ResourceLoader.exists(caminho) else id
			b.pressed.connect(_ampliar.bind(b.icon))
		else:
			b.text = "???"
			b.disabled = true
		grade.add_child(b)
	var ing := Tema.rotulo("Ingredientes secretos (%d/5)" % (SaveSystem.persistente.get("ingredientes", []) as Array).size(), 16, Tema.ROSA, true)
	ing.position = Vector2(20, 236)
	add_child(ing)
	var lista := VBoxContainer.new()
	lista.position = Vector2(24, 256)
	add_child(lista)
	for id in Elenco.INGREDIENTES:
		var achado: bool = id in SaveSystem.persistente.get("ingredientes", [])
		var info: Dictionary = Elenco.INGREDIENTES[id]
		lista.add_child(Tema.rotulo(("[x] " if achado else "[ ] ") + (info["nome"] if achado else info["dica"]), 16,
			Tema.MARROM if achado else Color(0.55, 0.45, 0.42)))


func _ampliar(tex: Texture2D) -> void:
	_ampliada = TextureRect.new()
	_ampliada.texture = tex
	_ampliada.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ampliada.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ampliada.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ampliada.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_ampliada.queue_free())
	add_child(_ampliada)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		Transicao.trocar_cena("res://cenas/menu_principal.tscn")
