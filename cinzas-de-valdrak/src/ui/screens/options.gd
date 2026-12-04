## Opções (19.2 e 19.4): Gráficos, Câmera, Controles (com remapeamento total), Áudio, Jogo, Interface
## e Acessibilidade. Cada mudança é aplicada e salva na hora.
class_name OptionsScreen
extends UIScreen

const SECTIONS := ["graphics", "camera", "controls", "audio", "game", "interface", "accessibility"]
## [chave, tipo, parâmetros...]: bool | float(lo, hi, passo, porcentagem?) | opt([valores])
const ROWS := {
	"graphics": [["fullscreen", "bool"], ["vsync", "bool"], ["fps_limit", "opt", [30, 60, 120, 144, 0]],
		["quality", "opt", ["low", "medium", "high", "ultra"]], ["shadows", "bool"], ["view_distance", "float", 60.0, 300.0, 10.0, false],
		["outlines", "bool"], ["fog", "bool"], ["particles", "float", 0.0, 1.0, 0.1, true], ["internal_res", "opt", [180, 270, 360, 540]],
		["vertex_snap", "float", 0.0, 1.0, 0.05, true], ["dithering", "bool"], ["palette", "opt", ["default", "high_contrast"]],
		["brightness", "float", 0.5, 1.5, 0.05, true], ["gamma", "float", 0.7, 1.5, 0.05, true]],
	"camera": [["fov", "float", 70.0, 110.0, 1.0, false], ["head_bob", "float", 0.0, 1.0, 0.05, true],
		["shake", "float", 0.0, 1.0, 0.05, true], ["strafe_tilt", "bool"]],
	"controls": [["mouse_sens", "float", 0.2, 6.0, 0.1, false], ["invert_y", "bool"], ["pad_sens_x", "float", 0.5, 6.0, 0.1, false],
		["pad_sens_y", "float", 0.5, 6.0, 0.1, false], ["deadzone", "float", 0.05, 0.4, 0.01, true], ["vibration", "bool"],
		["aim_assist", "float", 0.0, 1.0, 0.05, true], ["lock_on", "bool"], ["toggle_sprint", "bool"], ["toggle_crouch", "bool"],
		["toggle_aim", "bool"], ["toggle_block", "bool"], ["dodge_scheme", "opt", ["space", "alt"]]],
	"audio": [["master", "float", 0.0, 1.0, 0.05, true], ["music", "float", 0.0, 1.0, 0.05, true], ["sfx", "float", 0.0, 1.0, 0.05, true],
		["voice", "float", 0.0, 1.0, 0.05, true], ["ui", "float", 0.0, 1.0, 0.05, true], ["ambience", "float", 0.0, 1.0, 0.05, true],
		["captions", "bool"]],
	"game": [["difficulty", "difficulty"], ["damage_numbers", "bool"], ["quest_markers", "bool"], ["player_voice", "bool"],
		["language", "opt", ["pt_BR"]], ["subtitles", "bool"], ["subtitle_size", "float", 0.75, 2.0, 0.05, true],
		["tutorial_hints", "bool"], ["enemy_alert_icons", "bool"]],
	"interface": [["ui_scale", "float", 0.8, 1.5, 0.1, true], ["minimal_hud", "bool"], ["hud_opacity", "float", 0.2, 1.0, 0.05, true],
		["compass", "bool"], ["enemy_bars", "bool"]],
	"accessibility": [["colorblind", "opt", ["off", "protanopia", "deuteranopia", "tritanopia"]], ["thick_outlines", "bool"],
		["outline_color", "opt", ["#120E12", "#E8DFCF", "#F2B544", "#C2307A", "#6FA8C9"]], ["reduce_effects", "bool"],
		["pause_on_menu", "bool"], ["slow_mode", "bool"], ["sound_indicators", "bool"]],
}
const PRESETS := {
	"low": {"shadows": false, "view_distance": 90.0, "particles": 0.4, "internal_res": 180, "fog": false},
	"medium": {"shadows": true, "view_distance": 140.0, "particles": 1.0, "internal_res": 270, "fog": true},
	"high": {"shadows": true, "view_distance": 200.0, "particles": 1.0, "internal_res": 360, "fog": true},
	"ultra": {"shadows": true, "view_distance": 280.0, "particles": 1.0, "internal_res": 540, "fog": true},
}

var section := "graphics"
var body: VBoxContainer
var tab_btns := {}
var _waiting := ""
var _wait_btn: Button


func build() -> void:
	section = str(data.get("tab", "graphics"))
	var c := window(T.t("options.title"), 470, 310)
	var tabs := UI.hbox(c, 2)
	for s in SECTIONS:
		var b := UI.button(tabs, T.t("options.tab." + s), func(): _tab(s), UI.SMALL)
		tab_btns[s] = b
	var sc := UI.scroll(c, Vector2(450, 236))
	UI.grow(sc, true, true)
	body = UI.vbox(sc, 2)
	UI.grow(body)
	var bot := UI.hbox(c, 4)
	UI.button(bot, T.t("options.reset"), func(): confirm(T.t("options.reset_confirm"), _reset), UI.SMALL)
	UI.grow(UI.spacer(bot))
	UI.button(bot, T.t("ui.back"), close, UI.SMALL)
	_tab(section)


