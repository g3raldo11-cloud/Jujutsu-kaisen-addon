## Inventário (17.3): modelo do personagem com os espaços de equipamento ao redor, mochila 8 × 8 com
## filtros, detalhes e comparação com o equipado, ações (Equipar, Usar, Cinto, Lixo, Favorito,
## Descartar), cinto de 4 espaços, rodapé com peso, carga e moedas, e arrastar e soltar.
class_name InventoryScreen
extends UIScreen

const LEFT_SLOTS := ["head", "chest", "hands", "legs", "feet", "cape"]
const RIGHT_SLOTS := ["main1", "off1", "main2", "off2", "ring1", "ring2", "amulet"]
const SLOT_ICON := {"head": "head", "chest": "chest", "hands": "hands", "legs": "legs", "feet": "feet", "cape": "cape",
	"main1": "sword", "off1": "shield_medium", "main2": "sword", "off2": "shield_medium", "ring1": "ring", "ring2": "ring", "amulet": "amulet"}
const FILTERS := ["all", "weapons", "armor", "accessories", "consumables", "ammo", "materials", "quest"]
const COLS := 8

var filter := "all"
var sort_mode := "type"
var sel: Dictionary = {}
var sel_src := ""
var grid: GridContainer
var equip_left: VBoxContainer
var equip_right: VBoxContainer
var details: VBoxContainer
var actions: HFlowContainer
var footer: HBoxContainer
var belt_row: HBoxContainer
var set_label: Label
var preview: Widgets.ModelPreview
var filter_btns := {}


func _init() -> void:
	super()
	tab_id = "inventory"
	force_pause = true


func build() -> void:
	var c := window("", 624, 334)
	var row := UI.hbox(c, 6)
	UI.grow(row, true, true)
	# equipamento + modelo
	var eq := UI.vbox(row, 2)
	var eqh := UI.hbox(eq, 2)
	equip_left = UI.vbox(eqh, 2)
	var midv := UI.vbox(eqh, 2)
	preview = Widgets.ModelPreview.new(84, 150)
	preview.spin = 0.4
	midv.add_child(preview)
	set_label = UI.label(midv, "", UI.SMALL, UI.EMBER, "small")
	set_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sw := UI.button(midv, T.t("inv.swap_sets"), func():
		Game.inv.swap_sets()
		_rebuild_all(), UI.SMALL)
	sw.tooltip_text = InputSetup.binding_text("swap_weapons")
	equip_right = UI.vbox(eqh, 2)
	UI.label(eq, T.t("inv.belt"), UI.SMALL, UI.TEXT2, "small")
	belt_row = UI.hbox(eq, 2)
	# mochila
	var mid := UI.vbox(row, 2)
	var fr := HFlowContainer.new()
	fr.add_theme_constant_override("h_separation", 1)
	fr.add_theme_constant_override("v_separation", 1)
	fr.custom_minimum_size.x = 196
	mid.add_child(fr)
	for f in FILTERS:
		var b := UI.button(fr, T.t("inv.filter." + f), func(): _set_filter(f), UI.SMALL)
		b.focus_mode = Control.FOCUS_NONE
		filter_btns[f] = b
	var gs := UI.scroll(mid, Vector2(198, 196))
	grid = UI.grid(gs, COLS, 2)
	var srow := UI.hbox(mid, 3)
	UI.label(srow, T.t("inv.sort"), UI.SMALL, UI.TEXT2, "small")
	UI.option(srow, [[T.t("inv.sort.type"), "type"], [T.t("inv.sort.rarity"), "rarity"], [T.t("inv.sort.level"), "level"], [T.t("inv.sort.weight"), "weight"]], sort_mode, func(v):
		sort_mode = str(v)
		Game.inv.sort_backpack(sort_mode)
		_rebuild_grid())
	# detalhes
	var right := UI.vbox(row, 3)
	UI.grow(right, true, true)
	var ds := UI.scroll(right, Vector2(190, 218))
	UI.grow(ds, true, true)
	details = UI.vbox(ds, 1)
	UI.grow(details)
	actions = HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 2)
	actions.add_theme_constant_override("v_separation", 2)
	right.add_child(actions)
	UI.hsep(c)
	footer = UI.hbox(c, 10)
	Events.inventory_changed.connect(_on_changed)
	Events.equipment_changed.connect(_on_changed)
	_set_filter(filter)
	_rebuild_all()


