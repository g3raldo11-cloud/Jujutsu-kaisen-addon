## O que acontece ao interagir (tecla E) com cada tipo de objeto do mundo: Lanternas, baús (com
## fechadura), sacos de saque, itens de missão, recursos (coleta com tempo), notas, saídas, estações
## de criação, baú pessoal, NPCs e ecos, segredos, sinos, Eco de Brasa, interações de missão
## (cadáver do tutorial, ponte, elevador, jaulas, velas, corpo do rei) e as mecânicas de chefe.
class_name Interactions
extends RefCounted

## Itens que podem sair de baús, por faixa de nível da região (1–5).
const CHEST_POOL := {
	1: ["potion_health_minor", "potion_health_minor", "potion_mana_minor", "bandage", "antidote", "arrow_common", "bolt_common", "hard_bread", "withered_apple", "torch", "lockpick", "jerky"],
	2: ["potion_health", "potion_health_minor", "potion_mana", "bandage", "antidote", "arrow_barbed", "arrow_poison", "bolt_common", "bomb_fire", "bomb_smoke", "goat_cheese", "lockpick", "whetstone", "repair_kit", "torch"],
	3: ["potion_health", "potion_mana", "tonic_breath", "tonic_iron", "holy_water", "arrow_fire", "arrow_silver", "bolt_heavy", "bomb_shrapnel", "oil_holy", "oil_flaming", "mushroom_pie", "repair_kit", "lockpick"],
	4: ["potion_health_major", "potion_mana", "tonic_fury", "elixir_mind", "arrow_explosive", "arrow_ice", "bomb_ice", "oil_freezing", "oil_venom", "wolf_stew", "white_incense", "repair_kit"],
	5: ["potion_health_major", "potion_mana_major", "elixir_cat_eye", "white_incense", "holy_water", "arrow_stun", "arrow_explosive", "ogre_feast", "abbey_wine", "lantern_shard"],
}


static func run(it: Interactable, pl: Node) -> void:
	if it == null or not is_instance_valid(it) or not it.enabled:
		return
	match it.kind:
		"lantern":
			_lantern(it)
		"chest":
			_chest(it, pl)
		"loot":
			_loot(it)
		"pickup":
			_pickup(it)
		"resource":
			_resource(it, pl)
		"note":
			_note(it)
		"exit":
			_exit(it)
		"station":
			Events.open_screen.emit("craft", {"station": it.id})
		"stash":
			Events.open_screen.emit("stash", {})
		"npc":
			_npc(it)
		"secret":
			_secret(it)
		"bell":
			if Game.world and Game.world.has_method("ring_bell"):
				Game.world.ring_bell(it)
		"ember_echo":
			Game.recover_ember_echo()
			FX.burst(it.global_position + Vector3(0, 1, 0), "ember", 40, 0.1, 4.0)
			Audio.play("lantern_rest", it.global_position)
			it.queue_free()
		"quest":
			_quest(it, pl)
		"inspect":
			Events.notify.emit(T.t("world.inspect." + it.id) if T.table.has("world.inspect." + it.id) else T.t("world.destroy_hint"), "info")
		"brazier":
			var b: Variant = it.data.get("boss")
			if b and is_instance_valid(b) and b.has_method("light_brazier"):
				b.light_brazier(it)
		"crystal":
			var b2: Variant = it.data.get("boss")
			if b2 and is_instance_valid(b2) and b2.has_method("light_crystal"):
				b2.light_crystal(it)
		_:
			QuestSys.try_interact_objective(it.id)


## Tempo para interações de segurar (coleta, cristais), com o bônus de Mãos Leves do Ladino.
static func hold_time(it: Interactable) -> float:
	var t := float(it.data.get("hold", 0.0))
	if it.kind == "resource" and str(Game.state["player"]["class_id"]) == "rogue":
		for p in DB.classes.get("rogue", {}).get("passives", []):
			if str(p.get("id", "")) == "light_hands":
				t *= 1.0 - float(p.get("gather_speed", 0.25))
	return t


# =============================================================== Lanterna
static func _lantern(it: Interactable) -> void:
	var lid := it.id
	if not Game.w()["lanterns_lit"].has(lid):
		Game.world.light_lantern(lid)
		FX.burst(it.global_position + Vector3(0.4, 1.6, 0), "ember", 30, 0.1, 3.0)
		FX.flash_light(it.global_position + Vector3(0, 1.6, 0), Color("#FFD070"), 12.0, 0.8)
		Events.notify.emit(T.t("world.lantern_lit", [str(it.data["def"].get("name", ""))]), "good")
	Game.w()["last_lantern"] = lid
	Game.w()["last_lantern_region"] = Game.region_id()
	Events.open_screen.emit("lantern", {"id": lid, "name": str(it.data["def"].get("name", ""))})


