extends Painel
## Opções: velocidade do texto, auto, volumes, tela cheia, pular só texto lido (bíblia 5.11).


func _init() -> void:
	super("Opções")
	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 12)
	grade.add_theme_constant_override("v_separation", 8)
	conteudo.add_child(grade)
	_deslizante(grade, "Velocidade do texto", "velocidade_texto", 10, 120, 5, " letras/s")
	_deslizante(grade, "Tempo do Auto", "auto_segundos", 1, 6, 0.5, " s")
	_deslizante(grade, "Música", "vol_musica", 0, 100, 5, "%")
	_deslizante(grade, "Efeitos", "vol_efeitos", 0, 100, 5, "%")
	_deslizante(grade, "Voz (blips)", "vol_voz", 0, 100, 5, "%")
	_marcador("Tela cheia", "tela_cheia")
	_marcador("Pular só texto já lido", "pular_so_lido")


func _deslizante(grade: GridContainer, rotulo: String, chave: String, minimo: float, maximo: float, passo: float, unidade: String) -> void:
	grade.add_child(Tema.rotulo(rotulo))
	var s := HSlider.new()
	s.min_value = minimo
	s.max_value = maximo
	s.step = passo
	s.value = float(SaveSystem.opcao(chave))
	s.custom_minimum_size = Vector2(220, 16)
	s.focus_mode = Control.FOCUS_NONE
	grade.add_child(s)
	var formato := "%d" if passo >= 1.0 else "%.1f"
	var v := Tema.rotulo((formato % s.value) + unidade)
	v.custom_minimum_size = Vector2(110, 0)
	grade.add_child(v)
	s.value_changed.connect(func(novo: float) -> void:
		v.text = (formato % novo) + unidade
		SaveSystem.definir_opcao(chave, novo))


func _marcador(rotulo: String, chave: String) -> void:
	var c := CheckBox.new()
	c.text = rotulo
	c.button_pressed = bool(SaveSystem.opcao(chave))
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(ligado: bool) -> void: SaveSystem.definir_opcao(chave, ligado))
	conteudo.add_child(c)
