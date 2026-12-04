## Missões, diálogos, contratos do quadro e finais (seções 13, 14 e 20).
## Estado em Game.state["quests"][id] = {s: active|done, stage, p: {índice_objetivo: progresso}}.
extends Node

var _connected := false
var _last_rumor := -1


func _ready() -> void:
	if not _connected:
		_connected = true
		Events.enemy_killed.connect(_on_enemy_killed)
		Events.lantern_lit.connect(func(lid): progress("light_lantern", {"lantern": lid}); progress("light_lanterns", {}))
		Events.location_discovered.connect(func(loc): progress("discover", {"location": loc}))
		Events.inventory_changed.connect(func(): progress("collect", {}))
		Events.boss_defeated.connect(func(bid): progress("kill_boss", {"boss": bid}))
		Events.artifact_obtained.connect(func(_a): progress("artifacts", {}))
		Events.note_read.connect(func(_n): progress("notes", {}))


func q() -> Dictionary:
	return Game.state.get("quests", {})


func reset() -> void:
	for qid in DB.quests.keys():
		var d: Dictionary = DB.quests[qid]
		if d.get("auto_start", false) and not q().has(qid) and requirements_met(qid):
			start(qid)
	_recheck_all()


# ------------------------------------------------------------------ consulta
func state_of(qid: String) -> String:
	return str(q().get(qid, {}).get("s", ""))


func is_active(qid: String) -> bool:
	return state_of(qid) == "active"


func is_done(qid: String) -> bool:
	return state_of(qid) == "done"


func stage(qid: String) -> int:
	return int(q().get(qid, {}).get("stage", 0))


func requirements_met(qid: String) -> bool:
	var d: Dictionary = DB.quests.get(qid, {})
	for r in d.get("requires", []):
		if not is_done(str(r)):
			return false
	for f in d.get("requires_flags", []):
		if not Game.flag(str(f)):
			return false
	var any: Array = d.get("requires_any", [])
	if any.size() > 0:
		var ok := false
		for f in any:
			if Game.flag(str(f)):
				ok = true
		if not ok:
			return false
	return true


func available(qid: String) -> bool:
	return not q().has(qid) and DB.quests.has(qid) and requirements_met(qid)


func active_list() -> Array:
	var out: Array = []
	for qid in q().keys():
		if is_active(qid):
			out.append(qid)
	out.sort_custom(func(a, b): return _order(a) < _order(b))
	return out


func done_list() -> Array:
	var out: Array = []
	for qid in q().keys():
		if is_done(qid):
			out.append(qid)
	return out


func _order(qid: String) -> int:
	var d: Dictionary = DB.quests.get(qid, {})
	return (0 if d.get("kind", "") == "main" else 100) + int(d.get("act", 9)) * 10


func tracked() -> String:
	var t := str(Game.state.get("tracked_quest", ""))
	if t != "" and is_active(t):
		return t
	var lst := active_list()
	return lst[0] if lst.size() > 0 else ""


func set_tracked(qid: String) -> void:
	Game.state["tracked_quest"] = qid
	Events.quest_updated.emit(qid)


func stage_def(qid: String) -> Dictionary:
	var st: Array = DB.quests.get(qid, {}).get("stages", [])
	var i := stage(qid)
	return st[i] if i < st.size() else {}


func objective_progress(qid: String, oi: int) -> int:
	return int(q().get(qid, {}).get("p", {}).get(str(oi), 0))


func objective_needed(o: Dictionary) -> int:
	match str(o.get("type", "")):
		"kill", "collect", "destroy", "interact", "artifacts", "light_lanterns", "echoes":
			return int(o.get("count", 1))
		"notes":
			return (o.get("notes", []) as Array).size()
		"arena":
			return int(o.get("waves", 1))
	return 1


func objective_text(qid: String, oi: int) -> String:
	var sd := stage_def(qid)
	var objs: Array = sd.get("objectives", [])
	if oi >= objs.size():
		return ""
	var o: Dictionary = objs[oi]
	var need := objective_needed(o)
	var base: String = str(sd.get("text", "")) if objs.size() == 1 else _auto_text(o)
	if need > 1:
		return "%s (%d/%d)" % [base, min(objective_progress(qid, oi), need), need]
	return base


