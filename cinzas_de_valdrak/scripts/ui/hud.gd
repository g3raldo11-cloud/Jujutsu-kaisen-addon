class_name HUD
extends CanvasLayer
## UIManager — HUD durante o jogo (17.2): barras de vida/mana/stamina/Fúria,
## habilidades com recarga, cinto, bússola, indicador de furtividade, barra de
## elite/chefe, mira, indicadores de dano e de ataques fora da visão, vida dos
## inimigos, notificações, dicas, legendas, aviso de nível e prompt de interação.

const ABILITY_KEYS := ["ability_1", "ability_2", "ability_3", "ability_4", "ability_5"]

var canvas: Control
var _notes_box: VBoxContainer
var _hint_panel: PanelContainer
var _hint_label: RichTextLabel
var _hint_t := 0.0
var _subtitle: Label
var _subtitle_t := 0.0
var _level_banner: Control
var _level_label: Label
var _level_sub: Label
var _level_t := 0.0
var _objective: Label
var _prompt: Label
var _hp_shown := 0.0
var _hp_lag := 0.0
var _hp_lag_t := 0.0
var _telegraphs: Array = []
var boss: Node = null
var _time := 0.0
var _points_blink := false


func _ready() -> void:
	layer = 10
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.theme = UITheme.theme()
	canvas.draw.connect(_on_draw)
	add_child(canvas)
	_notes_box = VBoxContainer.new()
	_set_anchor_rect(_notes_box, Vector2(1, 0), Vector2(-470, 110), Vector2(430, 400))
	_notes_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_notes_box.add_theme_constant_override("separation", 4)
	_notes_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_notes_box)
	_hint_panel = PanelContainer.new()
	_set_anchor_rect(_hint_panel, Vector2(0, 1), Vector2(36, -380), Vector2(560, 60))
	_hint_panel.custom_minimum_size = Vector2(560, 0)
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := UITheme.panel_box()
	hsb.bg_color = Color(0.12, 0.1, 0.09, 0.88)
	hsb.content_margin_left = 18
	hsb.content_margin_right = 18
	hsb.content_margin_top = 10
	hsb.content_margin_bottom = 10
	_hint_panel.add_theme_stylebox_override("panel", hsb)
	_hint_label = RichTextLabel.new()
	_hint_label.bbcode_enabled = true
	_hint_label.fit_content = true
	_hint_label.custom_minimum_size = Vector2(520, 0)
	_hint_label.scroll_active = false
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_font(_hint_label, 22)
	_hint_panel.add_child(_hint_label)
	_hint_panel.visible = false
	canvas.add_child(_hint_panel)
	_subtitle = UITheme.label("", 24, Mat.TEXT)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_anchor_rect(_subtitle, Vector2(0.5, 1), Vector2(-600, -222), Vector2(1200, 40))
	_subtitle.add_theme_constant_override("outline_size", 8)
	_subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	canvas.add_child(_subtitle)
	_prompt = UITheme.label("", 26, Color("FFF4DC"))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_anchor_rect(_prompt, Vector2(0.5, 1), Vector2(-400, -320), Vector2(800, 40))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	canvas.add_child(_prompt)
	_objective = UITheme.label("", 21, Mat.TEXT2)
	_objective.position = Vector2(36, 28)
	_objective.size = Vector2(700, 30)
	_objective.add_theme_constant_override("outline_size", 6)
	_objective.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	canvas.add_child(_objective)
	_level_banner = Control.new()
	_level_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_label = UITheme.title("", 96, Color("F2D08A"))
	_set_anchor_rect(_level_label, Vector2(0.5, 0), Vector2(-500, 250), Vector2(1000, 120))
	_level_label.add_theme_constant_override("outline_size", 14)
	_level_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.9))
	_level_banner.add_child(_level_label)
	_level_sub = UITheme.label(tr("HUD_NEW_POINTS"), 24, Mat.TEXT)
	_level_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_anchor_rect(_level_sub, Vector2(0.5, 0), Vector2(-500, 372), Vector2(1000, 40))
	_level_sub.add_theme_constant_override("outline_size", 6)
	_level_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_level_banner.add_child(_level_sub)
	_level_banner.visible = false
	canvas.add_child(_level_banner)
	Events.notify.connect(notify)
	Events.hint.connect(show_hint)
	Events.subtitle.connect(show_subtitle)
	Events.level_up.connect(_on_level_up)
	Events.xp_gained.connect(func(n, _s): notify(tr("NOTIFY_XP") % n, Color("F2D08A")))
	Events.item_picked.connect(_on_item_picked)
	Events.ability_unlocked.connect(func(id): notify(tr("NOTIFY_ABILITY_UNLOCKED") % DataDB.get_ability(id).get("nome", id), Color("F2B544")))
	Events.enemy_telegraph.connect(_on_telegraph)
	Events.boss_engaged.connect(func(e): boss = e)
	Events.boss_disengaged.connect(func(e):
		if boss == e:
			boss = null)