func _on_changed() -> void:
	if is_inside_tree():
		_rebuild_all.call_deferred()


func _rebuild_all() -> void:
	if grid == null:
		return
	if not sel.is_empty() and not _still_has(sel):
		sel = {}
		sel_src = ""
	_rebuild_equip()
	_rebuild_grid()
	_rebuild_belt()
	_rebuild_details()
	_rebuild_footer()
	preview.set_desc(Appearance.desc(Game.state["player"].get("appearance", {}), str(Game.state["player"]["class_id"]), Appearance.gear_dyes()))


func _still_has(it: Dictionary) -> bool:
	if sel_src == "pack":
		return Game.inv.s["backpack"].has(it)
	if sel_src.begins_with("equip:"):
		return Game.inv.equipped(sel_src.substr(6)) == it
	if sel_src == "mat":
		return Game.inv.s["materials"].has(str(it.get("id", "")))
	if sel_src == "quest":
		return Game.inv.s["quest"].has(str(it.get("id", "")))
	return false


func _set_filter(f: String) -> void:
	filter = f
	for k in filter_btns.keys():
		(filter_btns[k] as Button).add_theme_color_override("font_color", UI.EMBER if k == f else UI.TEXT2)
	_rebuild_grid()


# =============================================================== equipamento
func _rebuild_equip() -> void:
	UI.clear(equip_left)
	UI.clear(equip_right)
	for sl in LEFT_SLOTS:
		equip_left.add_child(_equip_slot(sl))
	for sl in RIGHT_SLOTS:
		equip_right.add_child(_equip_slot(sl))
	var ws := int(Game.inv.s.get("weapon_set", 0))
	set_label.text = T.t("inv.active_set", [ws + 1])


func _equip_slot(sl: String) -> UI.ItemSlot:
	var s := UI.ItemSlot.new(20)
	s.placeholder = str(SLOT_ICON.get(sl, ""))
	s.set_item(Game.inv.equipped(sl))
	s.data = sl
	var ws := int(Game.inv.s.get("weapon_set", 0))
	if sl.ends_with("2") and sl.begins_with("main") or sl.ends_with("2") and sl.begins_with("off"):
		s.dim = ws == 0
	elif sl.ends_with("1") and (sl.begins_with("main") or sl.begins_with("off")):
		s.dim = ws == 1
	s.tooltip_text = T.t("inv.slot." + sl)
	s.selected = sel_src == "equip:" + sl
	s.clicked.connect(func(_n, b: int): _click_equip(sl, b))
	s.hovered.connect(func(_n): _hover(s.item, sl))
	s.drop_ok = func(_t, d: Dictionary) -> bool:
		var it: Dictionary = d["item"]
		return (it.has("tier") or str(it.get("kind", "")) == "accessory") and _slot_fits(it, sl)
	s.on_drop = func(_t, d: Dictionary):
		var it: Dictionary = d["item"]
		if _slot_fits(it, sl):
			Game.inv.equip(it, sl)
	return s


func _slot_fits(it: Dictionary, sl: String) -> bool:
	var k := str(it.get("kind", ""))
	match k:
		"armor":
			return str(it.get("slot", "")) == sl
		"accessory":
			var asl := str(it.get("slot", ""))
			return sl == asl or (asl == "ring" and sl.begins_with("ring"))
		"offhand":
			return sl.begins_with("off")
		"weapon":
			if sl.begins_with("main"):
				return true
			if sl.begins_with("off") and not ItemGen.is_two_handed(it):
				var cls: Dictionary = DB.classes.get(str(Game.state["player"]["class_id"]), {})
				var eqd: Dictionary = cls.get("equipment", {})
				return str(it.get("type", "")) in eqd.get("offhand", []) or bool(eqd.get("dual_wield", false))
	return false


func _click_equip(sl: String, b: int) -> void:
	var it := Game.inv.equipped(sl)
	if b == -1 or b == MOUSE_BUTTON_RIGHT:
		if not it.is_empty():
			Game.inv.unequip(sl)
		return
	sel = it
	sel_src = "equip:" + sl if not it.is_empty() else ""
	_rebuild_equip()
	_rebuild_grid()
	_rebuild_details()


