## Habilidades e Talentos (17.5). Aba Habilidades: as 5 habilidades em linha com nível de desbloqueio,
## grau atual (5 marcas) e "+"; detalhes com descrição, custo, recarga, valores do grau atual e do
## próximo e os modificadores dos graus 3 e 5 (esmaecidos se bloqueados). Aba Talentos: 3 ramos em
## colunas, nós ligados por linhas que acendem ao desbloquear, pontos gastos por ramo.
class_name SkillsScreen
extends UIScreen

var page := "abilities"
var body: VBoxContainer
var sel_ability := ""
var tab_btns := {}
var points_label: Label


func _init() -> void:
	super()
	tab_id = "skills"


func build() -> void:
	var c := window("", 600, 324)
	var top := UI.hbox(c, 3)
	for p in ["abilities", "talents"]:
		var b := UI.button(top, T.t("skills.tab." + p), func(): _page(p), UI.SMALL)
		tab_btns[p] = b
	UI.grow(UI.spacer(top))
	points_label = UI.label(top, "", UI.BODY, UI.EMBER)
	UI.button(top, T.t("skills.rebind"), func(): mgr.open("options", {"tab": "controls"}), UI.SMALL)
	body = UI.vbox(c, 4)
	UI.grow(body, true, true)
	Events.skill_points_changed.connect(_on_points)
	_page(str(data.get("page", "abilities")))


func _on_points() -> void:
	if is_inside_tree():
		refresh.call_deferred()


func _page(p: String) -> void:
	page = p
	for k in tab_btns.keys():
		(tab_btns[k] as Button).add_theme_color_override("font_color", UI.EMBER if k == p else UI.TEXT2)
	refresh()


func refresh() -> void:
	if body == null:
		return
	points_label.text = T.t("skills.points", [int(Game.state["player"]["skill_points"])])
	UI.clear(body)
	if page == "abilities":
		_abilities()
	else:
		_talents()


func _class_abilities() -> Array:
	var cls: Dictionary = DB.classes.get(str(Game.state["player"]["class_id"]), {})
	var list: Array = []
	for aid in cls.get("abilities", []):
		if DB.abilities.has(aid):
			list.append(str(aid))
	list.sort_custom(func(a, b): return int(DB.abilities[a].get("slot", 0)) < int(DB.abilities[b].get("slot", 0)))
	return list


# =============================================================== habilidades
func _abilities() -> void:
	var list := _class_abilities()
	if sel_ability == "" and list.size() > 0:
		sel_ability = list[0]
	var row := UI.hbox(body, 4)
	for aid in list:
		var a: Dictionary = DB.abilities[aid]
		var rank := Game.ability_rank(aid)
		var p := UI.panel(row, "light" if aid == sel_ability else "dark", 4)
		p.custom_minimum_size = Vector2(110, 0)
		var v := UI.vbox(p, 2)
		var h := UI.hbox(v, 3)
		var ib := TextureButton.new()
		ib.texture_normal = UI.ability_icon(aid)
		ib.ignore_texture_size = true
		ib.stretch_mode = TextureButton.STRETCH_SCALE
		ib.custom_minimum_size = Vector2(24, 24)
		ib.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ib.modulate = Color.WHITE if rank > 0 else Color(1, 1, 1, 0.35)
		ib.pressed.connect(func():
			sel_ability = aid
			Audio.ui("ui_page")
			refresh())
		h.add_child(ib)
		var nv := UI.vbox(h, 0)
		var nl := UI.wrap_label(nv, T.field("ability", a, "name"), UI.SMALL, UI.TEXT if rank > 0 else UI.DIM, 76)
		nl.add_theme_font_override("font", UI.font("bold"))
		UI.label(nv, T.t("skills.key", [InputSetup.binding_text("ability_%d" % int(a.get("slot", 1)))]), UI.SMALL, UI.TEXT2, "small")
		var marks := UI.hbox(v, 2)
		for i in range(5):
			UI.rect(marks, UI.EMBER if i < rank else UI.IRON_DARK, Vector2(10, 4))
		if rank <= 0:
			UI.label(v, T.t("skills.unlock_at", [int(a.get("unlock_level", 1))]), UI.SMALL, UI.BAD if Game.level() < int(a.get("unlock_level", 1)) else UI.TEXT2, "small")
		else:
			var pb := UI.button(v, "+ " + T.t("skills.rank_up"), func():
				if Game.rank_ability(aid):
					Audio.ui("ui_confirm")
				refresh(), UI.SMALL)
			pb.disabled = not Game.can_rank_ability(aid)
	UI.hsep(body)
	if sel_ability != "":
		_ability_details(sel_ability)


