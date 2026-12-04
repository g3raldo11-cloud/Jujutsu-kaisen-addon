## Estado global do jogo e progressão (seções 5, 11, 19): dados salvos, XP e níveis, pontos,
## habilidades, talentos, artefatos, flags, tempo do dia e troca de regiões.
extends Node

const SAVE_VERSION := 1

var state: Dictionary = {}
var stats: Dictionary = {}      # derivados atuais (Stats.compute)
var mods: Dictionary = {}       # modificadores somados (Stats.gather_mods)
var inv: Inventory
var main: Node = null           # nó principal (src/main.gd)
var world: Node = null          # região carregada
var player: Node = null
var in_game := false
var playing := false            # mundo ativo, sem tela de menu bloqueando
var _dirty_stats := true
var _time_acc := 0.0
var _last_phase := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Events.equipment_changed.connect(mark_dirty)
	Events.inventory_changed.connect(mark_dirty)
	Events.stats_changed.connect(func(): pass)


func mark_dirty() -> void:
	_dirty_stats = true


func _process(delta: float) -> void:
	if not in_game:
		return
	if _dirty_stats:
		recompute()
	if playing and world != null:
		state["playtime"] = float(state.get("playtime", 0.0)) + delta
		_advance_time(delta)


# ------------------------------------------------------------------ novo jogo
func new_game(class_id: String, pname: String, difficulty: String, appearance: Dictionary = {}) -> void:
	var cls: Dictionary = DB.classes.get(class_id, {})
	state = {
		"version": SAVE_VERSION, "created": Time.get_datetime_string_from_system(), "playtime": 0.0,
		"difficulty": difficulty, "ng_plus": 0, "next_uid": 1,
		"player": {
			"name": pname, "class_id": class_id, "level": 1, "xp": 0, "attrs": cls.get("start_attributes", {}).duplicate(),
			"attr_points": 0, "skill_points": 0, "abilities": {}, "talents": {}, "hp": -1.0, "mana": -1.0, "stamina": -1.0,
			"macula": 0.0, "resource": 0.0, "appearance": appearance, "tomes": 0, "souls": 0,
		},
		"inventory": {},
		"flask": {"charges": 3, "max": 3, "potency": 0},
		"artifacts": {"owned": {}, "equipped": [], "slots": int(DB.raw.get("artifacts", {}).get("rules", {}).get("slots_start", 2))},
		"quests": {}, "flags": {}, "bounties": [], "merchants": {}, "bad_luck": 0,
		"world": {
			"region": "brumavale", "spawn": "start", "pos": null, "yaw": 0.0, "time": 17.2, "day": 1, "weather": "rain",
			"lanterns_lit": {}, "last_lantern": "", "opened": {}, "dead": {}, "discovered": {}, "notes": {}, "picked": {},
			"secrets": {}, "echoes": {}, "destroyed": {}, "interacted": {}, "map_reveal": {}, "markers": [],
		},
		"professions": {"smithing": {"level": 1, "xp": 0}, "tailoring": {"level": 1, "xp": 0}, "alchemy": {"level": 1, "xp": 0}, "enchanting": {"level": 1, "xp": 0}},
		"known_recipes": {}, "crafted": {},
		"stats": {"kills": {}, "deaths": 0, "max_damage": 0, "chests": 0, "secrets": 0, "seen": {}},
		"tutorial_hints": {},
	}
	Settings.set_v("game", "difficulty", difficulty, false)
	var fl := maxi(1, int(DB.cfgf("crafting.flask.start_charges", 3)) + int(DB.cfg("difficulty.%s.flask_charges" % difficulty, 0)))
	state["flask"] = {"charges": fl, "max": fl, "potency": 0}
	for rid in DB.recipes.keys():
		if DB.recipes[rid].get("learn", {}).get("type", "") == "basic":
			state["known_recipes"][rid] = true
	inv = Inventory.new(state["inventory"])
	var sg: Dictionary = cls.get("starting_gear", {})
	var main_w: Dictionary = sg.get("main", {})
	if not main_w.is_empty():
		var w := ItemGen.make_weapon(str(main_w["type"]), int(main_w.get("tier", 1)), "common", 1, false)
		state["world"]["tutorial_weapon"] = w
	var off: Dictionary = sg.get("offhand", {})
	if not off.is_empty():
		var o: Dictionary
		if DB.offhands.has(off["type"]):
			o = ItemGen.make_offhand(str(off["type"]), int(off.get("tier", 1)), "common", 1, false)
		else:
			o = ItemGen.make_weapon(str(off["type"]), int(off.get("tier", 1)), "common", 1, false)
		state["inventory"]["equipment"]["off1"] = o
	for a in sg.get("armor", []):
		var piece := ItemGen.make_armor(str(a["type"]), str(a["slot"]), 1, "common", 1, false)
		if a.has("name"):
			piece["name_override"] = a["name"]
		state["inventory"]["equipment"][str(a["slot"])] = piece
	for pair in sg.get("items", []):
		inv.add(str(pair[0]), int(pair[1]), false)
	inv.add_gold(int(sg.get("gold", 0)))
	var melee_w: Dictionary = sg.get("melee", {})
	if not melee_w.is_empty():
		state["inventory"]["equipment"]["main2"] = ItemGen.make_weapon(str(melee_w["type"]), int(melee_w.get("tier", 1)), "common", 1, false)
	state["inventory"]["belt"] = ["vigil_flask", "potion_health_minor", "", ""]
	for aid in cls.get("abilities", []):
		state["player"]["abilities"][aid] = 0
	in_game = true
	recompute()
	state["player"]["hp"] = float(stats["hp_max"])
	state["player"]["mana"] = float(stats["mana_max"])
	state["player"]["stamina"] = float(stats["stamina_max"])
	QuestSys.reset()
	QuestSys.start("q_awakening")


