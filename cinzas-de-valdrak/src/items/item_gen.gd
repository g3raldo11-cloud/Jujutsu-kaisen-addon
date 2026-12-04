## Gerador e utilitários de itens (seções 10, 12, 16.5). Itens são dicionários simples salvos em JSON.
## Equipamento: {uid, kind, type, slot, tier, ilvl, rarity, affixes:[[id,val]], curses, quality, upgrade,
## durability, runes, set, legendary, unique, fav, junk, dye}. Empilháveis: {kind, id, qty}.
class_name ItemGen
extends RefCounted

const ARMOR_SLOTS := ["head", "chest", "hands", "legs", "feet"]
const ACC_SLOTS := ["ring", "amulet", "cape"]


static func new_uid() -> int:
	var n := int(Game.state.get("next_uid", 1))
	Game.state["next_uid"] = n + 1
	return n


static func tier_for_ilvl(ilvl: int) -> int:
	var ranges: Array = DB.cfg("tiers.ilvl_ranges", [])
	for i in ranges.size():
		if ilvl <= int(ranges[i][1]):
			return i + 1
	return ranges.size()


static func tier_name(tier: int) -> String:
	var names: Array = DB.cfg("tiers.names", ["I", "II", "III", "IV", "V", "VI"])
	return str(names[clamp(tier, 1, names.size()) - 1])


static func ilvl_bonus(it: Dictionary) -> float:
	var tier := int(it.get("tier", 1))
	var ranges: Array = DB.cfg("tiers.ilvl_ranges", [])
	if tier < 1 or tier > ranges.size():
		return 0.0
	var lo := float(ranges[tier - 1][0])
	var hi := float(ranges[tier - 1][1])
	var t: float = clamp((float(it.get("ilvl", lo)) - lo) / max(hi - lo, 1.0), 0.0, 1.0)
	return t * DB.cfgf("tiers.top_of_tier_bonus", 0.15)


static func _base(kind: String, type_id: String, tier: int, rarity: String, ilvl: int) -> Dictionary:
	if ilvl <= 0:
		var ranges: Array = DB.cfg("tiers.ilvl_ranges", [[1, 10]])
		ilvl = int(ranges[clamp(tier, 1, ranges.size()) - 1][0])
	return {"uid": new_uid(), "kind": kind, "type": type_id, "tier": tier, "ilvl": ilvl, "rarity": rarity, "affixes": [],
		"curses": [], "quality": "normal", "upgrade": 0, "durability": DB.cfgf("durability.max", 100), "runes": [], "fav": false, "junk": false}


static func make_weapon(type_id: String, tier: int, rarity: String = "common", ilvl: int = 0, roll: bool = true) -> Dictionary:
	var it := _base("weapon", type_id, tier, rarity, ilvl)
	if roll:
		roll_affixes(it)
	return it


static func make_offhand(type_id: String, tier: int, rarity: String = "common", ilvl: int = 0, roll: bool = true) -> Dictionary:
	var it := _base("offhand", type_id, tier, rarity, ilvl)
	if roll:
		roll_affixes(it)
	return it


static func make_armor(atype: String, slot: String, tier: int, rarity: String = "common", ilvl: int = 0, roll: bool = true) -> Dictionary:
	var it := _base("armor", atype, tier, rarity, ilvl)
	it["slot"] = slot
	it["set"] = "%s_%d" % [atype, min(tier, 5)]
	if roll:
		roll_affixes(it)
	return it


static func make_accessory(acc_id: String) -> Dictionary:
	var a: Dictionary = DB.accessories.get(acc_id, {})
	var it := _base("accessory", acc_id, 1, "rare", 1)
	it["slot"] = str(a.get("slot", "ring"))
	it.erase("durability")
	return it