# =============================================================== mochila
func _items() -> Array:
	var out: Array = []
	match filter:
		"materials":
			var keys: Array = Game.inv.s["materials"].keys()
			keys.sort_custom(func(a, b): return DB.item_name(str(a)) < DB.item_name(str(b)))
			for id in keys:
				out.append([{"kind": "material", "id": id, "qty": int(Game.inv.s["materials"][id])}, "mat"])
			return out
		"quest":
			for id in Game.inv.s["quest"].keys():
				out.append([{"kind": "quest", "id": id, "qty": int(Game.inv.s["quest"][id])}, "quest"])
			return out
	for it in Game.inv.s["backpack"]:
		if _passes(it):
			out.append([it, "pack"])
	return out


func _passes(it: Dictionary) -> bool:
	var k := str(it.get("kind", ""))
	var cat := ""
	if it.has("id") and not it.has("tier"):
		cat = str(DB.find_any_item(str(it["id"])).get("category", ""))
	match filter:
		"all":
			return true
		"weapons":
			return k == "weapon" or k == "offhand"
		"armor":
			return k == "armor"
		"accessories":
			return k == "accessory"
		"consumables":
			return (k in ["consumable", "scroll", "rune", "tool"]) and cat != "ammo"
		"ammo":
			return cat == "ammo"
	return true


func _rebuild_grid() -> void:
	if grid == null:
		return
	UI.clear(grid)
	var items := _items()
	var n := maxi(Game.inv.slots_max() if filter == "all" else items.size(), COLS * 4)
	n = int(ceil(n / float(COLS))) * COLS
	for i in range(n):
		var s := UI.ItemSlot.new(22)
		if i < items.size():
			var it: Dictionary = items[i][0]
			var src: String = items[i][1]
			s.set_item(it)
			s.data = src
			s.selected = sel == it and sel_src == src
			if not ItemGen.class_can_use(it, str(Game.state["player"]["class_id"])) and it.has("tier"):
				s.dim = true
			s.clicked.connect(func(_n, b: int): _click_item(it, src, b))
			s.hovered.connect(func(_n): _hover(it, ""))
			s.draggable = src == "pack"
		else:
			s.draggable = false
		var idx := i
		s.drop_ok = func(_t, d: Dictionary) -> bool: return filter == "all" and d["slot"] is UI.ItemSlot and (str(d["slot"].data) == "pack" or str(d["slot"].data) in Inventory.EQUIP_SLOTS)
		s.on_drop = func(_t, d: Dictionary): _drop_on_pack(idx, d)
		grid.add_child(s)
	var used: int = Game.inv.s["backpack"].size()
	grid.tooltip_text = T.t("inv.slots_used", [used, Game.inv.slots_max()])


func _drop_on_pack(idx: int, d: Dictionary) -> void:
	var src: Variant = d["slot"].data
	var it: Dictionary = d["item"]
	if str(src) in Inventory.EQUIP_SLOTS:
		Game.inv.unequip(str(src))
		return
	var bp: Array = Game.inv.s["backpack"]
	var from := bp.find(it)
	if from < 0:
		return
	idx = mini(idx, bp.size() - 1)
	if idx == from:
		return
	var other: Dictionary = bp[idx]
	bp[idx] = it
	bp[from] = other
	Audio.ui("ui_page")
	_rebuild_grid()


func _click_item(it: Dictionary, src: String, b: int) -> void:
	if b == -1 or b == MOUSE_BUTTON_RIGHT:
		sel = it
		sel_src = src
		_primary()
		return
	sel = it
	sel_src = src
	_rebuild_grid()
	_rebuild_details()


func _hover(it: Dictionary, _sl: String) -> void:
	if sel.is_empty() and not it.is_empty():
		_show_details(it, true)


# =============================================================== cinto
func _rebuild_belt() -> void:
	UI.clear(belt_row)
	var belt: Array = Game.inv.belt()
	for i in range(belt.size()):
		var s := UI.ItemSlot.new(20)
		var id := str(belt[i])
		if id != "":
			var cnt := int(Game.state["flask"]["charges"]) if id == "vigil_flask" else Game.inv.count(id)
			s.set_item({"kind": "consumable", "id": id, "qty": cnt})
			s.qty_text = str(cnt)
			s.dim = cnt <= 0
		s.placeholder = "potion"
		s.data = "belt"
		s.draggable = false
		s.tooltip_text = T.t("inv.belt_slot", [i + 1, InputSetup.binding_text("belt_%d" % (i + 1))])
		var bi := i
		s.clicked.connect(func(_n, b: int):
			if b == MOUSE_BUTTON_RIGHT or b == -1:
				Game.inv.set_belt(bi, "")
			elif not sel.is_empty() and _belt_ok(sel):
				Game.inv.set_belt(bi, str(sel["id"])))
		s.drop_ok = func(_t, d: Dictionary) -> bool: return _belt_ok(d["item"])
		s.on_drop = func(_t, d: Dictionary): Game.inv.set_belt(bi, str(d["item"]["id"]))
		belt_row.add_child(s)


