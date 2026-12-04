## Peças visuais reaproveitadas pelas telas: modelo 3D girando (criação de personagem e inventário)
## e o fundo animado do menu principal (Lanterna tremeluzindo na névoa, 17.8).
class_name Widgets
extends RefCounted


## Modelo voxel do personagem num mundo próprio, girando devagar; arrastar com o mouse gira.
class ModelPreview:
	extends SubViewportContainer
	var vp: SubViewport
	var pivot: Node3D
	var rig: Rig
	var cam: Camera3D
	var spin := 0.6
	var _drag := false

	func _init(w: int = 96, h: int = 128) -> void:
		stretch = true
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(w, h)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.55, 0.5, 0.48)
		e.ambient_light_energy = 0.8
		env.environment = e
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 35, 0)
		sun.light_color = Color(1.0, 0.85, 0.65)
		sun.light_energy = 1.2
		vp.add_child(sun)
		var rim := OmniLight3D.new()
		rim.position = Vector3(-1.2, 1.6, -1.2)
		rim.light_color = Color(0.95, 0.6, 0.3)
		rim.light_energy = 1.4
		rim.omni_range = 4.0
		vp.add_child(rim)
		cam = Camera3D.new()
		cam.fov = 30.0
		cam.position = Vector3(0, 1.05, 4.2)
		cam.look_at_from_position(cam.position, Vector3(0, 0.95, 0), Vector3.UP)
		vp.add_child(cam)
		pivot = Node3D.new()
		vp.add_child(pivot)

	func _clear_pivot() -> void:
		for c in pivot.get_children():
			pivot.remove_child(c)
			c.queue_free()
		rig = null

	func set_desc(d: Dictionary) -> void:
		_clear_pivot()
		rig = Rig.new()
		pivot.add_child(rig)
		rig.setup(d, false)
		rig.rotation.y = PI
		rig.play("idle")
		var hgt := maxf(rig.height, 1.0)
		cam.position = Vector3(0, hgt * 0.6, hgt * 2.4)
		cam.look_at_from_position(cam.position, Vector3(0, hgt * 0.53, 0), Vector3.UP)

	## Mostra um único modelo (arma do item na bancada) centralizado, girando.
	func set_mesh(m: Mesh) -> void:
		_clear_pivot()
		if m == null:
			return
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		var bb := m.get_aabb()
		mi.position = -bb.get_center()
		var ext := maxf(bb.size.length(), 0.05)
		cam.position = Vector3(0, ext * 0.25, ext * 2.2)
		cam.look_at_from_position(cam.position, Vector3.ZERO, Vector3.UP)

	func _process(delta: float) -> void:
		if not _drag and pivot:
			pivot.rotation.y += delta * spin

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
		elif e is InputEventMouseMotion and _drag:
			pivot.rotation.y += e.relative.x * 0.03


