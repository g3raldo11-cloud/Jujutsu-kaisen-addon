## Mapa (17.6): pergaminho desenhado a partir do relevo da região, revelado pela exploração (névoa
## de guerra), ícones de Lanternas (acesas e apagadas), bancadas, comerciantes, chefes derrotados,
## entradas, segredos descobertos e missão; até 20 marcadores do jogador com 6 símbolos; legenda e
## filtro; viagem rápida clicando numa Lanterna acesa (3.10).
class_name MapScreen
extends UIScreen

const M_PER_PX := 2.0                # metros por pixel da imagem do mapa
const SYMBOLS := ["circle", "cross", "triangle", "square", "star", "bang"]
const MAX_MARKERS := 20
const FILTERS := ["lanterns", "stations", "merchants", "bosses", "exits", "secrets", "areas", "markers", "quest"]

static var _tex_cache := {}

var region := ""
var view: MapView
var side: VBoxContainer
var symbol := "circle"
var filters_on := {}
var info_label: Label


func _init() -> void:
	super()
	tab_id = "map"


func build() -> void:
	region = str(data.get("region", Game.region_id()))
	for f in FILTERS:
		filters_on[f] = true
	var c := window("", 600, 330)
	var row := UI.hbox(c, 8)
	UI.grow(row, true, true)
	view = MapView.new()
	view.screen = self
	view.custom_minimum_size = Vector2(272, 272)
	row.add_child(view)
	side = UI.vbox(row, 3)
	UI.grow(side, true, true)
	_build_side()
	view.set_region(region)


func _visited() -> Array:
	var out: Array = []
	for rid in DB.regions.keys():
		if rid == Game.region_id() or Game.w()["map_reveal"].has(rid) or _region_has_lit(str(rid)):
			out.append(rid)
	return out


func _region_has_lit(rid: String) -> bool:
	for l in DB.regions.get(rid, {}).get("lanterns", []):
		if Game.w()["lanterns_lit"].has(str(l["id"])):
			return true
	return false


func _build_side() -> void:
	UI.clear(side)
	var items: Array = []
	for rid in _visited():
		items.append([str(DB.regions[rid].get("name", rid)), rid])
	UI.option(side, items, region, func(v):
		region = str(v)
		view.set_region(region)
		_build_side())
	var r: Dictionary = DB.regions.get(region, {})
	var lv: Array = r.get("level", [1, 1])
	UI.label(side, T.t("hud.region_level", [int(lv[0]), int(lv[1])]), UI.SMALL, UI.TEXT2, "small")
	if region == Game.region_id():
		UI.label(side, T.t("map.time", [_clock(Game.time_of_day()), int(Game.w().get("day", 1))]), UI.SMALL, UI.TEXT2, "small")
	UI.hsep(side)
	UI.label(side, T.t("map.legend"), UI.BODY, UI.EMBER)
	var g := UI.grid(side, 2, 2)
	for f in FILTERS:
		var ck := UI.check(g, T.t("map.filter." + f), bool(filters_on[f]), func(v: bool):
			filters_on[f] = v
			view.queue_redraw())
		ck.add_theme_font_size_override("font_size", UI.SMALL)
	UI.hsep(side)
	UI.label(side, T.t("map.markers", [_markers_count(), MAX_MARKERS]), UI.BODY, UI.EMBER)
	var sh := UI.hbox(side, 2)
	for s in SYMBOLS:
		var b := MarkerButton.new()
		b.symbol = s
		b.active = s == symbol
		b.pressed.connect(func():
			symbol = s
			_build_side())
		sh.add_child(b)
	UI.wrap_label(side, T.t("map.help"), UI.SMALL, UI.DIM, 290)
	info_label = UI.wrap_label(side, "", UI.SMALL, UI.EMBER, 290)


func _markers_count() -> int:
	return Game.w().get("markers", []).size()


static func _clock(t: float) -> String:
	return "%02d:%02d" % [int(t), int(fmod(t, 1.0) * 60.0)]


