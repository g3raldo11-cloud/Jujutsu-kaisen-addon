extends Node
## Teste automático: percorre as telas, joga uma batalha e tira fotos.
## Uso: godot --path . res://testes/teste.tscn -- <pasta_saida>

func _ready() -> void:
	var piloto := Node.new()
	piloto.set_script(preload("res://testes/piloto.gd"))
	get_tree().root.add_child.call_deferred(piloto)
