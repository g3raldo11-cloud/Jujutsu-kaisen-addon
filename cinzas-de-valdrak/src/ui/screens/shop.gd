## Comerciante (16.4, 17.8): duas colunas (estoque do comerciante e a mochila e a Bolsa de Materiais do
## jogador), detalhes no meio com a comparação com o equipado, compra e venda por quantidade, aba de
## recompra (os últimos 10 vendidos, até o próximo descanso) e "Vender lixo" de uma vez (10.17).
## Favoritos não são vendidos; Épicos e itens melhorados pedem confirmação; Lendários pedem duas.
class_name ShopScreen
extends UIScreen

const COL_W := 192.0

var mid := ""
var tab := "stock"
var filter := "all"
var shop_list: VBoxContainer
var player_list: VBoxContainer
var detail: VBoxContainer
var shop_title: Label
var gold_label: Label
var tab_btns := {}
var sel: Dictionary = {}
var sel_side := ""
var qty := 1
var msg := ""
var msg_good := true


func build() -> void:
	mid = str(data.get("merchant", "tobias"))
	var d := Shop.def(mid)
	var c := window(str(d.get("name", mid)), 620, 330)
	if not Shop.available(mid):
		UI.wrap_label(c, T.t("shop.closed"), UI.BODY, UI.TEXT2, 600)
		return
	Shop.st(mid)
	var top := UI.hbox(c, 3)
	for t in ["stock", "buyback"]:
		var tt: String = t
		tab_btns[t] = UI.button(top, T.t("shop.tab." + t), func(): _tab(tt), UI.SMALL)
	UI.grow(UI.spacer(top))
	var junk := UI.button(top, T.t("shop.sell_junk"), _sell_junk, UI.SMALL)
	junk.tooltip_text = T.t("shop.sell_junk_tip")
	UI.tex_rect(top, Tex.icon("gold", UI.GOLD), 12)
	gold_label = UI.label(top, "", UI.BODY, UI.GOLD)
	var row := UI.hbox(c, 6)
	UI.grow(row, true, true)
	var lp := UI.vbox(row, 2)
	lp.custom_minimum_size.x = COL_W
	shop_title = UI.label(lp, "", UI.SMALL, UI.EMBER, "small")
	var ls := UI.scroll(lp, Vector2(COL_W, 0))
	UI.grow(ls, true, true)
	shop_list = UI.vbox(ls, 1)
	UI.grow(shop_list)
	var ds := UI.scroll(row, Vector2.ZERO)
	UI.grow(ds, true, true)
	detail = UI.vbox(ds, 3)
	UI.grow(detail)
	var rp := UI.vbox(row, 2)
	rp.custom_minimum_size.x = COL_W
	var rh := UI.hbox(rp, 3)
	UI.grow(UI.label(rh, T.t("shop.yours"), UI.SMALL, UI.EMBER, "small"))
	UI.option(rh, [[T.t("shop.filter.all"), "all"], [T.t("shop.filter.gear"), "gear"], [T.t("shop.filter.consumable"), "consumable"],
		[T.t("shop.filter.material"), "material"], [T.t("shop.filter.junk"), "junk"]], filter, func(v):
		filter = str(v)
		refresh())
	var ps := UI.scroll(rp, Vector2(COL_W, 0))
	UI.grow(ps, true, true)
	player_list = UI.vbox(ps, 1)
	UI.grow(player_list)
	_tab("stock")


func _tab(t: String) -> void:
	tab = t
	sel = {}
	sel_side = ""
	for k in tab_btns.keys():
		(tab_btns[k] as Button).add_theme_color_override("font_color", UI.EMBER if k == t else UI.TEXT2)
	refresh()


func refresh() -> void:
	if shop_list == null:
		return
	gold_label.text = T.num(Game.inv.gold())
	UI.clear(shop_list)
	UI.clear(player_list)
	UI.clear(detail)
	var s := Shop.st(mid)
	var rows: Array = s["buyback"] if tab == "buyback" else s["stock"]
	shop_title.text = T.t("shop.tab." + tab)
	if rows.is_empty():
		UI.wrap_label(shop_list, T.t("shop.empty_" + tab), UI.SMALL, UI.DIM, COL_W - 8)
	for x in rows:
		var it: Dictionary = x
		var price := int(it.get("price", 0)) if tab == "buyback" else Shop.price_of(mid, it)
		_row(shop_list, it, price, "buyback" if tab == "buyback" else "shop", Game.inv.gold() >= price)
	var mine := _player_items()
	if mine.is_empty():
		UI.wrap_label(player_list, T.t("shop.nothing"), UI.SMALL, UI.DIM, COL_W - 8)
	for x in mine:
		var it2: Dictionary = x
		var ok := Shop.buys(mid, it2) and not bool(it2.get("fav", false))
		_row(player_list, it2, Shop.sell_price(it2), "player", ok)
	_detail()


