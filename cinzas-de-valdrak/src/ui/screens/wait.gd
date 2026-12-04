## Esperar (3.x): passar o tempo em blocos de 1 hora (numa Lanterna ou com o Mestre Hal).
class_name WaitScreen
extends UIScreen

var hours := 1
var hl: Label
var tl: Label


func build() -> void:
	var c := window(T.t("wait.title"), 240, 110)
	tl = UI.label(c, "", UI.BODY, UI.TEXT2)
	var h := UI.hbox(c, 4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.button(h, "-", func():
		hours = maxi(1, hours - 1)
		_upd())
	hl = UI.label(h, "", 14, UI.EMBER)
	hl.custom_minimum_size.x = 80
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.button(h, "+", func():
		hours = mini(24, hours + 1)
		_upd())
	var q := UI.hbox(c, 4)
	q.alignment = BoxContainer.ALIGNMENT_CENTER
	for pr in [["wait.until_dawn", 6.0], ["wait.until_noon", 12.0], ["wait.until_dusk", 18.0], ["wait.until_night", 22.0]]:
		UI.button(q, T.t(str(pr[0])), func():
			hours = int(ceil(fposmod(float(pr[1]) - Game.time_of_day(), 24.0)))
			hours = clampi(hours, 1, 24)
			_upd(), UI.SMALL)
	var b := UI.button(c, T.t("wait.do"), _wait)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_upd()


func _upd() -> void:
	tl.text = T.t("wait.now", [MapScreen._clock(Game.time_of_day()), int(Game.w().get("day", 1))])
	hl.text = T.t("wait.hours", [hours])


func _wait() -> void:
	if Game.player and Game.player.in_combat():
		Events.notify.emit(T.t("world.rest_combat"), "bad")
		return
	if Game.main and Game.main.has_method("fade"):
		Game.main.fade(0.8)
	Game.wait_hours(float(hours))
	if Game.world and Game.world.has_method("respawn_enemies") and hours >= 6:
		pass
	Events.notify.emit(T.t("wait.done", [hours]), "info")
	Audio.ui("ui_page")
	_upd()
