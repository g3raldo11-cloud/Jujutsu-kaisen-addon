## Objeto destrutível do mapa (altares de lama, altares do culto, pilhas de pedras que bloqueiam
## passagens). Recebe golpes, solta pedaços e avisa as missões ao ser destruído.
class_name Destroyable
extends StaticBody3D

var target_id := ""
var key := ""
var hp := 300.0
var hp_max := 300.0
var kind := "rock_pile"
var faction := "neutral"
var radius := 1.2
var mi: MeshInstance3D


func setup(tid: String, k: String, h: float, knd: String) -> void:
	target_id = tid
	key = k
	hp = h
	hp_max = h
	kind = knd
	collision_layer = 1
	collision_mask = 0
	add_to_group("breakable")
	var mesh_name: String = str({"mud_altar": "goblin_altar", "goblin_altar": "goblin_altar", "cult_altar": "cult_altar", "rock_pile": "rock_pile", "web": "rock_pile"}.get(kind, "rock_pile"))
	mi = MeshInstance3D.new()
	mi.mesh = Models.prop_mesh(str(mesh_name))
	mi.material_override = Shaders.world_mat()
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.3 if kind == "rock_pile" else 1.0
	sh.height = 2.4
	cs.shape = sh
	cs.position.y = 1.2
	add_child(cs)
	var it := Interactable.make("inspect", target_id, T.t("prompt.destroy_hint"), {}, 1.4, 2.0)
	add_child(it)


func is_alive() -> bool:
	return hp > 0.0


func max_hp() -> float:
	return hp_max


func take_hit(h: Dictionary) -> float:
	if hp <= 0.0:
		return 0.0
	if str(h.get("faction", "")) != "player":
		return 0.0
	var t: String = Hits.split_type(str(h.get("type", "impact")))[0]
	var mult := float(h.get("mult", 1.0))
	if t == "impact":
		mult *= 1.5
	elif t in ["fire"] and kind == "web":
		mult *= 3.0
	var dmg: float = float(h.get("amount", 0.0)) * mult
	hp -= dmg
	FX.burst(h.get("pos", global_position + Vector3(0, 1, 0)), "stone" if kind == "rock_pile" else "dust", 8, 0.1, 3.0)
	Audio.play("hit_stone" if kind == "rock_pile" else "hit_wood", global_position, -3.0)
	var tw := create_tween()
	tw.tween_property(mi, "position:x", 0.06, 0.04)
	tw.tween_property(mi, "position:x", 0.0, 0.04)
	if hp <= 0.0:
		_destroy()
	return dmg


func _destroy() -> void:
	Game.w()["destroyed"][key] = true
	FX.burst(global_position + Vector3(0, 1, 0), "stone" if kind == "rock_pile" else "dust", 40, 0.16, 6.0)
	Audio.play("rock_crumble", global_position)
	Events.notify.emit(T.t("world.destroyed", [T.t("destroy." + kind)]), "info")
	QuestSys.progress("destroy", {"target": target_id})
	if kind == "cult_altar" and Game.player and Game.player.has_method("add_macula"):
		Game.player.add_macula(-10.0)
	queue_free()
