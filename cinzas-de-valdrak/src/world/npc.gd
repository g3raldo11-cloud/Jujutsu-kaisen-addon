## Personagem não hostil (seção 13): modelo voxel, olhar para o jogador, conversa, ecos fantasmas
## e escolta (Hal). A interação abre o diálogo do arquivo dialogue.json.
class_name NPC
extends Node3D

var npc_id := ""
var def: Dictionary
var rig: Rig
var it: Interactable
var talking := false
var following := false
var _t := 0.0
var home := Vector3.ZERO


func setup(id: String) -> void:
	npc_id = id
	def = DB.npcs.get(id, {})
	name = "NPC_" + id
	if def.get("model") != null and typeof(def.get("model")) == TYPE_DICTIONARY:
		rig = Rig.new()
		add_child(rig)
		rig.setup(def["model"])
	var label := T.t("prompt.talk", [T.field("npc", def, "name")])
	if id.begins_with("echo_"):
		label = T.t("prompt.echo")
	it = Interactable.make("npc", id, label, {}, 0.7, 1.8)
	add_child(it)
	if id == "board":
		var mi := MeshInstance3D.new()
		mi.mesh = Models.prop_mesh("board")
		mi.material_override = Shaders.world_mat()
		mi.scale = Vector3.ONE * 1.4
		add_child(mi)
		it.label = T.t("prompt.board")
	add_to_group("npc")


func _ready() -> void:
	home = global_position


func _process(delta: float) -> void:
	_t += delta
	if rig == null:
		return
	var p := Game.player
	if npc_id.begins_with("echo_"):
		rig.set_fade(0.45 + 0.2 * sin(_t * 3.0))
		if Game.w()["echoes"].has(npc_id):
			rig.set_fade(0.2)
	if p == null or not is_instance_valid(p):
		return
	var to: Vector3 = p.global_position - global_position
	to.y = 0
	var d := to.length()
	if following:
		if d > 3.0:
			var step: Vector3 = to.normalized() * min(d - 2.5, 4.5 * delta)
			global_position += step
			var reg: Node = Game.world
			if reg and reg.has_method("height_at"):
				global_position.y = reg.height_at(global_position.x, global_position.z)
			rig.play("walk")
			rig.speed = 4.0
		else:
			rig.play("idle")
			rig.speed = 0.0
	elif talking:
		rig.play("talk")
	else:
		rig.play("idle")
	if d < 6.0 or following:
		var target_yaw := atan2(-to.x, -to.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, min(1.0, delta * 5.0))


func set_talking(v: bool) -> void:
	talking = v
