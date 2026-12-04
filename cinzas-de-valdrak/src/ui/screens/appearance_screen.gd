## Tenda de Dona Ilsa (10.12 e 3.3): aparência do Portador (sexo do modelo, rosto, cabelo, pele,
## cicatrizes e voz), esconder capuz e capa, aparência de peças (usar o visual de outra peça já
## coletada do mesmo espaço, 50 moedas por peça) e tinturas aprendidas em 2 canais (principal e
## detalhe). O resultado aparece no modelo girando, no inventário e nos braços em primeira pessoa.
class_name AppearanceScreen
extends UIScreen

const PIECES := ["head", "chest", "hands", "legs", "feet", "cape"]

var app: Dictionary = {}
var preview: Widgets.ModelPreview
var right: VBoxContainer
var app_labels := {}
var sex_btn: Button
var piece := "chest"
var channel := "dye"
var msg := ""


func build() -> void:
	app = Appearance.defaults()
	app.merge(Game.state["player"].get("appearance", {}), true)
	var c := window(T.t("appearance.title"), 604, 322)
	var row := UI.hbox(c, 8)
	UI.grow(row, true, true)
	# esquerda: corpo
	var left := UI.vbox(row, 2)
	left.custom_minimum_size.x = 150
	UI.label(left, T.t("appearance.body"), UI.SMALL, UI.EMBER, "small")
	var sx := UI.hbox(left, 2)
	UI.grow(UI.label(sx, T.t("newgame.sex"), UI.SMALL, UI.TEXT, "small"))
	sex_btn = UI.button(sx, "", func():
		app["sex"] = "f" if str(app["sex"]) == "m" else "m"
		_apply_body(), UI.SMALL)
	sex_btn.custom_minimum_size.x = 58
	for k in ["face", "hair", "skin", "scars", "voice"]:
		var kk: String = k
		var h := UI.hbox(left, 2)
		UI.grow(UI.label(h, T.t("newgame." + kk), UI.SMALL, UI.TEXT, "small"))
		UI.button(h, "<", func(): _step(kk, -1), UI.SMALL)
		var l := UI.label(h, "", UI.SMALL, UI.EMBER, "small")
		l.custom_minimum_size.x = 18
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		app_labels[kk] = l
		UI.button(h, ">", func(): _step(kk, 1), UI.SMALL)
	UI.check(left, T.t("appearance.hide_hood"), bool(app.get("hide_hood", false)), func(v: bool):
		app["hide_hood"] = v
		_apply_body())
	UI.check(left, T.t("appearance.hide_cape"), bool(app.get("hide_cape", false)), func(v: bool):
		app["hide_cape"] = v
		_apply_body())
	UI.wrap_label(left, T.t("appearance.body_free"), UI.SMALL, UI.DIM, 146)
	# centro: modelo
	var mid := UI.vbox(row, 2)
	preview = Widgets.ModelPreview.new(112, 176)
	mid.add_child(preview)
	var hint := UI.label(mid, T.t("newgame.drag"), UI.SMALL, UI.DIM, "small")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# direita: peças, aparência e tinturas
	var rs := UI.scroll(row, Vector2(0, 270))
	UI.grow(rs, true, true)
	right = UI.vbox(rs, 3)
	UI.grow(right)
	_apply_body()


func _step(k: String, d: int) -> void:
	var n := int(Appearance.COUNTS[k])
	app[k] = posmod(int(app.get(k, 0)) + d, n)
	if k == "voice":
		Audio.play("ui_confirm", null, 0.0, Appearance.voice_pitch(app))
	_apply_body()


func _apply_body() -> void:
	Game.state["player"]["appearance"] = app.duplicate()
	sex_btn.text = T.t("newgame.sex_" + str(app["sex"]))
	for k in app_labels.keys():
		(app_labels[k] as Label).text = str(int(app.get(k, 0)) + 1)
	refresh()


func refresh() -> void:
	if right == null:
		return
	preview.set_desc(Appearance.desc(app, str(Game.state["player"]["class_id"]), Appearance.gear_dyes()))
	UI.clear(right)
	if msg != "":
		UI.wrap_label(right, msg, UI.SMALL, UI.TEXT2, 300)
	var pr := UI.hbox(right, 2)
	for p in PIECES:
		var pp: String = p
		var it := Game.inv.equipped(pp)
		var b := UI.button(pr, T.t("slot." + pp), func():
			piece = pp
			msg = ""
			refresh(), UI.SMALL)
		b.disabled = it.is_empty()
		b.add_theme_color_override("font_color", UI.EMBER if pp == piece else UI.TEXT)
	var cur := Game.inv.equipped(piece)
	if cur.is_empty():
		for p in PIECES:
			if not Game.inv.equipped(str(p)).is_empty():
				piece = str(p)
				cur = Game.inv.equipped(piece)
				break
	if cur.is_empty():
		UI.wrap_label(right, T.t("appearance.no_gear"), UI.BODY, UI.DIM, 300)
		return
	var nl := UI.label(right, ItemGen.display_name(cur), UI.BODY + 1, ItemGen.rarity_color(str(cur.get("rarity", "common"))))
	nl.add_theme_font_override("font", UI.font("bold"))
	_looks(cur)
	UI.hsep(right)
	_dyes(cur)


