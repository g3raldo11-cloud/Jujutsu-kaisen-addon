## Personagem (17.4): nome, classe, nível e XP; os 6 atributos com "+" quando há pontos e
## "Aplicar"/"Desfazer"; status derivados com a fórmula e as origens dos bônus ao passar o mouse;
## aba "Estatísticas" com tempo de jogo, mortes por tipo de inimigo, maior dano, artefatos e segredos.
class_name CharacterScreen
extends UIScreen

const ATTRS := ["str", "dex", "int", "vit", "end", "lck"]
const DERIVED := [["hp_max", "n"], ["mana_max", "n"], ["stamina_max", "n"], ["mana_regen", "d"], ["stamina_regen", "n"],
	["defense", "n"], ["posture_max", "n"], ["pf", "n"], ["pd", "n"], ["pm", "n"], ["crit", "p"], ["crit_dmg", "p"],
	["attack_speed", "p"], ["cdr", "p"], ["status_res", "p"], ["macula_res", "p"], ["item_find", "p"], ["carry", "d"], ["move_speed", "p"]]

var pending := {}
var page := "attributes"
var body: HBoxContainer
var tab_btns := {}


func _init() -> void:
	super()
	tab_id = "character"


func build() -> void:
	var c := window("", 560, 320)
	var tabs := UI.hbox(c, 3)
	for p in ["attributes", "statistics"]:
		var b := UI.button(tabs, T.t("char.tab." + p), func(): _page(p), UI.SMALL)
		tab_btns[p] = b
	body = UI.hbox(c, 10)
	UI.grow(body, true, true)
	Events.attribute_points_changed.connect(refresh)
	Events.stats_changed.connect(_maybe_refresh)
	_page(str(data.get("page", "attributes")))


func _maybe_refresh() -> void:
	if pending.is_empty() and is_inside_tree():
		refresh.call_deferred()


func _page(p: String) -> void:
	page = p
	for k in tab_btns.keys():
		(tab_btns[k] as Button).add_theme_color_override("font_color", UI.EMBER if k == p else UI.TEXT2)
	refresh()


func refresh() -> void:
	if body == null:
		return
	UI.clear(body)
	if page == "attributes":
		_attributes()
	else:
		_statistics()


func _points_left() -> int:
	var used := 0
	for a in pending.keys():
		used += int(pending[a])
	return int(Game.state["player"]["attr_points"]) - used


func _preview_stats() -> Dictionary:
	if pending.is_empty():
		return Game.stats
	var st := Game.state.duplicate(false)
	var p: Dictionary = Game.state["player"].duplicate(true)
	for a in pending.keys():
		p["attrs"][a] = int(p["attrs"].get(a, 0)) + int(pending[a])
	st["player"] = p
	return Stats.compute(st, Game.mods)


