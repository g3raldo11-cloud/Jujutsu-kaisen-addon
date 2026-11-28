class_name TemaPixel
## Tema visual da interface (estilo hotel em pixel). O arquivo assets/tema.tres
## é gerado a partir daqui por ferramentas/gerar_tema.gd e usado como tema do projeto.

const ESCURO := Color("1a1026")


static func estilo(fundo: Color, borda: Color, raio := 3, larg_borda := 2, margem := Vector4(8, 5, 8, 5)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(larg_borda)
	s.set_corner_radius_all(raio)
	s.corner_detail = 2
	s.anti_aliasing = false
	s.content_margin_left = margem.x
	s.content_margin_top = margem.y
	s.content_margin_right = margem.z
	s.content_margin_bottom = margem.w
	return s


static func criar() -> Theme:
	var tema := Theme.new()
	tema.default_font = load("res://assets/fontes/pixel.fnt")
	tema.default_font_size = 12
	tema.set_stylebox("normal", "Button", estilo(Color("efeae0"), ESCURO))
	tema.set_stylebox("hover", "Button", estilo(Color("fff4d2"), ESCURO))
	tema.set_stylebox("pressed", "Button", estilo(Color("d6cdbb"), ESCURO))
	tema.set_stylebox("disabled", "Button", estilo(Color("a9a49c"), Color("4a4458")))
	tema.set_stylebox("focus", "Button", estilo(Color(0, 0, 0, 0), Color("ffb84a"), 3, 1))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		tema.set_color(c, "Button", ESCURO)
	tema.set_color("font_disabled_color", "Button", Color("4a4458"))
	tema.set_stylebox("panel", "PanelContainer", estilo(Color("f3efe6"), ESCURO, 4, 2))
	tema.set_stylebox("panel", "Panel", estilo(Color("f3efe6"), ESCURO, 4, 2))
	tema.set_stylebox("normal", "LineEdit", estilo(Color("ffffff"), ESCURO, 3, 2, Vector4(6, 4, 6, 4)))
	tema.set_stylebox("focus", "LineEdit", estilo(Color(0, 0, 0, 0), Color("3a8fd8"), 3, 2, Vector4(6, 4, 6, 4)))
	tema.set_stylebox("read_only", "LineEdit", estilo(Color("e6e0d2"), ESCURO, 3, 2, Vector4(6, 4, 6, 4)))
	tema.set_color("font_color", "LineEdit", ESCURO)
	tema.set_color("caret_color", "LineEdit", ESCURO)
	tema.set_color("font_placeholder_color", "LineEdit", Color("8a8494"))
	tema.set_color("font_selected_color", "LineEdit", Color("ffffff"))
	tema.set_color("selection_color", "LineEdit", Color("3a8fd8"))
	tema.set_color("font_color", "Label", ESCURO)
	tema.set_constant("line_spacing", "Label", 1)
	tema.set_stylebox("panel", "TooltipPanel", estilo(Color("fff8e0"), ESCURO, 3, 1, Vector4(6, 3, 6, 3)))
	tema.set_color("font_color", "TooltipLabel", ESCURO)
	var barra := StyleBoxFlat.new()
	barra.bg_color = Color("2a2440")
	tema.set_stylebox("scroll", "VScrollBar", barra)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("c9a44a")
	tema.set_stylebox("grabber", "VScrollBar", grab)
	tema.set_stylebox("grabber_highlight", "VScrollBar", grab)
	tema.set_stylebox("grabber_pressed", "VScrollBar", grab)
	return tema
