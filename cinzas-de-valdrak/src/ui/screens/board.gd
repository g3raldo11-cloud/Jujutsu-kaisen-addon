## Quadro de Contratos da praça de Brumavale: 3 ofertas (caçada, coleta ou elite) da região do nível
## do jogador, renovadas a cada descanso numa Lanterna. Aceitar, ver o progresso e receber a recompensa
## (moedas, XP e às vezes um bônus: tintura, runa ou receita). Os contratos aceitos também aparecem no
## Diário (aba Contratos), que usa as funções estáticas daqui.
class_name BoardScreen
extends UIScreen

var list: VBoxContainer


func build() -> void:
	var c := window(T.t("board.title"), 520, 300)
	UI.wrap_label(c, T.t("board.help"), UI.SMALL, UI.TEXT2, 500)
	var sc := UI.scroll(c, Vector2(0, 236))
	UI.grow(sc, true, true)
	list = UI.vbox(sc, 4)
	UI.grow(list)
	if int(Game.state.get("bounty_offers_day", -1)) < 0:
		QuestSys.refresh_bounties()
	refresh()


func refresh() -> void:
	if list == null:
		return
	UI.clear(list)
	var bs: Array = Game.state.get("bounties", [])
	var order: Array = []
	for i in range(bs.size()):
		if bool(bs[i].get("accepted", false)):
			order.append(i)
	for i in range(bs.size()):
		if not bool(bs[i].get("accepted", false)):
			order.append(i)
	if order.is_empty():
		UI.wrap_label(list, T.t("board.empty"), UI.BODY, UI.DIM, 490)
		return
	for i in order:
		_card(int(i), bs[i])


func _card(i: int, b: Dictionary) -> void:
	var p := UI.panel(list, "dark", 5)
	var h := UI.hbox(p, 8)
	var v := UI.vbox(h, 1)
	UI.grow(v)
	var accepted := bool(b.get("accepted", false))
	var done := QuestSys.bounty_done(b)
	UI.label(v, bounty_title(b), UI.BODY + 1, UI.GOOD if accepted and done else (UI.EMBER if accepted else UI.TEXT))
	UI.wrap_label(v, bounty_text(b), UI.SMALL, UI.TEXT2, 360)
	UI.label(v, bounty_reward(b), UI.SMALL, UI.GOLD, "small")
	var bv := UI.vbox(h, 2)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	if not accepted:
		UI.button(bv, T.t("board.accept"), func():
			QuestSys.accept_bounty(i)
			Audio.ui("ui_page")
			refresh())
	elif done:
		UI.button(bv, T.t("board.claim"), func():
			if QuestSys.claim_bounty(i):
				Events.notify.emit(T.t("board.claimed"), "good")
			refresh())
	else:
		UI.label(bv, T.t("board.in_progress"), UI.SMALL, UI.TEXT2, "small")


# =============================================================== textos (também usados pelo Diário)
static func target_name(b: Dictionary) -> String:
	var tg := str(b.get("target", ""))
	match str(b.get("kind", "")):
		"hunt":
			return T.field("enemy", DB.enemies.get(tg, {}), "name")
		"gather":
			return DB.item_name(tg)
		"elite":
			return str(DB.elites_fixed.get(tg, {}).get("name", tg))
	return tg


static func bounty_title(b: Dictionary) -> String:
	return T.t("board.title." + str(b.get("kind", "hunt")), [target_name(b)])


static func bounty_text(b: Dictionary) -> String:
	var n := int(b.get("count", 1))
	var prog := int(b.get("progress", 0))
	match str(b.get("kind", "")):
		"gather":
			prog = mini(Game.inv.count(str(b.get("target", ""))), n)
			return T.t("board.text.gather", [n, target_name(b), prog, n])
		"elite":
			var ed: Dictionary = DB.elites_fixed.get(str(b.get("target", "")), {})
			var reg := T.field("region", DB.regions.get(str(ed.get("region", "")), {}), "name")
			return T.t("board.text.elite", [target_name(b), reg, T.t("board.done") if prog >= 1 else T.t("board.not_done")])
	var regs: Array = DB.enemies.get(str(b.get("target", "")), {}).get("regions", [])
	var where := ""
	if regs.size() > 0:
		where = T.field("region", DB.regions.get(str(regs[0]), {}), "name")
	return T.t("board.text.hunt", [n, target_name(b), where, mini(prog, n), n])


static func bounty_reward(b: Dictionary) -> String:
	var s := T.t("board.reward", [T.num(float(b.get("gold", 0))), T.num(float(b.get("xp", 0)))])
	if b.has("bonus"):
		s += " + " + T.t("board.bonus." + str(b["bonus"]))
	return s
