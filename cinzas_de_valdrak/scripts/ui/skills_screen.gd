class_name SkillsScreen
extends UIScreen
## Tela de Habilidades e Talentos (17.5): as 5 habilidades com nível de
## desbloqueio, grau atual (5 marcas), botão "+" e detalhes do grau atual e do
## próximo, com os modificadores dos graus 3 e 5.

var _points: Label
var _list: VBoxContainer
var _details: RichTextLabel
var _selected := WarriorKit.ABILITIES[0]


func _ready() -> void:
	build_frame(tr("SCREEN_SKILLS"), Vector2(1380, 820))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	var page := VBoxContainer.new()
	page.name = tr("SCREEN_SKILLS")
	tabs.add_child(page)
	_points = UITheme.label("", 22, Color("F2B544"))
	page.add_child(_points)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(560, 0)
	_list.add_theme_constant_override("separation", 8)
	cols.add_child(_list)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(_details)
	var talents := VBoxContainer.new()
	talents.name = tr("SCREEN_TALENTS")
	tabs.add_child(talents)
	talents.add_child(UITheme.label(tr("SCREEN_TALENTS_SOON"), 22, Mat.TEXT2))
	for branch in ["Bastião (defesa e escudo)", "Carniceiro (dano e sangramento)", "Senhor da Guerra (Fúria e controle)"]:
		talents.add_child(UITheme.label("• " + branch, 22))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UITheme.button(tr("SCREEN_CLOSE"), close, 220))
	body.add_child(row)


func _on_open() -> void:
	_refresh()


func _refresh() -> void:
	var st := Game.pdata.stats
	_points.text = tr("SCREEN_POINTS") % st.skill_points
	clear(_list)
	for i in range(WarriorKit.ABILITIES.size()):
		var id: String = WarriorKit.ABILITIES[i]
		var a := DataDB.get_ability(id)
		var rank := st.ability_rank(id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var key := Settings.key_label(HUD.ABILITY_KEYS[i])
		var b := Button.new()
		b.text = "[%s]  %s" % [key, String(a.get("nome", id))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(330, 50)
		if id == _selected:
			b.add_theme_color_override("font_color", Color("F2B544"))
		b.pressed.connect(func():
			_selected = id
			_refresh())
		h.add_child(b)
		var marks := ""
		for g in range(5):
			marks += UITheme.glyph("◆", "#") if g < rank else UITheme.glyph("◇", "·")
		var lock_txt := (tr("SCREEN_UNLOCK_AT") % int(a.get("nivel_desbloqueio", 1))) if rank == 0 else marks
		var ml := UITheme.label(lock_txt, 20 if rank == 0 else 24, Mat.TEXT2 if rank == 0 else Color("F2B544"))
		ml.custom_minimum_size = Vector2(150, 0)
		h.add_child(ml)
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(44, 44)
		plus.disabled = not st.can_rank_up(id)
		plus.pressed.connect(func():
			st.rank_up(id)
			Audio.play("ui_confirm", -4.0, 0.0, "UI")
			_selected = id
			_refresh())
		h.add_child(plus)
		_list.add_child(h)
	_show_details(_selected)


func _fmt_rank(d: Dictionary) -> String:
	var parts: Array = []
	for k in d.keys():
		if k in ["grau", "modificador"]:
			continue
		var v = d[k]
		var label := String(k).replace("_", " ")
		parts.append("%s: %s" % [label, str(v)])
	return ", ".join(parts)


func _show_details(id: String) -> void:
	var a := DataDB.get_ability(id)
	var st := Game.pdata.stats
	var rank := st.ability_rank(id)
	var cost: Dictionary = a.get("custo", {})
	var cost_txt := ""
	for k in cost.keys():
		cost_txt += "%s %s  " % [str(cost[k]), String(k).replace("_", " ")]
	var t := UITheme.bb("[color=#F2B544]%s[/color]" % a.get("nome", id), 30) + "\n"
	t += "[color=#A89F92]%s · Nv %d[/color]\n\n" % [", ".join(a.get("tipo", [])), int(a.get("nivel_desbloqueio", 1))]
	t += "%s\n\n" % a.get("descricao", "")
	t += "[b]%s:[/b] %s\n" % [tr("SCREEN_COST"), cost_txt]
	t += "[b]%s:[/b] %s s\n\n" % [tr("SCREEN_COOLDOWN"), str(a.get("recarga_s", 0))]
	var graus: Array = a.get("graus", [])
	for g in graus:
		var n := int(g["grau"])
		var col := "#E8DFCF" if n <= rank else "#6E665C"
		var arrow := UITheme.glyph("◀", "<")
		var tag := ("  [color=#F2B544]%s %s[/color]" % [arrow, tr("SCREEN_CURRENT_RANK")]) if n == rank else (("  [color=#A89F92]%s %s[/color]" % [arrow, tr("SCREEN_NEXT_RANK")]) if n == rank + 1 else "")
		t += "[color=%s]%s %d: %s[/color]%s\n" % [col, "Grau", n, _fmt_rank(g), tag]
		if g.has("modificador"):
			t += "[color=%s]    %s %s: %s[/color]\n" % [("#D4A23A" if n <= rank else "#5C5A57"), UITheme.glyph("✦", "*"), tr("SCREEN_MODIFIER"), String(g["modificador"]).replace("_", " ")]
	_details.text = t