## Descansar numa Lanterna (5.11): cura total, recarrega o Frasco, limpa estados, renasce inimigos
## comuns e salva.
static func rest(lid: String) -> void:
	var pl: Node = Game.player
	if pl == null:
		return
	if pl.in_combat():
		Events.notify.emit(T.t("world.rest_combat"), "bad")
		return
	pl.heal_full()
	pl.add_macula(-1000.0, true)
	Game.state["flask"]["charges"] = Game.flask_max()
	Game.w()["last_lantern"] = lid
	Game.w()["last_lantern_region"] = Game.region_id()
	if Game.world and Game.world.has_method("respawn_enemies"):
		Game.world.respawn_enemies()
	Audio.play("lantern_rest")
	Events.lantern_rested.emit(lid)
	Events.notify.emit(T.t("world.rested"), "good")


# =============================================================== baús
static func _chest(it: Interactable, pl: Node) -> void:
	var locked := str(it.data.get("locked", ""))
	if locked != "":
		Events.open_screen.emit("lockpick", {"it": it, "difficulty": locked})
		return
	open_chest(it, pl)


## Abre o baú (chamado direto ou após a fechadura) e entrega o conteúdo.
static func open_chest(it: Interactable, _pl: Node) -> void:
	if not is_instance_valid(it):
		return
	var kind := str(it.data.get("kind", "wood"))
	if not it.data.has("contents"):
		it.data["contents"] = chest_contents(kind)
		Game.state["stats"]["chests"] = int(Game.state["stats"].get("chests", 0)) + 1
		Audio.play("chest_open", it.global_position)
		if it.visual:
			var tw := it.create_tween()
			tw.tween_property(it.visual, "scale", Vector3(1.05, 0.9, 1.05), 0.1)
			tw.tween_property(it.visual, "scale", Vector3.ONE, 0.15)
		FX.burst(it.global_position + Vector3(0, 0.8, 0), "dust", 10, 0.08, 1.5)
		QuestSys.progress("chest", {"kind": kind})
		# Baú Maculado: chance de um guardião elite aparecer
		var cdef: Dictionary = DB.loot_tables.get("chests", {}).get(kind, {})
		if kind == "maculate" and randf() < float(cdef.get("elite_chance", 0.0)) and Game.world and Game.world.has_method("spawn_enemy"):
			var pool := ["goblin_raider", "hollow_knight", "rift_cultist", "drowned"]
			var lv := Game.level() + Game.enemy_level_bonus()
			var e: Node = Game.world.spawn_enemy(pool[randi() % pool.size()], lv, it.global_position + Vector3(3, 0, 0), {"alerted": true, "elite": true, "maculate": true})
			if e:
				Events.notify.emit(T.t("world.chest_guardian"), "bad")
	var left := take(it.data["contents"])
	it.data["contents"] = left
	if _empty(left):
		Game.w()["opened"][it.id] = true
		it.enabled = false
		it.label = ""
		if it.visual:
			it.visual.rotation.x = 0.0
	else:
		Events.notify.emit(T.t("inv.full_left"), "bad")


