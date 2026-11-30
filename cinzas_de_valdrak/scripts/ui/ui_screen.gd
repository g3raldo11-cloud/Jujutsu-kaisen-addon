class_name UIScreen
extends Control
## Base das telas que pausam o jogo (inventário, personagem, pausa...).

signal closed

var is_open := false
var panel: PanelContainer
var body: VBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UITheme.theme()


## Fundo escurecido + painel central com título.
func build_frame(title_text: String, size := Vector2(1100, 760)) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -size.x * 0.5
	panel.offset_right = size.x * 0.5
	panel.offset_top = -size.y * 0.5
	panel.offset_bottom = size.y * 0.5
	add_child(panel)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	if title_text != "":
		body.add_child(UITheme.title(title_text, 38))
		var sep := HSeparator.new()
		body.add_child(sep)


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	Game.open_menu(self)
	Audio.play("ui_open", -6.0, 0.0, "UI")
	_on_open()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	Game.close_menu(self)
	Audio.play("ui_close", -8.0, 0.0, "UI")
	_on_close()
	closed.emit()


func _on_open() -> void:
	pass


func _on_close() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func clear(c: Node) -> void:
	for ch in c.get_children():
		ch.queue_free()
