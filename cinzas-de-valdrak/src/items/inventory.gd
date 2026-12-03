## Inventário (10.1, 10.17, 10.18, 12.1): mochila 8×8, bolsa de materiais sem peso, itens de missão,
## 13 slots de equipamento, cinto de 4 espaços, aljava e baú pessoal. Opera sobre Game.state["inventory"].
class_name Inventory
extends RefCounted

const EQUIP_SLOTS := ["head", "chest", "hands", "legs", "feet", "cape", "main1", "off1", "main2", "off2", "ring1", "ring2", "amulet"]

var s: Dictionary


func _init(state_inventory: Dictionary) -> void:
	s = state_inventory
	for k in ["backpack", "stash"]:
		if not s.has(k):
			s[k] = []
	for k in ["materials", "quest", "equipment", "buyback_dummy"]:
		if not s.has(k):
			s[k] = {}
	if not s.has("belt"):
		s["belt"] = ["", "", "", ""]
	if not s.has("belt_sel"):
		s["belt_sel"] = 0
	if not s.has("weapon_set"):
		s["weapon_set"] = 0
	if not s.has("quiver"):
		s["quiver"] = "arrow_common"
	if not s.has("gold"):
		s["gold"] = 0


func slots_max() -> int:
	return int(DB.cfg("carry.backpack_slots", 64))


func gold() -> int:
	return int(s.get("gold", 0))


func add_gold(n: int) -> void:
	s["gold"] = max(0, gold() + n)
	Events.gold_changed.emit(gold())


func stack_limit(item_id: String) -> int:
	var d := DB.find_any_item(item_id)
	if d.get("category", "") == "ammo":
		return int(DB.cfg("carry.stack_arrows", 60))
	return int(d.get("stack", DB.cfg("carry.stack_consumable", 20)))


## Adiciona um item (dicionário) ou um id empilhável. Devolve a quantidade que NÃO coube.
func add(item: Variant, qty: int = 1, notify: bool = true) -> int:
	if typeof(item) == TYPE_STRING:
		var id: String = item
		if id.begins_with("unique_"):
			var u := ItemGen.make_unique(id)
			return add(u, 1, notify) if not u.is_empty() else qty
		if id.begins_with("leg_"):
			var l := ItemGen.make_legendary(id)
			return add(l, 1, notify) if not l.is_empty() else qty
		if DB.accessories.has(id):
			return add(ItemGen.make_accessory(id), 1, notify)
		if id.begins_with("cape_") or id.begins_with("ring_") or id.begins_with("amulet_"):
			return add(ItemGen.make_accessory(id), 1, notify)
		if id == "recipe_scroll":
			id = _random_unknown_scroll()
			if id == "":
				return 0
		if id == "rune_random":
			id = ItemGen.random_rune(int(Game.state.get("player", {}).get("level", 1)))
		if id == "dye_random":
			id = "dye_%02d" % randi_range(1, 12)
		var kind := DB.stack_kind(id)
		if DB.artifacts.has(id):
			Game.give_artifact(id)
			return 0
		if kind == "material":
			s["materials"][id] = int(s["materials"].get(id, 0)) + qty
			_notify_stack(id, qty, notify)
			Events.inventory_changed.emit()
			return 0
		if kind == "quest":
			s["quest"][id] = int(s["quest"].get(id, 0)) + qty
			_notify_stack(id, qty, notify)
			Events.inventory_changed.emit()
			return 0
		if kind == "scroll" or kind == "rune" or kind == "consumable":
			var left := _add_stack(id, qty, kind)
			if left < qty:
				_notify_stack(id, qty - left, notify)
			Events.inventory_changed.emit()
			return left
		push_warning("Item desconhecido: " + id)
		return qty
	var it: Dictionary = item
	if it.has("id") and not it.has("tier") and it.get("kind", "") != "tool":
		return add(str(it["id"]), int(it.get("qty", qty)), notify)
	if s["backpack"].size() >= slots_max():
		if notify:
			Events.notify.emit(T.t("inv.full"), "bad")
		return 1
	s["backpack"].append(it)
	if notify:
		Events.notify.emit(T.t("inv.got", [ItemGen.display_name(it)]), "loot")
		if it.get("rarity", "") == "legendary":
			Audio.ui("ui_legendary")
	Events.item_picked.emit(it)
	Events.inventory_changed.emit()
	return 0


