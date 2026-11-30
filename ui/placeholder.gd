class_name Placeholder
extends RefCounted
## Arte provisória (bíblia 8): se a imagem não existe, o jogo desenha algo no lugar e continua rodando.

const CORES_LOCAL := {
	"padaria": Color("f3c98b"), "balcao": Color("f6b8c4"), "caixa": Color("d9c2e6"), "cozinha": Color("f0b27a"),
	"camara": Color("bcd7ea"), "arraia": Color("6a4c93"), "lanhouse": Color("4b4a6b"), "floricultura": Color("b6dba2"),
	"praca": Color("a8d5a2"), "fogueira": Color("c8553d"), "bar": Color("7d5a8c"), "galpao": Color("b07d48"),
	"casa": Color("c9b6a0"), "quintal": Color("9cc98a"), "escola": Color("e8e0d0"), "feira": Color("f2d27a"),
	"baile": Color("8a6bb1"), "rua": Color("b8c4cc"),
}
const LUZ_HORA := {"madrugada": 0.55, "manha": 1.0, "tarde": 0.85, "noite": 0.45}


static func textura_fundo(id: String) -> Texture2D:
	var caminho := "res://assets/fundos/%s.png" % id
	if ResourceLoader.exists(caminho):
		return load(caminho)
	return fundo_gerado(id)


static func fundo_gerado(id: String) -> Texture2D:
	if id == "preto" or id == "branco" or id == "":
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE if id == "branco" else Color(0.06, 0.04, 0.05))
		return ImageTexture.create_from_image(img)
	var base := Color("e6d2c0")
	for chave in CORES_LOCAL:
		if id.begins_with(chave):
			base = CORES_LOCAL[chave]
	var luz := 1.0
	for hora in LUZ_HORA:
		if id.ends_with(hora):
			luz = LUZ_HORA[hora]
	var g := Gradient.new()
	g.set_color(0, base.lightened(0.25) * Color(luz, luz, luz * 1.05))
	g.set_color(1, base.darkened(0.15) * Color(luz, luz, luz * 1.05))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 36
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	return t


static func nome_bonito(id: String) -> String:
	return id.replace("_", " ").capitalize()


## Personagem sem imagem: retângulo na cor dele com o nome e a emoção.
static func sprite(id: String, emocao: String) -> Control:
	var c := Control.new()
	c.size = Vector2(Elenco.SPRITE_W, Elenco.SPRITE_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := ColorRect.new()
	r.color = Elenco.cor(id)
	r.position = Vector2(70, 100)
	r.size = Vector2(100, 260)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(r)
	var cabeca := ColorRect.new()
	cabeca.color = Elenco.cor(id).lightened(0.35)
	cabeca.position = Vector2(90, 36)
	cabeca.size = Vector2(60, 60)
	cabeca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(cabeca)
	var l := Tema.rotulo("%s\n(%s)" % [Elenco.nome(id), emocao], 8, Tema.CREME)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(70, 130)
	l.size = Vector2(100, 40)
	c.add_child(l)
	return c
