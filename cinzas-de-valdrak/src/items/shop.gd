## Comerciantes (16.4): estoque fixo por ato, equipamentos da faixa atual, receitas à venda, itens
## aleatórios do Corvo, item diário do Mestre Hal, compra (valor × 1,0), venda (25%), recompra dos
## últimos 10 itens vendidos e reposição a cada descanso numa Lanterna. Estado em Game.state["merchants"].
class_name Shop
extends RefCounted


static func def(mid: String) -> Dictionary:
	return DB.merchants.get(mid, {})


static func rules() -> Dictionary:
	return DB.raw.get("merchants", {}).get("rules", {})


static func act() -> int:
	for a in [4, 3, 2]:
		if Game.flag("act%d" % a):
			return a
	return 1


static func st(mid: String) -> Dictionary:
	var all: Dictionary = Game.state.get("merchants", {})
	if not all.has(mid):
		all[mid] = {"stock": [], "buyback": [], "stamp": -1, "daily_day": -1}
	var s: Dictionary = all[mid]
	if int(s.get("stamp", -1)) < 0 or s.get("stock", []).is_empty():
		restock(mid)
	return s


## Marca todos os estoques para reposição (chamado ao descansar).
static func restock_all() -> void:
	var all: Dictionary = Game.state.get("merchants", {})
	for mid in all.keys():
		all[mid]["stamp"] = -1
		all[mid]["buyback"] = []


static func price_of(mid: String, it: Dictionary) -> int:
	var d := def(mid)
	var pr: Dictionary = d.get("prices", {})
	var id := str(it.get("id", ""))
	if id != "" and pr.has(id):
		return int(pr[id])
	if it.has("price"):
		return int(it["price"])
	return maxi(1, int(round(ItemGen.value(it) * float(rules().get("buy_mult", 1.0)))))


static func restock(mid: String) -> void:
	var d := def(mid)
	var all: Dictionary = Game.state["merchants"]
	if not all.has(mid):
		all[mid] = {"stock": [], "buyback": [], "stamp": -1, "daily_day": -1}
	var s: Dictionary = all[mid]
	var stock: Array = []
	for pr in d.get("stock", []):
		stock.append({"kind": DB.stack_kind(str(pr[0])), "id": str(pr[0]), "qty": int(pr[1])})
	var a := act()
	var acts: Dictionary = d.get("act_stock", {})
	for k in acts.keys():
		if int(k) <= a:
			for pr in acts[k]:
				stock.append({"kind": DB.stack_kind(str(pr[0])), "id": str(pr[0]), "qty": int(pr[1])})
	# receitas à venda (só as que o jogador ainda não conhece)
	for rid in d.get("recipes", []):
		if DB.recipes.has(rid) and not Crafting.known(str(rid)):
			stock.append({"kind": "scroll", "id": "scroll_" + str(rid), "qty": 1})
	# runas de Grau I (Irmão Osvin)
	if d.has("runes_grade"):
		var list: Array = DB.cfg("crafting.runes.list", []).duplicate()
		list.shuffle()
		for i in range(mini(4, list.size())):
			stock.append({"kind": "rune", "id": "%s_%d" % [list[i]["id"], int(d["runes_grade"])], "qty": 1})
	# equipamentos da faixa atual
	var gear: Dictionary = d.get("gear", {})
	if not gear.is_empty():
		var cats: Array = gear.get("categories", ["weapon_metal"])
		var rar: Array = gear.get("rarities", ["common", "uncommon"])
		for i in range(int(gear.get("count", 6))):
			var it := _make_gear(str(cats[i % cats.size()]), str(rar[randi() % rar.size()]))
			if not it.is_empty():
				stock.append(it)
	# itens aleatórios (Corvo): sempre 1 Raro ou melhor, 1 receita rara, 1 tintura
	var rnd: Dictionary = d.get("random", {})
	if not rnd.is_empty():
		var lv := Game.level()
		for i in range(int(rnd.get("count", 6))):
			var min_r := "rare" if i < int(rnd.get("min_rare", 1)) else ""
			var g := ItemGen.roll_gear(lv, str(Game.state["player"]["class_id"]), 0.0, false, min_r)
			if not g.is_empty() and str(g.get("rarity", "")) != "cursed":
				stock.append(g)
		for i in range(int(rnd.get("recipe", 1))):
			var sid := Game.inv._random_unknown_scroll()
			if sid != "":
				stock.append({"kind": "scroll", "id": sid, "qty": 1})
		for i in range(int(rnd.get("dye", 1))):
			stock.append({"kind": "consumable", "id": "dye_%02d" % randi_range(1, 12), "qty": 1})
	s["stock"] = stock
	s["stamp"] = int(Game.w().get("day", 1))
	# item diário (Mestre Hal): 1 por dia do jogo
	for pr in d.get("daily", []):
		if int(s.get("daily_day", -1)) != int(Game.w().get("day", 1)):
			stock.append({"kind": DB.stack_kind(str(pr[0])), "id": str(pr[0]), "qty": int(pr[1]), "price": int(pr[2]) if pr.size() > 2 else 0, "daily": true})