func load_state(data: Dictionary) -> void:
	state = data
	inv = Inventory.new(state["inventory"])
	in_game = true
	_dirty_stats = true
	recompute()
	QuestSys.reset()


func recompute() -> void:
	_dirty_stats = false
	if state.is_empty():
		return
	var buffs: Array = []
	if player != null and is_instance_valid(player) and player.has_method("active_buffs"):
		buffs = player.active_buffs()
	mods = Stats.gather_mods(state, buffs)
	_apply_macula_mods()
	stats = Stats.compute(state, mods)
	Events.stats_changed.emit()


func _apply_macula_mods() -> void:
	var m := float(state.get("player", {}).get("macula", 0.0))
	if m >= DB.cfgf("macula.stage_consumed", 100):
		Stats.add(mods, "max_hp_pct", DB.cfgf("macula.consumed.max_hp", -0.3))
	if m >= DB.cfgf("macula.stage_delirium", 80):
		Stats.add(mods, "dmg_shadow_pct", DB.cfgf("macula.delirium.shadow_dmg", 0.2))
		Stats.add(mods, "defense_pct", DB.cfgf("macula.delirium.defense", -0.25))
	elif m >= DB.cfgf("macula.stage_whispers", 50):
		Stats.add(mods, "dmg_shadow_pct", DB.cfgf("macula.whispers.shadow_dmg", 0.1))
		Stats.add(mods, "stamina_regen_pct", DB.cfgf("macula.whispers.stamina_regen", -0.1))


func m(key: String, fallback: float = 0.0) -> float:
	return float(mods.get(key, fallback))


## Cargas máximas do Frasco Vigilante já com o preço do Frasco de Sangue Antigo (mínimo 1).
func flask_max() -> int:
	if not state.has("flask"):
		return 1
	return maxi(1, int(state["flask"]["max"]) + int(m("flask_charges")))


# ------------------------------------------------------------------ XP e níveis
func level() -> int:
	return int(state.get("player", {}).get("level", 1))


func max_level() -> int:
	return int(DB.cfg("xp.max_level_ng_plus" if int(state.get("ng_plus", 0)) > 0 else "xp.max_level", 50))


func xp_needed() -> int:
	return Stats.xp_to_next(level())


func gain_xp(amount: float, source: String = "") -> void:
	if state.is_empty():
		return
	amount *= 1.0 + m("xp_pct")
	if is_night():
		amount *= 1.0 + m("night_kill_xp_pct") if source == "kill" else 1.0
	var n := int(round(amount))
	if n <= 0:
		return
	var p: Dictionary = state["player"]
	if level() >= max_level():
		return
	p["xp"] = int(p["xp"]) + n
	Events.xp_gained.emit(n, source)
	while level() < max_level() and int(p["xp"]) >= xp_needed():
		p["xp"] = int(p["xp"]) - xp_needed()
		_level_up()


func _level_up() -> void:
	var p: Dictionary = state["player"]
	p["level"] = int(p["level"]) + 1
	p["attr_points"] = int(p["attr_points"]) + int(DB.cfg("xp.attribute_points_per_level", 3))
	p["skill_points"] = int(p["skill_points"]) + int(DB.cfg("xp.skill_points_per_level", 1))
	recompute()
	p["hp"] = float(stats["hp_max"])
	p["mana"] = float(stats["mana_max"])
	Audio.stinger("level_up")
	Events.level_up.emit(int(p["level"]))
	_unlock_abilities()