static func chest_contents(kind: String) -> Dictionary:
	var cdef: Dictionary = DB.loot_tables.get("chests", {}).get(kind, {})
	var tier := int(DB.loot_tables.get("region_tier", {}).get(Game.region_id(), 1))
	var items: Array = []
	var gear: Array = []
	var ir: Array = cdef.get("items", [1, 2])
	var pool: Array = CHEST_POOL.get(clampi(tier, 1, 5), CHEST_POOL[1])
	for i in range(randi_range(int(ir[0]), int(ir[1]))):
		var id := str(pool[randi() % pool.size()])
		var qty := 1
		if id.begins_with("arrow") or id.begins_with("bolt"):
			qty = randi_range(5, 12)
		elif id in ["lockpick", "bandage"]:
			qty = randi_range(1, 3)
		items.append([id, qty])
	if cdef.has("materials"):
		var mr: Array = cdef["materials"]
		var res: Array = DB.regions.get(Game.region_id(), {}).get("resources", [])
		if not res.is_empty():
			for i in range(randi_range(int(mr[0]), int(mr[1]))):
				var pick: Array = res[randi() % res.size()]
				items.append([str(pick[0]), randi_range(1, 3)])
	for pair in cdef.get("extra", []):
		items.append([str(pair[0]), int(pair[1])])
	if randf() < float(cdef.get("gear_chance", 0.0)):
		var min_r := str(cdef.get("min_rarity", ""))
		if randf() < float(cdef.get("rare_chance", 0.0)):
			min_r = "rare"
		if randf() < float(cdef.get("epic_chance", 0.0)):
			min_r = "epic"
		var ilvl := Game.level() + Game.enemy_level_bonus()
		var g := ItemGen.roll_gear(ilvl, str(Game.state["player"]["class_id"]), float(Game.stats.get("item_find", 0.0)), Game.is_night(), min_r)
		if not g.is_empty():
			if kind == "maculate" and randf() < float(cdef.get("cursed_chance", 0.0)) and not DB.curses.is_empty():
				var ck: Array = DB.curses.keys()
				g["curses"] = [str(ck[randi() % ck.size()])]
			gear.append(g)
	var gr: Array = cdef.get("gold", [10, 40])
	var gold := int(randi_range(int(gr[0]), int(gr[1])) * (1.0 + float(Game.stats.get("gold_find", 0.0))) * (1.0 + 0.4 * (tier - 1)))
	# Mapa do Tesouro de Brumavale e chave mestra não vêm de baús comuns
	return {"items": items, "gear": gear, "gold": gold}


static func _empty(c: Dictionary) -> bool:
	return (c.get("items", []) as Array).is_empty() and (c.get("gear", []) as Array).is_empty() and int(c.get("gold", 0)) <= 0


## Coloca o conteúdo no inventário. Retorna o que não coube.
static func take(c: Dictionary) -> Dictionary:
	var left := {"items": [], "gear": [], "gold": 0}
	var gold := int(c.get("gold", 0))
	if gold > 0:
		Game.inv.add_gold(gold)
		Audio.play("gold", null, -4.0)
	for pair in c.get("items", []):
		var rest := Game.inv.add(str(pair[0]), int(pair[1]))
		if rest > 0:
			(left["items"] as Array).append([str(pair[0]), rest])
	for g in c.get("gear", []):
		var r2 := Game.inv.add(g, 1)
		if r2 > 0:
			(left["gear"] as Array).append(g)
		elif ItemGen.rarity_rank(str(g.get("rarity", "common"))) >= ItemGen.rarity_rank("legendary"):
			Audio.ui("ui_legendary")
	return left


static func _loot(it: Interactable) -> void:
	var left := take(it.data)
	if _empty(left):
		Audio.play("pickup", it.global_position, -4.0)
		it.queue_free()
	else:
		it.data = left
		Events.notify.emit(T.t("inv.full_left"), "bad")


# =============================================================== itens, recursos, notas
static func _pickup(it: Interactable) -> void:
	var rest := Game.inv.add(it.id, int(it.data.get("qty", 1)))
	if rest > 0:
		Events.notify.emit(T.t("inv.full"), "bad")
		return
	Game.w()["picked"][str(it.data.get("key", it.id))] = true
	Audio.play("pickup", it.global_position)
	QuestSys.progress("collect", {"item": it.id}, 0)
	it.queue_free()


static func _resource(it: Interactable, pl: Node) -> void:
	var node_kind := str(it.data.get("node", "herb"))
	var nd: Dictionary = DB.loot_tables.get("resource_nodes", {}).get(node_kind, {})
	if nd.has("needs") and not Game.inv.has(str(nd["needs"])):
		Events.notify.emit(T.t("world.needs_tool", [DB.item_name(str(nd["needs"]))]), "bad")
		return
	var qty := int(it.data.get("qty", 1))
	qty += randi_range(0, 1)
	var rest := Game.inv.add(it.id, qty)
	if rest >= qty:
		Events.notify.emit(T.t("inv.full"), "bad")
		return
	Game.w()["picked"][str(it.data.get("key", it.id))] = true
	var snd := "hit_stone" if node_kind in ["ore", "crystal"] else ("hit_wood" if node_kind == "wood" else "pickup")
	Audio.play(snd, it.global_position)
	FX.burst(it.global_position + Vector3(0, 0.5, 0), "stone" if node_kind in ["ore", "crystal"] else "leaf", 10, 0.08, 2.0)
	if pl and pl.has_method("noise_event") and node_kind == "ore":
		pl.noise_event(it.global_position, 12.0)
	it.queue_free()


static func _note(it: Interactable) -> void:
	QuestSys.read_note(it.id, true)
	if it.visual:
		it.visual.visible = false


