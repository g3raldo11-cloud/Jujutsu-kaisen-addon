## Criação e melhoria (seção 13): receitas por bancada, profissões (níveis 1–10, XP, descontos),
## qualidade (Tosco, Comum, Bem-feito, Obra-prima), equipamentos pelo padrão por faixa (13.5) com
## catalisadores e escolha de afixo, melhoria +1 a +10 (A5), runas (13.8), purificação (13.9),
## desmontagem (13.10), reforja de afixos (13.11), pergaminhos de receita e o Frasco Vigilante.
## Os materiais saem da Bolsa de Materiais e do Baú pessoal automaticamente.
class_name Crafting
extends RefCounted

const PROFESSIONS := ["smithing", "tailoring", "alchemy", "enchanting"]
const STATION_PROF := {"forge": "smithing", "tailor": "tailoring", "alchemy_table": "alchemy", "altar": "enchanting", "field_bench": "smithing"}
const METAL_WEAPONS := ["sword", "axe", "mace", "greatsword", "waraxe", "warhammer", "dagger", "shortsword", "crossbow"]
const WOOD_WEAPONS := ["shortbow", "longbow", "staff", "wand"]
const SMALL_PIECES := ["head", "hands", "feet"]


# =============================================================== bancadas
## Modos de cada bancada (aba da tela de criação).
static func modes(station: String) -> Array:
	match station:
		"forge":
			return ["craft", "gear", "upgrade", "reforge", "dismantle", "repair"]
		"tailor":
			return ["craft", "gear", "upgrade", "reforge", "dismantle"]
		"alchemy_table":
			return ["craft", "dismantle"]
		"altar":
			return ["craft", "enchant", "purify", "awaken", "flask", "dismantle"]
		"field_bench":
			return ["craft", "gear", "upgrade", "dismantle"]
	return ["craft"]


## Bancadas cujas receitas aparecem nesta (a bancada de campo junta forja e alquimia).
static func recipe_stations(station: String) -> Array:
	if station == "field_bench":
		return ["forge", "alchemy_table"]
	return [station]


static func upgrade_cap(station: String) -> int:
	if station == "field_bench":
		return int(DB.cfg("crafting.upgrade.field_bench_max", 5))
	return int(DB.cfg("crafting.upgrade.max", 10))


# =============================================================== profissões
## Profissão de uma receita ("" para culinária e flechas, que não têm nível).
static func rprof(r: Dictionary) -> String:
	var p: Variant = r.get("profession", "")
	if p == null or not (str(p) in PROFESSIONS):
		return ""
	return str(p)


static func prof(p: String) -> Dictionary:
	var ps: Dictionary = Game.state.get("professions", {})
	if not ps.has(p):
		ps[p] = {"level": 1, "xp": 0}
	return ps[p]


static func prof_level(p: String) -> int:
	if not (p in PROFESSIONS):
		return 10
	return int(prof(p).get("level", 1))


static func prof_name(p: String) -> String:
	return str(DB.cfg("crafting.professions." + p, p))


static func prof_xp_needed(lv: int) -> int:
	var table: Array = DB.cfg("crafting.profession_levels_xp", [100])
	if lv >= 10 or lv - 1 >= table.size():
		return 0
	return int(table[lv - 1])


static func add_prof_xp(p: String, amount: int) -> void:
	if p == "" or not PROFESSIONS.has(p):
		return
	var d := prof(p)
	if int(d["level"]) >= 10:
		return
	d["xp"] = int(d["xp"]) + amount
	while int(d["level"]) < 10 and int(d["xp"]) >= prof_xp_needed(int(d["level"])):
		d["xp"] = int(d["xp"]) - prof_xp_needed(int(d["level"]))
		d["level"] = int(d["level"]) + 1
		Events.notify.emit(T.t("craft.prof_level", [prof_name(p), int(d["level"])]), "good")
		Audio.ui("ui_legendary")
		Events.profession_leveled.emit(p, int(d["level"]))


## Faixa máxima liberada pelo nível da profissão (Nv 1 = I, 3 = II, 5 = III, 7 = IV, 9 = V).
static func max_tier(p: String) -> int:
	var lv := prof_level(p)
	var t := 0
	for need in DB.cfg("crafting.tier_unlock_levels", [1, 3, 5, 7, 9]):
		if lv >= int(need):
			t += 1
	return maxi(1, t)


static func discount(p: String) -> float:
	var lv := prof_level(p)
	var n := 0
	for need in DB.cfg("crafting.material_discount_levels", [4, 6, 8, 10]):
		if p != "" and lv >= int(need):
			n += 1
	return n * DB.cfgf("crafting.material_discount_step", 0.1)


# =============================================================== materiais
static func have(id: String) -> int:
	var n := Game.inv.count(id)
	for it in Game.inv.s.get("stash", []):
		if typeof(it) == TYPE_DICTIONARY and str(it.get("id", "")) == id:
			n += int(it.get("qty", 1))
	return n