func _notify_stack(id: String, qty: int, notify: bool) -> void:
	if notify and qty > 0:
		Events.notify.emit(T.t("inv.got_qty", [DB.item_name(id), str(qty)]), "loot")
	Events.item_picked.emit({"id": id, "qty": qty})


func _add_stack(id: String, qty: int, kind: String) -> int:
	var limit := stack_limit(id)
	for it in s["backpack"]:
		if it.get("id", "") == id and int(it.get("qty", 0)) < limit:
			var can: int = min(limit - int(it["qty"]), qty)
			it["qty"] = int(it["qty"]) + can
			qty -= can
			if qty <= 0:
				return 0
	while qty > 0 and s["backpack"].size() < slots_max():
		var n: int = min(qty, limit)
		s["backpack"].append({"kind": kind, "id": id, "qty": n})
		qty -= n
	return qty


func _random_unknown_scroll() -> String:
	var known: Dictionary = Game.state.get("known_recipes", {})
	var pool: Array = []
	for rid in DB.recipes.keys():
		var r: Dictionary = DB.recipes[rid]
		if known.has(rid):
			continue
		if r.get("learn", {}).get("type", "") in ["scroll", "level"] and r.get("category", "") != "legendary":
			pool.append(rid)
	if pool.is_empty():
		return ""
	return "scroll_" + str(pool[randi() % pool.size()])


func count(id: String) -> int:
	if s["materials"].has(id):
		return int(s["materials"][id])
	if s["quest"].has(id):
		return int(s["quest"][id])
	var n := 0
	for it in s["backpack"]:
		if it.get("id", "") == id:
			n += int(it.get("qty", 1))
	return n


func count_prefix(prefix: String) -> int:
	var n := 0
	for k in s["quest"].keys():
		if str(k).begins_with(prefix):
			n += int(s["quest"][k])
	return n


func has(id: String, qty: int = 1) -> bool:
	return count(id) >= qty


func remove(id: String, qty: int = 1) -> bool:
	if count(id) < qty:
		return false
	if s["materials"].has(id):
		s["materials"][id] = int(s["materials"][id]) - qty
		if int(s["materials"][id]) <= 0:
			s["materials"].erase(id)
	elif s["quest"].has(id):
		s["quest"][id] = int(s["quest"][id]) - qty
		if int(s["quest"][id]) <= 0:
			s["quest"].erase(id)
	else:
		for i in range(s["backpack"].size() - 1, -1, -1):
			var it: Dictionary = s["backpack"][i]
			if it.get("id", "") == id:
				var take: int = min(int(it.get("qty", 1)), qty)
				it["qty"] = int(it.get("qty", 1)) - take
				qty -= take
				if int(it["qty"]) <= 0:
					s["backpack"].remove_at(i)
				if qty <= 0:
					break
	Events.inventory_changed.emit()
	return true


func remove_item(it: Dictionary) -> void:
	var i: int = s["backpack"].find(it)
	if i >= 0:
		s["backpack"].remove_at(i)
	else:
		for k in s["equipment"].keys():
			if s["equipment"][k] == it:
				s["equipment"].erase(k)
	Events.inventory_changed.emit()


func find_uid(uid: int) -> Dictionary:
	for it in s["backpack"]:
		if int(it.get("uid", -1)) == uid:
			return it
	for k in s["equipment"].keys():
		var it = s["equipment"][k]
		if typeof(it) == TYPE_DICTIONARY and int(it.get("uid", -1)) == uid:
			return it
	return {}


