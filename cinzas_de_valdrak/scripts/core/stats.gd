class_name Stats
extends RefCounted
## StatsSystem + ProgressionSystem do jogador (seção 5): atributos, derivados,
## XP, níveis, pontos de atributo/habilidade e graus das habilidades.

signal changed

const ATTRS := ["FOR", "DES", "INT", "VIT", "RES", "SOR"]

var class_id: String = "guerreiro"
var level: int = 1
var xp: int = 0                       ## XP acumulado dentro do nível atual
var attrs: Dictionary = {}
var pending: Dictionary = {}          ## pontos alocados ainda não confirmados ("Aplicar")
var attr_points: int = 0
var skill_points: int = 0
var ability_ranks: Dictionary = {}    ## id -> grau (0 = bloqueada)
var equipment: Dictionary = {}        ## slot -> id do item


func setup_class(id: String) -> void:
	class_id = id
	var c := DataDB.get_class_data(id)
	attrs = {}
	for a in ATTRS:
		attrs[a] = int(c.get("atributos_iniciais", {}).get(a, 5))
	pending = {}
	equipment = c.get("equipamento_inicial", {}).duplicate()
	ability_ranks = {}
	for ab_id in c.get("habilidades", []):
		ability_ranks[ab_id] = 0
	unlock_abilities_for_level()


# ------------------------------------------------------------ atributos
func attr(name: String, preview: bool = false) -> int:
	return int(attrs.get(name, 0)) + (int(pending.get(name, 0)) if preview else 0)


func attrs_dict(preview: bool = false) -> Dictionary:
	var d := {}
	for a in ATTRS:
		d[a] = attr(a, preview)
	return d


func allocate(name: String) -> bool:
	if attr_points <= 0 or attr(name, true) >= int(Balance.num("atributos.maximo", 99)):
		return false
	pending[name] = int(pending.get(name, 0)) + 1
	attr_points -= 1
	changed.emit()
	return true


func unallocate(name: String) -> bool:
	if int(pending.get(name, 0)) <= 0:
		return false
	pending[name] = int(pending[name]) - 1
	attr_points += 1
	changed.emit()
	return true


func has_pending() -> bool:
	for a in pending.keys():
		if int(pending[a]) > 0:
			return true
	return false


func apply_pending() -> void:
	for a in pending.keys():
		attrs[a] = int(attrs.get(a, 0)) + int(pending[a])
	pending = {}
	changed.emit()
	Events.stats_changed.emit()


func undo_pending() -> void:
	for a in pending.keys():
		attr_points += int(pending[a])
	pending = {}
	changed.emit()


# ------------------------------------------------------------ derivados (5.3)
func max_hp(preview: bool = false) -> float:
	return Balance.max_hp(attr("VIT", preview), level)


func max_mana(preview: bool = false) -> float:
	return Balance.max_mana(attr("INT", preview), level)


func max_stamina(preview: bool = false) -> float:
	return Balance.max_stamina(attr("RES", preview))


func stamina_regen(preview: bool = false) -> float:
	return Balance.stamina_regen(attr("RES", preview))


func mana_regen(in_combat: bool, preview: bool = false) -> float:
	return Balance.mana_regen(attr("INT", preview), in_combat)


func crit_chance(preview: bool = false) -> float:
	return Balance.crit_chance(attr("DES", preview), attr("SOR", preview))


func crit_damage(preview: bool = false) -> float:
	return Balance.crit_damage(attr("SOR", preview))


func carry_capacity(preview: bool = false) -> float:
	return Balance.carry_capacity(attr("FOR", preview), attr("RES", preview))


func max_posture(preview: bool = false) -> float:
	return Balance.player_posture(attr("RES", preview), armor_posture())


func status_resist(preview: bool = false) -> float:
	return Balance.status_resist(attr("VIT", preview))


func macula_resist(preview: bool = false) -> float:
	return Balance.macula_resist(attr("VIT", preview))


func item_find(preview: bool = false) -> float:
	return Balance.soft_capped(attr("SOR", preview)) / 100.0


# ------------------------------------------------------------ equipamento
func weapon() -> Dictionary:
	return DataDB.get_item(String(equipment.get("arma", "")))


func shield() -> Dictionary:
	return DataDB.get_item(String(equipment.get("mao_secundaria", "")))


