## Conquistas (20.4): lista de todas, com as liberadas acesas (e a data) e as bloqueadas apagadas.
## Abre pelo menu principal e pela pausa; o progresso vale para o perfil inteiro.
class_name AchievementsScreen
extends UIScreen


func _init() -> void:
	super()
	dim_bg = 0.8


func build() -> void:
	var c := window(T.t("ach.title"), 420, 300, "dark")
	var all: Array = Achievements.list()
	UI.label(c, T.t("ach.count", [Achievements.unlocked_count(), all.size()]), UI.SMALL, UI.TEXT2, "small")
	if Achievements.disabled():
		UI.label(c, T.t("ach.disabled"), UI.SMALL, UI.BAD, "small")
	var sc := UI.scroll(c, Vector2(400, 240))
	UI.grow(sc, true, true)
	var v := UI.vbox(sc, 2)
	UI.grow(v)
	for a in all:
		var aid := str(a.get("id", ""))
		var got := Achievements.is_unlocked(aid)
		var p := UI.panel(v, "light" if got else "panel", 4)
		UI.grow(p)
		var row := UI.vbox(p, 0)
		var head := UI.hbox(row, 4)
		UI.label(head, ("◆ " if got else "◇ ") + str(a.get("name", aid)), UI.BODY, UI.EMBER if got else UI.DIM)
		UI.grow(UI.spacer(head))
		var when := str(Achievements.data["unlocked"].get(aid, ""))
		UI.label(head, when.substr(0, 10) if got else T.t("ach.locked"), UI.SMALL, UI.TEXT2 if got else UI.DIM, "small")
		UI.wrap_label(row, str(a.get("desc", "")), UI.SMALL, UI.TEXT if got else UI.DIM, 380)
	var b := UI.button(c, T.t("ui.back"), close)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
