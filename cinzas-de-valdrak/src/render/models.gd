## Biblioteca de modelos voxel gerados por código (personagens em partes articuladas, armas e cenário).
## Tudo é cacheado: cada combinação é construída uma vez por execução.
class_name Models
extends RefCounted

static var _cache: Dictionary = {}


static func C(s: Variant, fallback: Color = Color(0.5, 0.5, 0.5)) -> Color:
	if s == null or typeof(s) != TYPE_STRING or str(s) == "":
		return fallback
	return Color.html(str(s))


# =============================================================== personagens
## Proporções em voxels: perna, tronco, braço, cabeça [largura, altura, profundidade].
const BODIES := {
	"human": {"leg": [4, 12, 4], "torso": [10, 9, 5], "arm": [3, 11, 3], "head": [7, 7, 7], "units": 28},
	"child": {"leg": [3, 7, 3], "torso": [7, 6, 4], "arm": [2, 7, 2], "head": [7, 7, 7], "units": 20},
	"goblin": {"leg": [3, 6, 3], "torso": [8, 7, 5], "arm": [3, 9, 3], "head": [9, 8, 8], "units": 21},
	"ogre": {"leg": [6, 10, 6], "torso": [16, 13, 10], "arm": [6, 14, 6], "head": [7, 7, 7], "units": 30},
	"humanoid": {"leg": [4, 12, 4], "torso": [10, 9, 5], "arm": [3, 12, 3], "head": [7, 7, 7], "units": 28},
	"knight": {"leg": [4, 12, 5], "torso": [11, 10, 6], "arm": [4, 11, 4], "head": [7, 8, 7], "units": 30},
	"giantess": {"leg": [5, 13, 5], "torso": [11, 11, 6], "arm": [3, 15, 3], "head": [8, 8, 8], "units": 32},
	"bishop": {"leg": [4, 12, 4], "torso": [11, 11, 6], "arm": [3, 12, 3], "head": [7, 10, 7], "units": 33},
}


## Monta a descrição de um personagem: malhas das partes + posições das juntas (em metros).
static func character(desc: Dictionary, key: String = "") -> Dictionary:
	if key == "":
		key = JSON.stringify(desc)
	if _cache.has("ch|" + key):
		return _cache["ch|" + key]
	var body := str(desc.get("body", "human"))
	var out: Dictionary
	match body:
		"wolf":
			out = _quadruped(desc, false)
		"wolf_rider":
			out = _quadruped(desc, true)
		"spider":
			out = _spider(desc)
		_:
			out = _biped(desc)
	_cache["ch|" + key] = out
	return out


static func _biped(desc: Dictionary) -> Dictionary:
	var body := str(desc.get("body", "human"))
	var B: Dictionary = BODIES.get(body, BODIES["human"])
	var height := float(desc.get("height", 1.75))
	var vs := height / float(B["units"])
	var girth := float(desc.get("girth", 1.0))
	var skin := C(desc.get("skin"), Color("#C8A088"))
	var cloth := C(desc.get("cloth"), Color("#5A4632"))
	var metal := C(desc.get("metal"), Color("#7B7A82"))
	var trim := C(desc.get("trim"), metal.lightened(0.2))
	var eyes := C(desc.get("eyes"), Color("#1A1418"))
	var hair := C(desc.get("hair"), Color("#3A2A1E"))
	var ghost: bool = desc.get("ghost", false)
	var armor := str(desc.get("armor", ""))
	var robe: bool = body in ["bishop", "giantess"] or desc.get("hood", false) or desc.get("feather_cloak", false) and body == "human"
	if body == "knight" or desc.get("plates", false):
		armor = "plate"
	var torso_c := cloth
	if armor == "chain":
		torso_c = metal
	elif armor == "plate":
		torso_c = metal
	var lw: int = B["leg"][0]
	var lh: int = B["leg"][1]
	var ld: int = B["leg"][2]
	var tw: int = int(round(B["torso"][0] * girth))
	var th: int = B["torso"][1]
	var td: int = int(round(B["torso"][2] * girth))
	var aw: int = B["arm"][0]
	var ah: int = B["arm"][1]
	var hw: int = B["head"][0]
	var hh: int = B["head"][1]
	var hd: int = B["head"][2]
	if desc.get("big_arms", false):
		aw += 2
		ah += 2
	var parts := {}
	var seed_i := hash(JSON.stringify(desc))
	# pernas
	var leg := Vox.new(vs, seed_i)
	var pants := cloth.darkened(0.25) if armor != "plate" else metal.darkened(0.1)
	leg.box(0, 0, 0, lw - 1, lh - 1, ld - 1, pants, 0.08)
	var boot := Color("#2E2420") if armor != "plate" else metal.darkened(0.25)
	if body == "ogre" or body == "goblin":
		boot = skin.darkened(0.15)
	leg.box(0, 0, 0, lw - 1, 2, ld - 1, boot, 0.05)
	leg.box(0, 0, -1, lw - 1, 1, -1, boot)
	if robe:
		leg = Vox.new(vs, seed_i)
		leg.box(0, 0, 0, lw - 1, lh - 1, ld - 1, cloth.darkened(0.35))
	parts["leg_l"] = leg.build(Vector3(lw / 2.0, lh, ld / 2.0))
	parts["leg_r"] = parts["leg_l"]
	# tronco
	var tor := Vox.new(vs, seed_i + 1)
	tor.box(0, 0, 0, tw - 1, th - 1, td - 1, torso_c, 0.1 if armor == "chain" else 0.05)
	if body == "ogre":
		tor.ellipsoid(tw / 2.0 - 0.5, th * 0.38, -1.0, tw * 0.42, th * 0.36, 2.5, skin.lightened(0.05), 0.05)
		tor.box(0, th - 4, 0, tw - 1, th - 1, td - 1, skin, 0.06)
		if desc.has("cloth"):
			tor.box(0, 0, -2, tw - 1, 2, td, cloth, 0.06)
	elif body == "goblin":
		tor.box(0, th - 2, 0, tw - 1, th - 1, td - 1, skin, 0.05)
		tor.box(1, 0, -1, tw - 2, 3, td, cloth, 0.08)
	tor.box(0, 1, -1, tw - 1, 1, td, Color("#2A1E16"))  # cinto
	if armor == "plate":
		tor.box(1, th - 3, -1, tw - 2, th - 2, -1, trim)
		tor.box(tw / 2, 2, -1, tw / 2, th - 3, -1, trim)
	if desc.get("apron", false):
		tor.box(1, -3, -1, tw - 2, th - 3, -1, Color("#6B5A48"), 0.05)
	if desc.get("shawl", false) or desc.get("feather_cloak", false):
		var sc := Color("#2B2A2E") if desc.get("feather_cloak", false) else cloth.lightened(0.15)
		tor.box(-1, th - 3, 0, tw, th - 1, td, sc, 0.12)
		tor.box(-1, 2, td, tw, th - 1, td, sc, 0.12)
	if desc.get("chains", false):
		for i in range(0, tw, 2):
			tor.put(i, th - 2 - (i % 4) / 2, -1, Color("#4A4850"))
	if str(desc.get("backpack", "")) == "bombs":
		tor.box(1, 2, td, tw - 2, th - 2, td + 2, Color("#4B3A2C"))
		tor.ellipsoid(tw / 2.0, th - 1.0, td + 2.0, 1.5, 1.5, 1.5, Color("#1E1A22"))
	if desc.get("wraps", false):
		for y in range(0, th, 3):
			tor.box(0, y, -1, tw - 1, y, -1, C(desc.get("trim"), trim))
	if robe:
		for y in range(-lh, 0):
			var grow := int((-y) / 4)
			tor.box(-grow, y, -grow, tw - 1 + grow, y, td - 1 + grow, cloth.darkened(0.05 if y % 3 else 0.12))
		if desc.has("trim"):
			tor.box(tw / 2, -lh, -1 - lh / 4, tw / 2, th - 2, -1 - lh / 4, C(desc["trim"]))
	if desc.get("seaweed", false):
		for i in range(6):
			var sx := int(tor.hash3(i, 1, 2) * tw)
			tor.box(sx, int(tor.hash3(i, 2, 3) * th * 0.6), -1, sx, th - 1, -1, Color("#2E4A2C"))
	if ghost:
		tor = _ghostify(tor)
	parts["torso"] = tor.build(Vector3(tw / 2.0, 0, td / 2.0))
	# braços
	var arm := Vox.new(vs, seed_i + 2)
	var sleeve := torso_c if armor != "" else cloth
	if body in ["ogre", "goblin"]:
		sleeve = skin
	arm.box(0, 0, 0, aw - 1, ah - 1, aw - 1, sleeve, 0.06)
	arm.box(0, 0, 0, aw - 1, 2, aw - 1, skin if armor != "plate" else metal.darkened(0.2))
	var pauld := str(desc.get("pauldrons", ""))
	if (pauld != "" and pauld != "false") or armor == "plate":
		var pc := Color("#6A6670") if pauld == "stone" else trim
		arm.box(-1, ah - 3, -1, aw, ah, aw, pc, 0.06)
	if desc.get("big_arms", false):
		arm.box(-1, 3, -1, aw, 6, aw, skin.darkened(0.08))
	if ghost:
		arm = _ghostify(arm)
	parts["arm_l"] = arm.build(Vector3(aw / 2.0, ah, aw / 2.0))
	parts["arm_r"] = parts["arm_l"]
	# cabeça
	parts["head"] = _head(desc, body, hw, hh, hd, vs, skin, cloth, metal, eyes, hair, ghost, seed_i)
	# armas e escudo
	var wpn := str(desc.get("weapon", ""))
	if desc.get("spear", false):
		wpn = "spear"
	if wpn != "":
		parts["weapon"] = held_weapon(wpn, vs * (1.4 if body in ["goblin", "child"] else 1.0))
	var sh := str(desc.get("shield", ""))
	if desc.get("candle", false):
		parts["offhand"] = prop_mesh("candle_hand")
	elif desc.get("doll", false):
		parts["offhand"] = prop_mesh("doll")
	elif sh != "":
		parts["offhand"] = shield_mesh(sh, vs * (1.4 if body == "goblin" else 1.0))
	elif wpn == "bow":
		parts["offhand"] = held_weapon("shortbow", vs * 1.5)
		parts.erase("weapon")
	# juntas (em metros), origem nos pés
	var hip_y := lh * vs
	var joints := {
		"leg_l": Vector3((-tw / 4.0 - 0.3) * vs, hip_y, 0), "leg_r": Vector3((tw / 4.0 + 0.3) * vs, hip_y, 0),
		"torso": Vector3(0, hip_y, 0), "head": Vector3(0, th * vs, 0),
		"arm_l": Vector3(-(tw / 2.0 + aw / 2.0) * vs, (th - 0.5) * vs, 0), "arm_r": Vector3((tw / 2.0 + aw / 2.0) * vs, (th - 0.5) * vs, 0),
		"hand": Vector3(0, -(ah - 1) * vs, 0),
	}
	return {"kind": "biped", "parts": parts, "joints": joints, "height": height, "vs": vs, "body": body, "robe": robe}