func _tab(s: String) -> void:
	section = s
	_waiting = ""
	for k in tab_btns.keys():
		var b: Button = tab_btns[k]
		b.add_theme_color_override("font_color", UI.EMBER if k == s else UI.TEXT)
	refresh()


func refresh() -> void:
	if body == null:
		return
	UI.clear(body)
	var g := UI.grid(body, 3, 4)
	for row in ROWS[section]:
		_row(g, row)
	if section == "controls":
		UI.hsep(body)
		UI.label(body, T.t("options.bindings"), UI.BODY, UI.EMBER)
		var g2 := UI.grid(body, 4, 3)
		for action in InputSetup.REBINDABLE.keys():
			var an: String = T.t("action." + str(action)) if T.table.has("action." + str(action)) else str(InputSetup.REBINDABLE[action])
			UI.grow(UI.label(g2, an, UI.SMALL, UI.TEXT))
			var b := UI.button(g2, InputSetup.binding_text(action), Callable(), UI.SMALL)
			b.custom_minimum_size.x = 56
			b.pressed.connect(func(): _wait_for(action, b))
		UI.button(body, T.t("options.reset_bindings"), func():
			InputSetup.reset_bindings()
			refresh(), UI.SMALL)


func _row(g: GridContainer, row: Array) -> void:
	var key := str(row[0])
	var kind := str(row[1])
	var name_l := UI.label(g, T.t("opt.%s.%s" % [section, key]), UI.BODY, UI.TEXT)
	name_l.custom_minimum_size.x = 170
	var tip := "opt.%s.%s.tip" % [section, key]
	if T.table.has(tip):
		name_l.tooltip_text = T.t(tip)
		name_l.mouse_filter = Control.MOUSE_FILTER_STOP
	var val: Variant = Settings.g(section, key)
	match kind:
		"bool":
			UI.check(g, "", bool(val), func(v: bool): Settings.set_v(section, key, v))
			UI.spacer(g)
		"float":
			var vl := UI.label(null, "", UI.SMALL, UI.TEXT2, "small")
			var pct: bool = row[5]
			var fmt := func(x: float) -> String: return T.pct(x) if pct else T.num(x, 1 if float(row[4]) < 1.0 else 0)
			UI.slider(g, float(row[2]), float(row[3]), float(row[4]), float(val), func(v: float):
				Settings.set_v(section, key, v)
				vl.text = fmt.call(v), 150)
			vl.text = fmt.call(float(val))
			vl.custom_minimum_size.x = 40
			g.add_child(vl)
		"opt":
			var items: Array = []
			for v in row[2]:
				items.append([_val_name(key, v), v])
			UI.option(g, items, val, func(v): _set_opt(key, v))
			UI.spacer(g)
		"difficulty":
			var cur := str(Game.state.get("difficulty", val)) if Game.in_game else str(val)
			var items2: Array = []
			for d in ["pilgrim", "bearer", "martyr"]:
				if Game.in_game and d == "martyr" and cur != "martyr":
					continue
				items2.append([str(DB.cfg("difficulty.%s.name" % d, d)), d])
			var o := UI.option(g, items2, cur, func(v):
				Settings.set_v("game", "difficulty", str(v))
				if Game.in_game:
					Game.state["difficulty"] = str(v)
					Game.recompute())
			if Game.in_game and cur == "martyr":
				o.disabled = true
				o.tooltip_text = T.t("newgame.martyr_lock")
			UI.spacer(g)


func _val_name(key: String, v: Variant) -> String:
	match key:
		"fps_limit":
			return T.t("opt.val.unlimited") if int(v) == 0 else str(v)
		"internal_res":
			return "%d × %d" % [int(round(int(v) * 16.0 / 9.0)), int(v)]
		"outline_color":
			return T.t("opt.val.color_" + str(v).trim_prefix("#").to_lower())
		"language":
			return T.t("opt.val.pt_BR")
	return T.t("opt.val." + str(v))


func _set_opt(key: String, v: Variant) -> void:
	Settings.set_v(section, key, v)
	if section == "graphics" and key == "quality" and PRESETS.has(str(v)):
		var p: Dictionary = PRESETS[str(v)]
		for k in p.keys():
			Settings.set_v("graphics", k, p[k], false)
		Settings.save_file()
		refresh.call_deferred()


func _reset() -> void:
	Settings.reset_section(section)
	if section == "controls":
		InputSetup.reset_bindings()
	refresh()


func _wait_for(action: String, b: Button) -> void:
	_waiting = action
	_wait_btn = b
	b.text = T.t("options.press_key")


func on_input(e: InputEvent) -> bool:
	if _waiting == "":
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			_waiting = ""
			refresh()
			return true
		InputSetup.set_binding(_waiting, e)
		_waiting = ""
		refresh.call_deferred()
		return true
	if e is InputEventMouseButton and e.pressed:
		InputSetup.set_binding(_waiting, e)
		_waiting = ""
		refresh.call_deferred()
		return true
	return false
