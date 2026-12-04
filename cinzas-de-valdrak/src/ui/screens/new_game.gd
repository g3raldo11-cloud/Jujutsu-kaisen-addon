## Criação de personagem (3.3 e 17.8): 6 classes com modelo girando e a linha de origem, aparência
## (sexo, rosto 8, cabelo 10, pele 8, cicatrizes 6, voz 3), nome, dificuldade e espaço de salvamento.
class_name NewGameScreen
extends UIScreen

const ORDER := ["warrior", "mage", "archer", "rogue", "cleric", "necromancer"]

var class_id := "warrior"
var app := Appearance.defaults()
var difficulty := "bearer"
var one_ember := false
var slot := 0
var preview: Widgets.ModelPreview
var info: VBoxContainer
var name_edit: LineEdit
var class_btns := {}
var app_labels := {}


func build() -> void:
	slot = maxi(SaveSys.first_free_slot(), 0)
	var c := window(T.t("newgame.title"), 620, 330)
	var row := UI.hbox(c, 8)
	UI.grow(row, true, true)
	# coluna da esquerda: classes e aparência
	var left := UI.vbox(row, 2)
	left.custom_minimum_size.x = 128
	UI.label(left, T.t("newgame.class"), UI.SMALL, UI.TEXT2, "small")
	# duas colunas de classes: a tela inteira cabe na janela de 640 × 360
	var cgrid := UI.grid(left, 2, 2)
	for cid in ORDER:
		var cd: Dictionary = DB.classes.get(cid, {})
		var b := UI.button(cgrid, T.field("class", cd, "name"), func(): _pick(cid))
		UI.grow(b)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", Color(str(cd.get("color", "#E8DFCF"))).lightened(0.35))
		class_btns[cid] = b
	UI.hsep(left)
	UI.label(left, T.t("newgame.appearance"), UI.SMALL, UI.TEXT2, "small")
	var sx := UI.hbox(left, 2)
	UI.grow(UI.label(sx, T.t("newgame.sex"), UI.SMALL, UI.TEXT, "small"))
	var sb := UI.button(sx, "", Callable(), UI.SMALL)
	sb.pressed.connect(func():
		app["sex"] = "f" if app["sex"] == "m" else "m"
		sb.text = T.t("newgame.sex_" + str(app["sex"]))
		_update_model())
	sb.text = T.t("newgame.sex_" + str(app["sex"]))
	sb.custom_minimum_size.x = 58
	for k in ["face", "hair", "skin", "scars", "voice"]:
		var h := UI.hbox(left, 2)
		UI.grow(UI.label(h, T.t("newgame." + k), UI.SMALL, UI.TEXT, "small"))
		UI.button(h, "<", func(): _step(k, -1), UI.SMALL)
		var l := UI.label(h, "", UI.SMALL, UI.EMBER, "small")
		l.custom_minimum_size.x = 18
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		app_labels[k] = l
		UI.button(h, ">", func(): _step(k, 1), UI.SMALL)
	UI.button(left, T.t("newgame.random"), func():
		app = Appearance.randomize_app()
		sb.text = T.t("newgame.sex_" + str(app["sex"]))
		_update_model(), UI.SMALL)
	# centro: modelo
	var mid := UI.vbox(row, 2)
	preview = Widgets.ModelPreview.new(112, 176)
	mid.add_child(preview)
	var hint := UI.label(mid, T.t("newgame.drag"), UI.SMALL, UI.DIM, "small")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# direita: detalhes da classe
	var sc := UI.scroll(row, Vector2(0, 236))
	UI.grow(sc, true, true)
	info = UI.vbox(sc, 3)
	UI.grow(info)
	UI.hsep(c)
	# linha de baixo
	var bot := UI.hbox(c, 5)
	UI.label(bot, T.t("newgame.name"), UI.SMALL, UI.TEXT2, "small")
	name_edit = LineEdit.new()
	name_edit.text = T.t("newgame.default_name")
	name_edit.max_length = 18
	name_edit.custom_minimum_size = Vector2(96, 0)
	bot.add_child(name_edit)
	UI.label(bot, T.t("newgame.difficulty"), UI.SMALL, UI.TEXT2, "small")
	var diffs: Array = []
	for d in ["pilgrim", "bearer", "martyr"]:
		diffs.append([str(DB.cfg("difficulty.%s.name" % d, d)), d])
	var dop := UI.option(bot, diffs, difficulty, func(v): difficulty = str(v); _update_info())
	dop.tooltip_text = T.t("newgame.difficulty_tip")
	if SaveSys.one_ember_unlocked():
		var ck := UI.check(bot, T.t("newgame.one_ember"), false, func(v: bool): one_ember = v)
		ck.tooltip_text = T.t("newgame.one_ember_tip")
	UI.label(bot, T.t("newgame.slot"), UI.SMALL, UI.TEXT2, "small")
	var slots: Array = []
	for s in range(int(DB.cfg("save.slots", 3))):
		var sm := SaveSys.slot_summary(s)
		if sm.is_empty():
			slots.append([T.t("save.slot_empty", [s + 1]), s])
		else:
			slots.append([T.t("save.slot_used", [s + 1, str(sm["meta"].get("name", "")), int(sm["meta"].get("level", 1))]), s])
	UI.option(bot, slots, slot, func(v): slot = int(v))
	UI.grow(UI.spacer(bot))
	UI.button(bot, T.t("ui.back"), close)
	var go := UI.button(bot, T.t("newgame.start"), _start)
	go.add_theme_color_override("font_color", UI.EMBER)
	_pick(class_id)


