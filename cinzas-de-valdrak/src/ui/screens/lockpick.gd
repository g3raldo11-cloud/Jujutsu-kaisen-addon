## Fechadura (15.8): gire a gazua com o mouse (ou analógico/setas) e segure para girar a fechadura.
## Na zona certa ela gira até o fim e abre; fora dela trava e vibra. Forçar quebra a gazua (50%).
## A zona é menor nas fechaduras difíceis e 40% maior com Mãos Leves (Ladino).
class_name LockpickScreen
extends UIScreen

const ZONES := {"simple": 0.32, "medium": 0.2, "hard": 0.11}

var it: Interactable
var difficulty := "simple"
var pick := 0.0          # -1..1 (esquerda..direita)
var target := 0.0
var zone := 0.2
var turn := 0.0          # 0..1
var strain := 0.0
var turning := false
var shake := 0.0
var view: Control
var info: Label
var count_l: Label
var done := false


func _init() -> void:
	super()
	force_pause = true


func build() -> void:
	it = data.get("it")
	difficulty = str(data.get("difficulty", "simple"))
	zone = float(ZONES.get(difficulty, 0.2))
	var cls: Dictionary = DB.classes.get(str(Game.state["player"]["class_id"]), {})
	for p in cls.get("passives", []):
		if str(p.get("id", "")) == "light_hands":
			zone *= 1.0 + float(p.get("lock_zone", 0.4))
	target = randf_range(-0.85, 0.85)
	var c := window(T.t("lock.title", [T.t("lock.diff." + difficulty)]), 300, 230, "dark")
	view = Control.new()
	view.custom_minimum_size = Vector2(280, 150)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.draw.connect(_draw_lock)
	view.gui_input.connect(_view_input)
	c.add_child(view)
	info = UI.wrap_label(c, T.t("lock.help"), UI.SMALL, UI.TEXT2, 280)
	count_l = UI.label(c, "", UI.SMALL, UI.EMBER, "small")
	_update_count()
	if Game.inv.count("lockpick") <= 0:
		info.text = T.t("lock.no_picks")
		info.add_theme_color_override("font_color", UI.BAD)
		done = true


func _update_count() -> void:
	count_l.text = T.t("lock.picks", [Game.inv.count("lockpick")])


func _view_input(e: InputEvent) -> void:
	if done:
		return
	if e is InputEventMouseMotion and not turning:
		pick = clampf(pick + e.relative.x * 0.006, -1.0, 1.0)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		turning = e.pressed


func on_input(e: InputEvent) -> bool:
	if done:
		return false
	if e.is_action("move_right") or e.is_action("move_left") or e.is_action("attack") or e.is_action("jump") or e.is_action("interact"):
		return true
	return false


func _process(delta: float) -> void:
	if done or view == null:
		return
	# teclado / controle
	var ax := Input.get_axis("move_left", "move_right")
	if absf(ax) > 0.1 and not turning:
		pick = clampf(pick + ax * delta * 0.9, -1.0, 1.0)
	var hold := turning or Input.is_action_pressed("jump") or Input.is_action_pressed("interact") or Input.is_action_pressed("move_forward")
	var dist := absf(pick - target)
	var allowed := 1.0 if dist <= zone * 0.5 else clampf(1.0 - (dist - zone * 0.5) * 2.2, 0.0, 0.95)
	if hold:
		turn = minf(turn + delta * 1.6, allowed)
		if turn >= 0.999:
			_success()
			return
		if turn >= allowed - 0.001 and allowed < 1.0:
			strain += delta
			shake = 1.0
			if strain > 0.7:
				_fail()
	else:
		turn = maxf(turn - delta * 2.5, 0.0)
		strain = maxf(strain - delta, 0.0)
		shake = 0.0
	view.queue_redraw()


func _success() -> void:
	done = true
	Audio.play("lockpick_click")
	info.text = T.t("lock.opened")
	if it != null and is_instance_valid(it):
		it.data["locked"] = ""
		it.label = T.t("prompt.open", [""])
		Interactions.open_chest(it, Game.player)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(close)


func _fail() -> void:
	strain = 0.0
	turn = 0.0
	if randf() < 0.5:
		Game.inv.remove("lockpick", 1)
		Audio.play("lockpick_break")
		info.text = T.t("lock.broke")
		_update_count()
		if Game.inv.count("lockpick") <= 0:
			done = true
			info.text = T.t("lock.no_picks")
	else:
		Audio.play("lockpick_click", null, -6.0, 0.7)
		info.text = T.t("lock.slipped")


func _draw_lock() -> void:
	var c := view.size * 0.5 + Vector2(0, 14)
	var sh := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	# corpo da fechadura
	view.draw_circle(c + sh, 52, Color("#2A2826"))
	view.draw_circle(c + sh, 48, Color("#5C5A57"))
	view.draw_circle(c + sh, 40, Color("#3A3836"))
	# cilindro que gira
	var rot := turn * PI * 0.5
	var key_pts := PackedVector2Array()
	for p in [Vector2(-3, -14), Vector2(3, -14), Vector2(3, 0), Vector2(6, 14), Vector2(-6, 14), Vector2(-3, 0)]:
		key_pts.append(c + sh + p.rotated(rot))
	view.draw_colored_polygon(key_pts, Color("#120E12"))
	# gazua
	var a := -PI * 0.5 + pick * PI * 0.5
	var tip := c + sh + Vector2(cos(a), sin(a)) * 8.0
	var end := c + sh + Vector2(cos(a), sin(a)) * 70.0
	view.draw_line(tip, end, Color("#C8C0B0"), 2.0)
	view.draw_line(end, end + Vector2(cos(a), sin(a)).rotated(0.5) * 8.0, Color("#C8C0B0"), 2.0)
	# tensor (girando)
	view.draw_line(c + sh + Vector2(0, 16).rotated(rot), c + sh + Vector2(0, 16).rotated(rot) + Vector2(36, 0).rotated(rot), Color("#8A8682"), 3.0)
	# barra de tensão
	var r := Rect2(10, view.size.y - 10, view.size.x - 20, 4)
	view.draw_rect(r, Color("#1C1713"))
	view.draw_rect(Rect2(r.position, Vector2(r.size.x * turn, 4)), UI.EMBER if strain <= 0.0 else UI.BAD)