static func take(id: String, qty: int) -> bool:
	if have(id) < qty:
		return false
	var from_inv: int = mini(Game.inv.count(id), qty)
	if from_inv > 0:
		Game.inv.remove(id, from_inv)
	qty -= from_inv
	var stash: Array = Game.inv.s.get("stash", [])
	for i in range(stash.size() - 1, -1, -1):
		if qty <= 0:
			break
		var it: Dictionary = stash[i]
		if str(it.get("id", "")) == id:
			var t: int = mini(int(it.get("qty", 1)), qty)
			it["qty"] = int(it.get("qty", 1)) - t
			qty -= t
			if int(it["qty"]) <= 0:
				stash.remove_at(i)
	Events.inventory_changed.emit()
	return true


## Lista [[id, qtd]] com desconto de profissão aplicado.
static func cost_list(pairs: Array, p: String = "") -> Array:
	var d := discount(p) if p in PROFESSIONS else 0.0
	var out: Array = []
	for pr in pairs:
		var q := int(pr[1])
		if d > 0.0:
			q = maxi(1, int(ceil(q * (1.0 - d))))
		out.append([str(pr[0]), q])
	return out


static func missing(pairs: Array, gold: int = 0) -> String:
	for pr in pairs:
		if have(str(pr[0])) < int(pr[1]):
			return T.t("craft.missing", [DB.item_name(str(pr[0]))])
	if gold > 0 and Game.inv.gold() < gold:
		return T.t("shop.no_gold")
	return ""


static func pay(pairs: Array, gold: int = 0) -> bool:
	if missing(pairs, gold) != "":
		return false
	for pr in pairs:
		take(str(pr[0]), int(pr[1]))
	if gold > 0:
		Game.inv.add_gold(-gold)
	return true


## Onde achar um material (dica do 13.12).
static func where(id: String) -> String:
	var d := DB.find_any_item(id)
	return str(d.get("where", ""))


# =============================================================== receitas
## Nome de uma receita: o do item que ela cria ou, num projeto, o nome do próprio projeto.
static func recipe_name(r: Dictionary) -> String:
	if r.has("name"):
		return str(r["name"])
	var iid := str(r.get("result", {}).get("item", ""))
	if DB.legendaries.has(iid):
		return T.field("legendary", DB.legendaries[iid], "name")
	return DB.item_name(iid)


static func known(rid: String) -> bool:
	return Game.state.get("known_recipes", {}).has(rid)


static func learn(rid: String, notify: bool = true) -> bool:
	if not DB.recipes.has(rid) or known(rid):
		return false
	Game.state["known_recipes"][rid] = true
	if not Game.state.has("new_recipes"):
		Game.state["new_recipes"] = {}
	if not DB.recipes[rid].has("blueprint"):
		Game.state["new_recipes"][rid] = true
	if notify:
		Events.notify.emit(T.t("craft.learned", [recipe_name(DB.recipes[rid])]), "good")
	return true


## Ler um Pergaminho de Receita (item "scroll_<receita>").
static func read_scroll(scroll_id: String) -> bool:
	var rid := scroll_id.substr(7)
	if not DB.recipes.has(rid):
		return false
	if known(rid):
		Events.notify.emit(T.t("craft.already_known"), "info")
		return false
	Game.inv.remove(scroll_id, 1)
	learn(rid)
	Audio.ui("ui_page")
	return true


## Receitas de nível liberadas automaticamente quando a profissão alcança o nível pedido.
static func refresh_level_recipes() -> void:
	for rid in DB.recipes.keys():
		var r: Dictionary = DB.recipes[rid]
		var lt := str(r.get("learn", {}).get("type", ""))
		if lt == "level" and not known(rid) and prof_level(rprof(r)) >= int(r.get("profession_level", 1)):
			learn(rid, false)
		elif lt == "osvin" and Game.flag("met_osvin") and not known(rid):
			learn(rid, false)


static func recipes_for(station: String, only_known: bool = true) -> Array:
	refresh_level_recipes()
	var sts := recipe_stations(station)
	var out: Array = []
	for rid in DB.recipes.keys():
		var r: Dictionary = DB.recipes[rid]
		if not (str(r.get("station", "")) in sts) or r.has("blueprint"):
			continue
		if only_known and not known(rid):
			continue
		out.append(r)
	out.sort_custom(func(a, b):
		if str(a.get("category", "")) != str(b.get("category", "")):
			return str(a.get("category", "")) < str(b.get("category", ""))
		return int(a.get("profession_level", 1)) < int(b.get("profession_level", 1)))
	return out


static func recipe_tier(r: Dictionary) -> int:
	var lv := int(r.get("profession_level", 1))
	var t := 0
	for need in DB.cfg("crafting.tier_unlock_levels", [1, 3, 5, 7, 9]):
		if lv >= int(need):
			t += 1
	return maxi(1, t)


static func recipe_cost(r: Dictionary) -> Array:
	var pairs: Array = []
	for m in r.get("materials", []):
		pairs.append([str(m["item"]), int(m.get("qty", 1))])
	return cost_list(pairs, rprof(r))


