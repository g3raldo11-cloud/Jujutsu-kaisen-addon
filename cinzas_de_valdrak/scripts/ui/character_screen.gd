class_name CharacterScreen
extends UIScreen
## Tela de Personagem (17.4): atributos com "+", Aplicar/Desfazer (5.8),
## status derivados com a fórmula no tooltip e estatísticas da partida.

var _header: Label
var _points: Label
var _attr_box: VBoxContainer
var _derived_box: VBoxContainer
var _stats_box: VBoxContainer


func _ready() -> void:
	build_frame(tr("SCREEN_CHARACTER"), Vector2(1320, 820))
	_header = UITheme.label("", 24, Mat.TEXT)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_header)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(560, 0)
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	left.add_child(UITheme.title(tr("SCREEN_ATTRIBUTES"), 26, Mat.TEXT2))
	_points = UITheme.label("", 22, Color("F2B544"))
	left.add_child(_points)
	_attr_box = VBoxContainer.new()
	_attr_box.add_theme_constant_override("separation", 6)
	left.add_child(_attr_box)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	btns.add_child(UITheme.button(tr("SCREEN_APPLY"), func():
		Game.pdata.stats.apply_pending()
		if Game.player:
			Game.player.hp = minf(Game.player.hp, Game.player.max_hp())
		_refresh(), 200))
	btns.add_child(UITheme.button(tr("SCREEN_UNDO"), func():
		Game.pdata.stats.undo_pending()
		_refresh(), 200))
	left.add_child(btns)
	left.add_child(HSeparator.new())
	left.add_child(UITheme.title(tr("SCREEN_STATS"), 24, Mat.TEXT2))
	_stats_box = VBoxContainer.new()
	left.add_child(_stats_box)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	cols.add_child(right)
	right.add_child(UITheme.title(tr("SCREEN_DERIVED"), 26, Mat.TEXT2))
	_derived_box = VBoxContainer.new()
	_derived_box.add_theme_constant_override("separation", 4)
	right.add_child(_derived_box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UITheme.button(tr("SCREEN_CLOSE"), close, 220))
	body.add_child(row)


func _on_open() -> void:
	_refresh()


func _on_close() -> void:
	# Pontos não confirmados voltam (Desfazer automático).
	if Game.pdata and Game.pdata.stats.has_pending():
		Game.pdata.stats.undo_pending()


