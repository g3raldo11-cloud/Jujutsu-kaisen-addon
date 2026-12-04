## Quadro de Contratos da praça de Brumavale: missões do quadro (caçadas maiores, com recompensa
## em equipamento) e 3 ofertas (caçada, coleta ou elite) da região do nível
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
	# missões do quadro (doador "board"), oferecidas quando os requisitos estão prontos
	var qids: Array = []
	for qid in DB.quests.keys():
		var d: Dictionary = DB.quests[qid]
		if str(d.get("giver", "")) == "board" and (QuestSys.is_active(str(qid)) or QuestSys.available(str(qid))):
			qids.append(str(qid))
	qids.sort_custom(func(a, b): return int(DB.quests[a].get("level", 1)) < int(DB.quests[b].get("level", 1)))
	for qid in qids:
		_quest_card(qid, DB.quests[qid])
	var bs: Array = Game.state.get("bounties", [])
	var order: Array = []
	for i in range(bs.size()):
		if bool(bs[i].get("accepted", false)):
			order.append(i)
	for i in range(bs.size()):
		if not bool(bs[i].get("accepted", false)):
			order.append(i)
	if order.is_empty() and qids.is_empty():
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


## Cartão de uma missão do quadro: aceitar inicia a missão (ela segue pelo Diário).
func _quest_card(qid: String, d: Dictionary) -> void:
	var p := UI.panel(list, "dark", 5)
	var h := UI.hbox(p, 8)
	var v := UI.vbox(h, 1)
	UI.grow(v)
	var active := QuestSys.is_active(qid)
	UI.label(v, T.t("board.quest_title", [T.field("quest", d, "name"), int(d.get("level", 1))]), UI.BODY + 1, UI.EMBER if active else UI.TEXT)
	UI.wrap_label(v, T.field("quest", d, "desc"), UI.SMALL, UI.TEXT2, 360)
	UI.label(v, quest_reward(d.get("rewards", {})), UI.SMALL, UI.GOLD, "small")
	var bv := UI.vbox(h, 2)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	if active:
		UI.label(bv, T.t("board.in_progress"), UI.SMALL, UI.TEXT2, "small")
	else:
		UI.button(bv, T.t("board.accept"), func():
			QuestSys.start(qid)
			refresh())


# =============================================================== textos (também usados pelo Diário)
## Recompensa de uma missão, em uma linha.
static func quest_reward(r: Dictionary) -> String:
	var parts := PackedStringArray()
	if r.has("gold"):
		parts.append(T.t("board.r_gold", [T.num(float(r["gold"]))]))
	if r.has("xp"):
		parts.append(T.t("board.r_xp", [T.num(float(r["xp"]))]))
	if r.has("gear"):
		parts.append(T.t("board.r_gear." + str((r["gear"] as Dictionary).get("rarity", "rare"))))
	for pair in r.get("items", []):
		parts.append(DB.item_name(str(pair[0])))
	return T.t("board.r_prefix", [", ".join(parts)])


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
