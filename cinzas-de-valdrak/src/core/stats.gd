## Fórmulas de atributos, derivados, XP, escala de inimigos e dano (seções 5, 9.3 e A6).
## Todas as constantes vêm de balance_config.json (DB.cfg).
class_name Stats
extends RefCounted

const ATTRS := ["str", "dex", "int", "vit", "end", "lck"]
const DMG_TYPES := ["slash", "pierce", "impact", "fire", "ice", "lightning", "shadow", "light", "poison"]
const PHYS := ["slash", "pierce", "impact"]


## Limites suaves (5.2): rendimento total até 40, metade até 60, um quarto acima.
static func eff_attr(v: float) -> float:
	var c1: float = DB.cfgf("attributes.soft_cap_1", 40)
	var c2: float = DB.cfgf("attributes.soft_cap_2", 60)
	var y1: float = DB.cfgf("attributes.soft_cap_1_yield", 0.5)
	var y2: float = DB.cfgf("attributes.soft_cap_2_yield", 0.25)
	if v <= c1:
		return v
	if v <= c2:
		return c1 + (v - c1) * y1
	return c1 + (c2 - c1) * y1 + (v - c2) * y2


static func round_tens(v: float) -> int:
	return int(round(v / 10.0) * 10.0)


## XP para passar do nível n ao n+1: arredondar_para_dezena(100 × n^1,5 + 60 × n).
static func xp_to_next(n: int) -> int:
	return round_tens(DB.cfgf("xp.base", 100) * pow(n, DB.cfgf("xp.exponent", 1.5)) + DB.cfgf("xp.linear", 60) * n)


static func xp_total_to(level: int) -> int:
	var t := 0
	for n in range(1, level):
		t += xp_to_next(n)
	return t


## Multiplicadores de A6. kind: "hp", "damage" ou "xp".
static func enemy_mult(kind: String, lv: int) -> float:
	var l := float(max(lv, 1))
	if kind == "xp":
		return pow(l, DB.cfgf("enemies.xp_exponent", 1.1))
	var c: Array = DB.cfg("enemies." + kind, [1, 0.1, 0.0018])
	return float(c[0]) + float(c[1]) * (l - 1.0) + float(c[2]) * (l - 1.0) * (l - 1.0)


static func enemy_scaled(base: float, kind: String, native_lv: int, lv: int) -> float:
	return base * enemy_mult(kind, lv) / enemy_mult(kind, native_lv)


static func level_diff_xp_mult(player_lv: int, enemy_lv: int) -> float:
	var d := enemy_lv - player_lv
	for row in DB.cfg("xp.level_diff_mods", []):
		if d >= int(row["min_diff"]):
			return float(row["mult"])
	return 0.05


## Bônus de escala da arma (10.6): soma de máx(0, attr − 10) × coef × 2,5%.
static func weapon_scaling_bonus(scaling: Dictionary, attrs: Dictionary) -> float:
	var coefs: Dictionary = DB.cfg("weapon_scaling", {})
	var threshold: float = DB.cfgf("weapon_scaling.attribute_threshold", 10)
	var per: float = DB.cfgf("weapon_scaling.bonus_per_point", 0.025)
	var total := 0.0
	for a in scaling.keys():
		var grade: String = str(scaling[a])
		var coef: float = float(coefs.get(grade, 0.0))
		total += max(0.0, eff_attr(float(attrs.get(a, 0))) - threshold) * coef * per
	return total


## Redução por defesa (9.3): DEF / (DEF + 50 + 10 × Nv do atacante), máximo 75%.
static func defense_reduction(defense: float, attacker_lv: int, pierce: bool = false) -> float:
	var d := defense
	if pierce:
		d *= 1.0 - DB.cfgf("damage.pierce_ignores_def", 0.2)
	if d <= 0.0:
		return 0.0
	var r := d / (d + DB.cfgf("damage.defense_constant", 50) + DB.cfgf("damage.defense_per_attacker_level", 10) * attacker_lv)
	return min(r, DB.cfgf("damage.max_reduction", 0.75))


static func clamp_resist(r: float) -> float:
	return clamp(r, DB.cfgf("damage.resist_min", -0.5), DB.cfgf("damage.resist_max", 0.8))