static func _base_item_for(r: Dictionary) -> Dictionary:
	var bi: Dictionary = r.get("base_item", {})
	if bi.is_empty():
		return {}
	var best := {}
	for it in Game.inv.s["backpack"]:
		if str(it.get("type", "")) == str(bi.get("type", "")) and int(it.get("tier", 0)) >= int(bi.get("tier", 1)) and not it.has("legendary"):
			if best.is_empty() or int(it.get("tier", 0)) < int(best.get("tier", 0)):
				best = it
	return best


static func can_craft(r: Dictionary, times: int = 1) -> String:
	if not known(str(r.get("id", ""))):
		return T.t("craft.unknown")
	var p := rprof(r)
	if p != "" and prof_level(p) < int(r.get("profession_level", 1)):
		return T.t("craft.need_level", [prof_name(p), int(r.get("profession_level", 1))])
	if r.has("base_item") and _base_item_for(r).is_empty():
		var bi: Dictionary = r["base_item"]
		return T.t("craft.need_base", [ItemGen.base_name({"kind": "weapon", "type": str(bi.get("type", "")), "tier": int(bi.get("tier", 4))})])
	var pairs: Array = []
	for pr in recipe_cost(r):
		pairs.append([pr[0], int(pr[1]) * times])
	var miss := missing(pairs)
	if miss != "":
		return miss
	if Game.inv.s["backpack"].size() >= Game.inv.slots_max() and DB.stack_kind(str(r["result"]["item"])) != "material":
		return T.t("inv.full")
	return ""


## Quantas vezes dá para criar com os materiais atuais.
static func max_times(r: Dictionary) -> int:
	var n := 999
	for pr in recipe_cost(r):
		n = mini(n, have(str(pr[0])) / maxi(1, int(pr[1])))
	return maxi(0, mini(n, 99))


static func quality_chances(p: String) -> Array:
	var lv := prof_level(p)
	var ch: Array = [0.3, 0.6, 0.1, 0.0]
	for row in DB.cfg("crafting.quality.chances_by_level", []):
		if lv >= int(row[0]) and lv <= int(row[1]):
			ch = (row[2] as Array).duplicate()
	var lck := float(Game.stats.get("attrs", {}).get("lck", 0))
	var extra: float = minf(lck * DB.cfgf("crafting.quality.lck_masterwork_per_point", 0.002), float(ch[1]))
	ch[3] = float(ch[3]) + extra
	ch[1] = float(ch[1]) - extra
	return ch


static func roll_quality(p: String) -> String:
	var ch := quality_chances(p)
	var order: Array = DB.cfg("crafting.quality.order", ["crude", "normal", "fine", "masterwork"])
	var x := randf()
	var acc := 0.0
	for i in range(order.size()):
		acc += float(ch[i])
		if x < acc:
			return str(order[i])
	return "normal"


static func _craft_sound(station: String) -> void:
	match station:
		"forge", "field_bench":
			Audio.play("craft_hammer")
		"tailor":
			Audio.play("craft_sew")
		"alchemy_table", "altar":
			Audio.play("craft_brew")
		_:
			Audio.play("pickup")


## Cria uma receita "times" vezes. Devolve os itens criados (dicionários).
static func craft(r: Dictionary, times: int = 1) -> Array:
	var made: Array = []
	times = maxi(1, times)
	if can_craft(r, times) != "":
		return made
	var rid := str(r["id"])
	var p := rprof(r)
	var res: Dictionary = r["result"]
	for n in range(times):
		var pairs := recipe_cost(r)
		if not pay(pairs):
			break
		var first: bool = not Game.state.get("crafted", {}).has(rid)
		var quality := "normal"
		if res.get("legendary", false):
			var base := _base_item_for(r)
			Game.inv.remove_item(base)
			var leg := ItemGen.make_legendary(str(res["item"]), int(base.get("tier", 4)), int(base.get("ilvl", 0)))
			quality = roll_quality(p)
			leg["quality"] = quality
			leg["crafted"] = true
			Game.inv.add(leg)
			made.append(leg)
		else:
			var qty := int(res.get("qty", 1))
			if p != "" and prof_level(p) >= int(DB.cfg("crafting.double_consumable_level", 10)) and randf() < DB.cfgf("crafting.double_consumable_chance", 0.05):
				qty *= 2
			Game.inv.add(str(res["item"]), qty)
			made.append({"id": str(res["item"]), "qty": qty})
		Game.state["crafted"][rid] = int(Game.state["crafted"].get(rid, 0)) + 1
		var pxp := int(DB.cfg("crafting.profession_xp_per_tier", 10)) * recipe_tier(r)
		if first:
			pxp *= int(DB.cfg("crafting.first_craft_mult", 3))
			Game.gain_xp(DB.cfgf("xp.craft_first_time", 30), "craft")
		if quality == "masterwork":
			pxp *= int(DB.cfg("crafting.masterwork_mult", 2))
		add_prof_xp(p, pxp)
	if made.size() > 0:
		Game.state.get("new_recipes", {}).erase(rid)
		for it in made:
			Events.item_crafted.emit(it)
		QuestSys.progress("craft", {"item": str(res["item"])}, made.size())
	return made