static func _make_gear(cat: String, rarity: String) -> Dictionary:
	var lv := Game.level()
	var tier := ItemGen.tier_for_ilvl(lv)
	match cat:
		"weapon_metal":
			var ws := ["sword", "axe", "mace", "greatsword", "waraxe", "warhammer", "dagger", "shortsword"]
			return ItemGen.make_weapon(ws[randi() % ws.size()], tier, rarity, lv)
		"armor_metal":
			return ItemGen.make_armor(["chain", "plate"][randi() % 2], ItemGen.ARMOR_SLOTS[randi() % 5], tier, rarity, lv)
		"armor_cloth":
			return ItemGen.make_armor("cloth", ItemGen.ARMOR_SLOTS[randi() % 5], tier, rarity, lv)
		"armor_leather":
			return ItemGen.make_armor("leather", ItemGen.ARMOR_SLOTS[randi() % 5], tier, rarity, lv)
		"shield":
			return ItemGen.make_offhand(["shield_small", "shield_medium", "shield_tower"][randi() % 3], tier, rarity, lv)
		"cape":
			var capes: Array = DB.accessories.keys().filter(func(k): return str(DB.accessories[k].get("slot", "")) == "cape")
			if capes.size() > 0:
				return ItemGen.make_accessory(str(capes[randi() % capes.size()]))
		"bow":
			return ItemGen.make_weapon(["shortbow", "longbow", "crossbow"][randi() % 3], tier, rarity, lv)
	return {}


static func buy_error(mid: String, it: Dictionary, qty: int = 1) -> String:
	if Game.inv.gold() < price_of(mid, it) * qty:
		return T.t("shop.no_gold")
	if it.has("tier") or str(it.get("kind", "")) == "accessory":
		if Game.inv.s["backpack"].size() >= Game.inv.slots_max():
			return T.t("inv.full")
	return ""


## Compra "qty" unidades de uma linha do estoque.
static func buy(mid: String, it: Dictionary, qty: int = 1) -> bool:
	var s := st(mid)
	qty = maxi(1, mini(qty, int(it.get("qty", 1))))
	if buy_error(mid, it, qty) != "":
		Audio.ui("ui_error")
		return false
	var price := price_of(mid, it) * qty
	if it.has("tier") or str(it.get("kind", "")) == "accessory":
		var copy: Dictionary = it.duplicate(true)
		copy.erase("price")
		if Game.inv.add(copy, 1, false) > 0:
			return false
		s["stock"].erase(it)
	else:
		var left := Game.inv.add(str(it["id"]), qty, false)
		if left >= qty:
			Events.notify.emit(T.t("inv.full"), "bad")
			return false
		qty -= left
		price = price_of(mid, it) * qty
		it["qty"] = int(it.get("qty", 1)) - qty
		if int(it["qty"]) <= 0:
			s["stock"].erase(it)
			if bool(it.get("daily", false)):
				s["daily_day"] = int(Game.w().get("day", 1))
	Game.inv.add_gold(-price)
	Audio.play("gold")
	Events.inventory_changed.emit()
	return true


static func buys(mid: String, it: Dictionary) -> bool:
	var d := def(mid)
	var id := str(it.get("id", ""))
	if it.has("id") and not it.has("tier"):
		var cd := DB.find_any_item(id)
		if bool(cd.get("unsellable", false)) or DB.stack_kind(id) == "quest" or bool(cd.get("permanent", false)) and id != "pickaxe":
			return false
	if d.has("buys"):
		return id in d["buys"]
	return true


static func sell_price(it: Dictionary) -> int:
	if it.has("id") and not it.has("tier"):
		return maxi(1, int(ItemGen.value(it) * float(rules().get("sell_pct", 0.25))))
	return ItemGen.sell_price(it)


## Vende um item da mochila (equipamento inteiro ou "qty" de uma pilha).
static func sell(mid: String, it: Dictionary, qty: int = 1) -> bool:
	if not buys(mid, it) or bool(it.get("_locked", false)):
		Audio.ui("ui_error")
		return false
	var s := st(mid)
	var gold := 0
	var sold: Dictionary
	if it.has("id") and not it.has("tier"):
		qty = maxi(1, mini(qty, int(it.get("qty", 1))))
		gold = sell_price(it) * qty
		var id := str(it["id"])
		var idx: int = Game.inv.s["backpack"].find(it)
		if idx >= 0:
			it["qty"] = int(it.get("qty", 1)) - qty
			if int(it["qty"]) <= 0:
				Game.inv.s["backpack"].remove_at(idx)
		elif not Game.inv.remove(id, qty):
			return false
		sold = {"kind": DB.stack_kind(id), "id": id, "qty": qty, "price": sell_price(it)}
	else:
		gold = sell_price(it)
		Game.inv.remove_item(it)
		sold = it.duplicate(true)
		sold["price"] = gold
	Game.inv.add_gold(gold)
	var bb: Array = s["buyback"]
	bb.push_front(sold)
	while bb.size() > int(rules().get("buyback", 10)):
		bb.pop_back()
	Audio.play("gold")
	Events.inventory_changed.emit()
	return true


static func buy_back(mid: String, it: Dictionary) -> bool:
	var s := st(mid)
	var price := int(it.get("price", 0)) * int(it.get("qty", 1) if not it.has("tier") else 1)
	if Game.inv.gold() < price:
		Audio.ui("ui_error")
		Events.notify.emit(T.t("shop.no_gold"), "bad")
		return false
	var copy: Dictionary = it.duplicate(true)
	copy.erase("price")
	var left := 0
	if copy.has("tier") or str(copy.get("kind", "")) == "accessory":
		left = Game.inv.add(copy, 1, false)
	else:
		left = Game.inv.add(str(copy["id"]), int(copy.get("qty", 1)), false)
	if left > 0:
		return false
	Game.inv.add_gold(-price)
	s["buyback"].erase(it)
	Audio.play("gold")
	return true


static func available(mid: String) -> bool:
	var d := def(mid)
	if d.is_empty():
		return false
	if d.has("requires_flag") and not Game.flag(str(d["requires_flag"])):
		return false
	return true
