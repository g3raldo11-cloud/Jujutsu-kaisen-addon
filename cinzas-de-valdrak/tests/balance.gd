## Testes automáticos da seção 19.7, sem cena de jogo (rodam em segundos):
##  1. Fórmulas com valores conhecidos do documento: XP (A1), escala dos inimigos (A6), limites
##     suaves (5.2), derivados iniciais (5.5) e por nível das builds de referência (A2 a A4D),
##     modificador de XP por nível (5.7), defesa e dano (9.3) e escala de arma (10.6).
##  2. Simulação de builds: para cada classe, o tempo para matar cada inimigo e cada chefe no nível
##     nativo, com a build de referência e equipamento médio (incomum, faixa do nível, sem melhorias).
##     Metas: comuns 2–8 s, ogros 15–35 s, chefes 3–8 min.
##  3. Sobrevivência: nenhum inimigo comum mata o jogador de vida cheia com um golpe no nível nativo.
##  4. Artefatos: nenhuma combinação de 3 artefatos deixa o jogador imortal ou com dano sem limite.
## Termina com "BALANCE_DONE falhas=N". As metas de tempo são informativas (ver o resumo impresso).
##   godot --headless --path . res://tests/balance.tscn
extends Node

## A1: XP para passar do nível n ao n+1 (n = 1..49)
const XP_TABLE := [160, 400, 700, 1040, 1420, 1830, 2270, 2740, 3240, 3760, 4310, 4880, 5470, 6080, 6710,
	7360, 8030, 8720, 9420, 10140, 10880, 11640, 12410, 13200, 14000, 14820, 15650, 16500, 17360, 18230,
	19120, 20020, 20940, 21870, 22810, 23760, 24730, 25700, 26700, 27700, 28710, 29740, 30780, 31830,
	32890, 33960, 35040, 36140, 37240]

## A2–A4D: nível -> [FOR, DES, INT, VIT, RES, SOR, Vida, Mana, Stamina, Crítico %]
const REF := {
	"warrior": {1: [14, 8, 5, 12, 12, 6, 249, 82, 128, 8.4], 10: [25, 9, 5, 21, 18, 6, 402, 100, 152, 8.6], 20: [35, 12, 5, 30, 26, 6, 560, 120, 184, 9.2], 30: [46, 14, 5, 38, 30, 11, 706, 140, 200, 11.1], 40: [55, 16, 5, 45, 37, 16, 810, 160, 228, 13.0], 50: [60, 19, 5, 55, 45, 20, 920, 180, 250, 14.8]},
	"mage": {1: [5, 8, 16, 9, 9, 10, 213, 170, 116, 9.6], 10: [5, 8, 29, 18, 13, 11, 366, 292, 132, 9.9], 20: [5, 10, 40, 25, 18, 16, 500, 400, 152, 11.8], 30: [5, 14, 52, 34, 18, 21, 658, 468, 152, 14.1], 40: [5, 17, 55, 42, 25, 30, 792, 500, 180, 17.4], 50: [5, 20, 64, 50, 30, 35, 890, 548, 200, 19.5]},
	"archer": {1: [7, 15, 6, 9, 11, 9, 213, 90, 124, 10.7], 10: [7, 26, 6, 16, 17, 12, 342, 108, 148, 13.8], 20: [7, 37, 6, 23, 24, 17, 476, 128, 176, 17.5], 30: [7, 49, 6, 32, 27, 23, 634, 148, 188, 20.8], 40: [12, 55, 6, 41, 32, 28, 786, 168, 208, 22.9], 50: [14, 59, 6, 50, 40, 35, 890, 188, 240, 25.4]},
	"rogue": {1: [7, 16, 6, 9, 11, 8, 213, 90, 124, 10.6], 10: [7, 28, 6, 13, 16, 14, 306, 108, 144, 14.8], 20: [7, 40, 6, 19, 22, 20, 428, 128, 168, 19.0], 30: [7, 50, 6, 27, 27, 27, 574, 148, 188, 22.1], 40: [12, 55, 6, 37, 31, 33, 744, 168, 204, 24.4], 50: [14, 61, 6, 45, 38, 40, 860, 188, 232, 27.1]},
	"cleric": {1: [9, 5, 12, 12, 9, 10, 249, 138, 116, 9.0], 10: [14, 5, 21, 24, 10, 10, 438, 228, 120, 9.0], 20: [20, 5, 30, 34, 15, 10, 608, 320, 140, 9.0], 30: [25, 5, 38, 42, 21, 13, 742, 404, 164, 9.9], 40: [30, 5, 45, 50, 27, 17, 840, 460, 188, 11.1], 50: [38, 5, 51, 56, 33, 21, 926, 504, 212, 12.3]},
	"necromancer": {1: [5, 6, 15, 10, 8, 13, 225, 162, 112, 10.1], 10: [5, 6, 30, 16, 11, 16, 342, 300, 124, 11.0], 20: [5, 6, 40, 25, 16, 22, 500, 400, 144, 12.8], 30: [5, 6, 51, 33, 21, 28, 646, 464, 164, 14.6], 40: [5, 12, 55, 42, 26, 34, 792, 500, 184, 17.6], 50: [5, 14, 65, 50, 30, 40, 890, 550, 200, 19.8]},
}
## 5.5: vida, mana e stamina iniciais
const START := {"warrior": [249, 82, 128], "mage": [213, 170, 116], "archer": [213, 90, 124], "rogue": [213, 90, 124], "cleric": [249, 138, 116], "necromancer": [225, 162, 112]}
## A6: nível -> [M_vida, M_dano, M_xp, vida, dano e XP do Goblin Saqueador]
const A6 := {1: [1.00, 1.00, 1.00, 54, 17, 12], 2: [1.10, 1.07, 2.14, 60, 18, 25], 5: [1.43, 1.29, 5.87, 78, 22, 68], 10: [2.05, 1.67, 12.59, 111, 28, 147], 20: [3.55, 2.51, 26.99, 193, 42, 315], 30: [5.41, 3.45, 42.15, 295, 58, 492], 40: [7.64, 4.49, 57.85, 416, 76, 675], 50: [10.22, 5.63, 73.94, 557, 95, 862]}
const ATTR_KEYS := ["str", "dex", "int", "vit", "end", "lck"]
const ARMOR_OF := {"warrior": "chain", "mage": "cloth", "archer": "leather", "rogue": "leather", "cleric": "chain", "necromancer": "cloth"}
const ARMOR_SLOTS := ["head", "chest", "hands", "legs", "feet"]
const SIM_STEP := 0.05
## Modelo de luta da simulação de builds (hipóteses explícitas; os demais números vêm dos dados e do código):
##  - o inimigo ataca a cada ciclo = aviso médio dos ataques com dano + 0,2 s de golpe + recuperação
##    (0,45 s; 0,75 s para golpes de 60+) + intervalo médio entre ataques de enemy.gd (1,3 s; chefes × 0,6)
##    + 1,2 s de recuo para quem bate e recua; cada ataque custa ao jogador uma esquiva (duração e stamina
##    de balance_config);
##  - corpo a corpo gasta 1 s para alcançar o alvo; à distância, 0,3 s de voo do primeiro projétil;
##  - o jogador guarda stamina para a melhor habilidade que fica pronta em até 2 s;
##  - chefes: vida da montaria (Grizzik), transições sem dano (média de transition_s), reforços no nível
##    do chefe − 3 (tempo para matá-los com a mesma build), filhotes da Mãe-Tecelã, cura de Grok a cada
##    45 s na fase 1 e os cristais do Arauto (2 s cada + 3 s de caminhada, 2.000 de dano, olho ×2 por 15 s).
const ATTACK_ACTIVE_S := 0.2
const GCD_MEAN := 1.3
const BOSS_GCD_MULT := 0.6
const RETREAT_S := 1.2
const APPROACH_MELEE := 1.0
const APPROACH_RANGED := 0.3
const CRYSTAL_WALK_S := 3.0
## inimigos comuns: média de 6 lutas seguidas, com 8 s de caminhada entre elas (as recargas não
## começam todas prontas) e sem as habilidades supremas
const CHAIN_FIGHTS := 6
const CHAIN_GAP_S := 8.0