func _process(delta: float) -> void:
	_time += delta
	var p: Player = Game.player
	if p == null:
		return
	# Durante a abertura na vala comum o HUD fica escondido.
	visible = (Game.state == Game.State.PLAYING or Game.state == Game.State.DEAD) and (Game.pdata.intro_done or p.move_state != Player.Move.SCRIPTED)
	# Vida perdida recentemente fica amarela por 1 s antes de sumir (17.2).
	if p.hp < _hp_shown:
		if _hp_lag_t <= 0.0:
			_hp_lag = _hp_shown
		_hp_lag_t = 1.0
	_hp_shown = p.hp
	if _hp_lag_t > 0.0:
		_hp_lag_t -= delta
	else:
		_hp_lag = move_toward(_hp_lag, p.hp, p.max_hp() * delta * 1.5)
	_hint_t -= delta
	if _hint_t <= 0.0 and _hint_panel.visible:
		_hint_panel.modulate.a = move_toward(_hint_panel.modulate.a, 0.0, delta * 3.0)
		if _hint_panel.modulate.a <= 0.0:
			_hint_panel.visible = false
	_subtitle_t -= delta
	_subtitle.modulate.a = clampf(_subtitle_t, 0.0, 1.0)
	if _level_t > 0.0:
		_level_t -= delta
		_level_banner.modulate.a = clampf(_level_t / 0.5, 0.0, 1.0) if _level_t < 0.5 else clampf((2.5 - _level_t) / 0.3, 0.0, 1.0)
		if _level_t <= 0.0:
			_level_banner.visible = false
	_prompt.text = p.interact_prompt()
	_objective.text = (tr("OBJECTIVE") % tr(Game.pdata.objective)) if Game.pdata else ""
	for i in range(_telegraphs.size() - 1, -1, -1):
		_telegraphs[i]["t"] = float(_telegraphs[i]["t"]) - delta
		if _telegraphs[i]["t"] <= 0.0 or not is_instance_valid(_telegraphs[i]["e"]):
			_telegraphs.remove_at(i)
	_points_blink = Game.pdata.stats.attr_points > 0 or Game.pdata.stats.skill_points > 0
	canvas.queue_redraw()


## Posiciona um controle preso a uma âncora (funciona com telas mais largas que 16:9).
func _set_anchor_rect(c: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y


## Fonte e tamanho dos textos desenhados (no estilo retrô, fontes em pixel em
## tamanhos nítidos para a janela atual).
func _f(size: int, title := false) -> Font:
	return UITheme.font_for(size, title)


func _s(size: int, title := false) -> int:
	return UITheme.fs(size, title)


# ---------------------------------------------------------------- mensagens
func notify(text: String, color: Color = Mat.TEXT) -> void:
	var l := UITheme.label(text, 21, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size = Vector2(430, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_notes_box.add_child(l)
	if _notes_box.get_child_count() > 7:
		_notes_box.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func show_hint(key: String) -> void:
	var text := tr(key)
	_hint_label.text = "[color=#F2B544]%s[/color]  %s" % [UITheme.glyph("◆", "»"), text]
	_hint_panel.visible = true
	_hint_panel.modulate.a = 1.0
	_hint_t = 6.0
	Audio.play("ui_hint", -10.0, 0.0, "UI")


func show_subtitle(text: String) -> void:
	_subtitle.text = text
	_subtitle_t = 3.2


func _on_level_up(lv: int) -> void:
	UITheme.set_title_text(_level_label, tr("HUD_LEVEL_UP") % lv)
	_level_banner.visible = true
	_level_banner.modulate.a = 0.0
	_level_t = 2.5


func _on_item_picked(id: String, n: int) -> void:
	if id == "moedas":
		notify(tr("NOTIFY_COINS") % n, Color("D4A23A"))
	else:
		notify(tr("NOTIFY_ITEM") % [n, DataDB.item_name(id)], Mat.TEXT)


func _on_telegraph(e: Node, _id: String, duration: float, unblockable: bool) -> void:
	_telegraphs.append({"e": e, "t": duration + 0.15, "u": unblockable})


# ---------------------------------------------------------------- desenho
func _on_draw() -> void:
	var p: Player = Game.player
	if p == null or Game.pdata == null:
		return
	var ci := canvas
	var vs := ci.size
	_draw_bars(ci, p, vs)
	_draw_abilities(ci, p, vs)
	_draw_belt(ci, p, vs)
	_draw_compass(ci, p, vs)
	_draw_stealth_eye(ci, p, vs)
	_draw_crosshair(ci, p, vs)
	_draw_enemy_markers(ci, p, vs)
	_draw_damage_dirs(ci, p, vs)
	_draw_telegraphs(ci, p, vs)
	_draw_boss(ci, vs)
	_draw_buildups(ci, p, vs)


func _bar(ci: CanvasItem, rect: Rect2, frac: float, fill: Color, bg := Color("140F0F"), lag_frac := -1.0) -> void:
	ci.draw_rect(rect.grow(2), Color("2B2420"))
	ci.draw_rect(rect, bg)
	if lag_frac > frac:
		ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(lag_frac, 0, 1), rect.size.y)), Color("D8B040"))
	var w := rect.size.x * clampf(frac, 0.0, 1.0)
	ci.draw_rect(Rect2(rect.position, Vector2(w, rect.size.y)), fill)
	ci.draw_rect(Rect2(rect.position, Vector2(w, maxf(rect.size.y * 0.3, 1.0))), fill.lightened(0.25))
	ci.draw_rect(rect.grow(2), Color("5C5A57"), false, 2.0)


