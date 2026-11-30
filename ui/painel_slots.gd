extends Painel
## Salvar / carregar: 6 slots + autosave (só pra carregar).

var salvar := false


func _init(modo_salvar := false) -> void:
	salvar = modo_salvar
	super("Salvar" if modo_salvar else "Carregar")
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 6)
	conteudo.add_child(grade)
	var slots: Array[int] = [1, 2, 3, 4, 5, 6]
	if not salvar:
		slots.push_front(0)
	for slot in slots:
		var b := Tema.botao(_texto(slot), 16)
		b.custom_minimum_size = Vector2(262, 30 if not salvar else 36)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not salvar and not SaveSystem.existe(slot)
		b.pressed.connect(_usar.bind(slot))
		grade.add_child(b)


func _texto(slot: int) -> String:
	var nome := "Automático" if slot == 0 else "Slot %d" % slot
	if not SaveSystem.existe(slot):
		return "%s · vazio" % nome
	var d := SaveSystem.carregar_slot(slot)
	var data := str(d.get("salvo_em", "")).substr(0, 16).replace("T", " ")
	var dia := int(d.get("dia", 0))
	return "%s · %s · %s" % [nome, "Demo" if d.get("demo", false) else ("Prólogo" if dia == 0 else "Dia %d" % dia), data]


func _usar(slot: int) -> void:
	if salvar:
		hide()
		await get_tree().process_frame
		Roteiro.salvar(slot)
		fechar_painel()
	else:
		fechado.emit()
		queue_free()
		Roteiro.carregar(slot)