var fails := 0
var checks := 0


func _ready() -> void:
	Achievements.persist = false
	_run.call_deferred()


func _ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALHOU ", what)


func _near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func _run() -> void:
	_test_formulas()
	_test_reference_builds()
	var ttk := _test_ttk()
	_test_survival()
	_test_artifacts()
	print("Metas de tempo para matar: %d de %d combinações dentro da meta com o modelo de luta (%d só com o dano)" % [int(ttk[0]), int(ttk[1]), int(ttk[2])])
	print("BALANCE_DONE falhas=%d verificações=%d" % [fails, checks])
	get_tree().quit(1 if fails > 0 else 0)


# ======================================================================= 1. fórmulas
func _test_formulas() -> void:
	var c0 := fails
	for n in range(1, 50):
		_ok(Stats.xp_to_next(n) == int(XP_TABLE[n - 1]), "XP %d→%d: %d (esperado %d)" % [n, n + 1, Stats.xp_to_next(n), XP_TABLE[n - 1]])
	_ok(Stats.xp_total_to(50) == 763050, "XP total até o 50: %d" % Stats.xp_total_to(50))
	for lv in A6.keys():
		var row: Array = A6[lv]
		_ok(_near(Stats.enemy_mult("hp", lv), float(row[0]), 0.006), "M_vida(%d) = %.3f" % [lv, Stats.enemy_mult("hp", lv)])
		_ok(_near(Stats.enemy_mult("damage", lv), float(row[1]), 0.006), "M_dano(%d) = %.3f" % [lv, Stats.enemy_mult("damage", lv)])
		_ok(_near(Stats.enemy_mult("xp", lv), float(row[2]), 0.006), "M_xp(%d) = %.3f" % [lv, Stats.enemy_mult("xp", lv)])
		_ok(int(round(Stats.enemy_scaled(60, "hp", 2, lv))) == int(row[3]), "Saqueador Nv %d: vida %.1f" % [lv, Stats.enemy_scaled(60, "hp", 2, lv)])
		_ok(int(round(Stats.enemy_scaled(18, "damage", 2, lv))) == int(row[4]), "Saqueador Nv %d: dano %.1f" % [lv, Stats.enemy_scaled(18, "damage", 2, lv)])
		_ok(int(round(Stats.enemy_scaled(25, "xp", 2, lv))) == int(row[5]), "Saqueador Nv %d: XP %.1f" % [lv, Stats.enemy_scaled(25, "xp", 2, lv)])
	# 5.2 limites suaves
	_ok(_near(Stats.eff_attr(40), 40.0, 0.001), "limite suave em 40")
	_ok(_near(Stats.eff_attr(50), 45.0, 0.001), "metade do efeito entre 40 e 60")
	_ok(_near(Stats.eff_attr(99), 59.75, 0.001), "um quarto do efeito acima de 60")
	# 5.7 modificador de XP por diferença de nível
	var diffs := [[15, 1.5], [14, 1.25], [13, 1.25], [12, 1.0], [8, 1.0], [7, 0.6], [6, 0.6], [5, 0.3], [3, 0.3], [2, 0.05]]
	for p in diffs:
		_ok(_near(Stats.level_diff_xp_mult(10, int(p[0])), float(p[1]), 0.001), "XP jogador 10 × inimigo %d" % int(p[0]))
	# 9.3 defesa e dano
	_ok(_near(Stats.defense_reduction(100, 10), 0.4, 0.0001), "redução com DEF 100 contra Nv 10")
	_ok(_near(Stats.defense_reduction(5000, 1), 0.75, 0.0001), "redução máxima de 75%")
	_ok(_near(Stats.defense_reduction(100, 10, true), 80.0 / 230.0, 0.0001), "perfuração ignora 20% da DEF")
	_ok(_near(Stats.final_damage(100, "slash", 10, 100, 0.0, 1.0, 1.0), 60.0, 0.001), "dano após defesa")
	_ok(_near(Stats.final_damage(100, "slash", 10, 0, -0.9, 1.0, 1.0), 150.0, 0.001), "fraqueza limitada a −50%")
	_ok(_near(Stats.final_damage(100, "slash", 10, 0, 0.95, 1.0, 1.0), 20.0, 0.001), "resistência limitada a 80%")
	_ok(_near(Stats.final_damage(0.1, "slash", 1, 0, 0.0, 1.0, 1.0), 1.0, 0.001), "dano mínimo de 1")
	_ok(_near(Stats.final_damage(100, "slash", 1, 0, 0.0, 1.5 * 2.0, 1.05), 315.0, 0.001), "crítico e ponto fraco multiplicam")
	# 10.6 escala de arma: FOR 40 com escala A = 30 × 0,8 × 2,5% = +60%
	_ok(_near(Stats.weapon_scaling_bonus({"str": "A"}, {"str": 40}), 0.6, 0.0001), "escala A com FOR 40 = +60%")
	_ok(_near(Stats.weapon_scaling_bonus({"str": "A"}, {"str": 8}), 0.0, 0.0001), "sem bônus abaixo de 10 pontos")
	# 5.5 derivados iniciais de cada classe (partida nova, equipamento inicial)
	for cls in START.keys():
		Game.new_game(cls, "Teste", "bearer")
		var s: Array = START[cls]
		_ok(int(Game.stats["hp_max"]) == int(s[0]) and int(Game.stats["mana_max"]) == int(s[1]) and int(Game.stats["stamina_max"]) == int(s[2]),
			"derivados iniciais %s: %d/%d/%d (esperado %d/%d/%d)" % [cls, Game.stats["hp_max"], Game.stats["mana_max"], Game.stats["stamina_max"], s[0], s[1], s[2]])
	print("Fórmulas: %s" % ("OK" if fails == c0 else "%d falhas" % (fails - c0)))


