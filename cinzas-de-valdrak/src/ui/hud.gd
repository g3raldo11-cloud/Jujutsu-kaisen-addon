## HUD durante o jogo (17.2): vida (perda recente em amarelo por 1 s), mana, stamina, recurso de classe,
## Mácula, buffs e debuffs com tempo, 5 habilidades com recarga (a suprema maior e brilhando), arma e
## conjunto ativo, munição, cinto de 4 espaços, bússola com missão/Lanternas/inimigos em alerta, olho de
## furtividade, barra de chefe (vida e Postura), mira (ponto, círculo de área e arco tensionado),
## indicadores de dano, acúmulo de estados, notificações (3 s), barras de inimigos (5 s após o golpe),
## legendas, avisos centrais (nível, região), dicas de tutorial e o modo HUD mínimo (19.2).
class_name HUD
extends Control

const NOTIFY_TIME := 3.0
const MAX_NOTES := 6
const DIRS := ["N", "NE", "L", "SE", "S", "SO", "O", "NO"]

var view: PixelView
var hp_bar: UI.Bar
var mana_bar: UI.Bar
var stam_bar: UI.Bar
var res_bar: UI.Bar
var mac_bar: UI.Bar
var boss_hp: UI.Bar
var boss_post: UI.Bar
var notes_box: VBoxContainer
var prompt_label: Label
var sub_panel: PanelContainer
var sub_label: RichTextLabel
var banner: Label
var banner_sub: Label
var hint_panel: PanelContainer
var screens: ScreenManager
var hint_label: Label
var points_label: Label
var xp_label: Label

var boss: Node = null
var enemy_bars := {}             # Enemy -> segundos restantes
var dmg_marks: Array = []        # [{ang, t}]
var _sub_t := 0.0
var _banner_t := 0.0
var _hint_t := 0.0
var _xp_acc := 0
var _xp_t := 0.0
var _markers_t := 0.0
var _quest_marks: Array = []
var _blink := 0.0
var _last_hp := -1.0
var _hint_queue: Array = []
var _hint_scan_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# mesmas fontes em pixel dos menus (sem o tema, os rótulos usariam a fonte padrão do Godot)
	theme = UI.theme()
	hp_bar = _bar(120, 7, Color("#A01E22"))
	mana_bar = _bar(110, 5, Color("#3F78B0"))
	stam_bar = _bar(96, 3, Color("#E8B040"))
	res_bar = _bar(80, 4, Color("#B8242A"))
	mac_bar = _bar(80, 3, Color("#7A3A9A"))
	mac_bar.lag_color = Color("#C2307A")
	boss_hp = _bar(260, 6, Color("#A01E22"))
	boss_post = _bar(260, 3, Color("#E8C040"))
	notes_box = VBoxContainer.new()
	notes_box.add_theme_constant_override("separation", 1)
	notes_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	notes_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notes_box)
	prompt_label = UI.outlined(UI.label(self, "", UI.BODY, UI.TEXT))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_panel = UI.panel(self, "hud", 5)
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_label = UI.rich(sub_panel, "", 300)
	sub_label.custom_minimum_size.x = 300
	sub_panel.visible = false
	banner = UI.outlined(UI.title(self, "", 30, UI.EMBER), 3)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub = UI.outlined(UI.label(self, "", UI.BODY, UI.TEXT2))
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_panel = UI.panel(self, "hud", 5)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label = UI.wrap_label(hint_panel, "", UI.BODY, UI.TEXT, 150)
	hint_panel.visible = false
	points_label = UI.outlined(UI.label(self, "", UI.SMALL, UI.EMBER, "small"))
	xp_label = UI.outlined(UI.label(self, "", UI.SMALL, UI.EMBER, "small"))
	Events.notify.connect(_on_notify)
	Events.xp_gained.connect(_on_xp)
	Events.level_up.connect(_on_level_up)
	Events.subtitle.connect(_on_subtitle)
	Events.interact_prompt.connect(_on_prompt)
	Events.region_entered.connect(_on_region)
	Events.location_discovered.connect(_on_location)
	Events.boss_started.connect(func(b: Node): boss = b)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.damage_dealt.connect(_on_damage_dealt)
	Events.lantern_lit.connect(_on_lantern_hint)
	Events.settings_changed.connect(_apply_settings)
	Events.item_picked.connect(func(_i): hint("inventory"))
	Events.enemy_alerted.connect(_on_alert_hint)
	Events.player_damaged.connect(func(_i): hint("dodge"))
	Events.enemy_killed.connect(func(_e, _k): hint("ability"))
	Events.posture_broken.connect(_on_posture_hint)
	Events.player_respawned.connect(func(): hint("death"))
	Events.boss_started.connect(func(_b): hint("boss"))
	Events.region_entered.connect(_on_region_hint)
	Events.note_read.connect(func(_n): hint("notes"))
	Events.resource_gathered.connect(func(_m, _a): hint("gather"))
	Events.level_up.connect(func(_l): hint("skills"))
	_apply_settings()


func _bar(w: float, h: float, c: Color) -> UI.Bar:
	var b := UI.Bar.new(w, h, c)
	b.size = Vector2(w, h)
	add_child(b)
	return b


func _apply_settings() -> void:
	modulate.a = clampf(Settings.gf("interface", "hud_opacity"), 0.2, 1.0)
	var ss := clampf(float(Settings.g("game", "subtitle_size", 1.0)), 0.75, 2.0)
	sub_label.add_theme_font_size_override("normal_font_size", int(round(UI.BODY * ss)))
	sub_label.add_theme_font_size_override("bold_font_size", int(round(UI.BODY * ss)))