func _auto_text(o: Dictionary) -> String:
	match str(o.get("type", "")):
		"collect":
			return T.t("quest.obj.collect", [DB.item_name(str(o.get("item", "")))])
		"talk":
			return T.t("quest.obj.talk", [T.field("npc", DB.npcs.get(o.get("npc", ""), {}), "name")])
	return T.t("quest.obj." + str(o.get("type", "")))


## Objetivo atual de uma missão está no estágio dado (usado pelos diálogos).
func at_stage(qid: String, st: int) -> bool:
	return is_active(qid) and stage(qid) == st


# ------------------------------------------------------------------ ciclo
func start(qid: String) -> void:
	if q().has(qid) or not DB.quests.has(qid):
		return
	Game.state["quests"][qid] = {"s": "active", "stage": 0, "p": {}}
	var d: Dictionary = DB.quests[qid]
	Events.notify.emit(T.t("quest.started", [T.field("quest", d, "name")]), "quest")
	Audio.ui("ui_page")
	Events.quest_started.emit(qid)
	if str(Game.state.get("tracked_quest", "")) == "" or d.get("kind", "") == "main":
		Game.state["tracked_quest"] = qid
	_recheck(qid)


func _recheck_all() -> void:
	for qid in active_list():
		_recheck(qid)


## Objetivos que dependem de estado (coletar, artefatos, notas, ecos, Lanternas) são reavaliados.
func _recheck(qid: String) -> void:
	if not is_active(qid):
		return
	var sd := stage_def(qid)
	var objs: Array = sd.get("objectives", [])
	var changed := false
	for i in range(objs.size()):
		var o: Dictionary = objs[i]
		var v := -1
		match str(o.get("type", "")):
			"collect":
				var item := str(o.get("item", ""))
				v = Game.inv.count_prefix(item) if o.get("prefix", false) else Game.inv.count(item)
			"artifacts":
				v = Game.state["artifacts"]["owned"].size()
			"notes":
				v = 0
				for n in o.get("notes", []):
					if Game.w()["notes"].has(n):
						v += 1
			"echoes":
				v = Game.w()["echoes"].size()
			"light_lanterns":
				v = 0
				for lid in Game.w()["lanterns_lit"].keys():
					if _lantern_region(lid) == str(o.get("region", "")):
						v += 1
			"light_lantern":
				v = 1 if Game.w()["lanterns_lit"].has(o.get("lantern", "")) else 0
			"kill_boss":
				v = 1 if Game.w()["dead"].has("boss_" + str(o.get("boss", ""))) else 0
			"kill_elite":
				v = 1 if Game.w()["dead"].has(str(o.get("elite", ""))) else 0
			"discover":
				v = 1 if Game.w()["discovered"].has(o.get("location", "")) else 0
			"clear_camp":
				v = 1 if Game.w().get("camps_done", {}).has(o.get("camp", "")) else 0
		if v >= 0 and v != objective_progress(qid, i):
			q()[qid]["p"][str(i)] = v
			changed = true
	if changed:
		Events.quest_updated.emit(qid)
	_try_advance(qid)


func _lantern_region(lid: String) -> String:
	for rid in DB.regions.keys():
		for l in DB.regions[rid].get("lanterns", []):
			if l.get("id", "") == lid:
				return rid
	return ""


func _try_advance(qid: String) -> void:
	var guard := 0
	while is_active(qid) and guard < 10:
		guard += 1
		var sd := stage_def(qid)
		var objs: Array = sd.get("objectives", [])
		if objs.is_empty():
			break
		for i in range(objs.size()):
			if objective_progress(qid, i) < objective_needed(objs[i]):
				return
		_advance(qid)


func _advance(qid: String) -> void:
	var entry: Dictionary = q()[qid]
	var st: Array = DB.quests[qid].get("stages", [])
	entry["stage"] = int(entry["stage"]) + 1
	entry["p"] = {}
	if int(entry["stage"]) >= st.size():
		complete(qid)
	else:
		Audio.ui("ui_confirm")
		Events.notify.emit(T.t("quest.stage", [str(st[int(entry["stage"])].get("text", ""))]), "quest")
		Events.quest_updated.emit(qid)
		_recheck(qid)