static func _ghostify(v: Vox) -> Vox:
	var g := Vox.new(v.vs, v.seed_val)
	for k in v.cells.keys():
		var c: Color = v.palette[v.cells[k]]
		var l := c.get_luminance()
		g.put(k.x, k.y, k.z, Color(0.3 + l * 0.4, 0.55 + l * 0.4, 0.75 + l * 0.25))
	return g


static func _head(desc: Dictionary, body: String, hw: int, hh: int, hd: int, vs: float, skin: Color, cloth: Color, metal: Color, eyes: Color, hair: Color, ghost: bool, seed_i: int) -> ArrayMesh:
	var h := Vox.new(vs, seed_i + 3)
	var helm := str(desc.get("helmet", ""))
	h.box(0, 0, 0, hw - 1, hh - 1, hd - 1, skin, 0.04)
	var ey := int(hh * 0.5)
	var ex := int(hw * 0.25)
	if body == "bishop" or desc.has("mask"):
		var mk := C(desc.get("mask"), Color("#E8DFCF"))
		h.box(0, 0, 0, hw - 1, hh - 1, 0, mk)
		h.box(1, 0, -1, hw - 2, hh - 3, -1, mk)
		# mitra
		h.box(1, hh, 1, hw - 2, hh + 4, hd - 2, C(desc.get("cloth"), Color("#2B2A2E")))
		h.box(hw / 2, hh, 0, hw / 2, hh + 3, 0, C(desc.get("trim"), Color("#D4A23A")))
	else:
		h.box(ex - 1, ey + 1, 0, hw - ex, ey + 1, 0, skin.darkened(0.12))  # sobrancelha
		h.put(ex, ey, 0, eyes)
		h.put(hw - 1 - ex, ey, 0, eyes)
		h.box(ex + 1, 1, 0, hw - 2 - ex, 1, 0, skin.darkened(0.35))  # boca
	if body == "goblin":
		h.box(hw / 2, ey - 2, -2, hw / 2, ey - 1, -1, skin.darkened(0.1))  # nariz
		for side in [-1, 1]:
			var x0: int = -1 if side < 0 else hw
			for i in range(4):
				var xx: int = x0 + side * i
				h.box(xx, ey + i / 2, hd / 2 - 1, xx, ey + 1 + i / 2, hd / 2, skin.darkened(0.05))
		h.box(ex - 1, 0, -1, hw - ex, 0, -1, Color("#E8E0C8"))
		h.erase(hw / 2, 0, -1)
	if body == "ogre":
		h.put(1, 1, -1, Color("#E8E0C8"))
		h.put(hw - 2, 1, -1, Color("#E8E0C8"))
		h.put(1, 2, -1, Color("#E8E0C8"))
		h.put(hw - 2, 2, -1, Color("#E8E0C8"))
		h.box(1, ey + 1, -1, hw - 2, ey + 1, -1, skin.darkened(0.3))
	if desc.has("face_paint"):
		h.box(0, ey + 1, -1, hw - 1, ey + 1, -1, C(desc["face_paint"]))
	if desc.has("paint"):
		h.box(hw / 2, 0, -1, hw / 2, hh - 1, -1, C(desc["paint"]))
	if desc.get("scar", false):
		for i in range(3):
			h.put(ex + i - 1, ey + 1 - i, -1, skin.darkened(0.4))
	if desc.get("beard", false):
		h.box(0, -2, -1, hw - 1, ey - 2, 0, hair, 0.08)
		h.box(0, -2, 0, hw - 1, ey - 2, 1, hair, 0.08)
		h.box(2, 1, -1, hw - 3, 1, -1, skin.darkened(0.3))
	if desc.get("glasses", false):
		h.box(ex - 1, ey, -2, hw - ex, ey, -2, Color("#B8A050"))
	if desc.get("goggles", false):
		h.box(0, ey - 1, -2, hw - 1, ey + 1, -2, Color("#3A2E24"))
		h.box(ex, ey, -2, ex, ey, -2, Color("#8FC0D0"))
		h.box(hw - 1 - ex, ey, -2, hw - 1 - ex, ey, -2, Color("#8FC0D0"))
	if desc.get("beak_mask", false):
		h.box(1, ey - 3, -1, hw - 2, ey + 1, -1, Color("#E8DFCF"))
		h.box(hw / 2 - 1, ey - 3, -4, hw / 2 + 1, ey - 1, -2, Color("#E8DFCF"))
		h.box(0, hh - 2, 0, hw - 1, hh, hd - 1, Color("#141218"))
		h.box(-1, hh, -1, hw, hh, hd, Color("#141218"))
	# cabelo / elmo
	match helm:
		"pot":
			h.box(-1, hh - 2, -1, hw, hh, hd, metal, 0.08)
			h.box(-1, hh - 3, -1, hw, hh - 3, -1, metal.darkened(0.2))
		"hood":
			h.box(-1, hh - 2, -1, hw, hh, hd, cloth.darkened(0.1), 0.06)
			h.box(-1, 0, 1, -1, hh, hd, cloth.darkened(0.1))
			h.box(hw, 0, 1, hw, hh, hd, cloth.darkened(0.1))
			h.box(0, 0, hd, hw - 1, hh, hd, cloth.darkened(0.1))
		"tin_crown":
			for i in range(0, hw + 2, 2):
				h.box(i - 1, hh, -1, i - 1, hh + 2, -1, Color("#D4B040"))
			h.box(-1, hh, -1, hw, hh, hd, Color("#B8A050"))
		"bird_skull":
			h.box(0, hh, 0, hw - 1, hh + 2, hd - 1, Color("#E8E0C8"))
			h.box(hw / 2, hh, -3, hw / 2, hh + 1, -1, Color("#E8E0C8"))
			h.put(2, hh + 1, -1, Color("#141218"))
			h.put(hw - 3, hh + 1, -1, Color("#141218"))
		"miner_candle":
			h.box(-1, hh - 1, -1, hw, hh, hd, Color("#5A4632"))
			h.box(hw / 2, hh + 1, 1, hw / 2, hh + 2, 1, Color("#F0E8C8"))
			h.put(hw / 2, hh + 3, 1, Color("#FFB040"))
		_:
			if body in ["human", "child", "humanoid", "giantess"] and not desc.get("hood", false) and not desc.get("beak_mask", false):
				h.box(-1, hh - 2, 0, hw, hh, hd, hair, 0.08)
				h.box(-1, 2, hd - 2, hw, hh, hd, hair, 0.08)
				if desc.get("seaweed", false) or body == "giantess":
					for i in range(0, hw + 1, 2):
						h.box(i - 1, -4 - (i % 3), hd - 1, i - 1, hh, hd, Color("#2E4A2C"))
			if desc.get("hood", false):
				h.box(-1, hh - 2, -1, hw, hh + 1, hd, cloth, 0.06)
				h.box(-1, 0, 0, -1, hh, hd, cloth)
				h.box(hw, 0, 0, hw, hh, hd, cloth)
				h.box(0, 0, hd, hw - 1, hh, hd, cloth)
	if desc.get("chef_hat", false):
		h.box(0, hh, 1, hw - 1, hh + 3, hd - 2, Color("#C8C0B0"))
	if desc.get("bucket_helm", false):
		h.box(-1, 0, -1, hw, hh + 1, hd, metal, 0.06)
		h.box(1, ey, -2, hw - 2, ey, -2, Color("#141218"))
	if desc.get("crown", false):
		for i in range(0, hw + 2, 2):
			h.box(i - 1, hh, -1, i - 1, hh + 2 + (i % 4) / 2, -1, Color("#B8901A") if body != "knight" else C(desc.get("glow"), Color("#C2307A")))
		h.box(-1, hh, -1, hw, hh, hd, Color("#8A7030"))
	if body == "knight":
		var mt := C(desc.get("metal"), Color("#6A6670"))
		h.box(-1, -1, -1, hw, hh, hd, mt, 0.05)
		h.box(1, ey, -2, hw - 2, ey, -2, C(desc.get("glow"), Color("#8A4AB8")) if desc.get("hollow", true) else Color("#141218"))
		h.box(hw / 2, hh, 0, hw / 2, hh + 2, hd - 1, C(desc.get("trim"), Color("#A08A5A")))
	if ghost:
		h = _ghostify(h)
	return h.build(Vector3(hw / 2.0, 0, hd / 2.0))