func _unlock_abilities() -> void:
	var p: Dictionary = state["player"]
	for aid in p["abilities"].keys():
		var a: Dictionary = DB.abilities.get(aid, {})
		if int(p["abilities"][aid]) == 0 and level() >= int(a.get("unlock_level", 1)):
			if int(a.get("slot", 1)) == 1 and not flag("first_lantern"):
				continue
			p["abilities"][aid] = 1
			Events.notify.emit(T.t("prog.ability_unlocked", [T.field("ability", a, "name")]), "good")
			Events.skill_points_changed.emit()


func spend_attr(attr: String) -> bool:
	var p: Dictionary = state["player"]
	if int(p["attr_points"]) <= 0 or int(p["attrs"].get(attr, 0)) >= int(DB.cfg("attributes.max", 99)):
		return false
	p["attrs"][attr] = int(p["attrs"][attr]) + 1
	p["attr_points"] = int(p["attr_points"]) - 1
	recompute()
	Events.attribute_points_changed.emit()
	return true


func ability_rank(aid: String) -> int:
	return int(state["player"]["abilities"].get(aid, 0))


func can_rank_ability(aid: String) -> bool:
	var r := ability_rank(aid)
	return r >= 1 and r < 5 and int(state["player"]["skill_points"]) > 0


func rank_ability(aid: String) -> bool:
	if not can_rank_ability(aid):
		return false
	state["player"]["abilities"][aid] = ability_rank(aid) + 1
	state["player"]["skill_points"] = int(state["player"]["skill_points"]) - 1
	Events.skill_points_changed.emit()
	return true


func branch_points(class_id: String, branch_id: String) -> int:
	var n := 0
	for tid in state["player"]["talents"].keys():
		var t: Dictionary = DB.talent_index.get(tid, {})
		if t.get("branch_id", "") == branch_id and t.get("class_id", "") == class_id:
			n += int(state["player"]["talents"][tid])
	return n


func talent_unlocked(tid: String) -> bool:
	var t: Dictionary = DB.talent_index.get(tid, {})
	var tree: Dictionary = DB.talents.get(t.get("class_id", ""), {})
	var thr: Array = tree.get("unlock_thresholds", [0, 2, 4, 6, 8, 11])
	var node := int(t.get("node", 1))
	return branch_points(str(t.get("class_id", "")), str(t.get("branch_id", ""))) >= int(thr[clamp(node - 1, 0, thr.size() - 1)])


func rank_talent(tid: String) -> bool:
	var t: Dictionary = DB.talent_index.get(tid, {})
	if t.is_empty() or t.get("class_id", "") != state["player"]["class_id"]:
		return false
	var cur := int(state["player"]["talents"].get(tid, 0))
	if cur >= int(t.get("max", 1)) or int(state["player"]["skill_points"]) <= 0 or not talent_unlocked(tid):
		return false
	state["player"]["talents"][tid] = cur + 1
	state["player"]["skill_points"] = int(state["player"]["skill_points"]) - 1
	recompute()
	Events.skill_points_changed.emit()
	return true


## Lágrima do Esquecimento: devolve todos os pontos de atributo, habilidade e talento.
func respec() -> void:
	var p: Dictionary = state["player"]
	var cls: Dictionary = DB.classes.get(p["class_id"], {})
	p["attrs"] = cls.get("start_attributes", {}).duplicate()
	p["attr_points"] = (level() - 1) * int(DB.cfg("xp.attribute_points_per_level", 3))
	var sp := (level() - 1) * int(DB.cfg("xp.skill_points_per_level", 1)) + int(p.get("tomes", 0)) * int(DB.cfg("xp.tome_skill_points", 5))
	for aid in p["abilities"].keys():
		if int(p["abilities"][aid]) > 0:
			p["abilities"][aid] = 1
	p["talents"] = {}
	p["skill_points"] = sp
	recompute()
	Events.attribute_points_changed.emit()
	Events.skill_points_changed.emit()


func add_tome() -> void:
	var p: Dictionary = state["player"]
	p["tomes"] = int(p.get("tomes", 0)) + 1
	p["skill_points"] = int(p["skill_points"]) + int(DB.cfg("xp.tome_skill_points", 5))
	Events.skill_points_changed.emit()


