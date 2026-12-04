## Bancadas de criação (13.1–13.12): Forja, Bancada de Couro e Costura, Mesa de Alquimia, Altar de
## Encantamento, bancada de campo, fogueira e kit de flechas. Cada bancada mostra os modos de
## Crafting.modes(): receitas agrupadas por categoria com o filtro "Posso criar agora", o modelo do item
## girando, materiais (tem/precisa, onde achar), chances de qualidade e "Criar" segurando 0,5 s;
## equipamento pelo padrão (faixa, catalisador e escolha entre 3 afixos); melhoria +1 a +10 com Óleo de
## Proteção; reforja (3 opções ou manter o original); desmontagem em massa; reparo; runas; purificação;
## despertar de artefatos e o Frasco Vigilante.
class_name CraftScreen
extends UIScreen

const RIGHT_W := 330.0

var station := ""
var mode := ""
var body: HBoxContainer
var mode_btns := {}
var prof_label: Label
var prof_bar: UI.Bar
var only_can := false
var sel_recipe := ""
var sel_bp := 0
var sel_tier := 1
var catalyst := ""
var sel_item: Dictionary = {}
var marked: Array = []
var sel_rune := ""
var rune_replace := 0
var use_oil := true
var reforge_slot := -1
var reforge_opts: Array = []
var pending_gear: Dictionary = {}
var result_text := ""
var result_color := UI.TEXT
var times := 1


func build() -> void:
	station = str(data.get("station", "forge"))
	var c := window(T.t("station." + station), 606, 330)
	var top := UI.hbox(c, 3)
	var ms := Crafting.modes(station)
	for m in ms:
		var mm := str(m)
		mode_btns[mm] = UI.button(top, T.t("craft.mode." + mm), func(): _mode(mm), UI.SMALL)
	UI.grow(UI.spacer(top))
	prof_label = UI.label(top, "", UI.SMALL, UI.TEXT2, "small")
	prof_bar = UI.Bar.new(60, 5, UI.EMBER)
	prof_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(prof_bar)
	body = UI.hbox(c, 8)
	UI.grow(body, true, true)
	var start := str(data.get("mode", ""))
	_mode(start if ms.has(start) else str(ms[0]))


func back() -> bool:
	_finish_pending()
	return true


func _exit_tree() -> void:
	_finish_pending()


## Peça criada aguardando a escolha do afixo: ao sair, fica com a primeira opção (nada se perde).
func _finish_pending() -> void:
	if pending_gear.is_empty() or Game.inv == null:
		return
	var it := pending_gear
	pending_gear = {}
	Crafting.finish_gear(it, 0)


func _mode(m: String) -> void:
	_finish_pending()
	mode = m
	sel_item = {}
	marked.clear()
	reforge_opts = []
	reforge_slot = -1
	sel_rune = ""
	rune_replace = 0
	result_text = ""
	times = 1
	for k in mode_btns.keys():
		(mode_btns[k] as Button).add_theme_color_override("font_color", UI.EMBER if k == m else UI.TEXT2)
	refresh()


func refresh() -> void:
	if body == null:
		return
	_header()
	UI.clear(body)
	match mode:
		"craft":
			_craft()
		"gear":
			_gear()
		"upgrade":
			_upgrade()
		"reforge":
			_reforge()
		"dismantle":
			_dismantle()
		"repair":
			_repair()
		"enchant":
			_enchant()
		"purify":
			_purify()
		"awaken":
			_awaken()
		"flask":
			_flask()


func _header() -> void:
	var p := str(Crafting.STATION_PROF.get(station, ""))
	if mode == "gear":
		var bps := Crafting.gear_blueprints(station)
		if sel_bp >= 0 and sel_bp < bps.size():
			p = Crafting.gear_prof(bps[sel_bp])
	prof_label.visible = p != ""
	prof_bar.visible = p != ""
	if p == "":
		return
	var lv := Crafting.prof_level(p)
	var need := Crafting.prof_xp_needed(lv)
	var xp := int(Crafting.prof(p).get("xp", 0))
	prof_label.text = T.t("craft.prof_header", [Crafting.prof_name(p), lv]) + ("" if need <= 0 else "  %d/%d" % [xp, need])
	prof_bar.set_ratio(1.0 if need <= 0 else float(xp) / float(need))
	prof_bar.lag = prof_bar.ratio


# =============================================================== utilidades
## Colunas: lista com rolagem à esquerda e detalhes à direita. Devolve [lista, detalhes, barra do topo].
func _columns(lw: float = 236.0) -> Array:
	var left := UI.vbox(body, 2)
	left.custom_minimum_size.x = lw
	var top := UI.hbox(left, 3)
	var sc := UI.scroll(left, Vector2(lw, 0))
	UI.grow(sc, true, true)
	var list := UI.vbox(sc, 1)
	UI.grow(list)
	var rs := UI.scroll(body, Vector2.ZERO)
	UI.grow(rs, true, true)
	var right := UI.vbox(rs, 3)
	UI.grow(right)
	if result_text != "":
		UI.wrap_label(right, result_text, UI.BODY, result_color, RIGHT_W)
	return [list, right, top]


func _note(parent: Node, text: String, c: Color = UI.DIM) -> void:
	UI.wrap_label(parent, text, UI.SMALL, c, RIGHT_W)


func _result(text: String, good: bool) -> void:
	result_text = text
	result_color = UI.GOOD if good else UI.BAD
	if good:
		_flash()