static func make_legendary(leg_id: String, tier: int = 0, ilvl: int = 0) -> Dictionary:
	var l: Dictionary = DB.legendaries.get(leg_id, {})
	if l.is_empty():
		return {}
	var t: int = max(tier, int(l.get("min_tier", 2)))
	var base_type: String = str(l.get("base_type", "sword"))
	var kind := "offhand" if DB.offhands.has(base_type) else "weapon"
	var it := _base(kind, base_type, t, "legendary", ilvl)
	it["legendary"] = leg_id
	for aid in l.get("affixes", []):
		it["affixes"].append([aid, affix_value(str(aid), t)])
	return it


static func make_unique(unique_id: String) -> Dictionary:
	var u: Dictionary = DB.uniques.get(unique_id, {})
	if u.is_empty():
		return {}
	if u.get("kind", "") == "tool":
		return {"uid": new_uid(), "kind": "tool", "id": unique_id, "qty": 1, "unique": unique_id}
	var base_type: String = str(u.get("base_type", "sword"))
	var kind := "offhand" if DB.offhands.has(base_type) else "weapon"
	var t := int(u.get("tier", 4))
	var it := _base(kind, base_type, t, str(u.get("rarity", "epic")), 0)
	it["unique"] = unique_id
	for af in u.get("affixes", []):
		it["affixes"].append([str(af[0]), affix_value(str(af[0]), int(af[1]))])
	return it


static func make_stack(item_id: String, qty: int = 1) -> Dictionary:
	return {"kind": DB.stack_kind(item_id), "id": item_id, "qty": qty}


# ----------------------------------------------------------------- raridade e afixos
static func roll_rarity(find: float = 0.0, night: bool = false, min_rarity: String = "", rift: bool = false) -> String:
	var order: Array = DB.cfg("rarities.order", ["common"])
	var weights := {}
	for r in order:
		var w: float = DB.cfgf("rarities.%s.chance" % r, 0.0)
		if r != "common":
			w *= 1.0 + find + (DB.cfgf("rarities.night_upgrade_bonus", 0.1) if night else 0.0)
		if r == "cursed" and rift:
			w *= DB.cfgf("rarities.cursed.rift_chance_mult", 5.0)
		weights[r] = w
	var total := 0.0
	for r in weights.keys():
		total += weights[r]
	var x := randf() * total
	var pick := "common"
	for r in order:
		x -= weights[r]
		if x <= 0.0:
			pick = r
			break
	if min_rarity != "" and rarity_rank(pick) < rarity_rank(min_rarity) and pick != "cursed":
		pick = min_rarity
	return pick


static func rarity_rank(r: String) -> int:
	return ["common", "uncommon", "rare", "epic", "legendary", "cursed"].find(r) if r != "cursed" else 3


static func rarity_up(r: String, steps: int = 1) -> String:
	var order := ["common", "uncommon", "rare", "epic", "legendary"]
	var i := order.find(r)
	if i < 0:
		return r
	return order[min(i + steps, 3)]


static func affix_value(aid: String, tier: int) -> float:
	var a: Dictionary = DB.affixes.get(aid, {})
	var vals: Array = a.get("values", [0])
	var v := float(vals[clamp(tier, 1, vals.size()) - 1])
	if tier > vals.size():
		v *= DB.cfgf("affixes.ng_plus_tier6_mult", 1.2)
	return v


