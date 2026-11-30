class_name UITheme
extends RefCounted
## Estilo da interface (17.1): pergaminho escuro e ferro envelhecido, bordas
## desgastadas e cantos rebitados. Títulos em Cinzel, texto em Alegreya (≥ 18 px a 1080p).
##
## Estilo retrô: fontes em pixel art (SIL OFL) — Jersey 10/15/20 no texto e
## Jacquard 24 (gótica em pixel) nos títulos —, cantos retos, bordas grossas e
## sombras duras. Uma fonte em pixel só fica nítida quando cada pixel do desenho
## vira um número inteiro de pixels da tela; por isso o tamanho é escolhido a
## partir da escala real da janela (ver _pick) e recalculado quando ela muda.

const FONT_TEXT := preload("res://assets/fonts/Alegreya.ttf")
const FONT_TITLE := preload("res://assets/fonts/Cinzel.ttf")
const FONT_J10 := preload("res://assets/fonts/Jersey10.ttf")
const FONT_J15 := preload("res://assets/fonts/Jersey15.ttf")
const FONT_J20 := preload("res://assets/fonts/Jersey20.ttf")
const FONT_JQ24 := preload("res://assets/fonts/Jacquard24.ttf")

## [fonte, "em" do desenho em pixels, altura das maiúsculas em pixels]
const PIXEL_TEXT := [[FONT_J10, 18.667, 10.0], [FONT_J15, 27.0, 15.0], [FONT_J20, 34.0, 20.0]]
const PIXEL_TITLE := [[FONT_JQ24, 43.0, 25.0]]
## Altura das maiúsculas / tamanho da fonte nas fontes do estilo moderno.
const CAP_TEXT := 0.637
const CAP_TITLE := 0.70
## Palavras que ficam minúsculas nos títulos góticos ("A Brasa se Apaga").
const SMALL_WORDS := ["a", "o", "as", "os", "de", "da", "do", "das", "dos", "e", "se", "em", "no", "na", "à"]

static var _theme: Theme
static var _cache := {}
static var _cache_scale := -1.0
static var _cache_retro := false


static func retro() -> bool:
	return Settings.is_retro()


## Quantos pixels da tela cada unidade da interface ocupa (janela, esticamento e
## escala da interface somados).
static func screen_scale() -> float:
	if DisplayServer.get_name() == "headless":
		return 1.0
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 1.0
	var vis := tree.root.get_visible_rect().size
	if vis.y <= 1.0:
		return 1.0
	return clampf(float(tree.root.size.y) / vis.y, 0.25, 8.0)


static func _pick(size: int, is_title: bool) -> Array:
	var r := retro()
	if not r:
		return [FONT_TITLE if is_title else FONT_TEXT, size]
	var s := screen_scale()
	if absf(s - _cache_scale) > 0.0001 or r != _cache_retro:
		_cache.clear()
		_cache_scale = s
		_cache_retro = r
	var key := size * 2 + (1 if is_title else 0)
	if _cache.has(key):
		return _cache[key]
	# Altura das maiúsculas que o texto teria no estilo moderno, em pixels da tela.
	var target := maxf(float(size) * (CAP_TITLE if is_title else CAP_TEXT) * s, 4.0)
	var tiers: Array = PIXEL_TITLE if is_title and target >= 20.0 else PIXEL_TEXT
	var best_font: Font = tiers[0][0]
	var best_em := float(tiers[0][1])
	var best_err := INF
	for k in [1, 2, 3, 4]:
		for t in tiers:
			var err := absf(log(float(t[2]) * k / target))
			if err < best_err - 0.001:
				best_err = err
				best_font = t[0]
				best_em = float(t[1]) * k
	# O motor desenha a fonte com round(tamanho × escala) pixels por "em".
	var ppem := int(round(best_em))
	var fsz := int(round(float(ppem) / s))
	for d in [0, -1, 1, -2, 2]:
		if int(round(float(fsz + d) * s)) == ppem:
			fsz += d
			break
	var res := [best_font, maxi(fsz, 6)]
	_cache[key] = res
	return res


static func font_for(size: int, is_title := false) -> Font:
	return _pick(size, is_title)[0]


## Tamanho de fonte a usar: igual ao pedido no estilo moderno; no retrô, o
## tamanho em que a fonte em pixel fica nítida na janela atual.
static func fs(size: int, is_title := false) -> int:
	return _pick(size, is_title)[1]


static func text_font() -> Font:
	return font_for(22)