# ------------------------------------------------------------------ morte
## Morte (5.10): perde parte do XP do nível atual, que fica num Eco de Brasa no local da morte.
## Morrer de novo antes de recuperar destrói o Eco anterior. Equipamentos perdem durabilidade.
func on_player_death(pos: Vector3 = Vector3.ZERO) -> void:
	var p: Dictionary = state["player"]
	var loss := float(Settings.difficulty().get("xp_loss", DB.cfgf("death.xp_loss_current_level", 0.25)))
	var lost := int(int(p["xp"]) * loss)
	p["xp"] = int(p["xp"]) - lost
	if lost > 0:
		w()["ember_echo"] = {"region": region_id(), "pos": [pos.x, pos.y, pos.z], "xp": lost}
	else:
		w().erase("ember_echo")
	state["stats"]["deaths"] = int(state["stats"]["deaths"]) + 1
	inv.damage_durability("all", DB.cfgf("death.durability_loss", 10))
	p["macula"] = 0.0
	if int(state.get("one_ember", 0)) > 0:
		state["dead_forever"] = true
	Events.player_death.emit()


## Tocar o Eco de Brasa devolve o XP perdido.
func recover_ember_echo() -> void:
	var e: Dictionary = w().get("ember_echo", {})
	if e.is_empty():
		return
	w().erase("ember_echo")
	var n := int(e.get("xp", 0))
	var p: Dictionary = state["player"]
	p["xp"] = int(p["xp"]) + n
	Events.xp_gained.emit(n, "echo")
	Events.notify.emit(T.t("world.echo_recovered", [n]), "good")
	while level() < max_level() and int(p["xp"]) >= xp_needed():
		p["xp"] = int(p["xp"]) - xp_needed()
		_level_up()


# ------------------------------------------------------------------ artefatos
func give_artifact(aid: String) -> void:
	var arts: Dictionary = state["artifacts"]
	if arts["owned"].has(aid):
		return
	arts["owned"][aid] = 1
	var a: Dictionary = DB.artifacts.get(aid, {})
	Events.notify.emit(T.t("art.obtained", [T.field("artifact", a, "name")]), "loot")
	Audio.ui("ui_legendary")
	Events.artifact_obtained.emit(aid)
	if arts["equipped"].size() < int(arts["slots"]):
		arts["equipped"].append(aid)
		recompute()


func artifact_slots() -> int:
	var base := int(state["artifacts"].get("slots", 2))
	if flag("artifact_slot_3"):
		base = max(base, 3)
	return base


func toggle_artifact(aid: String) -> bool:
	var arts: Dictionary = state["artifacts"]
	if aid in arts["equipped"]:
		arts["equipped"].erase(aid)
	else:
		var a: Dictionary = DB.artifacts.get(aid, {})
		if a.has("requires_artifacts") and arts["owned"].size() < int(a["requires_artifacts"]):
			Events.notify.emit(T.t("art.requires", [str(a["requires_artifacts"])]), "bad")
			return false
		if arts["equipped"].size() >= artifact_slots():
			Events.notify.emit(T.t("art.slots_full"), "bad")
			return false
		arts["equipped"].append(aid)
	recompute()
	return true


## Custo do Despertar (11.2) para o próximo nível: {item_id: qtd, "gold": n}.
func awaken_cost(aid: String) -> Dictionary:
	var lv := int(state["artifacts"]["owned"].get(aid, 1))
	var rules: Dictionary = DB.raw.get("artifacts", {}).get("rules", {})
	var names := {"rift_fragments": "rift_fragment", "boss_essence": "boss_essence", "boss_essences": "boss_essence"}
	var list: Array = rules.get("awaken", [])
	var entry: Dictionary = {}
	for e in list:
		if int(e.get("to", 0)) == lv + 1:
			entry = e
	if entry.is_empty() and lv + 1 == 4 and list.size() > 0:
		# Despertar 4 (Novo Jogo+): o dobro do custo do nível 3
		entry = list[list.size() - 1].duplicate()
		for k in entry.keys():
			if k != "to":
				entry[k] = int(entry[k]) * 2
	var out := {}
	for k in entry.keys():
		if k == "to":
			continue
		out[str(names.get(k, k))] = int(entry[k])
	return out


func artifact_max_level() -> int:
	var rules: Dictionary = DB.raw.get("artifacts", {}).get("rules", {})
	return int(rules.get("max_level_ng_plus", 4)) if ng_plus() > 0 else int(rules.get("max_level", 3))


