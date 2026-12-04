## Objeto com o qual o jogador interage (tecla E): Lanterna, baú, nota, recurso, saída, estação,
## NPC, eco, sino, gaiola, corpo... A ação fica em Interactions.run(); aqui só dados e aparência.
class_name Interactable
extends StaticBody3D

const LAYER := 16              # camada 5 (bit 4)

var kind := ""
var id := ""
var label := ""
var data: Dictionary = {}
var enabled := true
var visual: Node3D
var radius := 0.8
var used := false


static func make(k: String, ident: String, text: String, d: Dictionary = {}, r: float = 0.8, h: float = 1.4) -> Interactable:
	var it := Interactable.new()
	it.kind = k
	it.id = ident
	it.label = text
	it.data = d
	it.radius = r
	it.collision_layer = LAYER
	it.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position.y = h * 0.5
	it.add_child(cs)
	it.add_to_group("interactable")
	return it


func set_visual(mesh: Mesh, mat: Material = null, scale_v: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat else Shaders.world_mat()
	mi.scale = Vector3.ONE * scale_v
	add_child(mi)
	visual = mi
	return mi


## Texto mostrado no centro da tela ("E — Abrir Baú de Madeira").
func prompt() -> String:
	if not enabled:
		return ""
	return label


func target_pos() -> Vector3:
	return global_position + Vector3(0, 0.8, 0)