static func _quadruped(desc: Dictionary, rider: bool) -> Dictionary:
	var height := float(desc.get("height", 0.9))
	if rider:
		height = 1.0
	var vs := height / 12.0
	var fur := C(desc.get("fur"), Color("#5C5A57"))
	var eyes := C(desc.get("eyes"), Color("#7CFF6A"))
	var seed_i := hash(JSON.stringify(desc))
	var parts := {}
	var b := Vox.new(vs, seed_i)
	b.box(0, 0, 0, 5, 5, 13, fur, 0.12)
	b.box(0, 5, 0, 5, 6, 5, fur.lightened(0.05), 0.1)  # cernelha
	if desc.has("crystal"):
		var cc := C(desc["crystal"])
		for i in range(4):
			b.box(2, 6, 2 + i * 3, 3, 7 + i % 2, 2 + i * 3, cc)
	parts["torso"] = b.build(Vector3(3, 0, 7))
	var hd := Vox.new(vs, seed_i + 1)
	hd.box(0, 0, 0, 4, 4, 4, fur, 0.1)
	hd.box(1, 0, -3, 3, 2, -1, fur.darkened(0.1))
	hd.put(2, 2, -4, Color("#141218"))
	hd.box(1, 0, -3, 3, 0, -3, Color("#E8E0C8"))
	hd.put(1, 3, -1, eyes)
	hd.put(3, 3, -1, eyes)
	hd.box(0, 5, 2, 0, 6, 3, fur.darkened(0.15))
	hd.box(4, 5, 2, 4, 6, 3, fur.darkened(0.15))
	parts["head"] = hd.build(Vector3(2.5, 0, 4))
	var lg := Vox.new(vs, seed_i + 2)
	lg.box(0, 0, 0, 1, 6, 1, fur.darkened(0.1), 0.08)
	parts["leg_fl"] = lg.build(Vector3(1, 7, 1))
	var tl := Vox.new(vs, seed_i + 3)
	tl.box(0, 0, 0, 1, 1, 5, fur, 0.1)
	parts["tail"] = tl.build(Vector3(1, 1, 0))
	var joints := {
		"torso": Vector3(0, 6 * vs, 0), "head": Vector3(0, 4 * vs, -7.5 * vs), "tail": Vector3(0, 4.5 * vs, 7 * vs),
		"leg_fl": Vector3(-2 * vs, 1 * vs, -5 * vs), "leg_fr": Vector3(2 * vs, 1 * vs, -5 * vs),
		"leg_bl": Vector3(-2 * vs, 1 * vs, 5 * vs), "leg_br": Vector3(2 * vs, 1 * vs, 5 * vs),
	}
	var out := {"kind": "quad", "parts": parts, "joints": joints, "height": height, "vs": vs, "body": "wolf"}
	if rider:
		var gob := _biped({"body": "goblin", "height": 1.0, "skin": desc.get("skin", "#5E7A3A"), "cloth": desc.get("cloth", "#6B5038"), "eyes": desc.get("eyes", "#7CFF6A"), "weapon": desc.get("weapon", "spear"), "helmet": "pot"})
		out["rider"] = gob
		out["height"] = height + 0.8
	return out