static func roll_affixes(it: Dictionary) -> void:
	var rarity: String = str(it.get("rarity", "common"))
	if it.has("legendary") or it.has("unique"):
		return
	var n := int(DB.cfg("rarities.%s.affixes" % rarity, 0))
	it["affixes"] = []
	if n <= 0:
		return
	var rules: Dictionary = DB.raw.get("affixes", {}).get("rules", {})
	var tier := int(it.get("tier", 1))
	var no_attr: bool = rarity in ["common", "uncommon"] and tier <= 1
	var attr_affixes: Array = rules.get("attribute_affixes", [])
	var prefixes: Array = []
	var suffixes: Array = []
	for aid in DB.affixes.keys():
		var a: Dictionary = DB.affixes[aid]
		if no_attr and aid in attr_affixes:
			continue
		if str(a.get("kind", "")) == "prefix":
			prefixes.append(aid)
		else:
			suffixes.append(aid)
	var is_weapon: bool = it.get("kind", "") in ["weapon"]
	var chosen: Array = []
	var first_prefix: bool = randf() < float(rules.get("weapon_prefix_chance", 0.7)) if is_weapon else randf() > float(rules.get("armor_suffix_chance", 0.7))
	for i in n:
		var pool: Array
		if i == 0:
			pool = prefixes if first_prefix else suffixes
		else:
			pool = prefixes + suffixes
		pool = pool.filter(func(x): return not (x in chosen))
		if pool.is_empty():
			break
		chosen.append(pool[randi() % pool.size()])
	var mult := float(rules.get("cursed_affix_mult", 1.5)) if rarity == "cursed" else 1.0
	for aid in chosen:
		it["affixes"].append([aid, snapped(affix_value(aid, tier) * mult, 0.001)])
	if rarity == "cursed":
		var cids: Array = DB.curses.keys()
		it["curses"] = [cids[randi() % cids.size()]]


## Sorteio de equipamento (16.5): tipo 40/45/15, 70% da classe atual, raridade, iNv = nível ± 1, afixos.
static func roll_gear(ilvl: int, class_id: String, find: float = 0.0, night: bool = false, min_rarity: String = "", category: String = "", tier_override: int = 0) -> Dictionary:
	var lt: Dictionary = DB.loot_tables.get("gear_drop", {})
	ilvl = max(1, ilvl + randi_range(-int(lt.get("ilvl_spread", 1)), int(lt.get("ilvl_spread", 1))))
	var tier := tier_override if tier_override > 0 else tier_for_ilvl(ilvl)
	var rarity := roll_rarity(find, night, min_rarity)
	var own: bool = randf() < float(lt.get("own_class", 0.7))
	var cls: Dictionary = DB.classes.get(class_id, {})
	var cid: String = class_id if own else DB.classes.keys()[randi() % DB.classes.size()]
	cls = DB.classes.get(cid, cls)
	var equipment: Dictionary = cls.get("equipment", {})
	var kind := category
	if kind == "":
		var tw: Dictionary = lt.get("type_weights", {"weapon": 0.4, "armor": 0.45, "accessory": 0.15})
		var x := randf()
		kind = "weapon" if x < float(tw.get("weapon", 0.4)) else ("armor" if x < float(tw.get("weapon", 0.4)) + float(tw.get("armor", 0.45)) else "accessory")
	if kind == "bow":
		var bows: Array = ["shortbow", "longbow", "crossbow"]
		return make_weapon(bows[randi() % bows.size()], tier, rarity, ilvl)
	if rarity == "legendary":
		var legs: Array = DB.legendaries.keys().filter(func(l): return int(DB.legendaries[l].get("min_tier", 1)) <= tier)
		if legs.size() > 0:
			return make_legendary(legs[randi() % legs.size()], tier, ilvl)
		rarity = "epic"
	match kind:
		"weapon":
			var mains: Array = equipment.get("main", ["sword"])
			var offs: Array = (equipment.get("offhand", []) as Array).filter(func(o): return o != "torch")
			if offs.size() > 0 and randf() < 0.25:
				var oid: String = offs[randi() % offs.size()]
				if DB.offhands.has(oid):
					return make_offhand(oid, tier, rarity, ilvl)
				return make_weapon(oid, tier, rarity, ilvl)
			return make_weapon(mains[randi() % mains.size()], tier, rarity, ilvl)
		"armor":
			var types: Array = equipment.get("armor", ["cloth"])
			return make_armor(types[randi() % types.size()], ARMOR_SLOTS[randi() % ARMOR_SLOTS.size()], tier, rarity, ilvl)
		_:
			var accs: Array = DB.accessories.keys()
			return make_accessory(accs[randi() % accs.size()])


