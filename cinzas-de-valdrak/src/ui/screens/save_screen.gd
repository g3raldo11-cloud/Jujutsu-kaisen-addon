## Salvar (19.1): 3 salvamentos manuais no espaço do personagem atual (fora de combate).
class_name SaveScreen
extends UIScreen

var row: HBoxContainer


func build() -> void:
	var c := window(T.t("save.title"), 480, 140)
	if Game.player and Game.player.in_combat():
		UI.label(c, T.t("save.no_combat"), UI.BODY, UI.BAD)
		return
	if bool(Game.state.get("one_ember", 0)):
		UI.wrap_label(c, T.t("save.one_ember_only_auto"), UI.BODY, UI.TEXT2, 460)
		return
	UI.label(c, T.t("save.slot", [SaveSys.slot + 1]), UI.BODY, UI.EMBER)
	row = UI.hbox(c, 4)
	refresh()


func refresh() -> void:
	if row == null:
		return
	UI.clear(row)
	for e in SaveSys.list_slot(SaveSys.slot):
		var kind := str(e["kind"])
		var m: Dictionary = e["meta"]
		if kind == "auto":
			row.add_child(LoadScreen.entry(SaveSys.slot, kind, m, func(): pass, T.t("save.auto_only")))
			continue
		row.add_child(LoadScreen.entry(SaveSys.slot, kind, m, func(): _save(kind, not m.is_empty()), T.t("save.here")))


func _save(kind: String, exists: bool) -> void:
	var go := func():
		if SaveSys.save(kind):
			Audio.ui("ui_confirm")
		refresh()
	if exists:
		confirm(T.t("save.overwrite"), go)
	else:
		go.call()