# =============================================================== equipamentos pelo padrão (13.5)
## Projetos de equipamento disponíveis numa bancada: [{kind, type, slot, mat}].
static func gear_blueprints(station: String) -> Array:
	var out: Array = []
	var cls_id := str(Game.state["player"]["class_id"])
	var eq: Dictionary = DB.classes.get(cls_id, {}).get("equipment", {})
	var own: Array = eq.get("main", []) + eq.get("offhand", [])
	var armor_types: Array = []
	var weapons: Array = []
	var offhands: Array = []
	match station:
		"forge", "field_bench":
			weapons = METAL_WEAPONS
			offhands = ["shield_small", "shield_medium", "shield_tower"]
			armor_types = ["chain", "plate"]
		"tailor":
			weapons = WOOD_WEAPONS
			offhands = ["grimoire"]
			armor_types = ["leather", "cloth"]
		"altar":
			offhands = ["orb"]
	for w in weapons:
		out.append({"kind": "weapon", "type": w, "slot": "", "mat": "wood" if w in WOOD_WEAPONS else "metal", "own": w in own})
	for o in offhands:
		out.append({"kind": "offhand", "type": o, "slot": "", "mat": "metal" if str(o).begins_with("shield") else ("leather" if o == "grimoire" else "crystal"), "own": o in own})
	for at in armor_types:
		for sl in ItemGen.ARMOR_SLOTS:
			out.append({"kind": "armor", "type": at, "slot": sl, "mat": "metal" if at in ["chain", "plate"] else at, "own": at in eq.get("armor", [])})
	out.sort_custom(func(a, b): return bool(a["own"]) and not bool(b["own"]))
	return out


static func gear_prof(bp: Dictionary) -> String:
	if bp["kind"] == "armor" and bp["type"] in ["leather", "cloth"]:
		return "tailoring"
	if bp["type"] in WOOD_WEAPONS or bp["type"] == "grimoire":
		return "tailoring"
	if bp["type"] == "orb":
		return "enchanting"
	return "smithing"


static func gear_cost(bp: Dictionary, tier: int) -> Dictionary:
	var pats: Array = DB.cfg("crafting.gear_patterns", [])
	var pat: Dictionary = pats[clampi(tier, 1, pats.size()) - 1] if pats.size() > 0 else {}
	var mat := str(bp.get("mat", "metal"))
	var pairs: Array = []
	var woods: Array = DB.cfg("crafting.tier_woods", ["dead_wood"])
	var wood := str(woods[clampi(tier, 1, woods.size()) - 1])
	match mat:
		"metal", "leather", "cloth":
			for pr in pat.get(mat, []):
				pairs.append([str(pr[0]), int(pr[1])])
		"wood":
			var metal: Array = pat.get("metal", [["iron_ingot", 2]])
			pairs.append([wood, 3])
			if bp["type"] in ["shortbow", "longbow"]:
				pairs.append(["bowstring", 1])
				pairs.append([str(metal[0][0]), 1])
			else:
				var foci: Array = DB.cfg("crafting.staff_focus", [])
				var focus: Variant = foci[clampi(tier, 1, foci.size()) - 1] if foci.size() > 0 else null
				if focus != null:
					pairs.append([str(focus), 1])
				else:
					pairs.append([str(metal[0][0]), 1])
		"crystal":
			var foci2: Array = DB.cfg("crafting.staff_focus", [])
			var f2: Variant = foci2[clampi(tier, 1, foci2.size()) - 1] if foci2.size() > 0 else null
			pairs.append(["blue_crystal" if f2 == null else str(f2), 2])
			pairs.append(["runic_dust", 1])
	if bp["kind"] == "armor" and bp["type"] == "plate" and pairs.size() > 0:
		pairs[0] = [pairs[0][0], int(pairs[0][1]) + int(DB.cfg("crafting.plate_extra_ingot", 1))]
	if bp["kind"] == "armor" and str(bp.get("slot", "")) in SMALL_PIECES:
		var share := DB.cfgf("crafting.small_piece_share", 0.6)
		for i in range(pairs.size()):
			pairs[i] = [pairs[i][0], maxi(1, int(ceil(int(pairs[i][1]) * share)))]
	return {"materials": cost_list(pairs, gear_prof(bp)), "gold": int(pat.get("gold", 50))}


static func catalyst_cost(kind: String) -> Array:
	var c: Dictionary = DB.cfg("crafting.catalysts." + kind, {})
	var out: Array = []
	for k in c.keys():
		out.append([str(k), int(c[k])])
	return out


