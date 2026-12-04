## Utilitários de combate compartilhados: quem é hostil a quem, alvos em área/cone, linha de visão,
## montagem do "golpe" (dicionário) do jogador e dos inimigos, e leitura das regras de IA.
## O dano final é calculado por quem recebe o golpe (take_hit), com defesa e resistências próprias.
class_name Hits
extends RefCounted

## Velocidade do mundo hostil (Olho de Falcão, Salto para Trás): inimigos, suas animações e seus
## projéteis andam mais devagar; o jogador não. 1.0 = normal.
static var world_time := 1.0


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


## Bônus de dano do jogador que valem para o tipo e o modo do golpe: dmg_pct, físico/mágico,
## dmg_<tipos>_pct (inclui combinações como dmg_ice_lightning_pct), corpo a corpo, à distância,
## projéteis e condições do próprio jogador (vida alta/baixa, dia, Mácula, recurso de classe).
static func damage_bonus(types: Array, kind: String) -> float:
	var b := Game.m("dmg_pct")
	var t0: String = str(types[0])
	var t1: String = str(types[1]) if types.size() > 1 else t0
	if t0 in Stats.PHYS:
		b += Game.m("phys_dmg_pct")
	else:
		b += Game.m("magic_dmg_pct")
	for k in Game.mods.keys():
		var ks := str(k)
		if not ks.begins_with("dmg_") or not ks.ends_with("_pct") or ks.begins_with("dmg_vs_") or ks.begins_with("dmg_taken"):
			continue
		var parts := ks.substr(4, ks.length() - 8).split("_")
		var ok := true
		for part in parts:
			if not part in Stats.DMG_TYPES:
				ok = false
				break
		if ok and (t0 in parts or (t1 != t0 and t1 in parts)):
			b += float(Game.mods[k])
	match kind:
		"melee", "finisher":
			b += Game.m("melee_dmg_pct")
		"ranged":
			b += Game.m("ranged_dmg_pct") + Game.m("projectile_dmg_pct")
		"spell":
			b += Game.m("projectile_dmg_pct")
	var pl: Node = Game.player
	if pl and is_instance_valid(pl) and pl.has_method("max_hp"):
		var r: float = float(pl.get("hp")) / max(pl.max_hp(), 1.0)
		if r > 0.8:
			b += Game.m("dmg_high_hp_pct")
		if r < 0.3:
			b += Game.m("dmg_low_hp_pct")
		if float(Game.state["player"].get("macula", 0.0)) >= DB.cfgf("macula.stage_whispers", 50):
			b += Game.m("high_macula_dmg_pct")
		var res: Variant = pl.get("res")
		if res is ClassResource:
			var cr: ClassResource = res
			if cr.id == "faith" and t0 == "light":
				b += cr.threshold_v("light_dmg_pct")
		# Concentração do Mago: +10% de dano mágico após 4 s sem receber dano
		if str(Game.state["player"]["class_id"]) == "mage" and not t0 in Stats.PHYS and pl.has_method("time_since_damaged"):
			if pl.time_since_damaged() >= 4.0:
				b += 0.1
	if not Game.is_night() and Game.phase() in ["day", "dawn", "dusk"]:
		b += Game.m("day_dmg_pct")
	if t0 == "light" and Game.state.get("artifacts", {}).get("equipped", []).has("art_primordial_ember"):
		b += Game.m("primordial_light_pct")
	return b


