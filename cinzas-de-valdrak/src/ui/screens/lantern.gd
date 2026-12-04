## Lanterna de Vigília (17.8): menu radial com Descansar, Viajar, Atributos, Artefatos,
## Kit de Flecheiro e Esperar (e o Baú pessoal nas Lanternas de Brumavale, 10.18). Descansar cura, recarrega o Frasco, renasce inimigos comuns e salva.
class_name LanternScreen
extends UIScreen

var lid := ""
var ring: Control
var info: Label
var _t := 0.0


func _init() -> void:
	super()
	dim_bg = 0.5


func build() -> void:
	lid = str(data.get("id", ""))
	Audio.set_theme("lantern")
	ring = Control.new()
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)
	ring.draw.connect(_draw_ring)
	var t := UI.outlined(UI.title(self, str(data.get("name", T.t("lantern.title"))), 20, UI.EMBER), 3)
	t.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(t, -150, 18, 150, 44)
	info = UI.outlined(UI.label(self, "", UI.BODY, UI.TEXT2))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place(info, -200, -40, 200, -26)
	var opts := [["rest", T.t("lantern.rest"), _rest], ["travel", T.t("lantern.travel"), _travel], ["attributes", T.t("lantern.attributes"), _attrs],
		["artifacts", T.t("lantern.artifacts"), _artifacts], ["fletcher", T.t("lantern.fletcher"), _fletcher], ["wait", T.t("lantern.wait"), _wait]]
	if Game.region_id() == "brumavale":
		opts.append(["stash", T.t("lantern.stash"), _stash])
	for i in range(opts.size()):
		var o: Array = opts[i]
		var b := UI.button(self, str(o[1]), o[2])
		b.custom_minimum_size = Vector2(104, 20)
		b.set_meta("angle", -PI * 0.5 + TAU * i / opts.size())
		if o[0] == "fletcher" and not Game.inv.has("fletcher_kit"):
			b.disabled = true
			b.tooltip_text = T.t("lantern.need_fletcher")
		if o[0] == "travel" and Game.player and Game.player.in_combat():
			b.disabled = true
			b.tooltip_text = T.t("map.travel_alert")
		b.mouse_entered.connect(func(): info.text = T.t("lantern.tip." + str(o[0])))
		b.focus_entered.connect(func(): info.text = T.t("lantern.tip." + str(o[0])))
	_layout.call_deferred()
	if Game.main and Game.main.get("hud") != null:
		Game.main.hud.hint("rest")
	resized.connect(_layout)


func _layout() -> void:
	var c := size * 0.5 + Vector2(0, 6)
	var r := minf(size.x, size.y) * 0.3
	for ch in get_children():
		if ch is Button and ch.has_meta("angle"):
			var a: float = ch.get_meta("angle")
			ch.position = (c + Vector2(cos(a), sin(a)) * r - ch.custom_minimum_size * 0.5).floor()


func _process(delta: float) -> void:
	_t += delta
	if ring:
		ring.queue_redraw()


func _draw_ring() -> void:
	var c := size * 0.5 + Vector2(0, 6)
	var r := minf(size.x, size.y) * 0.3
	var fl := 0.85 + 0.1 * sin(_t * 8.0) + 0.05 * sin(_t * 21.0)
	for k in [r * 0.55, r * 0.4, r * 0.25]:
		ring.draw_circle(c, k * fl, Color(1.0, 0.65, 0.25, 0.06))
	ring.draw_arc(c, r, 0, TAU, 48, Color(0.95, 0.7, 0.3, 0.35), 1.0)
	ring.draw_rect(Rect2(c + Vector2(-5, -8), Vector2(11, 16)), Color("#1A1410"))
	ring.draw_rect(Rect2(c + Vector2(-3, -6), Vector2(7, 12)), Color(1.0, 0.72 * fl, 0.3 * fl))
	ring.draw_rect(Rect2(c + Vector2(-1, -4), Vector2(3, 7)), Color(1.0, 0.95, 0.7))


func _rest() -> void:
	Interactions.rest(lid)
	if Game.main and Game.main.has_method("fade"):
		Game.main.fade(0.6)
	Audio.stinger("lantern")
	info.text = T.t("world.rested")


func _travel() -> void:
	mgr.open("map", {"from_lantern": true})


func _attrs() -> void:
	mgr.open("character")


func _artifacts() -> void:
	mgr.open("artifacts", {"lantern": lid})


func _fletcher() -> void:
	mgr.open("craft", {"station": "fletcher_kit"})


func _wait() -> void:
	mgr.open("wait", {"lantern": lid})


func _stash() -> void:
	mgr.open("stash", {})


func _exit_tree() -> void:
	if Game.world and not Game.world.is_queued_for_deletion():
		Audio.set_theme(str(Game.world.data.get("env", {}).get("music", "brumavale")))


## Distâncias até as âncoras (as âncoras já definidas); o controle já está na árvore.
func _place(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
