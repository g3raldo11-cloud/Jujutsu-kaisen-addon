## Kit de interface (seção 17.1): tema de pergaminho escuro e ferro envelhecido com cantos rebitados,
## fontes de pixel sem suavização, cores da paleta (2.4) e construtores de widgets usados pelo HUD e
## por todas as telas. A interface é desenhada na resolução base (640 × 360) e ampliada sem filtro.
class_name UI
extends RefCounted

const PARCH := Color("#2E2620")
const PARCH_DARK := Color("#1C1713")
const PARCH_LIGHT := Color("#3E342C")
const IRON := Color("#5C5A57")
const IRON_LIGHT := Color("#8A8682")
const IRON_DARK := Color("#2A2826")
const TEXT := Color("#E8DFCF")
const TEXT2 := Color("#A89F92")
const DIM := Color("#6E665C")
const EMBER := Color("#F2B544")
const TORCH := Color("#E07A2E")
const BLOOD := Color("#8E1B1B")
const SPECTRAL := Color("#6FA8C9")
const MACULA := Color("#3A1F4A")
const VEIN := Color("#C2307A")
const GOOD := Color("#7CC06A")
const BAD := Color("#D05040")
const GOLD := Color("#D4A23A")
const OUTLINE := Color("#120E12")
const CLASS_COLORS := {
	"warrior": Color("#8E1B1B"), "mage": Color("#6FA8C9"), "archer": Color("#7E9A62"),
	"rogue": Color("#5A3270"), "cleric": Color("#F2B544"), "necromancer": Color("#5E7A4A"),
}
const FONT_FILES := {"body": "pixelify_sans_400", "bold": "pixelify_sans_700", "small": "silkscreen_400", "title": "pirata_one_400"}
const BODY := 10
const SMALL := 8

static var _fonts := {}
static var _theme: Theme = null
static var _tex := {}