## Faixa máxima de um projeto: a liberada pelo nível da profissão ou a de um projeto aprendido por
## pergaminho (receita com "blueprint", como o Arco Longo do Caçador do Túmulo do Guarda-Caça).
static func max_tier_for(bp: Dictionary) -> int:
	var t := max_tier(gear_prof(bp))
	for rid in Game.state.get("known_recipes", {}).keys():
		var b: Dictionary = DB.recipes.get(rid, {}).get("blueprint", {})
		if str(b.get("kind", "")) == str(bp.get("kind", "")) and str(b.get("type", "")) == str(bp.get("type", "")):
			t = maxi(t, int(b.get("tier", 1)))
	return t


static func can_craft_gear(bp: Dictionary, tier: int, catalyst: String = "") -> String:
	var p := gear_prof(bp)
	if tier > max_tier_for(bp):
		return T.t("craft.need_level", [prof_name(p), int(DB.cfg("crafting.tier_unlock_levels", [1, 3, 5, 7, 9])[clampi(tier, 1, 5) - 1])])
	var c := gear_cost(bp, tier)
	var pairs: Array = (c["materials"] as Array).duplicate()
	if catalyst != "":
		pairs += catalyst_cost(catalyst)
	var miss := missing(pairs, int(c["gold"]))
	if miss != "":
		return miss
	if Game.inv.s["backpack"].size() >= Game.inv.slots_max():
		return T.t("inv.full")
	return ""


## Cria a peça. Incomum por padrão: devolve o item com "affix_choices" (3 afixos) para o jogador escolher.
static func craft_gear(bp: Dictionary, tier: int, catalyst: String = "") -> Dictionary:
	if can_craft_gear(bp, tier, catalyst) != "":
		return {}
	var c := gear_cost(bp, tier)
	var pairs: Array = (c["materials"] as Array).duplicate()
	if catalyst != "":
		pairs += catalyst_cost(catalyst)
	if not pay(pairs, int(c["gold"])):
		return {}
	var rarity := str(DB.cfg("crafting.crafted_rarity", "uncommon"))
	if catalyst == "rare":
		rarity = "rare"
	elif catalyst == "epic":
		rarity = "epic"
	var ranges: Array = DB.cfg("tiers.ilvl_ranges", [[1, 10]])
	var rg: Array = ranges[clampi(tier, 1, ranges.size()) - 1]
	var ilvl := clampi(Game.level(), int(rg[0]), int(rg[1]))
	var it: Dictionary
	match str(bp["kind"]):
		"weapon":
			it = ItemGen.make_weapon(str(bp["type"]), tier, rarity, ilvl, true)
		"offhand":
			it = ItemGen.make_offhand(str(bp["type"]), tier, rarity, ilvl, true)
		_:
			it = ItemGen.make_armor(str(bp["type"]), str(bp["slot"]), tier, rarity, ilvl, true)
	var p := gear_prof(bp)
	var q := roll_quality(p)
	it["quality"] = q
	it["crafted"] = true
	# o primeiro afixo (o de Incomum) é escolhido pelo jogador entre 3 sorteados
	var cands := affix_candidates(it, int(DB.cfg("crafting.affix_choices", 3)))
	if cands.size() > 0 and it["affixes"].size() > 0:
		it["affix_choices"] = cands
	if q == "masterwork":
		_add_random_affix(it)
	var key := "gear_%s_%s_%d" % [bp["type"], bp.get("slot", ""), tier]
	var first: bool = not Game.state["crafted"].has(key)
	Game.state["crafted"][key] = int(Game.state["crafted"].get(key, 0)) + 1
	var pxp := int(DB.cfg("crafting.profession_xp_per_tier", 10)) * tier
	if first:
		pxp *= int(DB.cfg("crafting.first_craft_mult", 3))
		Game.gain_xp(DB.cfgf("xp.craft_first_time", 30), "craft")
	if q == "masterwork":
		pxp *= int(DB.cfg("crafting.masterwork_mult", 2))
	add_prof_xp(p, pxp)
	return it


## Confirma a escolha de afixo e põe o item na mochila.
static func finish_gear(it: Dictionary, choice: int) -> void:
	var cands: Array = it.get("affix_choices", [])
	if choice >= 0 and choice < cands.size() and it["affixes"].size() > 0:
		it["affixes"][0] = cands[choice]
	it.erase("affix_choices")
	Game.inv.add(it)
	Events.item_crafted.emit(it)
	QuestSys.progress("craft", {"item": str(it.get("type", ""))}, 1)


static func affix_candidates(it: Dictionary, n: int, exclude: Array = []) -> Array:
	var used: Array = []
	for af in it.get("affixes", []):
		used.append(str(af[0]))
	var pool: Array = []
	var rules: Dictionary = DB.raw.get("affixes", {}).get("rules", {})
	var no_attr: bool = int(it.get("tier", 1)) <= 1
	for aid in DB.affixes.keys():
		if aid in used or aid in exclude:
			continue
		if no_attr and aid in rules.get("attribute_affixes", []):
			continue
		pool.append(aid)
	pool.shuffle()
	var out: Array = []
	for i in range(mini(n, pool.size())):
		out.append([pool[i], snapped(ItemGen.affix_value(str(pool[i]), int(it.get("tier", 1))), 0.001)])
	return out