func equipped(slot: String) -> Dictionary:
	var it = s["equipment"].get(slot, {})
	return it if typeof(it) == TYPE_DICTIONARY else {}


func active_main() -> Dictionary:
	return equipped("main1" if int(s["weapon_set"]) == 0 else "main2")


func active_off() -> Dictionary:
	return equipped("off1" if int(s["weapon_set"]) == 0 else "off2")


## Slot onde o item seria equipado.
func slot_for(it: Dictionary, prefer_second: bool = false) -> String:
	var ws := int(s["weapon_set"])
	match str(it.get("kind", "")):
		"armor":
			return str(it.get("slot", "chest"))
		"accessory":
			var sl: String = str(it.get("slot", "ring"))
			if sl == "ring":
				if equipped("ring1").is_empty() or (not equipped("ring2").is_empty() and not prefer_second):
					return "ring1" if equipped("ring1").is_empty() or not prefer_second else "ring2"
				return "ring2"
			return sl
		"weapon":
			var cls: Dictionary = DB.classes.get(Game.state["player"]["class_id"], {})
			var dual: bool = bool(cls.get("equipment", {}).get("dual_wield", false))
			if (prefer_second or (dual and not active_main().is_empty() and active_off().is_empty())) and not ItemGen.is_two_handed(it) and it.get("type", "") in cls.get("equipment", {}).get("offhand", []) + (cls.get("equipment", {}).get("main", []) if dual else []):
				return "off1" if ws == 0 else "off2"
			return "main1" if ws == 0 else "main2"
		"offhand":
			return "off1" if ws == 0 else "off2"
	return ""


func can_equip(it: Dictionary) -> String:
	var cls_id: String = str(Game.state["player"]["class_id"])
	if not ItemGen.class_can_use(it, cls_id):
		return T.t("inv.cant_class")
	if it.get("curses", []).size() > 0 and it.get("_locked", false):
		return T.t("inv.cursed_locked")
	return ""


func equip(it: Dictionary, slot: String = "") -> bool:
	var why := can_equip(it)
	if why != "":
		Events.notify.emit(why, "bad")
		Audio.ui("ui_error")
		return false
	if slot == "":
		slot = slot_for(it)
	if slot == "":
		return false
	var prev := equipped(slot)
	if not prev.is_empty() and prev.get("_locked", false):
		Events.notify.emit(T.t("inv.cursed_locked"), "bad")
		return false
	var idx: int = s["backpack"].find(it)
	if idx >= 0:
		s["backpack"].remove_at(idx)
	if not prev.is_empty():
		s["backpack"].append(prev)
	s["equipment"][slot] = it
	# arma de duas mãos libera a mão secundária
	if slot.begins_with("main") and ItemGen.is_two_handed(it):
		var off := "off" + slot.substr(4)
		var o := equipped(off)
		if not o.is_empty():
			s["equipment"].erase(off)
			s["backpack"].append(o)
	if slot.begins_with("off"):
		var main := equipped("main" + slot.substr(3))
		if not main.is_empty() and ItemGen.is_two_handed(main):
			s["equipment"].erase("main" + slot.substr(3))
			s["backpack"].append(main)
	if it.get("curses", []).size() > 0:
		it["_locked"] = true
	Audio.play("unsheath" if it.get("kind", "") == "weapon" else "pickup")
	Events.equipment_changed.emit()
	Events.inventory_changed.emit()
	return true


func unequip(slot: String) -> bool:
	var it := equipped(slot)
	if it.is_empty():
		return false
	if it.get("_locked", false):
		Events.notify.emit(T.t("inv.cursed_locked"), "bad")
		return false
	if s["backpack"].size() >= slots_max():
		Events.notify.emit(T.t("inv.full"), "bad")
		return false
	s["equipment"].erase(slot)
	s["backpack"].append(it)
	Events.equipment_changed.emit()
	Events.inventory_changed.emit()
	return true


func unlock_curses() -> void:
	for k in s["equipment"].keys():
		var it = s["equipment"][k]
		if typeof(it) == TYPE_DICTIONARY:
			it.erase("_locked")