# =============================================================== textura do mapa
static func map_texture(rid: String) -> ImageTexture:
	if _tex_cache.has(rid):
		return _tex_cache[rid]
	var r: Dictionary = DB.regions.get(rid, {})
	var ter: Terrain = null
	var own := false
	if Game.world != null and is_instance_valid(Game.world) and Game.world.id == rid and Game.world.terrain != null:
		ter = Game.world.terrain
	else:
		ter = Terrain.new()
		ter.build_heights(r)
		own = true
	var N := ter.n
	var PX := N - 1
	var half := ter.half
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	var paper := Color("#B9A27A")
	var paper2 := Color("#A8916A")
	var ink := Color("#3A2A1E")
	var water := Color("#7A8A86")
	var rock := Color("#6E5A44")
	var hmin := 1e9
	var hmax := -1e9
	for i in range(ter.h.size()):
		hmin = minf(hmin, ter.h[i])
		hmax = maxf(hmax, ter.h[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(rid)
	for py in range(PX):
		for px in range(PX):
			var i := py * N + px
			var hv := ter.h[i]
			var hr := ter.h[i + 1]
			var hd := ter.h[i + N]
			var shade := clampf((hv - hr) * 0.08 + (hv - hd) * 0.08, -0.25, 0.25)
			var k := (hv - hmin) / maxf(hmax - hmin, 0.01)
			var c := paper.lerp(paper2, 0.5 - k * 0.5).lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
			# grão do papel
			if rng.randf() < 0.08:
				c = c.darkened(0.06)
			# cordilheira da borda: tinta escura com hachuras; curvas de nível a cada 4 m no resto
			var mt := ter.mountain_t(px * M_PER_PX - half, py * M_PER_PX - half)
			if mt > 0.0:
				c = c.lerp(rock, clampf(0.35 + mt * 0.6, 0.0, 0.9)).lightened(maxf(shade, 0.0) * 0.6)
				if (px + py * 2) % 5 == 0 and mt > 0.25:
					c = c.lerp(ink, 0.45)
				if floori(hv / 12.0) != floori(hr / 12.0) or floori(hv / 12.0) != floori(hd / 12.0):
					c = c.lerp(ink, 0.3)
			elif floori(hv / 4.0) != floori(hr / 4.0) or floori(hv / 4.0) != floori(hd / 4.0):
				c = c.lerp(ink, 0.35)
			if hv < ter.water_level:
				c = water.lerp(paper, 0.25)
				if (px + py) % 4 == 0:
					c = c.darkened(0.15)
			if ter.holes.size() > i and ter.holes[i] == 1:
				c = Color("#141016")
			img.set_pixel(px, py, c)
	# estradas tracejadas
	for road in ter.roads:
		for j in range(road.size() - 1):
			var a: Vector2 = road[j]
			var b: Vector2 = road[j + 1]
			var steps := int(a.distance_to(b) / 2.0) + 1
			for s in range(steps):
				if s % 3 == 2:
					continue
				var p := a.lerp(b, float(s) / steps)
				_ink(img, p, ink.lerp(paper, 0.25), half)
	# rio
	for j in range(ter.river.size() - 1):
		var a2: Vector2 = ter.river[j]
		var b2: Vector2 = ter.river[j + 1]
		var steps2 := int(a2.distance_to(b2) / 1.5) + 1
		for s in range(steps2):
			var p2 := a2.lerp(b2, float(s) / steps2)
			for w in range(-1, 2):
				_ink(img, p2 + Vector2(w * 1.5, 0), Color("#5A6E72"), half)
	# lava
	for j in range(ter.lava.size() - 1):
		var a3: Vector2 = ter.lava[j]
		var b3: Vector2 = ter.lava[j + 1]
		var steps3 := int(a3.distance_to(b3) / 1.5) + 1
		for s in range(steps3):
			_ink(img, a3.lerp(b3, float(s) / steps3), Color("#A0401A"), half)
	# moldura gasta
	for i in range(PX):
		for e in [0, PX - 1]:
			img.set_pixel(i, e, ink)
			img.set_pixel(e, i, ink)
	if own:
		ter.free()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[rid] = tex
	return tex


static func _ink(img: Image, p: Vector2, c: Color, half: float) -> void:
	var x := int((p.x + half) / M_PER_PX)
	var y := int((p.y + half) / M_PER_PX)
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func clear_cache() -> void:
	_tex_cache.clear()


# =============================================================== viagem
func travel_to(rid: String, lid: String, lname: String) -> void:
	var p: Player = Game.player
	if p == null:
		return
	if p.in_combat() or (Game.world != null and Game.world.any_alert_near(p.global_position, 40.0)):
		info_label.text = T.t("map.travel_alert")
		Audio.ui("ui_error")
		return
	var at_lantern := bool(data.get("from_lantern", false))
	if not at_lantern and Game.world != null:
		var near := str(Game.world.nearest_lantern(p.global_position))
		if near != "" and Game.w()["lanterns_lit"].has(near) and Game.world.lanterns[near].global_position.distance_to(p.global_position) < 8.0:
			at_lantern = true
	if not at_lantern:
		info_label.text = T.t("map.travel_need_lantern")
		Audio.ui("ui_error")
		return
	confirm(T.t("map.travel_confirm", [lname]), func():
		mgr.clear()
		Game.travel(rid, "lantern:" + lid))


func toggle_marker(world: Vector2) -> void:
	var list: Array = Game.w().get("markers", [])
	for i in range(list.size()):
		var m: Dictionary = list[i]
		if str(m.get("region", "")) == region and Vector2(float(m["pos"][0]), float(m["pos"][1])).distance_to(world) < 6.0:
			list.remove_at(i)
			Audio.ui("ui_close")
			_build_side()
			view.queue_redraw()
			return
	if list.size() >= MAX_MARKERS:
		info_label.text = T.t("map.markers_full")
		Audio.ui("ui_error")
		return
	list.append({"region": region, "pos": [world.x, world.y], "sym": symbol})
	Game.w()["markers"] = list
	Audio.ui("ui_confirm")
	_build_side()
	view.queue_redraw()


static func draw_symbol(ci: CanvasItem, sym: String, c: Vector2, col: Color, s: float = 3.0) -> void:
	match sym:
		"circle":
			ci.draw_arc(c, s, 0, TAU, 10, col, 1.0)
		"cross":
			ci.draw_line(c - Vector2(s, s), c + Vector2(s, s), col, 1.0)
			ci.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 1.0)
		"triangle":
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, s), c + Vector2(-s, s), c + Vector2(0, -s)]), col, 1.0)
		"square":
			ci.draw_rect(Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), col, false, 1.0)
		"star":
			var pts := PackedVector2Array()
			for i in range(11):
				var rr := s * (1.0 if i % 2 == 0 else 0.45)
				var a := -PI * 0.5 + i * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			ci.draw_polyline(pts, col, 1.0)
		"bang":
			ci.draw_rect(Rect2(c + Vector2(-0.5, -s), Vector2(1, s * 1.3)), col)
			ci.draw_rect(Rect2(c + Vector2(-0.5, s - 0.5), Vector2(1, 1)), col)