# ----------------------------------------------------------------- definições e valores
static func def_of(it: Dictionary) -> Dictionary:
	match str(it.get("kind", "")):
		"weapon":
			return DB.weapons.get(it.get("type", ""), {})
		"offhand":
			return DB.offhands.get(it.get("type", ""), DB.weapons.get(it.get("type", ""), {}))
		"armor":
			return DB.armor_types.get(it.get("type", ""), {})
		"accessory":
			return DB.accessories.get(it.get("type", ""), {})
	if it.has("id"):
		return DB.find_any_item(str(it["id"]))
	return {}


static func weapon_category(it: Dictionary) -> String:
	var d := def_of(it)
	if it.get("kind", "") == "offhand" and not DB.weapons.has(it.get("type", "")):
		return "offhand"
	return str(d.get("category", "melee"))


static func is_two_handed(it: Dictionary) -> bool:
	return int(def_of(it).get("hands", 1)) >= 2


static func _quality_mult(it: Dictionary) -> float:
	return 1.0 + DB.cfgf("crafting.quality.mult.%s" % str(it.get("quality", "normal")), 0.0)


static func _broken_mult(it: Dictionary) -> float:
	if it.has("durability") and float(it["durability"]) <= 0.0:
		return DB.cfgf("durability.broken_stat_mult", 0.5)
	return 1.0


static func weapon_base_damage(it: Dictionary, physical: bool = false) -> float:
	var d := def_of(it)
	var tiers: Array = d.get("tiers", [])
	if tiers.is_empty():
		return 0.0
	var tier := int(it.get("tier", 1))
	var row: Dictionary = tiers[clamp(tier, 1, tiers.size()) - 1]
	var dmg := float(row.get("phys_damage" if physical and row.has("phys_damage") else "damage", 0))
	if tier > tiers.size():
		dmg *= 1.25
	dmg *= 1.0 + ilvl_bonus(it)
	dmg *= 1.0 + DB.cfgf("crafting.upgrade.weapon_per_level", 0.08) * int(it.get("upgrade", 0))
	return dmg * _quality_mult(it) * _broken_mult(it)


static func weapon_scaling(it: Dictionary, class_id: String) -> Dictionary:
	var d := def_of(it)
	var sc: Dictionary = d.get("scaling", {})
	var cls: Dictionary = DB.classes.get(class_id, {})
	var ov: Dictionary = cls.get("equipment", {}).get("scaling_override", {})
	if ov.has(it.get("type", "")):
		sc = ov[it["type"]]
	return sc


static func weapon_damage(it: Dictionary, attrs: Dictionary, class_id: String, physical: bool = false) -> float:
	var base := weapon_base_damage(it, physical)
	return base * (1.0 + Stats.weapon_scaling_bonus(weapon_scaling(it, class_id), attrs))


static func armor_defense(it: Dictionary) -> float:
	var info: Dictionary = DB.armor_types.get(it.get("type", ""), {})
	var sd: Array = info.get("set_defense", [0])
	var tier := int(it.get("tier", 1))
	var share: float = float(DB.raw.get("armors", {}).get("piece_share", {}).get(it.get("slot", "chest"), 0.2))
	var v := float(sd[clamp(tier, 1, sd.size()) - 1]) * share
	if tier > sd.size():
		v *= 1.25
	v *= 1.0 + ilvl_bonus(it)
	v *= 1.0 + DB.cfgf("crafting.upgrade.armor_per_level", 0.07) * int(it.get("upgrade", 0))
	return v * _quality_mult(it) * _broken_mult(it)