static func _spider(desc: Dictionary) -> Dictionary:
	var height := float(desc.get("height", 0.9))
	var vs := height / 10.0
	var shell := C(desc.get("shell"), Color("#1C1A20"))
	var marks := C(desc.get("marks"), Color("#DCEBF2"))
	var eyes := C(desc.get("eyes"), Color("#6FA8C9"))
	var seed_i := hash(JSON.stringify(desc))
	var parts := {}
	var b := Vox.new(vs, seed_i)
	b.ellipsoid(5, 5, 9, 5, 4.2, 5.5, shell, 0.12)       # abdômen
	b.ellipsoid(5, 4, 1.5, 3.2, 2.6, 3.2, shell.lightened(0.05), 0.1)  # cefalotórax
	for i in range(3):
		b.box(4, 9, 6 + i * 2, 6, 9, 6 + i * 2, marks)
	for i in range(4):
		b.put(3 + i, 5, -2, eyes)
	b.put(4, 6, -1, eyes)
	b.put(6, 6, -1, eyes)
	b.box(4, 2, -2, 4, 3, -3, shell.darkened(0.3))
	b.box(6, 2, -2, 6, 3, -3, shell.darkened(0.3))
	parts["torso"] = b.build(Vector3(5, 0, 5))
	var lg := Vox.new(vs, seed_i + 1)
	lg.line(Vector3(0, 0, 0), Vector3(4, 3, 0), 0.5, shell.lightened(0.08))
	lg.line(Vector3(4, 3, 0), Vector3(8, -4, 0), 0.5, shell.lightened(0.08))
	parts["leg"] = lg.build(Vector3(0, 0, 0))
	var joints := {"torso": Vector3(0, 4 * vs, 0)}
	for i in range(4):
		joints["leg_l%d" % i] = Vector3(-2.5 * vs, 3.5 * vs, (-1.5 + i * 1.2) * vs)
		joints["leg_r%d" % i] = Vector3(2.5 * vs, 3.5 * vs, (-1.5 + i * 1.2) * vs)
	return {"kind": "spider", "parts": parts, "joints": joints, "height": height, "vs": vs, "body": "spider"}


# =============================================================== armas
## Arma segurada por um personagem (cabo na origem, lâmina para +Y).
static func held_weapon(kind: String, vs: float) -> ArrayMesh:
	var key := "hw|%s|%.4f" % [kind, vs]
	if _cache.has(key):
		return _cache[key]
	var v := Vox.new(vs, hash(kind))
	var wood := Color("#5A4632")
	var iron := Color("#8A8A92")
	match kind:
		"knife", "dagger":
			v.box(0, -1, 0, 0, 1, 0, wood)
			v.box(0, 2, 0, 0, 6, 0, iron)
			v.box(-1, 2, 0, 1, 2, 0, iron.darkened(0.3))
		"spear":
			v.box(0, -8, 0, 0, 16, 0, wood)
			v.box(0, 17, 0, 0, 20, 0, iron)
			v.box(-1, 17, 0, 1, 18, 0, iron)
		"club", "log_club":
			v.box(0, -2, 0, 0, 4, 0, wood)
			v.ellipsoid(0, 9, 0, 2.2, 5, 2.2, wood.lightened(0.1), 0.1)
		"cleaver", "gate_cleaver":
			v.box(0, -2, 0, 0, 3, 0, wood)
			v.box(0, 4, -1, 0, 14, 5, iron.darkened(0.1), 0.06)
		"femur_staff", "totem_staff":
			v.box(0, -10, 0, 0, 12, 0, Color("#E8E0C8") if kind == "femur_staff" else wood)
			v.ellipsoid(0, 14, 0, 2, 2, 2, Color("#E8E0C8"))
			v.put(-1, 14, -2, Color("#141218"))
			v.put(1, 14, -2, Color("#141218"))
		"mine_hammer", "warhammer":
			v.box(0, -2, 0, 0, 12, 0, wood)
			v.box(-3, 12, -2, 3, 15, 2, iron.darkened(0.2), 0.06)
		"longsword", "greatsword", "sword", "shortsword":
			var ln := 22 if kind in ["longsword", "greatsword"] else 14
			v.box(0, -3, 0, 0, 1, 0, Color("#3A2A1E"))
			v.box(-2, 2, 0, 2, 2, 0, Color("#A08A5A"))
			v.box(0, 3, 0, 0, 3 + ln, 0, iron.lightened(0.1))
			v.box(1, 3, 0, 1, 1 + ln, 0, iron)
		"axe", "waraxe":
			v.box(0, -3, 0, 0, 12, 0, wood)
			v.box(0, 8, -4, 0, 13, -1, iron, 0.05)
		"bomb":
			v.ellipsoid(0, 2, 0, 2, 2, 2, Color("#1E1A22"))
			v.put(0, 5, 0, Color("#FFB040"))
		"bow", "shortbow", "longbow":
			var lnb := 10 if kind != "longbow" else 14
			for i in range(-lnb, lnb + 1):
				var z := -int(round(3.0 * (1.0 - pow(float(i) / lnb, 2))))
				v.put(0, i, z, wood)
			v.box(0, -lnb, 1, 0, lnb, 1, Color("#D8D0B8"))
		_:
			v.box(0, -2, 0, 0, 10, 0, wood)
	var m := v.build(Vector3(0.5, 0, 0.5))
	_cache[key] = m
	return m


