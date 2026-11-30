class_name DamageInfo
extends RefCounted
## Descreve um golpe do começo ao fim (fluxo em 9.13): quem bateu, o tipo, os
## multiplicadores e, depois do cálculo, o resultado.

var source: Node = null
var target: Node = null
var attack_id: String = ""
var ability_id: String = ""

# Entrada do cálculo (9.3)
var base: float = 0.0            ## Dano base (PF do jogador ou valor da ficha do inimigo)
var multiplier: float = 1.0      ## Multiplicador do ataque (ex.: 1,2 na estocada)
var bonus_pct: float = 0.0       ## Soma dos bônus percentuais (talentos, buffs, Fúria...)
var damage_type: String = "corte"
var attacker_level: int = 1
var posture: float = 0.0         ## Dano à Postura (9.4)
var crit_chance: float = 0.0
var crit_mult: float = 1.5
var force_crit: bool = false
var weak_mult: float = 1.0       ## Ponto fraco (cabeça ×2,0 etc.)
var weak_part: String = ""
var stealth_mult: float = 1.0
var no_variation: bool = false
var ignore_defense: bool = false
var lifesteal: float = 0.0

# Propriedades do golpe
var is_heavy: bool = false
var is_melee: bool = true
var is_projectile: bool = false
var blockable: bool = true
var parryable: bool = true
var knockdown: bool = false
var stun_time: float = 0.0
var push: Vector3 = Vector3.ZERO
var buildups: Dictionary = {}    ## "sangramento": 8, "queimadura": 20 ...
var hit_position: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.ZERO

# Resultado
var final_amount: float = 0.0
var was_crit: bool = false
var was_blocked: bool = false
var was_parried: bool = false
var killed: bool = false


func is_physical() -> bool:
	return damage_type == "corte" or damage_type == "impacto" or damage_type == "perfuracao"


func duplicate_info() -> DamageInfo:
	var d := DamageInfo.new()
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = get(p.name)
			if v is Dictionary:
				v = v.duplicate()
			d.set(p.name, v)
	return d