func complete(qid: String) -> void:
	var entry: Dictionary = q().get(qid, {})
	if entry.is_empty() or entry.get("s", "") == "done":
		return
	entry["s"] = "done"
	var d: Dictionary = DB.quests[qid]
	Events.notify.emit(T.t("quest.completed", [T.field("quest", d, "name")]), "quest")
	Audio.stinger("quest")
	_give_rewards(d.get("rewards", {}))
	Events.quest_completed.emit(qid)
	if str(Game.state.get("tracked_quest", "")) == qid:
		Game.state["tracked_quest"] = ""
	# missões que se iniciam sozinhas quando os requisitos ficam prontos
	for other in DB.quests.keys():
		var od: Dictionary = DB.quests[other]
		if od.get("auto_start", false) and available(other):
			start(other)
	_recheck_all()


func _give_rewards(r: Dictionary) -> void:
	if r.has("xp"):
		Game.gain_xp(float(r["xp"]), "quest")
	if r.has("gold"):
		Game.inv.add_gold(int(r["gold"]))
		Audio.play("gold")
	for pair in r.get("items", []):
		Game.inv.add(str(pair[0]), int(pair[1]))
	for f in r.get("flags", []):
		Game.set_flag(str(f))
	for n in r.get("notes", []):
		read_note(str(n), false)
	for a in r.get("artifacts", []):
		Game.give_artifact(str(a))
	if r.has("gear"):
		var g: Dictionary = r["gear"]
		var tier := int(g.get("tier", 1))
		var ilvl := int(DB.cfg("tiers.ilvl_ranges", [[1, 10]])[tier - 1][1])
		var it := ItemGen.roll_gear(ilvl, str(Game.state["player"]["class_id"]), 0.0, false, str(g.get("rarity", "rare")), "weapon" if g.get("class_weapon", false) else "", tier)
		Game.inv.add(it)
	if r.has("set"):
		var parts := str(r["set"]).split("_")
		var tier := int(parts[parts.size() - 1])
		var atype := str(r["set"]).substr(0, str(r["set"]).rfind("_"))
		for slot in ItemGen.ARMOR_SLOTS:
			Game.inv.add(ItemGen.make_armor(atype, slot, tier, "rare", 0, true))
	if r.has("items_if"):
		var ii: Dictionary = r["items_if"]
		if Game.inv.count_prefix("qi_aldren_page") >= int(ii.get("has_pages", 99)):
			for pair in ii.get("items", []):
				Game.inv.add(str(pair[0]), int(pair[1]))
	if r.get("ending", false):
		Events.open_screen.emit("dialogue", {"npc": "_ending_choice"})


# ------------------------------------------------------------------ eventos de progresso
## Aplica um evento a todas as missões ativas (e inicia missões "de descoberta" sem doador).
func progress(kind: String, data: Dictionary, amount: int = 1) -> void:
	if Game.state.is_empty():
		return
	# missões sem doador começam no primeiro progresso
	for qid in DB.quests.keys():
		var d: Dictionary = DB.quests[qid]
		if q().has(qid) or d.get("auto_start", false) or d.get("giver", null) != null:
			continue
		if not requirements_met(qid):
			continue
		var st: Array = d.get("stages", [])
		if st.is_empty():
			continue
		for o in st[0].get("objectives", []):
			if _matches(o, kind, data):
				start(qid)
				break
	for qid in active_list():
		var sd := stage_def(qid)
		var objs: Array = sd.get("objectives", [])
		var hit := false
		for i in range(objs.size()):
			var o: Dictionary = objs[i]
			if not _matches(o, kind, data):
				continue
			if kind in ["collect", "artifacts", "notes", "echoes", "light_lanterns", "light_lantern", "kill_boss", "kill_elite", "discover", "clear_camp"]:
				hit = true
				continue
			var cur := objective_progress(qid, i)
			if cur < objective_needed(o):
				q()[qid]["p"][str(i)] = cur + amount
				hit = true
		if hit:
			Events.quest_updated.emit(qid)
			_recheck(qid)


