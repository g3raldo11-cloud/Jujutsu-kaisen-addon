class_name WeaponTrail
extends MeshInstance3D
## Rastro de arma (2.12): faixa que acompanha a lâmina por 0,15 s e some com a idade.

var base_node: Node3D
var tip_node: Node3D
var active := false
var lifetime := 0.15
var color := Color(0.86, 0.86, 0.84, 0.85)
var _points: Array = []
var _imesh: ImmediateMesh
var _time := 0.0


func setup(b: Node3D, t: Node3D) -> void:
	base_node = b
	tip_node = t


func _ready() -> void:
	_imesh = ImmediateMesh.new()
	mesh = _imesh
	material_override = Mat.trail()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1000.0


func _process(delta: float) -> void:
	_time += delta
	if DisplayServer.get_name() == "headless":
		return
	if active and base_node and tip_node:
		var b := base_node.global_position
		var t := tip_node.global_position
		# Subdivide entre quadros para o rastro não ficar serrilhado em golpes rápidos.
		if _points.size() > 0:
			var last: Array = _points[_points.size() - 1]
			for i in range(1, 3):
				var k := float(i) / 3.0
				_points.append([lerpf(last[0], _time, k), (last[1] as Vector3).lerp(b, k), (last[2] as Vector3).lerp(t, k)])
		_points.append([_time, b, t])
	while _points.size() > 0 and _time - float(_points[0][0]) > lifetime:
		_points.pop_front()
	_imesh.clear_surfaces()
	if _points.size() < 2:
		return
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in _points:
		var age := clampf((_time - float(p[0])) / lifetime, 0.0, 1.0)
		var c := Color(color.r, color.g, color.b, (1.0 - age) * color.a)
		_imesh.surface_set_color(c)
		_imesh.surface_set_uv(Vector2(age, 0.0))
		_imesh.surface_add_vertex(to_local(p[1]))
		_imesh.surface_set_color(c)
		_imesh.surface_set_uv(Vector2(age, 1.0))
		_imesh.surface_add_vertex(to_local(p[2]))
	_imesh.surface_end()


func clear_trail() -> void:
	_points.clear()