func _attributes() -> void:
	var p: Dictionary = Game.state["player"]
	var cls: Dictionary = DB.classes.get(str(p["class_id"]), {})
	var left := UI.vbox(body, 3)
	left.custom_minimum_size.x = 230
	UI.title(left, str(p["name"]), 20)
	UI.label(left, T.t("char.class_level", [T.field("class", cls, "name"), Game.level()]), UI.BODY, Color(str(cls.get("color", "#E8DFCF"))).lightened(0.35))
	var xb := UI.Bar.new(220, 6, UI.EMBER)
	xb.set_ratio(float(p["xp"]) / maxf(float(Game.xp_needed()), 1.0))
	xb.lag = xb.ratio
	left.add_child(xb)
	if Game.level() >= Game.max_level():
		UI.label(left, T.t("char.max_level"), UI.SMALL, UI.TEXT2, "small")
	else:
		UI.label(left, T.t("char.xp", [T.num(float(p["xp"])), T.num(float(Game.xp_needed()))]), UI.SMALL, UI.TEXT2, "small")
	var mac := float(p.get("macula", 0.0))
	if mac > 0.0:
		UI.label(left, T.t("char.macula", [int(mac)]), UI.SMALL, Color("#C27AD8"), "small")
	UI.hsep(left)
	var pts := _points_left()
	UI.label(left, T.t("char.points", [pts]), UI.BODY, UI.EMBER if pts > 0 else UI.TEXT2)
	var preview := _preview_stats()
	var g := UI.grid(left, 5, 3)
	for a in ATTRS:
		var base := int(p["attrs"].get(a, 0))
		var add := int(pending.get(a, 0))
		var nl := UI.label(g, T.t("attr." + a), UI.BODY, UI.TEXT)
		nl.custom_minimum_size.x = 92
		nl.tooltip_text = T.t("attr.desc." + a)
		nl.mouse_filter = Control.MOUSE_FILTER_STOP
		var vl := UI.label(g, str(base + add), UI.BODY, UI.GOOD if add > 0 else UI.TEXT)
		vl.custom_minimum_size.x = 22
		var eff := float(preview.get("attrs", {}).get(a, base))
		var el := UI.label(g, "(%s)" % T.num(eff, 0), UI.SMALL, UI.TEXT2)
		el.tooltip_text = T.t("char.eff_tip")
		el.mouse_filter = Control.MOUSE_FILTER_STOP
		var minus := UI.button(g, "-", func():
			pending[a] = int(pending.get(a, 0)) - 1
			if int(pending[a]) <= 0:
				pending.erase(a)
			refresh(), UI.SMALL)
		minus.disabled = add <= 0
		var plus := UI.button(g, "+", func():
			pending[a] = int(pending.get(a, 0)) + 1
			Audio.ui("ui_confirm")
			refresh(), UI.SMALL)
		plus.disabled = pts <= 0 or base + add >= int(DB.cfg("attributes.max", 99))
	var h := UI.hbox(left, 4)
	var ap := UI.button(h, T.t("char.apply"), _apply)
	ap.disabled = pending.is_empty()
	var un := UI.button(h, T.t("char.undo"), func():
		pending.clear()
		refresh())
	un.disabled = pending.is_empty()
	UI.wrap_label(left, T.t("char.softcap"), UI.SMALL, UI.DIM, 220)
	# derivados
	var right := UI.vbox(body, 1)
	UI.grow(right, true, true)
	UI.label(right, T.t("char.derived"), UI.BODY, UI.EMBER)
	var sc := UI.scroll(right, Vector2(270, 236))
	UI.grow(sc, true, true)
	var dv := UI.vbox(sc, 0)
	UI.grow(dv)
	for d in DERIVED:
		var key: String = d[0]
		var cur := _fmt(float(Game.stats.get(key, 0.0)), str(d[1]))
		var nxt := _fmt(float(preview.get(key, 0.0)), str(d[1]))
		var row := UI.hbox(dv, 4)
		var l := UI.label(row, T.t("stat." + key), UI.BODY, UI.TEXT2)
		UI.grow(l)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.tooltip_text = _source_tip(key)
		var v := UI.label(row, cur if cur == nxt else "%s → %s" % [cur, nxt], UI.BODY, UI.TEXT if cur == nxt else UI.GOOD)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var res: Dictionary = Game.stats.get("resist", {})
	UI.label(dv, T.t("char.resists"), UI.BODY, UI.EMBER)
	var rg := UI.grid(dv, 4, 4)
	for t in res.keys():
		var rl := UI.label(rg, T.t("dmg." + str(t)), UI.SMALL, UI.DMG_COLORS.get(str(t), UI.TEXT2) if UI.DMG_COLORS.has(str(t)) else UI.TEXT2)
		rl.custom_minimum_size.x = 64
		UI.label(rg, T.pct(float(res[t])), UI.SMALL, UI.TEXT)


func _fmt(v: float, kind: String) -> String:
	match kind:
		"p":
			return T.pct(v, 1 if absf(v) < 0.1 else 0)
		"d":
			return T.num(v, 1)
	return T.num(v)


