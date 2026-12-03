## Servos do Necromante (8C.6): Esqueleto Guerreiro, Esqueleto Arqueiro (Grau 5 de Levantar Servo),
## esqueletos da legião e Cavaleiros Mortos (Exército dos Mortos). São atores com facção "player":
## seguem o dono a até 8 m, atacam o alvo dele, obedecem ao Comando dos Servos (atacar um alvo,
## ocupar um ponto, recuar), têm uma barrinha de vida verde e somem em áreas seguras.
class_name Minion
extends Enemy

var kind := "skeleton_warrior"
var temporary := false            # legião do Exército dos Mortos (não conta no limite)
var dmg_taken := 1.0
var expire_pct := 0.0             # explosão ao expirar (% PM)
var follow_m := 8.0
var hold := false
var hold_pos := Vector3.ZERO
var recall_t := 0.0
var _order: Dictionary = {}
var _order_t := 0.0
var _bar: Label3D
var _bar_shown := -1
var _safe_t := 0.0
var _rise_t := 0.6


## Invoca um servo junto ao dono. hp_v e dmg_v já vêm com Grau e talentos aplicados.
static func summon(owner_node: Node3D, k: String, pos: Vector3, hp_v: float, dmg_v: float, opts: Dictionary = {}) -> Minion:
	var m := Minion.new()
	m.faction = "player"
	m.minion_owner = owner_node
	m.kind = k
	m.temporary = bool(opts.get("temporary", false))
	var parent: Node = FX.root()
	if Game.world and is_instance_valid(Game.world) and Game.world.get("enemies_root") != null:
		parent = Game.world.enemies_root
	parent.add_child(m)
	var p := Hits.ground_at(pos)
	m.global_position = p + Vector3(0, 0.1, 0)
	var lv := Game.level()
	m.setup(k, lv, {"def": Minion.make_def(k, lv, hp_v, dmg_v, float(opts.get("posture", 40.0))), "no_gear": true})
	m.hp_max = hp_v
	m.hp = hp_v
	m.dmg_taken = float(opts.get("dmg_taken", 1.0))
	m.atk_speed_mult = float(opts.get("attack_speed", 1.0))
	if opts.has("lifetime"):
		m.lifetime = float(opts["lifetime"])
	m.expire_pct = float(opts.get("expire_pct", 0.0))
	m.follow_m = float(opts.get("follow_m", 8.0))
	m.ai_state = "follow"
	m._make_bar()
	m.rig.scale = Vector3(1, 0.05, 1)
	var tw := m.create_tween()
	tw.tween_property(m.rig, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.burst(p + Vector3(0, 0.3, 0), "bone", 16, 0.1, 3.0)
	FX.burst(p + Vector3(0, 0.5, 0), "poison", 10, 0.08, 1.5)
	Audio.play("summon", p, -2.0)
	return m


static func make_def(k: String, lv: int, hp_v: float, dmg_v: float, posture_v: float) -> Dictionary:
	var model := {"body": "humanoid", "height": 1.72, "skin": "#DCD3BC", "cloth": "#34342C", "eyes": "#9CFF7A", "hair": "#DCD3BC", "weapon": "sword"}
	var attacks: Array = [
		{"id": "bone_slash", "damage": dmg_v, "type": "slash", "warning": 0.35, "range": 2.0, "kind": "melee"},
		{"id": "bone_flurry", "damage": dmg_v * 0.7, "type": "slash", "warning": 0.4, "range": 2.0, "kind": "combo", "hits": 2, "interval": 0.35, "cooldown": 4},
	]
	var behavior := {}
	var speed := {"walk": 3.0, "run": 6.5}
	match k:
		"skeleton_archer":
			model["weapon"] = "bow"
			attacks = [{"id": "bone_arrow", "damage": dmg_v * 0.8, "type": "pierce", "warning": 0.55, "range": 20.0, "kind": "projectile", "proj_speed": 40.0}]
			behavior = {"ranged": true, "keep_distance": [5, 18]}
		"dead_knight":
			model = {"body": "knight", "height": 2.0, "metal": "#3E3C44", "trim": "#5E7A4A", "glow": "#7FBF5A", "weapon": "longsword", "shield": "kite", "hollow": true}
			attacks = [
				{"id": "dk_slash", "damage": dmg_v, "type": "slash", "warning": 0.5, "range": 2.6, "kind": "combo", "hits": 2, "interval": 0.5},
				{"id": "dk_bash", "damage": dmg_v * 0.6, "type": "impact", "warning": 0.45, "range": 2.2, "kind": "melee", "knockdown": true, "cooldown": 6},
			]
			speed = {"walk": 2.6, "run": 5.2}
		"army_skeleton":
			model["cloth"] = "#2A3A26"
			model["weapon"] = "axe"
	return {
		"id": k, "name": T.t("minion." + k), "family": "undead", "level": lv, "hp": hp_v, "posture": posture_v,
		"defense": 8.0 + lv * 2.5, "resist": {"poison": 0.5, "shadow": 0.3, "light": -0.3}, "immune": ["bleed", "poison"],
		"speed": speed, "attacks": attacks, "behavior": behavior, "weakpoints": {"head": 1.5}, "xp": 0, "loot": [],
		"model": model, "sfx": "knight" if k == "dead_knight" else "skeleton",
	}


func _make_bar() -> void:
	_bar = Label3D.new()
	_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bar.no_depth_test = true
	_bar.fixed_size = true
	_bar.pixel_size = 0.0016
	_bar.font_size = 14
	_bar.outline_size = 3
	_bar.modulate = Color("#7FBF5A") if not temporary else Color("#A8D88A")
	_bar.position = Vector3(0, height + 0.35, 0)
	add_child(_bar)
	_update_bar()


func _update_bar() -> void:
	if _bar == null:
		return
	var n := int(ceil(clamp(hp / max(hp_max, 1.0), 0.0, 1.0) * 8.0))
	if n == _bar_shown:
		return
	_bar_shown = n
	_bar.text = "▮".repeat(n) + "▯".repeat(8 - n)


# =============================================================== ordens
func order_attack(t: Node3D, delay: float) -> void:
	_order = {"kind": "attack", "target": t}
	_order_t = delay


func order_move(p: Vector3, delay: float) -> void:
	_order = {"kind": "move", "pos": p}
	_order_t = delay


func recall(delay: float) -> void:
	_order = {"kind": "recall"}
	_order_t = delay


func _apply_order() -> void:
	match str(_order.get("kind", "")):
		"attack":
			var t: Variant = _order.get("target")
			if t is Node3D and is_instance_valid(t) and t.has_method("is_alive") and t.is_alive():
				target = t
				ai_state = "combat"
				hold = false
				recall_t = 0.0
		"move":
			hold = true
			hold_pos = _order["pos"]
			target = null
			ai_state = "follow"
			recall_t = 0.0
		"recall":
			hold = false
			target = null
			ai_state = "follow"
			_cancel_attack()
			recall_t = 3.0
	_order = {}


# =============================================================== laço
func _physics_process(delta: float) -> void:
	if not dead:
		if not _order.is_empty():
			_order_t -= delta
			if _order_t <= 0.0:
				_apply_order()
		if recall_t > 0.0:
			recall_t -= delta
		_rise_t -= delta
		_safe_t += delta
		if _safe_t >= 1.0:
			_safe_t = 0.0
			_check_owner()
			if dead:
				return
		_update_bar()
		if _rise_t > 0.0:
			velocity = Vector3.ZERO
			return
	super._physics_process(delta)


## Servos somem quando o dono entra em área segura, morre ou fica muito longe.
func _check_owner() -> void:
	if minion_owner == null or not is_instance_valid(minion_owner) or not minion_owner.is_alive():
		die(null, true)
		return
	var op: Vector3 = minion_owner.global_position
	if Game.world and Game.world.has_method("in_safe_zone") and Game.world.in_safe_zone(op):
		vanish()
		return
	if global_position.distance_to(op) > 45.0:
		global_position = Hits.ground_at(op - (minion_owner as Node3D).global_transform.basis.z * -1.5) + Vector3(0, 0.2, 0)
		target = null
		ai_state = "follow"


## Desfaz o servo em pixels verdes, sem explosão.
func vanish() -> void:
	if dead:
		return
	FX.burst(global_position + Vector3(0, 1, 0), "poison", 18, 0.1, 2.0)
	FX.burst(global_position + Vector3(0, 1, 0), "bone", 10, 0.08, 2.0)
	if minion_owner and is_instance_valid(minion_owner) and minion_owner.has_method("on_minion_died"):
		minion_owner.minions.erase(self)
	dead = true
	collision_layer = 0
	queue_free()


func _minion_sense() -> void:
	if minion_owner == null or not is_instance_valid(minion_owner):
		return
	if recall_t > 0.0:
		target = null
		ai_state = "follow"
		return
	var cmd: Variant = minion_owner.get("minion_command")
	if cmd is Node3D and is_instance_valid(cmd) and cmd.has_method("is_alive") and cmd.is_alive():
		target = cmd
		ai_state = "combat"
		hold = false
		return
	var anchor: Vector3 = hold_pos if hold else (minion_owner as Node3D).global_position
	if target == null or not is_instance_valid(target) or not target.has_method("is_alive") or not target.is_alive() or target.global_position.distance_to(anchor) > 22.0:
		target = null
		# ataca o inimigo mais próximo do alvo do dono (ou de quem está atacando o dono)
		var focus: Variant = minion_owner.get("lock_target")
		var ref: Vector3 = anchor
		if focus is Node3D and is_instance_valid(focus) and focus.has_method("is_alive") and focus.is_alive():
			ref = (focus as Node3D).global_position
		var best := 16.0 if not hold else 9.0
		for e in Hits.hostiles_of("player"):
			if e.get("hidden") == true:
				continue
			var d: float = e.global_position.distance_to(ref)
			if e.global_position.distance_to(anchor) > 20.0:
				continue
			if d < best:
				best = d
				target = e
	ai_state = "combat" if target else "follow"


func _think(delta: float) -> Vector3:
	if ai_state == "follow" and minion_owner and is_instance_valid(minion_owner):
		var goal: Vector3 = hold_pos if hold else (minion_owner as Node3D).global_position
		var lim: float = 1.5 if hold else minf(follow_m * 0.5, 4.0)
		var d := flat_dist(goal)
		if d > lim:
			return _move_to(goal, run_speed if d > 6.0 else walk_speed, delta)
		if not hold:
			_face((minion_owner as Node3D).global_position + (minion_owner as Node3D).global_transform.basis.z * -6.0, delta * 2.0)
		return Vector3.ZERO
	return super._think(delta)


func take_hit(h: Dictionary) -> float:
	var hh := h
	if dmg_taken != 1.0:
		hh = h.duplicate()
		hh["mult"] = float(h.get("mult", 1.0)) * dmg_taken
	var r := super.take_hit(hh)
	_update_bar()
	return r


## Recebe parte do dano que iria para o Necromante (Sombra dos Mortos).
func share_damage(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hp -= amount
	rig.flash(Color("#9CFF7A"), 0.1)
	_update_bar()
	if hp <= 0.0:
		die(null)


func _expire() -> void:
	if expire_pct > 0.0 and not dead:
		var pos := global_position + Vector3(0, 0.8, 0)
		FX.burst(pos, "shadow", 20, 0.12, 5.0)
		FX.ring(global_position, 3.0, Color("#5E7A4A"), 0.3)
		Audio.play("shadow_impact", pos, -3.0)
		for e in Hits.actors_in(global_position, 3.0, "player"):
			var h := Hits.player_hit("pm", expire_pct, "shadow", {"kind": "aoe", "posture": 15.0, "ability": "army_expire"})
			h["pos"] = e.global_position + Vector3(0, 1, 0)
			h["dir"] = (e.global_position - global_position).normalized()
			Hits.deliver(e, h)
	die(null, true)
	if minion_owner and is_instance_valid(minion_owner) and minion_owner.get("minions") != null:
		(minion_owner.minions as Array).erase(self)