static func title_font() -> Font:
	return font_for(40, true)


## Troca um símbolo que as fontes em pixel não têm.
static func glyph(modern: String, retro_alt: String) -> String:
	return retro_alt if retro() else modern


## Letra gótica em pixel só em caixa alta fica difícil de ler: no retrô os títulos
## em Jacquard passam para "Título Assim". Textos que já têm minúsculas não mudam.
static func tcase(text: String, size := 40) -> String:
	if not retro() or font_for(size, true) != FONT_JQ24 or text != text.to_upper():
		return text
	var words := text.to_lower().split(" ")
	for i in range(words.size()):
		var w := words[i]
		if w.is_empty():
			continue
		if i == 0 or not (w in SMALL_WORDS):
			words[i] = w.substr(0, 1).to_upper() + w.substr(1)
	return " ".join(words)


## Troca o texto de um título guardando o original (para refazer ao mudar o estilo).
static func set_title_text(l: Label, text: String) -> void:
	l.set_meta("ui_title_src", text)
	var m: Array = l.get_meta("ui_font", [40, true])
	l.text = tcase(text, int(m[0]))


## Trecho de BBCode com tamanho (e fonte, no retrô) próprios.
static func bb(text: String, size: int, is_title := false) -> String:
	if not retro():
		return "[font_size=%d]%s[/font_size]" % [size, text]
	return "[font n=%s s=%d]%s[/font]" % [font_for(size, is_title).resource_path, fs(size, is_title), text]


## Aplica fonte e tamanho a um controle e guarda o pedido, para refazer quando a
## janela ou o estilo visual mudarem (ver refresh).
static func apply_font(c: Control, size: int, is_title := false) -> void:
	c.set_meta("ui_font", [size, is_title])
	_apply_one(c)


static func _apply_one(c: Control) -> void:
	var m: Array = c.get_meta("ui_font")
	var f := font_for(int(m[0]), bool(m[1]))
	var s := fs(int(m[0]), bool(m[1]))
	if c is RichTextLabel:
		for k in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
			c.add_theme_font_override(k, f)
		for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
			c.add_theme_font_size_override(k, s)
	else:
		c.add_theme_font_override("font", f)
		c.add_theme_font_size_override("font_size", s)
	if c is Label and c.has_meta("ui_title_src"):
		c.text = tcase(String(c.get_meta("ui_title_src")), int(m[0]))


## Recalcula fontes e o tema (chamado quando a janela muda de tamanho ou o estilo
## visual é trocado).
static func refresh(root: Node) -> void:
	_cache.clear()
	_cache_scale = -1.0
	if _theme:
		_fill(_theme)
	if root:
		_walk(root)


static func _walk(n: Node) -> void:
	if n is Control and n.has_meta("ui_font"):
		_apply_one(n)
	for ch in n.get_children():
		_walk(ch)


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_fill(_theme)
	return _theme