func _test_reference_builds() -> void:
	var c0 := fails
	for cls in REF.keys():
		var rows: Dictionary = REF[cls]
		for lv in rows.keys():
			var r: Array = rows[lv]
			var st := {"player": {"level": lv, "class_id": cls, "attrs": _attrs_of(r)}, "inventory": {}, "artifacts": {"owned": {}, "equipped": []}}
			var d := Stats.compute(st, {})
			var crit_pct := float(d["crit"]) * 100.0
			_ok(int(d["hp_max"]) == int(r[6]) and int(d["mana_max"]) == int(r[7]) and int(d["stamina_max"]) == int(r[8]) and _near(crit_pct, float(r[9]), 0.06),
				"%s Nv %d: vida %d mana %d stamina %d crítico %.2f%% (tabela %d/%d/%d/%.1f%%)" % [cls, lv, d["hp_max"], d["mana_max"], d["stamina_max"], crit_pct, r[6], r[7], r[8], r[9]])
	print("Builds de referência (A2–A4D): %s" % ("OK" if fails == c0 else "%d falhas" % (fails - c0)))


func _attrs_of(r: Array) -> Dictionary:
	var a := {}
	for i in ATTR_KEYS.size():
		a[ATTR_KEYS[i]] = int(r[i])
	return a


## Atributos da build de referência num nível qualquer (interpolação entre as linhas da tabela).
func _ref_attrs(cls: String, lv: int) -> Dictionary:
	var rows: Dictionary = REF[cls]
	var keys: Array = rows.keys()
	keys.sort()
	var lo: int = keys[0]
	var hi: int = keys[keys.size() - 1]
	for k in keys:
		if int(k) <= lv:
			lo = int(k)
		if int(k) >= lv:
			hi = int(k)
			break
	var a := {}
	var t := 0.0 if hi == lo else float(lv - lo) / float(hi - lo)
	for i in ATTR_KEYS.size():
		a[ATTR_KEYS[i]] = int(round(lerpf(float(rows[lo][i]), float(rows[hi][i]), t)))
	return a