# =============================================================== saídas
static func _exit(it: Interactable) -> void:
	var e: Dictionary = it.data.get("exit", {})
	if e.has("requires_flag") and not Game.flag(str(e["requires_flag"])):
		Events.notify.emit(T.t("world.exit_blocked." + str(e["requires_flag"])) if T.table.has("world.exit_blocked." + str(e["requires_flag"])) else T.t("world.exit_blocked"), "bad")
		return
	if e.has("requires_item") and not Game.inv.has(str(e["requires_item"])):
		Events.notify.emit(T.t("world.exit_needs_item", [DB.item_name(str(e["requires_item"]))]), "bad")
		return
	if Game.player and Game.player.in_combat() and Game.world and Game.world.any_alert_near(Game.player.global_position, 20.0):
		Events.notify.emit(T.t("world.exit_combat"), "bad")
		return
	Game.travel(str(e["to"]), str(e.get("spawn", "default")))


# =============================================================== pessoas
static func _npc(it: Interactable) -> void:
	if it.id == "board":
		Events.open_screen.emit("board", {})
		return
	QuestSys.progress("talk", {"npc": it.id})
	Events.open_screen.emit("dialogue", {"npc": it.id})


# =============================================================== segredos
static func _secret(it: Interactable) -> void:
	var s: Dictionary = it.data.get("secret", {})
	var sid := it.id
	if Game.w()["secrets"].has(sid):
		return
	if s.get("night_only", false) and not Game.is_night():
		Events.notify.emit(T.t("world.secret_night"), "info")
		return
	if s.get("day_only", false) and Game.is_night():
		Events.notify.emit(T.t("world.secret_day"), "info")
		return
	if s.has("requires_artifacts") and Game.state["artifacts"]["owned"].size() < int(s["requires_artifacts"]):
		Events.notify.emit(T.t("world.secret_artifacts", [int(s["requires_artifacts"])]), "info")
		return
	Game.w()["secrets"][sid] = true
	Game.state["stats"]["secrets"] = int(Game.state["stats"].get("secrets", 0)) + 1
	var rew: Variant = s.get("reward", {})
	if typeof(rew) == TYPE_DICTIONARY:
		if rew.has("artifact"):
			Game.give_artifact(str(rew["artifact"]))
		for pair in rew.get("items", []):
			Game.inv.add(str(pair[0]), int(pair[1]))
		if rew.has("gold"):
			Game.inv.add_gold(int(rew["gold"]))
	Game.gain_xp(DB.cfgf("xp.discover_location", 50), "secret")
	Events.notify.emit(T.t("world.secret_found"), "good")
	Audio.stinger("secret")
	FX.burst(it.global_position + Vector3(0, 1, 0), "ember", 24, 0.1, 3.0)
	QuestSys.progress("secret", {"target": sid})
	it.enabled = false
	it.label = ""


