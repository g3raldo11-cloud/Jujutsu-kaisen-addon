class_name Painel
extends Panel
## Janela sobreposta (histórico, opções, salvar/carregar, debug). Esc ou "Fechar" fecha.

signal fechado

var conteudo: VBoxContainer
var _escurecer: ColorRect


func _init(titulo := "") -> void:
	position = Vector2(40, 24)
	size = Vector2(560, 312)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_escurecer = ColorRect.new()  # escurece o jogo atrás da janela e segura os cliques
	_escurecer.color = Color(0.1, 0.04, 0.08, 0.55)
	_escurecer.size = Vector2(640, 360)
	_escurecer.show_behind_parent = true
	_escurecer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_escurecer)
	var raiz := VBoxContainer.new()
	raiz.position = Vector2(12, 8)
	raiz.size = size - Vector2(24, 16)
	raiz.add_theme_constant_override("separation", 6)
	add_child(raiz)
	var topo := HBoxContainer.new()
	raiz.add_child(topo)
	var t := Tema.rotulo(titulo, 16, Tema.ROSA, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(t)
	var fechar := Tema.botao("Fechar", 16)
	fechar.pressed.connect(fechar_painel)
	topo.add_child(fechar)
	conteudo = VBoxContainer.new()
	conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	conteudo.add_theme_constant_override("separation", 4)
	raiz.add_child(conteudo)


func _ready() -> void:
	_escurecer.position = -position


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		fechar_painel()


func fechar_painel() -> void:
	fechado.emit()
	queue_free()