func _draw_bars(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var x := 40.0
	var y := vs.y - 150.0
	var w := 430.0
	# Ícones de buffs acima das barras
	var bx := x
	for id in p.buffs.keys():
		var b: Dictionary = p.buffs[id]
		var col := Color("8E1B1B") if id in ["war_cry", "blood_fury"] else (Color("5E9A4A") if id == "regen" else Color("6E665C"))
		var r := Rect2(bx, y - 52, 40, 40)
		ci.draw_rect(r, Color(0.08, 0.06, 0.06, 0.9))
		ci.draw_rect(r, col, false, 2.0)
		var glyph: String = {"war_cry": "G", "blood_fury": "F", "regen": "+", "fatigue": "C"}.get(id, "?")
		# Letra do efeito em cima e segundos restantes no canto de baixo, dentro do ícone.
		ci.draw_string(_f(20, true), r.position + Vector2(0, 24), glyph, HORIZONTAL_ALIGNMENT_CENTER, 40, _s(20, true), col.lightened(0.4))
		ci.draw_string(_f(16), r.position + Vector2(0, 37), "%d" % ceili(float(b["left"])), HORIZONTAL_ALIGNMENT_RIGHT, 36, _s(16), Mat.TEXT2)
		bx += 48
	# Vida (vermelho-sangue) com a parte perdida em amarelo
	var hp_rect := Rect2(x, y, w, 22)
	_bar(ci, hp_rect, p.hp / p.max_hp(), Color("8E1B1B"), Color("140F0F"), _hp_lag / p.max_hp())
	ci.draw_string(_f(17), Vector2(x + 8, y + 18), "%d / %d" % [ceili(p.hp), int(p.max_hp())], HORIZONTAL_ALIGNMENT_LEFT, -1, _s(17), Mat.TEXT)
	# Último Fôlego em recarga
	if p.last_breath_cd > 0.0:
		var c := Vector2(x + w + 26, y + 11)
		ci.draw_circle(c, 13, Color(0.1, 0.06, 0.06, 0.9))
		var frac := 1.0 - p.last_breath_cd / Balance.num("passivas_guerreiro.ultimo_folego_recarga_s", 120)
		ci.draw_arc(c, 11, -PI / 2, -PI / 2 + TAU * frac, 24, Color("C23030"), 3.0)
	# Mana (azul-espectral)
	_bar(ci, Rect2(x, y + 30, w * 0.8, 9), p.mana / p.max_mana(), Color("6FA8C9"))
	# Stamina (amarelo-brasa), mais fina
	var st_col := Color("F2B544") if not p.is_exhausted() else Color("8A6A30").lerp(Color("F2B544"), 0.5 + 0.5 * sin(_time * 18.0))
	_bar(ci, Rect2(x, y + 46, w * 0.9, 11), p.stamina / p.max_stamina(), st_col)
	if p.is_exhausted():
		ci.draw_string(_f(18), Vector2(x + w * 0.9 + 14, y + 57), tr("HUD_EXHAUSTED"), HORIZONTAL_ALIGNMENT_LEFT, -1, _s(18), Color("F2B544"))
	# Fúria (vermelha), brasas pulsando mais rápido conforme enche
	var fk := p.fury / 100.0
	var pulse := 0.5 + 0.5 * sin(_time * (2.0 + fk * 10.0))
	var fury_col := Color("6A1010").lerp(Color("D02A1A"), fk * 0.7 + pulse * 0.3 * fk)
	_bar(ci, Rect2(x, y + 64, w * 0.75, 10), fk, fury_col)
	if fk >= 1.0:
		ci.draw_rect(Rect2(x, y + 64, w * 0.75, 10).grow(3 + pulse * 2), Color(1.0, 0.3, 0.1, 0.35 * pulse), false, 2.0)
	# Mácula (roxa), só acima de 0
	if p.macula > 0.0:
		_bar(ci, Rect2(x, y + 80, w * 0.6, 8), p.macula / 100.0, Color("3A1F4A").lerp(Color("C2307A"), 0.4))
	# Nível e pontos para distribuir (pisca até gastar)
	var lvl_txt := tr("SCREEN_LEVEL") % Game.pdata.stats.level
	ci.draw_string(_f(20, true), Vector2(x, y - 62 if not p.buffs.is_empty() else y - 12), lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, _s(20, true), Mat.TEXT2)
	if _points_blink and fmod(_time, 1.2) < 0.8:
		ci.draw_string(_f(19), Vector2(x + 120, y - 62 if not p.buffs.is_empty() else y - 12), "[P] [K] " + UITheme.glyph("✦", "*"), HORIZONTAL_ALIGNMENT_LEFT, -1, _s(19), Color("F2B544"))


func _draw_abilities(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var size := 70.0
	var gap := 12.0
	var ult := 92.0
	var total := size * 4 + gap * 4 + ult
	var x0 := vs.x - 40.0 - total
	var y0 := vs.y - 130.0
	for i in range(5):
		var info: Dictionary = p.kit.ability_info(WarriorKit.ABILITIES[i])
		var is_ult := i == 4
		var s := ult if is_ult else size
		var x := x0 + i * (size + gap)
		var y := y0 + (size - s)
		var r := Rect2(x, y, s, s)
		var locked: bool = info["locked"]
		var cd: float = info["cd"]
		var ready := not locked and cd <= 0.0
		if is_ult:
			ready = ready and p.fury >= 100.0
		var bg := Color(0.1, 0.08, 0.07, 0.92)
		ci.draw_rect(r, bg)
		var icol := Color("E8DFCF") if ready else Color("6E665C")
		if info["active"]:
			icol = Color("F2B544")
		_ability_glyph(ci, i, r.get_center(), s * 0.32, icol)
		if not locked and cd > 0.0 and float(info["cd_total"]) > 0.0:
			var frac := cd / float(info["cd_total"])
			ci.draw_rect(Rect2(x, y, s, s * frac), Color(0, 0, 0, 0.55))
			ci.draw_arc(r.get_center(), s * 0.42, -PI / 2, -PI / 2 + TAU * (1.0 - frac), 32, Color("F2B544"), 3.0)
			ci.draw_string(_f(24, true), Vector2(x, y + s * 0.62), "%d" % ceili(cd), HORIZONTAL_ALIGNMENT_CENTER, s, _s(24, true), Mat.TEXT)
		if locked:
			ci.draw_rect(r, Color(0, 0, 0, 0.55))
			ci.draw_string(_f(18), Vector2(x, y + s * 0.62), tr("HUD_LOCKED_LEVEL") % info["level"], HORIZONTAL_ALIGNMENT_CENTER, s, _s(18), Mat.TEXT2)
		var border := Color("5C5A57")
		if is_ult and ready:
			var pl := 0.5 + 0.5 * sin(_time * 5.0)
			border = Color("D02A1A").lerp(Color("F2B544"), pl)
			ci.draw_rect(r.grow(4 + pl * 3), Color(0.9, 0.2, 0.1, 0.3), false, 3.0)
		ci.draw_rect(r, border, false, 2.0)
		# Marcas de grau
		for g in range(5):
			var gc := Color("F2B544") if g < int(info["rank"]) else Color("3E3A36")
			ci.draw_rect(Rect2(x + 6 + g * ((s - 12) / 5.0), y + s - 7, (s - 12) / 5.0 - 2, 3), gc)
		var key := Settings.key_label(ABILITY_KEYS[i])
		ci.draw_string_outline(_f(17, true), Vector2(x + 5, y + 20), key, HORIZONTAL_ALIGNMENT_LEFT, -1, _s(17, true), 5, Color(0, 0, 0, 0.9))
		ci.draw_string(_f(17, true), Vector2(x + 5, y + 20), key, HORIZONTAL_ALIGNMENT_LEFT, -1, _s(17, true), Mat.TEXT)
	var wname := String(Game.pdata.stats.weapon().get("nome", "")) if Game.pdata.has_weapon else "—"
	ci.draw_string(_f(19), Vector2(x0, y0 + size + 28), "%s  ·  %s" % [wname, tr("HUD_SET") % 1], HORIZONTAL_ALIGNMENT_RIGHT, total, _s(19), Mat.TEXT2)


## Ícones desenhados à mão, contorno escuro, 2 a 3 tons (17.1).
func _ability_glyph(ci: CanvasItem, i: int, c: Vector2, s: float, col: Color) -> void:
	var dark := Color("120E12")
	match i:
		0:
			for k in range(2):
				var o := Vector2(-s * 0.5 + k * s * 0.6, 0)
				var pts := PackedVector2Array([c + o + Vector2(-s * 0.3, -s * 0.7), c + o + Vector2(s * 0.4, 0), c + o + Vector2(-s * 0.3, s * 0.7), c + o + Vector2(-s * 0.05, 0)])
				ci.draw_colored_polygon(pts, col)
				ci.draw_polyline(pts + PackedVector2Array([pts[0]]), dark, 2.0)
		1:
			for k in range(3):
				ci.draw_arc(c + Vector2(-s * 0.5, 0), s * (0.35 + k * 0.32), -0.9, 0.9, 12, col, 3.0)
			ci.draw_circle(c + Vector2(-s * 0.55, 0), s * 0.2, col)
		2:
			for k in range(7):
				var a := TAU * k / 7.0
				ci.draw_line(c, c + Vector2(cos(a), sin(a)) * s * (0.6 + 0.35 * (k % 2)), col, 3.0)
			ci.draw_circle(c, s * 0.18, col)
		3:
			ci.draw_arc(c, s * 0.75, 0.3, 5.6, 24, col, 4.0)
			ci.draw_arc(c, s * 0.4, 2.0, 7.0, 16, col, 3.0)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.75, -s * 0.05), c + Vector2(s * 0.55, s * 0.35), c + Vector2(s * 1.0, s * 0.3)]), col)
		4:
			# Gota de sangue: ponta em cima e arco embaixo.
			var pts := PackedVector2Array([c + Vector2(0, -s * 1.0)])
			var center := c + Vector2(0, s * 0.2)
			for k in range(13):
				var a := -PI * 0.5 + 0.62 + (TAU - 1.24) * float(k) / 12.0
				pts.append(center + Vector2(cos(a), sin(a)) * s * 0.58)
			ci.draw_colored_polygon(pts, col.lerp(Color("C02020"), 0.6))
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), dark, 2.0)