# ================================================================= 2. simulação de builds
## Prepara o estado do jogo: classe no nível dado, build de referência e equipamento médio.
func _setup_build(cls: String, lv: int) -> void:
	Game.new_game(cls, "Teste", "bearer")
	var p: Dictionary = Game.state["player"]
	p["level"] = lv
	p["attrs"] = _ref_attrs(cls, lv)
	var tier := ItemGen.tier_for_ilvl(lv)
	var sg: Dictionary = DB.classes[cls].get("starting_gear", {})
	var eq: Dictionary = Game.state["inventory"]["equipment"]
	var main_t := str(sg.get("main", {}).get("type", "sword"))
	eq["main1"] = ItemGen.make_weapon(main_t, tier, "uncommon", lv, false)
	var off: Dictionary = sg.get("offhand", {})
	if not off.is_empty():
		var ot := str(off["type"])
		eq["off1"] = ItemGen.make_offhand(ot, tier, "uncommon", lv, false) if DB.offhands.has(ot) else ItemGen.make_weapon(ot, tier, "uncommon", lv, false)
	for slot in ARMOR_SLOTS:
		eq[slot] = ItemGen.make_armor(str(ARMOR_OF[cls]), slot, tier, "uncommon", lv, false)
	# habilidades liberadas até o nível, com um grau a mais a cada 10 níveis (pontos divididos com talentos)
	for aid in DB.classes[cls].get("abilities", []):
		var ad: Dictionary = DB.abilities.get(aid, {})
		if lv >= int(ad.get("unlock_level", 1)):
			p["abilities"][aid] = clampi(1 + int((lv - int(ad.get("unlock_level", 1))) / 10), 1, 5)
		else:
			p["abilities"][aid] = 0
	Game.recompute()


## Golpe básico sustentado da classe: [lista de % do poder por golpe, tempo de cada golpe, stamina, poder, tipo]
func _basic(cls: String) -> Dictionary:
	var s: Dictionary = Game.stats
	var ba: Dictionary = DB.classes[cls].get("basic_attacks", {})
	var aspd := float(s.get("attack_speed", 1.0))
	var prof: Dictionary = DB.raw.get("weapons", {}).get("speed_profiles", {})
	var swing := func(pr: Dictionary) -> float:
		return float(pr["windup"]) / aspd + float(pr["active"]) + float(pr["recovery"]) / aspd
	match cls:
		"warrior":
			var pr: Dictionary = prof["medium"]
			return {"chain": ba["sword"]["light"], "time": swing.call(pr), "stamina": [12], "power": "pf", "type": "slash", "kind": "melee"}
		"rogue":
			var pr2: Dictionary = prof["very_fast"]
			return {"chain": ba["dual"]["light"], "time": swing.call(pr2), "stamina": ba["dual"]["light_stamina"], "power": "pf", "type": "pierce", "kind": "melee"}
		"cleric":
			var pr3: Dictionary = prof["medium_slow"]
			return {"chain": ba["mace"]["light"], "time": swing.call(pr3), "stamina": [float(ba["mace"].get("stamina", 15))], "power": "pf", "type": "impact", "kind": "melee"}
		"mage":
			var am: Dictionary = ba["arcane_missile"]
			return {"chain": [float(am["dmg_pct"]) / 100.0], "time": 1.0 / float(am["rate_staff"]), "stamina": [0], "power": "pm", "type": str(am["type"]), "kind": "spell"}
		"necromancer":
			var bs: Dictionary = ba["bone_shard"]
			return {"chain": [float(bs["dmg_pct"]) / 100.0], "time": 1.0 / float(bs["rate"]), "stamina": [0], "power": "pm", "type": str(bs["type"]), "kind": "spell"}
		"archer":
			# tiro com tensão completa: tempo de tensão do arco ÷ velocidade de tensão + soltar e encaixar
			var draw := float(DB.weapons.get("shortbow", {}).get("draw_time", 1.0)) / float(s.get("draw_speed", 1.0)) + 0.25
			return {"chain": [1.0], "time": draw, "stamina": [0], "power": "pd", "type": "pierce", "kind": "ranged", "crit_bonus": float(ba["bow"].get("full_crit_bonus", 0.1))}
	return {}


## Dano total de um uso da habilidade contra um alvo só (% do poder) e o tempo de uso.
func _ability_pct(aid: String, rank: int) -> Array:
	var ad: Dictionary = DB.abilities.get(aid, {})
	var ranks: Array = ad.get("ranks", [])
	if ranks.is_empty() or rank <= 0:
		return [0.0, 0.0]
	var r: Dictionary = ranks[clampi(rank, 1, ranks.size()) - 1]
	var pr: Dictionary = ad.get("params", {})
	var pct := 0.0
	var cast := 0.6
	if r.has("dmg_pct"):
		pct += float(r["dmg_pct"])
	if r.has("base_pct"):
		pct += float(r["base_pct"]) + 3.0 * float(r.get("per_point_pct", 0.0))   # Corte Fatal com 3 pontos de combo
	if r.has("out_pct"):
		pct += float(r["out_pct"]) + float(r.get("back_pct", 0.0))
	if r.has("dps_pct"):
		pct += float(r["dps_pct"]) * float(r.get("duration", pr.get("duration", 4.0)))
	if r.has("burst_pct"):
		pct += float(r["burst_pct"])
	if pr.has("tick_pct"):
		pct += float(pr["tick_pct"]) * float(pr.get("duration", 4.0))
	if pr.has("per_arrow_pct"):
		pct = float(pr["per_arrow_pct"]) * float(r.get("arrows", 12)) * 0.5      # metade das flechas da chuva acerta um alvo só
	if pr.has("hits_per_s"):
		pct = float(r.get("dmg_pct", 0.0)) * float(pr["hits_per_s"]) * 3.0        # Redemoinho: 3 s girando
		cast = 3.0
	if pr.has("final_pct"):
		pct = float(r.get("dmg_pct", 0.0)) * float(pr.get("hits_per_jump", 2)) + float(pr["final_pct"])
		cast = float(r.get("duration", 3.0))
	return [pct / 100.0, cast]


