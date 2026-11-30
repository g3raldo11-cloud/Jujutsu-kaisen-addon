class_name InventoryScreen
extends UIScreen
## Inventário (17.3), versão do Marco 1: equipamento atual, mochila com os itens
## coletados e detalhes com a descrição (lore) do item. Equipar, raridades e afixos
## chegam no Marco 2.

var _equip: VBoxContainer
var _bag: ItemList
var _details: RichTextLabel
var _footer: Label
var _ids: Array = []


func _ready() -> void:
	build_frame(tr("SCREEN_INVENTORY"), Vector2(1380, 820))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	cols.add_child(left)
	left.add_child(UITheme.title(tr("SCREEN_EQUIPPED"), 24, Mat.TEXT2))
	_equip = VBoxContainer.new()
	_equip.add_theme_constant_override("separation", 6)
	left.add_child(_equip)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(420, 0)
	cols.add_child(mid)
	mid.add_child(UITheme.title(tr("SCREEN_BACKPACK"), 24, Mat.TEXT2))
	_bag = ItemList.new()
	_bag.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bag.add_theme_font_size_override("font_size", 21)
	_bag.item_selected.connect(func(i): _show(String(_ids[i])))
	mid.add_child(_bag)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(_details)
	_footer = UITheme.label("", 21, Mat.TEXT2)
	body.add_child(_footer)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UITheme.button(tr("SCREEN_CLOSE"), close, 220))
	body.add_child(row)


func _on_open() -> void:
	var pd := Game.pdata
	var st := pd.stats
	clear(_equip)
	for slot in ["arma", "mao_secundaria", "peito", "pernas", "pes"]:
		if not st.equipment.has(slot):
			continue
		var id := String(st.equipment[slot])
		if slot in ["arma", "mao_secundaria"] and not pd.has_weapon:
			continue
		var b := Button.new()
		b.text = DataDB.item_name(id)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(380, 46)
		b.add_theme_color_override("font_color", Color("9A9A9A").lightened(0.3))
		b.pressed.connect(func(): _show(id))
		_equip.add_child(b)
	_bag.clear()
	_ids.clear()
	if pd.flask_max > 0:
		_ids.append("frasco_vigilante")
		_bag.add_item("%s  (%d/%d)" % [DataDB.item_name("frasco_vigilante"), pd.flask_charges, pd.flask_max])
	var keys: Array = pd.inventory.keys()
	keys.sort()
	for id in keys:
		_ids.append(id)
		_bag.add_item("%s  ×%d" % [DataDB.item_name(id), int(pd.inventory[id])])
	var lc := st.load_class()
	var lkey: String = {"leve": "LOAD_LIGHT", "media": "LOAD_MEDIUM", "pesada": "LOAD_HEAVY"}.get(lc, "LOAD_OVER")
	_footer.text = "%s     %s" % [tr("SCREEN_COINS") % pd.coins, tr("SCREEN_LOAD") % [tr(lkey), st.equip_weight(), st.carry_capacity()]]
	_details.text = ""
	if not _ids.is_empty():
		_bag.select(0)
		_show(String(_ids[0]))


func _show(id: String) -> void:
	var it := DataDB.get_item(id)
	var t := "[font_size=28][color=#C8C8C8]%s[/color][/font_size]\n" % it.get("nome", id)
	var typ := String(it.get("tipo", ""))
	t += "[color=#A89F92]%s%s[/color]\n\n" % [typ.capitalize(), ("  ·  Faixa %d  ·  Comum" % int(it["faixa"])) if it.has("faixa") else ""]
	if it.has("dano_base"):
		t += "Dano base: %s (%s)\nEscala: %s\nStamina: %s leve / %s pesado\n" % [str(it["dano_base"]), String(it.get("tipo_dano", "")), str(it.get("escala", {})), str(it.get("stamina_leve", "")), str(it.get("stamina_pesado", ""))]
	if it.has("estabilidade"):
		t += "Defesa: %s · Estabilidade: %s · Redução física: %d%%\n" % [str(it["defesa"]), str(it["estabilidade"]), int(float(it.get("reducao_fisica", 0)) * 100.0)]
	elif it.has("defesa"):
		t += "Defesa: %s · Material: %s\n" % [str(it["defesa"]), String(it.get("material", ""))]
	if it.has("cura"):
		t += "Cura: %s em %s s\n" % [str(it["cura"]), str(it.get("duracao_cura_s", 1))]
	if it.has("cura_pct_vida"):
		t += "Cura: %s%% da vida em %s s · recarrega nas Lanternas\n" % [str(it["cura_pct_vida"]), str(it.get("duracao_cura_s", 1.5))]
	if it.has("peso"):
		t += "Peso: %s kg\n" % str(it["peso"])
	if it.has("valor"):
		t += "Valor: %s moedas\n" % str(it["valor"])
	t += "\n[i][color=#A89F92]%s[/color][/i]" % it.get("descricao", "")
	_details.text = t
