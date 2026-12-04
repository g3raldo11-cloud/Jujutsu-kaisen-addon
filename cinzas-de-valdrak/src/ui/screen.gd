## Base de todas as telas de menu (17.1): janela de pergaminho e ferro centralizada, fundo escurecido,
## animação curta de abertura (0,15 s) com som de papel, faixa de abas das telas principais
## (Inventário, Personagem, Habilidades, Mapa e Diário) e utilidades comuns.
class_name UIScreen
extends Control

const TABS := [["inventory", "ui.tab.inventory", "inventory"], ["character", "ui.tab.character", "character"],
	["skills", "ui.tab.skills", "skills"], ["map", "ui.tab.map", "map"], ["journal", "ui.tab.journal", "journal"]]

var id := ""
var data: Dictionary = {}
var mgr: Node = null
var force_pause := false      # pausa mesmo com a opção desligada (inventário, 19.4)
var can_close := true         # ESC fecha
var tab_id := ""              # tela principal com abas
var dim_bg := 0.6
var content: VBoxContainer
var window_panel: PanelContainer
var _tip_panel: PanelContainer
var _tip_box: VBoxContainer


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.theme()


## Chamado pelo gerenciador ao abrir.
func open(d: Dictionary) -> void:
	data = d
	if dim_bg > 0.0:
		var bg := ColorRect.new()
		bg.color = Color(0.03, 0.02, 0.03, dim_bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	build()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.15)
	Audio.ui("ui_open")
	_focus_first.call_deferred()


func build() -> void:
	pass


## Reconstrói o conteúdo (telas que mudam com o estado).
func refresh() -> void:
	pass


## ESC: devolve true para fechar.
func back() -> bool:
	return true


## Entrada extra da tela (atalhos). Devolve true se tratou.
func on_input(_e: InputEvent) -> bool:
	return false


func close() -> void:
	if mgr:
		mgr.close(self)


func _focus_first() -> void:
	if not is_inside_tree():
		return
	var b := _find_focusable(self)
	if b:
		b.grab_focus()


func _find_focusable(n: Node) -> Control:
	for c in n.get_children():
		if c is Control and c.visible:
			if (c is Button or c is UI.ItemSlot) and c.focus_mode != Control.FOCUS_NONE and not (c is Button and c.disabled) and not c.get_meta("skip_focus", false):
				return c
			var r := _find_focusable(c)
			if r:
				return r
	return null


# =============================================================== janela
## Cria a janela central com título e devolve o contêiner de conteúdo.
func window(title_text: String, w: float, h: float, kind: String = "panel") -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	window_panel = UI.panel(center, kind, 7)
	window_panel.custom_minimum_size = Vector2(w, h)
	var v := UI.vbox(window_panel, 3)
	var head := UI.hbox(v, 4)
	if tab_id != "":
		for t in TABS:
			var b := UI.button(head, T.t(t[1]), func(): _switch_tab(str(t[0])), UI.SMALL)
			b.tooltip_text = InputSetup.binding_text(str(t[2]))
			b.set_meta("skip_focus", true)
			b.focus_mode = Control.FOCUS_NONE
			if t[0] == tab_id:
				b.disabled = true
				b.add_theme_color_override("font_disabled_color", UI.EMBER)
		UI.grow(UI.spacer(head))
	else:
		var tl := UI.title(head, title_text, 16)
		UI.grow(tl)
	if can_close:
		var x := UI.button(head, "X", close, UI.SMALL)
		x.tooltip_text = T.t("ui.close")
		x.focus_mode = Control.FOCUS_NONE
		x.set_meta("skip_focus", true)
	if tab_id != "" and title_text != "":
		UI.title(v, title_text, 16)
	UI.hsep(v)
	content = UI.vbox(v, 4)
	UI.grow(content, true, true)
	return content


func _switch_tab(to: String) -> void:
	if mgr and to != tab_id:
		mgr.replace(self, to, {})


## Painel de dica flutuante (segue o mouse) com linhas [[texto, cor]].
func show_tip(lines: Array, at: Vector2 = Vector2(-1, -1)) -> void:
	if _tip_panel == null:
		_tip_panel = UI.panel(self, "dark", 5)
		_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_panel.z_index = 10
		_tip_box = UI.vbox(_tip_panel, 1)
	UI.clear(_tip_box)
	if lines.is_empty():
		_tip_panel.visible = false
		return
	UI.tooltip_lines(_tip_box, lines, 150)
	_tip_panel.visible = true
	_tip_panel.reset_size()
	var p := at if at.x >= 0.0 else get_local_mouse_position() + Vector2(10, 10)
	_place_tip.call_deferred(p)


func _place_tip(p: Vector2) -> void:
	if _tip_panel == null:
		return
	_tip_panel.reset_size()
	var s := _tip_panel.size
	p.x = minf(p.x, size.x - s.x - 2)
	p.y = minf(p.y, size.y - s.y - 2)
	_tip_panel.position = p.maxf(2.0)


func hide_tip() -> void:
	if _tip_panel:
		_tip_panel.visible = false


## Caixa de confirmação simples sobre a tela atual.
func confirm(text: String, on_yes: Callable, yes_text: String = "", no_text: String = "") -> void:
	if mgr:
		mgr.open("confirm", {"text": text, "yes": on_yes, "yes_text": yes_text, "no_text": no_text})


## Linha "rótulo ..... valor".
static func kv(parent: Node, k: String, v: String, vc: Color = UI.TEXT, kc: Color = UI.TEXT2) -> HBoxContainer:
	var h := UI.hbox(parent, 4)
	UI.grow(UI.label(h, k, UI.BODY, kc))
	var l := UI.label(h, v, UI.BODY, vc)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return h


## Lista de custos [[id, qtd]] com o que falta em vermelho.
static func cost_row(parent: Node, pairs: Array, gold: int = 0) -> void:
	var h := UI.hbox(parent, 6)
	for pr in pairs:
		var id := str(pr[0])
		var need := int(pr[1])
		var have := Crafting.have(id)
		var b := UI.hbox(h, 1)
		var ic := UI.tex_rect(b, UI.id_icon(id), 12)
		ic.tooltip_text = DB.item_name(id)
		UI.label(b, "%d/%d" % [have, need], UI.SMALL, UI.TEXT if have >= need else UI.BAD, "small")
	if gold > 0:
		var g := UI.hbox(h, 1)
		UI.tex_rect(g, Tex.icon("gold", UI.GOLD), 12)
		UI.label(g, T.num(gold), UI.SMALL, UI.TEXT if Game.inv.gold() >= gold else UI.BAD, "small")