static func offhand_value(it: Dictionary, key: String) -> float:
	var d := def_of(it)
	var tiers: Array = d.get("tiers", [])
	var tier := int(it.get("tier", 1))
	if not tiers.is_empty():
		var row: Dictionary = tiers[clamp(tier, 1, tiers.size()) - 1]
		if row.has(key):
			var v := float(row[key])
			if key == "defense":
				v *= 1.0 + DB.cfgf("crafting.upgrade.armor_per_level", 0.07) * int(it.get("upgrade", 0))
				v *= _quality_mult(it) * _broken_mult(it)
			return v
	if d.has(key):
		var dv = d[key]
		if typeof(dv) == TYPE_ARRAY:
			return float(dv[clamp(tier, 1, dv.size()) - 1])
		return float(dv)
	return 0.0


static func weight(it: Dictionary) -> float:
	match str(it.get("kind", "")):
		"weapon", "offhand":
			return float(def_of(it).get("weight", 2.0))
		"armor":
			var info: Dictionary = DB.armor_types.get(it.get("type", ""), {})
			var share: float = float(DB.raw.get("armors", {}).get("piece_share", {}).get(it.get("slot", "chest"), 0.2))
			return float(info.get("set_weight", 5.0)) * share
		"accessory":
			return float(def_of(it).get("weight", 0.2))
		"consumable":
			var c := DB.find_any_item(str(it.get("id", "")))
			return float(c.get("weight", 0.1 if c.get("category", "") == "ammo" else 0.3)) * (0.05 if c.get("category", "") == "ammo" else 1.0)
		"tool":
			return 1.0
	return 0.0


static func value(it: Dictionary) -> int:
	if it.has("id") and not it.has("tier"):
		var d := DB.find_any_item(str(it["id"]))
		if str(it["id"]).begins_with("scroll_"):
			return 150
		if str(it["id"]).begins_with("rune_"):
			var ri := rune_info(str(it["id"]))
			return [80, 300, 900][clamp(int(ri.get("grade", 1)), 1, 3) - 1]
		return int(d.get("value", d.get("price", 5)))
	if it.get("kind", "") == "accessory":
		return int(def_of(it).get("value", 100))
	var tv: Array = DB.cfg("economy.tier_base_value", [40])
	var base := float(tv[clamp(int(it.get("tier", 1)), 1, tv.size()) - 1])
	var mult := float(DB.cfg("rarities.%s.value_mult" % str(it.get("rarity", "common")), 1))
	return int(base * mult * (1.0 + 0.1 * int(it.get("upgrade", 0))))


static func sell_price(it: Dictionary) -> int:
	return max(1, int(value(it) * DB.cfgf("economy.sell_pct", 0.25)))


# ----------------------------------------------------------------- requisitos
static func requirements(it: Dictionary) -> Dictionary:
	var req := {}
	var tier: int = clamp(int(it.get("tier", 1)), 1, 5)
	var wreq: Dictionary = DB.raw.get("weapons", {}).get("requirements", {})
	match str(it.get("kind", "")):
		"weapon":
			var d := def_of(it)
			var prim: Array = wreq.get("primary_by_tier", [10, 16, 22, 28, 34])
			req[str(d.get("primary_attr", "str"))] = int(prim[tier - 1])
			if it.get("type", "") in wreq.get("secondary_applies_to", []):
				var sec: Array = wreq.get("secondary_two_handed_by_tier", [8, 12, 16, 20, 24])
				var sattr: String = str(d.get("secondary_attr", "str" if str(d.get("primary_attr", "")) == "dex" else "dex"))
				if sattr != str(d.get("primary_attr", "")) and sattr != "":
					req[sattr] = int(sec[tier - 1])
		"armor":
			var info: Dictionary = DB.armor_types.get(it.get("type", ""), {})
			if info.has("str_req"):
				req["str"] = int(info["str_req"][tier - 1])
	return req


static func meets_requirements(it: Dictionary, attrs: Dictionary) -> bool:
	var req := requirements(it)
	for a in req.keys():
		if float(attrs.get(a, 0)) < float(req[a]):
			return false
	return true