static func _add_random_affix(it: Dictionary) -> void:
	var c := affix_candidates(it, 1)
	if c.size() > 0:
		it["affixes"].append(c[0])


# =============================================================== melhoria +1 a +10 (A5)
static func material_class(it: Dictionary) -> String:
	if it.get("kind", "") == "armor":
		var at := str(it.get("type", ""))
		if at in ["leather", "cloth"]:
			return at
	return "metal"


static func can_upgrade_at(it: Dictionary, station: String) -> bool:
	if it.is_empty() or not it.has("tier") or it.get("kind", "") == "accessory":
		return false
	var mc := material_class(it)
	var ty := str(it.get("type", ""))
	if station == "tailor":
		return mc in ["leather", "cloth"] or ty in WOOD_WEAPONS or ty == "grimoire"
	if station in ["forge", "field_bench"]:
		return mc == "metal" and not (ty in WOOD_WEAPONS) and ty != "grimoire"
	return false


static func upgrade_info(it: Dictionary, station: String = "forge") -> Dictionary:
	var lv := int(it.get("upgrade", 0))
	var to := lv + 1
	var info := {"to": to, "error": "", "materials": [], "gold": 0, "chance": 0.0, "drops": false}
	if to > upgrade_cap(station):
		info["error"] = T.t("craft.max_upgrade", [upgrade_cap(station)])
		return info
	var up: Dictionary = DB.cfg("crafting.upgrade", {})
	var tier := clampi(int(it.get("tier", 1)), 1, 5)
	var mats: Dictionary = up.get("main_material_by_tier", {})
	var mc := material_class(it)
	var list: Array = mats.get(mc, mats.get("metal", ["iron_ingot"]))
	var main := str(list[clampi(tier, 1, list.size()) - 1])
	var qty: Array = up.get("main_material_qty", [2])
	var pairs: Array = [[main, int(qty[clampi(to, 1, qty.size()) - 1])]]
	var extra: Array = up.get("extra", [])
	if to - 1 < extra.size():
		for pr in extra[to - 1]:
			pairs.append([str(pr[0]), int(pr[1])])
	var gb: Array = up.get("gold_base_by_tier", [40, 120, 300, 650, 1200])
	var gold := int(float(gb[tier - 1]) * float(up.get("gold_mult", 0.5)) * to)
	var chances: Array = up.get("chance", [1.0])
	var ch := float(chances[clampi(to, 1, chances.size()) - 1])
	if int(it.get("upgrade_fails", 0)) >= int(up.get("pity_after_fails", 3)):
		ch = minf(1.0, ch + float(up.get("pity_bonus", 0.15)))
	info["materials"] = pairs
	info["gold"] = gold
	info["chance"] = ch
	info["drops"] = to >= int(up.get("fail_drops_level_from", 8))
	var miss := missing(pairs, gold)
	if miss != "":
		info["error"] = miss
	return info


## Resultado: "ok", "fail" (perde materiais) ou "drop" (perde materiais e cai 1 nível).
static func do_upgrade(it: Dictionary, station: String, use_oil: bool) -> String:
	var info := upgrade_info(it, station)
	if str(info["error"]) != "":
		return ""
	pay(info["materials"], int(info["gold"]))
	var oil_used := false
	if use_oil and bool(info["drops"]) and have("protection_oil") > 0:
		oil_used = true
	var p := "tailoring" if station == "tailor" else "smithing"
	if randf() < float(info["chance"]):
		it["upgrade"] = int(info["to"])
		it["upgrade_fails"] = 0
		it["upgrade_spent"] = (it.get("upgrade_spent", []) as Array) + info["materials"]
		Audio.play("bell", null, -6.0, 1.6)
		add_prof_xp(p, 5 * int(it.get("tier", 1)))
		_changed(it)
		Events.item_upgraded.emit(it)
		return "ok"
	it["upgrade_fails"] = int(it.get("upgrade_fails", 0)) + 1
	Audio.play("hit_metal", null, -2.0, 0.7)
	if bool(info["drops"]):
		if oil_used:
			take("protection_oil", 1)
		else:
			it["upgrade"] = maxi(0, int(it.get("upgrade", 0)) - 1)
			_changed(it)
			return "drop"
	_changed(it)
	return "fail"


static func _changed(it: Dictionary) -> void:
	for k in Game.inv.s["equipment"].keys():
		if Game.inv.s["equipment"][k] == it:
			Events.equipment_changed.emit()
			break
	Events.inventory_changed.emit()


# =============================================================== runas (13.8)
static func rune_slots(it: Dictionary) -> int:
	var r := str(it.get("rarity", "common"))
	if r in ["epic", "legendary"]:
		return int(DB.cfg("crafting.runes.slots.epic", 2))
	return int(DB.cfg("crafting.runes.slots.default", 1))