static func shield_mesh(kind: String, vs: float) -> ArrayMesh:
	var key := "sh|%s|%.4f" % [kind, vs]
	if _cache.has(key):
		return _cache[key]
	var v := Vox.new(vs, hash(kind))
	match kind:
		"round_skull":
			v.cyl_y(0, 0, 5, 0, 0, Color("#5A4632"), 0.1)
			v.box(-1, 0, -2, 1, 0, 2, Color("#E8E0C8"))
		"kite":
			for y in range(-8, 8):
				var w: int = 5 if y > -2 else max(1, 5 + (y + 2))
				v.box(-w, y, 0, w, y, 0, Color("#6A6670"), 0.05)
			v.box(-1, -6, -1, 1, 6, -1, Color("#A08A5A"))
		_:
			v.box(-5, -6, 0, 5, 6, 0, Color("#6B4A2A"), 0.1)
			v.box(-5, -6, -1, 5, -6, -1, Color("#7B7A82"))
			v.box(-5, 6, -1, 5, 6, -1, Color("#7B7A82"))
	var m: ArrayMesh
	if kind == "round_skull":
		# o cilindro em Y vira um disco voltado para frente
		var v2 := Vox.new(vs, 1)
		for k in v.cells.keys():
			v2.cells[Vector3i(k.x, k.z, -k.y)] = v.cells[k]
		v2.palette = v.palette
		m = v2.build(Vector3.ZERO)
	else:
		m = v.build(Vector3.ZERO)
	_cache[key] = m
	return m


## Modelo de arma para a vista em primeira pessoa (mais detalhado) e para o chão (loot).
static func weapon_fp(type_id: String, tier: int, rarity: String = "common") -> ArrayMesh:
	var key := "fp|%s|%d|%s" % [type_id, tier, rarity]
	if _cache.has(key):
		return _cache[key]
	var vs := 0.03
	var v := Vox.new(vs, hash(type_id) + tier)
	var metals := ["#7E6A5A", "#9A9AA2", "#4A4850", "#B8B8C8", "#6A5A8A", "#C2B080"]
	var metal := Color(metals[clamp(tier - 1, 0, 5)])
	if tier == 1:
		metal = Color("#8A6E58")  # ferrugem
	var wood := Color("#5A4632")
	var grip := Color("#3A2A1E")
	var gold := Color("#B8A050")
	var glow := ItemGen.rarity_color(rarity) if rarity in ["epic", "legendary", "cursed"] else Color(0, 0, 0, 0)
	match type_id:
		"sword", "shortsword":
			var ln := 26 if type_id == "sword" else 18
			v.box(0, -6, 0, 1, 0, 1, grip)
			v.box(-3, 1, 0, 4, 2, 1, gold if tier >= 3 else metal.darkened(0.3))
			v.box(0, 3, 0, 1, 3 + ln, 1, metal, 0.05)
			v.box(0, 3 + ln, 0, 0, 4 + ln, 1, metal.lightened(0.15))
			v.box(0, 4, 0, 0, 2 + ln, 0, metal.lightened(0.25))
			v.box(0, -7, 0, 1, -7, 1, gold)
		"greatsword":
			v.box(0, -12, 0, 1, 0, 1, grip)
			v.box(-5, 1, 0, 6, 3, 1, metal.darkened(0.3))
			v.box(-1, 4, 0, 2, 40, 1, metal, 0.05)
			v.box(0, 41, 0, 1, 43, 1, metal.lightened(0.15))
		"axe":
			v.box(0, -8, 0, 1, 18, 1, wood, 0.08)
			v.box(-1, 10, -1, 2, 20, 2, metal)
			v.box(-1, 12, -8, 2, 19, -2, metal, 0.05)
			v.box(-1, 11, -9, 2, 20, -8, metal.lightened(0.2))
		"waraxe":
			v.box(0, -14, 0, 1, 24, 1, wood, 0.08)
			v.box(-1, 14, -11, 2, 25, -2, metal, 0.05)
			v.box(-1, 14, 3, 2, 25, 12, metal, 0.05)
		"mace":
			v.box(0, -8, 0, 1, 14, 1, wood)
			v.ellipsoid(0.5, 19, 0.5, 4, 5, 4, metal, 0.08)
			for i in range(4):
				v.put(-4 + (i % 2) * 9, 19, 0, metal.lightened(0.2))
		"warhammer":
			v.box(0, -14, 0, 1, 24, 1, wood)
			v.box(-2, 24, -7, 3, 31, 8, metal, 0.06)
		"dagger":
			v.box(0, -5, 0, 1, 0, 1, grip)
			v.box(-2, 1, 0, 3, 1, 1, metal.darkened(0.3))
			v.box(0, 2, 0, 1, 14, 0, metal, 0.05)
			v.put(0, 15, 0, metal.lightened(0.2))
		"staff", "wand":
			var ls := 50 if type_id == "staff" else 18
			v.box(0, -ls / 2, 0, 1, ls / 2, 1, wood, 0.1)
			var gem := Color("#6FA8C9") if tier < 3 else (Color("#8A4AB8") if tier < 5 else Color("#C2307A"))
			v.box(-2, ls / 2, -2, 3, ls / 2 + 2, 3, wood.darkened(0.2))
			v.ellipsoid(0.5, ls / 2 + 5, 0.5, 2.5, 3, 2.5, gem)
		"shortbow", "longbow":
			var half := 22 if type_id == "shortbow" else 30
			for i in range(-half, half + 1):
				var z := -int(round(7.0 * (1.0 - pow(float(i) / half, 2))))
				v.box(0, i, z, 1, i, z, wood if abs(i) > 3 else grip)
			v.box(0, -half, 1, 0, half, 1, Color("#D8D0B8"))
		"crossbow":
			v.box(-1, 0, -18, 1, 2, 10, wood, 0.06)
			v.box(-14, 1, -16, 14, 2, -15, metal)
			v.box(-14, 1, -14, 14, 1, -14, Color("#D8D0B8"))
			v.box(0, -4, 6, 1, 0, 9, grip)
		"grimoire":
			v.box(-6, -8, -1, 6, 8, 3, Color("#4A2A3A"), 0.06)
			v.box(-5, -7, 4, 5, 7, 4, Color("#D8D0B8"))
			v.box(-1, -2, -2, 1, 2, -2, gold)
		"orb":
			v.ellipsoid(0, 6, 0, 5, 5, 5, Color("#6FA8C9"), 0.1)
			v.box(-2, 0, -2, 2, 1, 2, gold)
		"shield_small", "shield_medium", "shield_tower":
			# tamanho de primeira pessoa: menor que o real para não cobrir metade da tela
			var hw := 6 if type_id == "shield_small" else (8 if type_id == "shield_medium" else 10)
			var hh := 6 if type_id == "shield_small" else (10 if type_id == "shield_medium" else 16)
			v.box(-hw, -hh, 0, hw, hh, 1, wood.lightened(0.05) if tier < 3 else metal.darkened(0.15), 0.08)
			v.box(-hw, -hh, -1, hw, -hh, -1, metal)
			v.box(-hw, hh, -1, hw, hh, -1, metal)
			v.box(-hw, -hh, -1, -hw, hh, -1, metal)
			v.box(hw, -hh, -1, hw, hh, -1, metal)
			v.ellipsoid(0, 0, -1, 2.5, 2.5, 1.2, metal.lightened(0.2))
		"torch":
			v.box(0, -10, 0, 1, 10, 1, wood)
			v.box(-1, 10, -1, 2, 13, 2, Color("#3A2A1E"))
			v.box(-1, 14, -1, 2, 16, 2, Color("#FFB040"))
			v.box(0, 17, 0, 1, 18, 1, Color("#FFE080"))
		_:
			v.box(0, -6, 0, 1, 20, 1, metal)
	if glow.a > 0.0:
		var ks := v.cells.keys()
		for i in range(0, ks.size(), 7):
			var k: Vector3i = ks[i]
			v.cells[k] = v.ci(glow.lightened(0.2))
	var m := v.build(Vector3.ZERO)
	_cache[key] = m
	return m