static func class_can_use(it: Dictionary, class_id: String) -> bool:
	var eq: Dictionary = DB.classes.get(class_id, {}).get("equipment", {})
	match str(it.get("kind", "")):
		"weapon":
			return it.get("type", "") in eq.get("main", []) or it.get("type", "") in eq.get("offhand", [])
		"offhand":
			return it.get("type", "") in eq.get("offhand", [])
		"armor":
			return it.get("type", "") in eq.get("armor", [])
	return true


# ----------------------------------------------------------------- nomes e textos
static func base_name(it: Dictionary) -> String:
	if it.has("legendary"):
		return T.field("legendary", DB.legendaries.get(it["legendary"], {}), "name")
	if it.has("unique"):
		return T.field("unique", DB.uniques.get(it["unique"], {}), "name")
	match str(it.get("kind", "")):
		"weapon", "offhand":
			var d := def_of(it)
			var tiers: Array = d.get("tiers", [])
			if tiers.is_empty():
				return T.field("weapon", d, "name")
			return str(tiers[clamp(int(it.get("tier", 1)), 1, tiers.size()) - 1].get("name", d.get("name", "?")))
		"armor":
			var info: Dictionary = DB.armor_types.get(it.get("type", ""), {})
			var piece: String = str(info.get("pieces", {}).get(it.get("slot", "chest"), T.t("item.piece")))
			var s: Dictionary = DB.armors.get(it.get("set", ""), {})
			return "%s %s" % [piece, _de(str(s.get("name", "")))] if s.has("name") else piece
		"accessory":
			return T.field("accessory", def_of(it), "name")
	if it.has("id"):
		return DB.item_name(str(it["id"]))
	return "?"


static func _de(set_name: String) -> String:
	# "Malha do Cavaleiro Oco" -> "da Malha do Cavaleiro Oco"
	var first := set_name.split(" ")[0]
	var fem := first.ends_with("a") or first.ends_with("as") or first.ends_with("ão")
	var plural := first.ends_with("s")
	if plural:
		return ("das " if fem else "dos ") + set_name
	return ("da " if fem else "do ") + set_name


static func _agree(noun: String, adj: String) -> String:
	var first := noun.split(" ")[0]
	if first.ends_with("a") and adj.ends_with("o"):
		return adj.substr(0, adj.length() - 1) + "a"
	return adj


static func display_name(it: Dictionary) -> String:
	if it.is_empty():
		return ""
	if it.has("id") and not it.has("tier"):
		var n := DB.item_name(str(it["id"]))
		return n
	var base := base_name(it)
	var name := base
	if not it.has("legendary") and not it.has("unique"):
		var prefix := ""
		var suffix := ""
		for af in it.get("affixes", []):
			var a: Dictionary = DB.affixes.get(af[0], {})
			if a.get("kind", "") == "prefix" and prefix == "":
				prefix = T.field("affix", a, "name")
			elif a.get("kind", "") == "suffix" and suffix == "":
				suffix = T.field("affix", a, "name")
		if prefix != "":
			name += " " + _agree(base, prefix)
		if suffix != "":
			name += " " + suffix
	if int(it.get("upgrade", 0)) > 0:
		name += " +%d" % int(it["upgrade"])
	return name


static func rarity_color(r: String) -> Color:
	return Color(str(DB.cfg("rarities.%s.color" % r, "#9A9A9A")))


static func rarity_name(r: String) -> String:
	return str(DB.cfg("rarities.%s.name" % r, r))


static func affix_text(aid: String, v: float) -> String:
	var a: Dictionary = DB.affixes.get(aid, {})
	var txt := T.field("affix", a, "text")
	var shown := v * 100.0 if a.get("pct", false) else v
	return txt.replace("{v}", T.num(shown, 0 if abs(shown - round(shown)) < 0.05 else 1))