## Dano final (9.3). p: {raw, type, attacker_level, crit_mult, weak_mult, stealth_mult, defense, resist, extra_mult, rng}
static func final_damage(raw: float, dmg_type: String, attacker_lv: int, defense: float, resist: float, mults: float, variance: float) -> float:
	var red := 0.0
	if dmg_type in PHYS:
		red = defense_reduction(defense, attacker_lv, dmg_type == "pierce")
	else:
		red = defense_reduction(defense * 0.5, attacker_lv)
	var v := raw * (1.0 - red) * (1.0 - clamp_resist(resist)) * mults * variance
	return max(v, DB.cfgf("damage.min_damage", 1))


# ---------------------------------------------------------------- modificadores
## Soma todos os modificadores do personagem: talentos, equipamento (afixos, conjuntos, acessórios,
## runas, maldições), artefatos (poder + preço) e buffs ativos. Chaves terminadas em _set substituem.
static func gather_mods(state: Dictionary, buffs: Array = []) -> Dictionary:
	var m := {}
	var p: Dictionary = state.get("player", {})
	var tal: Dictionary = p.get("talents", {})
	for tid in tal.keys():
		var rank := int(tal[tid])
		if rank <= 0 or not DB.talent_index.has(tid):
			continue
		var t: Dictionary = DB.talent_index[tid]
		_add_ranked(m, t.get("stat", ""), t.get("values", []), rank)
		if t.has("stat2"):
			_add_ranked(m, t.get("stat2", ""), t.get("values2", []), rank)
	var inv: Dictionary = state.get("inventory", {})
	var eq: Dictionary = inv.get("equipment", {})
	var set_counts := {}
	var type_counts := {}
	var ws := int(inv.get("weapon_set", 0))
	for slot in eq.keys():
		var it = eq[slot]
		if typeof(it) != TYPE_DICTIONARY or it.is_empty():
			continue
		if (slot == "main2" or slot == "off2") and ws == 0:
			continue
		if (slot == "main1" or slot == "off1") and ws == 1:
			continue
		var broken: bool = float(it.get("durability", 100)) <= 0.0
		var k := 1.0 if not broken else 0.5
		for af in it.get("affixes", []):
			var a: Dictionary = DB.affixes.get(af[0], {})
			if a.is_empty():
				continue
			var val := float(af[1]) * k
			add(m, str(a.get("stat", "")), val)
		for cid in it.get("curses", []):
			var c: Dictionary = DB.curses.get(cid, {})
			for key in c.get("effect", {}).keys():
				add(m, key, float(c["effect"][key]))
		for rid in it.get("runes", []):
			var rr := ItemGen.rune_info(str(rid))
			if not rr.is_empty():
				add(m, str(rr["stat"]), float(rr["value"]))
		if it.get("kind", "") == "accessory":
			var acc: Dictionary = DB.accessories.get(it.get("type", ""), {})
			for key in acc.get("effect", {}).keys():
				add(m, key, float(acc["effect"][key]))
		if it.get("kind", "") == "armor":
			var sid: String = str(it.get("set", ""))
			if sid != "":
				set_counts[sid] = int(set_counts.get(sid, 0)) + 1
			var at: String = str(it.get("type", ""))
			type_counts[at] = int(type_counts.get(at, 0)) + 1
	for sid in set_counts.keys():
		var s: Dictionary = DB.armors.get(sid, {})
		if int(set_counts[sid]) >= 2 and s.has("bonus2"):
			_add_dict(m, s["bonus2"])
		if int(set_counts[sid]) >= 4 and s.has("bonus4"):
			_add_dict(m, s["bonus4"])
	for at in type_counts.keys():
		if int(type_counts[at]) >= 5:
			var info: Dictionary = DB.armor_types.get(at, {})
			_add_dict(m, info.get("full_set_bonus", {}))
	m["_armor_type_counts"] = type_counts
	var arts: Dictionary = state.get("artifacts", {})
	for aid in arts.get("equipped", []):
		var a: Dictionary = DB.artifacts.get(aid, {})
		if a.is_empty():
			continue
		var lv: int = clamp(int(arts.get("owned", {}).get(aid, 1)), 1, 4)
		var pw: Array = a.get("power", [])
		if pw.size() > 0:
			_add_dict(m, pw[min(lv, pw.size()) - 1])
		_add_dict(m, a.get("price", {}))
	# passivas de classe que viram atributos
	match str(p.get("class_id", "")):
		"necromancer":
			for k in ["res_poison", "res_shadow", "res_light"]:
				add(m, k, float(_class_passive("necromancer", "macabre_pact_passive").get(k, 0.0)))
		"rogue":
			add(m, "noise_pct", float(_class_passive("rogue", "velvet_feet").get("noise_pct", 0.0)))
		"cleric":
			add(m, "res_macula", float(_class_passive("cleric", "lit_ember").get("macula_res", 0.0)))
	for b in buffs:
		_add_dict(m, b.get("stats", {}))
	return m