func pl() -> Player:
	var p: Variant = Game.player
	if p != null and is_instance_valid(p) and p is Player:
		return p
	return null


# =============================================================== eventos
func _on_notify(text: String, kind: String) -> void:
	if text == "":
		return
	var col: Color = {"info": UI.TEXT, "good": UI.GOOD, "bad": UI.BAD, "quest": UI.EMBER, "loot": UI.TEXT2}.get(kind, UI.TEXT)
	for c in notes_box.get_children():
		if c is Label and c.text == text and float(c.get_meta("t", 0.0)) > 1.0:
			c.set_meta("t", NOTIFY_TIME)
			return
	var l := UI.outlined(UI.label(notes_box, text, UI.BODY, col))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.set_meta("t", NOTIFY_TIME)
	while notes_box.get_child_count() > MAX_NOTES:
		var old := notes_box.get_child(0)
		notes_box.remove_child(old)
		old.queue_free()


func _on_xp(amount: int, _source: String) -> void:
	_xp_acc += amount
	_xp_t = 2.5
	xp_label.text = "+%s XP" % T.num(_xp_acc)


func _on_level_up(lv: int) -> void:
	show_banner(T.t("hud.level", [lv]), T.t("hud.level_sub"), 2.5)
	hint("level_up")


func _on_subtitle(speaker: String, text: String, seconds: float) -> void:
	if not Settings.gb("game", "subtitles") and speaker != "":
		return
	if text == "":
		sub_panel.visible = false
		return
	var s := ""
	if speaker != "":
		s = "[color=#F2B544]%s:[/color] " % speaker
	sub_label.text = s + text
	sub_panel.visible = true
	_sub_t = maxf(seconds, 1.5)


func _on_region(rid: String) -> void:
	var r: Dictionary = DB.regions.get(rid, {})
	show_banner(str(r.get("name", rid)), T.t("hud.region_level", [int(r.get("level", [1, 1])[0]), int(r.get("level", [1, 1])[1])]), 3.5)


func _on_location(aid: String) -> void:
	if Game.world == null:
		return
	for a in Game.world.data.get("areas", []):
		if str(a.get("id", "")) == aid:
			show_banner(str(a.get("name", aid)), T.t("hud.discovered"), 2.5, 20)


func _on_boss_defeated(_bid: String) -> void:
	boss = null
	show_banner(T.t("hud.boss_defeated"), "", 3.0)


func _on_damage_dealt(info: Dictionary) -> void:
	var t: Variant = info.get("target")
	if t != null and is_instance_valid(t) and t is Enemy and not t.is_boss() and t.faction == "enemy":
		enemy_bars[t] = 5.0


func show_banner(text: String, sub: String = "", seconds: float = 2.5, size_px: int = 30) -> void:
	banner.text = text
	banner.add_theme_font_size_override("font_size", size_px)
	banner_sub.text = sub
	_banner_t = seconds
	banner.modulate.a = 1.0
	banner_sub.modulate.a = 1.0


## Dica de tutorial (mostrada uma vez por partida; lista no Diário).
func hint(id: String) -> void:
	if not Settings.gb("game", "tutorial_hints") or Game.state.is_empty():
		return
	var shown: Dictionary = Game.state.get("tutorial_hints", {})
	if shown.has(id):
		return
	var key := "hint." + id
	if not T.table.has(key):
		return
	shown[id] = true
	Game.state["tutorial_hints"] = shown
	_hint_queue.append(_fill_keys(T.t(key)))


func _fill_keys(s: String) -> String:
	for a in ["move_forward", "move_back", "move_left", "move_right", "attack", "block", "dodge", "interact", "sprint", "crouch", "jump", "inventory", "skills", "character", "map", "journal", "ability_1", "belt_1", "torch", "lock_on", "swap_weapons", "reload", "throw_stone"]:
		s = s.replace("{%s}" % a, InputSetup.binding_text(a))
	return s


func damage_indicator(from_pos: Vector3) -> void:
	var p := pl()
	if p == null:
		return
	var d := from_pos - p.global_position
	var bearing := atan2(d.x, -d.z)
	dmg_marks.append({"ang": bearing, "t": 1.0})
	if dmg_marks.size() > 8:
		dmg_marks.pop_front()


# =============================================================== laço
func _process(delta: float) -> void:
	var p := pl()
	visible = p != null and Game.in_game and Game.world != null
	if not visible:
		return
	_blink += delta
	# notificações somem após 3 s
	for c in notes_box.get_children():
		var t := float(c.get_meta("t", 0.0)) - delta
		c.set_meta("t", t)
		c.modulate.a = clampf(t / 0.6, 0.0, 1.0)
		if t <= 0.0:
			notes_box.remove_child(c)
			c.queue_free()
	if _xp_t > 0.0:
		_xp_t -= delta
		xp_label.modulate.a = clampf(_xp_t / 0.5, 0.0, 1.0)
		if _xp_t <= 0.0:
			_xp_acc = 0
	if _sub_t > 0.0:
		_sub_t -= delta
		if _sub_t <= 0.0:
			sub_panel.visible = false
	if _banner_t > 0.0:
		_banner_t -= delta
		var a := clampf(_banner_t / 0.6, 0.0, 1.0)
		banner.modulate.a = a
		banner_sub.modulate.a = a
	else:
		banner.text = ""
		banner_sub.text = ""
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			hint_panel.visible = false
	elif _hint_queue.size() > 0:
		hint_label.text = str(_hint_queue.pop_front())
		hint_panel.visible = true
		_hint_t = 6.0
	for e in enemy_bars.keys():
		enemy_bars[e] = float(enemy_bars[e]) - delta
		if float(enemy_bars[e]) <= 0.0 or not is_instance_valid(e) or e.dead:
			enemy_bars.erase(e)
	for m in dmg_marks:
		m["t"] = float(m["t"]) - delta
	dmg_marks = dmg_marks.filter(func(m): return float(m["t"]) > 0.0)
	_markers_t -= delta
	if _markers_t <= 0.0:
		_markers_t = 0.5
		_quest_marks = QuestSys.markers() if Settings.gb("game", "quest_markers") else []
	_layout(p)
	# com um menu aberto, os avisos do HUD não aparecem através do painel
	var menu_open := screens != null and screens.has_any()
	notes_box.visible = not menu_open
	hint_panel.modulate.a = 0.0 if menu_open else 1.0
	if Game.player and not Game.state.is_empty():
		_first_hints(p)
	queue_redraw()


