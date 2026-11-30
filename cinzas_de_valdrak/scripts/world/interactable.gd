class_name Interactable
extends Area3D
## Objeto com o qual o jogador interage a até 2,5 m (4.6): "[E] Abrir baú".

signal used(player: Node)

var prompt_key := "ACT_EXAMINE"
var prompt_override := ""
var radius := 2.2
var enabled := true
var one_shot := false
var callback: Callable


func _init(key := "ACT_EXAMINE", shape_radius := 0.6) -> void:
	prompt_key = key
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = shape_radius
	cs.shape = sphere
	add_child(cs)


func _ready() -> void:
	add_to_group("interactable")


func is_available() -> bool:
	return enabled and is_visible_in_tree()


func prompt_text() -> String:
	return prompt_override if prompt_override != "" else tr(prompt_key)


func interact(player: Node) -> void:
	if not enabled:
		return
	if callback.is_valid():
		callback.call(player)
	used.emit(player)
	if one_shot:
		enabled = false
