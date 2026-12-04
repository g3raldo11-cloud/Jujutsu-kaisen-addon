## Caixa de confirmação (Sim / Não) sobre qualquer tela.
class_name ConfirmScreen
extends UIScreen


func _init() -> void:
	super()
	dim_bg = 0.45


func build() -> void:
	var c := window(T.t("ui.confirm"), 220, 60, "dark")
	UI.wrap_label(c, str(data.get("text", "")), UI.BODY, UI.TEXT, 206)
	var h := UI.hbox(c, 6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var yes_t := str(data.get("yes_text", ""))
	var no_t := str(data.get("no_text", ""))
	UI.button(h, yes_t if yes_t != "" else T.t("ui.yes"), _yes)
	UI.button(h, no_t if no_t != "" else T.t("ui.no"), close)


func _yes() -> void:
	var cb: Variant = data.get("yes")
	close()
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call()
