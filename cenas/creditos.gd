extends Control
## Créditos (com os avisos de licença do Godot e da fonte).

const TEXTO := """Doki Doki Padaria!

Uma comédia romântica na Vila Fermento


Roteiro, arte e programação
feitos com carinho pra este projeto


Fonte: Pixel Operator, por Jayvee Enaguas
(licença CC0 1.0 Universal)

Motor: Godot Engine
(licença MIT: Copyright (c) 2014-present
Godot Engine contributors; (c) 2007-2014
Juan Linietsky, Ariel Manzur)


Nenhum pão de queijo foi desperdiçado
durante a produção deste jogo.


Obrigado por jogar!"""

var _rolagem: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0.12, 0.07, 0.09)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	_rolagem = Tema.rotulo(TEXTO, 16, Tema.CREME)
	_rolagem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rolagem.position = Vector2(0, 370)
	_rolagem.size = Vector2(640, 600)
	add_child(_rolagem)


func _process(delta: float) -> void:
	_rolagem.position.y -= 28.0 * delta
	if _rolagem.position.y < -620:
		_sair()


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("menu") or event.is_action_pressed("avancar"):
		_sair()


func _sair() -> void:
	set_process(false)
	set_process_unhandled_input(false)
	Transicao.trocar_cena("res://cenas/menu_principal.tscn")
