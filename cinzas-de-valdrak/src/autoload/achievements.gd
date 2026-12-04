## Conquistas (20.4). A lista vem de data/achievements.json; o progresso vale para o perfil inteiro e
## fica em user://achievements.json (classes e finais já zerados, conquistas liberadas e quando).
## Só ouve o barramento de eventos: nada aqui muda o jogo. O modo lento de assistência (19.4)
## desativa as conquistas da partida em que for ligado.
extends Node

const PATH := "user://achievements.json"

var data: Dictionary = {"unlocked": {}, "classes_done": [], "endings_seen": []}
var persist := true          # os testes desligam para não mexer nas conquistas de quem joga
var _boss_hit := {}          # chefe em luta -> o jogador levou dano nesta tentativa?


func _ready() -> void:
	_load()
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.player_damaged.connect(_on_player_damaged)
	Events.level_up.connect(func(_lv: int): check("level"))
	Events.lantern_lit.connect(func(_id: String): check("lanterns"))
	Events.artifact_obtained.connect(func(_id: String): check("artifacts"))
	Events.artifact_awakened.connect(func(_id: String): check("artifact_level"))
	Events.item_upgraded.connect(func(_it: Dictionary): check("upgrade"))
	Events.profession_leveled.connect(func(_p: String, _lv: int): check("profession"))
	Events.item_picked.connect(_on_item)
	Events.item_crafted.connect(_on_item)
	Events.ending_reached.connect(_on_ending)
	Events.region_entered.connect(func(_r: String):
		_note_assist()
		check("ng_plus"))
	Events.settings_changed.connect(_note_assist)


func list() -> Array:
	return DB.raw.get("achievements", {}).get("achievements", [])


func is_unlocked(aid: String) -> bool:
	return data["unlocked"].has(aid)


func unlocked_count() -> int:
	var n := 0
	for a in list():
		if is_unlocked(str(a["id"])):
			n += 1
	return n


## A partida usou o modo lento de assistência? Então não libera conquistas (19.4).
func disabled() -> bool:
	_note_assist()
	return Game.in_game and bool(Game.state.get("assist_used", false))


func _note_assist() -> void:
	if Game.in_game and not Game.state.is_empty() and Settings.g("accessibility", "slow_mode", false) == true:
		Game.state["assist_used"] = true


## Libera a conquista (uma vez por perfil), avisa na tela e salva.
func unlock(aid: String) -> void:
	if is_unlocked(aid) or disabled():
		return
	var def := _def(aid)
	if def.is_empty():
		return
	data["unlocked"][aid] = Time.get_datetime_string_from_system(false, true)
	_save()
	Events.notify.emit(T.t("ach.unlocked", [str(def.get("name", aid))]), "loot")
	Audio.ui("ui_legendary")


## Confere as conquistas de um tipo (ou todas, com kind vazio) contra o estado atual da partida.
func check(kind: String = "") -> void:
	if not Game.in_game or Game.state.is_empty():
		return
	for a in list():
		var k := str(a.get("kind", ""))
		if (kind != "" and k != kind) or is_unlocked(str(a["id"])):
			continue
		if _met(a):
			unlock(str(a["id"]))


func _met(a: Dictionary) -> bool:
	var st: Dictionary = Game.state
	match str(a.get("kind", "")):
		"boss":
			return Game.w()["dead"].has("boss_" + str(a.get("boss", "")))
		"all_bosses":
			for bid in DB.bosses.keys():
				if not Game.w()["dead"].has("boss_" + str(bid)):
					return false
			return DB.bosses.size() > 0
		"level":
			return Game.level() >= int(a.get("level", 50))
		"lanterns":
			return Game.w()["lanterns_lit"].size() >= int(a.get("count", 36))
		"artifacts":
			return st["artifacts"]["owned"].size() >= int(a.get("count", 20))
		"artifact_level":
			for aid in st["artifacts"]["owned"].keys():
				if int(st["artifacts"]["owned"][aid]) >= int(a.get("level", 3)):
					return true
			return false
		"upgrade":
			return _best_upgrade() >= int(a.get("level", 10))
		"profession":
			for p in st.get("professions", {}).keys():
				if int(st["professions"][p].get("level", 1)) >= int(a.get("level", 10)):
					return true
			return false
		"ng_plus":
			return Game.ng_plus() > 0
	return false


