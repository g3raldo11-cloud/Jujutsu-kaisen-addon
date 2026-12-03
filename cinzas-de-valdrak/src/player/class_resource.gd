## Recurso de classe (seção 7/8): Fúria (Guerreiro), Foco (Arqueiro), Pontos de Combo (Ladino),
## Fé (Clérigo) e Almas (Necromante). O Mago usa só mana. Ganhos por evento, perdas, decaimento
## e efeito de limiar (a partir de 50).
class_name ClassResource
extends RefCounted

var cls := ""
var def: Dictionary = {}
var id := ""
var value := 0.0
var max_v := 0.0
var pips := false
var idle := 0.0
var last_target: Object = null
var _decay_acc := 0.0
var still_t := 0.0
var locked := false            # Fúria de Sangue: não gera Fúria enquanto dura


func setup(class_id: String) -> void:
	cls = class_id
	def = DB.classes.get(class_id, {}).get("resource", {})
	id = str(def.get("id", "mana_only"))
	max_v = float(def.get("max", 0))
	pips = bool(def.get("pips", false))


func has_resource() -> bool:
	return max_v > 0.0


func display_name() -> String:
	return str(def.get("name", ""))


func color() -> Color:
	return Color(str(def.get("color", "#FFFFFF")))


func ratio() -> float:
	return value / max_v if max_v > 0.0 else 0.0


func add(v: float) -> void:
	if max_v <= 0.0:
		return
	if v > 0.0:
		if locked:
			return
		v *= 1.0 + Game.m("resource_gain_pct")
		# Fé: com Mácula acima de 50 o ganho cai pela metade
		if id == "faith" and Game.player and Game.player.has_method("macula") and Game.player.macula() > DB.cfgf("macula.stage_whispers", 50):
			v *= float(def.get("macula_gain_mult", 0.5))
		idle = 0.0
	value = clamp(value + v, 0.0, max_v)
	if pips:
		value = floor(value + 0.001)


## Ganho por evento nomeado conforme classes.json ("hit", "kill", "parry"...).
func gain(event: String, data: Dictionary = {}) -> void:
	var g: Dictionary = def.get("gains", {})
	match id:
		"combo":
			if event == "light_hit":
				var tgt: Object = data.get("target", null)
				if last_target != null and is_instance_valid(last_target) and tgt != last_target:
					add(-float(def.get("losses", {}).get("switch_target", 2)))
				last_target = tgt
				add(float(g.get("light_hit_same_target", 1)))
				return
	if g.has(event):
		add(float(g[event]))


func lose(event: String) -> void:
	var l: Dictionary = def.get("losses", {})
	if l.has(event):
		add(-float(l[event]))


func spend(v: float) -> bool:
	if value + 0.001 < v:
		return false
	value -= v
	return true


func threshold() -> bool:
	var th: Dictionary = def.get("threshold", {})
	return not th.is_empty() and value >= float(th.get("min", 50))


func threshold_v(key: String) -> float:
	if not threshold():
		return 0.0
	return float(def.get("threshold", {}).get(key, 0.0))


func tick(delta: float, pl: Node) -> void:
	if max_v <= 0.0:
		return
	idle += delta
	var dec: Dictionary = def.get("decay", {})
	match id:
		"souls":
			_decay_acc += delta
			if _decay_acc >= 10.0:
				_decay_acc = 0.0
				if value > 0.0 and not pl.in_combat():
					value = max(0.0, value - float(dec.get("per_10s", 1)))
		"combo":
			if idle > float(dec.get("delay_s", 6)) + Game.m("resource_decay_delay") and value > 0.0:
				value = 0.0
		_:
			if idle > float(dec.get("delay_s", 5)) + Game.m("resource_decay_delay"):
				value = max(0.0, value - float(dec.get("per_s", 3)) * delta)
	# Fé: Lanternas e oração (parado por alguns segundos)
	if id == "faith":
		if Game.world and Game.world.has_method("in_lantern_light") and Game.world.in_lantern_light(pl.global_position):
			value = min(max_v, value + float(def.get("gains", {}).get("lantern_per_s", 3)) * delta)
		var moving: bool = Vector2(pl.velocity.x, pl.velocity.z).length() > 0.2
		still_t = 0.0 if moving else still_t + delta
		var pr: Dictionary = _passive("prayer")
		if not pr.is_empty() and still_t > float(pr.get("delay_s", 3)) and not pl.in_combat():
			value = min(max_v, value + float(pr.get("faith_s", 5)) * delta)


func _passive(pid: String) -> Dictionary:
	for p in DB.classes.get(cls, {}).get("passives", []):
		if str(p.get("id", "")) == pid:
			return p
	return {}