# =============================================================== missões
static func _quest(it: Interactable, _pl: Node) -> void:
	var tid := it.id
	# Ponte Caída
	if it.data.has("bridge"):
		if Game.flag(str(it.data["bridge"].get("fix_flag", "bridge_fixed"))):
			it.queue_free()
			return
		if not QuestSys.interact_wanted(tid):
			Events.notify.emit(T.t("world.bridge_broken"), "info")
			return
		var err := QuestSys.try_interact_objective(tid)
		if err != "":
			Events.notify.emit(err, "bad")
			return
		Game.world.fix_bridge(tid)
		Audio.play("craft_hammer", it.global_position)
		Events.notify.emit(T.t("world.bridge_fixed"), "good")
		it.queue_free()
		return
	# Portões e elevador
	if it.data.has("gate"):
		var g: Dictionary = it.data["gate"]
		var flag := str(g.get("open_flag", tid))
		if Game.flag(flag):
			if str(g.get("kind", "")) == "elevator":
				_ride_elevator(it)
			return
		if not QuestSys.interact_wanted(tid):
			Events.notify.emit(T.t("world.elevator_broken") if str(g.get("kind", "")) == "elevator" else T.t("world.gate_closed"), "info")
			return
		var err2 := QuestSys.try_interact_objective(tid)
		if err2 != "":
			Events.notify.emit(err2, "bad")
			return
		Game.set_flag(flag)
		Audio.play("chain_break", it.global_position)
		Events.notify.emit(T.t("world.elevator_fixed") if str(g.get("kind", "")) == "elevator" else T.t("world.gate_opened"), "good")
		return
	match tid:
		"tutorial_corpse":
			var wpn: Dictionary = Game.w().get("tutorial_weapon", {})
			if not wpn.is_empty():
				Game.inv.s["equipment"]["main1"] = wpn
				Game.w().erase("tutorial_weapon")
				Events.equipment_changed.emit()
				Events.notify.emit(T.t("world.took_weapon", [ItemGen.display_name(wpn)]), "good")
				Audio.play("unsheath")
			Game.w()["interacted"]["tutorial_corpse"] = true
			QuestSys.try_interact_objective(tid)
			it.enabled = false
			it.label = ""
			return
		"gf_treasury_letter":
			QuestSys.try_interact_objective(tid)
			QuestSys.read_note("note_aldren_letter", true)
			return
	var key := str(it.data.get("key", tid))
	var k := str(it.data.get("kind", ""))
	match k:
		"cage":
			if Game.w()["interacted"].has(key):
				return
			Game.w()["interacted"][key] = true
			Audio.play("chain_break", it.global_position)
			if it.visual:
				it.visual.visible = false
			FX.burst(it.global_position + Vector3(0, 1, 0), "dust", 14, 0.1, 2.0)
			Events.notify.emit(T.t("world.cage_opened"), "good")
			QuestSys.try_interact_objective(tid)
			it.enabled = false
		"candles":
			if not QuestSys.interact_wanted(tid):
				Events.notify.emit(T.t("world.candles"), "info")
				return
			Game.w()["interacted"][key] = true
			FX.flash_light(it.global_position + Vector3(0, 1.5, 0), Color("#FFD070"), 10.0, 1.0)
			Audio.play("lantern_light", it.global_position)
			QuestSys.try_interact_objective(tid)
			it.enabled = false
		"king_body":
			Game.w()["interacted"][key] = true
			QuestSys.try_interact_objective(tid)
			Events.notify.emit(T.t("world.king_body"), "info")
		"arena":
			Events.notify.emit(T.t("world.arena_gate"), "info")
			QuestSys.try_interact_objective(tid)
		"banner":
			# estandarte de acampamento: só dá para queimar depois de limpar o acampamento
			if Game.w()["interacted"].has(key):
				return
			var cid := str(it.data.get("camp", ""))
			if Game.world and Game.world.has_method("camp_active") and Game.world.camp_active(cid):
				Events.notify.emit(T.t("world.banner_guarded"), "bad")
				return
			Game.w()["interacted"][key] = true
			FX.burst(it.global_position + Vector3(0, 1.6, 0), "fire", 22, 0.12, 2.5)
			FX.flash_light(it.global_position + Vector3(0, 1.5, 0), Color("#FF9030"), 8.0, 0.6)
			Audio.play("fire_ignite", it.global_position)
			if it.visual:
				it.visual.visible = false
			Events.notify.emit(T.t("world.banner_burned"), "good")
			QuestSys.try_interact_objective(tid)
			it.enabled = false
		"waymark":
			# marco antigo: recebe as pedras do caminho
			if Game.w()["interacted"].has(key):
				Events.notify.emit(T.t("world.waymark_done"), "info")
				return
			if not QuestSys.interact_wanted(tid):
				Events.notify.emit(T.t("world.waymark"), "info")
				return
			var err4 := QuestSys.try_interact_objective(tid)
			if err4 != "":
				Events.notify.emit(err4, "bad")
				return
			Game.w()["interacted"][key] = true
			FX.flash_light(it.global_position + Vector3(0, 1.5, 0), Color("#9FC8FF"), 12.0, 1.2)
			FX.burst(it.global_position + Vector3(0, 1.2, 0), "spark", 20, 0.1, 2.0)
			Audio.play("lantern_light", it.global_position)
			Events.notify.emit(T.t("world.waymark_restored"), "good")
		_:
			var err3 := QuestSys.try_interact_objective(tid)
			if err3 != "":
				Events.notify.emit(err3, "bad")


static func _ride_elevator(it: Interactable) -> void:
	var pl: Node3D = Game.player
	if pl == null:
		return
	# o elevador leva ao nível de baixo da mina (ou de volta para cima)
	var down := pl.global_position.y > it.global_position.y - 2.0
	var target := it.global_position + Vector3(0, -18.0 if down else 18.0, 0)
	var g := Hits.ground_at(target + Vector3(0, 30, 0))
	Audio.play("chain_break", it.global_position, -4.0, 0.8)
	if Game.main and Game.main.has_method("fade"):
		Game.main.fade(0.4)
	pl.teleport(g + Vector3(1.5, 0.3, 0))
