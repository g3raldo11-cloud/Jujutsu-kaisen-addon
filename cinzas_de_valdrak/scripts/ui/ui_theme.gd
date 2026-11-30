class_name UITheme
extends RefCounted
## Estilo da interface (17.1): pergaminho escuro e ferro envelhecido, bordas
## desgastadas e cantos rebitados. Títulos em Cinzel, texto em Alegreya (≥ 18 px a 1080p).

const FONT_TEXT := preload("res://assets/fonts/Alegreya.ttf")
const FONT_TITLE := preload("res://assets/fonts/Cinzel.ttf")

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = FONT_TEXT
	t.default_font_size = 22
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
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color("1A1614")
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	slider_bg.corner_radius_top_left = 3
	slider_bg.corner_radius_top_right = 3
	slider_bg.corner_radius_bottom_left = 3
	slider_bg.corner_radius_bottom_right = 3
	t.set_stylebox("slider", "HSlider", slider_bg)
	var fill := slider_bg.duplicate()
	fill.bg_color = Mat.TORCH.darkened(0.2)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_color("default_color", "RichTextLabel", Mat.TEXT)
	t.set_font("normal_font", "RichTextLabel", FONT_TEXT)
	t.set_font_size("normal_font_size", "RichTextLabel", 22)
	t.set_stylebox("panel", "TooltipPanel", _box(Color("1E1916"), Color("5C5A57"), 2, 8))
	t.set_color("font_color", "TooltipLabel", Mat.TEXT)
	t.set_font_size("font_size", "TooltipLabel", 19)
	t.set_stylebox("tab_selected", "TabBar", _box(Color("3A2F26"), Mat.EMBER.darkened(0.3), 2, 6))
	t.set_stylebox("tab_unselected", "TabBar", _box(Color("221C18"), Color("3E3A36"), 2, 6))
	t.set_stylebox("tab_hovered", "TabBar", _box(Color("2E2620"), Color("A89F92"), 2, 6))
	t.set_color("font_selected_color", "TabBar", Color("FFF4DC"))
	t.set_color("font_unselected_color", "TabBar", Mat.TEXT2)
	_theme = t
	return t


static func _box(bg: Color, border: Color, bw: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.content_margin_left = margin + 6
	sb.content_margin_right = margin + 6
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb


static func panel_box() -> StyleBoxFlat:
	var sb := _box(Color(0.18, 0.15, 0.125, 0.96), Color("5C5A57"), 3, 18)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	return sb


static func title(text: String, size := 40, color := Mat.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT_TITLE)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func label(text: String, size := 22, color := Mat.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, cb: Callable, min_w := 320.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 52)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func():
		Audio.play("ui_confirm", -4.0, 0.0, "UI")
		cb.call())
	b.mouse_entered.connect(func(): Audio.play("ui_hover", -14.0, 0.0, "UI"))
	return b


## Rebites nos cantos de um painel (desenho decorativo).
static func draw_rivets(ci: CanvasItem, rect: Rect2, color := Color("5C5A57")) -> void:
	for p in [rect.position + Vector2(10, 10), rect.position + Vector2(rect.size.x - 10, 10), rect.position + Vector2(10, rect.size.y - 10), rect.end - Vector2(10, 10)]:
		ci.draw_circle(p, 4.0, color)
		ci.draw_circle(p + Vector2(-1, -1), 1.5, color.lightened(0.3))
