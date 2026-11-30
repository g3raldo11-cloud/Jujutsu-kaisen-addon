extends Node
## Balance: todas as fórmulas de balanceamento (seções 5, 9 e Apêndice A),
## lendo os números de data/balance_config.json.

var cfg: Dictionary:
	get:
		return DataDB.balance


## Lê um valor por caminho com pontos: get_num("derivados.vida.base").
func get_value(path: String, default = null):
	var node = cfg
	for part in path.split("."):
		if node is Dictionary and node.has(part):
			node = node[part]
		else:
			return default
	return node


func num(path: String, default: float = 0.0) -> float:
	var v = get_value(path, default)
	if v is float or v is int:
		return float(v)
	return default


# ------------------------------------------------------------ atributos (5.2)
## Aplica os limites suaves: acima de 40 rende 50%, acima de 60 rende 25%.
func soft_capped(value: float) -> float:
	var c1 := num("atributos.soft_cap_1", 40)
	var r1 := num("atributos.soft_cap_1_rendimento", 0.5)
	var c2 := num("atributos.soft_cap_2", 60)
	var r2 := num("atributos.soft_cap_2_rendimento", 0.25)
	if value <= c1:
		return value
	if value <= c2:
		return c1 + (value - c1) * r1
	return c1 + (c2 - c1) * r1 + (value - c2) * r2


# ------------------------------------------------------------ derivados (5.3)
func max_hp(vit: float, level: int) -> float:
	return num("derivados.vida.base") + num("derivados.vida.por_vit") * soft_capped(vit) + num("derivados.vida.por_nivel") * level


func max_mana(intel: float, level: int) -> float:
	return num("derivados.mana.base") + num("derivados.mana.por_int") * soft_capped(intel) + num("derivados.mana.por_nivel") * level


func max_stamina(res: float) -> float:
	return num("derivados.stamina.base") + num("derivados.stamina.por_res") * soft_capped(res)


func stamina_regen(res: float) -> float:
	return num("derivados.regen_stamina.base") + num("derivados.regen_stamina.por_res") * soft_capped(res)


func mana_regen(intel: float, in_combat: bool) -> float:
	var r := num("derivados.regen_mana.base") + num("derivados.regen_mana.por_int") * soft_capped(intel)
	return r if in_combat else r * num("derivados.regen_mana.fora_de_combate_mult", 2)


func carry_capacity(strength: float, res: float) -> float:
	return num("derivados.carga.base") + num("derivados.carga.por_for") * soft_capped(strength) + num("derivados.carga.por_res") * soft_capped(res)


func player_posture(res: float, armor_posture: float) -> float:
	return num("derivados.postura.base") + num("derivados.postura.por_res") * soft_capped(res) + armor_posture


func crit_chance(dex: float, luck: float) -> float:
	var pct := num("derivados.critico.base_pct") + num("derivados.critico.por_des_pct") * soft_capped(dex) + num("derivados.critico.por_sor_pct") * soft_capped(luck)
	return minf(pct, num("derivados.critico.maximo_pct", 60)) / 100.0


func crit_damage(luck: float) -> float:
	return (num("derivados.dano_critico.base_pct") + num("derivados.dano_critico.por_sor_pct") * soft_capped(luck)) / 100.0


func status_resist(vit: float) -> float:
	return minf(num("derivados.resistencia_status.por_vit_pct") * soft_capped(vit), num("derivados.resistencia_status.maximo_pct", 50)) / 100.0


func macula_resist(vit: float, equip_bonus: float = 0.0) -> float:
	return minf(num("derivados.resistencia_macula.por_vit_pct") * soft_capped(vit) + equip_bonus, num("derivados.resistencia_macula.maximo_pct", 75)) / 100.0