func swap_sets() -> void:
	s["weapon_set"] = 1 - int(s["weapon_set"])
	Events.equipment_changed.emit()


func belt() -> Array:
	return s["belt"]


func set_belt(i: int, id: String) -> void:
	for j in 4:
		if s["belt"][j] == id:
			s["belt"][j] = ""
	s["belt"][i] = id
	Events.inventory_changed.emit()


func all_gear() -> Array:
	return s["backpack"].filter(func(it): return it.has("tier") or it.get("kind", "") == "accessory")


func sort_backpack(mode: String = "type") -> void:
	var order := {"weapon": 0, "offhand": 1, "armor": 2, "accessory": 3, "consumable": 4, "scroll": 5, "rune": 6, "tool": 7}
	var arr: Array = s["backpack"]
	arr.sort_custom(func(a, b):
		match mode:
			"rarity":
				return ItemGen.rarity_rank(str(a.get("rarity", "common"))) > ItemGen.rarity_rank(str(b.get("rarity", "common")))
			"level":
				return int(a.get("ilvl", 0)) > int(b.get("ilvl", 0))
			"weight":
				return ItemGen.weight(a) > ItemGen.weight(b)
		var oa: int = order.get(str(a.get("kind", "")), 9)
		var ob: int = order.get(str(b.get("kind", "")), 9)
		if oa != ob:
			return oa < ob
		return ItemGen.display_name(a) < ItemGen.display_name(b))
	Events.inventory_changed.emit()


func damage_durability(slot_group: String, amount: float) -> void:
	var slots: Array = []
	match slot_group:
		"weapon":
			slots = ["main1" if int(s["weapon_set"]) == 0 else "main2"]
		"shield":
			slots = ["off1" if int(s["weapon_set"]) == 0 else "off2"]
		"armor":
			slots = ["head", "chest", "hands", "legs", "feet"]
			slots = [slots[randi() % slots.size()]]
		"all":
			slots = EQUIP_SLOTS
	for sl in slots:
		var it := equipped(sl)
		if it.is_empty() or not it.has("durability"):
			continue
		var before := float(it["durability"])
		it["durability"] = max(0.0, before - amount)
		if before > 0.0 and float(it["durability"]) <= 0.0:
			Events.notify.emit(T.t("inv.broken", [ItemGen.display_name(it)]), "bad")
			Events.equipment_changed.emit()
		elif before > DB.cfgf("durability.low", 25) and float(it["durability"]) <= DB.cfgf("durability.low", 25):
			Events.notify.emit(T.t("inv.low_durability", [ItemGen.display_name(it)]), "bad")


func repair_cost(it: Dictionary) -> int:
	if not it.has("durability"):
		return 0
	var missing := DB.cfgf("durability.max", 100) - float(it["durability"])
	return int(ceil(missing * DB.cfgf("durability.repair_cost_pct_per_point", 0.02) * ItemGen.value(it)))


func repair_all_cost() -> int:
	var c := 0
	for sl in EQUIP_SLOTS:
		c += repair_cost(equipped(sl))
	return c


func repair_all() -> bool:
	var c := repair_all_cost()
	if c <= 0:
		return true
	if gold() < c:
		Events.notify.emit(T.t("shop.no_gold"), "bad")
		return false
	add_gold(-c)
	for sl in EQUIP_SLOTS:
		var it := equipped(sl)
		if it.has("durability"):
			it["durability"] = DB.cfgf("durability.max", 100)
	Events.equipment_changed.emit()
	Audio.play("craft_hammer")
	return true


func ammo_types(category: String) -> Array:
	var out: Array = []
	for it in s["backpack"]:
		var id: String = str(it.get("id", ""))
		var d := DB.find_any_item(id)
		if d.get("category", "") == "ammo" and not (id in out):
			var is_bolt := id.begins_with("bolt")
			if (category == "crossbow") == is_bolt:
				out.append(id)
	return out
