## Diário (17.7): Missões principais, Missões secundárias, Contratos, Escritos (notas lidas),
## Bestiário (página por inimigo encontrado; fraquezas e resistências após 10 mortes) e Tutoriais.
class_name JournalScreen
extends UIScreen

const PAGES := ["main", "side", "contracts", "notes", "bestiary", "tutorials"]

var page := "main"
var sel := ""
var list_box: VBoxContainer
var detail: VBoxContainer
var tab_btns := {}
var preview: Widgets.ModelPreview


func _init() -> void:
	super()
	tab_id = "journal"


func build() -> void:
	var c := window("", 600, 326)
	var tabs := UI.hbox(c, 2)
	for p in PAGES:
		var b := UI.button(tabs, T.t("journal.tab." + p), func(): _page(p), UI.SMALL)
		tab_btns[p] = b
	var row := UI.hbox(c, 6)
	UI.grow(row, true, true)
	var ls := UI.scroll(row, Vector2(190, 270))
	list_box = UI.vbox(ls, 1)
	UI.grow(list_box)
	var ds := UI.scroll(row, Vector2(0, 270))
	UI.grow(ds, true, true)
	detail = UI.vbox(ds, 3)
	UI.grow(detail)
	_page(str(data.get("page", "main")))


func _page(p: String) -> void:
	page = p
	sel = ""
	for k in tab_btns.keys():
		(tab_btns[k] as Button).add_theme_color_override("font_color", UI.EMBER if k == p else UI.TEXT2)
	refresh()


func refresh() -> void:
	if list_box == null:
		return
	UI.clear(list_box)
	UI.clear(detail)
	preview = null
	match page:
		"main", "side":
			_quests(page)
		"contracts":
			_contracts()
		"notes":
			_notes()
		"bestiary":
			_bestiary()
		"tutorials":
			_tutorials()


func _item(text: String, key: String, col: Color = UI.TEXT) -> void:
	var b := UI.button(list_box, text, func():
		sel = key
		Audio.ui("ui_page")
		_show(), UI.SMALL)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.x = 182
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_color_override("font_color", UI.EMBER if key == sel else col)


func _empty(text: String) -> void:
	UI.wrap_label(list_box, text, UI.SMALL, UI.DIM, 180)


func _show() -> void:
	UI.clear(list_box)
	UI.clear(detail)
	preview = null
	_rebuild_list_colors()
	match page:
		"main", "side":
			_quest_detail(sel)
		"contracts":
			_contract_detail(int(sel))
		"notes":
			_note_detail(sel)
		"bestiary":
			_beast_detail(sel)
		"tutorials":
			_tutorial_detail(sel)


func _rebuild_list_colors() -> void:
	UI.clear(list_box)
	match page:
		"main", "side":
			_quests(page, false)
		"contracts":
			_contracts(false)
		"notes":
			_notes(false)
		"bestiary":
			_bestiary(false)
		"tutorials":
			_tutorials(false)


# =============================================================== missões
func _quests(kind: String, auto: bool = true) -> void:
	var active: Array = []
	var done: Array = []
	for qid in QuestSys.active_list():
		if (str(DB.quests[qid].get("kind", "")) == "main") == (kind == "main"):
			active.append(qid)
	for qid in QuestSys.done_list():
		if DB.quests.has(qid) and (str(DB.quests[qid].get("kind", "")) == "main") == (kind == "main"):
			done.append(qid)
	if active.is_empty() and done.is_empty():
		_empty(T.t("journal.no_quests"))
		return
	var tracked := QuestSys.tracked()
	for qid in active:
		_item(("» " if qid == tracked else "") + T.field("quest", DB.quests[qid], "name"), qid)
	if done.size() > 0:
		UI.label(list_box, T.t("journal.completed"), UI.SMALL, UI.TEXT2, "small")
		for qid in done:
			_item(T.field("quest", DB.quests[qid], "name"), qid, UI.DIM)
	if auto and sel == "":
		sel = active[0] if active.size() > 0 else done[0]
		_show()


