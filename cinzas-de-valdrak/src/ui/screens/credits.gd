## Créditos: texto rolando devagar sobre o fundo da Lanterna.
class_name CreditsScreen
extends UIScreen

var _scroll: ScrollContainer
var _t := 0.0


func _init() -> void:
	super()
	dim_bg = 0.85


func build() -> void:
	var c := window(T.t("menu.credits"), 360, 300, "dark")
	_scroll = UI.scroll(c, Vector2(340, 260))
	UI.grow(_scroll, true, true)
	var v := UI.vbox(_scroll, 6)
	UI.grow(v)
	UI.spacer(v, 0, 120)
	for block in str(T.t("credits.text")).split("\n\n"):
		var lines := block.split("\n")
		var t := UI.title(v, lines[0], 16)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for i in range(1, lines.size()):
			var l := UI.wrap_label(v, lines[i], UI.BODY, UI.TEXT2, 320)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.spacer(v, 0, 140)
	var b := UI.button(c, T.t("ui.back"), close)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _process(delta: float) -> void:
	if _scroll:
		_t += delta * 14.0
		_scroll.scroll_vertical = int(_t)