## Lista das habilidades de dano liberadas, da mais forte para a mais fraca (sem as supremas contra comuns).
func _ability_list(s: Dictionary, ultimates: bool = true) -> Array:
	var abil: Array = []
	for aid in Game.state["player"]["abilities"].keys():
		var rank := int(Game.state["player"]["abilities"][aid])
		var ap := _ability_pct(aid, rank)
		if float(ap[0]) <= 0.0:
			continue
		var ad: Dictionary = DB.abilities[aid]
		if ad.get("ultimate", false) == true and not ultimates:
			continue                                    # ninguém gasta a suprema num goblin comum
		var rr: Dictionary = ad["ranks"][rank - 1]
		var cost: Dictionary = ad.get("cost", {})
		if cost.has("resource") or cost.has("minions"):
			continue                                    # recursos de classe e servos ficam de fora (conservador)
		abil.append({"id": aid, "pct": float(ap[0]), "cast": float(ap[1]), "cd": float(rr.get("cooldown", ad.get("cooldown", 6.0))) * (1.0 - float(s.get("cdr", 0.0))),
			"mana": float(cost.get("mana", 0.0)), "stamina": float(cost.get("stamina", 0.0)) + float(cost.get("stamina_per_s", 0.0)) * float(ap[1]),
			"power": str(ad.get("power", "pf")), "type": str(ad.get("damage_type", "impact")), "t": 0.0})
	abil.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["pct"]) > float(y["pct"]))
	return abil


## Ciclo de ataque do inimigo (s): aviso médio dos ataques com dano + golpe + recuperação + intervalo
## médio entre ataques (enemy.gd: 0,8–1,8 s; chefes × 0,6) + recuo de quem bate e recua.
func _cycle(attacks: Array, boss: bool, retreat: bool, speed: float) -> float:
	var n := 0
	var sum := 0.0
	for a in attacks:
		var dmg := float(a.get("damage", 0.0))
		if dmg <= 0.0:
			continue
		sum += float(a.get("warning", 0.5)) + ATTACK_ACTIVE_S + (0.45 if dmg < 60.0 else 0.75)
		n += 1
	if n == 0:
		return 999.0
	var c := (sum / n + GCD_MEAN * (BOSS_GCD_MULT if boss else 1.0)) / maxf(speed, 0.1)
	if retreat:
		c += RETREAT_S
	return c


## Inimigo comum ou ogro num nível qualquer, com a mesma escala de enemy.gd (_compute_stats).
func _enemy_target(eid: String, lv: int) -> Dictionary:
	var e: Dictionary = DB.enemies[eid]
	var nat := int(e["level"])
	var hpm := Stats.enemy_mult("hp", lv) / Stats.enemy_mult("hp", nat)
	var retreat: bool = e.get("behavior", {}).get("hit_and_retreat", false) == true
	return {"id": eid, "name": str(e.get("name", eid)), "level": lv, "hp": float(e["hp"]) * hpm,
		"defense": float(e.get("defense", 0)) * pow(maxf(1.0, float(lv) / float(nat)), 0.8), "resist": e.get("resist", {}),
		"immune": e.get("immune", []), "group": "ogro" if str(e.get("family", "")) == "ogre" else "comum",
		"phases": [{"until": 0.0, "cycle": _cycle(e.get("attacks", []), false, retreat, 1.0)}]}


## Chefe com as fases, a montaria, os reforços, a cura e os cristais do arquivo de dados.
func _boss_target(cls: String, bid: String) -> Dictionary:
	var bd: Dictionary = DB.bosses[bid]
	var lv := int(bd["level"])
	var tr: Array = DB.raw.get("bosses", {}).get("rules", {}).get("transition_s", [1.5, 3.0])
	var phases: Array = []
	var pre := 0.0
	for p in bd.get("phases", []):
		var atks: Array = p.get("attacks", [])
		if p.get("mirror_class", false):       # fase do Espelho: golpes da classe do jogador
			atks = p.get("mirror_attacks", {}).get(cls, [])
		var ph := {"until": float(p.get("until_hp", 0.0)), "cycle": _cycle(atks, true, false, float(p.get("speed_mult", 1.0)))}
		var wv: Dictionary = p.get("waves", {})
		if not wv.is_empty():
			ph["wave_every"] = float(wv.get("every", 30))
			ph["wave_time"] = _fight(cls, _enemy_target(str(wv["enemy"]), maxi(1, lv - 3))) * int(wv.get("count", 2))
		var sp: Dictionary = p.get("spawn", {})
		if not sp.is_empty():
			var spider: Dictionary = DB.enemies.get("weaver_spider", {})
			var little := {"level": lv, "hp": float(sp.get("hp", 40)), "defense": float(spider.get("defense", 0)), "resist": spider.get("resist", {}),
				"phases": [{"until": 0.0, "cycle": _cycle([{"damage": float(sp.get("damage", 20)), "warning": 0.35}], false, false, 1.0)}]}
			ph["wave_every"] = float(sp.get("every", 20))
			ph["wave_time"] = _fight(cls, little) * int(sp.get("count", 6))
		var eg: Dictionary = p.get("eat_goblin", {})
		if not eg.is_empty():
			ph["heal_every"] = float(eg.get("every", 45))
			ph["heal_pct"] = float(eg.get("heal_pct", 0.05))
		if p.has("mount"):
			pre = float(p["mount"].get("hp", 0.0))
		phases.append(ph)
	if bd.has("crystals"):
		phases[phases.size() - 1]["crystals"] = bd["crystals"]
	return {"id": bid, "name": str(bd.get("name", bid)), "level": lv, "hp": float(bd["hp"]), "defense": float(bd.get("defense", 0)),
		"resist": bd.get("resist", {}), "immune": bd.get("immune", []), "group": "chefe", "phases": phases,
		"transition": (float(tr[0]) + float(tr[1])) * 0.5, "pre_pool": pre}