## Braço e mão da vista em primeira pessoa.
static func fp_arm(sleeve: Color, skin: Color = Color("#C8A088"), gauntlet: bool = false) -> ArrayMesh:
	var key := "arm|%s|%s|%s" % [sleeve.to_html(), skin.to_html(), gauntlet]
	if _cache.has(key):
		return _cache[key]
	var v := Vox.new(0.03, 7)
	v.box(-3, -3, 0, 3, 3, 22, sleeve, 0.06)
	v.box(-3, -3, 0, 3, 3, 2, sleeve.darkened(0.25))
	var hand := Color("#4A4850") if gauntlet else skin
	v.box(-3, -3, -6, 3, 3, -1, hand, 0.04)
	v.box(-4, -1, -6, -4, 2, -3, hand.darkened(0.1))
	var m := v.build(Vector3(0, 0, 0))
	_cache[key] = m
	return m


# =============================================================== cenário
static func prop_mesh(name: String, variant: int = 0) -> ArrayMesh:
	var key := "pr|%s|%d" % [name, variant]
	if _cache.has(key):
		return _cache[key]
	var m: ArrayMesh
	match name:
		"tree_dead", "tree_dead_pine", "tree_willow", "tree_snow":
			m = _tree(name.substr(5), variant)
		"rock":
			m = _rock(variant, 0.25)
		"rock_big":
			m = _rock(variant, 0.5)
		"crystal":
			m = _crystal(variant)
		_:
			m = _small_prop(name, variant)
	_cache[key] = m
	return m


static func _tree(kind: String, variant: int) -> ArrayMesh:
	var vs := 0.125
	var v := Vox.new(vs, variant * 31 + kind.length())
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 7919 + kind.hash()
	var bark := Color("#3E3228") if kind != "willow" else Color("#3A3428")
	var hgt := rng.randi_range(36, 56)
	match kind:
		"dead", "snow":
			v.cyl_y(0, 0, 1.6, 0, hgt, bark, 0.12, 0.8)
			for i in range(rng.randi_range(4, 7)):
				var y := rng.randi_range(int(hgt * 0.35), hgt - 4)
				var a := rng.randf() * TAU
				var l := rng.randf_range(6, 14)
				var tip := Vector3(cos(a) * l, y + rng.randf_range(3, 9), sin(a) * l)
				v.line(Vector3(0, y, 0), tip, 0.5, bark.lightened(0.05), 0.1)
				var tip2 := tip + Vector3(cos(a + 0.8) * 4, rng.randf_range(1, 4), sin(a + 0.8) * 4)
				v.line(tip, tip2, 0.4, bark.lightened(0.08))
				if kind == "snow":
					v.put(int(tip.x), int(tip.y) + 1, int(tip.z), Color("#E8ECF2"))
			if rng.randf() < 0.3 and kind == "dead":
				var ry := int(hgt * 0.55)
				v.line(Vector3(1, ry, 0), Vector3(8, ry + 2, 0), 0.4, bark)
				v.line(Vector3(8, ry + 2, 0), Vector3(8, ry - 8, 0), 0.3, Color("#8A7A5A"))
		"dead_pine":
			v.cyl_y(0, 0, 1.4, 0, hgt, bark, 0.12, 0.6)
			var needles := Color("#2E3A2C")
			for y in range(int(hgt * 0.3), hgt, 3):
				var r := (1.0 - float(y) / hgt) * 9.0 + 1.0
				for k in range(10):
					var a := k * TAU / 10.0 + rng.randf() * 0.3
					if rng.randf() < 0.35:
						continue
					var rr := r * rng.randf_range(0.6, 1.0)
					v.line(Vector3(0, y, 0), Vector3(cos(a) * rr, y - 2, sin(a) * rr), 0.4, needles.darkened(rng.randf() * 0.2))
		"willow":
			v.cyl_y(0, 0, 2.2, 0, int(hgt * 0.5), bark, 0.12, 1.6)
			var leaf := Color("#3E4A30")
			for i in range(9):
				var a := i * TAU / 9.0
				var tip := Vector3(cos(a) * 10, hgt * 0.62, sin(a) * 10)
				v.line(Vector3(0, hgt * 0.45, 0), tip, 0.6, bark)
				for j in range(3):
					var hx := tip.x + rng.randf_range(-3, 3)
					var hz := tip.z + rng.randf_range(-3, 3)
					v.box(int(hx), int(tip.y - rng.randi_range(10, 20)), int(hz), int(hx), int(tip.y), int(hz), leaf.darkened(rng.randf() * 0.2))
			v.ellipsoid(0, hgt * 0.62, 0, 10, 4, 10, leaf, 0.15)
	return v.build(Vector3(0, 0, 0))


