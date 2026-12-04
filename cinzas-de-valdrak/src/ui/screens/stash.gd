## Baú pessoal (10.18): espaço ilimitado em Brumavale (e pela Lanterna principal da praça).
## Mochila à esquerda, baú à direita: clicar ou arrastar move o item; pilhas se juntam no baú.
## A Bolsa de Materiais não aparece aqui: as bancadas do vilarejo já usam baú e bolsa juntos.
class_name StashScreen
extends UIScreen

const KIND_ORDER := ["weapon", "offhand", "armor", "accessory", "consumable", "rune", "scroll", "tool", "material"]
const RARITY_ORDER := ["legendary", "epic", "rare", "uncommon", "common", "cursed"]

var bp_grid: GridContainer
var st_grid: GridContainer
var st_label: Label
var info: Label


func build() -> void:
	var c := window(T.t("stash.title"), 600, 322)
	var top := UI.hbox(c, 4)
	UI.label(top, T.t("stash.help"), UI.SMALL, UI.TEXT2, "small")
	UI.grow(UI.spacer(top))
	UI.button(top, T.t("stash.store_all"), _store_all, UI.SMALL).tooltip_text = T.t("stash.store_all_tip")
	UI.button(top, T.t("stash.sort"), _sort, UI.SMALL)
	var row := UI.hbox(c, 10)
	UI.grow(row, true, true)
	var l := UI.vbox(row, 2)
	UI.label(l, T.t("stash.backpack"), UI.SMALL, UI.EMBER, "small")
	var ls := UI.scroll(l, Vector2(8 * 24 + 10, 246))
	bp_grid = UI.grid(ls, 8, 2)
	var r := UI.vbox(row, 2)
	UI.grow(r, true, true)
	st_label = UI.label(r, "", UI.SMALL, UI.EMBER, "small")
	var rs := UI.scroll(r, Vector2(0, 246))
	UI.grow(rs, true, true)
	st_grid = UI.grid(rs, 13, 2)
	info = UI.label(c, "", UI.SMALL, UI.TEXT2, "small")
	refresh()


func refresh() -> void:
	if bp_grid == null:
		return
	hide_tip()
	UI.clear(bp_grid)
	UI.clear(st_grid)
	var bp: Array = Game.inv.s["backpack"]
	for it in bp:
		_slot(bp_grid, it, "bp")
	for i in range(maxi(0, Game.inv.slots_max() - bp.size())):
		_slot(bp_grid, {}, "bp")
	var st: Array = Game.inv.s["stash"]
	for it in st:
		_slot(st_grid, it, "st")
	var pad := 13 - (st.size() % 13)
	for i in range(pad + 13 * (1 if st.size() < 26 else 0)):
		_slot(st_grid, {}, "st")
	st_label.text = T.t("stash.count", [st.size()])
	info.text = T.t("stash.bp_count", [bp.size(), Game.inv.slots_max()])


func _slot(grid: GridContainer, it: Dictionary, side: String) -> void:
	var s := UI.ItemSlot.new(22)
	s.set_item(it)
	s.data = side
	grid.add_child(s)
	s.clicked.connect(_on_click.bind(it, side))
	s.hovered.connect(_on_hover.bind(it))
	s.mouse_exited.connect(hide_tip)
	s.drop_ok = func(target: Control, d: Dictionary) -> bool:
		return str((d["slot"] as UI.ItemSlot).data) != str((target as UI.ItemSlot).data)
	s.on_drop = func(_target: Control, d: Dictionary) -> void:
		_move(d["item"], str((d["slot"] as UI.ItemSlot).data))


func _on_click(_sl: Control, btn: int, it: Dictionary, side: String) -> void:
	if not it.is_empty() and btn in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, -1]:
		_move(it, side)


func _on_hover(_sl: Control, it: Dictionary) -> void:
	if it.is_empty():
		hide_tip()
	else:
		show_tip(ItemGen.tooltip(it))


static func _stackable(it: Dictionary) -> bool:
	return not it.has("tier") and str(it.get("kind", "")) != "accessory"


static func _remove_same(arr: Array, it: Dictionary) -> void:
	for i in range(arr.size()):
		if is_same(arr[i], it):
			arr.remove_at(i)
			return


func _move(it: Dictionary, from: String) -> void:
	if from == "bp":
		_to_stash(it)
	else:
		_to_backpack(it)
	Audio.ui("ui_page")
	Events.inventory_changed.emit()
	refresh()


func _to_stash(it: Dictionary) -> void:
	var st: Array = Game.inv.s["stash"]
	_remove_same(Game.inv.s["backpack"], it)
	if _stackable(it):
		for x in st:
			if _stackable(x) and str(x.get("id", "")) == str(it.get("id", "")):
				x["qty"] = int(x.get("qty", 1)) + int(it.get("qty", 1))
				return
	st.append(it)
	# o cinto só aponta para itens que estão na mochila
	if _stackable(it) and Game.inv.count(str(it.get("id", ""))) <= 0:
		var belt: Array = Game.inv.belt()
		for i in range(belt.size()):
			if str(belt[i]) == str(it.get("id", "")):
				Game.inv.set_belt(i, "")


func _to_backpack(it: Dictionary) -> void:
	var st: Array = Game.inv.s["stash"]
	if _stackable(it):
		var left := Game.inv.add(str(it.get("id", "")), int(it.get("qty", 1)), false)
		if left <= 0:
			_remove_same(st, it)
		else:
			it["qty"] = left
			Events.notify.emit(T.t("inv.full"), "bad")
		return
	if Game.inv.s["backpack"].size() >= Game.inv.slots_max():
		Events.notify.emit(T.t("inv.full"), "bad")
		Audio.ui("ui_error")
		return
	_remove_same(st, it)
	Game.inv.s["backpack"].append(it)


## Guarda tudo da mochila, menos favoritos e o que está no cinto.
func _store_all() -> void:
	var belt: Array = Game.inv.belt()
	for it in Game.inv.s["backpack"].duplicate():
		if bool(it.get("fav", false)):
			continue
		if _stackable(it) and belt.has(str(it.get("id", ""))):
			continue
		_to_stash(it)
	Audio.ui("ui_page")
	Events.inventory_changed.emit()
	refresh()


func _sort() -> void:
	var st: Array = Game.inv.s["stash"]
	st.sort_custom(func(a, b): return _key(a) < _key(b))
	Audio.ui("ui_page")
	refresh()


static func _key(it: Dictionary) -> String:
	var k := KIND_ORDER.find(str(it.get("kind", "")))
	var r := RARITY_ORDER.find(str(it.get("rarity", "common")))
	var nm := ItemGen.display_name(it) if not _stackable(it) else DB.item_name(str(it.get("id", "")))
	return "%02d%02d%s" % [k if k >= 0 else 99, r if r >= 0 else 99, nm]
