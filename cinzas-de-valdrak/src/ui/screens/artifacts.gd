## Artefatos (11.x): equipar e desequipar (só numa Lanterna), poder e preço de cada nível,
## despertar (níveis 2 e 3; 4 no Novo Jogo+) com Fragmentos da Fenda, Essências e moedas.
class_name ArtifactsScreen
extends UIScreen

var sel := ""
var list: VBoxContainer
var detail: VBoxContainer


func build() -> void:
	var c := window(T.t("art.title"), 560, 310)
	var at_lantern := data.has("lantern")
	UI.label(c, T.t("art.slots", [Game.state["artifacts"]["equipped"].size(), Game.artifact_slots()]) + ("" if at_lantern else "   " + T.t("art.only_lantern")), UI.SMALL, UI.TEXT2 if at_lantern else UI.BAD, "small")
	var row := UI.hbox(c, 6)
	UI.grow(row, true, true)
	var ls := UI.scroll(row, Vector2(200, 260))
	list = UI.vbox(ls, 1)
	UI.grow(list)
	var ds := UI.scroll(row, Vector2(0, 260))
	UI.grow(ds, true, true)
	detail = UI.vbox(ds, 3)
	UI.grow(detail)
	refresh()


func refresh() -> void:
	if list == null:
		return
	UI.clear(list)
	UI.clear(detail)
	var owned: Dictionary = Game.state["artifacts"]["owned"]
	var eq: Array = Game.state["artifacts"]["equipped"]
	if owned.is_empty():
		UI.wrap_label(list, T.t("art.none"), UI.SMALL, UI.DIM, 190)
		return
	var ids: Array = owned.keys()
	ids.sort_custom(func(a, b): return int(DB.artifacts.get(a, {}).get("num", 0)) < int(DB.artifacts.get(b, {}).get("num", 0)))
	if sel == "" or not owned.has(sel):
		sel = str(ids[0])
	for aid in ids:
		var a: Dictionary = DB.artifacts.get(aid, {})
		var b := UI.button(list, ("◆ " if aid in eq else "◇ ") + T.field("artifact", a, "name") + "  " + T.t("art.level_short", [int(owned[aid])]), func():
			sel = str(aid)
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", UI.EMBER if aid == sel else (Color(str(a.get("color", "#E8DFCF"))) if aid in eq else UI.TEXT2))
	_detail(sel)


func _detail(aid: String) -> void:
	var a: Dictionary = DB.artifacts.get(aid, {})
	var lv := int(Game.state["artifacts"]["owned"].get(aid, 1))
	var eq: bool = aid in Game.state["artifacts"]["equipped"]
	UI.title(detail, T.field("artifact", a, "name"), 18, Color(str(a.get("color", "#F2B544"))).lightened(0.2))
	UI.label(detail, T.t("art.level", [lv, Game.artifact_max_level()]), UI.SMALL, UI.TEXT2, "small")
	var pt: Array = a.get("power_text", [])
	for i in range(pt.size()):
		UI.wrap_label(detail, "%s %s" % [T.t("art.level_short", [i + 1]), str(pt[i])], UI.BODY, UI.GOOD if i < lv else UI.DIM, 330)
	UI.wrap_label(detail, T.t("art.price", [str(a.get("price_text", ""))]), UI.BODY, UI.BAD, 330)
	UI.wrap_label(detail, str(a.get("lore", "")), UI.SMALL, UI.TEXT2, 330)
	UI.hsep(detail)
	var h := UI.hbox(detail, 4)
	var tb := UI.button(h, T.t("art.unequip") if eq else T.t("art.equip"), func():
		if Game.toggle_artifact(aid):
			Audio.ui("ui_confirm")
		refresh())
	tb.disabled = not data.has("lantern")
	if lv < Game.artifact_max_level():
		var cost := Game.awaken_cost(aid)
		var pairs: Array = []
		for k in cost.keys():
			if k != "gold":
				pairs.append([k, int(cost[k])])
		UI.label(detail, T.t("art.awaken_cost"), UI.SMALL, UI.TEXT2, "small")
		UIScreen.cost_row(detail, pairs, int(cost.get("gold", 0)))
		var ab := UI.button(h, T.t("art.awaken", [lv + 1]), func():
			if Game.awaken(aid):
				Audio.ui("ui_legendary")
			else:
				Audio.ui("ui_error")
			refresh())
		ab.disabled = not data.has("lantern") and Game.region_id() != "brumavale"