## Itens do jogador que podem aparecer na venda: mochila (equipamentos e pilhas) e Bolsa de Materiais.
func _player_items() -> Array:
	var out: Array = []
	for x in Game.inv.s["backpack"]:
		var it: Dictionary = x
		if _passes(it):
			out.append(it)
	if filter in ["all", "material"]:
		var mats: Dictionary = Game.inv.s["materials"]
		var keys: Array = mats.keys()
		keys.sort()
		for k in keys:
			if int(mats[k]) > 0:
				out.append({"kind": "material", "id": str(k), "qty": int(mats[k]), "_bag": true})
	return out


func _passes(it: Dictionary) -> bool:
	var gear: bool = it.has("tier") or str(it.get("kind", "")) == "accessory"
	match filter:
		"gear":
			return gear
		"consumable":
			return not gear
		"material":
			return false
		"junk":
			return bool(it.get("junk", false))
	return true


func _row(list: VBoxContainer, it: Dictionary, price: int, side: String, ok: bool) -> void:
	var h := UI.hbox(list, 2)
	var nm := ItemGen.display_name(it) if it.has("tier") or str(it.get("kind", "")) == "accessory" else DB.item_name(str(it.get("id", "")))
	var q := int(it.get("qty", 1))
	if q > 1 and not it.has("tier"):
		nm += " ×%d" % q
	var b := UI.button(h, nm, func():
		_select(it, side), UI.SMALL)
	UI.grow(b)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = UI.item_icon(it)
	b.add_theme_constant_override("icon_max_width", 12)
	b.custom_minimum_size.x = COL_W - 44
	var col := ItemGen.rarity_color(str(it.get("rarity", "common"))) if it.has("rarity") else UI.TEXT
	if not ok:
		col = UI.DIM
	if _is_sel(it):
		col = UI.EMBER
	b.add_theme_color_override("font_color", col)
	if bool(it.get("junk", false)):
		b.tooltip_text = T.t("inv.junk")
	elif bool(it.get("fav", false)):
		b.tooltip_text = T.t("inv.fav")
	var pl := UI.label(h, T.num(price), UI.SMALL, UI.GOLD if ok else UI.DIM, "small")
	pl.custom_minimum_size.x = 38
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _is_sel(it: Dictionary) -> bool:
	if sel.is_empty():
		return false
	if it.has("_bag") and sel.has("_bag"):
		return str(it["id"]) == str(sel["id"])
	return is_same(it, sel)


func _select(it: Dictionary, side: String) -> void:
	sel = it
	sel_side = side
	qty = 1
	msg = ""
	Audio.ui("ui_page")
	refresh()


func _compare_for(it: Dictionary) -> Dictionary:
	if not (it.has("tier") or str(it.get("kind", "")) == "accessory"):
		return {}
	var eq := Game.inv.equipped(Game.inv.slot_for(it))
	return {} if is_same(eq, it) else eq


func _detail() -> void:
	if msg != "":
		UI.wrap_label(detail, msg, UI.BODY, UI.GOOD if msg_good else UI.BAD, 200)
	if sel.is_empty():
		UI.wrap_label(detail, T.t("shop.help"), UI.SMALL, UI.TEXT2, 200)
		return
	if sel.has("_bag"):
		var n := Game.inv.count(str(sel["id"]))
		if n <= 0:
			sel = {}
			return
		sel["qty"] = n
	elif sel_side == "player" and not Game.inv.s["backpack"].has(sel):
		sel = {}
		return
	UI.tooltip_lines(detail, ItemGen.tooltip(sel, _compare_for(sel)), 200)
	var stack := not (sel.has("tier") or str(sel.get("kind", "")) == "accessory")
	var max_q := int(sel.get("qty", 1)) if stack else 1
	qty = clampi(qty, 1, maxi(1, max_q))
	UI.hsep(detail)
	match sel_side:
		"shop":
			var unit := Shop.price_of(mid, sel)
			if stack and max_q > 1:
				max_q = mini(max_q, Game.inv.gold() / maxi(1, unit))
				_qty_row(maxi(1, max_q))
			var total := unit * qty
			kv(detail, T.t("shop.price"), T.num(total), UI.GOLD if Game.inv.gold() >= total else UI.BAD)
			var err := Shop.buy_error(mid, sel, qty)
			var b := UI.button(detail, T.t("shop.buy"), _buy)
			b.disabled = err != ""
			if err != "":
				UI.wrap_label(detail, err, UI.SMALL, UI.BAD, 200)
		"buyback":
			var price := int(sel.get("price", 0)) * (int(sel.get("qty", 1)) if stack else 1)
			kv(detail, T.t("shop.price"), T.num(price), UI.GOLD if Game.inv.gold() >= price else UI.BAD)
			var bb := UI.button(detail, T.t("shop.buy_back"), func():
				if Shop.buy_back(mid, sel):
					_msg(T.t("shop.bought_back"), true)
					sel = {}
				refresh())
			bb.disabled = Game.inv.gold() < price
		"player":
			if stack and max_q > 1:
				_qty_row(max_q)
			var unit2 := Shop.sell_price(sel)
			kv(detail, T.t("shop.sell_value"), T.num(unit2 * qty), UI.GOLD)
			var why := ""
			if bool(sel.get("fav", false)):
				why = T.t("shop.fav_blocked")
			elif bool(sel.get("_locked", false)):
				why = T.t("shop.cursed_locked")
			elif not Shop.buys(mid, sel):
				why = T.t("shop.wont_buy")
			var sb := UI.button(detail, T.t("shop.sell"), _sell)
			sb.disabled = why != ""
			if why != "":
				UI.wrap_label(detail, why, UI.SMALL, UI.BAD, 200)
			var jb := UI.button(detail, T.t("inv.act.unjunk") if bool(sel.get("junk", false)) else T.t("inv.act.junk"), func():
				sel["junk"] = not bool(sel.get("junk", false))
				if bool(sel["junk"]):
					sel["fav"] = false
				refresh(), UI.SMALL)
			jb.visible = not sel.has("_bag")


