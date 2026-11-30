extends Node
## SaveSystem (19.1): arquivo JSON com versão e verificação de integridade (SHA-256),
## e cópia de segurança automática do último salvamento válido.
## Marco 1: um espaço de personagem com salvamento automático (Lanternas) e manual (pausa).

const DIR := "user://saves/"
const SLOT := "slot1"


func _path(name: String) -> String:
	return DIR + name + ".json"


func has_save() -> bool:
	return _read_valid(_path(SLOT)) != null or _read_valid(_path(SLOT + "_backup")) != null


func save_game(extra: Dictionary = {}) -> bool:
	if Game.pdata == null:
		return false
	DirAccess.make_dir_recursive_absolute(DIR)
	var payload := Game.pdata.to_dict()
	for k in extra.keys():
		payload[k] = extra[k]
	var body := JSON.stringify(payload)
	var doc := {"version": PlayerData.SAVE_VERSION, "checksum": body.sha256_text(), "data": body}
	# O salvamento anterior (se válido) vira a cópia de segurança.
	var current := _path(SLOT)
	if _read_valid(current) != null:
		DirAccess.copy_absolute(current, _path(SLOT + "_backup"))
	var f := FileAccess.open(current, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: não foi possível gravar %s" % current)
		return false
	f.store_string(JSON.stringify(doc))
	f.close()
	return true


## Retorna o dicionário salvo (ou null). Tenta a cópia de segurança se o principal estiver corrompido.
func load_game():
	var d = _read_valid(_path(SLOT))
	if d == null:
		d = _read_valid(_path(SLOT + "_backup"))
	return d


func delete_save() -> void:
	for n in [SLOT, SLOT + "_backup"]:
		if FileAccess.file_exists(_path(n)):
			DirAccess.remove_absolute(_path(n))


func _read_valid(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not (json.data is Dictionary):
		return null
	var doc: Dictionary = json.data
	var body := String(doc.get("data", ""))
	if body.sha256_text() != String(doc.get("checksum", "")):
		push_warning("SaveSystem: verificação de integridade falhou em %s" % path)
		return null
	var inner := JSON.new()
	if inner.parse(body) != OK or not (inner.data is Dictionary):
		return null
	return _migrate(inner.data, int(doc.get("version", 1)))


## Migração entre versões do formato (por enquanto só a versão 1 existe).
func _migrate(data: Dictionary, _version: int) -> Dictionary:
	return data