static func _fill(t: Theme) -> void:
	t.default_font = text_font()
	t.default_font_size = fs(22)
	t.set_color("font_color", "Label", Mat.TEXT)
	t.set_color("font_color", "Button", Mat.TEXT)
	t.set_color("font_hover_color", "Button", Color("FFF4DC"))
	t.set_color("font_pressed_color", "Button", Mat.EMBER)
	t.set_color("font_disabled_color", "Button", Color("6E665C"))
	t.set_color("font_focus_color", "Button", Color("FFF4DC"))
	t.set_stylebox("normal", "Button", _box(Color("2E2620"), Color("5C5A57"), 2, 6))
	t.set_stylebox("hover", "Button", _box(Color("3A2F26"), Color("A89F92"), 2, 6))
	t.set_stylebox("pressed", "Button", _box(Color("241D18"), Mat.EMBER, 2, 6))
	t.set_stylebox("disabled", "Button", _box(Color("221C18"), Color("3E3A36"), 2, 6))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), Mat.EMBER.darkened(0.2), 2, 6))
	t.set_stylebox("panel", "Panel", panel_box())
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_color("font_color", "CheckBox", Mat.TEXT)
	t.set_color("font_hover_color", "CheckBox", Color("FFF4DC"))
	t.set_color("font_color", "OptionButton", Mat.TEXT)
	t.set_stylebox("normal", "OptionButton", _box(Color("2E2620"), Color("5C5A57"), 2, 6))
	t.set_stylebox("hover", "OptionButton", _box(Color("3A2F26"), Color("A89F92"), 2, 6))
	t.set_stylebox("pressed", "OptionButton", _box(Color("241D18"), Mat.EMBER, 2, 6))
	var r := retro()
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color("1A1614")
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var cr := 0 if r else 3
	slider_bg.corner_radius_top_left = cr
	slider_bg.corner_radius_top_right = cr
	slider_bg.corner_radius_bottom_left = cr
	slider_bg.corner_radius_bottom_right = cr
	slider_bg.anti_aliasing = not r
	t.set_stylebox("slider", "HSlider", slider_bg)
	var fill := slider_bg.duplicate()
	fill.bg_color = Mat.TORCH.darkened(0.2)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_color("default_color", "RichTextLabel", Mat.TEXT)
	for k in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
		t.set_font(k, "RichTextLabel", text_font())
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		t.set_font_size(k, "RichTextLabel", fs(22))
	t.set_stylebox("panel", "TooltipPanel", _box(Color("1E1916"), Color("5C5A57"), 2, 8))
	t.set_color("font_color", "TooltipLabel", Mat.TEXT)
	t.set_font("font", "TooltipLabel", font_for(19))
	t.set_font_size("font_size", "TooltipLabel", fs(19))
	t.set_stylebox("tab_selected", "TabBar", _box(Color("3A2F26"), Mat.EMBER.darkened(0.3), 2, 6))
	t.set_stylebox("tab_unselected", "TabBar", _box(Color("221C18"), Color("3E3A36"), 2, 6))
	t.set_stylebox("tab_hovered", "TabBar", _box(Color("2E2620"), Color("A89F92"), 2, 6))
	t.set_color("font_selected_color", "TabBar", Color("FFF4DC"))
	t.set_color("font_unselected_color", "TabBar", Mat.TEXT2)
	for type in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", type, _box(Color("3A2F26"), Mat.EMBER.darkened(0.3), 2, 6))
		t.set_stylebox("tab_unselected", type, _box(Color("221C18"), Color("3E3A36"), 2, 6))
		t.set_stylebox("tab_hovered", type, _box(Color("2E2620"), Color("A89F92"), 2, 6))


static func _box(bg: Color, border: Color, bw: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var r := retro()
	if r:
		bw = maxi(bw * 2, 4)  # bordas grossas e cantos retos, sem suavização
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	var cr := 0 if r else 3
	sb.corner_radius_top_left = cr
	sb.corner_radius_top_right = cr
	sb.corner_radius_bottom_left = cr
	sb.corner_radius_bottom_right = cr
	sb.anti_aliasing = not r
	sb.content_margin_left = margin + 6
	sb.content_margin_right = margin + 6
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb


static func panel_box() -> StyleBoxFlat:
	var sb := _box(Color(0.18, 0.15, 0.125, 0.96), Color("5C5A57"), 3, 18)
	if retro():
		# Sombra dura deslocada, como nas janelas de RPG dos anos 90.
		sb.shadow_color = Color(0, 0, 0, 0.75)
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(8, 8)
		# Borda dupla: fio claro por dentro da borda escura.
		sb.border_color = Color("6E665C")
		sb.expand_margin_left = 0
	else:
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 10
	return sb


static func title(text: String, size := 40, color := Mat.TEXT) -> Label:
	var l := Label.new()
	apply_font(l, size, true)
	set_title_text(l, text)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func label(text: String, size := 22, color := Mat.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	apply_font(l, size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, cb: Callable, min_w := 320.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 52)
	apply_font(b, 24)
	b.pressed.connect(func():
		Audio.play("ui_confirm", -4.0, 0.0, "UI")
		cb.call())
	b.mouse_entered.connect(func(): Audio.play("ui_hover", -14.0, 0.0, "UI"))
	return b


## Rebites nos cantos de um painel (desenho decorativo). No retrô são quadrados.
static func draw_rivets(ci: CanvasItem, rect: Rect2, color := Color("5C5A57")) -> void:
	for p in [rect.position + Vector2(10, 10), rect.position + Vector2(rect.size.x - 10, 10), rect.position + Vector2(10, rect.size.y - 10), rect.end - Vector2(10, 10)]:
		if retro():
			ci.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), color)
			ci.draw_rect(Rect2(p - Vector2(4, 4), Vector2(4, 4)), color.lightened(0.3))
		else:
			ci.draw_circle(p, 4.0, color)
			ci.draw_circle(p + Vector2(-1, -1), 1.5, color.lightened(0.3))