## Tempo para matar o alvo com a build preparada em _setup_build: golpes básicos e habilidades de dano,
## stamina e mana de verdade, e o modelo de luta descrito no topo da seção (pressure = false dá o
## limite inferior: só o dano, sem esquivas, aproximação, fases ou reforços).
func _fight(cls: String, tg: Dictionary, pressure: bool = true, count: int = 1, gap: float = 0.0) -> float:
	var lv := int(tg["level"])
	var s: Dictionary = Game.stats
	var b := _basic(cls)
	var crit_ev_basic := 1.0 + minf(float(s["crit"]) + float(b.get("crit_bonus", 0.0)), 0.6) * (float(s["crit_dmg"]) - 1.0)
	var crit_ev := 1.0 + float(s["crit"]) * (float(s["crit_dmg"]) - 1.0)
	var abil := _ability_list(s, str(tg.get("group", "")) != "comum")
	var hp_max := float(tg["hp"])
	var hp := hp_max
	var pre := float(tg.get("pre_pool", 0.0))
	var phases: Array = tg["phases"]
	var pi := 0
	var stam := float(s["stamina_max"])
	var mana := float(s["mana_max"])
	var melee := str(b["kind"]) == "melee"
	var approach := 0.0
	if pressure:
		approach = APPROACH_MELEE if melee else APPROACH_RANGED
	var fight_t := 0.0                # tempo de luta (sem as caminhadas entre lutas)
	var kills := 0
	var gap_t := 0.0
	var busy := approach
	var idle := 0.0
	var ci := 0
	var pause := 0.0
	var next_atk := approach + 0.5
	var wave_t := 0.0
	var heal_t := 0.0
	var vuln_t := 0.0
	var vuln_mult := 1.0
	var dodge_s := DB.cfgf("player.dodge.duration", 0.5)
	var dodge_st := DB.cfgf("stamina.dodge", 20)
	var stam_delay := DB.cfgf("derived.stamina_regen.delay_s", 0.8)
	while kills < count and fight_t < 1800.0:
		var ph: Dictionary = phases[pi]
		if gap_t > 0.0:
			# caminhada até o próximo inimigo: recursos e recargas continuam voltando
			gap_t -= SIM_STEP
			if gap_t <= 0.0:
				busy = approach
				next_atk = fight_t + approach + 0.5
				ci = 0
		elif pause > 0.0:
			pause -= SIM_STEP
			next_atk += SIM_STEP
		else:
			if busy <= 0.0:
				var dmg := 0.0
				var acted := false
				for a in abil:
					if float(a["t"]) <= 0.0 and mana >= float(a["mana"]) and stam >= float(a["stamina"]):
						dmg = _hit(float(a["pct"]), str(a["power"]), str(a["type"]), _kind_of(str(a["power"])), lv, tg, crit_ev, pre > 0.0)
						a["t"] = float(a["cd"])
						mana -= float(a["mana"])
						stam -= float(a["stamina"])
						if float(a["stamina"]) > 0.0:
							idle = 0.0
						busy = float(a["cast"])
						acted = true
						break
				if not acted:
					var chain: Array = b["chain"]
					var sc: Array = b["stamina"]
					var cost := float(sc[ci % sc.size()])
					# guarda stamina para a melhor habilidade que fica pronta em até 2 s
					var reserve := 0.0
					for a in abil:
						if float(a["t"]) <= 2.0:
							if float(a["stamina"]) <= float(s["stamina_max"]):
								reserve = float(a["stamina"])
							break
					if stam >= cost and (cost <= 0.0 or stam - cost >= reserve):
						dmg = _hit(float(chain[ci % chain.size()]), str(b["power"]), str(b["type"]), str(b["kind"]), lv, tg, crit_ev_basic, pre > 0.0)
						stam -= cost
						if cost > 0.0:
							idle = 0.0
						busy = float(b["time"])
						ci += 1
					else:
						ci = 0
				if vuln_t > 0.0:
					dmg *= vuln_mult
				if pre > 0.0:
					pre -= dmg
				else:
					hp -= dmg
			# pressão do inimigo: cada ataque custa uma esquiva (tempo sem atacar e stamina)
			if pressure and fight_t >= next_atk:
				busy = maxf(busy, 0.0) + dodge_s
				if stam >= dodge_st:
					stam -= dodge_st
					idle = 0.0
				next_atk += float(ph["cycle"])
		if pressure and gap_t <= 0.0:
			if ph.has("wave_every"):
				wave_t += SIM_STEP
				if wave_t >= float(ph["wave_every"]):
					wave_t = 0.0
					pause += float(ph["wave_time"])
			if ph.has("heal_every") and pre <= 0.0:
				heal_t += SIM_STEP
				if heal_t >= float(ph["heal_every"]):
					heal_t = 0.0
					hp = minf(hp_max, hp + hp_max * float(ph["heal_pct"]))
			if pre <= 0.0 and pi < phases.size() - 1 and hp > 0.0 and hp <= float(ph["until"]) * hp_max:
				pi += 1
				pause += float(tg.get("transition", 0.0))
				wave_t = 0.0
				heal_t = 0.0
				var nph: Dictionary = phases[pi]
				if nph.has("crystals"):
					var cr: Dictionary = nph["crystals"]
					var n := int(cr.get("count", 4))
					pause += n * (float(cr.get("interact_s", 2.0)) + CRYSTAL_WALK_S)
					hp -= n * float(cr.get("damage", 2000))
					vuln_t = pause + float(cr.get("all_lit_vulnerable_s", 15))
					vuln_mult = float(cr.get("vulnerable_mult", 2.0))
		if gap_t <= 0.0:
			fight_t += SIM_STEP
		if hp <= 0.0 and gap_t <= 0.0:
			kills += 1
			if kills < count:
				hp = hp_max
				pre = float(tg.get("pre_pool", 0.0))
				pi = 0
				pause = 0.0
				wave_t = 0.0
				heal_t = 0.0
				gap_t = maxf(gap, SIM_STEP)
		busy -= SIM_STEP
		idle += SIM_STEP
		if idle >= stam_delay:
			stam = minf(float(s["stamina_max"]), stam + float(s["stamina_regen"]) * SIM_STEP)
		mana = minf(float(s["mana_max"]), mana + float(s["mana_regen"]) * SIM_STEP)
		for a in abil:
			a["t"] = float(a["t"]) - SIM_STEP
		vuln_t -= SIM_STEP
	return fight_t / maxf(1.0, float(maxi(kills, 1)))