func _belt_ok(it: Dictionary) -> bool:
	if not it.has("id") or it.has("tier"):
		return false
	return DB.consumables.has(str(it["id"]))


# =============================================================== detalhes e ações
func _rebuild_details() -> void:
	_show_details(sel, false)


func _compare_for(it: Dictionary) -> Dictionary:
	if not (it.has("tier") or str(it.get("kind", "")) == "accessory"):
		return {}
	if sel_src.begins_with("equip:"):
		return {}
	var sl := Game.inv.slot_for(it)
	return Game.inv.equipped(sl) if sl != "" else {}


func _show_details(it: Dictionary, hover_only: bool) -> void:
	UI.clear(details)
	if not hover_only:
		UI.clear(actions)
	if it.is_empty():
		UI.wrap_label(details, T.t("inv.select_hint"), UI.SMALL, UI.DIM, 180)
		return
	var cmp := _compare_for(it)
	UI.tooltip_lines(details, ItemGen.tooltip(it, cmp), 180)
	if not cmp.is_empty():
		UI.hsep(details)
		UI.label(details, T.t("inv.equipped_now"), UI.SMALL, UI.TEXT2, "small")
		var l := ItemGen.tooltip(cmp)
		UI.tooltip_lines(details, l.slice(0, mini(l.size(), 5)), 180)
	if hover_only:
		return
	_build_actions(it)


func _build_actions(it: Dictionary) -> void:
	var gear := it.has("tier") or str(it.get("kind", "")) == "accessory"
	var id := str(it.get("id", ""))
	if sel_src.begins_with("equip:"):
		_act(T.t("inv.act.unequip"), func(): Game.inv.unequip(sel_src.substr(6)))
		return
	if sel_src == "quest" or sel_src == "mat":
		return
	if gear:
		_act(T.t("inv.act.equip"), func(): Game.inv.equip(it))
		var cls: Dictionary = DB.classes.get(str(Game.state["player"]["class_id"]), {})
		if str(it.get("kind", "")) == "weapon" and not ItemGen.is_two_handed(it) and _slot_fits(it, "off1") and bool(cls.get("equipment", {}).get("dual_wield", false)):
			_act(T.t("inv.act.equip_off"), func(): Game.inv.equip(it, Game.inv.slot_for(it, true)))
		if str(it.get("kind", "")) == "accessory" and str(it.get("slot", "")) == "ring":
			_act(T.t("inv.act.equip_ring2"), func(): Game.inv.equip(it, "ring2"))
	else:
		var cdef: Dictionary = DB.consumables.get(id, {})
		var cat := str(cdef.get("category", ""))
		if id.begins_with("scroll_"):
			_act(T.t("inv.act.read"), func(): Crafting.read_scroll(id))
		elif cat == "dye":
			_act(T.t("inv.act.learn_dye"), func(): _learn_dye(id))
		elif not cdef.is_empty() and not bool(cdef.get("permanent", false)) and cat != "dye":
			_act(T.t("inv.act.use"), func(): _use(id))
		if _belt_ok(it):
			for i in range(4):
				var bi := i
				_act(T.t("inv.act.belt", [i + 1]), func(): Game.inv.set_belt(bi, id), true)
	_act(T.t("inv.act.fav_off") if bool(it.get("fav", false)) else T.t("inv.act.fav"), func():
		it["fav"] = not bool(it.get("fav", false))
		if it["fav"]:
			it.erase("junk")
		_rebuild_all(), true)
	_act(T.t("inv.act.junk_off") if bool(it.get("junk", false)) else T.t("inv.act.junk"), func():
		it["junk"] = not bool(it.get("junk", false))
		if it["junk"]:
			it.erase("fav")
		_rebuild_all(), true)
	if not bool(it.get("fav", false)) and not bool(DB.find_any_item(id).get("unsellable", false)):
		_act(T.t("inv.act.discard"), func(): confirm(T.t("inv.discard_confirm", [ItemGen.display_name(it)]), func(): _discard(it)), true)


