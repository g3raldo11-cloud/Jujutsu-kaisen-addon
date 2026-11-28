extends SceneTree
## Gera assets/tema.tres (tema do projeto).
## Uso: godot --headless --path . --script res://ferramentas/gerar_tema.gd

func _init() -> void:
	var erro := ResourceSaver.save(TemaPixel.criar(), "res://assets/tema.tres")
	print("tema salvo: ", error_string(erro))
	quit()
