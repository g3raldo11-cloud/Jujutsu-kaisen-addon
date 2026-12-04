## Morte (17.8): a tela escurece, "A BRASA SE APAGA" em fonte de título e depois "Voltar à Lanterna".
## No modo Brasa Única a jornada termina e o salvamento é apagado.
class_name DeathScreen
extends UIScreen

var _t := 0.0
var _bg: ColorRect
var _title: Label
var _sub: Label
var _btns: HBoxContainer


func _init() -> void:
	super()
	can_close = false
	dim_bg = 0.0


func build() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.0, 0.01, 0.0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	var v := UI.vbox(self, 6)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = UI.outlined(UI.title(v, T.t("death.title"), 36, Color("#C83A2A")), 3)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	var forever := bool(Game.state.get("dead_forever", false))
	var txt := T.t("death.one_ember") if forever else ""
	var echo: Dictionary = Game.w().get("ember_echo", {})
	if not forever and not echo.is_empty():
		txt = T.t("death.echo", [T.num(float(echo.get("xp", 0)))])
	_sub = UI.outlined(UI.label(v, txt, UI.BODY, UI.TEXT2))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.modulate.a = 0.0
	UI.spacer(v, 0, 10)
	_btns = UI.hbox(v, 6)
	_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	_btns.modulate.a = 0.0
	if forever:
		UI.button(_btns, T.t("death.to_menu"), func(): Game.main.end_one_ember())
	else:
		var b := UI.button(_btns, T.t("death.respawn"), func(): Game.main.respawn())
		b.custom_minimum_size.x = 140
	Audio.stinger("death")


func _process(delta: float) -> void:
	_t += delta
	if _bg:
		_bg.color.a = clampf(_t / 1.2, 0.0, 0.92)
		_title.modulate.a = clampf((_t - 0.8) / 1.0, 0.0, 1.0)
		_sub.modulate.a = clampf((_t - 1.6) / 0.8, 0.0, 1.0)
		_btns.modulate.a = clampf((_t - 2.2) / 0.6, 0.0, 1.0)
		if _t > 2.2 and not _btns.get_meta("focused", false):
			_btns.set_meta("focused", true)
			if _btns.get_child_count() > 0:
				(_btns.get_child(0) as Button).grab_focus()