func _act(text: String, cb: Callable, small: bool = false) -> void:
	var b := UI.button(actions, text, cb, UI.SMALL if small else UI.BODY)
	b.set_meta("skip_focus", true)


func _use(id: String) -> void:
	if Game.player == null:
		return
	if Game.player.use_item(id):
		Audio.ui("ui_confirm")
		if str(DB.consumables.get(id, {}).get("category", "")) in ["healing", "mana", "food", "tonic", "elixir", "cure", "purify", "special", "oil"]:
			close()


func _learn_dye(id: String) -> void:
	var col := str(DB.consumables.get(id, {}).get("color", ""))
	var dyes: Dictionary = Game.state.get("dyes", {})
	dyes[col] = id
	Game.state["dyes"] = dyes
	Game.inv.remove(id, 1)
	Events.notify.emit(T.t("inv.dye_learned", [DB.item_name(id)]), "good")
	Audio.ui("ui_page")


func _discard(it: Dictionary) -> void:
	if it.has("tier") or str(it.get("kind", "")) == "accessory":
		Game.inv.remove_item(it)
	else:
		var bp: Array = Game.inv.s["backpack"]
		var i := bp.find(it)
		if i >= 0:
			bp.remove_at(i)
		Events.inventory_changed.emit()
	sel = {}
	sel_src = ""
	Audio.play("drop")


func _primary() -> void:
	if sel.is_empty():
		return
	if sel_src.begins_with("equip:"):
		Game.inv.unequip(sel_src.substr(6))
	elif sel.has("tier") or str(sel.get("kind", "")) == "accessory":
		Game.inv.equip(sel)
	elif sel_src == "pack":
		var id := str(sel.get("id", ""))
		if id.begins_with("scroll_"):
			Crafting.read_scroll(id)
		elif str(DB.consumables.get(id, {}).get("category", "")) == "dye":
			_learn_dye(id)
		elif DB.consumables.has(id):
			_use(id)


func _rebuild_footer() -> void:
	UI.clear(footer)
	var st: Dictionary = Game.stats
	var load := str(st.get("load", "light"))
	var lc: Color = {"light": UI.GOOD, "medium": UI.EMBER, "heavy": UI.TORCH, "overloaded": UI.BAD}.get(load, UI.TEXT)
	UI.label(footer, T.t("inv.weight_equipped", [T.num(float(st.get("weight_equipped", 0.0)), 1), T.num(float(st.get("carry", 0.0)), 1)]), UI.SMALL, UI.TEXT2)
	UI.label(footer, T.t("inv.load." + load), UI.SMALL, lc)
	UI.label(footer, T.t("inv.weight_pack", [T.num(float(st.get("weight_pack", 0.0)), 1), T.num(DB.cfgf("carry.backpack_limit_kg", 60), 0)]), UI.SMALL, UI.TEXT2)
	UI.label(footer, T.t("inv.slots_used", [Game.inv.s["backpack"].size(), Game.inv.slots_max()]), UI.SMALL, UI.TEXT2)
	UI.grow(UI.spacer(footer))
	var g := UI.hbox(footer, 2)
	UI.tex_rect(g, Tex.icon("gold", UI.GOLD), 12)
	UI.label(g, T.num(Game.inv.gold()), UI.BODY, UI.GOLD)


func on_input(e: InputEvent) -> bool:
	if not (e is InputEventKey) or not e.pressed or e.echo or sel.is_empty():
		return false
	match e.keycode:
		KEY_F:
			sel["fav"] = not bool(sel.get("fav", false))
			_rebuild_all()
			return true
		KEY_L:
			sel["junk"] = not bool(sel.get("junk", false))
			_rebuild_all()
			return true
		KEY_DELETE:
			if not bool(sel.get("fav", false)):
				var it := sel
				confirm(T.t("inv.discard_confirm", [ItemGen.display_name(it)]), func(): _discard(it))
			return true
		KEY_1, KEY_2, KEY_3, KEY_4:
			if _belt_ok(sel):
				Game.inv.set_belt(e.keycode - KEY_1, str(sel["id"]))
				return true
	return false
