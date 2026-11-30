class_name OptionsMenu
extends UIScreen
## Opções (19.2) e acessibilidade (19.4), com remapeamento de teclas (4.7).

var tabs: TabContainer
var _rebind_action := ""
var _rebind_button: Button
var _keys_box: VBoxContainer


func _ready() -> void:
	build_frame(tr("OPT_TITLE"), Vector2(1180, 820))
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UITheme.apply_font(tabs, 20)
	body.add_child(tabs)
	_build_graphics()
	_build_camera()
	_build_controls()
	_build_audio()
	_build_game()
	_build_access()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UITheme.button(tr("MENU_BACK"), close, 220))
	body.add_child(row)


func _page(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	return vb


func _row(page: VBoxContainer, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := UITheme.label(text, 21)
	l.custom_minimum_size = Vector2(520, 0)
	h.add_child(l)
	page.add_child(h)
	return h


func _slider(page: VBoxContainer, text: String, key: String, min_v: float, max_v: float, step: float, fmt := "%.0f%%", mult := 100.0) -> void:
	var h := _row(page, text)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = float(Settings.get_value(key, min_v))
	s.custom_minimum_size = Vector2(360, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UITheme.label(fmt % (s.value * mult), 20, Mat.TEXT2)
	v.custom_minimum_size = Vector2(90, 0)
	s.value_changed.connect(func(val):
		v.text = fmt % (val * mult)
		Settings.set_value(key, val))
	h.add_child(s)
	h.add_child(v)


func _check(page: VBoxContainer, text: String, key: String) -> void:
	var h := _row(page, text)
	var c := CheckBox.new()
	c.button_pressed = bool(Settings.get_value(key, false))
	c.toggled.connect(func(on): Settings.set_value(key, on))
	h.add_child(c)


func _choice(page: VBoxContainer, text: String, key: String, labels: Array, values: Array) -> OptionButton:
	var h := _row(page, text)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(300, 44)
	for i in range(labels.size()):
		o.add_item(labels[i], i)
	var cur = Settings.get_value(key, values[0])
	o.selected = maxi(values.find(cur), 0)
	o.item_selected.connect(func(i): Settings.set_value(key, values[i]))
	h.add_child(o)
	return o


func _build_graphics() -> void:
	var p := _page(tr("OPT_GRAPHICS"))
	_choice(p, tr("OPT_STYLE"), "visual_style", [tr("OPT_STYLE_RETRO"), tr("OPT_STYLE_MODERN")], ["retro", "moderno"])
	_choice(p, tr("OPT_RETRO_LINES"), "retro_lines", [tr("OPT_RETRO_180"), tr("OPT_RETRO_240"), tr("OPT_RETRO_360")], [180, 240, 360])
	_check(p, tr("OPT_CRT"), "crt")
	var note := UITheme.label(tr("OPT_STYLE_NOTE"), 19, Mat.TEXT2)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(900, 0)
	p.add_child(note)
	p.add_child(HSeparator.new())
	_choice(p, tr("OPT_QUALITY"), "quality", [tr("OPT_LOW"), tr("OPT_MEDIUM"), tr("OPT_HIGH"), tr("OPT_ULTRA")], [0, 1, 2, 3])
	_slider(p, tr("OPT_RENDER_SCALE"), "render_scale", 0.5, 1.0, 0.05)
	_check(p, tr("OPT_VSYNC"), "vsync")
	_check(p, tr("OPT_FULLSCREEN"), "fullscreen")
	_check(p, tr("OPT_FXAA"), "fxaa")
	_check(p, tr("OPT_VOLUMETRIC"), "volumetric_fog")
	_check(p, tr("OPT_GRAIN"), "film_grain")


func _build_camera() -> void:
	var p := _page(tr("OPT_CAMERA"))
	_slider(p, tr("OPT_FOV"), "fov", 70.0, 110.0, 1.0, "%.0f°", 1.0)
	_slider(p, tr("OPT_HEADBOB"), "head_bob", 0.0, 1.0, 0.05)
	_slider(p, tr("OPT_SHAKE"), "shake", 0.0, 1.0, 0.05)
	_check(p, tr("OPT_TILT"), "tilt")
	_check(p, tr("OPT_WHIRL_SPIN"), "whirl_spin")


func _build_controls() -> void:
	var p := _page(tr("OPT_CONTROLS"))
	_slider(p, tr("OPT_SENS"), "mouse_sens", 0.1, 10.0, 0.1, "%.1f", 1.0)
	_slider(p, tr("OPT_PAD_SENS"), "pad_sens", 0.5, 6.0, 0.1, "%.1f", 1.0)
	_check(p, tr("OPT_INVERT_Y"), "invert_y")
	_choice(p, tr("OPT_DODGE_SCHEME"), "dodge_scheme", [tr("OPT_DODGE_SCHEME"), tr("OPT_DODGE_ALT")], ["space", "alt"])
	p.add_child(HSeparator.new())
	p.add_child(UITheme.label(tr("OPT_REBIND_HINT"), 19, Mat.TEXT2))
	_keys_box = VBoxContainer.new()
	p.add_child(_keys_box)
	_fill_keys()
	var reset := UITheme.button(tr("OPT_RESET_KEYS"), func():
		Settings.reset_keys()
		_fill_keys(), 320)
	p.add_child(reset)


func _fill_keys() -> void:
	clear(_keys_box)
	for action in Settings.REBINDABLE:
		var h := HBoxContainer.new()
		var l := UITheme.label(tr("ACTION_" + action), 20)
		l.custom_minimum_size = Vector2(520, 0)
		h.add_child(l)
		var b := Button.new()
		b.text = Settings.key_label(action)
		b.custom_minimum_size = Vector2(220, 40)
		b.pressed.connect(func():
			_rebind_action = action
			_rebind_button = b
			b.text = tr("OPT_PRESS_KEY"))
		h.add_child(b)
		_keys_box.add_child(h)


func _input(event: InputEvent) -> void:
	if _rebind_action == "" or not is_open:
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			_rebind_button.text = Settings.key_label(_rebind_action)
		else:
			Settings.rebind(_rebind_action, event)
			_rebind_button.text = Settings.key_label(_rebind_action)
		_rebind_action = ""
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		Settings.rebind(_rebind_action, event)
		_rebind_button.text = Settings.key_label(_rebind_action)
		_rebind_action = ""
		get_viewport().set_input_as_handled()


func _build_audio() -> void:
	var p := _page(tr("OPT_AUDIO"))
	_slider(p, tr("OPT_MASTER"), "vol_master", 0.0, 1.0, 0.05)
	_slider(p, tr("OPT_MUSIC"), "vol_music", 0.0, 1.0, 0.05)
	_slider(p, tr("OPT_SFX"), "vol_sfx", 0.0, 1.0, 0.05)
	_slider(p, tr("OPT_AMBIENCE"), "vol_ambience", 0.0, 1.0, 0.05)
	_slider(p, tr("OPT_VOICE"), "vol_voice", 0.0, 1.0, 0.05)
	_slider(p, tr("OPT_UI"), "vol_ui", 0.0, 1.0, 0.05)


func _build_game() -> void:
	var p := _page(tr("OPT_GAME"))
	# Mártir só pode ser escolhida no início da partida e não pode voltar (19.3).
	if Settings.difficulty() == "martir" and Game.state != Game.State.MENU:
		_row(p, tr("DIFFICULTY")).add_child(UITheme.label(tr("DIFF_MARTIR"), 21, Mat.BLOOD.lightened(0.3)))
	else:
		_choice(p, tr("DIFFICULTY"), "difficulty", [tr("DIFF_PEREGRINO"), tr("DIFF_PORTADOR")], ["peregrino", "portador"])
	_check(p, tr("OPT_DAMAGE_NUMBERS"), "damage_numbers")
	_check(p, tr("OPT_HINTS"), "hints")
	_check(p, tr("OPT_BARKS"), "barks")
	_check(p, tr("OPT_SUBTITLES"), "subtitles")
	_check(p, tr("OPT_SUSPICION_ICONS"), "suspicion_icons")
	_slider(p, tr("OPT_DAY_LENGTH"), "day_length_min", 8.0, 96.0, 4.0, "%.0f min", 1.0)


func _build_access() -> void:
	var p := _page(tr("OPT_ACCESS"))
	_check(p, tr("OPT_THICK_OUTLINES"), "thick_outlines")
	_check(p, tr("OPT_REDUCE_FX"), "reduce_fx")
	_check(p, tr("OPT_SLOW_MODE"), "slow_mode")
	_slider(p, tr("OPT_HUD_SCALE"), "hud_scale", 0.8, 1.5, 0.05)


func open_controls() -> void:
	open()
	tabs.current_tab = 2


func _on_close() -> void:
	Settings.save_settings()