func _quest_detail(qid: String) -> void:
	var q: Dictionary = DB.quests.get(qid, {})
	if q.is_empty():
		return
	UI.title(detail, T.field("quest", q, "name"), 18)
	var rid_v: Variant = q.get("region", "")
	var q_region := str(rid_v) if rid_v != null else ""     # null: missão espalhada por várias regiões
	var reg: Dictionary = DB.regions.get(q_region, {})
	var reg_name := str(reg.get("name", "")) if not reg.is_empty() else T.t("journal.many_regions")
	UI.label(detail, T.t("journal.quest_meta", [T.t("journal.act", [int(q.get("act", 1))]), reg_name, int(q.get("level", 1))]), UI.SMALL, UI.TEXT2, "small")
	UI.wrap_label(detail, T.field("quest", q, "desc"), UI.BODY, UI.TEXT, 380)
	UI.hsep(detail)
	if QuestSys.is_done(qid):
		UI.label(detail, T.t("journal.quest_done"), UI.BODY, UI.GOOD)
	else:
		var stages: Array = q.get("stages", [])
		var cur := QuestSys.stage(qid)
		for i in range(mini(cur, stages.size())):
			UI.wrap_label(detail, "✓ " + str(stages[i].get("text", "")), UI.SMALL, UI.DIM, 380)
		var objs: Array = QuestSys.stage_def(qid).get("objectives", [])
		for oi in range(objs.size()):
			var done := QuestSys.objective_progress(qid, oi) >= QuestSys.objective_needed(objs[oi])
			UI.wrap_label(detail, ("✓ " if done else "• ") + QuestSys.objective_text(qid, oi), UI.BODY, UI.DIM if done else UI.EMBER, 380)
		var h := UI.hbox(detail, 4)
		if QuestSys.tracked() != qid:
			UI.button(h, T.t("journal.track"), func():
				QuestSys.set_tracked(qid)
				_show(), UI.SMALL)
		else:
			UI.label(h, T.t("journal.tracked"), UI.SMALL, UI.EMBER, "small")
		UI.button(h, T.t("journal.show_map"), func(): mgr.replace(self, "map", {"region": q_region if DB.regions.has(q_region) else Game.region_id()}), UI.SMALL)
	var rw: Dictionary = q.get("rewards", {})
	if not rw.is_empty():
		UI.hsep(detail)
		var parts: Array = []
		if rw.has("xp"):
			parts.append(T.t("journal.reward_xp", [T.num(float(rw["xp"]))]))
		if rw.has("gold"):
			parts.append(T.t("journal.reward_gold", [T.num(float(rw["gold"]))]))
		for it in rw.get("items", []):
			var iid := str(it[0]) if typeof(it) == TYPE_ARRAY else str(it)
			parts.append(DB.item_name(iid))
		if rw.has("artifact"):
			parts.append(T.field("artifact", DB.artifacts.get(str(rw["artifact"]), {}), "name"))
		UI.wrap_label(detail, T.t("journal.rewards") + " " + ", ".join(parts), UI.SMALL, UI.GOLD, 380)


# =============================================================== contratos
func _contracts(auto: bool = true) -> void:
	var bs: Array = Game.state.get("bounties", [])
	var any := false
	for i in range(bs.size()):
		var b: Dictionary = bs[i]
		if not bool(b.get("accepted", false)):
			continue
		any = true
		_item(BoardScreen.bounty_title(b), str(i), UI.GOOD if QuestSys.bounty_done(b) else UI.TEXT)
		if auto and sel == "":
			sel = str(i)
	if not any:
		_empty(T.t("journal.no_contracts"))
	elif auto:
		_show()


func _contract_detail(i: int) -> void:
	var bs: Array = Game.state.get("bounties", [])
	if i < 0 or i >= bs.size():
		return
	var b: Dictionary = bs[i]
	UI.title(detail, BoardScreen.bounty_title(b), 16)
	UI.wrap_label(detail, BoardScreen.bounty_text(b), UI.BODY, UI.TEXT, 380)
	UI.label(detail, BoardScreen.bounty_reward(b), UI.SMALL, UI.GOLD)
	if QuestSys.bounty_done(b):
		UI.label(detail, T.t("board.ready"), UI.BODY, UI.GOOD)


# =============================================================== escritos
func _notes(auto: bool = true) -> void:
	var read: Dictionary = Game.w().get("notes", {})
	if read.is_empty():
		_empty(T.t("journal.no_notes"))
		return
	for nid in read.keys():
		var n: Dictionary = DB.notes.get(str(nid), {})
		_item(str(n.get("title", nid)), str(nid))
		if auto and sel == "":
			sel = str(nid)
	if auto:
		_show()


