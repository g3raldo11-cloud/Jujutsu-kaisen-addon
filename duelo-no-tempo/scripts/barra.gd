class_name BarraPixel
extends Control
## Barra de vida/experiência desenhada em pixels (sem borrão).

@export var maximo := 100.0
@export var cor_fundo := Color("2a2438")
@export var cor_borda := Color("120c1c")
@export var usar_cores_vida := true
@export var cor_fixa := Color("4ac3ff")

var valor := 100.0
var visivel := 100.0:
	set(v):
		visivel = v
		queue_redraw()


func definir(v: float, m: float, animar := true) -> void:
	maximo = maxf(1.0, m)
	valor = clampf(v, 0.0, maximo)
	if animar and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(self, "visivel", valor, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		visivel = valor


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, cor_borda)
	draw_rect(r.grow(-1), cor_fundo)
	var frac := clampf(visivel / maximo, 0.0, 1.0)
	var cor := cor_fixa
	if usar_cores_vida:
		if frac > 0.5:
			cor = Color("4cd964")
		elif frac > 0.2:
			cor = Color("ffcc33")
		else:
			cor = Color("ff4a4a")
	var w := floorf((size.x - 2.0) * frac)
	if w > 0:
		draw_rect(Rect2(1, 1, w, size.y - 2), cor)
		draw_rect(Rect2(1, 1, w, 1), cor.lightened(0.35))
		if size.y > 4:
			draw_rect(Rect2(1, size.y - 2, w, 1), cor.darkened(0.3))
