extends Control
## Transição de batalha: faixas que fecham a tela vindo de lados alternados.

var progresso := 0.0:
	set(v):
		progresso = v
		queue_redraw()


func _draw() -> void:
	if progresso <= 0.0:
		return
	var n := 12
	var h := size.y / n
	var cor := Color(0.04, 0.03, 0.08)
	var brilho := Color(0.45, 0.95, 1.0)
	for i in n:
		var w := size.x * progresso
		var y := i * h
		if i % 2 == 0:
			draw_rect(Rect2(0, y, w, h + 1), cor)
			if progresso < 1.0:
				draw_rect(Rect2(w - 3, y, 3, h + 1), brilho)
		else:
			draw_rect(Rect2(size.x - w, y, w, h + 1), cor)
			if progresso < 1.0:
				draw_rect(Rect2(size.x - w, y, 3, h + 1), brilho)


func fechar(dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "progresso", 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished


func abrir(dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "progresso", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