func _matches(o: Dictionary, kind: String, data: Dictionary) -> bool:
	var t := str(o.get("type", ""))
	if t != kind:
		return false
	match t:
		"kill":
			if str(o.get("enemy", "")) != str(data.get("enemy", "")):
				return false
			if o.has("tag") and str(o["tag"]) != str(data.get("tag", "")):
				return false
			return true
		"talk":
			if str(o.get("npc", "")) != str(data.get("npc", "")):
				return false
			if o.has("tag") and str(o["tag"]) != str(data.get("tag", "")) and data.get("tag", "") != "*":
				return false
			return true
		"interact", "destroy", "puzzle":
			return str(o.get("target", "")) == str(data.get("target", ""))
		"reach":
			return str(o.get("spot", "")) == str(data.get("spot", "")) and str(o.get("region", Game.region_id())) == Game.region_id()
		"light_lantern":
			return str(o.get("lantern", "")) == str(data.get("lantern", ""))
		"discover":
			return str(o.get("location", "")) == str(data.get("location", ""))
		"clear_camp":
			return str(o.get("camp", "")) == str(data.get("camp", ""))
		"kill_boss":
			return str(o.get("boss", "")) == str(data.get("boss", ""))
		"kill_elite":
			return str(o.get("elite", "")) == str(data.get("elite", ""))
		"escort":
			return str(o.get("npc", "")) == str(data.get("npc", "")) and str(o.get("to", "")) == str(data.get("to", ""))
		"collect":
			return data.is_empty() or str(o.get("item", "")) == str(data.get("item", ""))
		"notes":
			return data.is_empty() or str(data.get("note", "")) in o.get("notes", [])
	return true


