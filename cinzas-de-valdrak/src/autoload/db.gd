## Banco de dados do jogo: carrega todos os arquivos JSON de data/.
## Nada de conteúdo fica fixo no código; tudo vem daqui.
extends Node

const DATA_DIR := "res://data/"
const FILES := [
	"balance_config", "classes", "abilities", "talents", "enemies", "bosses",
	"weapons", "armors", "accessories", "legendaries", "affixes", "consumables",
	"materials", "artifacts", "recipes", "loot_tables", "quests", "npcs",
	"dialogue", "regions", "notes", "merchants", "achievements",
]

var raw: Dictionary = {}          # nome do arquivo -> conteúdo
var config: Dictionary = {}       # balance_config.json
var classes: Dictionary = {}
var abilities: Dictionary = {}
var talents: Dictionary = {}      # class_id -> {branches:[...]}
var talent_index: Dictionary = {} # talent_id -> definição
var enemies: Dictionary = {}
var bosses: Dictionary = {}
var weapons: Dictionary = {}      # weapon_type -> definição
var armors: Dictionary = {}       # armor_set_id -> definição
var accessories: Dictionary = {}
var legendaries: Dictionary = {}
var affixes: Dictionary = {}
var curses: Dictionary = {}
var consumables: Dictionary = {}
var materials: Dictionary = {}
var artifacts: Dictionary = {}
var recipes: Dictionary = {}
var loot_tables: Dictionary = {}
var quests: Dictionary = {}
var npcs: Dictionary = {}
var dialogue: Dictionary = {}
var regions: Dictionary = {}
var notes: Dictionary = {}
var merchants: Dictionary = {}
var offhands: Dictionary = {}
var armor_types: Dictionary = {}
var quest_items: Dictionary = {}
var uniques: Dictionary = {}
var elites_fixed: Dictionary = {}
var dialogues: Dictionary = {}
var load_errors: PackedStringArray = []

func _init() -> void:
	reload()

func reload() -> void:
	load_errors.clear()
	for f in FILES:
		raw[f] = _load_json(DATA_DIR + f + ".json")
	config = raw.get("balance_config", {})
	classes = _index(raw.get("classes", {}), "classes")
	abilities = _index(raw.get("abilities", {}), "abilities")
	talents = raw.get("talents", {}).get("trees", {})
	talent_index.clear()
	for class_id in talents:
		for branch in talents[class_id].get("branches", []):
			for t in branch.get("talents", []):
				t["class_id"] = class_id
				t["branch_id"] = branch.get("id", "")
				talent_index[t["id"]] = t
	enemies = _index(raw.get("enemies", {}), "enemies")
	bosses = _index(raw.get("bosses", {}), "bosses")
	weapons = _index(raw.get("weapons", {}), "weapon_types")
	armors = _index(raw.get("armors", {}), "sets")
	accessories = _index(raw.get("accessories", {}), "items")
	legendaries = _index(raw.get("legendaries", {}), "items")
	affixes = _index(raw.get("affixes", {}), "affixes")
	curses = _index(raw.get("affixes", {}), "curses")
	consumables = _index(raw.get("consumables", {}), "items")
	materials = _index(raw.get("materials", {}), "items")
	artifacts = _index(raw.get("artifacts", {}), "artifacts")
	recipes = _index(raw.get("recipes", {}), "recipes")
	loot_tables = raw.get("loot_tables", {})
	quests = _index(raw.get("quests", {}), "quests")
	npcs = _index(raw.get("npcs", {}), "npcs")
	dialogue = raw.get("dialogue", {})
	regions = _index(raw.get("regions", {}), "regions")
	notes = _index(raw.get("notes", {}), "notes")
	merchants = _index(raw.get("merchants", {}), "merchants")
	offhands = _index(raw.get("weapons", {}), "offhand_types")
	armor_types = _index(raw.get("armors", {}), "armor_types")
	quest_items = _index(raw.get("consumables", {}), "quest_items")
	uniques = _index(raw.get("legendaries", {}), "uniques")
	elites_fixed.clear()
	for e in raw.get("enemies", {}).get("elites", {}).get("fixed", []):
		elites_fixed[e["id"]] = e
	dialogues = dialogue.get("dialogues", {})

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		load_errors.append("faltando: " + path)
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err := json.parse(txt)
	if err != OK:
		var msg := "%s: linha %d: %s" % [path, json.get_error_line(), json.get_error_message()]
		load_errors.append(msg)
		push_error(msg)
		return {}
	return json.data

## Converte uma lista de entradas com "id" em dicionário id -> entrada.
func _index(source: Variant, key: String) -> Dictionary:
	var out := {}
	if typeof(source) != TYPE_DICTIONARY:
		return out
	var list: Variant = source.get(key, [])
	if typeof(list) == TYPE_ARRAY:
		for e in list:
			if typeof(e) == TYPE_DICTIONARY and e.has("id"):
				out[e["id"]] = e
	elif typeof(list) == TYPE_DICTIONARY:
		for k in list:
			var e: Variant = list[k]
			if typeof(e) == TYPE_DICTIONARY:
				e["id"] = k
				out[k] = e
	return out

## Lê um valor do balance_config por caminho com pontos: "player.walk_speed".
func cfg(path: String, default: Variant = null) -> Variant:
	var cur: Variant = config
	for part in path.split("."):
		if typeof(cur) == TYPE_DICTIONARY and cur.has(part):
			cur = cur[part]
		else:
			return default
	return cur

func cfgf(path: String, default: float = 0.0) -> float:
	return float(cfg(path, default))

## Procura qualquer item empilhável pelo id (material, consumível, missão, artefato, acessório).
func find_any_item(item_id: String) -> Dictionary:
	for d in [materials, consumables, quest_items, artifacts, legendaries, accessories, uniques]:
		if d.has(item_id):
			return d[item_id]
	return {}


## Categoria de um id empilhável: material, consumable, quest, scroll, rune, ou "".
func stack_kind(item_id: String) -> String:
	if materials.has(item_id):
		return "material"
	if consumables.has(item_id):
		return "consumable"
	if quest_items.has(item_id) or item_id.begins_with("qi_"):
		return "quest"
	if item_id.begins_with("scroll_") or item_id == "recipe_scroll":
		return "scroll"
	if item_id.begins_with("rune_"):
		return "rune"
	return ""


func item_name(item_id: String) -> String:
	var d := find_any_item(item_id)
	if not d.is_empty():
		return T.field("item", d, "name")
	if item_id.begins_with("scroll_"):
		var rid := item_id.substr(7)
		var r: Dictionary = recipes.get(rid, {})
		if r.has("name"):
			return T.t("item.scroll_of", [str(r["name"])])
		if not r.is_empty():
			return T.t("item.scroll_of", [item_name(str(r["result"]["item"]))])
		return T.t("item.recipe_scroll")
	if item_id.begins_with("rune_"):
		return ItemGen.rune_name(item_id)
	return item_id

