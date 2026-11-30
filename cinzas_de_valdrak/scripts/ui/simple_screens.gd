class_name SimpleScreens
extends RefCounted
## Telas menores: menu da Lanterna (3.7), leitor de notas (Apêndice C) e pausa (17.8).


## Menu da Lanterna de Vigília: Descansar, Esperar, Viajar, Atributos, Artefatos.
class LanternMenu extends UIScreen:
	var lantern_id := ""
	var _box: VBoxContainer
	var _manager: Node

	func _init(manager: Node) -> void:
		super._init()
		_manager = manager

	func _ready() -> void:
		build_frame(tr("LANTERN_MENU_TITLE"), Vector2(620, 640))
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", 10)
		_box.alignment = BoxContainer.ALIGNMENT_CENTER
		body.add_child(_box)

	func open_for(id: String) -> void:
		lantern_id = id
		open()

	func _on_open() -> void:
		clear(_box)
		var lan = Game.world.lanterns.get(lantern_id) if Game.world else null
		if lan:
			_box.add_child(UITheme.label(lan.display_name, 22, Color("F2D08A")))
		_box.add_child(UITheme.button(tr("LANTERN_REST"), func():
			Game.world.rest_at(lantern_id)
			close(), 520))
		_box.add_child(UITheme.button(tr("LANTERN_WAIT"), func():
			Game.pdata.time_of_day = fposmod(Game.pdata.time_of_day + 1.0, 24.0)
			Events.notify.emit("%02d:00" % int(Game.pdata.time_of_day), Mat.TEXT2), 520))
		for id in Game.world.lanterns.keys():
			if id == lantern_id or not Game.world.lanterns[id].lit:
				continue
			var nm: String = Game.world.lanterns[id].display_name
			_box.add_child(UITheme.button(tr("LANTERN_TRAVEL_TO") % nm, func():
				if Game.world.travel_to(id):
					close(), 520))
		_box.add_child(UITheme.button(tr("LANTERN_ATTRIBUTES"), func():
			close()
			_manager.open_screen("character"), 520))
		var art := UITheme.button(tr("LANTERN_ARTIFACTS"), func(): pass, 520)
		art.disabled = true
		_box.add_child(art)
		_box.add_child(UITheme.button(tr("LANTERN_LEAVE"), close, 520))


## Leitor de notas: pergaminho manchado com o texto. +15 XP na primeira leitura.
class NoteReader extends UIScreen:
	var _title: Label
	var _text: RichTextLabel

	func _ready() -> void:
		build_frame("", Vector2(820, 640))
		var sb := UITheme.panel_box()
		sb.bg_color = Color("C8B48A")
		sb.border_color = Color("6B5236")
		panel.add_theme_stylebox_override("panel", sb)
		_title = UITheme.title("", 32, Color("3A2818"))
		body.add_child(_title)
		_text = RichTextLabel.new()
		_text.bbcode_enabled = true
		_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_text.add_theme_color_override("default_color", Color("2E2014"))
		_text.add_theme_font_size_override("normal_font_size", 26)
		body.add_child(_text)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(UITheme.button(tr("SCREEN_CLOSE"), close, 200))
		body.add_child(row)

	func open_note(id: String) -> void:
		for n in DataDB.world.get("notas", []):
			if String(n["id"]) == id:
				_title.text = String(n["titulo"])
				_text.text = "[i]%s[/i]" % String(n["texto"])
				open()
				Audio.play("paper", -4.0, 0.0, "UI")
				if not Game.pdata.notes_read.has(id):
					Game.pdata.notes_read.append(id)
					var xp := int(Balance.num("xp.nota_primeira_vez", 15))
					Game.give_xp(xp, "nota")
					Events.note_read.emit(id)
				return


## Pausa: Continuar, Opções, Controles, Salvar e Sair.
class PauseMenu extends UIScreen:
	var _manager: Node

	func _init(manager: Node) -> void:
		super._init()
		_manager = manager

	func _ready() -> void:
		build_frame(tr("MENU_PAUSED"), Vector2(560, 600))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 12)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		body.add_child(box)
		box.add_child(UITheme.button(tr("MENU_RESUME"), close, 460))
		box.add_child(UITheme.button(tr("MENU_OPTIONS"), func(): _manager.options.open(), 460))
		box.add_child(UITheme.button(tr("MENU_CONTROLS"), func(): _manager.options.open_controls(), 460))
		box.add_child(UITheme.button(tr("MENU_SAVE"), func():
			if Game.in_combat():
				Events.notify.emit(tr("MENU_CANT_SAVE_COMBAT"), Mat.TEXT2)
			elif SaveSystem.save_game():
				Events.notify.emit(tr("MENU_SAVED"), Mat.TEXT2), 460))
		box.add_child(UITheme.button(tr("MENU_QUIT_TO_MENU"), func():
			if not Game.in_combat():
				SaveSystem.save_game()
			close()
			Game.main.quit_to_menu(), 460))
