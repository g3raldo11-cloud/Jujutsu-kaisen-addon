extends Node
## DataDB: carrega os arquivos de dados (JSON) de res://data.
## Itens, inimigos, habilidades, classes e o mapa nunca ficam fixos no código (0.4).

var balance: Dictionary = {}
var classes: Dictionary = {}
var abilities: Dictionary = {}      # id -> dados
var enemies: Dictionary = {}        # id -> dados
var items: Dictionary = {}          # id -> dados
var world: Dictionary = {}          # mapa da área de teste (Bosque)
var strings: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	balance = _load_json("res://data/balance_config.json", {})
	classes = _load_json("res://data/classes.json", {})
	items = _load_json("res://data/items_base.json", {})
	world = _load_json("res://data/world_bosque.json", {})
	strings = _load_json("res://data/strings_pt_BR.json", {})
	abilities.clear()
	for a in _load_json("res://data/abilities.json", []):
		abilities[a["id"]] = a
	enemies.clear()
	for e in _load_json("res://data/enemies.json", []):
		enemies[e["id"]] = e


func _load_json(path: String, fallback):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataDB: não foi possível abrir %s" % path)
		return fallback
	var text := f.get_as_text()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_error("DataDB: erro em %s linha %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return fallback
	return json.data


func get_item(id: String) -> Dictionary:
	return items.get(id, {})


func item_name(id: String) -> String:
	return String(get_item(id).get("nome", id))


func get_enemy(id: String) -> Dictionary:
	return enemies.get(id, {})


func get_ability(id: String) -> Dictionary:
	return abilities.get(id, {})


func get_class_data(id: String) -> Dictionary:
	return classes.get(id, {})


## Dados de um grau (1..5) de uma habilidade, já mesclando os campos do grau sobre a base.
func ability_rank_data(id: String, rank: int) -> Dictionary:
	var a := get_ability(id)
	if a.is_empty():
		return {}
	var merged := a.duplicate(true)
	merged.erase("graus")
	var graus: Array = a.get("graus", [])
	var r := clampi(rank, 1, graus.size())
	for i in range(r):
		for k in graus[i].keys():
			merged[k] = graus[i][k]
	merged["grau"] = r
	# Modificadores ficam acumulados (grau 3 e 5)
	var mods: Array = []
	for i in range(r):
		if graus[i].has("modificador"):
			mods.append(graus[i]["modificador"])
	merged["modificadores"] = mods
	return merged
