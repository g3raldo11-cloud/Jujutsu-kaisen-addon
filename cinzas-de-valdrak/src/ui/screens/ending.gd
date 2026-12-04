## Final (20.x): quadros do final escolhido, um por vez, depois os créditos e as opções de
## Novo Jogo+ ou voltar ao menu. Zerar desbloqueia o modo Brasa Única.
class_name EndingScreen
extends UIScreen

var slides: Array = []
var idx := -1
var _t := 0.0
var _label: Label
var _title: Label
var _box: VBoxContainer


func _init() -> void:
	super()
	can_close = false
	dim_bg = 1.0


func build() -> void:
	var e := QuestSys.ending_def(str(data.get("id", "")))
	slides = e.get("slides", []).duplicate()
	SaveSys.profile_set("game_beaten", true)
	var seen: Dictionary = SaveSys.profile().get("endings", {})
	seen[str(data.get("id", ""))] = true
	SaveSys.profile_set("endings", seen)
	Game.state["game_beaten"] = true
	_box = UI.vbox(self, 10)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = UI.outlined(UI.title(_box, str(e.get("name", "")), 30, UI.EMBER), 3)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label = UI.wrap_label(_box, "", 12, UI.TEXT, 420)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Audio.set_theme("lantern")
	_next()


func _next() -> void:
	idx += 1
	_t = 0.0
	if idx < slides.size():
		_label.text = str(slides[idx])
		_label.modulate.a = 0.0
		return
	_finish()


func _finish() -> void:
	UI.clear(_box)
	var t := UI.outlined(UI.title(_box, T.t("ending.the_end"), 30, UI.EMBER), 3)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l := UI.wrap_label(_box, T.t("ending.thanks"), UI.BODY, UI.TEXT2, 400)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := UI.hbox(_box, 8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.button(h, T.t("ending.credits"), func(): mgr.open("credits"))
	UI.button(h, T.t("ending.ng_plus"), func():
		Game.start_ng_plus()
		mgr.clear()
		Game.main.after_ng_plus())
	UI.button(h, T.t("ending.continue"), func():
		mgr.clear()
		Game.main.after_ending())
	UI.button(h, T.t("death.to_menu"), func():
		SaveSys.autosave()
		Game.main.quit_to_menu())
	slides = []
	idx = 99


func _process(delta: float) -> void:
	if idx < 0 or idx >= slides.size():
		return
	_t += delta
	_label.modulate.a = clampf(_t / 1.0, 0.0, 1.0) * clampf((7.0 - _t) / 0.8, 0.0, 1.0)
	if _t >= 7.0:
		_next()


func on_input(e: InputEvent) -> bool:
	if idx >= 0 and idx < slides.size() and (e.is_action_pressed("ui_accept") or e.is_action_pressed("attack") or (e is InputEventMouseButton and e.pressed)):
		if _t > 1.0:
			_next()
		return true
	return false
