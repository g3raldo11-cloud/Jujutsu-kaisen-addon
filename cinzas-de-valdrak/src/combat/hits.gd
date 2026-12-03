## Utilitários de combate compartilhados: quem é hostil a quem, alvos em área/cone, linha de visão,
## montagem do "golpe" (dicionário) do jogador e dos inimigos, e leitura das regras de IA.
## O dano final é calculado por quem recebe o golpe (take_hit), com defesa e resistências próprias.
class_name Hits
extends RefCounted


static func ai_f(path: String, fallback: float = 0.0) -> float:
	return float(ai(path, fallback))


static func ai(path: String, fallback: Variant = null) -> Variant:
	var cur: Variant = DB.raw.get("enemies", {}).get("ai", {})
	for part in path.split("."):
		if typeof(cur) != TYPE_DICTIONARY or not cur.has(part):
			return fallback
		cur = cur[part]
	return cur


## Atores vivos hostis à facção dada ("player" ataca inimigos; "enemy" ataca jogador e servos).
static func hostiles_of(faction: String) -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	if faction == "enemy":
		if Game.player and is_instance_valid(Game.player) and Game.player.is_alive():
			out.append(Game.player)
		for m in tree.get_nodes_in_group("minion"):
			if is_instance_valid(m) and m.is_alive():
				out.append(m)
	else:
		for e in tree.get_nodes_in_group("enemy"):
			if is_instance_valid(e) and e.is_alive():
				out.append(e)
	return out


static func actors_in(pos: Vector3, r: float, faction: String) -> Array:
	var out: Array = []
	for a in hostiles_of(faction):
		var ap: Vector3 = a.global_position
		var rr: float = r + float(a.get("radius") if a.get("radius") != null else 0.4)
		if Vector2(ap.x - pos.x, ap.z - pos.z).length() <= rr and absf(ap.y - pos.y) < max(3.0, r):
			out.append(a)
	return out


## Alvos dentro de um cone (golpes corpo a corpo, sopros, varreduras).
static func cone(origin: Vector3, dir: Vector3, reach: float, angle_deg: float, faction: String) -> Array:
	var out: Array = []
	var d := Vector3(dir.x, 0, dir.z).normalized()
	for a in hostiles_of(faction):
		var to: Vector3 = a.global_position - origin
		var rr: float = float(a.get("radius") if a.get("radius") != null else 0.4)
		var flat := Vector3(to.x, 0, to.z)
		var dist := flat.length()
		if dist > reach + rr or absf(to.y) > 3.0 + reach * 0.3:
			continue
		if dist > 0.6 and d.length() > 0.01 and rad_to_deg(d.angle_to(flat)) > angle_deg * 0.5:
			continue
		out.append(a)
	out.sort_custom(func(x, y): return x.global_position.distance_to(origin) < y.global_position.distance_to(origin))
	return out


## Alvos numa faixa retangular (onda, Investida, linha).
static func strip(origin: Vector3, dir: Vector3, length: float, width: float, faction: String) -> Array:
	var out: Array = []
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var side := d.cross(Vector3.UP)
	for a in hostiles_of(faction):
		var to: Vector3 = a.global_position - origin
		var along := to.dot(d)
		var across := absf(to.dot(side))
		if along >= -0.5 and along <= length and across <= width * 0.5 + 0.4 and absf(to.y) < 3.0:
			out.append(a)
	return out


static func los(a: Vector3, b: Vector3, exclude: Array = []) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var w: World3D = tree.root.get_world_3d()
	if Game.world and is_instance_valid(Game.world):
		w = Game.world.get_world_3d()
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = exclude
	var res := w.direct_space_state.intersect_ray(q)
	return res.is_empty()


static func ground_at(p: Vector3) -> Vector3:
	if Game.world and is_instance_valid(Game.world) and Game.world.has_method("height_at"):
		return Vector3(p.x, Game.world.height_at(p.x, p.z), p.z)
	return p


static func hit_breakables(pos: Vector3, r: float, h: Dictionary) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for b in tree.get_nodes_in_group("breakable"):
		if is_instance_valid(b) and b.global_position.distance_to(pos) < r + 1.5:
			var hh := h.duplicate(true)
			hh["pos"] = pos
			b.take_hit(hh)