func _kind_of(pwr: String) -> String:
	match pwr:
		"pm":
			return "spell"
		"pd":
			return "ranged"
	return "melee"


## Dano de um golpe no alvo. Na montaria de Grizzik vale a regra de boss.gd: 80% da defesa e sem resistência.
func _hit(pct: float, pwr: String, dmg_type: String, kind: String, lv: int, tg: Dictionary, crit_ev: float, on_mount: bool = false) -> float:
	var types := Hits.split_type(dmg_type)
	var t0: String = types[0]
	var t1: String = types[1]
	if t0 in tg.get("immune", []):
		return 0.0
	var raw := Hits.power(pwr) * pct * (1.0 + Hits.damage_bonus(types, kind))
	if on_mount:
		return Stats.final_damage(raw * crit_ev, t0, lv, float(tg["defense"]) * 0.8, 0.0, 1.0, 1.0)
	var res: Dictionary = tg.get("resist", {})
	var r := (float(res.get(t0, 0.0)) + float(res.get(t1, 0.0))) * 0.5
	return Stats.final_damage(raw, t0, lv, float(tg["defense"]), r, crit_ev, 1.0)


func _test_ttk() -> Array:
	var inside := 0
	var inside_pure := 0
	var total := 0
	var goal := {"comum": [2.0, 8.0], "ogro": [15.0, 35.0], "chefe": [180.0, 480.0]}
	var ids: Array = []
	for eid in DB.enemies.keys():
		ids.append(["enemy", eid])
	for bid in DB.bosses.keys():
		ids.append(["boss", bid])
	var header := "%-34s %3s" % ["alvo (meta)", "Nv"]
	for cls in REF.keys():
		header += " %13s" % cls.substr(0, 13)
	print("\nTempo para matar no nível nativo (s): com o modelo de luta / só dano. Build de referência + equipamento médio.")
	print("Comuns: média de %d lutas seguidas com %d s de caminhada entre elas, sem supremas." % [CHAIN_FIGHTS, int(CHAIN_GAP_S)])
	print(header)
	for row in ids:
		var is_boss := str(row[0]) == "boss"
		var lv := int(DB.bosses[row[1]]["level"]) if is_boss else int(DB.enemies[row[1]]["level"])
		var line := ""
		var g: Array = []
		for cls in REF.keys():
			_setup_build(cls, lv)
			var tg := _boss_target(cls, str(row[1])) if is_boss else _enemy_target(str(row[1]), lv)
			if line == "":
				g = goal[tg["group"]]
				line = "%-34s %3d" % [("%s (%s)" % [str(tg["name"]).substr(0, 24), tg["group"]]), lv]
			var chain_n := CHAIN_FIGHTS if str(tg["group"]) == "comum" else 1
			var real := _fight(cls, tg, true, chain_n, CHAIN_GAP_S)
			_setup_build(cls, lv)
			var pure := _fight(cls, {"level": lv, "hp": float(tg["hp"]) + float(tg.get("pre_pool", 0.0)), "defense": tg["defense"], "resist": tg["resist"],
				"immune": tg.get("immune", []), "group": tg["group"], "phases": [{"until": 0.0, "cycle": 999.0}]}, false, chain_n, CHAIN_GAP_S)
			total += 1
			var ok := real >= float(g[0]) and real <= float(g[1])
			if ok:
				inside += 1
			if pure >= float(g[0]) and pure <= float(g[1]):
				inside_pure += 1
			var mark := " " if ok else ("-" if real < float(g[0]) else "+")
			line += " %13s" % ("%.1f/%.1f%s" % [real, pure, mark])
		print(line)
	print("(\"-\" abaixo da meta, \"+\" acima da meta, pelo modelo de luta)\n")
	_ok(total > 0, "simulação de builds rodou")
	return [inside, total, inside_pure]