func _note_detail(nid: String) -> void:
	var n: Dictionary = DB.notes.get(nid, {})
	UI.title(detail, str(n.get("title", "")), 16)
	var reg: Dictionary = DB.regions.get(str(n.get("region", "")), {})
	UI.label(detail, str(reg.get("name", "")), UI.SMALL, UI.TEXT2, "small")
	UI.wrap_label(detail, str(n.get("text", "")), UI.BODY, UI.TEXT, 380)


# =============================================================== bestiário
func _bestiary(auto: bool = true) -> void:
	var st: Dictionary = Game.state.get("stats", {})
	var seen: Dictionary = st.get("seen", {})
	var kills: Dictionary = st.get("kills", {})
	var ids: Array = []
	for eid in DB.enemies.keys():
		if seen.has(eid) or kills.has(eid):
			ids.append(eid)
	for bid in DB.bosses.keys():
		if kills.has(bid) or seen.has(bid):
			ids.append(bid)
	if ids.is_empty():
		_empty(T.t("journal.no_beasts"))
		return
	for eid in ids:
		var d: Dictionary = DB.enemies.get(eid, DB.bosses.get(eid, {}))
		_item(T.field("enemy", d, "name"), str(eid))
		if auto and sel == "":
			sel = str(eid)
	if auto:
		_show()


func _beast_detail(eid: String) -> void:
	var d: Dictionary = DB.enemies.get(eid, DB.bosses.get(eid, {}))
	if d.is_empty():
		return
	var h := UI.hbox(detail, 6)
	if d.has("model"):
		preview = Widgets.ModelPreview.new(80, 96)
		h.add_child(preview)
		preview.set_desc(d["model"])
	var v := UI.vbox(h, 2)
	UI.grow(v)
	UI.title(v, T.field("enemy", d, "name"), 18)
	UI.label(v, T.t("journal.family." + str(d.get("family", "other"))), UI.SMALL, UI.TEXT2, "small")
	var kills := int(Game.state["stats"].get("kills", {}).get(eid, 0))
	UI.label(v, T.t("journal.kills", [kills]), UI.SMALL, UI.TEXT2, "small")
	var lore_key := "bestiary." + eid
	UI.wrap_label(v, T.t(lore_key) if T.table.has(lore_key) else str(d.get("desc", d.get("intro", ""))), UI.BODY, UI.TEXT, 280)
	UI.hsep(detail)
	var need := 10
	if kills < need:
		UI.label(detail, T.t("journal.weak_locked", [need - kills]), UI.SMALL, UI.DIM)
		return
	var res: Dictionary = d.get("resist", {})
	var weak: Array = []
	var strong: Array = []
	for k in res.keys():
		var val := float(res[k])
		var s := "%s %s" % [T.t("dmg." + str(k)), T.pct(absf(val))]
		if val < 0.0:
			weak.append(s)
		elif val > 0.0:
			strong.append(s)
	UI.wrap_label(detail, T.t("journal.weak", [", ".join(weak) if weak.size() > 0 else "-"]), UI.BODY, UI.GOOD, 380)
	UI.wrap_label(detail, T.t("journal.strong", [", ".join(strong) if strong.size() > 0 else "-"]), UI.BODY, UI.BAD, 380)
	var wp: Dictionary = d.get("weakpoints", {})
	if not wp.is_empty():
		var parts: Array = []
		for k in wp.keys():
			parts.append("%s ×%s" % [T.t("journal.part." + str(k)), T.num(float(wp[k]), 1)])
		UI.wrap_label(detail, T.t("journal.weakpoints", [", ".join(parts)]), UI.BODY, UI.EMBER, 380)


# =============================================================== tutoriais
func _tutorials(auto: bool = true) -> void:
	var shown: Dictionary = Game.state.get("tutorial_hints", {})
	if shown.is_empty():
		_empty(T.t("journal.no_tutorials"))
		return
	for id in shown.keys():
		_item(T.t("hint_title." + str(id)), str(id))
		if auto and sel == "":
			sel = str(id)
	if auto:
		_show()


func _tutorial_detail(id: String) -> void:
	UI.title(detail, T.t("hint_title." + id), 16)
	var txt := T.t("hint." + id)
	for a in ["move_forward", "move_back", "move_left", "move_right", "attack", "block", "dodge", "interact", "sprint", "crouch", "jump", "inventory", "skills", "character", "map", "journal", "ability_1", "belt_1", "torch", "lock_on", "swap_weapons", "reload", "throw_stone"]:
		txt = txt.replace("{%s}" % a, InputSetup.binding_text(a))
	UI.wrap_label(detail, txt, UI.BODY, UI.TEXT, 380)