func _qty_row(max_q: int) -> void:
	var h := UI.hbox(detail, 3)
	UI.label(h, T.t("shop.qty"), UI.SMALL, UI.TEXT2, "small")
	UI.button(h, "-", func():
		qty = maxi(1, qty - 1)
		refresh(), UI.SMALL)
	UI.label(h, str(qty), UI.BODY, UI.TEXT)
	UI.button(h, "+", func():
		qty = mini(max_q, qty + 1)
		refresh(), UI.SMALL)
	UI.button(h, T.t("shop.all", [max_q]), func():
		qty = max_q
		refresh(), UI.SMALL)


func _msg(text: String, good: bool) -> void:
	msg = text
	msg_good = good


func _buy() -> void:
	var nm := _name(sel)
	if Shop.buy(mid, sel, qty):
		_msg(T.t("shop.bought", [nm, qty]), true)
		if not Shop.st(mid)["stock"].has(sel):
			sel = {}
	else:
		_msg(Shop.buy_error(mid, sel, qty), false)
	refresh()


func _sell() -> void:
	var it := sel
	var q := qty
	var r := str(it.get("rarity", ""))
	if r == "legendary":
		confirm(T.t("shop.confirm_legendary", [_name(it)]), func():
			confirm(T.t("shop.confirm_legendary2"), func(): _sell_now(it, q)))
	elif r == "epic" or int(it.get("upgrade", 0)) > 0 or not (it.get("runes", []) as Array).is_empty():
		confirm(T.t("shop.confirm_sell", [_name(it), T.num(Shop.sell_price(it))]), func(): _sell_now(it, q))
	else:
		_sell_now(it, q)


func _sell_now(it: Dictionary, q: int) -> void:
	var nm := _name(it)
	var price := Shop.sell_price(it) * (q if not it.has("tier") else 1)
	if Shop.sell(mid, it, q):
		_msg(T.t("shop.sold", [nm, T.num(price)]), true)
		if it.has("_bag") or not Game.inv.s["backpack"].has(it):
			sel = {}
	else:
		_msg(T.t("shop.wont_buy"), false)
	refresh()


func _name(it: Dictionary) -> String:
	if it.has("tier") or str(it.get("kind", "")) == "accessory":
		return ItemGen.display_name(it)
	return DB.item_name(str(it.get("id", "")))


## Vende de uma vez tudo o que está marcado como Lixo (10.17).
func _sell_junk() -> void:
	var junk: Array = Game.inv.s["backpack"].filter(func(x): return bool(x.get("junk", false)) and not bool(x.get("fav", false)))
	if junk.is_empty():
		_msg(T.t("shop.no_junk"), false)
		refresh()
		return
	var total := 0
	for x in junk:
		total += Shop.sell_price(x) * (int(x.get("qty", 1)) if not x.has("tier") else 1)
	confirm(T.t("shop.confirm_junk", [junk.size(), T.num(total)]), func():
		var n := 0
		var got := 0
		for x in junk:
			var p: int = Shop.sell_price(x) * (int(x.get("qty", 1)) if not x.has("tier") else 1)
			if Shop.sell(mid, x, int(x.get("qty", 1))):
				n += 1
				got += p
		_msg(T.t("shop.sold_junk", [n, T.num(got)]), n > 0)
		sel = {}
		refresh())