## Faíscas da bancada: um clarão rápido na janela.
func _flash() -> void:
	if window_panel == null:
		return
	var tw := create_tween()
	window_panel.modulate = Color(1.35, 1.2, 0.95)
	tw.tween_property(window_panel, "modulate", Color.WHITE, 0.35)


## Materiais [[id, qtd]] com tem/precisa (verde/vermelho) e onde achar o que falta (13.12).
func _mat_list(parent: Node, pairs: Array, gold: int = 0, mult: int = 1) -> void:
	for pr in pairs:
		var id := str(pr[0])
		var need := int(pr[1]) * mult
		var have := Crafting.have(id)
		var row := UI.hbox(parent, 4)
		UI.tex_rect(row, UI.id_icon(id), 12)
		UI.grow(UI.label(row, DB.item_name(id), UI.BODY, UI.TEXT))
		UI.label(row, "%d/%d" % [have, need], UI.BODY, UI.GOOD if have >= need else UI.BAD)
		if have < need:
			var wh := Crafting.where(id)
			if wh != "":
				UI.wrap_label(parent, "    " + T.t("craft.where", [wh]), UI.SMALL, UI.DIM, RIGHT_W)
	if gold > 0:
		var g := UI.hbox(parent, 4)
		UI.tex_rect(g, Tex.icon("gold", UI.GOLD), 12)
		UI.grow(UI.label(g, T.t("craft.gold"), UI.BODY, UI.TEXT))
		UI.label(g, "%s/%s" % [T.num(Game.inv.gold()), T.num(gold * mult)], UI.BODY, UI.GOOD if Game.inv.gold() >= gold * mult else UI.BAD)


func _quality_row(parent: Node, p: String) -> void:
	if p == "":
		return
	var ch := Crafting.quality_chances(p)
	var order: Array = DB.cfg("crafting.quality.order", ["crude", "normal", "fine", "masterwork"])
	var parts: Array = []
	for i in range(mini(order.size(), ch.size())):
		if float(ch[i]) > 0.0001:
			parts.append("%s %s" % [str(DB.cfg("crafting.quality.names." + str(order[i]), order[i])), T.pct(float(ch[i]), 0)])
	_note(parent, T.t("craft.quality", ["  ".join(parts)]), UI.TEXT2)


## Modelo do item girando (armas) ou o ícone ampliado.
func _visual(parent: Node, it: Dictionary) -> void:
	var wtype := ""
	var tier := int(it.get("tier", 1))
	var rarity := str(it.get("rarity", "common"))
	if str(it.get("kind", "")) == "weapon":
		wtype = str(it.get("type", ""))
	elif DB.legendaries.has(str(it.get("id", ""))):
		wtype = str(DB.legendaries[str(it["id"])].get("base_type", ""))
		tier = 4
		rarity = "legendary"
	if wtype != "" and DB.weapons.has(wtype):
		var mp := Widgets.ModelPreview.new(64, 64)
		parent.add_child(mp)
		mp.set_mesh(Models.weapon_fp(wtype, tier, rarity))
		return
	var p := UI.panel(parent, "dark", 4)
	var tex: Texture2D = UI.item_icon(it) if it.has("tier") or it.has("kind") else UI.id_icon(str(it.get("id", "")))
	UI.tex_rect(p, tex, 48)


func _item_head(parent: Node, it: Dictionary) -> void:
	var h := UI.hbox(parent, 6)
	_visual(h, it)
	var v := UI.vbox(h, 1)
	UI.grow(v)
	var nl := UI.wrap_label(v, ItemGen.display_name(it), UI.BODY + 1, ItemGen.rarity_color(str(it.get("rarity", "common"))), 250)
	nl.add_theme_font_override("font", UI.font("bold"))
	var info: Array = []
	if it.has("tier"):
		info.append(T.t("craft.tier", [ItemGen.tier_name(int(it["tier"]))]))
	if int(it.get("upgrade", 0)) > 0:
		info.append("+%d" % int(it["upgrade"]))
	if _is_equipped(it):
		info.append(T.t("craft.equipped"))
	UI.label(v, " · ".join(info), UI.SMALL, UI.TEXT2, "small")
	var lines: Array = ItemGen.tooltip(it)
	for i in range(1, mini(lines.size(), 7)):
		var ln: Array = lines[i]
		UI.wrap_label(v, str(ln[0]), UI.SMALL, ln[1], 250)


func _is_equipped(it: Dictionary) -> bool:
	for sl in Inventory.EQUIP_SLOTS:
		if is_same(Game.inv.equipped(sl), it):
			return true
	return false


## Equipamentos do jogador: os equipados primeiro, depois a mochila.
func _gear_pool(include_equipped: bool = true) -> Array:
	var out: Array = []
	if include_equipped:
		for sl in Inventory.EQUIP_SLOTS:
			var it := Game.inv.equipped(sl)
			if not it.is_empty():
				out.append(it)
	for it in Game.inv.all_gear():
		out.append(it)
	return out


func _item_button(list: Node, it: Dictionary, extra: String, cb: Callable) -> Button:
	var mark := ("◆ " if _is_equipped(it) else "")
	var b := UI.button(list, mark + ItemGen.display_name(it) + extra, cb, UI.SMALL)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = UI.item_icon(it)
	b.add_theme_constant_override("icon_max_width", 12)
	b.add_theme_color_override("font_color", UI.EMBER if is_same(it, sel_item) else ItemGen.rarity_color(str(it.get("rarity", "common"))))
	b.clip_text = true
	b.custom_minimum_size.x = 226
	return b


