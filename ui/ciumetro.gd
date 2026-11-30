class_name Ciumetro
extends Control
## Ciúmetro (bíblia 5.3): um rolo de macarrão que "esquenta" com o ciúme da Dona Cida.

var valor := 20.0
var mostrado := 20.0
var glitch := false
var _tremor := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(70, 20)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func definir(v: int) -> void:
	if int(valor) != v:
		_tremor = 0.4
	valor = v


func _process(delta: float) -> void:
	mostrado = move_toward(mostrado, valor, delta * 60.0)
	_tremor = maxf(0.0, _tremor - delta)
	queue_redraw()


func _cor() -> Color:
	if glitch or valor >= 90:
		return Color("d7263d")
	if valor >= 70:
		return Color("f08a24")
	if valor >= 40:
		return Color("f2c14e")
	return Color("6dbf5a")


func _draw() -> void:
	var o := Vector2.ZERO
	if _tremor > 0.0 or glitch or valor >= 90:
		o = Vector2(randi_range(-1, 1), 0)
	var f := Tema.fonte_pequena if Tema.fonte_pequena else ThemeDB.fallback_font
	draw_string(f, o + Vector2(2, 7), "CIÚME" if not glitch else "CIÚME!!!", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Tema.MARROM)
	# cabos do rolo
	draw_rect(Rect2(o + Vector2(0, 12), Vector2(6, 4)), Color("b07a45"))
	draw_rect(Rect2(o + Vector2(62, 12), Vector2(6, 4)), Color("b07a45"))
	# corpo do rolo
	draw_rect(Rect2(o + Vector2(6, 9), Vector2(56, 10)), Color("e8c48f"))
	var cheio := 56.0 * clampf(mostrado / 100.0, 0.0, 1.0)
	if glitch:
		cheio = 56.0
	draw_rect(Rect2(o + Vector2(6, 9), Vector2(cheio, 10)), _cor())
	draw_rect(Rect2(o + Vector2(6, 9), Vector2(56, 10)), Tema.MARROM, false, 1.0)
	if glitch:
		draw_string(f, o + Vector2(20, 17), "999", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