## Botão de símbolo de marcador.
class MarkerButton:
	extends Button
	var symbol := "circle"
	var active := false

	func _init() -> void:
		custom_minimum_size = Vector2(18, 18)
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		MapScreen.draw_symbol(self, symbol, size * 0.5, UI.EMBER if active else UI.SPECTRAL, 4.0)


## Área do mapa: textura, névoa, ícones, jogador; clique em Lanterna viaja, botão direito marca.
class MapView:
	extends Control
	var screen: MapScreen
	var tex: ImageTexture
	var rid := ""
	var icons: Array = []        # [{pos: Vector2 (mundo), kind, name, lid?, lit?}]
	var hover := -1
	var half := 128.0            # metade do lado da região (m)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_region(r: String) -> void:
		rid = r
		half = Terrain.region_size(DB.regions.get(r, {})) * 0.5
		tex = MapScreen.map_texture(r)
		_collect()
		queue_redraw()

	func _revealed(p: Vector2) -> bool:
		var rev: Dictionary = Game.w()["map_reveal"].get(rid, {})
		return rev.has("%d_%d" % [floori(p.x / 16.0), floori(p.y / 16.0)])

	func _collect() -> void:
		icons.clear()
		var r: Dictionary = DB.regions.get(rid, {})
		for l in r.get("lanterns", []):
			var lid := str(l["id"])
			var lit: bool = Game.w()["lanterns_lit"].has(lid) or (rid == "brumavale" and bool(l.get("main", false)))
			icons.append({"pos": Vector2(float(l["pos"][0]), float(l["pos"][1])), "kind": "lantern", "name": str(l.get("name", lid)), "lid": lid, "lit": lit})
		for e in r.get("exits", []):
			icons.append({"pos": Vector2(float(e["pos"][0]), float(e["pos"][1])), "kind": "exits", "name": T.t("map.exit_to", [str(DB.regions.get(str(e["to"]), {}).get("name", e["to"]))])})
		for a in r.get("areas", []):
			if Game.w()["discovered"].has(str(a["id"])):
				icons.append({"pos": Vector2(float(a["pos"][0]), float(a["pos"][1])), "kind": "areas", "name": str(a.get("name", ""))})
		var vil: Dictionary = r.get("village", {})
		for sk in ["forge", "alchemy", "tailor", "chapel"]:
			if vil.get("spots", {}).has(sk):
				var sp: Array = vil["spots"][sk]
				icons.append({"pos": Vector2(float(sp[0]), float(sp[1])), "kind": "stations", "name": T.t("map.station." + sk)})
		if r.has("field_bench"):
			var fb: Variant = r["field_bench"]
			var fp: Array = fb.get("pos", [0, 0]) if typeof(fb) == TYPE_DICTIONARY else fb
			icons.append({"pos": Vector2(float(fp[0]), float(fp[1])), "kind": "stations", "name": T.t("map.station.field_bench")})
		for n in r.get("npcs", []):
			var nid := str(n.get("id", ""))
			if DB.merchants.has(nid) or nid in ["hal", "ilsa", "osvin", "bram", "corvo", "vela"]:
				var np: Array = n.get("pos", [0, 0])
				icons.append({"pos": Vector2(float(np[0]), float(np[1])), "kind": "merchants", "name": T.field("npc", DB.npcs.get(nid, {}), "name")})
		var b: Dictionary = r.get("boss", {})
		if not b.is_empty() and Game.w()["dead"].has("boss_" + str(b.get("id", ""))):
			var ap: Array = b.get("arena", [0, 0])
			icons.append({"pos": Vector2(float(ap[0]), float(ap[1])), "kind": "bosses", "name": T.field("boss", DB.bosses.get(str(b["id"]), {}), "name")})
		for s in r.get("secrets", []):
			if Game.w()["secrets"].has(str(s.get("id", ""))):
				var spp: Array = s.get("pos", [0, 0])
				icons.append({"pos": Vector2(float(spp[0]), float(spp[1])), "kind": "secrets", "name": T.t("map.secret")})
		# Crânio Falante (nível 3+): baús ainda fechados da região atual
		var tree := Engine.get_main_loop() as SceneTree
		if Game.m("chests_on_map") > 0.0 and rid == Game.region_id() and tree != null:
			for n in tree.get_nodes_in_group("interactable"):
				var it := n as Interactable
				if it != null and it.kind == "chest" and it.enabled:
					icons.append({"pos": Vector2(it.global_position.x, it.global_position.z), "kind": "chests", "name": T.t("map.chest")})

	func w2v(p: Vector2) -> Vector2:
		return (p + Vector2(half, half)) / (half * 2.0) * size

	func v2w(p: Vector2) -> Vector2:
		return p / size * (half * 2.0) - Vector2(half, half)

	func _draw() -> void:
		if tex == null:
			return
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
		# névoa de guerra (células de 16 m)
		var cell := size.x * 16.0 / (half * 2.0)
		var fog := Color("#211A14")
		var nc := ceili(half / 16.0)
		for cz in range(-nc, nc):
			for cx in range(-nc, nc):
				var center := Vector2(cx * 16 + 8, cz * 16 + 8)
				if not _revealed(center):
					var r := Rect2(w2v(Vector2(cx * 16, cz * 16)), Vector2(cell, cell))
					draw_rect(r.grow(0.5), Color(fog.r, fog.g, fog.b, 0.93))
		var f := UI.font("small")
		for i in range(icons.size()):
			var ic: Dictionary = icons[i]
			var kind := str(ic["kind"])
			var filt := "lanterns" if kind == "lantern" else kind
			if not bool(screen.filters_on.get(filt, true)):
				continue
			var wp: Vector2 = ic["pos"]
			var lit := bool(ic.get("lit", false))
			if not _revealed(wp) and not (kind == "lantern" and lit) and kind != "chests":
				continue
			var p := w2v(wp).floor()
			match kind:
				"lantern":
					var c := Color("#F2B544") if lit else Color("#5A5048")
					draw_rect(Rect2(p + Vector2(-2, -3), Vector2(5, 6)), Color("#1A1410"))
					draw_rect(Rect2(p + Vector2(-1, -2), Vector2(3, 4)), c)
					draw_rect(Rect2(p + Vector2(0, -5), Vector2(1, 2)), Color("#1A1410"))
				"exits":
					draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(4, 3), p + Vector2(-4, 3)]), Color("#3A2A1E"))
				"areas":
					draw_string(f, p + Vector2(-40, 3), str(ic["name"]), HORIZONTAL_ALIGNMENT_CENTER, 80, UI.SMALL, Color("#3A2A1E"))
				"stations":
					draw_rect(Rect2(p + Vector2(-3, -2), Vector2(7, 2)), Color("#3A2A1E"))
					draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 3)), Color("#3A2A1E"))
				"merchants":
					draw_circle(p, 3, Color("#3A2A1E"))
					draw_circle(p, 2, Color("#D4A23A"))
				"bosses":
					draw_rect(Rect2(p + Vector2(-3, -3), Vector2(7, 5)), Color("#E8DFCF"))
					draw_rect(Rect2(p + Vector2(-2, -2), Vector2(2, 2)), Color("#1A1410"))
					draw_rect(Rect2(p + Vector2(1, -2), Vector2(2, 2)), Color("#1A1410"))
					draw_rect(Rect2(p + Vector2(-2, 2), Vector2(5, 2)), Color("#E8DFCF"))
				"secrets":
					MapScreen.draw_symbol(self, "star", p, Color("#6A3A8A"), 3.0)
				"chests":
					draw_rect(Rect2(p + Vector2(-3, -2), Vector2(7, 5)), Color("#1A1410"))
					draw_rect(Rect2(p + Vector2(-2, -1), Vector2(5, 3)), Color("#B07A3A"))
			if i == hover:
				draw_rect(Rect2(p - Vector2(5, 5), Vector2(11, 11)), UI.EMBER, false, 1.0)
		# marcadores do jogador
		if bool(screen.filters_on.get("markers", true)):
			for m in Game.w().get("markers", []):
				if str(m.get("region", "")) == rid:
					MapScreen.draw_symbol(self, str(m.get("sym", "circle")), w2v(Vector2(float(m["pos"][0]), float(m["pos"][1]))).floor(), Color("#1E4A7A"), 3.0)
		# missão
		if bool(screen.filters_on.get("quest", true)) and rid == Game.region_id():
			for qm in QuestSys.markers():
				var qp: Variant = qm.get("pos")
				if typeof(qp) == TYPE_VECTOR3:
					var vp := w2v(Vector2(qp.x, qp.z)).floor()
					draw_colored_polygon(PackedVector2Array([vp + Vector2(0, -4), vp + Vector2(4, 0), vp + Vector2(0, 4), vp + Vector2(-4, 0)]), Color("#B8242A"))
		# Eco de Brasa
		var echo: Dictionary = Game.w().get("ember_echo", {})
		if not echo.is_empty() and str(echo.get("region", "")) == rid:
			var ep := w2v(Vector2(float(echo["pos"][0]), float(echo["pos"][2]))).floor()
			draw_circle(ep, 3, Color("#E07A2E"))
		# jogador
		var pl: Node3D = Game.player
		if pl != null and is_instance_valid(pl) and rid == Game.region_id():
			var pp := w2v(Vector2(pl.global_position.x, pl.global_position.z))
			var yaw := -pl.rotation.y
			var fwd := Vector2(sin(yaw), -cos(yaw))
			var side_v := Vector2(-fwd.y, fwd.x)
			var tri := PackedVector2Array([pp + fwd * 6.0, pp - fwd * 3.0 + side_v * 3.5, pp - fwd * 3.0 - side_v * 3.5])
			draw_colored_polygon(tri, Color("#8E1B1B"))
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#1A1410"), 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1410"), false, 2.0)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			var best := -1
			var bd := 7.0
			for i in range(icons.size()):
				var ic: Dictionary = icons[i]
				if not _revealed(ic["pos"]) and not bool(ic.get("lit", false)):
					continue
				var d := w2v(ic["pos"]).distance_to(e.position)
				if d < bd:
					bd = d
					best = i
			if best != hover:
				hover = best
				tooltip_text = ""
				if best >= 0:
					var ic2: Dictionary = icons[best]
					var tip := str(ic2["name"])
					if str(ic2["kind"]) == "lantern":
						tip += "\n" + (T.t("map.click_travel") if bool(ic2.get("lit", false)) else T.t("map.unlit"))
					tooltip_text = tip
				queue_redraw()
		elif e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT and hover >= 0:
				var ic3: Dictionary = icons[hover]
				if str(ic3["kind"]) == "lantern" and bool(ic3.get("lit", false)):
					screen.travel_to(rid, str(ic3["lid"]), str(ic3["name"]))
			elif e.button_index == MOUSE_BUTTON_RIGHT:
				screen.toggle_marker(v2w(e.position))
