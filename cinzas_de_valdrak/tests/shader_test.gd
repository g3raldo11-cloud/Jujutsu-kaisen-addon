extends Node3D
## Cena de teste visual: algumas primitivas do MeshKit com cel shading e contornos.
## Uso: godot --path . res://tests/shader_test.tscn  (salva tests/output/shader_test.png)

var frames := 0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.36, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.6)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 4.5)
	cam.rotation_degrees = Vector3(-10, 0, 0)
	add_child(cam)
	var edges := MeshInstance3D.new()
	edges.mesh = QuadMesh.new()
	var em := ShaderMaterial.new()
	em.shader = load("res://shaders/post_edges.gdshader")
	edges.material_override = em
	edges.extra_cull_margin = 16384.0
	edges.position = Vector3(0, 0, -1)
	cam.add_child(edges)
	var kit := MeshKit.new()
	kit.box(Transform3D(Basis(), Vector3(-1.6, 0.5, 0)), Vector3(0.8, 1.0, 0.8), Color(0.55, 0.3, 0.2))
	kit.sphere(Transform3D(Basis(), Vector3(0, 0.6, 0)), 0.55, 8, 12, Color(0.37, 0.42, 0.29), 0.0, 0.0)
	kit.sphere(Transform3D(Basis(), Vector3(0.18, 0.75, 0.48)), 0.07, 4, 6, Color(0.95, 0.71, 0.27), 1.0)
	kit.cylinder(Transform3D(Basis(), Vector3(1.6, 0.6, 0)), 0.35, 0.2, 1.2, 10, Color(0.6, 0.6, 0.62), 0.0, 0.6)
	kit.torus(Transform3D(Basis(), Vector3(0, 1.6, 0)), 0.4, 0.06, 16, 6, Color(0.4, 0.3, 0.2))
	kit.rock(Transform3D(Basis(), Vector3(-0.8, 0.3, 1.2)), 0.4, 7, Color(0.3, 0.3, 0.33))
	var mi := Mat.instance(kit.build(), Mat.character())
	add_child(mi)
	var mode := OS.get_environment("TEST_MODE")
	if mode == "explicit":
		mi.set_instance_shader_parameter("flash", 0.0)
		mi.set_instance_shader_parameter("tint", Color(1,1,1,1))
		mi.set_instance_shader_parameter("emissive_tint", Color(1,1,1,1))
		mi.set_instance_shader_parameter("dissolve", 0.0)
	elif mode == "nooutline":
		var m2 := Mat.character().duplicate()
		m2.next_pass = null
		mi.material_override = m2
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	ground.mesh = pm
	ground.material_override = Mat.solid(Mat.DEAD_MOSS)
	add_child(ground)
	var torch := OmniLight3D.new()
	torch.light_color = Mat.TORCH
	torch.omni_range = 4.0
	torch.light_energy = 1.2
	torch.position = Vector3(2.6, 1.0, 1.6)
	add_child(torch)


func _process(_d: float) -> void:
	frames += 1
	if frames == 8:
		DirAccess.make_dir_recursive_absolute("res://tests/output")
		get_viewport().get_texture().get_image().save_png("res://tests/output/shader_test.png")
		get_tree().quit()