## Fundo do menu principal: céu noturno, névoa em faixas, colinas, poste com Lanterna tremeluzindo
## e brasas subindo. Desenhado em pixels inteiros na resolução da interface.
class MenuBackdrop:
	extends Control
	var t := 0.0
	var embers: Array = []

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in range(26):
			embers.append(_new_ember(true))

	func _new_ember(any_y: bool) -> Dictionary:
		return {"x": randf_range(-14, 14), "y": randf_range(0, 120) if any_y else 0.0, "s": randf_range(8, 22), "w": randf_range(0, TAU), "life": randf_range(0.6, 1.0)}

	func _process(delta: float) -> void:
		t += delta
		for e in embers:
			e["y"] = float(e["y"]) + float(e["s"]) * delta
			if float(e["y"]) > 140.0:
				var n := _new_ember(false)
				e.merge(n, true)
		queue_redraw()

	func _draw() -> void:
		var W := size.x
		var H := size.y
		# céu em faixas (sem gradiente suave: estilo pixel)
		var bands := [Color("#0B0A10"), Color("#100E16"), Color("#15121B"), Color("#1A1620"), Color("#201A22"), Color("#272024")]
		var bh := ceilf(H * 0.62 / bands.size())
		for i in range(bands.size()):
			draw_rect(Rect2(0, i * bh, W, bh), bands[i])
		draw_rect(Rect2(0, bands.size() * bh, W, H), Color("#14110F"))
		# lua coberta
		var mx := floorf(W * 0.78)
		draw_circle(Vector2(mx, 48), 14, Color("#3A3640"))
		draw_circle(Vector2(mx - 3, 46), 12, Color("#4A4650"))
		# estrelas fixas
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in range(60):
			var sx := floorf(rng.randf() * W)
			var sy := floorf(rng.randf() * H * 0.45)
			var tw := 0.5 + 0.5 * sin(t * rng.randf_range(0.5, 2.0) + i)
			draw_rect(Rect2(sx, sy, 1, 1), Color(0.75, 0.72, 0.8, 0.25 + 0.4 * tw))
		# colinas distantes
		for layer in range(3):
			var base := H * (0.58 + layer * 0.08)
			var c: Color = [Color("#1E1A1E"), Color("#18151A"), Color("#110F12")][layer]
			var pts := PackedVector2Array([Vector2(0, H)])
			var x := 0.0
			while x <= W + 8:
				var y := base - 18.0 * (0.5 + 0.5 * sin(x * 0.013 + layer * 1.7)) - 9.0 * sin(x * 0.041 + layer)
				pts.append(Vector2(x, floorf(y)))
				x += 8.0
			pts.append(Vector2(W, H))
			draw_colored_polygon(pts, c)
		# árvores mortas
		for i in range(7):
			var tx := floorf(W * (0.05 + i * 0.14) + 13.0 * sin(i * 3.1))
			var ty := floorf(H * 0.70)
			var th := 30.0 + 12.0 * fmod(i * 7.3, 3.0)
			draw_rect(Rect2(tx, ty - th, 2, th), Color("#0C0A0C"))
			draw_rect(Rect2(tx - 6, ty - th * 0.7, 6, 1), Color("#0C0A0C"))
			draw_rect(Rect2(tx + 2, ty - th * 0.55, 7, 1), Color("#0C0A0C"))
		# Lanterna de Vigília
		var lx := floorf(W * 0.5)
		var ly := floorf(H * 0.74)
		var flick := 0.85 + 0.1 * sin(t * 9.0) + 0.05 * sin(t * 23.0 + 1.3)
		for r in [64.0, 44.0, 28.0, 16.0]:
			var a: float = 0.05 * flick * (80.0 / r)
			draw_circle(Vector2(lx, ly - 62), r * flick, Color(0.95, 0.6, 0.25, minf(a, 0.35)))
		draw_rect(Rect2(lx - 1, ly - 56, 3, 56), Color("#0E0C0C"))
		draw_rect(Rect2(lx - 6, ly - 3, 13, 3), Color("#0E0C0C"))
		draw_rect(Rect2(lx - 5, ly - 74, 11, 14), Color("#0E0C0C"))
		draw_rect(Rect2(lx - 3, ly - 72, 7, 10), Color(1.0, 0.72 * flick, 0.3 * flick))
		draw_rect(Rect2(lx - 1, ly - 70, 3, 6), Color(1.0, 0.95, 0.7))
		draw_rect(Rect2(lx - 6, ly - 77, 13, 3), Color("#0E0C0C"))
		draw_rect(Rect2(lx - 1, ly - 80, 3, 3), Color("#0E0C0C"))
		# brasas
		for e in embers:
			var k := clampf(float(e["y"]) / 120.0, 0.0, 1.0)
			var ex := lx + float(e["x"]) + 6.0 * sin(t * 1.5 + float(e["w"])) * k
			var ey := ly - 70 - float(e["y"])
			draw_rect(Rect2(floorf(ex), floorf(ey), 1, 1), Color(1.0, 0.65, 0.25, (1.0 - k) * float(e["life"])))
		# névoa em faixas que se movem
		for i in range(5):
			var fy := floorf(H * (0.62 + i * 0.07))
			var off := fmod(t * (6.0 + i * 3.0), W)
			for j in range(-1, 2):
				var fx := j * W + off * (1 if i % 2 == 0 else -1)
				draw_rect(Rect2(fx, fy, W * 0.6, 6 + i), Color(0.55, 0.52, 0.58, 0.05 + 0.015 * i))
				draw_rect(Rect2(fx + W * 0.7, fy + 3, W * 0.25, 4 + i), Color(0.55, 0.52, 0.58, 0.04))
		# vinheta
		for i in range(10):
			var a2 := 0.05 * (10 - i)
			draw_rect(Rect2(0, 0, W, i * 2), Color(0, 0, 0, a2 * 0.5))
			draw_rect(Rect2(0, H - i * 2, W, i * 2), Color(0, 0, 0, a2 * 0.5))
