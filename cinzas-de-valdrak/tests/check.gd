## Carrega todos os scripts do projeto (src/ e os próprios testes) para revelar erros de compilação.
extends Node


func _ready() -> void:
	var bad := 0
	for f in _scan("res://src") + _scan("res://tests"):
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			print("FALHOU: ", f)
			bad += 1
	print("CHECK_DONE erros=", bad)
	get_tree().quit(1 if bad > 0 else 0)


func _scan(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out += _scan(dir + "/" + sub)
	return out