static func rune_target_ok(it: Dictionary, rune_id: String) -> bool:
	var ri := ItemGen.rune_info(rune_id)
	if ri.is_empty() or not it.has("tier"):
		return false
	var tgt := str(ri.get("target", "weapon"))
	if tgt == "weapon":
		return it.get("kind", "") == "weapon"
	return it.get("kind", "") in ["armor", "offhand"]


static func rune_error(it: Dictionary, rune_id: String) -> String:
	var ri := ItemGen.rune_info(rune_id)
	if ri.is_empty():
		return "?"
	if not rune_target_ok(it, rune_id):
		return T.t("craft.rune_wrong_target")
	var g := int(ri.get("grade", 1))
	var gl: Array = DB.cfg("crafting.runes.grade_levels", [1, 5, 9])
	if prof_level("enchanting") < int(gl[clampi(g, 1, 3) - 1]):
		return T.t("craft.need_level", [prof_name("enchanting"), int(gl[clampi(g, 1, 3) - 1])])
	var cost: Array = DB.cfg("crafting.runes.apply_cost", [100, 400, 1200])
	if Game.inv.gold() < int(cost[clampi(g, 1, 3) - 1]):
		return T.t("shop.no_gold")
	if have(rune_id) <= 0:
		return T.t("craft.missing", [ItemGen.rune_name(rune_id)])
	return ""


static func rune_cost(rune_id: String) -> int:
	var g := int(ItemGen.rune_info(rune_id).get("grade", 1))
	var cost: Array = DB.cfg("crafting.runes.apply_cost", [100, 400, 1200])
	return int(cost[clampi(g, 1, 3) - 1])


## Aplica a runa; com os espaços cheios, substitui a do espaço "replace" (a anterior é destruída).
static func apply_rune(it: Dictionary, rune_id: String, replace: int = 0) -> bool:
	if rune_error(it, rune_id) != "":
		return false
	Game.inv.add_gold(-rune_cost(rune_id))
	take(rune_id, 1)
	var runes: Array = it.get("runes", [])
	if runes.size() >= rune_slots(it):
		runes[clampi(replace, 0, runes.size() - 1)] = rune_id
	else:
		runes.append(rune_id)
	it["runes"] = runes
	add_prof_xp("enchanting", 10 * int(ItemGen.rune_info(rune_id).get("grade", 1)))
	Audio.play("craft_brew")
	_changed(it)
	return true


# =============================================================== purificação (13.9)
static func purify_cost() -> Dictionary:
	var c: Dictionary = DB.cfg("crafting.purify", {})
	var pairs: Array = []
	for k in ["holy_water", "sacred_wax", "rift_fragment"]:
		if c.has(k):
			pairs.append([k, int(c[k])])
	return {"materials": pairs, "gold": int(c.get("gold", 1000))}


## Remove a maldição: o item vira Épico mantendo os 2 afixos fortes; 10% de chance de um afixo extra.
static func purify(it: Dictionary) -> String:
	if it.get("curses", []).is_empty():
		return ""
	var c := purify_cost()
	if not pay(c["materials"], int(c["gold"])):
		return ""
	it["curses"] = []
	it.erase("_locked")
	it["rarity"] = "epic"
	var bonus := randf() < DB.cfgf("crafting.purify.bonus_affix_chance", 0.1)
	if bonus:
		_add_random_affix(it)
	Audio.play("light_cast")
	add_prof_xp("enchanting", 40)
	_changed(it)
	return "bonus" if bonus else "ok"


# =============================================================== desmontagem (13.10)
static func dismantle_preview(it: Dictionary) -> Array:
	var out: Array = []
	if it.is_empty() or not it.has("tier"):
		return out
	if it.get("kind", "") == "accessory":
		return [["ash_dust", 1]]
	var bp := {"kind": it.get("kind", "weapon"), "type": it.get("type", ""), "slot": it.get("slot", ""), "mat": ""}
	if bp["kind"] == "armor":
		bp["mat"] = "metal" if it.get("type", "") in ["chain", "plate"] else str(it.get("type", ""))
	elif str(it.get("type", "")) in WOOD_WEAPONS:
		bp["mat"] = "wood"
	elif str(it.get("type", "")) == "grimoire":
		bp["mat"] = "leather"
	elif str(it.get("type", "")) == "orb":
		bp["mat"] = "crystal"
	else:
		bp["mat"] = "metal"
	var base: Dictionary = gear_cost(bp, clampi(int(it.get("tier", 1)), 1, 5))
	for pr in base["materials"]:
		out.append([str(pr[0]), int(pr[1])])
	return out


