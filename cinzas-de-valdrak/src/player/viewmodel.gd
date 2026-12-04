## Vista em primeira pessoa (seção 17.4): braços e arma em voxels, desenhados por uma câmera própria
## (camada 2) para não atravessar paredes. Tudo é animado por código: balanço da cabeça, atraso ao
## virar a câmera, golpes por tipo de ataque, bloqueio, aparar, puxar o arco, recarregar a besta,
## conjurar, carregar magias, arremessar, beber poções, golpes finais e as habilidades de classe.
class_name Viewmodel
extends Node3D

const VM_LAYER := 2
const SHOULDER_R := Vector3(0.42, -0.78, 0.25)
const SHOULDER_L := Vector3(-0.42, -0.78, 0.25)
const HIDDEN_L := Vector3(-0.34, -0.75, -0.45)

## Poses dos golpes: [posição de preparo, rotação de preparo, posição do golpe, rotação do golpe].
const SWINGS := {
	"diag": [Vector3(0.40, -0.02, -0.38), Vector3(0.5, -0.3, -0.9), Vector3(-0.22, -0.42, -0.52), Vector3(-1.3, 0.5, 1.0)],
	"diag_rev": [Vector3(-0.18, -0.05, -0.40), Vector3(0.4, 0.4, 0.9), Vector3(0.38, -0.40, -0.50), Vector3(-1.3, -0.4, -1.1)],
	"horiz": [Vector3(0.48, -0.16, -0.30), Vector3(-0.1, -0.9, -1.4), Vector3(-0.30, -0.20, -0.48), Vector3(-0.1, 0.9, -1.4)],
	"horiz_rev": [Vector3(-0.30, -0.16, -0.32), Vector3(-0.1, 0.9, 1.4), Vector3(0.45, -0.20, -0.46), Vector3(-0.1, -0.9, 1.4)],
	"vertical": [Vector3(0.12, 0.12, -0.30), Vector3(1.0, 0.0, 0.1), Vector3(0.06, -0.42, -0.58), Vector3(-1.5, 0.0, 0.1)],
	"overhead": [Vector3(0.10, 0.20, -0.25), Vector3(1.3, 0.0, 0.2), Vector3(0.04, -0.45, -0.60), Vector3(-1.6, 0.0, 0.0)],
	"thrust": [Vector3(0.30, -0.22, -0.22), Vector3(-1.45, 0.0, 0.0), Vector3(0.10, -0.16, -0.80), Vector3(-1.55, 0.0, 0.0)],
	"double_thrust": [Vector3(0.28, -0.22, -0.22), Vector3(-1.45, 0.0, 0.0), Vector3(0.06, -0.14, -0.78), Vector3(-1.55, 0.0, 0.0)],
	"spin": [Vector3(0.50, -0.10, -0.22), Vector3(-0.2, -1.2, -1.4), Vector3(-0.40, -0.18, -0.42), Vector3(-0.2, 1.2, -1.4)],
	"right": [Vector3(0.40, -0.05, -0.38), Vector3(0.3, -0.3, -0.8), Vector3(-0.10, -0.36, -0.55), Vector3(-1.2, 0.4, 0.9)],
	"left": [Vector3(-0.40, -0.05, -0.38), Vector3(0.3, 0.3, 0.8), Vector3(0.10, -0.36, -0.55), Vector3(-1.2, -0.4, -0.9)],
	"cross": [Vector3(0.36, 0.02, -0.36), Vector3(0.4, -0.3, -0.8), Vector3(-0.16, -0.38, -0.55), Vector3(-1.3, 0.4, 0.9)],
	"jab": [Vector3(0.24, -0.26, -0.30), Vector3(-0.2, 0.0, 0.0), Vector3(0.08, -0.14, -0.70), Vector3(-0.3, 0.0, 0.0)],
	"jab_left": [Vector3(-0.24, -0.26, -0.30), Vector3(-0.2, 0.0, 0.0), Vector3(-0.08, -0.14, -0.70), Vector3(-0.3, 0.0, 0.0)],
	"kick": [Vector3(0.30, -0.50, -0.40), Vector3(0.0, 0.0, 0.0), Vector3(0.30, -0.60, -0.40), Vector3(0.0, 0.0, 0.0)],
	"staff": [Vector3(0.36, -0.04, -0.36), Vector3(0.3, -0.4, -0.9), Vector3(-0.20, -0.36, -0.55), Vector3(-1.2, 0.5, 1.0)],
}

const CAST_COLORS := {
	"fireball": "#FF8A30", "charge": "#9FD0FF", "blast": "#9FD0FF", "missile": "#B8C8FF", "ray": "#E0F0FF", "shard": "#BFE3F2",
	"nova": "#BFE3F2", "lightning": "#E8F0FF", "spark": "#C8E0FF", "step": "#8A4AB8", "rift": "#8A4AB8", "breath": "#6A4A8A",
	"bless": "#F2D27A", "pillar": "#FFF2C0", "shield": "#F2D27A", "judgment": "#FFF2C0", "spear": "#DCD3BC", "corpse": "#7FBF5A",
	"raise": "#7FBF5A", "plague": "#7FBF5A", "pact": "#7FBF5A", "army": "#7FBF5A",
}