## Roteiro do tutorial integrado (Apêndice B): cada dica aparece uma vez, quando passa a fazer sentido.
func _first_hints(p: Player) -> void:
	if Game.state.get("tutorial_hints", {}).is_empty():
		hint("look")
		hint("move")
		hint("climb")
	if p.interact_target != null:
		if p.interact_target.kind == "chest" and str(p.interact_target.data.get("locked", "")) != "":
			hint("lockpick")
		else:
			hint("interact")
	if p._special_prompt != "":
		hint("finisher" if p.in_combat() else "assassinate")
	if p.crouching:
		hint("throw_stone")
	if int(Game.state["player"].get("attr_points", 0)) > 0:
		hint("points")
	if Game.is_night():
		hint("night")
	if p.macula() > 10.0:
		hint("macula")
	if p.hp < p.max_hp() * 0.5:
		hint("flask")
	_hint_scan_t -= get_process_delta_time()
	if _hint_scan_t <= 0.0:
		_hint_scan_t = 1.0
		if Game.world and Game.world.has_method("enemies_near") and not p.in_combat() and not p.crouching:
			if Game.world.enemies_near(p.global_position, 22.0).size() > 0:
				hint("crouch")


## Texto de interação no centro da tela, com a tecla de Interagir na frente ("[E] Abrir baú").
func _on_prompt(t: String) -> void:
	if t == "" or t.begins_with("["):
		prompt_label.text = t
	else:
		prompt_label.text = "[%s] %s" % [InputSetup.binding_text("interact"), t]


func _on_lantern_hint(_l: String) -> void:
	hint("lantern")
	hint("map_travel")


func _on_alert_hint(_e: Node) -> void:
	hint("combat")
	hint("class_" + str(Game.state.get("player", {}).get("class_id", "")))


func _on_posture_hint(t: Node) -> void:
	if t != Game.player:
		hint("posture")


func _on_region_hint(rid: String) -> void:
	if rid == "brumavale":
		hint("village")


func _minimal_hidden(p: Player) -> bool:
	return Settings.gb("interface", "minimal_hud") and not p.in_combat()


func _layout(p: Player) -> void:
	var W := size.x
	var H := size.y
	var hide_core := _minimal_hidden(p)
	# barras (canto inferior esquerdo)
	var x := 8.0
	var y := H - 40.0
	hp_bar.position = Vector2(x, y)
	hp_bar.set_ratio(p.hp / maxf(p.max_hp(), 1.0))
	hp_bar.visible = not hide_core
	y += 9.0
	mana_bar.visible = p.max_mana() > 0.0 and not hide_core
	mana_bar.position = Vector2(x, y)
	mana_bar.set_ratio(p.mana / maxf(p.max_mana(), 1.0))
	if mana_bar.visible:
		y += 7.0
	stam_bar.position = Vector2(x, y)
	stam_bar.set_ratio(p.stamina / maxf(p.max_stamina(), 1.0))
	stam_bar.color = Color("#6E665C") if p.exhausted_t > 0.0 else Color("#E8B040")
	stam_bar.visible = not hide_core
	y += 5.0
	var has_res := p.res != null and p.res.has_resource()
	res_bar.visible = has_res and not hide_core
	if has_res:
		res_bar.position = Vector2(x, y)
		res_bar.color = p.res.color()
		res_bar.pips = int(p.res.max_v) if p.res.pips else 0
		res_bar.size.x = 80.0 if not p.res.pips else 60.0
		res_bar.set_ratio(p.res.ratio())
		y += 6.0
	var mac := p.macula()
	mac_bar.visible = mac > 0.0 and not hide_core
	mac_bar.position = Vector2(x, y)
	mac_bar.set_ratio(mac / 100.0)
	# barra do chefe
	var show_boss: bool = boss != null and is_instance_valid(boss) and not boss.dead
	# preço da Máscara do Bispo: barras de vida ocultas, inclusive a do chefe
	if Game.m("hide_enemy_bars") > 0.0:
		show_boss = false
	boss_hp.visible = show_boss
	boss_post.visible = show_boss
	if show_boss:
		boss_hp.size.x = minf(260.0, W - 80.0)
		boss_post.size.x = boss_hp.size.x
		boss_hp.position = Vector2(floorf((W - boss_hp.size.x) * 0.5), 44)
		boss_post.position = boss_hp.position + Vector2(0, 8)
		boss_hp.set_ratio(boss.hp / maxf(boss.hp_max, 1.0))
		boss_post.set_ratio(boss.posture / maxf(boss.posture_max, 1.0))
	# notificações (canto superior direito)
	notes_box.position = Vector2(W - 8.0 - notes_box.size.x, 22)
	notes_box.size.x = 220
	notes_box.custom_minimum_size.x = 220
	# aviso de interação
	prompt_label.size = Vector2(W, 12)
	prompt_label.position = Vector2(0, floorf(H * 0.5) + 16)
	# legenda
	sub_panel.position = Vector2(floorf((W - sub_panel.size.x) * 0.5), H - 92 - sub_panel.size.y + 20)
	banner.size = Vector2(W, 40)
	banner.position = Vector2(0, floorf(H * 0.30))
	banner_sub.size = Vector2(W, 12)
	banner_sub.position = Vector2(0, floorf(H * 0.30) + 38)
	hint_panel.position = Vector2(8, floorf(H * 0.36))
	# painéis soltos (fora de contêiner) não encolhem sozinhos quando o texto diminui
	_fit(hint_panel)
	_fit(sub_panel)
	# pontos para distribuir
	var ap := int(Game.state["player"].get("attr_points", 0))
	var sp := int(Game.state["player"].get("skill_points", 0))
	points_label.visible = (ap > 0 or sp > 0) and fmod(_blink, 1.2) < 0.8 and not hide_core
	points_label.text = T.t("hud.points", [ap, sp, InputSetup.binding_text("character"), InputSetup.binding_text("skills")])
	points_label.position = Vector2(x, H - 64)
	xp_label.position = Vector2(x + 152, H - 41)