# ======================================================================= 3. sobrevivência
func _test_survival() -> void:
	var c0 := fails
	var worst := 0.0
	var worst_s := ""
	var worst_night := 0.0
	var worst_night_s := ""
	for eid in DB.enemies.keys():
		var e: Dictionary = DB.enemies[eid]
		var lv := int(e["level"])
		var best := 0.0
		var best_a := {}
		for a in e.get("attacks", []):
			if float(a.get("damage", 0.0)) > best:
				best = float(a["damage"])
				best_a = a
		if best_a.is_empty():
			continue
		for cls in REF.keys():
			_setup_build(cls, lv)
			var t0: String = Hits.split_type(str(best_a.get("type", "impact")))[0]
			var defn := float(Game.stats.get("defense", 0.0))
			if t0 in Stats.PHYS:
				defn *= float(Game.stats.get("phys_defense_mult", 1.0))
			var resist: Dictionary = Game.stats.get("resist", {})
			var raw := best * float(DB.cfg("difficulty.bearer.enemy_damage", 1.0))
			var dmg := Stats.final_damage(raw, t0, lv, defn, float(resist.get(t0, 0.0)), 1.0, 1.05)
			var hpm := float(Game.stats["hp_max"])
			var frac := dmg / hpm
			if frac > worst:
				worst = frac
				worst_s = "%s (%s) contra %s Nv %d: %d de %d" % [str(e.get("name", eid)), str(best_a.get("name", "")), cls, lv, int(dmg), int(hpm)]
			_ok(dmg < hpm, "%s mata %s de vida cheia com um golpe (%d ≥ %d)" % [eid, cls, int(dmg), int(hpm)])
			# informativo: à noite (multiplicador do inimigo) e na dificuldade Mártir
			var night_m := float(e.get("night", {}).get("damage_mult", DB.cfgf("enemies.night_damage_mult", 1.15)))
			var fn := dmg * night_m * float(DB.cfg("difficulty.martyr.enemy_damage", 1.3)) / hpm
			if fn > worst_night:
				worst_night = fn
				worst_night_s = "%s contra %s Nv %d" % [str(e.get("name", eid)), cls, lv]
	print("Sobrevivência: %s. Golpe mais forte em proporção da vida: %.0f%% — %s" % ["OK" if fails == c0 else "%d falhas" % (fails - c0), worst * 100.0, worst_s])
	print("  (informativo) à noite na dificuldade Mártir: %.0f%% da vida — %s" % [worst_night * 100.0, worst_night_s])


# ======================================================================= 4. artefatos
func _test_artifacts() -> void:
	var ids: Array = DB.artifacts.keys()
	ids.sort()
	# nível 3 (máximo do jogo normal) e nível 4 (Despertar do Novo Jogo+)
	for ng in [0, 1]:
		var c0 := fails
		var combos := 0
		Game.new_game("warrior", "Teste", "bearer")
		Game.state["ng_plus"] = ng
		var p: Dictionary = Game.state["player"]
		p["level"] = 50
		p["attrs"] = _ref_attrs("warrior", 50)
		var top := Game.artifact_max_level()
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				for k in range(j + 1, ids.size()):
					var set3 := [ids[i], ids[j], ids[k]]
					Game.state["artifacts"]["owned"] = {}
					for aid in set3:
						Game.state["artifacts"]["owned"][aid] = top
					Game.state["artifacts"]["equipped"] = set3.duplicate()
					Game.state["artifacts"]["slots"] = 3
					Game.recompute()
					combos += 1
					var bad := _artifact_problem()
					if bad != "":
						_ok(false, "%s (nível %d): %s" % [", ".join(set3), top, bad])
		_ok(combos == 1140, "1.140 combinações de 3 artefatos testadas (%d)" % combos)
		print("Artefatos: %d combinações de 3, nível %d: %s" % [combos, top, "OK" if fails == c0 else "%d falhas" % (fails - c0)])
	Game.state["ng_plus"] = 0


## Invariantes: valores finitos, crítico ≤ 60%, recarga ≤ 50%, nenhuma redução de dano recebido
## chega a 75%, roubo de vida abaixo de 25%, bônus de dano abaixo de +300% por tipo, pelo menos
## 1 carga de Frasco, esquiva grátis com intervalo e vida, mana e stamina positivas.
func _artifact_problem() -> String:
	for k in Game.stats.keys():
		var v: Variant = Game.stats[k]
		if (typeof(v) == TYPE_FLOAT) and (is_nan(float(v)) or is_inf(float(v))):
			return "valor inválido em " + str(k)
	if float(Game.stats["crit"]) > 0.6001:
		return "crítico acima de 60%"
	if float(Game.stats["cdr"]) > 0.5001:
		return "recarga reduzida acima de 50%"
	if float(Game.stats["hp_max"]) < 1.0 or float(Game.stats["stamina_max"]) < 10.0 or float(Game.stats["mana_max"]) < 0.0:
		return "vida, mana ou stamina inválida"
	for k in Game.mods.keys():
		var ks := str(k)
		if ks.begins_with("dmg_taken") and float(Game.mods[k]) <= -0.75:
			return "dano recebido reduzido demais em " + ks
	if Game.m("lifesteal") >= 0.25:
		return "roubo de vida de %.0f%%" % (Game.m("lifesteal") * 100.0)
	for t in Stats.DMG_TYPES:
		for kind in ["melee", "ranged", "spell"]:
			if Hits.damage_bonus([t], kind) > 3.0:
				return "bônus de dano de %s acima de +300%%" % t
	if Game.flask_max() < 1:
		return "Frasco sem cargas"
	if Game.m("free_dodge_s") > 0.0 and Game.m("free_dodge_s") < 1.0:
		return "esquiva grátis sem intervalo"
	if Game.m("revive_pct") > 1.0:
		return "renascer com mais de 100% da vida"
	return ""