## Bônus de dano da arma pela escala (10.6): soma de máx(0, atributo − 10) × coef × 2,5%.
func weapon_attr_bonus(scaling: Dictionary, attrs: Dictionary) -> float:
	var total := 0.0
	var limiar := num("escala_armas.limiar_atributo", 10)
	var por_ponto := num("escala_armas.bonus_por_ponto", 0.025)
	for attr in scaling.keys():
		var letter := String(scaling[attr])
		var coef := num("escala_armas." + letter, 0.0)
		var value := soft_capped(float(attrs.get(attr, 0)))
		total += maxf(0.0, value - limiar) * coef * por_ponto
	return total


# ------------------------------------------------------------ XP e nível (5.6–5.8)
## XP para passar do nível n para n+1: arredondar_para_dezena(100 × n^1,5 + 60 × n).
func xp_to_next(level: int) -> int:
	var raw := num("xp.base", 100) * pow(float(level), num("xp.expoente", 1.5)) + num("xp.linear", 60) * level
	return int(round(raw / 10.0) * 10.0)


func max_level() -> int:
	return int(num("xp.nivel_maximo", 50))


## Modificador por diferença de nível (5.7). dif = nível do inimigo − nível do jogador.
func xp_level_mult(enemy_level: int, player_level: int) -> float:
	var dif := enemy_level - player_level
	for row in get_value("xp.modificador_diferenca", []):
		if dif >= int(row["min_dif"]):
			return float(row["mult"])
	return 1.0


# ------------------------------------------------------------ inimigos (A6)
func enemy_mult(kind: String, level: int) -> float:
	var l := float(maxi(level, 1) - 1)
	match kind:
		"vida", "dano":
			var c: Array = get_value("inimigos." + kind, [1, 0, 0])
			return float(c[0]) + float(c[1]) * l + float(c[2]) * l * l
		"xp":
			return pow(float(maxi(level, 1)), num("inimigos.xp_expoente", 1.1))
	return 1.0


## Converte um valor da ficha (nível nativo) para outro nível: valor × M(L) / M(nativo).
func scale_enemy_value(value: float, kind: String, native_level: int, level: int) -> float:
	return value * enemy_mult(kind, level) / enemy_mult(kind, native_level)


# ------------------------------------------------------------ dano (9.3)
func defense_reduction(defense: float, attacker_level: int) -> float:
	var d := maxf(defense, 0.0)
	var red := d / (d + num("dano.defesa_constante", 50) + num("dano.defesa_por_nivel_atacante", 10) * attacker_level)
	return minf(red, num("dano.reducao_maxima", 0.75))


## Calcula o dano final em `info` contra uma defesa e resistências. Retorna o valor.
func compute_damage(info: DamageInfo, target_defense: float, resistances: Dictionary) -> float:
	var raw := info.base * info.multiplier * (1.0 + info.bonus_pct)
	var after_def := raw
	if not info.ignore_defense:
		var def := target_defense
		if info.damage_type == "perfuracao":
			def *= 1.0 - num("dano.perfuracao_ignora_def", 0.2)
		after_def = raw * (1.0 - defense_reduction(def, info.attacker_level))
	var resist := float(resistances.get(info.damage_type, 0.0))
	resist = clampf(resist, -0.5, 0.8)
	var crit := 1.0
	info.was_crit = info.force_crit or randf() < info.crit_chance
	if info.was_crit:
		crit = info.crit_mult
	var variation := 1.0
	if not info.no_variation:
		var v: Array = get_value("dano.variacao", [0.95, 1.05])
		variation = randf_range(float(v[0]), float(v[1]))
	var final := after_def * (1.0 - resist) * crit * info.weak_mult * info.stealth_mult * variation
	info.final_amount = maxf(final, 1.0)
	return info.final_amount


# ------------------------------------------------------------ dificuldade (19.3)
func diff(key: String, default: float = 1.0) -> float:
	return num("dificuldade.%s.%s" % [Settings.difficulty(), key], default)


func melee_tokens() -> int:
	return int(num("fichas_ataque.corpo_a_corpo." + Settings.difficulty(), 2))