func _pick(cid: String) -> void:
	class_id = cid
	for k in class_btns.keys():
		var b: Button = class_btns[k]
		b.text = ("> " if k == cid else "") + T.field("class", DB.classes.get(k, {}), "name")
	_update_model()
	_update_info()


func _step(k: String, d: int) -> void:
	var n := int(Appearance.COUNTS[k])
	app[k] = posmod(int(app.get(k, 0)) + d, n)
	if k == "voice":
		Audio.play("ui_confirm", null, 0.0, Appearance.voice_pitch(app))
	_update_model()


func _update_model() -> void:
	for k in app_labels.keys():
		app_labels[k].text = str(int(app.get(k, 0)) + 1)
	preview.set_desc(Appearance.desc(app, class_id))


func _update_info() -> void:
	UI.clear(info)
	var cd: Dictionary = DB.classes.get(class_id, {})
	var col := Color(str(cd.get("color", "#F2B544"))).lightened(0.3)
	UI.title(info, T.field("class", cd, "name"), 20, col)
	UI.wrap_label(info, T.field("class", cd, "origin"), UI.BODY, UI.EMBER, 270)
	UI.wrap_label(info, T.field("class", cd, "fantasy"), UI.BODY, UI.TEXT2, 270)
	_kv(T.t("newgame.role"), T.field("class", cd, "role"))
	_kv(T.t("newgame.attributes"), T.field("class", cd, "main_attributes"))
	_kv(T.t("newgame.strengths"), T.field("class", cd, "strengths"))
	_kv(T.t("newgame.weaknesses"), T.field("class", cd, "weaknesses"))
	_kv(T.t("newgame.class_difficulty"), T.field("class", cd, "difficulty"))
	var res: Dictionary = cd.get("resource", {})
	if not res.is_empty():
		_kv(T.t("newgame.resource"), str(res.get("name", "")))
	var at: Dictionary = cd.get("start_attributes", {})
	var parts: Array = []
	for a in ["str", "dex", "int", "vit", "end", "lck"]:
		parts.append("%s %d" % [T.t("attr.short." + a), int(at.get(a, 0))])
	UI.wrap_label(info, " · ".join(parts), UI.SMALL, UI.TEXT2, 270)
	UI.hsep(info)
	var dd: Dictionary = DB.cfg("difficulty." + difficulty, {})
	UI.wrap_label(info, T.t("newgame.diff." + difficulty), UI.SMALL, UI.TEXT2, 270)
	if difficulty == "martyr":
		UI.wrap_label(info, T.t("newgame.martyr_lock"), UI.SMALL, UI.BAD, 270)
	if dd.is_empty():
		return


func _kv(k: String, v: String) -> void:
	var l := UI.rich(info, "[color=#A89F92]%s:[/color] %s" % [k, v], 270)
	l.add_theme_font_size_override("normal_font_size", UI.BODY)


func _start() -> void:
	var nm := name_edit.text.strip_edges()
	if nm == "":
		nm = T.t("newgame.default_name")
	var go := func():
		SaveSys.delete_slot(slot)
		Game.main.start_new_game(class_id, nm, difficulty, app.duplicate(), one_ember, slot)
	if not SaveSys.slot_summary(slot).is_empty():
		confirm(T.t("newgame.overwrite", [slot + 1]), go)
	else:
		go.call()
