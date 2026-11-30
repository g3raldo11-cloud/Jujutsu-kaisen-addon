extends Node
## Testes automáticos das fórmulas (19.7) com valores conhecidos do documento
## (seção 5 e Apêndice A), mais simulações de tempo para matar e de sobrevivência.
## Uso: godot --headless --path . res://tests/test_formulas.tscn

var failures := 0
var checks := 0


func _ready() -> void:
	_run()
	print("\n%d verificações, %d falha(s)" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func eq(label: String, got, want, tol := 0.051) -> void:
	checks += 1
	var ok := false
	if (got is float or got is int) and (want is float or want is int):
		ok = absf(float(got) - float(want)) <= tol
	else:
		ok = got == want
	if not ok:
		failures += 1
		print("FALHOU  %s: obtido %s, esperado %s" % [label, str(got), str(want)])
	else:
		print("ok      %s = %s" % [label, str(got)])


func _run() -> void:
	# A1: XP por nível
	for row in [[1, 160], [2, 400], [3, 700], [4, 1040], [9, 3240], [10, 3760], [25, 14000], [49, 37240]]:
		eq("XP(%d)" % row[0], Balance.xp_to_next(row[0]), row[1], 0.0)
	# 5.2: limites suaves
	eq("soft_cap(30)", Balance.soft_capped(30), 30.0)
	eq("soft_cap(50)", Balance.soft_capped(50), 45.0)
	eq("soft_cap(70)", Balance.soft_capped(70), 52.5)
	# 5.5: Guerreiro Nv 1 (Vida 249, Mana 82, Stamina 128, crítico 8,4%)
	var st := Stats.new()
	st.setup_class("guerreiro")
	eq("Guerreiro vida Nv1", st.max_hp(), 249.0)
	eq("Guerreiro mana Nv1", st.max_mana(), 82.0)
	eq("Guerreiro stamina Nv1", st.max_stamina(), 128.0)
	eq("Guerreiro crítico Nv1 (%)", st.crit_chance() * 100.0, 8.4)
	# A2, linha do Nv 10: FOR 25 DES 9 INT 5 VIT 21 RES 18 SOR 6 → 402 / 100 / 152 / 8,6%
	eq("A2 vida Nv10", Balance.max_hp(21, 10), 402.0)
	eq("A2 mana Nv10", Balance.max_mana(5, 10), 100.0)
	eq("A2 stamina Nv10", Balance.max_stamina(18), 152.0)
	eq("A2 crítico Nv10 (%)", Balance.crit_chance(9, 6) * 100.0, 8.6)
	# A2, linha do Nv 50 (com limite suave): VIT 55 → 920 de vida
	eq("A2 vida Nv50", Balance.max_hp(55, 50), 920.0)
	# 10.6: FOR 40 com escala A = +60%
	eq("escala FOR 40 A", Balance.weapon_attr_bonus({"FOR": "A"}, {"FOR": 40}), 0.6, 0.0001)
	# A6: Goblin Saqueador (ficha Nv 2: vida 60, faca 18, XP 25)
	for row in [[1, 54, 17, 12], [5, 78, 22, 68], [10, 111, 28, 147], [20, 193, 42, 315]]:
		eq("A6 vida Nv%d" % row[0], round(Balance.scale_enemy_value(60, "vida", 2, row[0])), row[1], 0.0)
		eq("A6 dano Nv%d" % row[0], round(Balance.scale_enemy_value(18, "dano", 2, row[0])), row[2], 0.0)
		eq("A6 XP Nv%d" % row[0], round(Balance.scale_enemy_value(25, "xp", 2, row[0])), row[3], 0.0)
	# 5.7: modificador de XP por diferença de nível
	for row in [[10, 5, 1.5], [8, 5, 1.25], [5, 5, 1.0], [2, 5, 0.6], [1, 7, 0.3], [1, 12, 0.05]]:
		eq("XP mod inimigo %d vs jogador %d" % [row[0], row[1]], Balance.xp_level_mult(row[0], row[1]), row[2], 0.0001)
	# 9.3: dano
	var info := DamageInfo.new()
	info.base = 100.0
	info.attacker_level = 5
	info.no_variation = true
	Balance.compute_damage(info, 50.0, {})
	eq("dano 100 vs DEF 50 (Nv 5)", info.final_amount, 66.667, 0.01)
	info.damage_type = "perfuracao"
	Balance.compute_damage(info, 50.0, {})
	eq("perfuração ignora 20% da DEF", info.final_amount, 100.0 * (1.0 - 40.0 / 140.0), 0.01)
	info.damage_type = "corte"
	Balance.compute_damage(info, 100000.0, {})
	eq("redução máxima 75%", info.final_amount, 25.0, 0.01)
	info.weak_mult = 2.0
	info.force_crit = true
	info.crit_mult = 1.5
	Balance.compute_damage(info, 0.0, {"corte": 0.2})
	eq("crítico × ponto fraco × resistência", info.final_amount, 100.0 * 0.8 * 1.5 * 2.0, 0.01)
	# 5.8: subir de nível dá 3 pontos de atributo e 1 de habilidade; Grito de Guerra libera no Nv 3
	var s2 := Stats.new()
	s2.setup_class("guerreiro")
	var lv := s2.add_xp(560)
	s2.unlock_abilities_for_level()
	eq("níveis ganhos com 560 XP", lv.size(), 2, 0.0)
	eq("nível após 560 XP", s2.level, 3, 0.0)
	eq("pontos de atributo", s2.attr_points, 6, 0.0)
	eq("pontos de habilidade", s2.skill_points, 2, 0.0)
	eq("Grito de Guerra liberado no Nv 3", s2.ability_rank("warrior_war_cry"), 1, 0.0)
	eq("Golpe Sísmico ainda bloqueado", s2.ability_rank("warrior_seismic_slam"), 0, 0.0)
	_simulations()


## 19.7: tempo para matar (meta 2–8 s comuns, 15–35 s ogros) e sobrevivência
## (nenhum inimigo comum mata o jogador de vida cheia com um golpe no nível nativo).
func _simulations() -> void:
	print("\n-- Simulação (Guerreiro, equipamento inicial, golpes leves contínuos) --")
	var levels := {2: 3, 3: 3, 9: 9}
	for id in ["goblin_raider", "goblin_archer", "ogre_chained"]:
		var e := DataDB.get_enemy(id)
		var native := int(e["nivel_nativo"])
		var plv: int = levels.get(native, native)
		var st := Stats.new()
		st.setup_class("guerreiro")
		while st.level < plv:
			st.add_xp(st.xp_needed() - st.xp)
		# Build de referência do A2: pontos em FOR, VIT e RES
		var cycle := ["FOR", "VIT", "RES"]
		var k := 0
		while st.attr_points > 0:
			st.attrs[cycle[k % 3]] += 1
			st.attr_points -= 1
			k += 1
		var pf := st.physical_power()
		var info := DamageInfo.new()
		info.base = pf
		info.attacker_level = st.level
		info.no_variation = true
		info.crit_chance = 0.0
		Balance.compute_damage(info, float(e["defesa"]), e.get("resistencias", {}))
		var per_hit := info.final_amount * (1.0 + st.crit_chance() * (st.crit_damage() - 1.0))
		var hits := ceili(float(e["vida"]) / per_hit)
		# Combo leve: 0,15 + 0,12 + 0,25 s por golpe, um pouco mais rápido com DES.
		var secs := hits * 0.52 / (1.0 + st.attr("DES") * 0.005)
		print("%-26s Nv%-2d vida %-4d dano/golpe %5.1f  golpes %-3d tempo ~%.1f s" % [e["nome"], native, int(e["vida"]), per_hit, hits, secs])
		var worst := 0.0
		for a in e.get("ataques", []):
			var hit := DamageInfo.new()
			hit.base = float(a["dano"]) * maxf(1.0, float(a.get("dano_2", 0)) / float(a["dano"]))
			hit.attacker_level = native
			hit.no_variation = true
			Balance.compute_damage(hit, st.armor_defense(), {})
			worst = maxf(worst, hit.final_amount)
		eq("%s: maior golpe < vida do jogador Nv%d" % [id, plv], 1 if worst < st.max_hp() else 0, 1, 0.0)
		print("    maior golpe recebido: %.0f de %.0f de vida (%.0f%%)" % [worst, st.max_hp(), worst / st.max_hp() * 100.0])