func armor_pieces() -> Array:
	var out: Array = []
	for slot in ["cabeca", "peito", "maos", "pernas", "pes"]:
		if equipment.has(slot):
			var it := DataDB.get_item(String(equipment[slot]))
			if not it.is_empty():
				out.append(it)
	return out


func armor_defense() -> float:
	var d := 0.0
	for it in armor_pieces():
		d += float(it.get("defesa", 0))
	return d


func armor_posture() -> float:
	var p := 0.0
	for it in armor_pieces():
		p += float(it.get("postura", 0))
	return p


## Peças de malha ou placas (para a passiva Couro Curtido, 6.3).
func heavy_armor_pieces() -> int:
	var n := 0
	for it in armor_pieces():
		if String(it.get("material", "")) in ["malha", "placas"]:
			n += 1
	return n


func equip_weight() -> float:
	var w := 0.0
	for slot in equipment.keys():
		w += float(DataDB.get_item(String(equipment[slot])).get("peso", 0.0))
	return w


## Faixa de carga (10.4): "leve", "media", "pesada" ou "sobrecarregado".
func load_class() -> String:
	var ratio := equip_weight() / maxf(carry_capacity(), 1.0)
	if ratio <= Balance.num("carga_faixas.leve", 0.3):
		return "leve"
	if ratio <= Balance.num("carga_faixas.media", 0.7):
		return "media"
	if ratio <= Balance.num("carga_faixas.pesada", 1.0):
		return "pesada"
	return "sobrecarregado"


## Poder Físico (5.4): dano da arma com o bônus de atributos (e melhorias, no futuro).
func physical_power(preview: bool = false) -> float:
	var w := weapon()
	if w.is_empty():
		return 0.0
	var base := float(w.get("dano_base", 0))
	var bonus := Balance.weapon_attr_bonus(w.get("escala", {}), attrs_dict(preview))
	var pf := base * (1.0 + bonus)
	# Requisito não cumprido: −40% de dano (5.12)
	for req in w.get("requisito", {}).keys():
		if attr(req, preview) < int(w["requisito"][req]):
			pf *= 0.6
			break
	return pf


# ------------------------------------------------------------ XP e níveis
func xp_needed() -> int:
	return Balance.xp_to_next(level)


## Soma XP; retorna a lista de níveis alcançados.
func add_xp(amount: int) -> Array:
	var gained: Array = []
	if level >= Balance.max_level():
		return gained
	xp += maxi(amount, 0)
	while level < Balance.max_level() and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		attr_points += int(Balance.num("xp.pontos_atributo_por_nivel", 3))
		skill_points += int(Balance.num("xp.pontos_habilidade_por_nivel", 1))
		gained.append(level)
	if level >= Balance.max_level():
		xp = 0
	changed.emit()
	return gained


## Libera no Grau 1 as habilidades cujo nível de desbloqueio foi alcançado (5.11).
func unlock_abilities_for_level() -> Array:
	var unlocked: Array = []
	for id in ability_ranks.keys():
		if int(ability_ranks[id]) == 0:
			var a := DataDB.get_ability(id)
			if level >= int(a.get("nivel_desbloqueio", 99)):
				ability_ranks[id] = 1
				unlocked.append(id)
	return unlocked


func ability_rank(id: String) -> int:
	return int(ability_ranks.get(id, 0))


func can_rank_up(id: String) -> bool:
	var r := ability_rank(id)
	return r >= 1 and r < 5 and skill_points > 0


func rank_up(id: String) -> bool:
	if not can_rank_up(id):
		return false
	ability_ranks[id] = ability_rank(id) + 1
	skill_points -= 1
	changed.emit()
	return true


# ------------------------------------------------------------ salvamento
func to_dict() -> Dictionary:
	return {
		"class_id": class_id, "level": level, "xp": xp, "attrs": attrs.duplicate(),
		"attr_points": attr_points, "skill_points": skill_points,
		"ability_ranks": ability_ranks.duplicate(), "equipment": equipment.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	class_id = String(d.get("class_id", "guerreiro"))
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	attrs = {}
	var src: Dictionary = d.get("attrs", {})
	for a in ATTRS:
		attrs[a] = int(src.get(a, 5))
	attr_points = int(d.get("attr_points", 0))
	skill_points = int(d.get("skill_points", 0))
	ability_ranks = {}
	var ranks: Dictionary = d.get("ability_ranks", {})
	for k in ranks.keys():
		ability_ranks[k] = int(ranks[k])
	equipment = d.get("equipment", {}).duplicate()
	pending = {}
	changed.emit()
