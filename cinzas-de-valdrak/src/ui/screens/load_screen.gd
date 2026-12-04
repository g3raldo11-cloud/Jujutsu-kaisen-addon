## Carregar (19.1): 3 espaços de personagem, cada um com 1 salvamento automático e 3 manuais,
## com miniatura, nome, classe, nível, região, tempo de jogo e data.
class_name LoadScreen
extends UIScreen

var list: VBoxContainer


func build() -> void:
	var c := window(T.t("load.title"), 500, 300)
	var sc := UI.scroll(c, Vector2(480, 260))
	UI.grow(sc, true, true)
	list = UI.vbox(sc, 4)
	UI.grow(list)
	refresh()


func refresh() -> void:
	if list == null:
		return
	UI.clear(list)
	var any := false
	for s in range(int(DB.cfg("save.slots", 3))):
		var p := UI.panel(list, "dark", 5)
		var v := UI.vbox(p, 3)
		var head := UI.hbox(v, 4)
		var sm := SaveSys.slot_summary(s)
		UI.grow(UI.label(head, T.t("save.slot", [s + 1]), UI.BODY, UI.EMBER, "bold"))
		if sm.is_empty():
			UI.label(v, T.t("save.empty"), UI.SMALL, UI.DIM, "small")
			continue
		any = true
		UI.button(head, T.t("load.delete_slot"), func(): confirm(T.t("load.delete_confirm", [s + 1]), func():
			SaveSys.delete_slot(s)
			refresh()), UI.SMALL)
		var row := UI.hbox(v, 4)
		for e in SaveSys.list_slot(s):
			var m: Dictionary = e["meta"]
			if m.is_empty():
				continue
			row.add_child(entry(s, str(e["kind"]), m, func(): _load(s, str(e["kind"]))))
	if not any:
		UI.label(list, T.t("load.none"), UI.BODY, UI.TEXT2)


## Cartão de um salvamento (usado também pela tela de salvar).
static func entry(s: int, kind: String, m: Dictionary, cb: Callable, btn_text: String = "") -> Control:
	var box := UI.panel(null, "light", 3)
	box.custom_minimum_size = Vector2(112, 0)
	var v := UI.vbox(box, 1)
	var th := SaveSys.thumb(s, kind)
	if th:
		var tr := TextureRect.new()
		tr.texture = th
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(104, 50)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		v.add_child(tr)
	else:
		UI.rect(v, UI.PARCH_DARK, Vector2(104, 50))
	UI.label(v, T.t("save.kind." + kind), UI.SMALL, UI.EMBER, "small")
	if not m.is_empty():
		var cls: Dictionary = DB.classes.get(str(m.get("class_id", "")), {})
		UI.label(v, "%s · %s %d" % [str(m.get("name", "")), T.field("class", cls, "name"), int(m.get("level", 1))], UI.SMALL, UI.TEXT)
		var reg: Dictionary = DB.regions.get(str(m.get("region", "")), {})
		UI.label(v, str(reg.get("name", m.get("region", ""))), UI.SMALL, UI.TEXT2)
		var extra := PauseScreen._time(float(m.get("playtime", 0.0)))
		if int(m.get("ng_plus", 0)) > 0:
			extra += " · NG+%d" % int(m["ng_plus"])
		if bool(m.get("hardcore", false)):
			extra += " · " + T.t("save.one_ember")
		UI.label(v, extra, UI.SMALL, UI.TEXT2)
		UI.label(v, str(m.get("date", "")).replace("T", " ").substr(0, 16), UI.SMALL, UI.DIM)
	else:
		UI.label(v, T.t("save.empty"), UI.SMALL, UI.DIM)
	UI.button(v, btn_text if btn_text != "" else T.t("load.load"), cb, UI.SMALL)
	return box


func _load(s: int, kind: String) -> void:
	if Game.in_game:
		confirm(T.t("load.confirm_ingame"), func(): Game.main.load_game(s, kind))
	else:
		Game.main.load_game(s, kind)