var pl: Node3D                       # Player
var root: Node3D                     # recebe balanço e atraso
var r_pos: Node3D                    # mão direita (posição)
var r_rot: Node3D                    # mão direita (rotação da arma)
var l_pos: Node3D
var l_rot: Node3D
var r_arm: MeshInstance3D
var l_arm: MeshInstance3D
var weapon: MeshInstance3D
var offhand: MeshInstance3D
var torch_mesh: MeshInstance3D
var flame: MeshInstance3D
var orb: MeshInstance3D              # brilho de magia na mão esquerda
var arrow: MeshInstance3D
var item_mesh: MeshInstance3D        # poção / comida / bomba na mão
var style := "melee"
var wtype := ""
var otype := ""
var two_handed := false
var dual := false
var torch_on := false
var blocking := false
var draw_k := 0.0
var charge_k := 0.0
var charging := false
var whirl := false
var _tw_r: Tween
var _tw_l: Tween
var _busy_r := 0.0
var _busy_l := 0.0
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _kick := Vector3.ZERO
var _orb_color := Color("#9FD0FF")
var _orb_t := 0.0
var _whirl_t := 0.0


func setup(p: Node3D) -> void:
	pl = p
	root = Node3D.new()
	root.name = "Root"
	add_child(root)
	r_pos = _node("RightPos", root)
	r_rot = _node("RightRot", r_pos)
	l_pos = _node("LeftPos", root)
	l_rot = _node("LeftRot", l_pos)
	r_arm = _mesh(r_pos)
	l_arm = _mesh(l_pos)
	weapon = _mesh(r_rot)
	offhand = _mesh(l_rot)
	torch_mesh = _mesh(l_rot)
	torch_mesh.mesh = Models.weapon_fp("torch", 1)
	torch_mesh.visible = false
	flame = _mesh(l_rot)
	var fm := SphereMesh.new()
	fm.radius = 0.05
	fm.height = 0.12
	fm.radial_segments = 6
	fm.rings = 3
	flame.mesh = fm
	flame.material_override = Shaders.glow_mat(Color("#FFB040"), 0.3)
	flame.position = Vector3(0.0, 0.52, 0.0)
	flame.visible = false
	orb = _mesh(l_pos)
	var om := SphereMesh.new()
	om.radius = 0.05
	om.height = 0.1
	om.radial_segments = 8
	om.rings = 4
	orb.mesh = om
	orb.material_override = Shaders.glow_mat(Color("#9FD0FF"), 0.4).duplicate()
	orb.position = Vector3(0.0, 0.06, -0.14)
	orb.visible = false
	arrow = _mesh(r_pos)
	arrow.mesh = _arrow_mesh()
	arrow.visible = false
	item_mesh = _mesh(r_rot)
	item_mesh.visible = false
	r_pos.position = _rest_r()
	l_pos.position = HIDDEN_L
	refresh()


func _node(n: String, parent: Node3D) -> Node3D:
	var x := Node3D.new()
	x.name = n
	parent.add_child(x)
	return x