func _fit(c: Control) -> void:
	if c.visible:
		c.size = c.get_combined_minimum_size()


# =============================================================== desenho
func _draw() -> void:
	var p := pl()
	if p == null:
		return
	var W := size.x
	var H := size.y
	var f := UI.font("small")
	var fb := UI.font("body")
	var hide_core := _minimal_hidden(p)
	if p.underwater():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.22, 0.3, 0.35))
	if not hide_core:
		_draw_vitals_text(p, f, H)
		_draw_buffs(p, f, H)
		_draw_abilities(p, f, W, H)
		_draw_belt(p, f, W, H)
		_draw_weapon(p, f, W, H)
	if Settings.gb("interface", "compass"):
		_draw_compass(p, f, W)
	_draw_stealth(p, W)
	_draw_boss(fb, f, W)
	_draw_crosshair(p, W, H)
	_draw_buildup(p, W, H)
	_draw_damage_marks(W, H)
	_draw_warn_marks(p, W, H)
	_draw_reveal(p)
	if Settings.gb("interface", "enemy_bars") and Game.m("hide_enemy_bars") <= 0.0:
		_draw_enemy_bars(p)
	_draw_lock(p)
	_draw_hold(p, W, H)
	_draw_breath(p, W, H)


func _text(f: Font, pos: Vector2, s: String, c: Color, sz: int = UI.SMALL, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string_outline(f, pos, s, align, width, sz, 2, UI.OUTLINE)
	draw_string(f, pos, s, align, width, sz, c)


func _draw_vitals_text(p: Player, f: Font, _H: float) -> void:
	_text(f, hp_bar.position + Vector2(hp_bar.size.x + 3, 7), "%d" % int(ceil(p.hp)), UI.TEXT)
	if mana_bar.visible:
		_text(f, mana_bar.position + Vector2(mana_bar.size.x + 3, 6), "%d" % int(p.mana), UI.TEXT2)
	if res_bar.visible:
		var lbl := p.res.display_name()
		if p.res.id == "souls" and p.abil != null:
			lbl += " · " + p.abil.pact_mode_name()
		_text(f, res_bar.position + Vector2(res_bar.size.x + 3, 5), lbl, p.res.color().lightened(0.3))
	if mac_bar.visible:
		for th in [50.0, 80.0]:
			var tx := mac_bar.position.x + 1 + floorf((mac_bar.size.x - 2) * th / 100.0)
			draw_rect(Rect2(tx, mac_bar.position.y - 1, 1, mac_bar.size.y + 2), UI.TEXT2)
		_text(f, mac_bar.position + Vector2(mac_bar.size.x + 3, 4), T.t("hud.macula"), Color("#C27AD8"))


func _draw_buffs(p: Player, f: Font, H: float) -> void:
	var x := 8.0
	var y := H - 54.0
	var list: Array = []
	for b in p.buffs:
		list.append([str(b.get("id", "")), float(b.get("t", 0.0)), UI.EMBER, true])
	for s in p.statuses.list_for_ui():
		var k := str(s[0])
		if k.ends_with("_build"):
			continue
		list.append([k, float(s[1]), UI.status_color(k), false])
	if p.absorb > 0.0:
		list.append(["absorb", p.absorb_t, UI.SPECTRAL, true])
	for i in range(mini(list.size(), 10)):
		var e: Array = list[i]
		var r := Rect2(x + i * 13, y, 11, 11)
		draw_rect(r, UI.OUTLINE)
		draw_rect(r.grow(-1), Color(0.1, 0.08, 0.07))
		var c: Color = e[2]
		# forma: buff = losango claro, debuff = quadrado
		if bool(e[3]):
			draw_colored_polygon(PackedVector2Array([r.get_center() + Vector2(0, -4), r.get_center() + Vector2(4, 0), r.get_center() + Vector2(0, 4), r.get_center() + Vector2(-4, 0)]), c)
		else:
			draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(5, 5)), c)
		if float(e[1]) > 0.0 and float(e[1]) < 600.0:
			_text(f, r.position + Vector2(0, 19), "%d" % int(ceil(float(e[1]))), UI.TEXT2)


