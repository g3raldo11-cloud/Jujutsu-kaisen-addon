class_name PlayerData
extends RefCounted
## Estado persistente do personagem (o que vai para o salvamento, 19.1).
## O nó Player guarda só o estado de combate do momento.

const SAVE_VERSION := 1

var stats: Stats = Stats.new()
var inventory: Dictionary = {}        ## id do item -> quantidade
var coins: int = 0
var belt: Array = []                  ## 4 espaços (ids)
var belt_selected: int = 0
var flask_charges: int = 3
var flask_max: int = 3
var lit_lanterns: Array = []
var last_lantern: String = ""
var dead_uniques: Array = []          ## elites/chefes únicos já derrotados
var notes_read: Array = []
var hints_shown: Array = []
var locations_found: Array = []
var echo: Dictionary = {}             ## {"pos": [x,y,z], "xp": n} ou vazio
var has_weapon: bool = false
var intro_done: bool = false
var time_of_day: float = 7.0
var play_time: float = 0.0
var kills: Dictionary = {}
var deaths: int = 0
var max_damage: int = 0
var objective: String = "OBJ_WAKE"


static func new_game(class_id: String) -> PlayerData:
	var p := PlayerData.new()
	p.stats.setup_class(class_id)
	var c := DataDB.get_class_data(class_id)
	for entry in c.get("itens_iniciais", []):
		p.add_item(String(entry["item"]), int(entry["quantidade"]))
	p.coins = int(c.get("moedas_iniciais", 0))
	p.belt = c.get("cinto_inicial", []).duplicate()
	var flask := DataDB.get_item("frasco_vigilante")
	p.flask_max = int(flask.get("cargas_iniciais", 3))
	if Settings.difficulty() == "martir":
		p.flask_max -= 1  # 19.3: Frasco Vigilante com 1 carga a menos
	p.flask_charges = p.flask_max
	p.time_of_day = Balance.num("dia_noite.hora_inicial", 7.0)
	return p


func add_item(id: String, count: int = 1) -> void:
	if id == "moedas":
		coins += count
		Events.coins_changed.emit(coins)
		return
	inventory[id] = int(inventory.get(id, 0)) + count


func remove_item(id: String, count: int = 1) -> bool:
	var have := int(inventory.get(id, 0))
	if have < count:
		return false
	have -= count
	if have <= 0:
		inventory.erase(id)
	else:
		inventory[id] = have
	return true


func item_count(id: String) -> int:
	if id == "frasco_vigilante":
		return flask_charges
	if id == "moedas":
		return coins
	return int(inventory.get(id, 0))


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"stats": stats.to_dict(),
		"inventory": inventory.duplicate(),
		"coins": coins,
		"belt": belt.duplicate(),
		"belt_selected": belt_selected,
		"flask_charges": flask_charges,
		"flask_max": flask_max,
		"lit_lanterns": lit_lanterns.duplicate(),
		"last_lantern": last_lantern,
		"dead_uniques": dead_uniques.duplicate(),
		"notes_read": notes_read.duplicate(),
		"hints_shown": hints_shown.duplicate(),
		"locations_found": locations_found.duplicate(),
		"echo": echo.duplicate(true),
		"has_weapon": has_weapon,
		"intro_done": intro_done,
		"time_of_day": time_of_day,
		"play_time": play_time,
		"kills": kills.duplicate(),
		"deaths": deaths,
		"max_damage": max_damage,
		"objective": objective,
		"difficulty": Settings.difficulty(),
	}


static func from_dict(d: Dictionary) -> PlayerData:
	var p := PlayerData.new()
	p.stats.from_dict(d.get("stats", {}))
	p.inventory = {}
	var inv: Dictionary = d.get("inventory", {})
	for k in inv.keys():
		p.inventory[k] = int(inv[k])
	p.coins = int(d.get("coins", 0))
	p.belt = d.get("belt", []).duplicate()
	p.belt_selected = int(d.get("belt_selected", 0))
	p.flask_charges = int(d.get("flask_charges", 3))
	p.flask_max = int(d.get("flask_max", 3))
	p.lit_lanterns = d.get("lit_lanterns", []).duplicate()
	p.last_lantern = String(d.get("last_lantern", ""))
	p.dead_uniques = d.get("dead_uniques", []).duplicate()
	p.notes_read = d.get("notes_read", []).duplicate()
	p.hints_shown = d.get("hints_shown", []).duplicate()
	p.locations_found = d.get("locations_found", []).duplicate()
	p.echo = d.get("echo", {}).duplicate(true)
	p.has_weapon = bool(d.get("has_weapon", false))
	p.intro_done = bool(d.get("intro_done", false))
	p.time_of_day = float(d.get("time_of_day", 7.0))
	p.play_time = float(d.get("play_time", 0.0))
	p.kills = d.get("kills", {}).duplicate()
	p.deaths = int(d.get("deaths", 0))
	p.max_damage = int(d.get("max_damage", 0))
	p.objective = String(d.get("objective", "OBJ_CAMP"))
	if d.has("difficulty"):
		Settings.values["difficulty"] = String(d["difficulty"])
	return p
