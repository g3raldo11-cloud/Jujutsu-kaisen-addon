class_name Avatar
extends Node2D
## Personagem no mundo isométrico: anda de tile em tile, anima, pisca,
## e (nos matemáticos ainda não vencidos) mostra os olhos brilhando.

signal chegou

const FPS_ANDAR := 9.0

var id := "aluno"
var tile := Vector2i.ZERO
var direcao := "SE"
var andando := false
var caminho: Array = []
var velocidade := 118.0
var sprite: Sprite2D
var eh_jogador := false
var brilho_olhos := false
var marcador: Sprite2D
var nome_label: Label

var _t_anim := 0.0
var _t_piscar := 2.5
var _piscando := 0.0
var _falando := 0.0
var _t := 0.0
var _brilhos: Array = []
var _passo_som := 0.0


func configurar(id_: String, tile_: Vector2i, dir_: String) -> void:
	id = id_
	eh_jogador = id_ == "aluno"
	var meta: Dictionary = Jogo.personagens[id]
	sprite = Sprite2D.new()
	sprite.texture = load(Jogo.caminho_sprite_aluno() if eh_jogador else "res://assets/personagens/%s.png" % id)
	sprite.hframes = int(meta.quadros)
	sprite.centered = false
	sprite.offset = Vector2(-float(meta.pes[0]), -float(meta.pes[1]))
	add_child(sprite)
	tile = tile_
	position = Jogo.tile_para_tela(tile.x + 0.5, tile.y + 0.5)
	direcao = dir_
	_t_piscar = randf_range(1.5, 4.0)
	_t = randf() * 10.0
	if not eh_jogador:
		_criar_brilhos(meta)
	_atualizar_quadro()
	queue_redraw()


func _criar_brilhos(meta: Dictionary) -> void:
	var tex: Texture2D = load("res://assets/ui/brilho.png")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in 2:
		var s := Sprite2D.new()
		s.texture = tex
		s.material = mat
		s.scale = Vector2(0.22, 0.22)
		s.modulate = Color(meta.get("cor_brilho", "#ffffff"))
		s.visible = false
		add_child(s)
		_brilhos.append(s)


func _draw() -> void:
	# sombrinha oval nos pés (como nos hotéis em pixel)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2(0, 2), 15.0, Color(0, 0, 0, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _process(delta: float) -> void:
	_t += delta
	if andando:
		_andar(delta)
	else:
		_t_anim = 0.0
	if _falando > 0.0:
		_falando -= delta
	_t_piscar -= delta
	if _t_piscar <= 0.0:
		_piscando = 0.14
		_t_piscar = randf_range(2.5, 5.5)
	if _piscando > 0.0:
		_piscando -= delta
	# respiração (1 pixel)
	if not andando:
		sprite.position.y = -1.0 if fmod(_t, 1.8) < 0.9 else 0.0
	else:
		sprite.position.y = 0.0
	_atualizar_quadro()
	if marcador:
		marcador.position.y = -118.0 + sin(_t * 3.0) * 2.0


func _andar(delta: float) -> void:
	if caminho.is_empty():
		andando = false
		chegou.emit()
		return
	var prox: Vector2i = caminho[0]
	var alvo := Jogo.tile_para_tela(prox.x + 0.5, prox.y + 0.5)
	var dif := alvo - position
	_virar(dif)
	var passo := velocidade * delta
	if dif.length() <= passo:
		position = alvo
		tile = prox
		caminho.pop_front()
		if caminho.is_empty():
			andando = false
			_t_anim = 0.0
			chegou.emit()
	else:
		position += dif.normalized() * passo
	_t_anim += delta
	_passo_som -= delta
	if _passo_som <= 0.0 and eh_jogador:
		Som.tocar("passo", -14.0, randf_range(0.9, 1.1))
		_passo_som = 0.28


func _virar(dif: Vector2) -> void:
	if dif.length() < 0.01:
		return
	var frente := direcao in ["SE", "SW"]
	var direita := direcao in ["SE", "NE"]
	if dif.y > 0.5:
		frente = true
	elif dif.y < -0.5:
		frente = false
	if dif.x > 0.5:
		direita = true
	elif dif.x < -0.5:
		direita = false
	if frente:
		direcao = "SE" if direita else "SW"
	else:
		direcao = "NE" if direita else "NW"


func olhar_para(t: Vector2i) -> void:
	var a := Jogo.tile_para_tela(tile.x + 0.5, tile.y + 0.5)
	var b := Jogo.tile_para_tela(t.x + 0.5, t.y + 0.5)
	_virar(b - a)
	_atualizar_quadro()


func seguir(novo_caminho: Array) -> void:
	caminho = novo_caminho.duplicate()
	andando = not caminho.is_empty()
	if not andando:
		chegou.emit()


func falar(segundos := 1.5) -> void:
	_falando = segundos


func _atualizar_quadro() -> void:
	if sprite == null:
		return
	var q := 0
	if eh_jogador:
		var base := {"SE": 0, "NE": 7, "SW": 12, "NW": 17}
		var anda := {"SE": 3, "NE": 8, "SW": 13, "NW": 18}
		if andando:
			q = anda[direcao] + int(_t_anim * FPS_ANDAR) % 4
		else:
			q = base[direcao]
			if direcao == "SE":
				if _falando > 0.0 and int(_t * 8.0) % 2 == 0:
					q = 2
				elif _piscando > 0.0:
					q = 1
	else:
		var sw := direcao in ["SW", "NW"]
		var b := 4 if sw else 0
		if brilho_olhos and _falando <= 0.0:
			q = b + 3
		elif _falando > 0.0 and int(_t * 8.0) % 2 == 0:
			q = b + 2
		elif _piscando > 0.0:
			q = b + 1
		else:
			q = b
		_posicionar_brilhos(sw, q == b + 3)
	sprite.frame = q


func _posicionar_brilhos(sw: bool, ligado: bool) -> void:
	if _brilhos.is_empty():
		return
	var meta: Dictionary = Jogo.personagens[id]
	var olhos: Array = meta.olhos["SW" if sw else "SE"]
	for i in 2:
		var s: Sprite2D = _brilhos[i]
		s.visible = ligado
		if ligado:
			var p: Array = olhos[i]
			s.position = Vector2(float(p[0]), float(p[1])) + sprite.offset + sprite.position
			var pulso := 0.18 + 0.05 * sin(_t * 4.0 + i)
			s.scale = Vector2(pulso, pulso)


func definir_marcador(tipo: String) -> void:
	if marcador:
		marcador.queue_free()
		marcador = null
	if tipo == "":
		return
	marcador = Sprite2D.new()
	marcador.texture = load("res://assets/ui/marcador_%s.png" % tipo)
	marcador.position = Vector2(0, -118)
	add_child(marcador)


func area_clique() -> Rect2:
	return Rect2(position + Vector2(-16, -92), Vector2(32, 94))


func trocar_textura(caminho: String) -> void:
	sprite.texture = load(caminho)


## Pulinho de alegria (quando ganha algo).
func pular() -> void:
	var tw := create_tween()
	tw.tween_property(sprite, "position:y", -12.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
