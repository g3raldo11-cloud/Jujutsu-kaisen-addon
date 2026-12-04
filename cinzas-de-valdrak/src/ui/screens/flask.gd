## Frasco Vigilante (12.2) no Altar de Osvin: +1 carga com Lasca de Lanterna (até 8) e +potência com
## Cinzas Sagradas (até 5 melhorias).
class_name FlaskScreen
extends UIScreen

var box: VBoxContainer


func build() -> void:
	var c := window(T.t("flask.title"), 380, 210)
	box = UI.vbox(c, 4)
	UI.grow(box, true, true)
	refresh()


func refresh() -> void:
	if box == null:
		return
	UI.clear(box)
	CraftScreen.flask_panel(box, refresh, 360.0)
