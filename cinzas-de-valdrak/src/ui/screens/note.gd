## Nota ou diário lido (3.11): pergaminho com título, região e texto.
class_name NoteScreen
extends UIScreen


func build() -> void:
	var n: Dictionary = DB.notes.get(str(data.get("id", "")), {})
	var c := window(str(n.get("title", "")), 380, 200, "light")
	var reg: Dictionary = DB.regions.get(str(n.get("region", "")), {})
	UI.label(c, str(reg.get("name", "")), UI.SMALL, UI.TEXT2, "small")
	var sc := UI.scroll(c, Vector2(360, 170))
	UI.grow(sc, true, true)
	var l := UI.wrap_label(sc, str(n.get("text", "")), 12, UI.TEXT, 350)
	l.add_theme_constant_override("line_spacing", 2)
	UI.button(c, T.t("ui.close"), close)
	Audio.ui("ui_page")