static func _class_passive(cls: String, pid: String) -> Dictionary:
	for pp in DB.classes.get(cls, {}).get("passives", []):
		if str(pp.get("id", "")) == pid:
			return pp
	return {}


static func add(m: Dictionary, key: String, v: float) -> void:
	if key == "" or key == "flag":
		return
	if key.ends_with("_set"):
		m[key] = v
	else:
		m[key] = float(m.get(key, 0.0)) + v


static func _add_dict(m: Dictionary, d: Variant) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	for k in d.keys():
		var v = d[k]
		if typeof(v) == TYPE_BOOL:
			v = 1.0 if v else 0.0
		if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
			add(m, str(k), float(v))
		elif k == "flag":
			m["flag_" + str(v)] = 1.0


static func _add_ranked(m: Dictionary, key: String, values: Array, rank: int) -> void:
	if key == "" or values.is_empty():
		return
	add(m, key, float(values[min(rank, values.size()) - 1]))


static func mget(m: Dictionary, key: String, fallback: float = 0.0) -> float:
	return float(m.get(key, fallback))


# ---------------------------------------------------------------- derivados (5.3)
static func compute(state: Dictionary, mods: Dictionary) -> Dictionary:
	var p: Dictionary = state.get("player", {})
	var lv := int(p.get("level", 1))
	var base_attrs: Dictionary = p.get("attrs", {})
	var attrs := {}
	var all_bonus := 0.0
	if mods.has("all_attr_per_10_levels"):
		all_bonus = floor(lv / 10.0) * mget(mods, "all_attr_per_10_levels")
	for a in ATTRS:
		var v := float(base_attrs.get(a, 5)) + mget(mods, a) + all_bonus
		# multiplicadores de atributo (Coração do Ogro: str_mult; Estômago de Grok: str_mult e vit_mult)
		v *= 1.0 + mget(mods, a + "_mult")
		attrs[a] = v
	var e := {}
	for a in ATTRS:
		e[a] = eff_attr(float(attrs[a]))
	var d := {"attrs": attrs, "eff": e, "level": lv}
	var hp: float = DB.cfgf("derived.hp.base", 100) + DB.cfgf("derived.hp.per_vit", 12) * e["vit"] + DB.cfgf("derived.hp.per_level", 5) * lv + mget(mods, "hp_flat")
	hp *= 1.0 + mget(mods, "max_hp_pct")
	var mana: float = DB.cfgf("derived.mana.base", 40) + DB.cfgf("derived.mana.per_int", 8) * e["int"] + DB.cfgf("derived.mana.per_level", 2) * lv + mget(mods, "mana_flat")
	mana *= 1.0 + mget(mods, "max_mana_pct")
	var stam: float = DB.cfgf("derived.stamina.base", 80) + DB.cfgf("derived.stamina.per_end", 4) * e["end"] + mget(mods, "stamina_flat")
	d["hp_max"] = round(max(hp, 1.0))
	d["mana_max"] = round(max(mana, 0.0))
	d["stamina_max"] = round(max(stam, 10.0))
	d["mana_regen"] = (DB.cfgf("derived.mana_regen.base", 1.5) + DB.cfgf("derived.mana_regen.per_int", 0.12) * e["int"]) * (1.0 + mget(mods, "mana_regen_pct"))
	d["carry"] = DB.cfgf("derived.carry.base", 40) + DB.cfgf("derived.carry.per_str", 1.5) * e["str"] + DB.cfgf("derived.carry.per_end", 1.0) * e["end"] + mget(mods, "carry_flat")
	var crit: float = DB.cfgf("derived.crit.base_pct", 5) + DB.cfgf("derived.crit.per_dex_pct", 0.2) * e["dex"] + DB.cfgf("derived.crit.per_lck_pct", 0.3) * e["lck"]
	d["crit"] = min(crit / 100.0 + mget(mods, "crit_chance"), DB.cfgf("derived.crit.max_pct", 60) / 100.0)
	d["crit_dmg"] = (DB.cfgf("derived.crit_damage.base_pct", 150) + DB.cfgf("derived.crit_damage.per_lck_pct", 0.5) * e["lck"]) / 100.0 + mget(mods, "crit_damage")
	d["item_find"] = DB.cfgf("derived.item_find_per_lck_pct", 1) * e["lck"] / 100.0 + mget(mods, "item_find")
	d["status_res"] = min(DB.cfgf("derived.status_res.per_vit_pct", 0.8) * e["vit"] / 100.0, DB.cfgf("derived.status_res.max_pct", 50) / 100.0)
	d["macula_res"] = min(DB.cfgf("derived.macula_res.per_vit_pct", 0.5) * e["vit"] / 100.0 + mget(mods, "res_macula"), DB.cfgf("derived.macula_res.max_pct", 75) / 100.0)
	d["extra_material"] = DB.cfgf("derived.extra_material_per_lck_pct", 0.5) * e["lck"] / 100.0 + mget(mods, "gold_material_find_pct")
	var dex_pts: float = min(e["dex"], DB.cfgf("attributes.dex_attack_speed_cap_points", 40))
	d["attack_speed"] = 1.0 + dex_pts * DB.cfgf("attributes.dex_attack_speed_per_point", 0.005) + mget(mods, "attack_speed_pct")
	d["draw_speed"] = 1.0 + min(e["dex"], 40.0) * DB.cfgf("attributes.dex_draw_speed_per_point", 0.008) + mget(mods, "draw_speed_pct")
	var int_pts: float = min(e["int"], DB.cfgf("attributes.int_cdr_cap_points", 40))
	d["cdr"] = clamp(int_pts * DB.cfgf("attributes.int_cdr_per_point", 0.003) + mget(mods, "cdr"), 0.0, 0.5)
	d["posture_dmg"] = 1.0 + e["str"] * DB.cfgf("attributes.str_posture_damage_per_point", 0.01) + mget(mods, "posture_damage_pct")
	# armadura e carga
	var inv: Dictionary = state.get("inventory", {})
	var eq: Dictionary = inv.get("equipment", {})
	var defense := 0.0
	var armor_posture := 0.0
	var noise := 0.0
	var w_equip := 0.0
	var penalties := {"weapon": false, "armor": false}
	var ws := int(inv.get("weapon_set", 0))
	for slot in eq.keys():
		var it = eq[slot]
		if typeof(it) != TYPE_DICTIONARY or it.is_empty():
			continue
		var inactive: bool = ((slot == "main2" or slot == "off2") and ws == 0) or ((slot == "main1" or slot == "off1") and ws == 1)
		var w_mult := 1.0 + mget(mods, "item_weight_mult")
		if it.get("kind", "") == "armor" and str(it.get("type", "")) == "plate":
			w_mult += mget(mods, "plate_weight_pct")      # preço do Grilhão Partido
		w_equip += ItemGen.weight(it) * w_mult
		if inactive:
			continue
		if it.get("kind", "") == "armor":
			var def_i := ItemGen.armor_defense(it)
			if not ItemGen.meets_requirements(it, attrs):
				def_i *= 1.0 + DB.cfgf("requirements_penalty.armor_defense", -0.3)
				penalties["armor"] = true
			defense += def_i
			var info: Dictionary = DB.armor_types.get(it.get("type", ""), {})
			var share: float = float(DB.raw.get("armors", {}).get("piece_share", {}).get(it.get("slot", "chest"), 0.2))
			armor_posture += float(info.get("posture", 0)) * share
			noise += float(info.get("noise", 0.0)) * share
		elif it.get("kind", "") in ["weapon", "offhand"]:
			if not ItemGen.meets_requirements(it, attrs):
				penalties["weapon"] = true
	defense *= 1.0 + mget(mods, "defense_pct")
	d["defense"] = defense
	d["phys_defense_mult"] = 1.0 + mget(mods, "phys_defense_pct")
	d["posture_max"] = (DB.cfgf("derived.posture.base", 20) + DB.cfgf("derived.posture.per_end", 1.0) * e["end"] + armor_posture + mget(mods, "posture_flat")) * (1.0 + mget(mods, "posture_pct"))
	d["noise"] = max(0.0, 1.0 + noise + mget(mods, "noise_pct"))
	d["detection_mult"] = max(0.1, 1.0 + mget(mods, "detection_pct") + mget(mods, "stealth_pct") * -1.0)
	d["penalties"] = penalties
	var w_pack := 0.0
	for it in inv.get("backpack", []):
		if typeof(it) == TYPE_DICTIONARY:
			w_pack += ItemGen.weight(it) * float(it.get("qty", 1))
	d["weight_equipped"] = w_equip
	d["weight_pack"] = w_pack
	var ratio: float = w_equip / max(float(d["carry"]), 1.0)
	var load := "light"
	if ratio > DB.cfgf("carry.heavy", 1.0) or w_pack > DB.cfgf("carry.backpack_limit_kg", 60):
		load = "overloaded"
	elif ratio > DB.cfgf("carry.medium", 0.7):
		load = "heavy"
	elif ratio > DB.cfgf("carry.light", 0.3):
		load = "medium"
	d["load"] = load
	d["load_ratio"] = ratio
	var sregen := 1.0 + mget(mods, "stamina_regen_pct")
	var speed := 1.0 + mget(mods, "move_speed_pct")
	match load:
		"medium":
			sregen += DB.cfgf("carry.medium_stamina_regen", -0.1)
		"heavy":
			sregen += DB.cfgf("carry.heavy_stamina_regen", -0.25)
			speed += DB.cfgf("carry.heavy_speed", -0.1)
		"overloaded":
			sregen += DB.cfgf("carry.heavy_stamina_regen", -0.25)
			speed += DB.cfgf("carry.overloaded_speed", -0.4)
	d["stamina_regen"] = (DB.cfgf("derived.stamina_regen.base", 30) + DB.cfgf("derived.stamina_regen.per_end", 0.5) * e["end"]) * max(sregen, 0.2)
	d["move_speed"] = max(speed, 0.3)
	# resistências
	var res := {}
	for t in DMG_TYPES:
		res[t] = clamp_resist(mget(mods, "res_" + t))
	d["resist"] = res
	# poderes (5.4)
	var main_item: Dictionary = eq.get("main1" if ws == 0 else "main2", {})
	var off_item: Dictionary = eq.get("off1" if ws == 0 else "off2", {})
	d["pf"] = 0.0
	d["pd"] = 0.0
	d["pm"] = 0.0
	if not main_item.is_empty():
		var dmg := ItemGen.weapon_damage(main_item, attrs, str(p.get("class_id", "")))
		var cat := ItemGen.weapon_category(main_item)
		if penalties["weapon"]:
			dmg *= 1.0 + DB.cfgf("requirements_penalty.weapon_damage", -0.4)
		if cat == "melee":
			d["pf"] = dmg
		elif cat == "bow" or cat == "crossbow":
			d["pd"] = dmg
		else:
			d["pm"] = dmg
			d["pf"] = ItemGen.weapon_damage(main_item, attrs, str(p.get("class_id", "")), true)
	else:
		d["pf"] = 8.0 + e["str"] * 0.5
	if not off_item.is_empty() and ItemGen.weapon_category(off_item) == "melee" and d["pf"] <= 0.0:
		d["pf"] = ItemGen.weapon_damage(off_item, attrs, str(p.get("class_id", "")))
	if d["pm"] <= 0.0:
		d["pm"] = 10.0 + e["int"] * 0.8
	if d["pd"] <= 0.0:
		d["pd"] = 8.0 + e["dex"] * 0.5
	if not off_item.is_empty() and off_item.get("type", "") == "grimoire":
		d["pm"] *= 1.0 + ItemGen.offhand_value(off_item, "values")
	return d
