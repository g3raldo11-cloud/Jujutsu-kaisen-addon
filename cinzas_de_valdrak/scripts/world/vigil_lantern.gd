class_name VigilLantern
extends Node3D
## Lanterna de Vigília (3.7): checkpoint e ponto de descanso. Precisa ser acesa na
## primeira visita (2 s: a brasa do peito acende a lanterna). Luz branco-dourada de
## 15 m com pulso lento de 2 s.

var lantern_id := ""
var display_name := ""
var lit := false
var light: OmniLight3D
var flame: MeshInstance3D
var glow_mi: MeshInstance3D
var interact_area: Interactable
var _time := 0.0
var _lighting_t := -1.0
var _player: Player


func _ready() -> void:
	var kit := MeshKit.new()
	var stone := Color("4A4850")
	var iron := Color("2E2C2C")
	kit.box(Transform3D(Basis(), Vector3(0, 0.25, 0)), Vector3(1.0, 0.5, 1.0), stone)
	kit.box(Transform3D(Basis(), Vector3(0, 0.55, 0)), Vector3(0.75, 0.12, 0.75), stone.lightened(0.08))
	kit.box(Transform3D(Basis(), Vector3(0, 1.35, 0)), Vector3(0.36, 1.5, 0.36), stone)
	kit.box(Transform3D(Basis(), Vector3(0, 2.12, 0)), Vector3(0.62, 0.08, 0.62), iron, 0.0, 0.3)
	kit.box(Transform3D(Basis(), Vector3(0, 2.78, 0)), Vector3(0.62, 0.08, 0.62), iron, 0.0, 0.3)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.box(Transform3D(Basis(), Vector3(sx * 0.28, 2.45, sz * 0.28)), Vector3(0.05, 0.66, 0.05), iron, 0.0, 0.3)
	kit.cylinder(Transform3D(Basis(), Vector3(0, 2.98, 0)), 0.4, 0.0, 0.34, 4, iron, 0.0, 0.3)
	kit.torus(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(0, 3.2, 0)), 0.1, 0.02, 8, 3, iron)
	# Runas da Chama Branca na pedra
	for i in range(3):
		kit.box(Transform3D(Basis(), Vector3(0, 0.9 + i * 0.35, -0.185)), Vector3(0.14, 0.04, 0.01), Color("C8B070"), 0.25)
	var mi := Mat.instance(kit.build(), Mat.prop_outlined(), true)
	add_child(mi)
	var gk := MeshKit.new()
	gk.sphere(Transform3D(Basis.from_scale(Vector3(1, 1.3, 1)), Vector3(0, 2.42, 0)), 0.16, 5, 8, Color("F2D08A"), 1.0)
	glow_mi = Mat.instance(gk.build(), Mat.environment(0.0), false)
	add_child(glow_mi)
	flame = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.55)
	q.center_offset = Vector3(0, 0.27, 0)
	flame.mesh = q
	var fm := Mat.flame(lantern_id.length() * 1.3)
	fm.set_shader_parameter("color_core", Color("FFF4D6"))
	fm.set_shader_parameter("color_mid", Color("F2D08A"))
	fm.set_shader_parameter("color_outer", Color("E0A040"))
	fm.set_shader_parameter("intensity", 1.35)
	flame.material_override = fm
	flame.position = Vector3(0, 2.18, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	light = OmniLight3D.new()
	light.light_color = Color("FFE6B0")
	light.light_energy = 1.6
	light.omni_range = 15.0
	light.shadow_enabled = true
	light.position = Vector3(0, 2.5, 0)
	add_child(light)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 3.0, 1.0)
	cs.shape = box
	cs.position = Vector3(0, 1.5, 0)
	var body := StaticBody3D.new()
	body.add_child(cs)
	add_child(body)
	interact_area = Interactable.new("ACT_LIGHT_LANTERN", 1.0)
	interact_area.position = Vector3(0, 1.4, 0)
	interact_area.radius = 2.6
	interact_area.callback = _on_interact
	add_child(interact_area)
	set_lit(lit, true)


func set_lit(v: bool, instant := false) -> void:
	lit = v
	flame.visible = v
	light.visible = v
	interact_area.prompt_key = "ACT_USE_LANTERN" if v else "ACT_LIGHT_LANTERN"
	glow_mi.set_instance_shader_parameter("glow_boost", 0.6 if v else -0.85)
	if v and not instant:
		VFX.light_flash(global_position + Vector3.UP * 2.4, Color("FFE6B0"), 4.0, 1.5, 12.0)
		VFX.ember_column(global_position + Vector3.UP * 0.6)


func respawn_point() -> Vector3:
	var fwd := global_basis.z
	var p := global_position + fwd * 2.2
	p.y = Game.terrain_height(p.x, p.z) + 0.1
	return p


func respawn_yaw() -> float:
	return rad_to_deg(rotation.y)


func _on_interact(player: Node) -> void:
	_player = player as Player
	if not lit:
		# Animação de 2 s: a mão passa e a brasa do peito acende a Lanterna.
		_lighting_t = 0.0
		_player.move_state = Player.Move.SCRIPTED
		_player.kit.cancel_all()
		_player.vm.pose("reach", 0.4)
		_player.vm.show_ember(true)
		Audio.play("lantern_ignite", 0.0, 0.0)
	else:
		Events.open_screen.emit("lantern:" + lantern_id)


func _process(delta: float) -> void:
	_time += delta
	if lit:
		var pulse := 0.5 + 0.5 * sin(_time * PI)
		light.light_energy = 1.4 + pulse * 0.35
		glow_mi.set_instance_shader_parameter("glow_boost", 0.4 + pulse * 0.5)
	if _lighting_t >= 0.0:
		_lighting_t += delta
		if _lighting_t >= 2.0:
			_lighting_t = -1.0
			set_lit(true)
			if _player and is_instance_valid(_player):
				_player.move_state = Player.Move.NORMAL
				_player.vm.show_ember(false)
				_player.vm.pose(_player.vm._offhand_idle(), 0.4)
			Game.pdata.lit_lanterns.append(lantern_id)
			Game.pdata.last_lantern = lantern_id
			Game.give_xp(int(Balance.num("xp.lanterna_primeira_vez", 100)), "lanterna")
			Events.notify.emit(tr("LANTERN_LIT"), Color("F2D08A"))
			Events.lantern_lit.emit(self)
			Events.hint.emit("HINT_REST")