## Linhas do tooltip: [[texto, Color], ...]. compare: item equipado no mesmo slot (ou {}).
static func tooltip(it: Dictionary, compare: Dictionary = {}) -> Array:
	var lines: Array = []
	var dim := Color("#A89F92")
	var good := Color("#7CC06A")
	var bad := Color("#D05040")
	var gold := Color("#D4A23A")
	if it.is_empty():
		return lines
	if it.has("id") and not it.has("tier"):
		var d := DB.find_any_item(str(it["id"]))
		lines.append([display_name(it), Color("#E8DFCF")])
		var cat := str(d.get("category", it.get("kind", "")))
		if cat != "":
			lines.append([T.t("item.cat." + cat), dim])
		if it.get("id", "").begins_with("rune_"):
			var ri := rune_info(str(it["id"]))
			lines.append([T.t("item.rune_effect", [T.t("stat." + str(ri.get("stat", ""))), T.num(float(ri.get("value", 0)) * (100.0 if float(ri.get("value", 0)) < 1.0 else 1.0), 0)]), good])
		if d.has("effect_text"):
			lines.append([str(d["effect_text"]), good])
		if d.has("desc"):
			lines.append([T.field("item", d, "desc"), dim])
		if d.has("tiers") and typeof(d["tiers"]) == TYPE_ARRAY and d.has("where"):
			lines.append([T.t("item.where", [str(d.get("where", ""))]), dim])
		lines.append([T.t("item.value", [str(value(it))]), gold])
		return lines
	var r: String = str(it.get("rarity", "common"))
	lines.append([display_name(it), rarity_color(r)])
	var sub := "%s · %s %s · %s" % [rarity_name(r), T.t("item.tier"), tier_name(int(it.get("tier", 1))), T.t("item.ilvl", [int(it.get("ilvl", 1))])]
	if it.get("kind", "") == "accessory":
		sub = rarity_name(r)
	lines.append([sub, dim])
	var q := str(it.get("quality", "normal"))
	if q != "normal":
		lines.append([str(DB.cfg("crafting.quality.names." + q, q)), dim])
	var cls := str(Game.state.get("player", {}).get("class_id", ""))
	var attrs: Dictionary = Game.stats.get("attrs", {})
	match str(it.get("kind", "")):
		"weapon":
			var d := def_of(it)
			var dmg := weapon_damage(it, attrs, cls)
			var line := T.t("item.damage", [T.num(dmg, 0), T.t("dmg." + str(d.get("damage_type", "slash")))])
			var col := Color("#E8DFCF")
			if not compare.is_empty() and compare.get("kind", "") == "weapon":
				var other := weapon_damage(compare, attrs, cls)
				col = good if dmg > other + 0.5 else (bad if dmg < other - 0.5 else col)
			lines.append([line, col])
			if d.has("tiers") and d["tiers"].size() > 0 and d["tiers"][0].has("phys_damage"):
				lines.append([T.t("item.phys_damage", [T.num(weapon_base_damage(it, true), 0)]), dim])
			var sc := weapon_scaling(it, cls)
			var sct := []
			for a in sc.keys():
				sct.append("%s %s" % [T.t("attr." + a), sc[a]])
			if sct.size() > 0:
				lines.append([T.t("item.scaling", [", ".join(sct)]), dim])
			lines.append([T.t("item.speed." + str(d.get("speed", "medium"))) + (" · " + T.t("item.two_handed") if int(d.get("hands", 1)) >= 2 else ""), dim])
		"offhand":
			var dv := offhand_value(it, "defense")
			if dv > 0.0:
				lines.append([T.t("item.block", [T.num(dv, 0), T.num(offhand_value(it, "stability"), 0)]), Color("#E8DFCF")])
			for key in ["magic_damage", "shock_chance"]:
				var v := offhand_value(it, key)
				if v > 0.0:
					lines.append([T.t("item.offhand." + key, [T.pct(v)]), good])
		"armor":
			var dv := armor_defense(it)
			var col := Color("#E8DFCF")
			if not compare.is_empty():
				var o := armor_defense(compare)
				col = good if dv > o + 0.5 else (bad if dv < o - 0.5 else col)
			lines.append([T.t("item.defense", [T.num(dv, 0)]), col])
			var s: Dictionary = DB.armors.get(it.get("set", ""), {})
			if s.has("bonus2_text"):
				lines.append([T.t("item.set2", [str(s["bonus2_text"])]), dim])
			if s.has("bonus4_text"):
				lines.append([T.t("item.set4", [str(s["bonus4_text"])]), dim])
		"accessory":
			lines.append([str(def_of(it).get("text", "")), good])
	for af in it.get("affixes", []):
		lines.append([affix_text(str(af[0]), float(af[1])), good])
	for rid in it.get("runes", []):
		var ri := rune_info(str(rid))
		lines.append([str(ri.get("name", rid)), Color("#6FA8C9")])
	for cid in it.get("curses", []):
		lines.append([T.t("item.curse", [str(DB.curses.get(cid, {}).get("name", cid)), str(DB.curses.get(cid, {}).get("text", ""))]), bad])
	if it.has("legendary"):
		lines.append([T.field("legendary", DB.legendaries[it["legendary"]], "unique_text"), gold])
	var req := requirements(it)
	for a in req.keys():
		var ok := float(attrs.get(a, 0)) >= float(req[a])
		lines.append([T.t("item.requires", [T.t("attr." + a), str(req[a])]), dim if ok else bad])
	if it.has("durability"):
		var du := float(it["durability"])
		lines.append([T.t("item.durability", [T.num(du, 0)]), bad if du <= DB.cfgf("durability.low", 25) else dim])
	lines.append([T.t("item.weight_value", [T.num(weight(it), 1), str(value(it))]), dim])
	if not class_can_use(it, cls):
		lines.append([T.t("item.other_class"), bad])
	var desc := ""
	if it.has("legendary"):
		desc = T.field("legendary", DB.legendaries[it["legendary"]], "desc")
	elif it.has("unique"):
		desc = T.field("unique", DB.uniques[it["unique"]], "desc")
	elif it.get("kind", "") in ["weapon", "offhand"]:
		var tiers: Array = def_of(it).get("tiers", [])
		if tiers.size() > 0:
			desc = str(tiers[clamp(int(it.get("tier", 1)), 1, tiers.size()) - 1].get("desc", ""))
	elif it.get("kind", "") == "armor":
		desc = str(DB.armors.get(it.get("set", ""), {}).get("desc", ""))
	else:
		desc = str(def_of(it).get("desc", ""))
	if desc != "":
		lines.append([desc, Color("#8A8276")])
	return lines


# ----------------------------------------------------------------- runas
static func rune_info(rune_item: String) -> Dictionary:
	var parts := rune_item.rsplit("_", true, 1)
	if parts.size() < 2 or not parts[1].is_valid_int():
		return {}
	var rid := parts[0]
	var grade := int(parts[1])
	for r in DB.cfg("crafting.runes.list", []):
		if r["id"] == rid:
			var vals: Array = r["values"]
			return {"id": rid, "grade": grade, "stat": r["stat"], "target": r["target"], "value": float(vals[clamp(grade, 1, 3) - 1]),
				"name": "%s %s" % [r["name"], tier_name(grade)]}
	return {}


static func rune_name(rune_item: String) -> String:
	var ri := rune_info(rune_item)
	return str(ri.get("name", "Runa"))


static func random_rune(level: int) -> String:
	var list: Array = DB.cfg("crafting.runes.list", [])
	if list.is_empty():
		return ""
	var grade := 1 if level < 20 else (2 if level < 38 else 3)
	if randf() < 0.3:
		grade = max(1, grade - 1)
	return "%s_%d" % [list[randi() % list.size()]["id"], grade]
