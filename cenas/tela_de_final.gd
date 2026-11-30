extends Control
## Tela "Final X/7 — Nome" (bíblia 14). Clique leva aos créditos (ou ao menu, na demo).


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var info: Dictionary = Roteiro.get_meta("final", {"numero": 0, "variacao": "", "demo": true})
	var fundo := ColorRect.new()
	fundo.color = Color(0.12, 0.07, 0.09)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var n := int(info["numero"])
	var titulo := "Final %d/7 — %s" % [n, Elenco.FINAIS.get(n, "?")]
	if n == 0:
		titulo = "Continua no Arraiá..." if str(info.get("variacao", "")) == "continua" else "Fim da demonstração"
	var l := Tema.rotulo(titulo, 32, Tema.ROSA_CLARO, true)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)
	var sub := Tema.rotulo("(clique pra continuar)", 8, Tema.CREME)
	sub.position = Vector2(0, 300)
	sub.size = Vector2(640, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	Audio.tocar_musica("creditos")


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("avancar"):
		var info: Dictionary = Roteiro.get_meta("final", {"demo": true})
		var so_menu: bool = info.get("demo", true) or int(info.get("numero", 0)) == 0
		Transicao.trocar_cena("res://cenas/menu_principal.tscn" if so_menu else "res://cenas/creditos.tscn")
