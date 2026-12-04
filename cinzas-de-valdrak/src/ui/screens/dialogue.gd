## Diálogo (14.x): falas uma a uma com efeito de máquina de escrever, nome de quem fala, retrato
## do personagem, escolhas numeradas (as que não cumprem a condição não aparecem) e efeitos dos nós
## (missões, bandeiras, lojas, bancadas, finais).
class_name DialogueScreen
extends UIScreen

const CPS := 55.0

var npc := ""
var node_id := ""
var node: Dictionary = {}
var lines: Array = []
var line_i := 0
var shown := 0.0
var speaker_l: Label
var text_l: Label
var choices_box: VBoxContainer
var hint_l: Label
var portrait: Widgets.ModelPreview
var _choosing := false


func _init() -> void:
	super()
	dim_bg = 0.25
	force_pause = true


func build() -> void:
	npc = str(data.get("npc", ""))
	var start := QuestSys.dlg_begin(npc)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	choices_box = UI.vbox(box, 2)
	choices_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	choices_box.custom_minimum_size.x = 420
	var pan := UI.panel(box, "panel", 7)
	pan.custom_minimum_size = Vector2(600, 96)
	pan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := UI.hbox(pan, 8)
	var nd: Dictionary = DB.npcs.get(npc, {})
	if nd.has("model"):
		portrait = Widgets.ModelPreview.new(64, 80)
		portrait.spin = 0.0
		h.add_child(portrait)
		portrait.set_desc(nd["model"])
		portrait.pivot.rotation.y = 0.0
		portrait.cam.position = Vector3(0, portrait.rig.height * 0.85, portrait.rig.height * 1.1)
		portrait.cam.look_at_from_position(portrait.cam.position, Vector3(0, portrait.rig.height * 0.82, 0), Vector3.UP)
	var v := UI.vbox(h, 3)
	UI.grow(v, true, true)
	speaker_l = UI.title(v, "", 16)
	text_l = UI.wrap_label(v, "", 12, UI.TEXT, 500)
	UI.grow(text_l, true, true)
	hint_l = UI.label(v, T.t("dialogue.continue", [InputSetup.binding_text("interact")]), UI.SMALL, UI.DIM, "small")
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.spacer(box, 0, 8)
	Events.dialogue_started.emit(npc)
	if start == "":
		close.call_deferred()
		return
	_goto(start)


func _goto(nid: String) -> void:
	node_id = nid
	node = QuestSys.dlg_node(npc, nid)
	if node.is_empty():
		_end()
		return
	lines = node.get("lines", []).duplicate()
	if node.has("effects"):
		var extra := QuestSys.apply_effects(npc, node["effects"])
		if extra != "":
			var who := str(lines[-1][0]) if lines.size() > 0 else T.field("npc", DB.npcs.get(npc, {}), "name")
			lines.append([who, extra])
	line_i = 0
	_show_line()


func _show_line() -> void:
	UI.clear(choices_box)
	_choosing = false
	if line_i >= lines.size():
		_after_lines()
		return
	var ln: Array = lines[line_i]
	speaker_l.text = str(ln[0])
	text_l.text = str(ln[1])
	text_l.visible_characters = 0
	shown = 0.0
	hint_l.visible = true
	var nd: Dictionary = DB.npcs.get(npc, {})
	Audio.play("ui_page", null, -10.0, float(nd.get("voice", 1.0)))


func _after_lines() -> void:
	var ch := QuestSys.dlg_choices(npc, node_id)
	if ch.size() > 0:
		_choosing = true
		hint_l.visible = false
		for i in range(ch.size()):
			var c: Dictionary = ch[i]
			var b := UI.button(choices_box, "%d. %s" % [i + 1, str(c.get("text", ""))], func(): _choose(c))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size.x = 420
		(choices_box.get_child(0) as Button).grab_focus()
		return
	if node.has("next"):
		_goto(str(node["next"]))
		return
	_end()


func _choose(c: Dictionary) -> void:
	Audio.ui("ui_confirm")
	var keep := true
	if c.has("effects"):
		var e: Dictionary = c["effects"]
		var extra := QuestSys.apply_effects(npc, e)
		for k in ["open_shop", "open_station", "open_screen", "ending", "wait"]:
			if e.has(k):
				keep = false
		if extra != "" and keep:
			lines = [[T.field("npc", DB.npcs.get(npc, {}), "name").to_upper(), extra]]
			line_i = 0
			node = {"next": c.get("goto", node_id)} if c.has("goto") else {}
			_show_line()
			return
	if not keep:
		_end(false)
		return
	if c.has("goto"):
		_goto(str(c["goto"]))
	else:
		_end()


func _end(close_now: bool = true) -> void:
	Events.dialogue_finished.emit(npc)
	if close_now:
		close()
	else:
		close.call_deferred()


func _process(delta: float) -> void:
	if text_l == null or _choosing:
		return
	var total := text_l.get_total_character_count()
	if text_l.visible_characters >= 0 and text_l.visible_characters < total:
		shown += delta * CPS
		text_l.visible_characters = mini(int(shown), total)


func _advance() -> void:
	if _choosing:
		return
	var total := text_l.get_total_character_count()
	if text_l.visible_characters >= 0 and text_l.visible_characters < total:
		text_l.visible_characters = -1
		return
	line_i += 1
	_show_line()


func on_input(e: InputEvent) -> bool:
	if _choosing:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_9:
			var idx: int = e.keycode - KEY_1
			if idx < choices_box.get_child_count():
				(choices_box.get_child(idx) as Button).emit_signal("pressed")
			return true
		return false
	if (e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or e.is_action_pressed("jump")) and not e.is_echo():
		_advance()
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		return true
	return false


func back() -> bool:
	# ESC pula para as escolhas (não fecha no meio de uma cena com escolhas obrigatórias)
	if not _choosing:
		line_i = lines.size()
		_show_line()
		return false
	if npc == "_ending_choice":
		return false
	Events.dialogue_finished.emit(npc)
	return true