func _mesh(parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.layers = VM_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = Shaders.world_mat(Color.WHITE)
	mi.extra_cull_margin = 4.0
	parent.add_child(mi)
	return mi


func _arrow_mesh() -> ArrayMesh:
	var v := Vox.new(0.02, 3)
	v.box(0, 0, -30, 0, 0, 0, Color("#7A5A3A"))
	v.box(-1, 0, -33, 1, 0, -31, Color("#9A9AA2"))
	v.box(0, -1, -34, 0, 1, -33, Color("#B8B8C8"))
	v.box(-1, 0, 0, 1, 0, 3, Color("#D8D0B8"))
	v.box(0, -1, 0, 0, 1, 3, Color("#B84A3A"))
	return v.build(Vector3.ZERO)


func _bottle_mesh(c: Color) -> ArrayMesh:
	var v := Vox.new(0.02, 5)
	v.ellipsoid(0, 3, 0, 3, 3.5, 3, c)
	v.box(-1, 6, -1, 1, 9, 1, Color("#C8D8D8"))
	v.box(-1, 10, -1, 1, 10, 1, Color("#6A4A2A"))
	return v.build(Vector3.ZERO)


func _food_mesh() -> ArrayMesh:
	var v := Vox.new(0.02, 6)
	v.ellipsoid(0, 0, 0, 4, 3, 3, Color("#A06A3A"))
	v.ellipsoid(0, 2, 0, 3, 1.5, 2, Color("#C89A5A"))
	return v.build(Vector3.ZERO)


## Relê o equipamento ativo (troca de arma, conjunto, armadura).
func refresh() -> void:
	if pl == null:
		return
	var main_it: Dictionary = Game.inv.active_main()
	var off_it: Dictionary = Game.inv.active_off()
	wtype = str(main_it.get("type", ""))
	otype = str(off_it.get("type", ""))
	var cat := "unarmed" if main_it.is_empty() else ItemGen.weapon_category(main_it)
	two_handed = not main_it.is_empty() and ItemGen.is_two_handed(main_it) and cat == "melee"
	dual = not off_it.is_empty() and str(off_it.get("kind", "")) == "weapon"
	match cat:
		"bow":
			style = "bow"
		"crossbow":
			style = "crossbow"
		"staff", "wand":
			style = "staff"
		"unarmed":
			style = "unarmed"
		_:
			style = "melee"
	var cls := str(Game.state["player"]["class_id"])
	var sleeve := Color(str(DB.classes.get(cls, {}).get("color", "#5A4A3A"))).darkened(0.35)
	var chest: Dictionary = Game.inv.equipped("chest")
	if not chest.is_empty():
		var at := str(chest.get("look", chest.get("armor_type", chest.get("type", ""))))
		sleeve = {"cloth": sleeve, "leather": Color("#6A4A32"), "chain": Color("#7A7A82"), "plate": Color("#8A8A94")}.get(at, sleeve)
		if chest.has("dye"):
			sleeve = Color(str(chest["dye"]))
	var hands: Dictionary = Game.inv.equipped("hands")
	var gaunt := not hands.is_empty() and str(hands.get("armor_type", hands.get("type", ""))) in ["chain", "plate"]
	var arm_mesh := Models.fp_arm(sleeve, Color("#C8A088"), gaunt)
	r_arm.mesh = arm_mesh
	l_arm.mesh = arm_mesh
	weapon.visible = not main_it.is_empty()
	if not main_it.is_empty():
		weapon.mesh = Models.weapon_fp(wtype, int(main_it.get("tier", 1)), str(main_it.get("rarity", "common")))
	offhand.visible = not off_it.is_empty()
	if not off_it.is_empty():
		var oid := wtype if dual and otype == "" else otype
		offhand.mesh = Models.weapon_fp(oid, int(off_it.get("tier", 1)), str(off_it.get("rarity", "common")))
	# orientação base das armas dentro da mão
	weapon.rotation = Vector3.ZERO
	weapon.position = Vector3.ZERO
	offhand.rotation = Vector3.ZERO
	offhand.position = Vector3.ZERO
	match style:
		"bow":
			# o arco fica na mão esquerda; a direita puxa a corda
			weapon.reparent(l_rot, false)
			weapon.position = Vector3(0, 0, 0)
		_:
			if weapon.get_parent() != r_rot:
				weapon.reparent(r_rot, false)
				weapon.position = Vector3.ZERO
	if otype.begins_with("shield"):
		offhand.rotation = Vector3(0, 0, 0)
	elif otype == "grimoire":
		offhand.rotation = Vector3(-1.2, 0, 0)
	elif otype == "orb":
		offhand.position = Vector3(0, 0.08, -0.05)
	_set_torch_mesh()
	_cancel_tweens()


func set_torch(on: bool) -> void:
	torch_on = on
	_set_torch_mesh()


func _set_torch_mesh() -> void:
	if torch_mesh == null:
		return
	torch_mesh.visible = torch_on
	flame.visible = torch_on
	if torch_on:
		offhand.visible = false
	elif pl:
		offhand.visible = not Game.inv.active_off().is_empty()


# =============================================================== poses
func _rest_r() -> Vector3:
	match style:
		"bow":
			return Vector3(-0.06, -0.22, -0.48)
		"crossbow":
			return Vector3(0.16, -0.24, -0.42)
		"staff":
			return Vector3(0.28, -0.30, -0.46)
		"unarmed":
			return Vector3(0.24, -0.30, -0.46)
	if two_handed:
		return Vector3(0.20, -0.28, -0.44)
	return Vector3(0.27, -0.26, -0.48)


func _rest_r_rot() -> Vector3:
	match style:
		"bow":
			return Vector3(0, 0, 0)
		"crossbow":
			return Vector3(0.0, 0.0, 0.0)
		"staff":
			return Vector3(-0.15, 0.0, 0.18)
		"unarmed":
			return Vector3(-0.3, 0.0, 0.0)
	if two_handed:
		return Vector3(-0.35, 0.2, 0.55)
	if wtype == "dagger":
		return Vector3(-0.9, 0.0, 0.1)
	return Vector3(-0.55, 0.15, 0.3)


func _left_holds() -> bool:
	return torch_on or style == "bow" or dual or otype != ""


func _rest_l() -> Vector3:
	if style == "bow":
		return Vector3(-0.14, -0.16, -0.58)
	if torch_on:
		return Vector3(-0.30, -0.30, -0.50)
	if dual:
		return Vector3(-0.27, -0.26, -0.48)
	if otype.begins_with("shield"):
		return Vector3(-0.40, -0.37, -0.46) + _shield_drop()
	if otype == "grimoire":
		return Vector3(-0.28, -0.30, -0.46)
	if otype == "orb":
		return Vector3(-0.26, -0.28, -0.48)
	if style == "crossbow":
		return Vector3(0.08, -0.27, -0.66)
	return HIDDEN_L


func _rest_l_rot() -> Vector3:
	if style == "bow":
		return Vector3(0.0, 0.0, -0.22)
	if torch_on:
		return Vector3(-0.25, 0.0, -0.1)
	if dual:
		return Vector3(-0.55, -0.15, -0.3) if wtype != "dagger" else Vector3(-0.9, 0.0, -0.1)
	if otype.begins_with("shield"):
		return Vector3(0.0, 0.55, 0.0)
	if otype == "grimoire":
		return Vector3(0.3, 0.35, 0.0)
	return Vector3.ZERO


## Escudos maiores ficam mais baixos e mais para o canto, para a borda ficar no mesmo lugar da tela.
func _shield_drop() -> Vector3:
	match otype:
		"shield_medium":
			return Vector3(-0.04, -0.09, 0.0)
		"shield_tower":
			return Vector3(-0.06, -0.27, 0.0)
	return Vector3.ZERO


## Pose do escudo erguido: a borda de cima fica logo abaixo da mira.
func _shield_guard() -> Vector3:
	return Vector3(-0.06, -0.22 + _shield_drop().y, -0.40)


## Pose desejada agora (sem animação em andamento).
func _target_r() -> Array:
	var p := _rest_r()
	var r := _rest_r_rot()
	if style == "bow":
		var k := draw_k
		p = p.lerp(Vector3(0.04, -0.13, -0.24), k)
	if blocking and style != "bow" and not otype.begins_with("shield") and otype != "grimoire":
		p = Vector3(0.06, -0.14, -0.42)
		r = Vector3(0.1, 0.0, 1.45)
	if pl and pl.get("swimming") == true:
		p += Vector3(0, -0.35, 0.1)
	return [p, r]


func _target_l() -> Array:
	var p := _rest_l()
	var r := _rest_l_rot()
	if blocking:
		if otype.begins_with("shield"):
			p = _shield_guard()
			r = Vector3(0.0, 0.05, 0.0)
		elif otype == "grimoire":
			p = Vector3(-0.04, -0.10, -0.42)
			r = Vector3(1.2, 0.0, 0.0)
	if charging or charge_k > 0.0:
		p = Vector3(-0.12, -0.16, -0.46).lerp(Vector3(-0.06, -0.10, -0.42), charge_k)
		r = Vector3(0.4, 0.0, 0.0)
	if style == "bow" and draw_k > 0.0:
		p = p.lerp(Vector3(-0.06, -0.12, -0.58), draw_k)
		r = r.lerp(Vector3(0.0, 0.0, -0.08), draw_k)
	if pl and pl.get("swimming") == true:
		p += Vector3(0, -0.35, 0.1)
	return [p, r]


# =============================================================== laço
func _process(delta: float) -> void:
	if pl == null or not is_instance_valid(pl):
		return
	var dt: float = minf(delta / maxf(Engine.time_scale, 0.05), 0.1)
	_busy_r = maxf(0.0, _busy_r - dt)
	_busy_l = maxf(0.0, _busy_l - dt)
	visible = not bool(pl.get("dead")) and not bool(pl.get("noclip"))
	# atraso ao virar a câmera
	var look := Vector2(pl.rotation.y, (pl.get("head") as Node3D).rotation.x if pl.get("head") else 0.0)
	var dl := look - _last_look
	_last_look = look
	if absf(dl.x) > 1.0:
		dl.x = 0.0
	var sway_amt := float(Settings.g("camera", "weapon_sway", 1.0))
	_sway = _sway.lerp(Vector2(clampf(dl.x * 2.5, -0.06, 0.06), clampf(-dl.y * 2.5, -0.05, 0.05)) * sway_amt, clampf(dt * 10.0, 0.0, 1.0))
	# balanço ao andar
	var v: Vector3 = pl.velocity
	var spd := Vector2(v.x, v.z).length()
	var bob_t := float(pl.get("bob_t")) if pl.get("bob_t") != null else 0.0
	var k: float = clampf(spd / 5.0, 0.0, 1.0) * (1.0 if pl.is_on_floor() else 0.2)
	var bob := Vector3(cos(bob_t * 0.5) * 0.012, -absf(sin(bob_t)) * 0.014, 0.0) * k
	_kick = _kick.lerp(Vector3.ZERO, clampf(dt * 9.0, 0.0, 1.0))
	root.position = Vector3(_sway.x, _sway.y, 0.0) + bob + _kick
	root.rotation = Vector3(-_sway.y * 0.8, _sway.x * 0.8, 0.0)
	# poses contínuas
	if (_tw_r == null or not _tw_r.is_running()) and _busy_r <= 0.0:
		if whirl:
			_whirl_t += dt * 14.0
			r_pos.position = Vector3(sin(_whirl_t) * 0.35, -0.22, -0.45 + cos(_whirl_t) * 0.05)
			r_rot.rotation = Vector3(-0.1, 0.0, -1.4 + sin(_whirl_t) * 0.3)
		else:
			var tr := _target_r()
			r_pos.position = r_pos.position.lerp(tr[0], clampf(dt * 12.0, 0.0, 1.0))
			r_rot.rotation = _lerp_rot(r_rot.rotation, tr[1], clampf(dt * 12.0, 0.0, 1.0))
	if (_tw_l == null or not _tw_l.is_running()) and _busy_l <= 0.0:
		var tl := _target_l()
		if two_handed and not _left_holds() and not charging and charge_k <= 0.0:
			# segunda mão no cabo
			var grip: Vector3 = r_pos.position + r_rot.basis * Vector3(0, -0.2, 0.02)
			l_pos.position = l_pos.position.lerp(grip, clampf(dt * 20.0, 0.0, 1.0))
			l_rot.rotation = r_rot.rotation
		elif style == "crossbow" and not charging and charge_k <= 0.0:
			var front: Vector3 = r_pos.position + r_rot.basis * Vector3(-0.05, -0.03, -0.24)
			l_pos.position = l_pos.position.lerp(front, clampf(dt * 20.0, 0.0, 1.0))
			l_rot.rotation = r_rot.rotation
		else:
			l_pos.position = l_pos.position.lerp(tl[0], clampf(dt * 12.0, 0.0, 1.0))
			l_rot.rotation = _lerp_rot(l_rot.rotation, tl[1], clampf(dt * 12.0, 0.0, 1.0))
	# flecha na corda
	arrow.visible = style == "bow" and draw_k > 0.02
	if arrow.visible:
		arrow.position = Vector3(0, 0.0, 0.0)
		var bow_p: Vector3 = l_pos.position + Vector3(0, 0.02, 0)
		var to := bow_p - r_pos.position
		if to.length() > 0.01:
			arrow.basis = Basis.looking_at(to.normalized(), Vector3.UP)
	# brilho de magia
	orb.visible = charging or charge_k > 0.01 or _orb_t > 0.0
	if _orb_t > 0.0:
		_orb_t -= dt
	if orb.visible:
		var s := 0.6 + charge_k * 1.6 + sin(Time.get_ticks_msec() * 0.02) * 0.08
		if _orb_t > 0.0 and not charging:
			s = 0.8 + _orb_t * 3.0
		orb.scale = Vector3.ONE * s
	if flame.visible:
		flame.scale = Vector3(1.0, 1.0 + sin(Time.get_ticks_msec() * 0.03) * 0.25, 1.0)
	# braços apontando para os ombros
	_aim_arm(r_arm, r_pos, SHOULDER_R)
	_aim_arm(l_arm, l_pos, SHOULDER_L)
	l_arm.visible = l_pos.position.y > -0.6


func _lerp_rot(a: Vector3, b: Vector3, t: float) -> Vector3:
	return Vector3(lerp_angle(a.x, b.x, t), lerp_angle(a.y, b.y, t), lerp_angle(a.z, b.z, t))


func _aim_arm(arm: MeshInstance3D, hand: Node3D, shoulder: Vector3) -> void:
	var d := shoulder - hand.position
	if d.length() < 0.05:
		return
	var n := d.normalized()
	var up := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var b := Basis.looking_at(-n, up)
	arm.transform = Transform3D(b, n * 0.12 + Vector3(0, -0.02, 0))


func _cancel_tweens() -> void:
	if _tw_r and _tw_r.is_valid():
		_tw_r.kill()
	if _tw_l and _tw_l.is_valid():
		_tw_l.kill()
	_tw_r = null
	_tw_l = null
	_busy_r = 0.0
	_busy_l = 0.0
	whirl = false
	item_mesh.visible = false
	if weapon:
		weapon.visible = pl != null and not Game.inv.active_main().is_empty()


func _tween_r() -> Tween:
	if _tw_r and _tw_r.is_valid():
		_tw_r.kill()
	_tw_r = create_tween()
	_tw_r.set_ignore_time_scale(true)
	return _tw_r


func _tween_l() -> Tween:
	if _tw_l and _tw_l.is_valid():
		_tw_l.kill()
	_tw_l = create_tween()
	_tw_l.set_ignore_time_scale(true)
	return _tw_l


## Anima uma mão por uma sequência de poses [posição, rotação, tempo, transição].
func _seq(left: bool, keys: Array) -> void:
	var tw := _tween_l() if left else _tween_r()
	var pn: Node3D = l_pos if left else r_pos
	var rn: Node3D = l_rot if left else r_rot
	for kf in keys:
		var t: float = maxf(float(kf[2]), 0.01)
		var trans: int = int(kf[3]) if kf.size() > 3 else Tween.TRANS_SINE
		tw.tween_property(pn, "position", kf[0], t).set_trans(trans).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(rn, "rotation", kf[1], t).set_trans(trans).set_ease(Tween.EASE_OUT)


# =============================================================== golpes
func play_swing(anim: String, windup: float, active: float, recovery: float, heavy: bool, hand: String = "right") -> void:
	var a := anim
	if style == "staff" and not SWINGS.has(a):
		a = "staff"
	if not SWINGS.has(a):
		a = "diag"
	var k: Array = SWINGS[a]
	var left := hand == "left"
	var mirror := 1.0
	var wp: Vector3 = k[0]
	var wr: Vector3 = k[1]
	var sp: Vector3 = k[2]
	var sr: Vector3 = k[3]
	if left and not a in ["left", "jab_left"]:
		mirror = -1.0
	if mirror < 0.0:
		wp.x = -wp.x
		sp.x = -sp.x
		wr = Vector3(wr.x, -wr.y, -wr.z)
		sr = Vector3(sr.x, -sr.y, -sr.z)
	if heavy:
		wp *= Vector3(1.1, 1.0, 0.85)
		sp *= Vector3(1.1, 1.0, 1.08)
	if a == "kick":
		# chute: as mãos se afastam e a tela dá um tranco
		_kick = Vector3(0, -0.04, 0.05)
		_seq(false, [[_rest_r() + Vector3(0.12, -0.12, 0.08), _rest_r_rot() + Vector3(0.4, 0, 0), windup], [_rest_r() + Vector3(0.14, -0.15, 0.1), _rest_r_rot(), active], [_rest_r(), _rest_r_rot(), recovery]])
		return
	var mid := sp.lerp(wp, 0.5) + Vector3(0, -0.02, -0.1)
	var mid_r := (wr + sr) * 0.5
	var rest := _target_l() if left else _target_r()
	_seq(left, [
		[wp, wr, windup, Tween.TRANS_QUAD],
		[mid, mid_r, active * 0.45, Tween.TRANS_LINEAR],
		[sp, sr, active * 0.55, Tween.TRANS_QUAD],
		[sp.lerp(rest[0], 0.35), sr.lerp(rest[1], 0.3), recovery * 0.4, Tween.TRANS_SINE],
		[rest[0], rest[1], recovery * 0.6, Tween.TRANS_SINE],
	])
	if a == "double_thrust" and not left and dual:
		# segunda estocada com a outra mão
		var l_wp := Vector3(-wp.x, wp.y, wp.z)
		var l_sp := Vector3(-sp.x, sp.y, sp.z)
		var lr := _target_l()
		_seq(true, [[lr[0], lr[1], windup * 0.6], [l_wp, wr, windup * 0.6], [l_sp, sr, active], [lr[0], lr[1], recovery]])
	if heavy:
		_kick = Vector3(0, 0, 0.02)


## Recuo da arma ao bater em algo duro (ou acertar com força).
func recoil(k: float) -> void:
	_kick += Vector3(0, 0.015, 0.05) * k
	if _tw_r and _tw_r.is_valid() and _tw_r.is_running():
		return
	_seq(false, [[r_pos.position + Vector3(0, 0.02, 0.08) * k, r_rot.rotation + Vector3(0.35 * k, 0, 0), 0.06], [_target_r()[0], _target_r()[1], 0.2]])


# =============================================================== defesa
func play_block(on: bool) -> void:
	blocking = on


func play_block_hit() -> void:
	_kick += Vector3(0, 0, 0.06)
	if otype.begins_with("shield") or otype == "grimoire":
		var tl := _target_l()
		_seq(true, [[tl[0] + Vector3(0, 0.02, 0.09), tl[1] + Vector3(0.15, 0, 0), 0.05], [tl[0], tl[1], 0.18]])
	else:
		var tr := _target_r()
		_seq(false, [[tr[0] + Vector3(0, 0.02, 0.09), tr[1], 0.05], [tr[0], tr[1], 0.18]])


func play_parry() -> void:
	var shield := otype.begins_with("shield")
	if shield:
		var dy := Vector3(0, _shield_drop().y, 0)
		_seq(true, [[Vector3(0.02, -0.16, -0.50) + dy, Vector3(0.2, -0.5, 0.0), 0.05], [Vector3(-0.30, -0.26, -0.44) + dy, Vector3(0.0, 0.8, 0.0), 0.12], [_target_l()[0], _target_l()[1], 0.25]])
	else:
		_seq(false, [[Vector3(0.10, -0.10, -0.48), Vector3(0.1, 0.0, 1.5), 0.04], [Vector3(0.36, -0.06, -0.40), Vector3(-0.3, -0.4, -0.6), 0.12], [_target_r()[0], _target_r()[1], 0.25]])
	_kick += Vector3(0, 0.01, 0.03)


func play_guard_break() -> void:
	blocking = false
	_kick += Vector3(0, -0.03, 0.12)
	_seq(false, [[Vector3(0.45, -0.45, -0.28), Vector3(0.6, -0.6, -0.8), 0.12], [_target_r()[0], _target_r()[1], 0.7]])
	_seq(true, [[Vector3(-0.45, -0.50, -0.28), Vector3(0.5, 0.7, 0.6), 0.12], [_target_l()[0], _target_l()[1], 0.7]])


func play_bash() -> void:
	var tl := _target_l()
	var dy := Vector3(0, _shield_drop().y, 0)
	_seq(true, [[Vector3(-0.16, -0.24, -0.36) + dy, Vector3(0.0, 0.3, 0.0), 0.08], [Vector3(-0.04, -0.18, -0.66) + dy, Vector3(0.0, 0.0, 0.0), 0.1], [tl[0], tl[1], 0.3]])
	_kick += Vector3(0, 0, -0.04)


# =============================================================== magia
func play_cast(kind: String, offhand_cast: bool) -> void:
	_orb_color = Color(str(CAST_COLORS.get(kind, "#9FD0FF")))
	(orb.material_override as ShaderMaterial).set_shader_parameter("color", _orb_color)
	if kind == "charge":
		charging = true
		return
	charging = false
	_orb_t = 0.18
	var heavy := kind in ["fireball", "nova", "rift", "judgment", "army", "pillar", "blast"]
	if style == "staff" and not offhand_cast:
		var tr := _target_r()
		if kind in ["nova", "army", "judgment"]:
			# ergue o cajado e bate no chão
			_seq(false, [[Vector3(0.18, -0.04, -0.42), Vector3(0.1, 0.0, 0.05), 0.12], [Vector3(0.16, -0.46, -0.52), Vector3(-0.2, 0.0, 0.05), 0.1], [tr[0], tr[1], 0.35]])
		else:
			_seq(false, [[tr[0] + Vector3(-0.06, 0.06, 0.06), tr[1] + Vector3(0.35, 0, 0), 0.06], [tr[0] + Vector3(-0.1, 0.06, -0.22), tr[1] + Vector3(-0.6, 0, -0.1), 0.08], [tr[0], tr[1], 0.3]])
	# mão esquerda empurra a magia
	var tl := _target_l()
	var push := Vector3(-0.08, -0.10, -0.62) if not heavy else Vector3(-0.02, -0.08, -0.68)
	if kind in ["bless", "shield", "judgment"]:
		push = Vector3(-0.10, -0.02, -0.40)
	_seq(true, [[Vector3(-0.16, -0.16, -0.40), Vector3(0.3, 0.0, 0.0), 0.06], [push, Vector3(0.5, 0.0, 0.0), 0.08 if not heavy else 0.12], [push, Vector3(0.5, 0.0, 0.0), 0.08], [tl[0], tl[1], 0.3]])
	if heavy:
		_kick += Vector3(0, 0.01, 0.05)


func play_charge(on: bool) -> void:
	charging = on
	if on:
		_orb_color = Color(str(CAST_COLORS.get("charge")))
		(orb.material_override as ShaderMaterial).set_shader_parameter("color", _orb_color)
	else:
		charge_k = 0.0


func set_charge(k: float) -> void:
	charge_k = clampf(k, 0.0, 1.0)
	if k <= 0.0:
		charging = false
	else:
		var c := _orb_color.lerp(Color.WHITE, k * 0.35)
		(orb.material_override as ShaderMaterial).set_shader_parameter("color", c)


# =============================================================== arco e besta
func set_draw(k: float) -> void:
	draw_k = clampf(k, 0.0, 1.0)


func play_bow_release() -> void:
	draw_k = 0.0
	_kick += Vector3(0, 0.0, 0.03)
	if style == "bow":
		_seq(false, [[Vector3(0.12, -0.10, -0.16), Vector3(0.0, 0.3, 0.0), 0.06], [_rest_r(), _rest_r_rot(), 0.3]])
		var tl := _target_l()
		_seq(true, [[tl[0] + Vector3(0, 0.02, 0.03), tl[1] + Vector3(0.12, 0, 0), 0.05], [tl[0], tl[1], 0.2]])
	else:
		var tr := _target_r()
		_seq(false, [[tr[0] + Vector3(0, 0.03, 0.08), tr[1] + Vector3(0.3, 0, 0), 0.05], [tr[0], tr[1], 0.25]])


func play_reload(t: float) -> void:
	var tr := _target_r()
	var low := Vector3(0.18, -0.42, -0.34)
	_seq(false, [[low, Vector3(1.0, 0.3, 0.2), t * 0.2], [low, Vector3(1.0, 0.3, 0.2), t * 0.6], [tr[0], tr[1], t * 0.2]])
	_seq(true, [[low + Vector3(-0.12, 0.08, -0.05), Vector3(0.2, 0.0, 0.0), t * 0.25], [low + Vector3(-0.08, 0.14, 0.04), Vector3(0.6, 0, 0), t * 0.25], [low + Vector3(-0.12, 0.08, -0.05), Vector3(0.2, 0, 0), t * 0.25], [_target_l()[0], _target_l()[1], t * 0.25]])


# =============================================================== itens e ações
func play_throw() -> void:
	var tr := _target_r()
	var use_left := not weapon.visible or style == "bow"
	if use_left:
		var tl := _target_l()
		_seq(true, [[Vector3(-0.30, 0.02, -0.18), Vector3(0.8, 0.2, 0.3), 0.1], [Vector3(-0.06, -0.12, -0.70), Vector3(-0.6, 0, 0), 0.08], [tl[0], tl[1], 0.3]])
		return
	_seq(false, [[Vector3(0.34, 0.04, -0.16), Vector3(0.8, -0.2, -0.3), 0.1], [Vector3(0.06, -0.16, -0.70), Vector3(-0.8, 0, 0), 0.08], [tr[0], tr[1], 0.3]])


func play_use(id: String) -> void:
	var c: Dictionary = DB.consumables.get(id, {})
	var kind := str(c.get("category", c.get("kind", "potion")))
	if id == "torch":
		return
	var food := kind in ["food", "meal"] or id.begins_with("bread") or id.begins_with("meat") or id.begins_with("stew")
	item_mesh.mesh = _food_mesh() if food else _bottle_mesh(Color(str(c.get("color", "#B8242A"))))
	item_mesh.visible = true
	weapon.visible = false
	item_mesh.position = Vector3(0, 0.02, 0)
	item_mesh.rotation = Vector3.ZERO
	var t := 0.7
	_busy_l = t
	_seq(false, [
		[Vector3(0.10, -0.20, -0.36), Vector3(0.2, 0.0, 0.0), t * 0.25],
		[Vector3(0.02, -0.08, -0.16), Vector3(1.2, 0.0, 0.2) if not food else Vector3(0.4, 0, 0), t * 0.25],
		[Vector3(0.02, -0.08, -0.16), Vector3(1.4, 0.0, 0.2) if not food else Vector3(0.5, 0, 0), t * 0.25],
		[_rest_r(), _rest_r_rot(), t * 0.25],
	])
	_tw_r.finished.connect(func():
		item_mesh.visible = false
		weapon.visible = pl != null and not Game.inv.active_main().is_empty())
	l_pos.position = HIDDEN_L


func play_finisher(kind: String) -> void:
	var tr := _target_r()
	match kind:
		"assassinate", "backstab":
			_seq(false, [[Vector3(0.10, -0.02, -0.26), Vector3(-1.5, 0, 0), 0.12], [Vector3(0.04, -0.20, -0.72), Vector3(-1.6, 0, 0), 0.08], [Vector3(0.04, -0.22, -0.70), Vector3(-1.6, 0, 0), 0.4], [tr[0], tr[1], 0.3]])
		_:
			_seq(false, [[Vector3(0.12, 0.22, -0.26), Vector3(1.3, 0, 0.1), 0.18], [Vector3(0.04, -0.48, -0.62), Vector3(-1.7, 0, 0.0), 0.1], [Vector3(0.04, -0.48, -0.62), Vector3(-1.7, 0, 0.0), 0.35], [tr[0], tr[1], 0.35]])
	_kick += Vector3(0, -0.02, -0.05)


func play_dodge() -> void:
	_kick += Vector3(0, -0.05, 0.03)


func play_hit() -> void:
	_kick += Vector3(randf_range(-0.03, 0.03), -0.03, 0.05)


## Animações das habilidades de classe.
func play_ability(kind: String) -> void:
	var tr := _target_r()
	var tl := _target_l()
	match kind:
		"charge":
			_seq(false, [[Vector3(0.18, -0.34, -0.42), Vector3(-1.2, 0.0, 0.3), 0.1], [Vector3(0.18, -0.34, -0.42), Vector3(-1.2, 0.0, 0.3), 0.35], [tr[0], tr[1], 0.3]])
			if otype.begins_with("shield"):
				_seq(true, [[_shield_guard(), Vector3.ZERO, 0.1], [_shield_guard(), Vector3.ZERO, 0.35], [tl[0], tl[1], 0.3]])
		"roar":
			_kick += Vector3(0, 0.02, 0.06)
			_seq(false, [[Vector3(0.48, -0.36, -0.38), Vector3(0.2, -0.4, -0.9), 0.15], [Vector3(0.48, -0.36, -0.38), Vector3(0.2, -0.4, -0.9), 0.5], [tr[0], tr[1], 0.35]])
			_seq(true, [[Vector3(-0.48, -0.36, -0.38), Vector3(0.2, 0.4, 0.9), 0.15], [Vector3(-0.48, -0.36, -0.38), Vector3(0.2, 0.4, 0.9), 0.5], [tl[0], tl[1], 0.35]])
		"slam_up":
			_seq(false, [[Vector3(0.10, 0.22, -0.26), Vector3(1.3, 0, 0.1), 0.18]])
			_busy_r = 3.0
		"slam":
			_busy_r = 0.0
			_kick += Vector3(0, -0.06, 0.0)
			_seq(false, [[Vector3(0.04, -0.50, -0.62), Vector3(-1.7, 0, 0.0), 0.07], [Vector3(0.04, -0.50, -0.62), Vector3(-1.7, 0, 0.0), 0.25], [tr[0], tr[1], 0.35]])
		"whirl":
			whirl = true
			_whirl_t = 0.0
		"whirl_end":
			whirl = false
		"rain":
			_seq(true, [[Vector3(-0.10, 0.05, -0.52), Vector3(1.0, 0, -0.2), 0.12], [Vector3(-0.10, 0.05, -0.52), Vector3(1.0, 0, -0.2), 0.3], [tl[0], tl[1], 0.3]])
			_seq(false, [[Vector3(-0.02, -0.02, -0.30), Vector3(1.0, 0, 0), 0.12], [Vector3(0.06, 0.02, -0.18), Vector3(1.0, 0, 0), 0.25], [tr[0], tr[1], 0.3]])
		"focus":
			_kick += Vector3(0, 0, 0.02)