func _on_enemy_killed(enemy: Node, _killer: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var eid: String = str(enemy.get("enemy_id")) if enemy.get("enemy_id") != null else ""
	var tag: String = str(enemy.get("quest_tag")) if enemy.get("quest_tag") != null else ""
	progress("kill", {"enemy": eid, "tag": tag})
	var elite_id: String = str(enemy.get("elite_id")) if enemy.get("elite_id") != null else ""
	if elite_id != "":
		Game.w()["dead"][elite_id] = true
		progress("kill_elite", {"elite": elite_id})
	_bounty_kill(eid, elite_id)


## Objetivo de interação com consumo de itens: devolve "" se ok, ou a mensagem de falta.
func try_interact_objective(target: String) -> String:
	for qid in active_list():
		var objs: Array = stage_def(qid).get("objectives", [])
		for o in objs:
			if o.get("type", "") == "interact" and str(o.get("target", "")) == target and o.has("consume"):
				for pair in o["consume"]:
					if Game.inv.count(str(pair[0])) < int(pair[1]):
						return T.t("quest.need_items", [DB.item_name(str(pair[0])), str(pair[1])])
				for pair in o["consume"]:
					Game.inv.remove(str(pair[0]), int(pair[1]))
	progress("interact", {"target": target})
	return ""


func interact_wanted(target: String) -> bool:
	for qid in active_list():
		for o in stage_def(qid).get("objectives", []):
			if o.get("type", "") == "interact" and str(o.get("target", "")) == target:
				return true
	return false


func read_note(nid: String, open_ui: bool = true) -> void:
	var first: bool = not Game.w()["notes"].has(nid)
	Game.w()["notes"][nid] = true
	if first:
		Game.gain_xp(DB.cfgf("xp.read_note", 15), "note")
		Events.note_read.emit(nid)
		progress("notes", {"note": nid})
	if open_ui:
		Events.open_screen.emit("note", {"id": nid})


# ------------------------------------------------------------------ marcadores para a bússola
## Lista de alvos do objetivo atual da missão rastreada: [{pos: Vector3, label}].
func markers() -> Array:
	var out: Array = []
	var qid := tracked()
	if qid == "" or Game.world == null or not Game.world.has_method("find_target"):
		return out
	var objs: Array = stage_def(qid).get("objectives", [])
	for i in range(objs.size()):
		var o: Dictionary = objs[i]
		if objective_progress(qid, i) >= objective_needed(o):
			continue
		var p: Variant = Game.world.find_target(o)
		if p != null:
			out.append({"pos": p, "label": T.field("quest", DB.quests[qid], "name")})
	if out.is_empty():
		var reg_v: Variant = DB.quests[qid].get("region", "")
		var reg := str(reg_v) if reg_v != null else ""      # null: missão espalhada por várias regiões
		if reg != "" and reg != Game.region_id() and Game.world.has_method("exit_toward"):
			var p2: Variant = Game.world.exit_toward(reg)
			if p2 != null:
				out.append({"pos": p2, "label": T.field("quest", DB.quests[qid], "name")})
	return out


# ------------------------------------------------------------------ diálogos
func dlg(npc: String) -> Dictionary:
	return DB.dialogues.get(npc, {})


## Escolhe o nó inicial avaliando as condições "start".
func dlg_begin(npc: String) -> String:
	for s in dlg(npc).get("start", []):
		if cond_ok(s.get("if", {})):
			return str(s.get("goto", ""))
	return ""


func dlg_node(npc: String, node: String) -> Dictionary:
	return dlg(npc).get("nodes", {}).get(node, {})


func dlg_choices(npc: String, node: String) -> Array:
	var out: Array = []
	for c in dlg_node(npc, node).get("choices", []):
		if cond_ok(c.get("if", {})):
			out.append(c)
	return out


func cond_ok(c: Dictionary) -> bool:
	for k in c.keys():
		var v: Variant = c[k]
		match k:
			"objective":
				if not at_stage(str(v[0]), int(v[1])):
					return false
			"quest_available":
				if not available(str(v)):
					return false
			"quest_state":
				if state_of(str(v[0])) != str(v[1]):
					return false
			"flag":
				if not Game.flag(str(v)):
					return false
			"not_flag":
				if Game.flag(str(v)):
					return false
			"true_ending":
				var ok: bool = Game.flag("true_ending_pages") and Game.state["artifacts"]["owned"].has("art_primordial_ember")
				if ok != bool(v):
					return false
			"has_item":
				if Game.inv.count(str(v)) <= 0:
					return false
	return true


## Aplica efeitos de nó ou escolha. Devolve uma fala extra (ex.: boato) ou "".
func apply_effects(npc: String, e: Dictionary) -> String:
	var extra := ""
	for k in e.keys():
		var v: Variant = e[k]
		match k:
			"complete_talk":
				progress("talk", {"npc": str(v), "tag": "*"})
			"start_quest":
				var lst: Array = v if typeof(v) == TYPE_ARRAY else [v]
				for qid in lst:
					if available(str(qid)):
						start(str(qid))
			"set_flag":
				var fl: Array = v if typeof(v) == TYPE_ARRAY else [v]
				for f in fl:
					Game.set_flag(str(f))
			"take":
				for pair in v:
					Game.inv.remove(str(pair[0]), int(pair[1]))
			"give":
				for pair in v:
					Game.inv.add(str(pair[0]), int(pair[1]))
			"echo_heard":
				if not Game.w()["echoes"].has(npc):
					Game.w()["echoes"][npc] = true
					progress("echoes", {})
			"rumor":
				extra = rumor()
			"follow":
				Game.set_flag("follow_" + str(v))
			"open_station":
				Events.open_screen.emit("crafting", {"station": str(v), "npc": npc})
			"open_shop":
				Events.open_screen.emit("shop", {"merchant": str(v)})
			"open_screen":
				Events.open_screen.emit(str(v), {"npc": npc})
			"repair_all":
				if not Game.inv.repair_all():
					Events.notify.emit(T.t("shop.no_gold"), "bad")
				else:
					Audio.play("craft_hammer")
			"sell_ears":
				var n := Game.inv.count("goblin_ear")
				if n > 0:
					Game.inv.remove("goblin_ear", n)
					Game.inv.add_gold(n * int(DB.raw.get("quests", {}).get("bounty_board", {}).get("goblin_ear_gold", 5)))
					Audio.play("gold")
			"ending":
				trigger_ending(str(v))
			"heal":
				if Game.player:
					Game.player.heal_full()
			"wait":
				Events.open_screen.emit("wait", {})
	return extra


func rumor() -> String:
	var rs: Array = DB.dialogue.get("rumors", [])
	if rs.is_empty():
		return ""
	var i := randi() % rs.size()
	if i == _last_rumor:
		i = (i + 1) % rs.size()
	_last_rumor = i
	return str(rs[i])


# ------------------------------------------------------------------ quadro de contratos
func board_cfg() -> Dictionary:
	return DB.raw.get("quests", {}).get("bounty_board", {})


func refresh_bounties() -> void:
	var cfg := board_cfg()
	var offers: Array = []
	var lv := Game.level()
	var reg := _bounty_region()
	for i in range(int(cfg.get("slots", 3))):
		var kinds: Array = cfg.get("kinds", ["hunt"])
		var kind: String = kinds[randi() % kinds.size()]
		var b := {"kind": kind, "progress": 0, "accepted": false}
		match kind:
			"hunt":
				var pool: Array = DB.enemies.keys().filter(func(e): return reg in DB.enemies[e].get("regions", []))
				if pool.is_empty():
					pool = ["goblin_raider"]
				b["target"] = pool[randi() % pool.size()]
				var hc: Array = cfg.get("hunt_counts", [6, 12])
				b["count"] = randi_range(int(hc[0]), int(hc[1]))
			"gather":
				var g: Array = cfg.get("gather", [["ash_herb", 10]])
				var pick: Array = g[randi() % g.size()]
				b["target"] = pick[0]
				b["count"] = int(pick[1])
			"elite":
				var els: Array = DB.elites_fixed.keys().filter(func(e): return not Game.w()["dead"].has(e) and not DB.elites_fixed[e].get("night_only", false))
				if els.is_empty():
					b["kind"] = "hunt"
					b["target"] = "goblin_raider"
					b["count"] = 10
				else:
					b["target"] = els[randi() % els.size()]
					b["count"] = 1
		var gr: Array = cfg.get("gold", [100, 2000])
		b["gold"] = int(lerp(float(gr[0]), float(gr[1]), clamp(float(lv - 1) / 49.0, 0.0, 1.0)) * (2.0 if b["kind"] == "elite" else 1.0))
		b["xp"] = int(Stats.xp_to_next(lv) * float(cfg.get("xp_pct_next_level", 0.2)))
		if randf() < float(cfg.get("bonus_chance", 0.25)):
			var bon: Array = cfg.get("bonus", ["rune_random"])
			b["bonus"] = bon[randi() % bon.size()]
		offers.append(b)
	var kept: Array = Game.state.get("bounties", []).filter(func(x): return x.get("accepted", false))
	Game.state["bounties"] = kept + offers.slice(0, max(0, int(cfg.get("slots", 3)) - 0))
	Game.state["bounty_offers_day"] = int(Game.w().get("day", 1))


func _bounty_region() -> String:
	var best := "hanged_woods"
	var lv := Game.level()
	for rid in DB.regions.keys():
		var r: Array = DB.regions[rid].get("level", [1, 3])
		if lv >= int(r[0]) and lv <= int(r[1]) and rid != "brumavale":
			best = rid
	return best


func accept_bounty(i: int) -> void:
	var bs: Array = Game.state.get("bounties", [])
	if i < bs.size():
		bs[i]["accepted"] = true
		if bs[i]["kind"] == "gather":
			bs[i]["progress"] = min(Game.inv.count(str(bs[i]["target"])), int(bs[i]["count"]))


func bounty_done(b: Dictionary) -> bool:
	if b["kind"] == "gather":
		return Game.inv.count(str(b["target"])) >= int(b["count"])
	return int(b.get("progress", 0)) >= int(b["count"])


func claim_bounty(i: int) -> bool:
	var bs: Array = Game.state.get("bounties", [])
	if i >= bs.size() or not bs[i].get("accepted", false) or not bounty_done(bs[i]):
		return false
	var b: Dictionary = bs[i]
	if b["kind"] == "gather":
		Game.inv.remove(str(b["target"]), int(b["count"]))
	Game.inv.add_gold(int(b["gold"]))
	Game.gain_xp(float(b["xp"]), "bounty")
	if b.has("bonus"):
		Game.inv.add(str(b["bonus"]), 1)
	bs.remove_at(i)
	Audio.play("gold")
	return true


func _bounty_kill(eid: String, elite_id: String) -> void:
	for b in Game.state.get("bounties", []):
		if not b.get("accepted", false):
			continue
		if b["kind"] == "hunt" and str(b["target"]) == eid:
			b["progress"] = int(b["progress"]) + 1
		elif b["kind"] == "elite" and str(b["target"]) == elite_id:
			b["progress"] = 1


# ------------------------------------------------------------------ finais
func ending_def(eid: String) -> Dictionary:
	for e in DB.raw.get("quests", {}).get("endings", []):
		if e.get("id", "") == eid:
			return e
	return {}


func trigger_ending(eid: String) -> void:
	Game.set_flag("ending_" + eid)
	Game.state["last_ending"] = eid
	Events.ending_reached.emit(eid)
	Events.open_screen.emit("ending", {"id": eid})