## Fórmula do status e de onde vêm os bônus (afixos, talentos, conjuntos, buffs).
func _source_tip(key: String) -> String:
	var lines: Array = []
	var f := "stat.formula." + key
	if T.table.has(f):
		lines.append(T.t(f))
	var map := {"hp_max": ["hp_flat", "hp_pct"], "mana_max": ["mana_flat", "mana_pct"], "stamina_max": ["stamina_flat"], "defense": ["defense_flat", "defense_pct"],
		"crit": ["crit_chance"], "crit_dmg": ["crit_damage"], "attack_speed": ["attack_speed_pct"], "cdr": ["cdr"], "item_find": ["item_find"],
		"macula_res": ["res_macula"], "carry": ["carry_flat"], "posture_max": ["posture_flat", "posture_pct"], "mana_regen": ["mana_regen_pct"],
		"stamina_regen": ["stamina_regen_pct"], "move_speed": ["move_speed_pct"]}
	for mk in map.get(key, []):
		var v := Game.m(str(mk))
		if absf(v) > 0.0001:
			lines.append(T.t("char.bonus_from_gear", [T.t("stat." + str(mk)), T.num(v * (100.0 if absf(v) < 2.0 else 1.0), 1) + ("%" if absf(v) < 2.0 else "")]))
	return "\n".join(lines)


func _apply() -> void:
	for a in pending.keys():
		for i in range(int(pending[a])):
			Game.spend_attr(str(a))
	pending.clear()
	Audio.ui("ui_confirm")
	refresh()


func _statistics() -> void:
	var st: Dictionary = Game.state.get("stats", {})
	var left := UI.vbox(body, 2)
	left.custom_minimum_size.x = 250
	UI.label(left, T.t("char.tab.statistics"), UI.BODY, UI.EMBER)
	kv(left, T.t("char.stat.playtime"), PauseScreen._time(float(Game.state.get("playtime", 0.0))))
	kv(left, T.t("char.stat.day"), str(int(Game.w().get("day", 1))))
	var total := 0
	var kills: Dictionary = st.get("kills", {})
	for k in kills.keys():
		total += int(kills[k])
	kv(left, T.t("char.stat.kills"), T.num(total))
	kv(left, T.t("char.stat.deaths"), str(int(st.get("deaths", 0))))
	kv(left, T.t("char.stat.max_damage"), T.num(float(st.get("max_damage", 0))))
	kv(left, T.t("char.stat.chests"), str(int(st.get("chests", 0))))
	kv(left, T.t("char.stat.secrets"), str(int(st.get("secrets", 0))))
	kv(left, T.t("char.stat.artifacts"), "%d / %d" % [Game.state["artifacts"]["owned"].size(), DB.artifacts.size()])
	kv(left, T.t("char.stat.notes"), "%d / %d" % [Game.w().get("notes", {}).size(), DB.notes.size()])
	kv(left, T.t("char.stat.lanterns"), str(Game.w().get("lanterns_lit", {}).size()))
	kv(left, T.t("char.stat.quests"), str(QuestSys.done_list().size()))
	kv(left, T.t("char.stat.recipes"), str(Game.state.get("known_recipes", {}).size()))
	if Game.ng_plus() > 0:
		kv(left, T.t("char.stat.ng_plus"), str(Game.ng_plus()))
	for pid in ["smithing", "tailoring", "alchemy", "enchanting"]:
		kv(left, Crafting.prof_name(pid), T.t("char.prof_level", [Crafting.prof_level(pid)]))
	var right := UI.vbox(body, 1)
	UI.grow(right, true, true)
	UI.label(right, T.t("char.stat.kills_by_type"), UI.BODY, UI.EMBER)
	var sc := UI.scroll(right, Vector2(250, 250))
	UI.grow(sc, true, true)
	var kv2 := UI.vbox(sc, 0)
	UI.grow(kv2)
	var keys: Array = kills.keys()
	keys.sort_custom(func(a, b): return int(kills[a]) > int(kills[b]))
	if keys.is_empty():
		UI.label(kv2, T.t("char.stat.none"), UI.SMALL, UI.DIM)
	for k in keys:
		var ed: Dictionary = DB.enemies.get(str(k), DB.bosses.get(str(k), {}))
		kv(kv2, T.field("enemy", ed, "name") if not ed.is_empty() else str(k), str(int(kills[k])))