## Maior melhoria entre os itens equipados, na mochila e no baú.
func _best_upgrade() -> int:
	var best := 0
	var inv: Dictionary = Game.state.get("inventory", {})
	var pools: Array = [inv.get("equipment", {}).values(), inv.get("backpack", []), inv.get("stash", [])]
	for pool in pools:
		for it in pool:
			if typeof(it) == TYPE_DICTIONARY:
				best = maxi(best, int(it.get("upgrade", 0)))
	return best


func _def(aid: String) -> Dictionary:
	for a in list():
		if str(a.get("id", "")) == aid:
			return a
	return {}


func _of_kind(kind: String) -> Array:
	return list().filter(func(a: Dictionary) -> bool: return str(a.get("kind", "")) == kind)


# ---------------------------------------------------------------- eventos
func _on_boss_started(boss: Node) -> void:
	if boss != null and boss.get("boss_id") != null:
		_boss_hit[str(boss.get("boss_id"))] = false


func _on_player_damaged(info: Dictionary) -> void:
	if float(info.get("amount", 0.0)) <= 0.0:
		return
	for bid in _boss_hit.keys():
		_boss_hit[bid] = true


func _on_boss_defeated(bid: String) -> void:
	for a in _of_kind("boss_flawless"):
		if str(a.get("boss", "")) == bid and _boss_hit.has(bid) and not bool(_boss_hit[bid]):
			unlock(str(a["id"]))
	_boss_hit.erase(bid)
	check("boss")
	check("all_bosses")


func _on_item(it: Dictionary) -> void:
	if str(it.get("rarity", "")) == "legendary" or str(it.get("legendary", "")) != "":
		for a in _of_kind("legendary"):
			unlock(str(a["id"]))


func _on_ending(eid: String) -> void:
	if disabled():
		return
	var cls := str(Game.state.get("player", {}).get("class_id", ""))
	if not cls in data["classes_done"]:
		data["classes_done"].append(cls)
	if not eid in data["endings_seen"]:
		data["endings_seen"].append(eid)
	_save()
	for a in _of_kind("ending_class"):
		if str(a.get("class", "")) == cls:
			unlock(str(a["id"]))
	var all_classes := true
	for c in DB.classes.keys():
		if not c in data["classes_done"]:
			all_classes = false
	if all_classes:
		for a in _of_kind("all_classes"):
			unlock(str(a["id"]))
	var endings: Array = DB.raw.get("quests", {}).get("endings", [])
	var seen_all := endings.size() > 0
	for e in endings:
		if not str(e.get("id", "")) in data["endings_seen"]:
			seen_all = false
	if seen_all:
		for a in _of_kind("all_endings"):
			unlock(str(a["id"]))
	if int(Game.state.get("stats", {}).get("flask_used", 0)) == 0:
		for a in _of_kind("ending_no_flask"):
			unlock(str(a["id"]))
	if bool(Game.state.get("one_ember", false)):
		for a in _of_kind("ending_one_ember"):
			unlock(str(a["id"]))
	check()


# ---------------------------------------------------------------- arquivo
func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for k in data.keys():
		if parsed.has(k) and typeof(parsed[k]) == typeof(data[k]):
			data[k] = parsed[k]


func _save() -> void:
	if not persist:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, " "))


## Só para os testes: esquece o progresso e deixa de gravar o arquivo.
func reset_for_tests() -> void:
	persist = false
	data = {"unlocked": {}, "classes_done": [], "endings_seen": []}
	_boss_hit.clear()