func _draw_abilities(p: Player, f: Font, W: float, H: float) -> void:
	if p.abil == null:
		return
	var info: Array = p.abil.hud_info()
	var x := W - 8.0
	var base_y := H - 12.0
	for i in range(info.size() - 1, -1, -1):
		var a: Dictionary = info[i]
		var sz := 22.0 if bool(a["ultimate"]) else 17.0
		x -= sz
		var r := Rect2(x, base_y - sz, sz, sz)
		var locked := int(a["rank"]) <= 0
		var ready := float(a["cd"]) <= 0.0 and int(a["charges"]) > 0 and not locked
		if bool(a["ultimate"]) and ready and bool(a["cost_ok"]):
			var gl := 0.5 + 0.5 * sin(_blink * 4.0)
			draw_rect(r.grow(2), Color(UI.EMBER.r, UI.EMBER.g, UI.EMBER.b, 0.35 + 0.35 * gl))
		draw_rect(r.grow(1), UI.OUTLINE)
		draw_texture_rect(UI.ability_icon(str(a["id"])), r, false, Color(1, 1, 1, 0.3) if locked else (Color(0.55, 0.55, 0.55) if not bool(a["cost_ok"]) else Color.WHITE))
		if bool(a["active"]):
			draw_rect(r, UI.EMBER, false, 1.0)
		var cd := float(a["cd"])
		if cd > 0.0 and not locked:
			# anel escuro que gira com a recarga
			var k := clampf(cd / maxf(float(a["cd_max"]), 0.01), 0.0, 1.0)
			var c := r.get_center()
			var pts := PackedVector2Array([c])
			var steps := 20
			for s in range(steps + 1):
				var ang := -PI * 0.5 + TAU * (1.0 - k) + TAU * k * float(s) / steps
				pts.append(c + Vector2(cos(ang), sin(ang)) * sz)
			draw_colored_polygon(pts, Color(0, 0, 0, 0.62))
			draw_rect(r, Color(0, 0, 0, 0), false)
			_text(f, Vector2(r.position.x, r.position.y + sz * 0.5 + 3), "%d" % int(ceil(cd)), UI.TEXT, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, sz)
		if int(a["max_charges"]) > 1:
			_text(f, r.position + Vector2(sz - 5, 7), str(int(a["charges"])), UI.EMBER)
		if locked:
			_text(f, r.position + Vector2(0, sz * 0.5 + 3), "-", UI.DIM, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, sz)
		var key := InputSetup.binding_text("ability_%d" % (i + 1))
		_text(f, Vector2(r.position.x, base_y + 8), key, UI.TEXT2, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, sz)
		x -= 3.0


func _draw_weapon(p: Player, f: Font, W: float, H: float) -> void:
	var main: Dictionary = Game.inv.active_main()
	var r := Rect2(W - 30, H - 58, 20, 20)
	draw_rect(r, UI.OUTLINE)
	draw_rect(r.grow(-1), Color(0.1, 0.08, 0.07, 0.85))
	if not main.is_empty():
		var tex := UI.item_icon(main)
		if tex:
			draw_texture_rect(tex, Rect2(r.position + Vector2(2, 2), Vector2(16, 16)), false)
		if main.has("durability") and float(main["durability"]) <= DB.cfgf("durability.low", 25):
			draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(3, 3)), UI.BAD)
	_text(f, r.position + Vector2(-8, 8), str(int(Game.inv.s.get("weapon_set", 0)) + 1), UI.EMBER)
	var off: Dictionary = Game.inv.active_off()
	if not off.is_empty():
		var r2 := Rect2(W - 52, H - 54, 16, 16)
		draw_rect(r2, UI.OUTLINE)
		var tex2 := UI.item_icon(off)
		if tex2:
			draw_texture_rect(tex2, r2, false, Color(1, 1, 1, 0.85))
	# munição
	if p.combat and p.combat.style in ["bow", "crossbow"]:
		var am := str(p.combat.ammo)
		if am != "":
			var r3 := Rect2(W - 78, H - 54, 16, 16)
			draw_texture_rect(UI.id_icon(am), r3, false)
			_text(f, r3.position + Vector2(-2, 22), "%d" % Game.inv.count(am), UI.TEXT)
			if p.combat.style == "crossbow" and not p.combat.loaded:
				_text(f, r3.position + Vector2(-14, 8), T.t("hud.reload"), UI.BAD)


func _draw_belt(p: Player, f: Font, W: float, H: float) -> void:
	var belt: Array = Game.inv.belt()
	var n := belt.size()
	var sz := 18.0
	var gap := 3.0
	var total := n * sz + (n - 1) * gap
	var x0 := floorf((W - total) * 0.5)
	var y := H - sz - 10.0
	for i in range(n):
		var r := Rect2(x0 + i * (sz + gap), y, sz, sz)
		draw_rect(r, UI.OUTLINE)
		draw_rect(r.grow(-1), Color(0.1, 0.08, 0.07, 0.85))
		if i == p.belt_index:
			draw_rect(r.grow(1), UI.EMBER, false, 1.0)
		var id := str(belt[i])
		if id != "":
			var cnt := 0
			var tex := UI.id_icon(id)
			if id == "vigil_flask":
				cnt = int(Game.state["flask"]["charges"])
			else:
				cnt = Game.inv.count(id)
			draw_texture_rect(tex, Rect2(r.position + Vector2(1, 1), Vector2(16, 16)), false, Color(1, 1, 1, 0.35) if cnt <= 0 else Color.WHITE)
			_text(f, r.position + Vector2(2, sz - 1), str(cnt), UI.TEXT if cnt > 0 else UI.BAD)
			if p.using_item == id:
				draw_rect(Rect2(r.position + Vector2(0, sz - 2), Vector2(sz * (1.0 - clampf(p.use_t / maxf(float(DB.consumables.get(id, {}).get("use_time", 1.0)), 0.1), 0.0, 1.0)), 2)), UI.EMBER)
		_text(f, Vector2(r.position.x, y - 2), InputSetup.binding_text("belt_%d" % (i + 1)), UI.DIM, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, sz)