func _draw_belt(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var s := 62.0
	var gap := 10.0
	var x0 := vs.x * 0.5 - (s * 4 + gap * 3) * 0.5
	var y0 := vs.y - 96.0
	var belt: Array = Game.pdata.belt
	for i in range(4):
		var r := Rect2(x0 + i * (s + gap), y0, s, s)
		ci.draw_rect(r, Color(0.1, 0.08, 0.07, 0.88))
		var id := String(belt[i]) if i < belt.size() else ""
		var count := Game.pdata.item_count(id) if id != "" else 0
		var col := Mat.TEXT if count > 0 else Color("6E665C")
		_item_glyph(ci, id, r.get_center(), s * 0.3, col, p)
		ci.draw_rect(r, Color("F2B544") if i == Game.pdata.belt_selected else Color("5C5A57"), false, 2.0)
		ci.draw_string_outline(_f(16), r.position + Vector2(5, 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, _s(16), 4, Color(0, 0, 0, 0.9))
		ci.draw_string(_f(16), r.position + Vector2(5, 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, _s(16), Mat.TEXT2)
		if id != "tocha":
			ci.draw_string_outline(_f(19), r.position + Vector2(0, s - 6), str(count), HORIZONTAL_ALIGNMENT_RIGHT, s - 6, _s(19), 4, Color(0, 0, 0, 0.9))
			ci.draw_string(_f(19), r.position + Vector2(0, s - 6), str(count), HORIZONTAL_ALIGNMENT_RIGHT, s - 6, _s(19), col)
	if not p.using_item.is_empty():
		var k := float(p.using_item["t"]) / float(p.using_item["dur"])
		var r2 := Rect2(x0, y0 - 14, (s * 4 + gap * 3), 6)
		_bar(ci, r2, k, Color("C8B070"))


func _item_glyph(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color, p: Player) -> void:
	var dark := Color("120E12")
	match id:
		"frasco_vigilante":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.25, -s * 1.0), Vector2(s * 0.5, s * 0.5)), col.darkened(0.3))
			ci.draw_circle(c + Vector2(0, s * 0.15), s * 0.7, Color("C2A040") if col == Mat.TEXT else col.darkened(0.2))
			ci.draw_arc(c + Vector2(0, s * 0.15), s * 0.7, 0, TAU, 20, dark, 2.0)
		"pocao_vida_menor":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.2, -s * 0.95), Vector2(s * 0.4, s * 0.5)), col.darkened(0.3))
			ci.draw_circle(c + Vector2(0, s * 0.2), s * 0.6, Color("8E1B1B") if col == Mat.TEXT else col.darkened(0.3))
			ci.draw_arc(c + Vector2(0, s * 0.2), s * 0.6, 0, TAU, 20, dark, 2.0)
		"pao_duro":
			var r := Rect2(c - Vector2(s * 0.85, s * 0.5), Vector2(s * 1.7, s * 1.0))
			ci.draw_rect(r, Color("8A6A3A") if col == Mat.TEXT else col.darkened(0.3))
			ci.draw_rect(r, dark, false, 2.0)
		"tocha":
			ci.draw_line(c + Vector2(0, s), c + Vector2(0, -s * 0.2), Color("6B4A2E"), 5.0)
			var fl := Color("E07A2E") if p.torch_on else col.darkened(0.2)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.35, -s * 0.2), c + Vector2(0, -s * 1.1), c + Vector2(s * 0.35, -s * 0.2)]), fl)


