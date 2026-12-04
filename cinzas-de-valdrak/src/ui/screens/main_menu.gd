## Menu principal (17.8): Lanterna tremeluzindo na névoa, música tema e as opções Novo Jogo,
## Continuar, Carregar, Opções, Conquistas, Créditos e Sair.
class_name MainMenuScreen
extends UIScreen


func _init() -> void:
	super()
	can_close = false
	dim_bg = 0.0


func build() -> void:
	add_child(Widgets.MenuBackdrop.new())
	var v := UI.vbox(self, 2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	UI.spacer(v, 0, 26)
	var t := UI.outlined(UI.title(v, T.t("menu.title"), 40, UI.EMBER), 3)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st := UI.outlined(UI.label(v, T.t("menu.subtitle"), UI.BODY, UI.TEXT2))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var col := UI.vbox(null, 3)
	var box := HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	UI.spacer(box, 34, 0)
	var colv := UI.vbox(box, 0)
	colv.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.grow(colv, false, true)
	colv.add_child(col)
	UI.spacer(colv, 0, 40)
	var has_save := SaveSys.has_any()
	var cont := _btn(col, T.t("menu.continue"), _continue)
	cont.disabled = not has_save
	_btn(col, T.t("menu.new_game"), func(): mgr.open("new_game"))
	var ld := _btn(col, T.t("menu.load"), func(): mgr.open("load"))
	ld.disabled = not has_save
	_btn(col, T.t("menu.options"), func(): mgr.open("options"))
	_btn(col, T.t("menu.achievements"), func(): mgr.open("achievements"))
	_btn(col, T.t("menu.credits"), func(): mgr.open("credits"))
	_btn(col, T.t("menu.quit"), func(): get_tree().quit())
	if has_save:
		var lt := SaveSys.latest()
		var m: Dictionary = lt.get("meta", {})
		if not m.is_empty():
			var info := UI.outlined(UI.label(col, T.t("menu.last_save", [str(m.get("name", "")), T.field("class", DB.classes.get(str(m.get("class_id", "")), {}), "name"), int(m.get("level", 1))]), UI.SMALL, UI.TEXT2, "small"))
			info.custom_minimum_size.x = 150
	var ver := UI.outlined(UI.label(self, T.t("menu.version", [ProjectSettings.get_setting("application/config/version", "1.0")]), UI.SMALL, UI.DIM, "small"))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.offset_left = -160
	ver.offset_top = -16
	ver.offset_right = -6
	ver.offset_bottom = -3
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	Audio.set_theme("menu")


func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := UI.button(parent, text, cb, 12)
	b.custom_minimum_size = Vector2(130, 18)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


func _continue() -> void:
	var lt := SaveSys.latest()
	if lt.is_empty():
		return
	Game.main.load_game(int(lt["slot"]), str(lt["kind"]))


func refresh() -> void:
	UI.clear(self)
	build()