## "pierce_shadow" -> ["pierce", "shadow"].
static func split_type(t: String) -> Array:
	if "_" in t and not t in Stats.DMG_TYPES:
		var parts := t.split("_")
		return [parts[0], parts[1]]
	return [t, t]


## Poder base do jogador: pf, pd, pm ou pf_pm (média).
static func power(kind: String) -> float:
	var s: Dictionary = Game.stats
	match kind:
		"pf":
			return float(s.get("pf", 10.0))
		"pd":
			return float(s.get("pd", 10.0))
		"pm":
			return float(s.get("pm", 10.0))
		"pf_pm":
			return (float(s.get("pf", 10.0)) + float(s.get("pm", 10.0))) * 0.5
	return float(s.get("pf", 10.0))


## Golpe do jogador. pct em porcentagem do poder (130 = 130%).
static func player_hit(pwr: String, pct: float, dmg_type: String, extra: Dictionary = {}) -> Dictionary:
	var s: Dictionary = Game.stats
	var mult := 1.0 + Game.m("damage_pct")
	var t0: String = split_type(dmg_type)[0]
	if t0 in Stats.PHYS:
		mult += Game.m("phys_damage_pct")
	else:
		mult += Game.m("magic_damage_pct") + Game.m(t0 + "_damage_pct")
	if t0 == "shadow":
		mult += Game.m("shadow_dmg")
	if t0 == "light" and Game.state["player"]["class_id"] == "cleric":
		mult += 0.2
	var crit_chance: float = float(s.get("crit", 0.05)) + float(extra.get("crit_bonus", 0.0))
	var crit := randf() < crit_chance
	var h := {
		"amount": power(pwr) * pct / 100.0, "type": dmg_type, "level": Game.level(), "source": Game.player,
		"faction": "player", "mult": mult, "crit": crit, "crit_mult": float(s.get("crit_dmg", 1.5)) + float(extra.get("crit_dmg_bonus", 0.0)),
		"posture": float(extra.get("posture", DB.cfgf("posture.light", 10))) * float(s.get("posture_dmg", 1.0)),
		"kind": "melee",
	}
	for k in extra.keys():
		if not h.has(k) or k in ["kind", "posture_abs", "buildup", "knockback", "stun", "knockdown", "heavy", "ability", "ignore_def", "weak", "pos", "dir"]:
			h[k] = extra[k]
	if extra.has("posture_abs"):
		h["posture"] = float(extra["posture_abs"])
	return h


## Golpe de um inimigo (ataque do JSON já escalado por nível, elite, noite e dificuldade).
static func enemy_hit(e: Node, a: Dictionary, dmg_override: float = -1.0) -> Dictionary:
	var base := float(a.get("damage", 10.0)) if dmg_override < 0.0 else dmg_override
	var amount: float = base * float(e.dmg_scale)
	var h := {
		"amount": amount, "type": str(a.get("type", "impact")), "level": int(e.level), "source": e,
		"faction": str(e.faction), "mult": float(e.dmg_mult), "crit": false, "crit_mult": 1.0,
		"posture": 15.0 + base * 0.25, "kind": "melee", "attack": str(a.get("id", "")),
		"unblockable": bool(a.get("unblockable", false)),
	}
	if a.has("buildup"):
		h["buildup"] = a["buildup"]
	if a.has("stun"):
		h["stun"] = float(a["stun"])
	if a.get("knockdown", false):
		h["knockdown"] = DB.cfgf("posture.player_knockdown_s", 1.5)
	if a.has("push"):
		h["knockback"] = float(a["push"])
	if a.has("macula"):
		h["macula"] = float(a["macula"])
	if a.has("slow"):
		h["slow"] = [float(a["slow"]), float(a.get("duration", 3.0))]
	if a.has("applies"):
		h["applies"] = [str(a["applies"]), float(a.get("duration", 3.0))]
	var mac := float(e.get("macula_hit")) if e.get("macula_hit") != null else 0.0
	if mac > 0.0:
		h["macula"] = float(h.get("macula", 0.0)) + mac
	return h