func awaken(aid: String) -> bool:
	var lv := int(state["artifacts"]["owned"].get(aid, 0))
	var cap := artifact_max_level()
	if lv <= 0 or lv >= cap:
		return false
	var cost := awaken_cost(aid)
	if cost.is_empty():
		return false
	for k in cost.keys():
		if k == "gold":
			if inv.gold() < int(cost[k]):
				return false
		elif inv.count(k) < int(cost[k]):
			return false
	for k in cost.keys():
		if k == "gold":
			inv.add_gold(-int(cost[k]))
		else:
			inv.remove(k, int(cost[k]))
	state["artifacts"]["owned"][aid] = lv + 1
	Events.artifact_awakened.emit(aid)
	recompute()
	return true


# ------------------------------------------------------------------ flags e mundo
func flag(f: String) -> bool:
	return state.get("flags", {}).has(f)


func set_flag(f: String, v: bool = true) -> void:
	if v:
		state["flags"][f] = true
	else:
		state["flags"].erase(f)


func w() -> Dictionary:
	return state.get("world", {})


func region_id() -> String:
	return str(w().get("region", "brumavale"))


func time_of_day() -> float:
	return float(w().get("time", 12.0))


## Fases (3.8): madrugada 05–07, dia 07–16, entardecer 16–18, noite 18–05.
func phase() -> String:
	var t := time_of_day()
	if region_id() == "saint_aurelia_ruins":
		return "dusk"
	if t >= 5.0 and t < 7.0:
		return "dawn"
	if t >= 7.0 and t < 16.0:
		return "day"
	if t >= 16.0 and t < 18.0:
		return "dusk"
	return "night"


func is_night() -> bool:
	if world != null and world.has_method("is_indoor") and world.is_indoor():
		return false
	return phase() == "night"


func _advance_time(delta: float) -> void:
	# 48 min reais por dia: 24 h / 2880 s = 1 h a cada 120 s
	var hours_per_s := 24.0 / (DB.cfgf("day_night.day_minutes", 48) * 60.0)
	var t := time_of_day() + delta * hours_per_s
	if t >= 24.0:
		t -= 24.0
		w()["day"] = int(w().get("day", 1)) + 1
	w()["time"] = t
	var ph := phase()
	if ph != _last_phase:
		_last_phase = ph
		Events.time_phase_changed.emit(ph)


func wait_hours(h: float) -> void:
	var t := time_of_day() + h
	if t >= 24.0:
		t -= 24.0
		w()["day"] = int(w().get("day", 1)) + 1
	w()["time"] = t
	_last_phase = ""


func difficulty_v(key: String, fallback: float = 1.0) -> float:
	return float(Settings.difficulty().get(key, fallback))


func enemy_level_bonus() -> int:
	return 0


func ng_plus() -> int:
	return int(state.get("ng_plus", 0))


## Nível de um inimigo no Novo Jogo+ (20.4): a faixa do jogo normal (1 a 50) passa a ir do nível
## mínimo 40 até 60 na Fenda. Fora do Novo Jogo+ devolve o próprio nível.
func ng_level(lv: int) -> int:
	if ng_plus() <= 0:
		return lv
	var lo := DB.cfgf("difficulty.ng_plus_min_level", 40)
	var hi := DB.cfgf("difficulty.ng_plus_rift_level", 60)
	var top := DB.cfgf("xp.max_level", 50)
	var v := lo + (float(lv) - 1.0) * (hi - lo) / maxf(top - 1.0, 1.0)
	return clampi(int(round(v)), 1, int(DB.cfgf("xp.max_level_ng_plus", 70)))


## Inicia o Novo Jogo+ (20.4): mantém personagem, itens e artefatos; reinicia missões e mundo.
func start_ng_plus() -> void:
	state["ng_plus"] = ng_plus() + 1
	state["quests"] = {}
	var keep_flags := {}
	for f in state["flags"].keys():
		if str(f).begins_with("ending_"):
			keep_flags[f] = true
	state["flags"] = keep_flags
	var wd: Dictionary = state["world"]
	for k in ["opened", "dead", "discovered", "picked", "destroyed", "interacted", "lanterns_lit"]:
		wd[k] = {}
	wd["region"] = "brumavale"
	wd["spawn"] = "default"
	wd["pos"] = null
	QuestSys.reset()
	QuestSys.start("q_two_paths")
	set_flag("gate_open")
	set_flag("first_lantern")


func travel(region: String, spawn: String = "default", pos: Variant = null) -> void:
	w()["region"] = region
	w()["spawn"] = spawn
	w()["pos"] = pos
	if main and main.has_method("load_region"):
		main.load_region(region, spawn)