func _heading(p: Player) -> float:
	return -p.rotation.y


func _rel(p: Player, pos: Vector3) -> float:
	var d := pos - p.global_position
	var bearing := atan2(d.x, -d.z)
	return wrapf(bearing - _heading(p), -PI, PI)


func _draw_compass(p: Player, f: Font, W: float) -> void:
	var cw := 180.0
	var cx := floorf(W * 0.5)
	var y := 6.0
	var r := Rect2(cx - cw * 0.5, y, cw, 12)
	draw_rect(r, Color(0.07, 0.055, 0.05, 0.7))
	draw_rect(r, UI.IRON, false, 1.0)
	var head := _heading(p)
	for i in range(24):
		var ang := TAU * i / 24.0
		var rel := wrapf(ang - head, -PI, PI)
		if absf(rel) > PI * 0.5:
			continue
		var x := cx + rel / (PI * 0.5) * (cw * 0.5 - 4)
		if i % 3 == 0:
			var lbl: String = DIRS[i / 3]
			_text(f, Vector2(x - 8, y + 10), lbl, UI.EMBER if lbl == "N" else UI.TEXT, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, 16)
		else:
			draw_rect(Rect2(x, y + 8, 1, 3), UI.DIM)
	draw_rect(Rect2(cx, y - 2, 1, 3), UI.EMBER)
	var pp := p.global_position
	# Lanternas próximas
	if Game.world != null and "lanterns" in Game.world:
		for lid in Game.world.lanterns.keys():
			var ln: Node3D = Game.world.lanterns[lid]
			if not is_instance_valid(ln) or ln.global_position.distance_to(pp) > 120.0:
				continue
			var rel := _rel(p, ln.global_position)
			if absf(rel) <= PI * 0.5:
				var x := cx + rel / (PI * 0.5) * (cw * 0.5 - 4)
				var lit: bool = Game.w()["lanterns_lit"].has(lid)
				var c := Color("#FFE8A0") if lit else UI.DIM
				draw_rect(Rect2(x - 1, y + 2, 3, 4), c)
				draw_rect(Rect2(x, y + 1, 1, 1), c)
	# marcadores do jogador
	for m in Game.w().get("markers", []):
		if str(m.get("region", "")) != Game.region_id():
			continue
		var mp := Vector3(float(m["pos"][0]), pp.y, float(m["pos"][1]))
		var rel2 := _rel(p, mp)
		if absf(rel2) <= PI * 0.5:
			var x2 := cx + rel2 / (PI * 0.5) * (cw * 0.5 - 4)
			draw_rect(Rect2(x2 - 1, y + 3, 3, 3), UI.SPECTRAL)
	# Eco de Brasa
	var echo: Dictionary = Game.w().get("ember_echo", {})
	if not echo.is_empty() and str(echo.get("region", "")) == Game.region_id():
		var ep := Vector3(float(echo["pos"][0]), float(echo["pos"][1]), float(echo["pos"][2]))
		var rel3 := _rel(p, ep)
		if absf(rel3) <= PI * 0.5:
			var x3 := cx + rel3 / (PI * 0.5) * (cw * 0.5 - 4)
			draw_rect(Rect2(x3 - 1, y + 2, 3, 3), UI.EMBER)
			draw_rect(Rect2(x3, y + 1, 1, 5), UI.TORCH)
	# missão rastreada
	for qm in _quest_marks:
		var qp: Variant = qm.get("pos")
		if typeof(qp) != TYPE_VECTOR3:
			continue
		var rel4 := _rel(p, qp)
		var x4 := cx + clampf(rel4 / (PI * 0.5), -1.0, 1.0) * (cw * 0.5 - 4)
		var c4 := UI.EMBER
		draw_colored_polygon(PackedVector2Array([Vector2(x4, y + 1), Vector2(x4 + 3, y + 5), Vector2(x4, y + 9), Vector2(x4 - 3, y + 5)]), c4)
		var dist := int((qp as Vector3).distance_to(pp))
		if absf(rel4) < 0.15:
			_text(f, Vector2(x4 - 20, y + 21), "%d m" % dist, UI.EMBER, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, 40)
	# inimigos em alerta (só em combate)
	if p.in_combat() and Game.world != null and Game.world.enemies_root != null:
		for e in Game.world.enemies_root.get_children():
			if not (e is Enemy) or e.dead or e.faction != "enemy":
				continue
			if not (e.ai_state in ["combat", "alert", "search"]) or e.global_position.distance_to(pp) > 50.0:
				continue
			var rel5 := _rel(p, e.global_position)
			if absf(rel5) <= PI * 0.5:
				var x5 := cx + rel5 / (PI * 0.5) * (cw * 0.5 - 4)
				draw_rect(Rect2(x5 - 1, y + 4, 2, 2), UI.BAD)


func _draw_stealth(p: Player, W: float) -> void:
	var aw := 0.0
	var suspicious := false
	if Game.world != null and Game.world.enemies_root != null:
		for e in Game.world.enemies_root.get_children():
			if e is Enemy and not e.dead and e.faction == "enemy" and e.global_position.distance_to(p.global_position) < 30.0:
				aw = maxf(aw, e.awareness)
				if e.ai_state in ["suspicious", "search"]:
					suspicious = true
	if not (p.crouching or suspicious):
		return
	var cx := floorf(W * 0.5)
	var y := 26.0
	var open := clampf(aw, 0.0, 1.0)
	var c := UI.TEXT2.lerp(UI.BAD, open)
	if suspicious:
		c = UI.EMBER.lerp(UI.BAD, open)
	# olho: contorno e pupila que abre com a percepção dos inimigos
	for i in range(-6, 7):
		var h := roundf(3.0 * (1.0 - (i * i) / 36.0))
		draw_rect(Rect2(cx + i, y - h, 1, 1), c)
		draw_rect(Rect2(cx + i, y + h, 1, 1), c)
	var ph := roundf(2.0 * open)
	if ph > 0.0:
		draw_rect(Rect2(cx - 1, y - ph + 1, 3, ph * 2 - 1), c)
	else:
		draw_rect(Rect2(cx - 4, y, 9, 1), c)