func _ability_details(aid: String) -> void:
	var a: Dictionary = DB.abilities[aid]
	var rank := Game.ability_rank(aid)
	var sc := UI.scroll(body, Vector2(580, 168))
	UI.grow(sc, true, true)
	var v := UI.vbox(sc, 3)
	UI.grow(v)
	var h := UI.hbox(v, 6)
	UI.title(h, T.field("ability", a, "name"), 18)
	var tags: Array = a.get("tags", [])
	UI.label(h, " · ".join(tags), UI.SMALL, UI.TEXT2, "small")
	UI.wrap_label(v, T.field("ability", a, "desc"), UI.BODY, UI.TEXT, 560)
	var info: Array = []
	var cost: Dictionary = a.get("cost", {})
	for k in cost.keys():
		info.append(T.t("skills.cost." + str(k), [str(cost[k])]))
	var ranks: Array = a.get("ranks", [])
	var cd := float(a.get("cooldown", 0))
	if rank >= 1 and rank <= ranks.size() and ranks[rank - 1].has("cooldown"):
		cd = float(ranks[rank - 1]["cooldown"])
	if cd > 0.0:
		info.append(T.t("skills.cooldown", [T.num(cd * (1.0 - float(Game.stats.get("cdr", 0.0))), 1)]))
	info.append(T.t("skills.power." + str(a.get("power", "pf"))))
	if a.has("damage_type"):
		info.append(T.t("dmg." + str(a["damage_type"])))
	UI.label(v, " · ".join(info), UI.SMALL, UI.EMBER)
	var g := UI.grid(v, 2, 10)
	if rank >= 1 and rank <= ranks.size():
		UI.label(g, T.t("skills.current_rank", [rank]), UI.BODY, UI.TEXT2)
		UI.wrap_label(g, _rank_text(ranks[rank - 1]), UI.BODY, UI.TEXT, 430)
	if rank < ranks.size():
		UI.label(g, T.t("skills.next_rank", [rank + 1]), UI.BODY, UI.TEXT2)
		UI.wrap_label(g, _rank_text(ranks[rank]), UI.BODY, UI.GOOD if rank >= 1 else UI.DIM, 430)
	var mods: Dictionary = a.get("mods_text", {})
	for r in ["3", "5"]:
		if mods.has(r):
			var ok := rank >= int(r)
			UI.label(g, T.t("skills.mod_rank", [r]), UI.BODY, UI.EMBER if ok else UI.DIM)
			UI.wrap_label(g, str(mods[r]), UI.BODY, UI.TEXT if ok else UI.DIM, 430)
	for rule in a.get("rules", []):
		UI.wrap_label(v, "• " + str(rule), UI.SMALL, UI.TEXT2, 560)


static func _rank_text(r: Dictionary) -> String:
	var parts: Array = []
	for k in r.keys():
		if k == "mod":
			continue
		var v: Variant = r[k]
		var key := "abil.k." + str(k)
		var label: String = T.t(key) if T.table.has(key) else str(k).replace("_", " ")
		parts.append("%s %s" % [label, _val(str(k), v)])
	return " · ".join(parts)


static func _val(k: String, v: Variant) -> String:
	if typeof(v) == TYPE_BOOL:
		return T.t("ui.yes") if v else T.t("ui.no")
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return str(v)
	var f := float(v)
	if k.ends_with("_pct") or k in ["lifesteal", "reflect", "dr", "slow", "mult", "dmg_buff", "crit_dmg", "def_pct", "dmg_taken", "miss_chance"]:
		if absf(f) <= 3.0 and not k.ends_with("_pct"):
			return T.pct(f)
		return (T.num(f, 0) + "%") if absf(f) > 3.0 else T.pct(f)
	if k.ends_with("_s") or k in ["duration", "cooldown"]:
		return T.num(f, 1) + " s"
	if k.ends_with("radius") or k in ["distance", "range", "pull_m", "fall_m"]:
		return T.num(f, 1) + " m"
	return T.num(f, 1 if f != floorf(f) else 0)


# =============================================================== talentos
func _talents() -> void:
	var cid := str(Game.state["player"]["class_id"])
	var tree: Dictionary = DB.talents.get(cid, {})
	var thr: Array = tree.get("unlock_thresholds", [0, 2, 4, 6, 8, 11])
	var row := UI.hbox(body, 6)
	UI.grow(row, true, true)
	for br in tree.get("branches", []):
		var col := UI.panel(row, "dark", 5)
		UI.grow(col, true, true)
		var v := UI.vbox(col, 2)
		var spent := Game.branch_points(cid, str(br["id"]))
		var tl := UI.title(v, str(br.get("name", "")), 16)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var sl := UI.label(v, "%s · %s" % [str(br.get("subtitle", "")), T.t("skills.spent", [spent])], UI.SMALL, UI.TEXT2, "small")
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var talents: Array = br.get("talents", [])
		talents = talents.duplicate()
		talents.sort_custom(func(a, b): return int(a.get("node", 1)) < int(b.get("node", 1)))
		for i in range(talents.size()):
			var t: Dictionary = talents[i]
			var tid := str(t["id"])
			var unlocked := Game.talent_unlocked(tid)
			var cur := int(Game.state["player"]["talents"].get(tid, 0))
			var mx := int(t.get("max", 1))
			if i > 0:
				var line := UI.rect(v, UI.EMBER if unlocked else UI.IRON_DARK, Vector2(2, 5))
				line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var b := UI.button(v, "%s  %d/%d" % [T.field("talent", t, "name"), cur, mx], Callable(), UI.SMALL)
			b.custom_minimum_size.y = 18
			var tip := T.field("talent", t, "text")
			if not unlocked:
				var need := int(thr[clampi(int(t.get("node", 1)) - 1, 0, thr.size() - 1)])
				tip += "\n" + T.t("skills.talent_locked", [need])
			b.tooltip_text = tip
			if cur >= mx:
				b.add_theme_color_override("font_color", UI.EMBER)
			elif not unlocked:
				b.add_theme_color_override("font_color", UI.DIM)
			b.disabled = not unlocked or cur >= mx or int(Game.state["player"]["skill_points"]) <= 0
			b.add_theme_color_override("font_disabled_color", UI.EMBER if cur >= mx else (UI.TEXT2 if unlocked else UI.DIM))
			b.pressed.connect(func():
				if Game.rank_talent(tid):
					Audio.ui("ui_confirm")
				refresh())
	UI.wrap_label(body, T.t("skills.talent_help"), UI.SMALL, UI.DIM, 580)
