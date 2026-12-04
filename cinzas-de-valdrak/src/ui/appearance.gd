## Aparência do Portador (3.3): sexo do modelo, rosto (8), cabelo (10), pele (8), cicatrizes (6), voz (3).
## Converte as escolhas numa descrição de modelo voxel (Rig) com as cores da classe.
class_name Appearance
extends RefCounted

const SKIN := ["#F0D0B0", "#E0B890", "#C8A088", "#B08060", "#946848", "#7A5238", "#5E3E2A", "#46301F"]
const HAIR := [["#1A1410", false], ["#3A2A1E", false], ["#6A4A2A", false], ["#9A6A3A", false], ["#C8A060", false],
	["#B8B0A0", false], ["#7A2A1A", false], ["#2A2A2E", true], ["#5A4632", true], ["#E8E0D0", false]]
const EYES := ["#1A1418", "#3A5A7A", "#4A6A3A", "#6A4A2A", "#2A2A2E", "#7A6A4A", "#5A3A5A", "#8A8A90"]
const COUNTS := {"face": 8, "hair": 10, "skin": 8, "scars": 6, "voice": 3}


static func defaults() -> Dictionary:
	return {"sex": "m", "face": 0, "hair": 1, "skin": 2, "scars": 0, "voice": 0}


static func randomize_app() -> Dictionary:
	var a := defaults()
	a["sex"] = ["m", "f"][randi() % 2]
	for k in COUNTS.keys():
		a[k] = randi() % int(COUNTS[k])
	return a


## Visual vindo do equipamento (10.12): o tipo da armadura do peito (ou a aparência aplicada nele) e
## as tinturas em 2 canais (principal tinge o tecido; detalhe, o acabamento). A capa tinge o detalhe.
static func gear_dyes() -> Dictionary:
	var out := {}
	if Game.inv == null:
		return out
	var chest := Game.inv.equipped("chest")
	if not chest.is_empty():
		var at := str(chest.get("look", chest.get("type", "")))
		if at in ["chain", "plate"]:
			out["armor"] = at
		elif at == "leather":
			out["cloth"] = "#6A4A32"
		if chest.has("dye"):
			out["cloth"] = str(chest["dye"])
		if chest.has("dye2"):
			out["trim"] = str(chest["dye2"])
	var cape := Game.inv.equipped("cape")
	if cape.has("dye") and not out.has("trim"):
		out["trim"] = str(cape["dye"])
	return out


## Descrição para Models.character / Rig. "dyes" ({cloth, trim}) vem de gear_dyes().
static func desc(app: Dictionary, class_id: String, dyes: Dictionary = {}) -> Dictionary:
	var a := defaults()
	a.merge(app, true)
	var cls: Dictionary = DB.classes.get(class_id, {})
	var col := str(cls.get("color", "#5A4632"))
	var d := {
		"body": "human", "height": 1.78 if a["sex"] == "m" else 1.70, "girth": 1.0 if a["sex"] == "m" else 0.9,
		"skin": SKIN[clampi(int(a["skin"]), 0, 7)], "eyes": EYES[clampi(int(a["face"]), 0, 7)],
		"hair": HAIR[clampi(int(a["hair"]), 0, 9)][0], "cloth": Color(col).darkened(0.35).to_html(false),
		"trim": col, "metal": "#6A6670", "glow": "#F2B544",
	}
	var face := int(a["face"])
	if a["sex"] == "m" and face in [2, 5, 7]:
		d["beard"] = true
	if face == 6:
		d["glasses"] = true
	if int(a["scars"]) > 0:
		d["scar"] = true
		if int(a["scars"]) >= 4:
			d["face_paint"] = Color(SKIN[clampi(int(a["skin"]), 0, 7)]).darkened(0.35).to_html(false)
	if bool(HAIR[clampi(int(a["hair"]), 0, 9)][1]):
		d["hood"] = true
	match class_id:
		"warrior":
			d["armor"] = "chain"
			d["pauldrons"] = true
		"mage":
			d["hood"] = true
		"archer":
			d["fur"] = true
		"rogue":
			d["hood"] = true
			d["mask"] = "#2A2A2E" if int(a["scars"]) == 5 else null
			if d["mask"] == null:
				d.erase("mask")
		"cleric":
			d["shawl"] = true
		"necromancer":
			d["chains"] = false
			d["hood"] = true
	for k in ["cloth", "trim", "armor"]:
		if dyes.has(k):
			d[k] = str(dyes[k])
	if bool(a.get("hide_hood", false)):
		d.erase("hood")
		d.erase("mask")
	if bool(a.get("hide_cape", false)):
		d.erase("shawl")
		d.erase("fur")
	return d


static func voice_pitch(app: Dictionary) -> float:
	var v := int(app.get("voice", 0))
	var base := 1.0 if str(app.get("sex", "m")) == "m" else 1.25
	return base * [0.92, 1.0, 1.08][clampi(v, 0, 2)]