func _draw_boss(fb: Font, f: Font, W: float) -> void:
	if boss == null or not is_instance_valid(boss) or boss.dead:
		return
	var nm := str(boss.display_name)
	var tf := UI.font("title")
	_text(tf, Vector2(0, 32), nm, UI.TEXT, 16, HORIZONTAL_ALIGNMENT_CENTER, W)
	var ttl := ""
	if boss.has_method("title"):
		ttl = boss.title()
	if ttl != "":
		_text(fb, Vector2(0, 41), ttl, UI.TEXT2, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, W)
	if not boss_hp.visible:
		return
	var bars := 1
	if boss.has_method("bars"):
		bars = maxi(1, boss.bars())
	for i in range(1, bars):
		var x := boss_hp.position.x + floorf(boss_hp.size.x * i / bars)
		draw_rect(Rect2(x, boss_hp.position.y, 1, boss_hp.size.y), UI.OUTLINE)
	_text(f, boss_post.position + Vector2(boss_post.size.x + 4, 4), T.t("hud.posture"), UI.TEXT2)


func _draw_crosshair(p: Player, W: float, H: float) -> void:
	var c := Vector2(floorf(W * 0.5), floorf(H * 0.5))
	var col := Color(0.95, 0.92, 0.85, 0.85)
	var cb := p.combat
	var radius := 0.0
	if cb != null:
		if cb.aiming and cb.style in ["bow"]:
			var k := clampf(cb.draw_t / maxf(cb._draw_time(), 0.01), 0.0, 1.0)
			radius = lerpf(14.0, 3.0, k)
			if k >= 1.0:
				col = UI.EMBER
		elif cb.charging_spell:
			radius = lerpf(12.0, 4.0, clampf(cb.spell_charge, 0.0, 1.0))
			col = UI.SPECTRAL
	if p.abil != null and p.abil.aim_id != "":
		radius = 9.0
		col = UI.EMBER if p.abil.aim_ok else UI.BAD
	if radius > 0.0:
		var steps := 24
		for i in range(steps):
			var a0 := TAU * i / steps
			var pt := c + Vector2(cos(a0), sin(a0)) * radius
			draw_rect(Rect2(pt.round(), Vector2.ONE), col)
	draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(c - Vector2(0, 0), Vector2(1, 1)), col)


func _draw_buildup(p: Player, W: float, H: float) -> void:
	var y := floorf(H * 0.5) + 28.0
	var i := 0
	for k in StatusSet.BUILDUP_KINDS:
		var v := float(p.statuses.buildup.get(k, 0.0))
		if v <= 1.0 or p.statuses.has(k):
			continue
		var w := 40.0
		var r := Rect2(floorf(W * 0.5 - w * 0.5), y + i * 5, w, 3)
		draw_rect(r.grow(1), UI.OUTLINE)
		draw_rect(r, Color(0.1, 0.08, 0.07))
		draw_rect(Rect2(r.position, Vector2(floorf(w * clampf(v / DB.cfgf("status.threshold", 100), 0.0, 1.0)), 3)), UI.status_color(k))
		i += 1


func _draw_damage_marks(W: float, H: float) -> void:
	var p := pl()
	if p == null:
		return
	var c := Vector2(W * 0.5, H * 0.5)
	for m in dmg_marks:
		var rel := wrapf(float(m["ang"]) - _heading(p), -PI, PI)
		var dirv := Vector2(sin(rel), -cos(rel))
		var a := clampf(float(m["t"]), 0.0, 1.0)
		var base := c + dirv * minf(W, H) * 0.36
		var side := Vector2(-dirv.y, dirv.x)
		var pts := PackedVector2Array([base + dirv * 10.0, base + side * 9.0, base - side * 9.0])
		draw_colored_polygon(pts, Color(0.75, 0.08, 0.06, 0.75 * a))


## Crânio Falante: aviso roxo na direção de um ataque pelas costas.
func _draw_warn_marks(p: Player, W: float, H: float) -> void:
	if p.arts == null or p.arts.warn_marks.is_empty():
		return
	var c := Vector2(W * 0.5, H * 0.5)
	var f := UI.font("small")
	for m in p.arts.warn_marks:
		var rel := wrapf(float(m["ang"]) - _heading(p), -PI, PI)
		var dirv := Vector2(sin(rel), -cos(rel))
		var a := clampf(float(m["t"]), 0.0, 1.0)
		var base := c + dirv * minf(W, H) * 0.30
		var side := Vector2(-dirv.y, dirv.x)
		draw_colored_polygon(PackedVector2Array([base + dirv * 12.0, base + side * 10.0, base - side * 10.0]), Color(0.62, 0.3, 0.85, 0.85 * a))
		_text(f, (base - dirv * 9.0 + Vector2(-2, 3)).floor(), "!", Color(0.88, 0.75, 1.0, a))