func _draw_compass(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var w := 620.0
	var cx := vs.x * 0.5
	var y := 34.0
	ci.draw_rect(Rect2(cx - w * 0.5, y - 4, w, 30), Color(0.08, 0.06, 0.05, 0.55))
	ci.draw_line(Vector2(cx - w * 0.5, y + 26), Vector2(cx + w * 0.5, y + 26), Color("5C5A57"), 2.0)
	var heading := fposmod(-rad_to_deg(p.rotation.y), 360.0)  # 0 = norte (-Z)
	var span := 160.0
	var names := {0: "COMPASS_N", 45: "COMPASS_NE", 90: "COMPASS_E", 135: "COMPASS_SE", 180: "COMPASS_S", 225: "COMPASS_SW", 270: "COMPASS_W", 315: "COMPASS_NW"}
	for deg in range(0, 360, 15):
		var rel := wrapf(float(deg) - heading, -180.0, 180.0)
		if absf(rel) > span * 0.5:
			continue
		var x := cx + rel / span * w
		var a := 1.0 - absf(rel) / (span * 0.5)
		if names.has(deg):
			var big := deg % 90 == 0
			ci.draw_string(_f(22 if big else 17, true), Vector2(x - 30, y + 19), tr(names[deg]), HORIZONTAL_ALIGNMENT_CENTER, 60, _s(22 if big else 17, true), Color(Mat.TEXT, a))
		else:
			ci.draw_line(Vector2(x, y + 14), Vector2(x, y + 24), Color(Mat.TEXT2, a * 0.8), 2.0)
	var marks: Array = []
	var obj = Game.world.objective_target() if Game.world else null
	if obj != null:
		marks.append([obj, Color("D4A23A"), "obj"])
	if Game.world:
		for id in Game.world.lanterns.keys():
			var lan: VigilLantern = Game.world.lanterns[id]
			if lan.global_position.distance_to(p.global_position) < 70.0:
				marks.append([lan.global_position, Color("F2D08A") if lan.lit else Color("6E665C"), "lantern"])
	if Game.in_combat():
		for e in AIDirector.engaged_enemies():
			marks.append([e.global_position, Color("C23030"), "enemy"])
	for m in marks:
		var to: Vector3 = (m[0] as Vector3) - p.global_position
		var bearing := fposmod(rad_to_deg(atan2(to.x, -to.z)), 360.0)
		var rel := wrapf(bearing - heading, -180.0, 180.0)
		var clamped := clampf(rel, -span * 0.5, span * 0.5)
		var x := cx + clamped / span * w
		match String(m[2]):
			"obj":
				var d := Vector2(x, y + 2)
				ci.draw_colored_polygon(PackedVector2Array([d + Vector2(0, -9), d + Vector2(8, 0), d + Vector2(0, 9), d + Vector2(-8, 0)]), m[1])
				ci.draw_string(_f(16), Vector2(x - 40, y + 46), "%d m" % int(Vector2(to.x, to.z).length()), HORIZONTAL_ALIGNMENT_CENTER, 80, _s(16), Mat.TEXT2)
			"lantern":
				ci.draw_rect(Rect2(x - 4, y + 3, 8, 12), m[1])
				ci.draw_rect(Rect2(x - 6, y + 1, 12, 3), m[1])
			"enemy":
				ci.draw_circle(Vector2(x, y + 20), 4.0, m[1])
	ci.draw_line(Vector2(cx, y - 6), Vector2(cx, y + 2), Color("F2B544"), 2.0)


## Olho de furtividade (4.5): fechado → aberto; amarelo suspeito, vermelho detectado.
func _draw_stealth_eye(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var det: Dictionary = AIDirector.max_detection()
	var v: float = det["value"]
	var alerted: bool = det["alerted"]
	if not p.crouching and v <= 0.01 and not alerted:
		return
	var c := Vector2(vs.x * 0.5, 96)
	var open := clampf(v, 0.08, 1.0) if not alerted else 1.0
	var col := Color("A89F92")
	if alerted:
		col = Color("C23030")
	elif v > 0.05:
		col = Color("D8B040")
	var w := 30.0
	var h := 13.0 * open
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for k in range(13):
		var t := float(k) / 12.0
		var x := lerpf(-w, w, t)
		var yy := sin(t * PI) * h
		top.append(c + Vector2(x, -yy))
		bottom.append(c + Vector2(x, yy))
	if h > 1.5:
		var poly := top.duplicate()
		for k in range(bottom.size() - 2, 0, -1):
			poly.append(bottom[k])
		ci.draw_colored_polygon(poly, Color(0.08, 0.06, 0.05, 0.85))
	ci.draw_polyline(top, col, 2.5)
	ci.draw_polyline(bottom, col, 2.5)
	if open > 0.25:
		ci.draw_circle(c, 6.0 * open, col)


func _draw_crosshair(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var c := vs * 0.5
	ci.draw_circle(c, 2.6, Color(0, 0, 0, 0.7))
	ci.draw_circle(c, 1.6, Color(1, 1, 1, 0.85))
	if p.lock_target and is_instance_valid(p.lock_target):
		var cam := p.camera
		var pos: Vector3 = p.lock_target.chest_position()
		if not cam.is_position_behind(pos):
			var sp := cam.unproject_position(pos) * (vs / Vector2(get_viewport().get_visible_rect().size))
			var d := 14.0
			ci.draw_polyline(PackedVector2Array([sp + Vector2(0, -d), sp + Vector2(d, 0), sp + Vector2(0, d), sp + Vector2(-d, 0), sp + Vector2(0, -d)]), Color("F2B544"), 2.0)


func _project(p: Player, pos: Vector3, vs: Vector2):
	var cam := p.camera
	if cam.is_position_behind(pos):
		return null
	var real := get_viewport().get_visible_rect().size
	return cam.unproject_position(pos) * (vs / real)


## Vida dos inimigos (após o primeiro golpe, por 5 s) e ícones "?" / "!" (14.1).
func _draw_enemy_markers(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var show_icons: bool = Settings.get_value("suspicion_icons", true)
	for e in AIDirector.enemies:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		var d: float = e.global_position.distance_to(p.global_position)
		if d > 45.0:
			continue
		var head: Vector3 = e.head_position() + Vector3.UP * 0.35
		var sp = _project(p, head, vs)
		if sp == null:
			continue
		var scale := clampf(12.0 / maxf(d, 1.0), 0.45, 1.2)
		if float(e.hp_bar_t) > 0.0 and e != boss:
			var w := 90.0 * scale
			var r := Rect2(sp - Vector2(w * 0.5, 0), Vector2(w, 7.0 * scale + 2))
			ci.draw_rect(r.grow(1), Color(0, 0, 0, 0.75))
			ci.draw_rect(Rect2(r.position, Vector2(w * e.hp_ratio(), r.size.y)), Color("8E1B1B"))
		if show_icons and float(e.icon_t) > 0.0 and e.icon != "":
			var col := Color("D8B040") if e.icon == "?" else Color("D02A1A")
			var fs := int(46 * scale)
			ci.draw_string_outline(_f(fs, true), sp + Vector2(-20, -10), e.icon, HORIZONTAL_ALIGNMENT_CENTER, 40, _s(fs, true), 8, Color(0, 0, 0, 0.9))
			ci.draw_string(_f(fs, true), sp + Vector2(-20, -10), e.icon, HORIZONTAL_ALIGNMENT_CENTER, 40, _s(fs, true), col)
		if e.can_be_finished():
			ci.draw_string_outline(_f(22), sp + Vector2(-80, -40), tr("ACT_FINISH"), HORIZONTAL_ALIGNMENT_CENTER, 160, _s(22), 6, Color(0, 0, 0, 0.9))
			ci.draw_string(_f(22), sp + Vector2(-80, -40), tr("ACT_FINISH"), HORIZONTAL_ALIGNMENT_CENTER, 160, _s(22), Color("F2D08A"))


## Marcas vermelhas na borda na direção do golpe recebido (17.2).
func _draw_damage_dirs(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var c := vs * 0.5
	for d in p.recent_damage_dirs:
		var to: Vector3 = (d["pos"] as Vector3) - p.global_position
		var local := p.global_basis.inverse() * to
		var ang := atan2(local.x, -local.z)
		var a := clampf(float(d["t"]), 0.0, 1.0)
		var r := minf(vs.x, vs.y) * 0.42
		ci.draw_arc(c, r, ang - PI / 2 - 0.28, ang - PI / 2 + 0.28, 16, Color(0.8, 0.08, 0.06, 0.75 * a), 10.0)


## Avisos de ataques vindos de fora do campo de visão (9.12).
func _draw_telegraphs(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var c := vs * 0.5
	for t in _telegraphs:
		var e: Node3D = t["e"]
		var pos := e.global_position + Vector3.UP
		var sp = _project(p, pos, vs)
		var on_screen: bool = sp != null and Rect2(Vector2.ZERO, vs).grow(-60).has_point(sp)
		if on_screen:
			continue
		var to := pos - p.global_position
		var local := p.global_basis.inverse() * to
		var ang := atan2(local.x, -local.z)
		var dir := Vector2(sin(ang), -cos(ang))
		var edge := c + dir * minf(vs.x, vs.y) * 0.45
		var col := Color(1.0, 0.12, 0.05, 0.6 + 0.4 * sin(_time * 20.0)) if t["u"] else Color(0.95, 0.25, 0.1, 0.85)
		var s := 22.0 if t["u"] else 16.0
		var perp := Vector2(-dir.y, dir.x)
		ci.draw_colored_polygon(PackedVector2Array([edge + dir * s, edge + perp * s * 0.8, edge - perp * s * 0.8]), col)


func _draw_boss(ci: CanvasItem, vs: Vector2) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_alive():
		return
	var w := 820.0
	var x := vs.x * 0.5 - w * 0.5
	var y := 140.0
	ci.draw_string_outline(_f(26, true), Vector2(x, y - 12), boss.display_name, HORIZONTAL_ALIGNMENT_CENTER, w, _s(26, true), 6, Color(0, 0, 0, 0.85))
	ci.draw_string(_f(26, true), Vector2(x, y - 12), boss.display_name, HORIZONTAL_ALIGNMENT_CENTER, w, _s(26, true), Color("E8DFCF"))
	_bar(ci, Rect2(x, y, w, 16), boss.hp_ratio(), Color("8E1B1B"))
	# Postura: barra dourada abaixo da vida (9.4)
	_bar(ci, Rect2(x + w * 0.15, y + 24, w * 0.7, 7), boss.posture / boss.max_posture, Color("D4A23A"))
	if boss.get("tired_t") and float(boss.tired_t) > 0.0:
		ci.draw_string(_f(22), Vector2(x, y + 56), "…", HORIZONTAL_ALIGNMENT_CENTER, w, _s(22), Mat.TEXT2)


func _draw_buildups(ci: CanvasItem, p: Player, vs: Vector2) -> void:
	var y := vs.y * 0.5 + 40.0
	for t in ["sangramento", "queimadura", "veneno"]:
		var v: float = p.status.buildup.get(t, 0.0)
		var active := p.status.is_active(t)
		if v <= 0.5 and not active:
			continue
		var col: Color = {"sangramento": Color("8E1B1B"), "queimadura": Color("E07A2E"), "veneno": Color("5E9A4A")}[t]
		var r := Rect2(vs.x * 0.5 - 60, y, 120, 6)
		_bar(ci, r, 1.0 if active else v / 100.0, col)
		y += 14