static func _rock(variant: int, vs: float) -> ArrayMesh:
	var v := Vox.new(vs, variant * 13 + 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 104729 + int(vs * 100)
	var c := Color("#5C5A57").darkened(rng.randf() * 0.2)
	for i in range(rng.randi_range(2, 4)):
		v.ellipsoid(rng.randf_range(-2, 2), rng.randf_range(0, 2), rng.randf_range(-2, 2), rng.randf_range(2, 4), rng.randf_range(1.5, 3.5), rng.randf_range(2, 4), c, 0.15)
	for k in v.cells.keys():
		if k.y < -1:
			v.cells.erase(k)
	for k in v.cells.keys():
		if not v.has(k.x, k.y + 1, k.z) and rng.randf() < 0.3:
			v.cells[k] = v.ci(Color("#4A5A3E"))
	return v.build(Vector3(0, 0, 0))


static func _crystal(variant: int) -> ArrayMesh:
	var v := Vox.new(0.1, variant)
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 3571
	var c := Color("#8A4AB8") if variant % 2 == 0 else Color("#C2307A")
	for i in range(rng.randi_range(3, 5)):
		var a := rng.randf() * TAU
		var tilt := rng.randf_range(0.0, 0.6)
		var l := rng.randf_range(6, 14)
		v.line(Vector3.ZERO, Vector3(cos(a) * tilt * l, l, sin(a) * tilt * l), 1.2, c.lightened(rng.randf() * 0.2))
	return v.build(Vector3.ZERO)


static func _small_prop(name: String, variant: int) -> ArrayMesh:
	var vs := 0.0625
	var v := Vox.new(vs, variant + name.hash())
	var wood := Color("#5A4632")
	var dark := Color("#3A2A1E")
	var iron := Color("#6A6670")
	match name:
		"lantern_post":
			v.box(-1, 0, -1, 1, 34, 1, dark, 0.08)
			v.box(-2, 0, -2, 2, 2, 2, Color("#4A4850"))
			v.box(0, 34, -1, 6, 35, 1, dark)
			v.box(4, 22, -2, 8, 30, 2, iron)
			v.box(5, 23, -1, 7, 29, 1, Color("#E8C070"))
			v.box(4, 31, -2, 8, 31, 2, iron.darkened(0.2))
			v.box(6, 32, 0, 6, 33, 0, iron)
		"lantern_glass":
			v.box(0, 0, 0, 2, 6, 2, Color("#FFD070"))
		"chest_wood", "chest_iron", "chest_ornate", "chest_maculate":
			var body := wood if name == "chest_wood" else (Color("#4A4850") if name == "chest_iron" else (Color("#5A2A3A") if name == "chest_ornate" else Color("#2A1E32")))
			var band := iron if name != "chest_ornate" else Color("#B8A050")
			if name == "chest_maculate":
				band = Color("#C2307A")
			v.box(-7, 0, -5, 7, 7, 5, body, 0.08)
			v.box(-7, 0, -5, -6, 7, 5, band)
			v.box(6, 0, -5, 7, 7, 5, band)
			v.box(-1, 4, -6, 1, 6, -6, band.lightened(0.2))
		"chest_lid":
			v.box(-7, 0, -5, 7, 3, 5, wood.darkened(0.1), 0.08)
		"barrel":
			v.cyl_y(0, 0, 5, 0, 14, wood, 0.08)
			v.cyl_y(0, 0, 5.3, 2, 2, iron)
			v.cyl_y(0, 0, 5.3, 12, 12, iron)
		"crate":
			v.box(-6, 0, -6, 6, 12, 6, wood.lightened(0.05), 0.1)
			v.box(-6, 0, -7, 6, 1, -7, dark)
			v.box(-6, 11, -7, 6, 12, -7, dark)
		"cart":
			v.box(-12, 8, -20, 12, 10, 20, wood, 0.1)
			v.box(-12, 10, -20, -11, 16, 20, wood.darkened(0.1))
			v.box(11, 10, -20, 12, 16, 20, wood.darkened(0.1))
			for side in [-14, 13]:
				for z in [-12, 12]:
					for a in range(16):
						var ang := a * TAU / 16.0
						v.put(side, 8 + int(round(sin(ang) * 6)), z + int(round(cos(ang) * 6)), dark)
					v.box(side, 8, z, side, 8, z, iron)
			if variant == 1:
				v.box(9, 0, -24, 11, 6, -20, dark)
		"corpse":
			v.box(-4, 0, -14, 4, 3, 10, Color("#4B3A2C"), 0.1)
			v.box(-3, 0, -20, 3, 4, -15, Color("#9A8070"))
			v.box(-9, 0, -6, -5, 2, 4, Color("#4B3A2C"))
		"campfire":
			for i in range(6):
				var a := i * TAU / 6.0
				v.line(Vector3(cos(a) * 6, 0, sin(a) * 6), Vector3(0, 4, 0), 0.6, wood)
			for i in range(8):
				var a := i * TAU / 8.0
				v.put(int(cos(a) * 8), 0, int(sin(a) * 8), Color("#5C5A57"))
		"anvil":
			v.box(-3, 0, -2, 3, 6, 2, dark)
			v.box(-6, 7, -3, 8, 10, 3, Color("#3A3A40"))
			v.box(8, 8, -1, 11, 10, 1, Color("#3A3A40"))
		"forge_hearth":
			v.box(-10, 0, -8, 10, 14, 8, Color("#5C5A57"), 0.12)
			v.box(-6, 6, -9, 6, 11, -8, Color("#E06020"))
			v.box(-4, 14, -4, 4, 30, 4, Color("#4A4850"), 0.1)
		"alchemy_table":
			v.box(-12, 10, -6, 12, 11, 6, wood)
			for x in [-11, 11]:
				for z in [-5, 5]:
					v.box(x, 0, z, x, 9, z, dark)
			v.cyl_y(-6, 0, 2, 12, 16, Color("#6FA8C9"))
			v.cyl_y(0, -2, 1.5, 12, 18, Color("#7CBF5A"))
			v.cyl_y(6, 1, 2.5, 12, 15, Color("#B8242A"))
		"tailor_bench":
			v.box(-12, 8, -6, 12, 9, 6, wood)
			for x in [-11, 11]:
				v.box(x, 0, -5, x, 7, 5, dark)
			v.box(-8, 10, -4, 4, 11, 4, Color("#8E4A2A"))
			v.box(6, 10, -2, 9, 13, 2, Color("#C8C0B0"))
		"altar":
			v.box(-10, 0, -5, 10, 12, 5, Color("#8A8A86"), 0.08)
			v.box(-11, 12, -6, 11, 13, 6, Color("#CFC6B4"))
			for x in [-7, -3, 3, 7]:
				v.box(x, 14, 0, x, 17, 0, Color("#F0E8C8"))
				v.put(x, 18, 0, Color("#FFC060"))
		"board":
			v.box(-12, 0, 0, -11, 28, 1, dark)
			v.box(11, 0, 0, 12, 28, 1, dark)
			v.box(-12, 14, 0, 12, 28, 1, wood, 0.1)
			for i in range(4):
				v.box(-9 + i * 5, 17 + (i % 2) * 4, -1, -6 + i * 5, 22 + (i % 2) * 4, -1, Color("#D8D0B8"))
		"palisade_log":
			v.cyl_y(0, 0, 2.5, 0, 48, wood.darkened(0.05), 0.1)
			v.cyl_y(0, 0, 2.5, 49, 52, wood.darkened(0.05), 0.0, 0.5)
		"gallows":
			v.box(-1, 0, -1, 1, 48, 1, dark)
			v.box(-1, 46, -1, 20, 48, 1, dark)
			v.line(Vector3(18, 45, 0), Vector3(18, 32, 0), 0.4, Color("#8A7A5A"))
			v.line(Vector3(1, 36, 0), Vector3(10, 46, 0), 0.6, dark)
		"tent":
			for i in range(16):
				v.box(-12 + i / 2, i, -14, 12 - i / 2, i, 14, Color("#6B5A48") if variant == 0 else Color("#4B3A2C"), 0.08)
			v.clear_box(-3, 0, -14, 3, 8, -14)
		"grave":
			v.box(-3, 0, -1, 3, 10, 1, Color("#7A7A78"), 0.1)
			v.box(-4, 0, -8, 4, 1, 1, Color("#4A4436"))
		"cross":
			v.box(-1, 0, -1, 1, 22, 1, dark)
			v.box(-6, 15, -1, 6, 17, 1, dark)
		"bell":
			v.box(-1, 16, -1, 1, 20, 1, dark)
			v.cyl_y(0, 0, 4, 6, 15, Color("#A08A5A"), 0.05, 2)
			v.box(-14, 20, -1, 14, 22, 1, dark)
			v.box(-14, 0, -1, -12, 20, 1, dark)
			v.box(12, 0, -1, 14, 20, 1, dark)
		"cage":
			for x in range(-8, 9, 3):
				v.box(x, 0, -8, x, 20, -8, iron)
				v.box(x, 0, 8, x, 20, 8, iron)
			for z in range(-8, 9, 3):
				v.box(-8, 0, z, -8, 20, z, iron)
				v.box(8, 0, z, 8, 20, z, iron)
			v.box(-8, 20, -8, 8, 21, 8, iron.darkened(0.2))
		"bones":
			for i in range(5):
				var a := i * 1.3
				v.line(Vector3(cos(a) * 3, 0, sin(a) * 3), Vector3(cos(a) * 8, 1, sin(a) * 8), 0.4, Color("#E8E0C8"))
			v.ellipsoid(0, 2, 0, 2.5, 2.5, 2.5, Color("#E8E0C8"))
		"totem":
			v.box(-3, 0, -3, 3, 36, 3, wood, 0.1)
			v.box(-4, 30, -4, 4, 36, -4, Color("#E8E0C8"))
			v.box(-6, 26, -1, 6, 27, 1, Color("#8E1B1B"))
		"rock_pile":
			for i in range(9):
				v.ellipsoid((i % 3) * 6 - 6, (i / 3) * 4 + 2, (i % 2) * 3, 4, 3, 4, Color("#6A6A70").darkened(i * 0.02), 0.1)
		"cult_altar":
			v.box(-10, 0, -10, 10, 3, 10, Color("#2B2A2E"), 0.1)
			v.box(-4, 3, -4, 4, 14, 4, Color("#3A1F4A"), 0.1)
			v.ellipsoid(0, 18, 0, 3, 4, 3, Color("#C2307A"))
		"goblin_altar":
			v.box(-10, 0, -8, 10, 6, 8, Color("#4A4430"), 0.12)
			v.box(-2, 6, -2, 2, 20, 2, wood)
			v.ellipsoid(0, 22, 0, 3, 3, 3, Color("#E8E0C8"))
		"candles":
			for i in range(7):
				var x := -9 + i * 3
				v.box(x, 0, (i % 2) * 2, x, 3 + i % 3, (i % 2) * 2, Color("#F0E8C8"))
		"well":
			v.cyl_y(0, 0, 9, 0, 9, Color("#6A6A70"), 0.1)
			v.cyl_y(0, 0, 6, 1, 9, Color("#141218"))
			v.box(-9, 9, -1, -8, 24, 1, dark)
			v.box(8, 9, -1, 9, 24, 1, dark)
			v.box(-9, 24, -1, 9, 25, 1, dark)
		"sign":
			v.box(-1, 0, -1, 1, 24, 1, dark)
			v.box(-8, 18, -1, 8, 23, 0, wood, 0.1)
		"herb":
			for i in range(6):
				var a := i * TAU / 6.0
				v.line(Vector3(0, 0, 0), Vector3(cos(a) * 3, 5, sin(a) * 3), 0.3, Color("#5A7A3A").lightened(i * 0.03))
			v.put(0, 5, 0, Color("#B8D080") if variant == 0 else Color("#C8A0D0"))
		"mushroom":
			v.cyl_y(0, 0, 1, 0, 3, Color("#D8D0B8"))
			v.ellipsoid(0, 4, 0, 3, 1.5, 3, Color("#B8A890") if variant == 0 else Color("#6FA8C9"))
		"ore":
			v.ellipsoid(0, 3, 0, 7, 5, 6, Color("#4A4850"), 0.15)
			for i in range(8):
				v.put(int(v.hash3(i, 1, 1) * 10) - 5, int(v.hash3(i, 2, 1) * 6) + 1, -6, Color("#B87A4A") if variant == 0 else Color("#1C1A20"))
		"wood_node":
			v.box(-8, 0, -2, 8, 4, 2, wood, 0.1)
			v.box(-6, 4, -1, 5, 7, 2, wood.darkened(0.1), 0.1)
		"note":
			v.box(-3, 0, -2, 3, 0, 2, Color("#D8D0B8"))
			v.box(-2, 1, -1, 1, 1, -1, Color("#3A2A1E"))
		"quest_item":
			v.ellipsoid(0, 2, 0, 2, 2, 2, Color("#E8C070"))
		"candle_hand":
			v.box(-1, 0, -1, 1, 4, 1, Color("#F0E8C8"))
			v.put(0, 5, 0, Color("#FFB040"))
		"doll":
			v.box(-1, 0, -1, 1, 4, 1, Color("#8E6A4A"))
			v.box(-1, 5, -1, 1, 7, 1, Color("#D8C0A0"))
		"bridge_plank":
			v.box(-16, 0, -2, 16, 1, 2, wood, 0.12)
		"field_bench":
			v.box(-12, 8, -6, 12, 9, 6, wood, 0.1)
			for x in [-11, 11]:
				v.box(x, 0, -5, x, 7, 5, dark)
			v.box(-6, 10, -3, 0, 12, 3, iron)
			v.cyl_y(6, 0, 3, 10, 14, Color("#3A3A40"))
		"elevator":
			v.box(-16, 0, -16, 16, 1, 16, wood, 0.1)
			for x in [-16, 16]:
				for z in [-16, 16]:
					v.box(x, 0, z, x, 40, z, dark)
			v.box(-16, 40, -16, 16, 41, 16, dark)
		"king_body":
			v.box(-8, 0, -4, 8, 10, 4, Color("#4A3A5A"))
			v.box(-4, 10, -3, 4, 22, 3, Color("#8A7030"))
			v.box(-3, 22, -3, 3, 28, 3, Color("#B8A890"))
			v.box(-3, 29, -3, 3, 30, 3, Color("#B8901A"))
		"banner":
			v.box(-1, 0, -1, 1, 40, 1, dark)
			v.box(1, 22, 0, 12, 38, 0, Color("#7A2A2A") if variant == 0 else Color("#2B2A2E"), 0.1)
		"grass":
			for i in range(5):
				var a := i * 1.7 + variant
				v.line(Vector3(cos(a), 0, sin(a)), Vector3(cos(a) * 3, 4 + i % 3, sin(a) * 3), 0.3, Color("#5A6A3A").darkened(i * 0.04))
		"echo":
			v.box(-3, 0, -2, 3, 26, 2, Color("#6FA8C9"))
		_:
			v.box(-4, 0, -4, 4, 8, 4, wood)
	return v.build(Vector3.ZERO)