## Bônus do jogador contra um alvo específico: família, corrompidos, estados, vida baixa, costas.
static func target_bonus(t: Object, h: Dictionary) -> float:
	var b := 0.0
	var fam: String = str(t.get("family")) if t.get("family") != null else ""
	if fam != "":
		b += Game.m("dmg_vs_" + fam + "_pct")
	var mac: bool = t.get("maculate") != null and bool(t.get("maculate"))
	if fam == "corrupted" or mac:
		b += Game.m("dmg_vs_corrupted_pct")
	if h.has("undead_bonus") and fam in ["undead", "corrupted"]:
		b += float(h["undead_bonus"])
	var st: Variant = t.get("statuses")
	if st is StatusSet:
		var ss: StatusSet = st
		if not ss.active.is_empty():
			b += Game.m("dmg_vs_status_pct")
		if ss.has("bleed") or ss.has("poison"):
			b += Game.m("dmg_vs_bleed_poison_pct")
		if str(Game.state["player"]["class_id"]) == "rogue" and (ss.has("stun") or ss.has("rooted") or ss.has("freeze") or ss.has("blind")):
			b += 0.25
		if h.has("vs_stunned") and (ss.has("stun") or ss.has("rooted")):
			b += float(h["vs_stunned"])
		if h.has("vs_poisoned") and ss.has("poison"):
			b += float(h["vs_poisoned"])
	if t.has_method("max_hp") and t.get("hp") != null and float(t.get("hp")) < t.max_hp() * 0.3:
		b += Game.m("execute_dmg_pct")
	if t is Node3D and t.has_method("forward") and Game.player and is_instance_valid(Game.player):
		var to: Vector3 = Game.player.global_position - (t as Node3D).global_position
		to.y = 0
		if to.length() > 0.1 and (t.forward() as Vector3).angle_to(to) > deg_to_rad(110):
			b += Game.m("backstab_dmg_pct")
	if str(h.get("zone", "")) != "" and float(h.get("weak", 1.0)) > 1.0:
		if t.has_method("is_heavy") and (t.is_heavy() or (t.has_method("is_boss") and t.is_boss())):
			b += Game.m("weak_dmg_vs_big_pct")
		if str(h.get("zone", "")) == "head" and float(h.get("range_m", 0.0)) > 40.0:
			b += Game.m("long_headshot_pct")
	return b


## Entrega um golpe a um alvo. Golpes do próprio jogador passam pelo combate dele (bônus contra o
## alvo e efeitos ao acertar); os demais vão direto para take_hit.
static func deliver(t: Object, h: Dictionary) -> float:
	if t == null or not is_instance_valid(t) or not t.has_method("take_hit"):
		return 0.0
	var pl: Node = Game.player
	if pl and is_instance_valid(pl) and t != pl and h.get("source", null) == pl and pl.get("combat") != null:
		return pl.combat.deliver(t, h)
	return t.take_hit(h)


## Golpe do jogador. pct em porcentagem do poder (130 = 130%).
static func player_hit(pwr: String, pct: float, dmg_type: String, extra: Dictionary = {}) -> Dictionary:
	var s: Dictionary = Game.stats
	var types := split_type(dmg_type)
	var kind := str(extra.get("kind", "melee"))
	var mult := 1.0 + damage_bonus(types, kind)
	var crit_chance: float = float(s.get("crit", 0.05)) + float(extra.get("crit_bonus", 0.0))
	if kind == "ranged":
		crit_chance += Game.m("ranged_crit_chance")
	var crit: bool = randf() < crit_chance or bool(extra.get("force_crit", false))
	var h := {
		"amount": power(pwr) * pct / 100.0, "type": dmg_type, "level": Game.level(), "source": Game.player,
		"faction": "player", "mult": mult, "crit": crit, "crit_mult": float(s.get("crit_dmg", 1.5)) + float(extra.get("crit_dmg_bonus", 0.0)),
		"posture": float(extra.get("posture", DB.cfgf("posture.light", 10))) * float(s.get("posture_dmg", 1.0)),
		"kind": kind,
	}
	for k in extra.keys():
		if k in ["posture", "crit_bonus", "crit_dmg_bonus", "force_crit"]:
			continue
		h[k] = extra[k]
	if extra.has("posture_abs"):
		h["posture"] = float(extra["posture_abs"])
	if Game.m("apply_wet") > 0.0 and kind != "reflect":
		h["wet"] = true                       # Lágrima da Afogada: todo ataque aplica Molhado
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