static func dismantle(it: Dictionary) -> Array:
	var got: Array = []
	if it.is_empty() or bool(it.get("fav", false)):
		return got
	var lck := float(Game.stats.get("attrs", {}).get("lck", 0))
	var dd: Dictionary = DB.cfg("crafting.disassemble", {})
	var share := randf_range(float(dd.get("min", 0.3)), float(dd.get("max", 0.5))) + lck * float(dd.get("lck_per_point", 0.005))
	for pr in dismantle_preview(it):
		var q := int(floor(int(pr[1]) * share + randf()))
		if q > 0:
			got.append([str(pr[0]), q])
	var r := str(it.get("rarity", "common"))
	if r == "epic":
		for pr in dd.get("epic_extra", []):
			got.append([str(pr[0]), int(pr[1])])
	elif r == "legendary":
		for pr in dd.get("legendary_extra", []):
			got.append([str(pr[0]), int(pr[1])])
	for pr in it.get("upgrade_spent", []):
		var q2 := int(floor(int(pr[1]) * float(dd.get("upgrade_refund", 0.5))))
		if q2 > 0:
			got.append([str(pr[0]), q2])
	Game.inv.remove_item(it)
	for pr in got:
		Game.inv.add(str(pr[0]), int(pr[1]), false)
	# chance de aprender a receita de um lendário
	if it.has("legendary"):
		var rid := "r_" + str(it["legendary"])
		if DB.recipes.has(rid) and not known(rid) and randf() < float(dd.get("learn_chance", 0.15)) + lck * float(dd.get("learn_lck_per_point", 0.005)):
			learn(rid)
	Audio.play("craft_hammer", null, -4.0, 1.2)
	return got


# =============================================================== reforja (13.11)
static func reforge_cost(it: Dictionary) -> Dictionary:
	var rf: Dictionary = DB.cfg("crafting.reforge", {})
	var n := int(it.get("reforges", 0))
	var gold := int(rf.get("gold_per_tier", 200)) * int(it.get("tier", 1))
	if bool(rf.get("cost_doubles", true)):
		gold *= int(pow(2, n))
	return {"materials": [["runic_dust", int(rf.get("runic_dust", 1))]], "gold": gold}


static func reforge_error(it: Dictionary) -> String:
	var rf: Dictionary = DB.cfg("crafting.reforge", {})
	if it.has("legendary") or not it.get("curses", []).is_empty() or str(it.get("rarity", "")) == "cursed":
		return T.t("craft.no_reforge")
	if it.get("affixes", []).is_empty():
		return T.t("craft.no_affixes")
	if prof_level("enchanting") < int(rf.get("min_enchanting", 3)):
		return T.t("craft.need_level", [prof_name("enchanting"), int(rf.get("min_enchanting", 3))])
	if int(it.get("reforges", 0)) >= int(rf.get("max", 5)):
		return T.t("craft.reforge_max")
	var c := reforge_cost(it)
	return missing(c["materials"], int(c["gold"]))


## Paga e devolve 3 opções para o afixo de índice "slot".
static func reforge_roll(it: Dictionary, slot: int) -> Array:
	if reforge_error(it) != "":
		return []
	var c := reforge_cost(it)
	pay(c["materials"], int(c["gold"]))
	it["reforges"] = int(it.get("reforges", 0)) + 1
	var keep: Array = []
	for i in range(it["affixes"].size()):
		if i != slot:
			keep.append(str(it["affixes"][i][0]))
	keep.append(str(it["affixes"][slot][0]))
	Audio.play("craft_brew")
	return affix_candidates(it, int(DB.cfg("crafting.reforge.options", 3)), keep)


static func reforge_apply(it: Dictionary, slot: int, choice: Array) -> void:
	if choice.size() == 2 and slot >= 0 and slot < it["affixes"].size():
		it["affixes"][slot] = choice
	_changed(it)


# =============================================================== Frasco Vigilante (12.2)
static func flask_info() -> Dictionary:
	var fl: Dictionary = Game.state.get("flask", {})
	var cdef: Dictionary = DB.consumables.get("vigil_flask", {})
	return {
		"charges": int(fl.get("charges", 3)), "max": int(fl.get("max", 3)), "max_cap": int(cdef.get("max_charges", 8)),
		"potency": int(fl.get("potency", 0)), "potency_cap": int(cdef.get("max_upgrades", 5)),
		"heal_pct": float(cdef.get("effect", {}).get("heal_pct", 0.35)) + int(fl.get("potency", 0)) * float(cdef.get("potency_step", 0.05)),
	}


static func flask_upgrade(kind: String) -> bool:
	var fi := flask_info()
	var fl: Dictionary = Game.state["flask"]
	if kind == "charge":
		if int(fi["max"]) >= int(fi["max_cap"]) or not take("lantern_shard", 1):
			return false
		fl["max"] = int(fl["max"]) + 1
		fl["charges"] = Game.flask_max()
		Events.notify.emit(T.t("item.flask_upgraded", [int(fl["max"])]), "good")
	else:
		if int(fi["potency"]) >= int(fi["potency_cap"]) or not take("sacred_ashes", 1):
			return false
		fl["potency"] = int(fl.get("potency", 0)) + 1
		Events.notify.emit(T.t("item.flask_potency"), "good")
	Audio.play("lantern_light")
	return true