# =============================================================== fontes e tema
static func font(kind: String = "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var file: String = str(FONT_FILES.get(kind, "pixelify_sans_400"))
	var f: FontFile = load("res://assets/fonts/%s.woff2" % file)
	if f != null:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_fonts[kind] = f
	return f


static func flat(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 1, pad: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0.0 else 0)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	return s


static func empty_box(pad: int = 0) -> StyleBoxEmpty:
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(pad)
	return s


## Textura de moldura: pergaminho com grão, borda de ferro de 2 px com luz e sombra, rebites nos cantos.
static func frame_tex(kind: String = "panel") -> ImageTexture:
	var key := "frame_" + kind
	if _tex.has(key):
		return _tex[key]
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bg: Color = PARCH if kind == "panel" else (PARCH_DARK if kind == "dark" else PARCH_LIGHT)
	var alpha := 0.97 if kind != "hud" else 0.78
	for y in range(n):
		for x in range(n):
			var v := rng.randf_range(-0.022, 0.022)
			img.set_pixel(x, y, Color(bg.r + v, bg.g + v * 0.9, bg.b + v * 0.8, alpha))
	for i in range(n):
		img.set_pixel(i, 0, OUTLINE)
		img.set_pixel(i, n - 1, OUTLINE)
		img.set_pixel(0, i, OUTLINE)
		img.set_pixel(n - 1, i, OUTLINE)
	for i in range(1, n - 1):
		img.set_pixel(i, 1, IRON_LIGHT)
		img.set_pixel(1, i, IRON_LIGHT)
		img.set_pixel(i, n - 2, IRON_DARK)
		img.set_pixel(n - 2, i, IRON_DARK)
		img.set_pixel(i, 2, IRON)
		img.set_pixel(2, i, IRON)
		img.set_pixel(i, n - 3, IRON)
		img.set_pixel(n - 3, i, IRON)
	for c in [Vector2i(4, 4), Vector2i(n - 6, 4), Vector2i(4, n - 6), Vector2i(n - 6, n - 6)]:
		img.set_pixel(c.x, c.y, IRON_LIGHT)
		img.set_pixel(c.x + 1, c.y, IRON)
		img.set_pixel(c.x, c.y + 1, IRON)
		img.set_pixel(c.x + 1, c.y + 1, IRON_DARK)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func frame(kind: String = "panel", pad: int = 7) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = frame_tex(kind)
	s.set_texture_margin_all(7)
	s.set_content_margin_all(pad)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return s


static func _small_tex(key: String, w: int, h: int, pixels: Array) -> ImageTexture:
	if _tex.has(key):
		return _tex[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p in pixels:
		img.set_pixel(int(p[0]), int(p[1]), p[2])
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _box_tex(key: String, size_px: int, fill: Color, border: Color, mark: Color) -> ImageTexture:
	var px: Array = []
	for y in range(size_px):
		for x in range(size_px):
			var edge := x == 0 or y == 0 or x == size_px - 1 or y == size_px - 1
			px.append([x, y, border if edge else fill])
	if mark.a > 0.0:
		for y in range(3, size_px - 3):
			for x in range(3, size_px - 3):
				px.append([x, y, mark])
	return _small_tex(key, size_px, size_px, px)


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = BODY
	t.set_stylebox("panel", "PanelContainer", frame())
	t.set_stylebox("panel", "Panel", frame())
	# botões
	t.set_stylebox("normal", "Button", flat(Color("#3A302A"), IRON, 1, 4))
	t.set_stylebox("hover", "Button", flat(Color("#4A3C30"), EMBER, 1, 4))
	t.set_stylebox("pressed", "Button", flat(Color("#251E19"), EMBER, 1, 4))
	t.set_stylebox("hover_pressed", "Button", flat(Color("#251E19"), EMBER, 1, 4))
	t.set_stylebox("disabled", "Button", flat(Color("#2A2420"), Color("#3E3A36"), 1, 4))
	var fo := flat(Color(0, 0, 0, 0), EMBER, 1, 4)
	fo.draw_center = false
	t.set_stylebox("focus", "Button", fo)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", EMBER)
	t.set_color("font_pressed_color", "Button", EMBER)
	t.set_color("font_hover_pressed_color", "Button", EMBER)
	t.set_color("font_focus_color", "Button", EMBER)
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_constant("h_separation", "Button", 3)
	# rótulos
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", OUTLINE)
	t.set_constant("line_spacing", "Label", 1)
	# campos de texto
	t.set_stylebox("normal", "LineEdit", flat(PARCH_DARK, IRON, 1, 3))
	t.set_stylebox("focus", "LineEdit", flat(PARCH_DARK, EMBER, 1, 3))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", EMBER)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_color("selection_color", "LineEdit", Color(0.95, 0.7, 0.27, 0.35))
	# dicas (tooltips)
	t.set_stylebox("panel", "TooltipPanel", flat(Color(0.09, 0.07, 0.06, 0.97), IRON, 1, 4))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", BODY)
	# barras de rolagem
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, flat(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 2))
		t.set_stylebox("grabber", sb, flat(IRON, Color(0, 0, 0, 0), 0, 2))
		t.set_stylebox("grabber_highlight", sb, flat(IRON_LIGHT, Color(0, 0, 0, 0), 0, 2))
		t.set_stylebox("grabber_pressed", sb, flat(EMBER, Color(0, 0, 0, 0), 0, 2))
	# controles deslizantes
	var sl := flat(PARCH_DARK, IRON, 1, 0)
	sl.content_margin_top = 2
	sl.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", flat(TORCH, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(EMBER, Color(0, 0, 0, 0), 0, 0))
	t.set_icon("grabber", "HSlider", _box_tex("grab", 6, TEXT2, OUTLINE, Color(0, 0, 0, 0)))
	t.set_icon("grabber_highlight", "HSlider", _box_tex("grab_h", 6, EMBER, OUTLINE, Color(0, 0, 0, 0)))
	t.set_icon("grabber_disabled", "HSlider", _box_tex("grab_d", 6, DIM, OUTLINE, Color(0, 0, 0, 0)))
	t.set_icon("tick", "HSlider", _box_tex("tick", 1, IRON, IRON, Color(0, 0, 0, 0)))
	# caixas de marcar
	for cb in ["CheckBox", "CheckButton"]:
		t.set_icon("checked", cb, _box_tex("chk_on", 9, PARCH_DARK, IRON_LIGHT, EMBER))
		t.set_icon("unchecked", cb, _box_tex("chk_off", 9, PARCH_DARK, IRON, Color(0, 0, 0, 0)))
		t.set_icon("checked_disabled", cb, _box_tex("chk_on_d", 9, PARCH_DARK, IRON_DARK, DIM))
		t.set_icon("unchecked_disabled", cb, _box_tex("chk_off_d", 9, PARCH_DARK, IRON_DARK, Color(0, 0, 0, 0)))
		t.set_stylebox("normal", cb, empty_box(2))
		t.set_stylebox("hover", cb, empty_box(2))
		t.set_stylebox("pressed", cb, empty_box(2))
		t.set_stylebox("hover_pressed", cb, empty_box(2))
		t.set_stylebox("focus", cb, fo)
		t.set_color("font_color", cb, TEXT)
		t.set_color("font_hover_color", cb, EMBER)
		t.set_color("font_pressed_color", cb, TEXT)
		t.set_color("font_hover_pressed_color", cb, EMBER)
		t.set_color("font_focus_color", cb, EMBER)
	# listas suspensas
	t.set_stylebox("normal", "OptionButton", flat(Color("#3A302A"), IRON, 1, 4))
	t.set_stylebox("hover", "OptionButton", flat(Color("#4A3C30"), EMBER, 1, 4))
	t.set_stylebox("pressed", "OptionButton", flat(Color("#251E19"), EMBER, 1, 4))
	t.set_stylebox("focus", "OptionButton", fo)
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_color("font_hover_color", "OptionButton", EMBER)
	t.set_icon("arrow", "OptionButton", _small_tex("arrow", 7, 4, [[0, 0, TEXT2], [1, 0, TEXT2], [2, 0, TEXT2], [3, 0, TEXT2], [4, 0, TEXT2], [5, 0, TEXT2], [6, 0, TEXT2], [1, 1, TEXT2], [2, 1, TEXT2], [3, 1, TEXT2], [4, 1, TEXT2], [5, 1, TEXT2], [2, 2, TEXT2], [3, 2, TEXT2], [4, 2, TEXT2], [3, 3, TEXT2]]))
	t.set_stylebox("panel", "PopupMenu", flat(PARCH, IRON, 1, 3))
	t.set_stylebox("hover", "PopupMenu", flat(Color("#4A3C30"), Color(0, 0, 0, 0), 0, 2))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", EMBER)
	t.set_font_size("font_size", "PopupMenu", BODY)
	# abas
	for tb in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", tb, flat(PARCH_LIGHT, EMBER, 1, 4))
		t.set_stylebox("tab_unselected", tb, flat(PARCH_DARK, IRON, 1, 4))
		t.set_stylebox("tab_hovered", tb, flat(PARCH, IRON_LIGHT, 1, 4))
		t.set_stylebox("tab_disabled", tb, flat(PARCH_DARK, IRON_DARK, 1, 4))
		t.set_stylebox("tab_focus", tb, fo)
		t.set_color("font_selected_color", tb, EMBER)
		t.set_color("font_unselected_color", tb, TEXT2)
		t.set_color("font_hovered_color", tb, TEXT)
		t.set_color("font_disabled_color", tb, DIM)
	t.set_stylebox("panel", "TabContainer", frame("dark", 6))
	# barras de progresso
	t.set_stylebox("background", "ProgressBar", flat(PARCH_DARK, OUTLINE, 1, 0))
	t.set_stylebox("fill", "ProgressBar", flat(TORCH, Color(0, 0, 0, 0), 0, 0))
	t.set_color("font_color", "ProgressBar", TEXT)
	# texto rico
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font("italics_font", "RichTextLabel", font("body"))
	t.set_font_size("normal_font_size", "RichTextLabel", BODY)
	t.set_font_size("bold_font_size", "RichTextLabel", BODY)
	t.set_font_size("italics_font_size", "RichTextLabel", BODY)
	t.set_stylebox("normal", "RichTextLabel", empty_box(0))
	t.set_stylebox("focus", "RichTextLabel", empty_box(0))
	# separadores
	var hs := StyleBoxLine.new()
	hs.color = IRON
	hs.thickness = 1
	t.set_stylebox("separator", "HSeparator", hs)
	t.set_constant("separation", "HSeparator", 5)
	var vs := StyleBoxLine.new()
	vs.color = IRON
	vs.thickness = 1
	vs.vertical = true
	t.set_stylebox("separator", "VSeparator", vs)
	t.set_constant("separation", "VSeparator", 5)
	_theme = t
	return t


# =============================================================== construtores
static func label(parent: Node, text: String, size: int = BODY, color: Color = TEXT, kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	if kind != "body":
		l.add_theme_font_override("font", font(kind))
	if size != BODY:
		l.add_theme_font_size_override("font_size", size)
	if color != TEXT:
		l.add_theme_color_override("font_color", color)
	if parent != null:
		parent.add_child(l)
	return l


static func wrap_label(parent: Node, text: String, size: int = BODY, color: Color = TEXT, width: float = 0.0) -> Label:
	var l := label(parent, text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		l.custom_minimum_size.x = width
	return l


static func title(parent: Node, text: String, size: int = 20, color: Color = EMBER) -> Label:
	return label(parent, text, size, color, "title")


static func outlined(l: Label, px: int = 2) -> Label:
	l.add_theme_constant_override("outline_size", px)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	return l


static func button(parent: Node, text: String, cb: Callable = Callable(), size: int = BODY) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	if size != BODY:
		b.add_theme_font_size_override("font_size", size)
	b.mouse_entered.connect(func(): Audio.ui("ui_hover"))
	b.pressed.connect(func(): Audio.ui("ui_confirm"))
	if cb.is_valid():
		b.pressed.connect(cb)
	if parent != null:
		parent.add_child(b)
	return b


static func vbox(parent: Node, sep: int = 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	if parent != null:
		parent.add_child(v)
	return v


static func hbox(parent: Node, sep: int = 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	if parent != null:
		parent.add_child(h)
	return h


static func grid(parent: Node, cols: int, sep: int = 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	if parent != null:
		parent.add_child(g)
	return g


static func panel(parent: Node, kind: String = "panel", pad: int = 7) -> PanelContainer:
	var p := PanelContainer.new()
	if kind != "panel" or pad != 7:
		p.add_theme_stylebox_override("panel", frame(kind, pad))
	if parent != null:
		parent.add_child(p)
	return p


static func spacer(parent: Node, w: float = 0.0, h: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(c)
	return c


static func grow(c: Control, horizontal: bool = true, vertical: bool = false) -> Control:
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func scroll(parent: Node, min_size: Vector2 = Vector2.ZERO) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size = min_size
	s.follow_focus = true
	if parent != null:
		parent.add_child(s)
	return s


static func rich(parent: Node, bbcode: String, width: float = 0.0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = false
	r.text = bbcode
	if width > 0.0:
		r.custom_minimum_size.x = width
	if parent != null:
		parent.add_child(r)
	return r


static func check(parent: Node, text: String, value: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = value
	c.toggled.connect(cb)
	c.toggled.connect(func(_v): Audio.ui("ui_confirm"))
	if parent != null:
		parent.add_child(c)
	return c


static func slider(parent: Node, lo: float, hi: float, step: float, value: float, cb: Callable, width: float = 110.0) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(width, 10)
	s.value_changed.connect(cb)
	if parent != null:
		parent.add_child(s)
	return s


## items: [[texto, valor], ...]
static func option(parent: Node, items: Array, selected: Variant, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	var sel := 0
	for i in range(items.size()):
		o.add_item(str(items[i][0]), i)
		o.set_item_metadata(i, items[i][1])
		if items[i][1] == selected:
			sel = i
	o.select(sel)
	o.item_selected.connect(func(i: int): cb.call(o.get_item_metadata(i)))
	if parent != null:
		parent.add_child(o)
	return o


static func tex_rect(parent: Node, tex: Texture2D, px: float = 16.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if parent != null:
		parent.add_child(r)
	return r


static func rect(parent: Node, c: Color, sz: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.custom_minimum_size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(r)
	return r


static func hsep(parent: Node) -> HSeparator:
	var s := HSeparator.new()
	if parent != null:
		parent.add_child(s)
	return s


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


## Linhas de tooltip de ItemGen ([[texto, cor]...]) num contêiner vertical.
static func tooltip_lines(parent: Node, lines: Array, width: float = 150.0) -> void:
	for i in range(lines.size()):
		var ln: Array = lines[i]
		var l := wrap_label(parent, str(ln[0]), BODY if i > 0 else BODY + 1, ln[1], width)
		if i == 0:
			l.add_theme_font_override("font", font("bold"))


# =============================================================== ícones
static func mat_color(d: Dictionary) -> Color:
	match str(d.get("category", "")):
		"plant":
			return Color("#6E8A4A")
		"ore":
			return Color("#7A7682")
		"ingot":
			return Color("#A8A4B0")
		"cloth":
			return Color("#B8A888")
		"hide":
			return Color("#8A6040")
		"mystic":
			return Color("#8A5AB0")
		"part":
			return Color("#C8B898")
	return Color("#9A8A70")


static func item_icon(it: Dictionary) -> Texture2D:
	if it.is_empty():
		return null
	if it.has("id") and not it.has("tier") and str(it.get("kind", "")) != "accessory":
		return id_icon(str(it["id"]))
	var r: String = str(it.get("rarity", "common"))
	match str(it.get("kind", "")):
		"weapon", "offhand":
			var ty := str(it.get("type", "sword"))
			var c := Color("#B8B8C4")
			if ty in ["shortbow", "longbow", "crossbow", "staff", "wand"]:
				c = Color("#9A7A50") if ty != "staff" and ty != "wand" else SPECTRAL
			elif ty in ["grimoire"]:
				return Tex.icon("scroll", Color("#6A3A2A"))
			elif ty == "orb":
				return Tex.icon("ring", SPECTRAL)
			elif ty == "torch":
				return Tex.icon("torch", TORCH)
			if r in ["epic", "legendary"]:
				c = c.lerp(ItemGen.rarity_color(r), 0.35)
			return Tex.icon(ty, c)
		"armor":
			var at := str(it.get("type", "cloth"))
			var col: Color = {"cloth": Color("#B8A888"), "leather": Color("#8A6040"), "chain": Color("#9A9AA4"), "plate": Color("#C0C0CC")}.get(at, Color("#9A9A9A"))
			return Tex.icon(str(it.get("slot", "chest")), col)
		"accessory":
			var c2 := ItemGen.rarity_color(r)
			return Tex.icon(str(it.get("slot", "ring")), c2.lerp(GOLD, 0.3))
		"tool":
			return Tex.icon("mace", Color("#8A8682"))
	return Tex.icon("material", Color("#9A8A70"))


static func id_icon(id: String) -> Texture2D:
	if DB.artifacts.has(id):
		return Tex.icon("artifact", Color(str(DB.artifacts[id].get("color", "#C9B458"))))
	var sk := DB.stack_kind(id)
	var d := DB.find_any_item(id)
	match sk:
		"material":
			return Tex.icon("material", mat_color(d))
		"quest":
			return Tex.icon("quest", Color("#B89A5A"))
		"scroll":
			return Tex.icon("scroll", TEXT)
		"rune":
			return Tex.icon("rune", SPECTRAL)
		"consumable":
			var cat := str(d.get("category", ""))
			match cat:
				"healing", "flask":
					return Tex.icon("potion", Color("#B02828") if cat == "healing" else EMBER)
				"mana":
					return Tex.icon("potion", Color("#3A6AB0"))
				"tonic", "elixir":
					return Tex.icon("potion", Color("#5A9A4A"))
				"cure", "purify":
					return Tex.icon("potion", Color("#D8D0B8"))
				"oil":
					return Tex.icon("potion", Color("#C89030"))
				"food":
					return Tex.icon("food", Color("#A07040"))
				"ammo":
					return Tex.icon("arrow", Color("#9A9AA4") if id.begins_with("bolt") else Color("#C8B898"))
				"bomb":
					return Tex.icon("bomb", Color("#4A4850"))
				"dye":
					return Tex.icon("potion", Color(str(d.get("color", "#8A5AB0"))))
				"tool":
					if id == "torch":
						return Tex.icon("torch", TORCH)
					return Tex.icon("mace", Color("#8A8682"))
				"special":
					return Tex.icon("artifact", Color("#D8D0B8"))
			return Tex.icon("consumable", Color("#9A8A70"))
	return Tex.icon("material", Color("#9A8A70"))


## Marca de raridade por forma (19.4: nada só por cor). Formas de balance_config.rarities.*.shape:
## círculo (Comum), losango (Incomum), quadrado (Raro), triângulo (Épico), estrela (Lendário), cruz (Amaldiçoado).
static func draw_rarity_mark(ci: CanvasItem, r: String, at: Vector2) -> void:
	var c := ItemGen.rarity_color(r)
	var shape := str(DB.cfg("rarities.%s.shape" % r, "circle"))
	match shape:
		"circle":
			ci.draw_rect(Rect2(at + Vector2(0, -1), Vector2(2, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(-1, 0), Vector2(4, 2)), c)
			ci.draw_rect(Rect2(at + Vector2(0, 2), Vector2(2, 1)), c)
		"diamond":
			ci.draw_rect(Rect2(at + Vector2(1, -1), Vector2(1, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(0, 0), Vector2(3, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(-1, 1), Vector2(5, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(0, 2), Vector2(3, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(1, 3), Vector2(1, 1)), c)
		"square":
			ci.draw_rect(Rect2(at + Vector2(-1, -1), Vector2(4, 4)), c)
		"triangle":
			ci.draw_rect(Rect2(at + Vector2(1, -1), Vector2(1, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(0, 0), Vector2(3, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(0, 1), Vector2(3, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(-1, 2), Vector2(5, 1)), c)
		"star":
			ci.draw_rect(Rect2(at + Vector2(1, -2), Vector2(1, 6)), c)
			ci.draw_rect(Rect2(at + Vector2(-1, 0), Vector2(5, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(0, -1), Vector2(3, 3)), c)
			ci.draw_rect(Rect2(at + Vector2(-1, 2), Vector2(1, 1)), c)
			ci.draw_rect(Rect2(at + Vector2(3, 2), Vector2(1, 1)), c)
		"cross":
			for i in range(4):
				ci.draw_rect(Rect2(at + Vector2(i - 1, i - 1), Vector2(1, 1)), c)
				ci.draw_rect(Rect2(at + Vector2(2 - i, i - 1), Vector2(1, 1)), c)


# =============================================================== widgets próprios
## Espaço de item (inventário, baú, cinto, comerciante, bancada). Suporta arrastar e soltar.
class ItemSlot:
	extends Control
	signal clicked(slot: Control, button: int)
	signal hovered(slot: Control)
	var item: Dictionary = {}
	var placeholder := ""
	var selected := false
	var qty_text := ""
	var dim := false
	var data: Variant = null          # contexto do dono (índice, nome do slot...)
	var drop_ok: Callable = Callable()
	var on_drop: Callable = Callable()
	var draggable := true

	func _init(px: int = 22) -> void:
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL

	func set_item(it: Dictionary) -> void:
		item = it
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, UI.PARCH_DARK)
		var border := UI.IRON
		if not item.is_empty() and item.has("rarity"):
			border = ItemGen.rarity_color(str(item["rarity"]))
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), border, false, 1.0)
		if selected or has_focus():
			draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3)), UI.EMBER, false, 1.0)
		var icon_px: float = 32.0 if minf(size.x, size.y) >= 36.0 else 16.0
		var off := ((size - Vector2(icon_px, icon_px)) * 0.5).floor()
		if item.is_empty():
			if placeholder != "":
				draw_texture_rect(Tex.icon(placeholder, Color("#4A4440")), Rect2(off, Vector2(icon_px, icon_px)), false, Color(1, 1, 1, 0.55))
			return
		var tex := UI.item_icon(item)
		if tex != null:
			draw_texture_rect(tex, Rect2(off, Vector2(icon_px, icon_px)), false, Color(1, 1, 1, 0.4) if dim else Color.WHITE)
		if item.has("rarity"):
			UI.draw_rarity_mark(self, str(item["rarity"]), Vector2(size.x - 5, 3))
		var q := int(item.get("qty", 1))
		var qt := qty_text if qty_text != "" else (str(q) if q > 1 else "")
		if qt != "":
			var f := UI.font("small")
			draw_string_outline(f, Vector2(2, size.y - 2), qt, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.SMALL, 2, UI.OUTLINE)
			draw_string(f, Vector2(2, size.y - 2), qt, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.SMALL, UI.TEXT)
		if item.has("durability") and float(item["durability"]) <= DB.cfgf("durability.low", 25):
			draw_rect(Rect2(Vector2(2, 2), Vector2(3, 3)), UI.BAD if float(item["durability"]) <= 0.0 else UI.TORCH)
		if bool(item.get("fav", false)):
			draw_rect(Rect2(Vector2(2, size.y - 9), Vector2(2, 2)), UI.EMBER)
		if bool(item.get("junk", false)):
			draw_rect(Rect2(Vector2(size.x - 5, size.y - 5), Vector2(3, 3)), UI.DIM)
		if str(item.get("quality", "")) == "masterwork":
			draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), UI.GOLD, false, 1.0)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
				clicked.emit(self, -1)
			else:
				clicked.emit(self, e.button_index)
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			clicked.emit(self, MOUSE_BUTTON_LEFT)
			accept_event()
		elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_X:
			clicked.emit(self, MOUSE_BUTTON_RIGHT)
			accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_FOCUS_ENTER:
			hovered.emit(self)
			queue_redraw()
		elif what == NOTIFICATION_FOCUS_EXIT or what == NOTIFICATION_MOUSE_EXIT:
			queue_redraw()

	func _get_drag_data(_at: Vector2) -> Variant:
		if item.is_empty() or not draggable:
			return null
		var prev := TextureRect.new()
		prev.texture = UI.item_icon(item)
		prev.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		prev.size = Vector2(16, 16)
		set_drag_preview(prev)
		return {"slot": self, "item": item}

	func _can_drop_data(_at: Vector2, d: Variant) -> bool:
		return typeof(d) == TYPE_DICTIONARY and d.has("slot") and drop_ok.is_valid() and bool(drop_ok.call(self, d))

	func _drop_data(_at: Vector2, d: Variant) -> void:
		if on_drop.is_valid():
			on_drop.call(self, d)


## Barra com perda recente em amarelo (17.2), gomos opcionais e texto.
class Bar:
	extends Control
	var ratio := 1.0
	var lag := 1.0
	var lag_hold := 0.0
	var color := Color("#B8242A")
	var lag_color := Color("#E8C040")
	var back := Color(0.06, 0.05, 0.05, 0.85)
	var pips := 0
	var text := ""
	var text_size := 8

	func _init(w: float = 100.0, h: float = 6.0, c: Color = Color("#B8242A")) -> void:
		custom_minimum_size = Vector2(w, h)
		color = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_ratio(r: float) -> void:
		r = clampf(r, 0.0, 1.0)
		if r < ratio - 0.0001:
			lag = maxf(lag, ratio)
			lag_hold = 1.0
		elif r > lag:
			lag = r
		ratio = r
		queue_redraw()

	func _process(delta: float) -> void:
		if lag > ratio:
			if lag_hold > 0.0:
				lag_hold -= delta
			else:
				lag = move_toward(lag, ratio, delta * 0.9)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, UI.OUTLINE)
		var inner := r.grow(-1.0)
		draw_rect(inner, back)
		if pips > 0:
			var w: float = floorf((inner.size.x - float(pips - 1)) / float(pips))
			var filled := int(round(ratio * pips))
			for i in range(pips):
				var pr := Rect2(inner.position + Vector2(i * (w + 1.0), 0), Vector2(w, inner.size.y))
				draw_rect(pr, color if i < filled else color.darkened(0.78))
			return
		if lag > ratio:
			draw_rect(Rect2(inner.position, Vector2(floorf(inner.size.x * lag), inner.size.y)), lag_color)
		var fw: float = floorf(inner.size.x * ratio)
		draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), color)
		if inner.size.y >= 4.0 and fw > 0.0:
			draw_rect(Rect2(inner.position, Vector2(fw, 1)), color.lightened(0.28))
			draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 1), Vector2(fw, 1)), color.darkened(0.3))
		if text != "":
			var f := UI.font("small")
			var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
			var p := Vector2(floorf((size.x - tw) * 0.5), floorf(size.y * 0.5 + text_size * 0.35) + 1)
			draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 2, UI.OUTLINE)
			draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, UI.TEXT)


# =============================================================== ícones de habilidade
const DMG_COLORS := {
	"fire": Color("#E07A2E"), "ice": Color("#9CD0E8"), "lightning": Color("#F2E070"), "shadow": Color("#9A5AC8"),
	"light": Color("#F2D488"), "poison": Color("#8AC050"), "slash": Color("#D8D8E0"), "pierce": Color("#C8C0A8"), "impact": Color("#C8A888"),
}


static func ability_icon(aid: String) -> ImageTexture:
	var key := "ab_" + aid
	if _tex.has(key):
		return _tex[key]
	var a: Dictionary = DB.abilities.get(aid, {})
	var cls_c: Color = CLASS_COLORS.get(str(a.get("class", "")), IRON)
	var dt: Variant = a.get("damage_type")
	var gc: Color = DMG_COLORS.get(str(dt), cls_c.lightened(0.45)) if dt != null else cls_c.lightened(0.5)
	var tags: Array = a.get("tags", [])
	var glyph := "slash"
	for tg in tags:
		var s := str(tg)
		if s in ["movimento", "teleporte", "evasão", "teleporte ao alvo"]:
			glyph = "dash"
		elif s.begins_with("área") or s.begins_with("explosão") or s == "sequência de ataques em área":
			glyph = "ring"
		elif s.begins_with("projétil") or s in ["perfuração", "disparo automático", "precisão"]:
			glyph = "arrow"
		elif s in ["cura"]:
			glyph = "cross"
		elif s in ["barreira defensiva"]:
			glyph = "shield"
		elif s.begins_with("invocação") or s == "sacrifício":
			glyph = "skull"
		elif s in ["fortalecimento", "transformação", "estado temporário", "câmera lenta"]:
			glyph = "flame"
		elif s in ["furtividade", "armadilha"]:
			glyph = "eye"
		if glyph != "slash":
			break
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var k := float(y) / 15.0
			img.set_pixel(x, y, cls_c.darkened(0.45 + k * 0.3))
	var px: Array = []
	match glyph:
		"dash":
			for i in range(4):
				px += [[4 + i, 4 + i], [4 + i, 11 - i], [8 + i, 4 + i], [8 + i, 11 - i]]
		"ring":
			for i in range(24):
				var ang := TAU * i / 24.0
				px.append([8 + int(round(cos(ang) * 5.0)), 8 + int(round(sin(ang) * 5.0))])
			px += [[7, 7], [8, 7], [7, 8], [8, 8]]
		"arrow":
			for i in range(10):
				px.append([3 + i, 12 - i])
			px += [[12, 3], [11, 3], [10, 3], [12, 4], [12, 5], [3, 11], [4, 13], [2, 12]]
		"cross":
			for i in range(3, 13):
				px += [[7, i], [8, i], [i, 7], [i, 8]]
		"shield":
			for y2 in range(3, 13):
				for x2 in range(4, 12):
					if y2 < 9 or absf(x2 - 7.5) < float(13 - y2):
						if x2 == 4 or x2 == 11 or y2 == 3 or absf(x2 - 7.5) >= float(12 - y2):
							px.append([x2, y2])
		"skull":
			for y2 in range(3, 10):
				for x2 in range(4, 12):
					if not ((y2 == 6 or y2 == 7) and (x2 == 6 or x2 == 9)):
						px.append([x2, y2])
			px += [[5, 10], [7, 10], [9, 10], [5, 11], [7, 11], [9, 11]]
		"flame":
			for y2 in range(4, 14):
				var w := int((y2 - 3) * 0.45) + (1 if y2 > 9 else 0)
				for x2 in range(8 - w, 8 + w + 1):
					px.append([x2, y2])
			px += [[8, 2], [8, 3], [9, 3]]
		"eye":
			for x2 in range(3, 13):
				var h := int(round(2.5 * sin(float(x2 - 3) / 9.0 * PI)))
				px += [[x2, 8 - h], [x2, 8 + h]]
			px += [[7, 7], [8, 7], [7, 8], [8, 8], [7, 9], [8, 9]]
		_:
			for i in range(11):
				px += [[3 + i, 13 - i], [4 + i, 13 - i]]
	for p in px:
		if int(p[0]) >= 0 and int(p[0]) < 16 and int(p[1]) >= 0 and int(p[1]) < 16:
			img.set_pixel(int(p[0]), int(p[1]), gc)
	for i in range(16):
		img.set_pixel(i, 0, OUTLINE)
		img.set_pixel(i, 15, OUTLINE)
		img.set_pixel(0, i, OUTLINE)
		img.set_pixel(15, i, OUTLINE)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## Ícone de estado (buffs, debuffs e acúmulos), com forma própria por tipo (19.4).
static func status_color(kind: String) -> Color:
	match kind:
		"bleed":
			return Color("#B8242A")
		"burn":
			return Color("#E07A2E")
		"poison":
			return Color("#8AC050")
		"freeze", "slow":
			return Color("#9CD0E8")
		"wet":
			return Color("#4A7AB8")
		"stun", "knockdown":
			return Color("#F2E070")
		"fear":
			return Color("#9A5AC8")
		"blind":
			return Color("#6E665C")
		"rooted":
			return Color("#7A5A3A")
		"ruin":
			return Color("#C2307A")
	return EMBER