## Lista de itens selecionáveis; garante uma seleção válida. Devolve false se a lista está vazia.
func _item_list(list: VBoxContainer, items: Array, extra: Callable = Callable()) -> bool:
	var found := false
	for it in items:
		if is_same(it, sel_item):
			found = true
	if not found:
		sel_item = items[0] if items.size() > 0 else {}
	if items.is_empty():
		UI.wrap_label(list, T.t("craft.no_items"), UI.SMALL, UI.DIM, 220)
		return false
	for it in items:
		var d: Dictionary = it
		var ex := str(extra.call(d)) if extra.is_valid() else ""
		_item_button(list, d, ex, func():
			sel_item = d
			reforge_opts = []
			reforge_slot = -1
			sel_rune = ""
			result_text = ""
			Audio.ui("ui_page")
			refresh())
	return true


# =============================================================== receitas
static func result_name(r: Dictionary) -> String:
	var res: Dictionary = r.get("result", {})
	var iid := str(res.get("item", ""))
	if DB.legendaries.has(iid):
		return T.field("legendary", DB.legendaries[iid], "name")
	return DB.item_name(iid)


func _craft() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var top: HBoxContainer = cols[2]
	UI.check(top, T.t("craft.only_can"), only_can, func(v: bool):
		only_can = v
		refresh())
	var news: Dictionary = Game.state.get("new_recipes", {})
	var recipes := Crafting.recipes_for(station, false)
	var shown: Array = []
	for r in recipes:
		var rid := str(r["id"])
		var known := Crafting.known(rid)
		if only_can and (not known or Crafting.can_craft(r) != ""):
			continue
		if not known and str(r.get("learn", {}).get("type", "")) in ["npc", "osvin"]:
			continue
		shown.append(r)
	if shown.is_empty():
		UI.wrap_label(list, T.t("craft.none_can") if only_can else T.t("craft.none"), UI.SMALL, UI.DIM, 220)
		return
	var ids: Array = shown.map(func(x): return str(x["id"]))
	if not ids.has(sel_recipe):
		sel_recipe = str(ids[0])
	var cat := ""
	for r in shown:
		var rr: Dictionary = r
		var rid := str(rr["id"])
		if str(rr.get("category", "")) != cat:
			cat = str(rr.get("category", ""))
			UI.label(list, T.t("craft.cat." + cat), UI.SMALL, UI.EMBER, "small")
		var known := Crafting.known(rid)
		var res: Dictionary = rr["result"]
		var qty := int(res.get("qty", 1))
		var txt := ("! " if news.has(rid) else "") + (result_name(rr) if known or cat != "legendary" else "???") + (" ×%d" % qty if qty > 1 else "")
		var b := UI.button(list, txt, func():
			sel_recipe = rid
			times = 1
			result_text = ""
			Audio.ui("ui_page")
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UI.id_icon(str(res.get("item", "")))
		b.add_theme_constant_override("icon_max_width", 12)
		b.custom_minimum_size.x = 226
		var col := UI.TEXT2
		if not known:
			col = UI.DIM
		elif Crafting.can_craft(rr) == "":
			col = UI.TEXT
		if rid == sel_recipe:
			col = UI.EMBER
		b.add_theme_color_override("font_color", col)
	for r in shown:
		if str(r["id"]) == sel_recipe:
			_recipe_detail(right, r)
			break


func _recipe_detail(right: VBoxContainer, r: Dictionary) -> void:
	var rid := str(r["id"])
	var res: Dictionary = r["result"]
	var iid := str(res.get("item", ""))
	var known := Crafting.known(rid)
	var p := Crafting.rprof(r)
	var legendary := bool(res.get("legendary", false))
	if known and Game.state.get("new_recipes", {}).has(rid):
		Game.state["new_recipes"].erase(rid)
	var h := UI.hbox(right, 6)
	_visual(h, {"id": iid, "kind": "", "rarity": "legendary" if legendary else "common"})
	var v := UI.vbox(h, 1)
	UI.grow(v)
	var qty := int(res.get("qty", 1))
	var tl := UI.title(v, (result_name(r) if known or not legendary else "???") + (" ×%d" % qty if qty > 1 else ""), 16, ItemGen.rarity_color("legendary") if legendary else UI.EMBER)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 250
	var info: Array = [T.t("craft.cat." + str(r.get("category", "")))]
	if p != "":
		info.append(T.t("craft.req", [Crafting.prof_name(p), int(r.get("profession_level", 1))]))
	UI.label(v, " · ".join(info), UI.SMALL, UI.TEXT2, "small")
	var d := DB.find_any_item(iid)
	if legendary:
		d = DB.legendaries.get(iid, {})
		if d.has("unique_text"):
			UI.wrap_label(v, str(d["unique_text"]), UI.SMALL, UI.GOOD, 250)
	if d.has("desc"):
		UI.wrap_label(v, str(d["desc"]), UI.SMALL, UI.TEXT2, 250)
	if not known:
		var lt := str(r.get("learn", {}).get("type", "scroll"))
		if lt == "level":
			_note(right, T.t("craft.learn.level", [Crafting.prof_name(p), int(r.get("profession_level", 1))]), UI.TEXT2)
		else:
			_note(right, T.t("craft.learn." + lt), UI.TEXT2)
		return
	if r.has("base_item"):
		var bi: Dictionary = r["base_item"]
		_note(right, T.t("craft.base_item", [ItemGen.base_name({"kind": "weapon", "type": str(bi.get("type", "")), "tier": int(bi.get("tier", 4))})]), UI.TEXT2)
	UI.label(right, T.t("craft.materials"), UI.SMALL, UI.EMBER, "small")
	var mt := Crafting.max_times(r)
	_mat_list(right, Crafting.recipe_cost(r), 0, maxi(1, times))
	if legendary:
		_quality_row(right, p)
	var row := UI.hbox(right, 4)
	if not legendary:
		UI.button(row, "-", func():
			times = maxi(1, times - 1)
			refresh(), UI.SMALL)
		UI.label(row, "×%d" % times, UI.BODY, UI.TEXT)
		UI.button(row, "+", func():
			times = clampi(times + 1, 1, maxi(1, mt))
			refresh(), UI.SMALL)
		UI.button(row, T.t("craft.max", [mt]), func():
			times = maxi(1, mt)
			refresh(), UI.SMALL)
	var err := Crafting.can_craft(r, times)
	var hb := HoldButton.new(T.t("craft.create"))
	row.add_child(hb)
	hb.disabled = err != ""
	hb.confirmed.connect(func(): _do_craft(r))
	if err != "":
		_note(right, err, UI.BAD)
	else:
		_note(right, T.t("craft.hold"))


func _do_craft(r: Dictionary) -> void:
	var made := Crafting.craft(r, times)
	if made.is_empty():
		Audio.ui("ui_error")
		return
	Crafting._craft_sound(station)
	var n := 0
	for it in made:
		n += int(it.get("qty", 1)) if not it.has("tier") else 1
	var first: Dictionary = made[0]
	var nm := ItemGen.display_name(first) if first.has("tier") else DB.item_name(str(first.get("id", "")))
	_result(T.t("craft.made", [nm, n]), true)
	if str(first.get("quality", "")) != "":
		result_text += " (" + str(DB.cfg("crafting.quality.names." + str(first["quality"]), first["quality"])) + ")"
	times = 1
	refresh()


# =============================================================== equipamento pelo padrão (13.5)
static func bp_name(bp: Dictionary, tier: int) -> String:
	var it := {"kind": str(bp["kind"]), "type": str(bp["type"]), "tier": tier}
	if str(bp["kind"]) == "armor":
		it["slot"] = str(bp["slot"])
		var at: Dictionary = DB.armor_types.get(str(bp["type"]), {})
		return "%s (%s)" % [ItemGen.base_name(it), str(at.get("name", bp["type"]))]
	return ItemGen.base_name(it)


func _gear() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var bps := Crafting.gear_blueprints(station)
	if bps.is_empty():
		UI.wrap_label(list, T.t("craft.none"), UI.SMALL, UI.DIM, 220)
		return
	sel_bp = clampi(sel_bp, 0, bps.size() - 1)
	var group := ""
	for i in range(bps.size()):
		var bp: Dictionary = bps[i]
		var g := "own" if bool(bp.get("own", false)) else "other"
		if g != group:
			group = g
			UI.label(list, T.t("craft.gear." + g), UI.SMALL, UI.EMBER, "small")
		var idx := i
		var b := UI.button(list, bp_name(bp, sel_tier), func():
			sel_bp = idx
			result_text = ""
			Audio.ui("ui_page")
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.x = 226
		b.add_theme_color_override("font_color", UI.EMBER if i == sel_bp else (UI.TEXT if g == "own" else UI.TEXT2))
	if not pending_gear.is_empty():
		_affix_choice(right)
		return
	var bpd: Dictionary = bps[sel_bp]
	var p := Crafting.gear_prof(bpd)
	var mt := Crafting.max_tier(p)
	var rar := "uncommon" if catalyst == "" else catalyst
	var sample := _sample(bpd, sel_tier, rar)
	_item_head(right, sample)
	var tr := UI.hbox(right, 2)
	UI.label(tr, T.t("craft.tier_pick"), UI.SMALL, UI.TEXT2, "small")
	var unlock: Array = DB.cfg("crafting.tier_unlock_levels", [1, 3, 5, 7, 9])
	for t in range(1, 6):
		var tt := t
		var b := UI.button(tr, ItemGen.tier_name(t), func():
			sel_tier = tt
			refresh(), UI.SMALL)
		b.disabled = t > mt
		b.tooltip_text = T.t("craft.req", [Crafting.prof_name(p), int(unlock[clampi(t, 1, unlock.size()) - 1])])
		b.add_theme_color_override("font_color", UI.EMBER if t == sel_tier else UI.TEXT)
	var cr := UI.hbox(right, 4)
	UI.label(cr, T.t("craft.catalyst"), UI.SMALL, UI.TEXT2, "small")
	UI.option(cr, [[T.t("craft.catalyst.none"), ""], [T.t("craft.catalyst.rare"), "rare"], [T.t("craft.catalyst.epic"), "epic"]], catalyst, func(v):
		catalyst = str(v)
		refresh())
	var c := Crafting.gear_cost(bpd, sel_tier)
	var pairs: Array = (c["materials"] as Array).duplicate()
	if catalyst != "":
		pairs += Crafting.catalyst_cost(catalyst)
	UI.label(right, T.t("craft.materials"), UI.SMALL, UI.EMBER, "small")
	_mat_list(right, pairs, int(c["gold"]))
	_quality_row(right, p)
	_note(right, T.t("craft.affix_pick_note"))
	var err := Crafting.can_craft_gear(bpd, sel_tier, catalyst)
	var hb := HoldButton.new(T.t("craft.forge_gear"))
	right.add_child(hb)
	hb.disabled = err != ""
	hb.confirmed.connect(func(): _do_gear(bpd))
	if err != "":
		_note(right, err, UI.BAD)


## Item de exemplo (sem afixos) para mostrar os valores previstos.
func _sample(bp: Dictionary, tier: int, rarity: String) -> Dictionary:
	var it: Dictionary
	match str(bp["kind"]):
		"weapon":
			it = ItemGen.make_weapon(str(bp["type"]), tier, "common", 0, false)
		"offhand":
			it = ItemGen.make_offhand(str(bp["type"]), tier, "common", 0, false)
		_:
			it = ItemGen.make_armor(str(bp["type"]), str(bp["slot"]), tier, "common", 0, false)
	it["rarity"] = rarity
	it["affixes"] = []
	return it


func _do_gear(bp: Dictionary) -> void:
	var it := Crafting.craft_gear(bp, sel_tier, catalyst)
	if it.is_empty():
		Audio.ui("ui_error")
		return
	Crafting._craft_sound(station)
	_flash()
	if it.has("affix_choices"):
		pending_gear = it
		result_text = ""
	else:
		Crafting.finish_gear(it, -1)
		_result(T.t("craft.made", [ItemGen.display_name(it), 1]), true)
	refresh()


func _affix_choice(right: VBoxContainer) -> void:
	var it := pending_gear
	_item_head(right, it)
	UI.label(right, T.t("craft.affix_pick"), UI.BODY, UI.EMBER)
	var cands: Array = it.get("affix_choices", [])
	for i in range(cands.size()):
		var idx := i
		var af: Array = cands[i]
		var b := UI.button(right, ItemGen.affix_text(str(af[0]), float(af[1])), func():
			pending_gear = {}
			Crafting.finish_gear(it, idx)
			Audio.ui("ui_legendary")
			_result(T.t("craft.made", [ItemGen.display_name(it), 1]), true)
			refresh())
		b.add_theme_color_override("font_color", UI.GOOD)


# =============================================================== melhoria (13.7)
func _upgrade() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var items := _gear_pool().filter(func(x): return Crafting.can_upgrade_at(x, station))
	if not _item_list(list, items, func(x): return "  +%d" % int(x.get("upgrade", 0))):
		_note(right, T.t("craft.upgrade_help_" + ("tailor" if station == "tailor" else "forge")), UI.TEXT2)
		return
	var it := sel_item
	_item_head(right, it)
	var cur := int(it.get("upgrade", 0))
	var info := Crafting.upgrade_info(it, station)
	if int(info["to"]) > Crafting.upgrade_cap(station):
		_note(right, str(info["error"]), UI.EMBER)
		if station == "field_bench" and cur < int(DB.cfg("crafting.upgrade.max", 10)):
			_note(right, T.t("craft.field_cap"), UI.TEXT2)
		return
	UI.label(right, T.t("craft.upgrade_to", [cur, int(info["to"])]), UI.BODY, UI.EMBER)
	var gain := DB.cfgf("crafting.upgrade.weapon_pct", 0.08) if str(it.get("kind", "")) == "weapon" else DB.cfgf("crafting.upgrade.armor_pct", 0.07)
	_note(right, T.t("craft.upgrade_gain_" + ("weapon" if str(it.get("kind", "")) == "weapon" else "armor"), [T.pct(gain, 0)]), UI.TEXT2)
	var ch := float(info["chance"])
	kv(right, T.t("craft.chance"), T.pct(ch, 0), UI.GOOD if ch >= 0.999 else (UI.TORCH if ch >= 0.6 else UI.BAD))
	if int(it.get("upgrade_fails", 0)) >= int(DB.cfg("crafting.upgrade.pity_after_fails", 3)):
		_note(right, T.t("craft.pity"), UI.GOOD)
	if bool(info["drops"]):
		_note(right, T.t("craft.drop_warning"), UI.BAD)
		var oil := Crafting.have("protection_oil")
		var cb := UI.check(right, T.t("craft.use_oil", [oil]), use_oil and oil > 0, func(v: bool): use_oil = v)
		cb.disabled = oil <= 0
	elif ch < 0.999:
		_note(right, T.t("craft.fail_keeps"), UI.TEXT2)
	UI.label(right, T.t("craft.materials"), UI.SMALL, UI.EMBER, "small")
	_mat_list(right, info["materials"], int(info["gold"]))
	var err := str(info["error"])
	var hb := HoldButton.new(T.t("craft.upgrade"))
	right.add_child(hb)
	hb.disabled = err != ""
	hb.confirmed.connect(func(): _do_upgrade(it))
	if err != "":
		_note(right, err, UI.BAD)


func _do_upgrade(it: Dictionary) -> void:
	var r := Crafting.do_upgrade(it, station, use_oil)
	match r:
		"ok":
			_result(T.t("craft.upgrade_ok", [ItemGen.display_name(it), int(it.get("upgrade", 0))]), true)
		"fail":
			_result(T.t("craft.upgrade_fail"), false)
		"drop":
			_result(T.t("craft.upgrade_drop", [int(it.get("upgrade", 0))]), false)
		_:
			Audio.ui("ui_error")
	refresh()


# =============================================================== reforja (13.11)
func _reforge() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var items := _gear_pool().filter(func(x): return not (x.get("affixes", []) as Array).is_empty())
	if not _item_list(list, items):
		_note(right, T.t("craft.reforge_help"), UI.TEXT2)
		return
	var it := sel_item
	_item_head(right, it)
	var rf: Dictionary = DB.cfg("crafting.reforge", {})
	_note(right, T.t("craft.reforges", [int(it.get("reforges", 0)), int(rf.get("max", 5))]), UI.TEXT2)
	var affs: Array = it.get("affixes", [])
	if not reforge_opts.is_empty() and reforge_slot >= 0 and reforge_slot < affs.size():
		UI.label(right, T.t("craft.reforge_pick"), UI.BODY, UI.EMBER)
		var slot := reforge_slot
		for opt in reforge_opts:
			var o: Array = opt
			var ob := UI.button(right, ItemGen.affix_text(str(o[0]), float(o[1])), func():
				Crafting.reforge_apply(it, slot, o)
				reforge_opts = []
				_result(T.t("craft.reforged"), true)
				refresh())
			ob.add_theme_color_override("font_color", UI.GOOD)
		var cur: Array = affs[slot]
		UI.button(right, T.t("craft.keep", [ItemGen.affix_text(str(cur[0]), float(cur[1]))]), func():
			reforge_opts = []
			result_text = T.t("craft.kept")
			result_color = UI.TEXT2
			refresh())
		return
	UI.label(right, T.t("craft.reforge_slot"), UI.SMALL, UI.EMBER, "small")
	for i in range(affs.size()):
		var idx := i
		var af: Array = affs[i]
		var b := UI.button(right, ("▶ " if i == reforge_slot else "   ") + ItemGen.affix_text(str(af[0]), float(af[1])), func():
			reforge_slot = idx
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", UI.EMBER if i == reforge_slot else UI.TEXT)
	var c := Crafting.reforge_cost(it)
	_mat_list(right, c["materials"], int(c["gold"]))
	var err := Crafting.reforge_error(it)
	if err == "" and reforge_slot < 0:
		err = T.t("craft.pick_affix")
	var hb := HoldButton.new(T.t("craft.reforge"))
	right.add_child(hb)
	hb.disabled = err != ""
	hb.confirmed.connect(func():
		reforge_opts = Crafting.reforge_roll(it, reforge_slot)
		if reforge_opts.is_empty():
			Audio.ui("ui_error")
		result_text = ""
		refresh())
	if err != "":
		_note(right, err, UI.BAD if reforge_slot >= 0 else UI.TEXT2)


# =============================================================== desmontagem em massa (13.10)
func _dismantle() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var top: HBoxContainer = cols[2]
	var items := _gear_pool(false)
	UI.button(top, T.t("craft.mark_junk"), func():
		for x in Game.inv.all_gear():
			if bool(x.get("junk", false)) and not bool(x.get("fav", false)) and not _marked(x):
				marked.append(x)
		refresh(), UI.SMALL)
	UI.button(top, T.t("craft.mark_none"), func():
		marked.clear()
		refresh(), UI.SMALL)
	var keep: Array = []
	for m in marked:
		for x in items:
			if is_same(x, m):
				keep.append(x)
	marked = keep
	if items.is_empty():
		UI.wrap_label(list, T.t("craft.no_items"), UI.SMALL, UI.DIM, 220)
	for x in items:
		var it: Dictionary = x
		var fav := bool(it.get("fav", false))
		var b := _item_button(list, it, "", func():
			if fav:
				Audio.ui("ui_error")
				return
			if _marked(it):
				_unmark(it)
			else:
				marked.append(it)
			refresh())
		b.text = ("[x] " if _marked(it) else ("[*] " if fav else "[ ] ")) + ItemGen.display_name(it)
		if fav:
			b.tooltip_text = T.t("craft.fav_blocked")
			b.add_theme_color_override("font_color", UI.DIM)
	UI.label(right, T.t("craft.dismantle_count", [marked.size()]), UI.BODY, UI.EMBER)
	_note(right, T.t("craft.dismantle_help"), UI.TEXT2)
	var total := {}
	for m in marked:
		for pr in Crafting.dismantle_preview(m):
			total[str(pr[0])] = int(total.get(str(pr[0]), 0)) + int(pr[1])
	var dd: Dictionary = DB.cfg("crafting.disassemble", {})
	for k in total.keys():
		var row := UI.hbox(right, 4)
		UI.tex_rect(row, UI.id_icon(str(k)), 12)
		UI.grow(UI.label(row, DB.item_name(str(k)), UI.BODY, UI.TEXT))
		var lo := int(floor(int(total[k]) * float(dd.get("min", 0.3))))
		var hi := int(ceil(int(total[k]) * float(dd.get("max", 0.5))))
		UI.label(row, "%d–%d" % [lo, hi], UI.BODY, UI.TEXT2)
	var hb := HoldButton.new(T.t("craft.dismantle_btn", [marked.size()]))
	right.add_child(hb)
	hb.disabled = marked.is_empty()
	hb.confirmed.connect(func():
		var precious := marked.filter(func(x): return str(x.get("rarity", "")) in ["epic", "legendary"] or int(x.get("upgrade", 0)) > 0)
		if precious.is_empty():
			_do_dismantle()
		else:
			confirm(T.t("craft.dismantle_confirm", [precious.size()]), _do_dismantle))


func _marked(it: Dictionary) -> bool:
	for m in marked:
		if is_same(m, it):
			return true
	return false


func _unmark(it: Dictionary) -> void:
	for i in range(marked.size() - 1, -1, -1):
		if is_same(marked[i], it):
			marked.remove_at(i)


func _do_dismantle() -> void:
	var got := {}
	var n := 0
	for m in marked.duplicate():
		var res := Crafting.dismantle(m)
		if res.is_empty() and bool(m.get("fav", false)):
			continue
		n += 1
		for pr in res:
			got[str(pr[0])] = int(got.get(str(pr[0]), 0)) + int(pr[1])
	marked.clear()
	var parts: Array = []
	for k in got.keys():
		parts.append("%s ×%d" % [DB.item_name(str(k)), int(got[k])])
	_result(T.t("craft.dismantled", [n, ", ".join(parts) if parts.size() > 0 else "—"]), n > 0)
	refresh()


# =============================================================== reparo
func _repair() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var mx := DB.cfgf("durability.max", 100)
	var items := _gear_pool().filter(func(x): return x.has("durability") and float(x["durability"]) < mx)
	if items.is_empty():
		UI.wrap_label(list, T.t("craft.all_repaired"), UI.SMALL, UI.DIM, 220)
	for x in items:
		var it: Dictionary = x
		_item_button(list, it, "  %d%%" % int(float(it["durability"]) / mx * 100.0), func():
			_repair_one(it)
			refresh())
	UI.label(right, T.t("craft.repair_title"), UI.BODY, UI.EMBER)
	_note(right, T.t("craft.repair_help"), UI.TEXT2)
	var total := Game.inv.repair_all_cost()
	kv(right, T.t("craft.repair_equipped"), T.num(total), UI.TEXT if Game.inv.gold() >= total else UI.BAD)
	var b := UI.button(right, T.t("craft.repair_all", [T.num(total)]), func():
		if Game.inv.repair_all():
			_result(T.t("craft.repaired"), true)
		refresh())
	b.disabled = total <= 0


func _repair_one(it: Dictionary) -> void:
	var c := Game.inv.repair_cost(it)
	if c <= 0:
		return
	if Game.inv.gold() < c:
		Events.notify.emit(T.t("shop.no_gold"), "bad")
		Audio.ui("ui_error")
		return
	Game.inv.add_gold(-c)
	it["durability"] = DB.cfgf("durability.max", 100)
	Events.equipment_changed.emit()
	Audio.play("craft_hammer")
	_result(T.t("craft.repaired_one", [ItemGen.display_name(it), T.num(c)]), true)


# =============================================================== runas (13.8)
func _owned_runes() -> Array:
	var out: Array = []
	for x in Game.inv.s["backpack"]:
		var id := str(x.get("id", ""))
		if str(x.get("kind", "")) == "rune" and not out.has(id):
			out.append(id)
	for x in Game.inv.s.get("stash", []):
		var id2 := str(x.get("id", ""))
		if str(x.get("kind", "")) == "rune" and not out.has(id2):
			out.append(id2)
	out.sort()
	return out


func _enchant() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var items := _gear_pool().filter(func(x): return x.has("tier") and str(x.get("kind", "")) in ["weapon", "armor", "offhand"])
	if not _item_list(list, items, func(x): return "  ◇%d" % (x.get("runes", []) as Array).size()):
		return
	var it := sel_item
	_item_head(right, it)
	var runes: Array = it.get("runes", [])
	var slots := Crafting.rune_slots(it)
	UI.label(right, T.t("craft.rune_slots", [runes.size(), slots]), UI.SMALL, UI.EMBER, "small")
	for i in range(runes.size()):
		var idx := i
		var full := runes.size() >= slots
		var b := UI.button(right, ("▶ " if full and i == rune_replace else "   ") + ItemGen.rune_name(str(runes[i])), func():
			rune_replace = idx
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not full
		b.add_theme_color_override("font_disabled_color", UI.SPECTRAL)
	var owned := _owned_runes()
	UI.label(right, T.t("craft.runes_owned"), UI.SMALL, UI.EMBER, "small")
	if owned.is_empty():
		_note(right, T.t("craft.no_runes"))
		return
	if not owned.has(sel_rune):
		sel_rune = ""
		for rid in owned:
			if Crafting.rune_target_ok(it, str(rid)):
				sel_rune = str(rid)
				break
	for rid in owned:
		var r := str(rid)
		var ok := Crafting.rune_target_ok(it, r)
		var ri := ItemGen.rune_info(r)
		var b := UI.button(right, "%s ×%d  (%s)" % [ItemGen.rune_name(r), Crafting.have(r), T.t("craft.rune_target." + str(ri.get("target", "weapon")))], func():
			sel_rune = r
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UI.id_icon(r)
		b.add_theme_constant_override("icon_max_width", 12)
		b.add_theme_color_override("font_color", UI.EMBER if r == sel_rune else (UI.TEXT if ok else UI.DIM))
	if sel_rune == "":
		_note(right, T.t("craft.rune_wrong_target"), UI.BAD)
		return
	var ri2 := ItemGen.rune_info(sel_rune)
	var rv := float(ri2.get("value", 0))
	_note(right, T.t("item.rune_effect", [T.t("stat." + str(ri2.get("stat", ""))), T.num(rv * (100.0 if rv < 1.0 else 1.0), 0)]), UI.GOOD)
	if runes.size() >= slots:
		_note(right, T.t("craft.rune_replaces", [ItemGen.rune_name(str(runes[clampi(rune_replace, 0, runes.size() - 1)]))]), UI.BAD)
	kv(right, T.t("craft.gold"), T.num(Crafting.rune_cost(sel_rune)), UI.TEXT if Game.inv.gold() >= Crafting.rune_cost(sel_rune) else UI.BAD)
	var err := Crafting.rune_error(it, sel_rune)
	var hb := HoldButton.new(T.t("craft.apply_rune"))
	right.add_child(hb)
	hb.disabled = err != ""
	hb.confirmed.connect(func():
		if Crafting.apply_rune(it, sel_rune, rune_replace):
			_result(T.t("craft.rune_applied", [ItemGen.rune_name(sel_rune)]), true)
		else:
			Audio.ui("ui_error")
		refresh())
	if err != "":
		_note(right, err, UI.BAD)


# =============================================================== purificação (13.9)
func _purify() -> void:
	var cols := _columns()
	var list: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var items := _gear_pool().filter(func(x): return not (x.get("curses", []) as Array).is_empty())
	if not _item_list(list, items):
		_note(right, T.t("craft.purify_help"), UI.TEXT2)
		return
	var it := sel_item
	_item_head(right, it)
	_note(right, T.t("craft.purify_help"), UI.TEXT2)
	var c := Crafting.purify_cost()
	_mat_list(right, c["materials"], int(c["gold"]))
	var err := Crafting.missing(c["materials"], int(c["gold"]))
	var hb := HoldButton.new(T.t("craft.purify"))
	right.add_child(hb)
	hb.disabled = err != ""
	hb.confirmed.connect(func():
		var r := Crafting.purify(it)
		if r == "bonus":
			_result(T.t("craft.purified_bonus"), true)
			Audio.ui("ui_legendary")
		elif r == "ok":
			_result(T.t("craft.purified"), true)
		else:
			Audio.ui("ui_error")
		refresh())
	if err != "":
		_note(right, err, UI.BAD)


# =============================================================== despertar e frasco
func _awaken() -> void:
	var v := UI.vbox(body, 6)
	UI.grow(v, true, true)
	UI.label(v, T.t("craft.awaken_title"), UI.BODY, UI.EMBER)
	UI.wrap_label(v, T.t("craft.awaken_help"), UI.BODY, UI.TEXT2, 560)
	UI.button(v, T.t("craft.open_artifacts"), func(): mgr.open("artifacts", {"altar": true}))


func _flask() -> void:
	var v := UI.vbox(body, 4)
	UI.grow(v, true, true)
	flask_panel(v, refresh)


## Painel do Frasco Vigilante (12.2): cargas e potência; usado também pela tela do Frasco.
static func flask_panel(parent: Node, on_change: Callable, width: float = 560.0) -> void:
	var fi := Crafting.flask_info()
	UI.title(parent, DB.item_name("vigil_flask"), 18)
	UI.wrap_label(parent, T.t("flask.desc"), UI.BODY, UI.TEXT2, width)
	kv(parent, T.t("flask.charges"), "%d / %d" % [int(fi["charges"]), Game.flask_max()])
	kv(parent, T.t("flask.heal"), T.pct(float(fi["heal_pct"]), 0))
	kv(parent, T.t("flask.potency"), "%d / %d" % [int(fi["potency"]), int(fi["potency_cap"])])
	UI.hsep(parent)
	var h := UI.hbox(parent, 8)
	var a := UI.vbox(h, 2)
	UI.label(a, T.t("flask.add_charge"), UI.BODY, UI.EMBER)
	UIScreen.cost_row(a, [["lantern_shard", 1]])
	var ba := UI.button(a, T.t("flask.upgrade_charge", [int(fi["max"]) + 1]), func():
		if Crafting.flask_upgrade("charge"):
			Audio.ui("ui_legendary")
		else:
			Audio.ui("ui_error")
		on_change.call())
	ba.disabled = int(fi["max"]) >= int(fi["max_cap"]) or Crafting.have("lantern_shard") <= 0
	if int(fi["max"]) >= int(fi["max_cap"]):
		UI.label(a, T.t("flask.maxed"), UI.SMALL, UI.DIM, "small")
	var b := UI.vbox(h, 2)
	UI.label(b, T.t("flask.add_potency"), UI.BODY, UI.EMBER)
	UIScreen.cost_row(b, [["sacred_ashes", 1]])
	var bb := UI.button(b, T.t("flask.upgrade_potency"), func():
		if Crafting.flask_upgrade("potency"):
			Audio.ui("ui_legendary")
		else:
			Audio.ui("ui_error")
		on_change.call())
	bb.disabled = int(fi["potency"]) >= int(fi["potency_cap"]) or Crafting.have("sacred_ashes") <= 0
	if int(fi["potency"]) >= int(fi["potency_cap"]):
		UI.label(b, T.t("flask.maxed"), UI.SMALL, UI.DIM, "small")
	UI.wrap_label(parent, T.t("flask.where"), UI.SMALL, UI.DIM, width)


# =============================================================== botão de segurar
## Botão que confirma segurando por 0,5 s (13.12); a barra embaixo mostra o progresso.
class HoldButton:
	extends Button
	signal confirmed
	var hold := 0.5
	var _t := 0.0
	var _down := false

	func _init(txt: String = "") -> void:
		text = txt
		focus_mode = Control.FOCUS_ALL
		button_down.connect(_on_down)
		button_up.connect(_on_up)
		mouse_entered.connect(func(): Audio.ui("ui_hover"))

	func _on_down() -> void:
		_down = true
		_t = 0.0

	func _on_up() -> void:
		_down = false
		_t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not _down or disabled:
			return
		_t += delta
		queue_redraw()
		if _t >= hold:
			_down = false
			_t = 0.0
			Audio.ui("ui_confirm")
			confirmed.emit()

	func _draw() -> void:
		if _t > 0.0:
			draw_rect(Rect2(Vector2(2, size.y - 3), Vector2((size.x - 4) * clampf(_t / hold, 0.0, 1.0), 2)), UI.EMBER)