func _refresh() -> void:
	var st := Game.pdata.stats
	var cls := DataDB.get_class_data(st.class_id)
	_header.text = "%s  ·  %s  ·  %s" % [String(cls.get("nome", "")), tr("SCREEN_LEVEL") % st.level, tr("SCREEN_XP") % [st.xp, st.xp_needed()]]
	_points.text = tr("SCREEN_POINTS") % st.attr_points
	clear(_attr_box)
	for a in Stats.ATTRS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var name_l := UITheme.label("%s  %s" % [tr("ATTR_" + a), tr("ATTR_%s_NAME" % a)], 22)
		name_l.custom_minimum_size = Vector2(260, 0)
		name_l.tooltip_text = tr("ATTR_%s_DESC" % a)
		name_l.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(name_l)
		var base := st.attr(a)
		var pend := int(st.pending.get(a, 0))
		var val_l := UITheme.label(str(base) + ("  (+%d)" % pend if pend > 0 else ""), 22, Color("F2B544") if pend > 0 else Mat.TEXT)
		val_l.custom_minimum_size = Vector2(110, 0)
		# Acima do limite suave o rendimento cai: mostra em cinza (5.2).
		if st.attr(a, true) > int(Balance.num("atributos.soft_cap_1", 40)):
			val_l.add_theme_color_override("font_color", Mat.TEXT2)
			val_l.tooltip_text = "Limite suave: acima de 40 cada ponto rende 50%; acima de 60, 25%."
			val_l.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(val_l)
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(44, 40)
		plus.disabled = st.attr_points <= 0
		plus.pressed.connect(func():
			st.allocate(a)
			Audio.play("ui_hover", -8.0, 0.0, "UI")
			_refresh())
		h.add_child(plus)
		var minus := Button.new()
		minus.text = "−"
		minus.custom_minimum_size = Vector2(44, 40)
		minus.disabled = pend <= 0
		minus.pressed.connect(func():
			st.unallocate(a)
			_refresh())
		h.add_child(minus)
		_attr_box.add_child(h)
	clear(_derived_box)
	var preview := st.has_pending()
	var rows := [
		["STAT_HP", st.max_hp(), st.max_hp(true), "%.0f", "100 + 12 × VIT + 5 × Nv"],
		["STAT_MANA", st.max_mana(), st.max_mana(true), "%.0f", "40 + 8 × INT + 2 × Nv"],
		["STAT_STAMINA", st.max_stamina(), st.max_stamina(true), "%.0f", "80 + 4 × RES"],
		["STAT_STAMINA_REGEN", st.stamina_regen(), st.stamina_regen(true), "%.1f/s", "30 + 0,5 × RES por segundo, após 0,8 s"],
		["STAT_MANA_REGEN", st.mana_regen(true), st.mana_regen(true, true), "%.1f/s", "1,5 + 0,12 × INT (dobra fora de combate)"],
		["STAT_DEFENSE", st.armor_defense(), st.armor_defense(), "%.1f", "Soma da defesa das peças de armadura"],
		["STAT_PF", st.physical_power(), st.physical_power(true), "%.1f", "Dano da arma × (1 + bônus de escala: máx(0, atributo − 10) × coef × 2,5%)"],
		["STAT_CRIT", st.crit_chance() * 100.0, st.crit_chance(true) * 100.0, "%.1f%%", "5% + 0,2% × DES + 0,3% × SOR (máx. 60%)"],
		["STAT_CRIT_DMG", st.crit_damage() * 100.0, st.crit_damage(true) * 100.0, "%.1f%%", "150% + 0,5% × SOR"],
		["STAT_POSTURE", st.max_posture(), st.max_posture(true), "%.1f", "20 + 1,0 × RES + Postura da armadura"],
		["STAT_CARRY", st.carry_capacity(), st.carry_capacity(true), "%.1f kg", "40 + 1,5 × FOR + 1,0 × RES"],
		["STAT_STATUS_RES", st.status_resist() * 100.0, st.status_resist(true) * 100.0, "%.1f%%", "0,8% × VIT (máx. 50%)"],
		["STAT_MACULA_RES", st.macula_resist() * 100.0, st.macula_resist(true) * 100.0, "%.1f%%", "0,5% × VIT + equipamentos (máx. 75%)"],
		["STAT_ITEM_FIND", st.item_find() * 100.0, st.item_find(true) * 100.0, "+%.0f%%", "+1% × SOR"],
	]
	for r in rows:
		var h := HBoxContainer.new()
		var l := UITheme.label(tr(r[0]), 21, Mat.TEXT2)
		l.custom_minimum_size = Vector2(330, 0)
		l.tooltip_text = String(r[4])
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(l)
		var now := String(r[3]) % float(r[1])
		var txt := now
		if preview and absf(float(r[2]) - float(r[1])) > 0.001:
			txt = "%s  %s  %s" % [now, UITheme.glyph("→", "»"), String(r[3]) % float(r[2])]
		var v := UITheme.label(txt, 21, Color("F2B544") if txt != now else Mat.TEXT)
		h.add_child(v)
		_derived_box.add_child(h)
	clear(_stats_box)
	var kills := 0
	for k in Game.pdata.kills.keys():
		kills += int(Game.pdata.kills[k])
	var secs := int(Game.pdata.play_time)
	for r in [[tr("STATS_KILLS"), str(kills)], [tr("STATS_DEATHS"), str(Game.pdata.deaths)], [tr("STATS_MAX_DMG"), str(Game.pdata.max_damage)], [tr("STATS_TIME"), "%d:%02d:%02d" % [secs / 3600, (secs / 60) % 60, secs % 60]]]:
		var h := HBoxContainer.new()
		var l := UITheme.label(r[0], 20, Mat.TEXT2)
		l.custom_minimum_size = Vector2(300, 0)
		h.add_child(l)
		h.add_child(UITheme.label(r[1], 20))
		_stats_box.add_child(h)
