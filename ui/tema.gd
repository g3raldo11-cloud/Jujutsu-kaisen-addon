class_name Tema
extends RefCounted
## Identidade visual (bíblia 17): rosa-morango, creme e caramelo; fonte pixel Pixel Operator.

const ROSA := Color("e8506e")
const ROSA_CLARO := Color("f6a3b5")
const CREME := Color("fff4e0")
const CARAMELO := Color("c68642")
const MARROM := Color("4a2c21")

static var fonte: Font
static var fonte_negrito: Font
static var fonte_pequena: Font


static func _fonte(caminho: String) -> Font:
	var f := load(caminho) as FontFile
	if f == null:
		return ThemeDB.fallback_font
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	return f


static func carregar_fontes() -> void:
	if fonte != null:
		return
	fonte = _fonte("res://assets/fontes/PixelOperator.ttf")
	fonte_negrito = _fonte("res://assets/fontes/PixelOperator-Bold.ttf")
	fonte_pequena = _fonte("res://assets/fontes/PixelOperator8.ttf")


static func caixa(fundo: Color, borda: Color, raio := 6, borda_px := 2, margem := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(borda_px)
	s.set_corner_radius_all(raio)
	s.set_content_margin_all(margem)
	s.anti_aliasing = false
	return s


static func criar() -> Theme:
	carregar_fontes()
	var t := Theme.new()
	t.default_font = fonte
	t.default_font_size = 16
	t.set_color("font_color", "Label", MARROM)
	t.set_color("default_color", "RichTextLabel", MARROM)
	t.set_font("normal_font", "RichTextLabel", fonte)
	t.set_font("bold_font", "RichTextLabel", fonte_negrito)
	for estado in ["normal", "hover", "pressed", "disabled", "focus"]:
		var cor := ROSA
		match estado:
			"hover":
				cor = ROSA_CLARO
			"pressed":
				cor = CARAMELO
			"disabled":
				cor = Color(0.75, 0.68, 0.66)
		var sb := caixa(cor, MARROM, 4, 2, 4)
		if estado == "focus":
			sb = caixa(Color(0, 0, 0, 0), CREME, 4, 1, 4)
		t.set_stylebox(estado, "Button", sb)
	for chave in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(chave, "Button", CREME)
	t.set_color("font_disabled_color", "Button", Color(0.95, 0.92, 0.9))
	t.set_stylebox("panel", "Panel", caixa(Color(CREME, 0.97), CARAMELO, 6, 2, 8))
	t.set_stylebox("panel", "PanelContainer", caixa(Color(CREME, 0.97), CARAMELO, 6, 2, 8))
	t.set_stylebox("normal", "LineEdit", caixa(Color.WHITE, CARAMELO, 3, 1, 3))
	t.set_color("font_color", "LineEdit", MARROM)
	t.set_color("font_color", "CheckBox", MARROM)
	t.set_color("font_hover_color", "CheckBox", ROSA)
	t.set_color("font_pressed_color", "CheckBox", MARROM)
	return t


## Label com a fonte pixel no tamanho certo (16 normal, 8 pequena, 32 título).
static func rotulo(texto: String, tamanho := 16, cor := MARROM, negrito := false) -> Label:
	carregar_fontes()
	var l := Label.new()
	l.text = texto
	var f := fonte_negrito if negrito else fonte
	if tamanho <= 8:
		f = fonte_pequena
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	return l


static func botao(texto: String, tamanho := 16) -> Button:
	carregar_fontes()
	var b := Button.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", tamanho)
	if tamanho <= 8:
		b.add_theme_font_override("font", fonte_pequena)
	b.focus_mode = Control.FOCUS_NONE
	return b