## Aparência da peça: o visual de outra peça do mesmo espaço já coletada (mochila ou baú).
func _looks(cur: Dictionary) -> void:
	UI.label(right, T.t("appearance.look"), UI.SMALL, UI.EMBER, "small")
	var cost := int(DB.cfg("appearance.look_cost", 50))
	if cur.has("look"):
		var h := UI.hbox(right, 4)
		UI.grow(UI.label(h, T.t("appearance.look_current", [str(cur.get("look_name", cur["look"]))]), UI.SMALL, UI.TEXT, "small"))
		UI.button(h, T.t("appearance.restore"), func():
			cur.erase("look")
			cur.erase("look_name")
			Events.equipment_changed.emit()
			refresh(), UI.SMALL)
	var seen := {}
	var options: Array = []
	for x in Game.inv.s["backpack"] + Game.inv.s.get("stash", []):
		var it: Dictionary = x
		if not it.has("tier") or str(it.get("kind", "")) != str(cur.get("kind", "")) or str(it.get("slot", "")) != str(cur.get("slot", "")):
			continue
		var key := "%s|%s" % [str(it.get("type", "")), str(it.get("set", ""))]
		if seen.has(key) or str(it.get("type", "")) == str(cur.get("look", cur.get("type", ""))):
			continue
		seen[key] = true
		options.append(it)
	if options.is_empty():
		UI.wrap_label(right, T.t("appearance.no_looks"), UI.SMALL, UI.DIM, 300)
		return
	for x in options:
		var src: Dictionary = x
		var b := UI.button(right, T.t("appearance.use_look", [ItemGen.base_name(src), cost]), func():
			if Game.inv.gold() < cost:
				Audio.ui("ui_error")
				msg = T.t("shop.no_gold")
			else:
				Game.inv.add_gold(-cost)
				cur["look"] = str(src.get("type", ""))
				cur["look_name"] = ItemGen.base_name(src)
				Audio.play("craft_sew")
				msg = T.t("appearance.look_applied")
				Events.equipment_changed.emit()
			refresh(), UI.SMALL)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UI.item_icon(src)
		b.add_theme_constant_override("icon_max_width", 12)


## Tinturas aprendidas (10.12): 2 canais por peça.
func _dyes(cur: Dictionary) -> void:
	var ch := UI.hbox(right, 3)
	UI.label(ch, T.t("appearance.dyes"), UI.SMALL, UI.EMBER, "small")
	UI.grow(UI.spacer(ch))
	for c in ["dye", "dye2"]:
		var cc: String = c
		var b := UI.button(ch, T.t("appearance.channel." + cc), func():
			channel = cc
			refresh(), UI.SMALL)
		b.add_theme_color_override("font_color", UI.EMBER if cc == channel else UI.TEXT2)
	var known: Dictionary = Game.state.get("dyes", {})
	if known.is_empty():
		UI.wrap_label(right, T.t("appearance.no_dyes"), UI.SMALL, UI.DIM, 300)
		return
	var g := UI.grid(right, 8, 3)
	for col in known.keys():
		var cs := str(col)
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(18, 18)
		sw.focus_mode = Control.FOCUS_ALL
		var selected: bool = str(cur.get(channel, "")) == cs
		sw.add_theme_stylebox_override("normal", UI.flat(Color(cs), UI.EMBER if selected else UI.OUTLINE, 2 if selected else 1, 0))
		sw.add_theme_stylebox_override("hover", UI.flat(Color(cs).lightened(0.15), UI.EMBER, 1, 0))
		sw.add_theme_stylebox_override("pressed", UI.flat(Color(cs), UI.EMBER, 2, 0))
		sw.add_theme_stylebox_override("focus", UI.flat(Color(0, 0, 0, 0), UI.EMBER, 1, 0))
		sw.tooltip_text = DB.item_name(str(known[col]))
		sw.pressed.connect(func():
			cur[channel] = cs
			Audio.play("craft_sew")
			msg = T.t("appearance.dyed", [DB.item_name(str(known[col]))])
			Events.equipment_changed.emit()
			refresh())
		g.add_child(sw)
	if cur.has(channel):
		UI.button(right, T.t("appearance.remove_dye"), func():
			cur.erase(channel)
			Events.equipment_changed.emit()
			refresh(), UI.SMALL)
	UI.wrap_label(right, T.t("appearance.dye_help"), UI.SMALL, UI.DIM, 300)
