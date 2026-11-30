class_name Projectile
extends Node3D
## Projéteis físicos e visíveis (9.9): flechas goblin, lixo arremessado e a pedra
## de distração do jogador. Flechas cravam nas superfícies por 30 s.

var kind := "flecha"          ## "flecha", "flecha_fogo", "lixo", "pedra"
var velocity := Vector3.ZERO
var gravity := 4.0
var owner_node: Node = null
var info: DamageInfo = null
var life := 6.0
var stuck := false
var _ignore_player := false
var _visual: Node3D


func _ready() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var kit := MeshKit.new()
	match kind:
		"flecha", "flecha_fogo":
			kit.limb(Vector3(0, 0, 0.35), Vector3(0, 0, -0.35), 0.012, 0.012, 4, Color("6B5236"))
			kit.cylinder(Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(0, 0, -0.4)), 0.03, 0.0, 0.09, 4, Color("4E4A46"))
			kit.box(Transform3D(Basis(), Vector3(0, 0.02, 0.3)), Vector3(0.005, 0.05, 0.1), Color("7B7A82"))
			kit.box(Transform3D(Basis(), Vector3(0.02, 0, 0.3)), Vector3(0.05, 0.005, 0.1), Color("7B7A82"))
			if kind == "flecha_fogo":
				kit.sphere(Transform3D(Basis(), Vector3(0, 0, -0.38)), 0.05, 3, 5, Mat.TORCH, 1.0)
		"lixo":
			match randi() % 3:
				0:
					kit.rock(Transform3D(), 0.09, randi(), Color("4A4850"))
				1:
					kit.limb(Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), 0.025, 0.025, 5, Color("D8D0BC"))
					kit.sphere(Transform3D(Basis(), Vector3(-0.13, 0, 0)), 0.04, 3, 5, Color("D8D0BC"))
					kit.sphere(Transform3D(Basis(), Vector3(0.13, 0, 0)), 0.04, 3, 5, Color("D8D0BC"))
				_:
					kit.cylinder(Transform3D(), 0.05, 0.035, 0.18, 6, Color("3E5A44"), 0.0, 0.5)
		_:
			kit.rock(Transform3D(), 0.07, randi(), Color("5A5860"))
	var mi := Mat.instance(kit.build(), Mat.character(), false)
	_visual.add_child(mi)
	if kind == "flecha_fogo":
		var l := OmniLight3D.new()
		l.light_color = Mat.TORCH
		l.light_energy = 0.8
		l.omni_range = 3.0
		_visual.add_child(l)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if stuck:
		return
	var from := global_position
	velocity.y -= gravity * delta
	var to := from + velocity * delta
	var mask := 1
	if kind != "pedra":
		mask |= 2
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	var ex: Array[RID] = []
	if owner_node and is_instance_valid(owner_node) and owner_node is CollisionObject3D:
		ex.append((owner_node as CollisionObject3D).get_rid())
	if _ignore_player and Game.player:
		ex.append(Game.player.get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		if velocity.length_squared() > 0.01:
			look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT)
		return
	var col: Object = hit.collider
	if col is Player and info:
		info.hit_position = hit.position
		info.direction = velocity.normalized()
		var result: String = col.receive_hit(info)
		if result == "dodged":
			_ignore_player = true
			global_position = to
			return
		if result == "blocked":
			Audio.play_3d("arrow_block", hit.position, -2.0)
		else:
			Audio.play_3d("arrow_flesh" if kind.begins_with("flecha") else "junk_hit", hit.position, -2.0)
		queue_free()
		return
	# Acertou o cenário
	global_position = hit.position
	match kind:
		"flecha", "flecha_fogo":
			stuck = true
			life = 30.0
			Audio.play_3d("arrow_wood", hit.position, -4.0)
		"lixo":
			VFX.dust(hit.position, 3, Color("6B6A70"), 0.12)
			Audio.play_3d("junk_hit", hit.position, -4.0)
			queue_free()
		"pedra":
			stuck = true
			life = 2.0
			Audio.play_3d("stone_impact", hit.position, 0.0, 40.0)
			Events.noise.emit(hit.position, Balance.num("furtividade.audicao.pedra", 10), self)
