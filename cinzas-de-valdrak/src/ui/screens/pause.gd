## Pausa (17.8): Continuar, Opções, Controles, Diário, Conquistas, Salvar e Sair.
class_name PauseScreen
extends UIScreen


func build() -> void:
	var c := window(T.t("pause.title"), 170, 150)
	var reg: Dictionary = DB.regions.get(Game.region_id(), {})
	UI.label(c, str(reg.get("name", "")), UI.BODY, UI.EMBER)
	UI.label(c, T.t("pause.info", [Game.state["player"]["name"], Game.level(), _time(float(Game.state.get("playtime", 0.0)))]), UI.SMALL, UI.TEXT2, "small")
	UI.hsep(c)
	_b(c, T.t("pause.resume"), close)
	_b(c, T.t("pause.options"), func(): mgr.open("options"))
	_b(c, T.t("pause.controls"), func(): mgr.open("options", {"tab": "controls"}))
	_b(c, T.t("pause.journal"), func(): mgr.replace(self, "journal"))
	_b(c, T.t("menu.achievements"), func(): mgr.open("achievements"))
	var sv := _b(c, T.t("pause.save"), _save)
	if Game.player and Game.player.in_combat():
		sv.disabled = true
		sv.tooltip_text = T.t("save.no_combat")
	if bool(Game.state.get("one_ember", 0)):
		sv.tooltip_text = T.t("pause.one_ember_save")
	_b(c, T.t("pause.load"), func(): mgr.open("load"))
	_b(c, T.t("pause.quit_menu"), func(): confirm(T.t("pause.quit_confirm"), func(): Game.main.quit_to_menu()))
	_b(c, T.t("pause.quit_game"), func(): confirm(T.t("pause.quit_game_confirm"), func(): Game.main.quit_game()))


func _b(parent: Node, text: String, cb: Callable) -> Button:
	var b := UI.button(parent, text, cb)
	b.custom_minimum_size.x = 150
	return b


func _save() -> void:
	mgr.open("save")


static func _time(s: float) -> String:
	var h := int(s / 3600.0)
	var m := int(fmod(s, 3600.0) / 60.0)
	return "%dh%02d" % [h, m]