## Olho do Xamã Goblin: inimigos através das paredes (e o tipo, no nível 3).
## Crânio Falante: segredos e paredes falsas por perto.
func _draw_reveal(p: Player) -> void:
	var f := UI.font("small")
	var rr := Game.m("reveal_enemies_m")
	if rr > 0.0:
		var show_type := Game.m("reveal_type") > 0.0
		for n in get_tree().get_nodes_in_group("enemy"):
			var e := n as Enemy
			if e == null or e.dead or e.hidden or e.faction != "enemy":
				continue
			if e.global_position.distance_to(p.global_position) > rr:
				continue
			var sp: Variant = _project(e.global_position + Vector3(0, e.height * 0.6, 0))
			if sp == null:
				continue
			var c: Vector2 = (sp as Vector2).floor()
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), Color(0.85, 0.2, 0.15, 0.8))
			if show_type:
				_text(f, c + Vector2(-40, -6), e.display_name, Color(0.95, 0.75, 0.7, 0.9), UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, 80)
	var rs := Game.m("reveal_secrets_m")
	if rs > 0.0:
		var pulse := 0.6 + 0.4 * sin(_blink * 4.0)
		for n in get_tree().get_nodes_in_group("interactable"):
			var it := n as Interactable
			if it == null or not it.enabled:
				continue
			var secret: bool = it.kind == "secret" or (it.kind == "chest" and bool(it.data.get("secret", false)))
			if not secret or it.global_position.distance_to(p.global_position) > rs:
				continue
			var sp2: Variant = _project(it.global_position + Vector3(0, 1.0, 0))
			if sp2 == null:
				continue
			var c2: Vector2 = (sp2 as Vector2).floor()
			draw_rect(Rect2(c2 - Vector2(2, 2), Vector2(5, 5)), Color(0.55, 0.35, 0.8, pulse))
			draw_rect(Rect2(c2 - Vector2(1, 1), Vector2(3, 3)), Color(0.9, 0.85, 1.0, pulse))


## Fôlego debaixo d'água.
func _draw_breath(p: Player, W: float, H: float) -> void:
	if p.breath >= 0.999:
		return
	var w := 60.0
	var r := Rect2(floorf(W * 0.5 - w * 0.5), H - 44.0, w, 3)
	draw_rect(r.grow(1), UI.OUTLINE)
	draw_rect(r, Color(0.08, 0.1, 0.14))
	var col := Color("#7FB8E0") if p.breath > 0.25 or fmod(_blink, 0.5) < 0.3 else UI.BAD
	draw_rect(Rect2(r.position, Vector2(floorf(w * clampf(p.breath, 0.0, 1.0)), 3)), col)
	_text(UI.font("small"), Vector2(r.position.x, r.position.y - 2), T.t("hud.breath"), UI.TEXT2, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, w)


func _project(world_pos: Vector3) -> Variant:
	if view == null or view.main_camera == null or not is_instance_valid(view.main_camera):
		return null
	var cam: Camera3D = view.main_camera
	if cam.is_position_behind(world_pos):
		return null
	var sp := cam.unproject_position(world_pos)
	var vs := Vector2(view.world_vp.size)
	if vs.x <= 0.0:
		return null
	return sp / vs * size


func _draw_enemy_bars(p: Player) -> void:
	for e in enemy_bars.keys():
		if not is_instance_valid(e) or e.dead:
			continue
		if e.global_position.distance_to(p.global_position) > 35.0:
			continue
		var sp: Variant = _project(e.global_position + Vector3(0, e.height + 0.35, 0))
		if sp == null:
			continue
		var w := 26.0 if not e.is_elite else 34.0
		var r := Rect2((sp as Vector2) - Vector2(w * 0.5, 0), Vector2(w, 3)).abs()
		r.position = r.position.floor()
		draw_rect(r.grow(1), UI.OUTLINE)
		draw_rect(r, Color(0.15, 0.1, 0.1))
		draw_rect(Rect2(r.position, Vector2(floorf(w * clampf(e.hp / maxf(e.hp_max, 1.0), 0.0, 1.0)), 3)), Color("#C02828") if not e.maculate else UI.VEIN)
		if e.is_elite:
			draw_rect(r.grow(2), UI.GOLD, false, 1.0)
			_text(UI.font("small"), r.position + Vector2(-10, -3), str(e.display_name), UI.GOLD, UI.SMALL, HORIZONTAL_ALIGNMENT_CENTER, w + 20)


func _draw_lock(p: Player) -> void:
	var t: Node3D = p.lock_target
	if t == null or not is_instance_valid(t):
		return
	var h := 1.2
	if "height" in t:
		h = float(t.height) * 0.6
	var sp: Variant = _project(t.global_position + Vector3(0, h, 0))
	if sp == null:
		return
	var c: Vector2 = (sp as Vector2).floor()
	var col := UI.EMBER
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner: Vector2 = c + (s as Vector2) * 8.0
		draw_rect(Rect2(corner.x - (3.0 if s.x > 0 else 0.0), corner.y, 4, 1), col)
		draw_rect(Rect2(corner.x, corner.y - (3.0 if s.y > 0 else 0.0), 1, 4), col)


func _draw_hold(p: Player, W: float, H: float) -> void:
	if p.interact_target == null or not p.interact_target.data.has("hold") or p.hold_interact_t <= 0.0:
		return
	var k := clampf(p.hold_interact_t / maxf(Interactions.hold_time(p.interact_target), 0.05), 0.0, 1.0)
	var r := Rect2(floorf(W * 0.5) - 20, floorf(H * 0.5) + 30, 40, 3)
	draw_rect(r.grow(1), UI.OUTLINE)
	draw_rect(Rect2(r.position, Vector2(floorf(40 * k), 3)), UI.EMBER)
