## Texturas em pixel art geradas por código (32 × 32, filtro "nearest"): atlas do terreno por região
## e superfícies de construção (tábuas, toras, pedra, palha, reboco).
class_name Tex
extends RefCounted

const S := 32
static var _cache: Dictionary = {}


static func _ramp(c: Color, rng: RandomNumberGenerator, spread: float = 0.12) -> Color:
	var r := rng.randf()
	if r < 0.18:
		return c.darkened(spread * 1.6)
	if r < 0.45:
		return c.darkened(spread * 0.7)
	if r > 0.9:
		return c.lightened(spread)
	return c


static func _fill(img: Image, ox: int, oy: int, c: Color, rng: RandomNumberGenerator, spread: float = 0.12) -> void:
	for y in range(S):
		for x in range(S):
			img.set_pixel(ox + x, oy + y, _ramp(c, rng, spread))


static func _tile(kind: String, base: Color, img: Image, ox: int, oy: int, seed_i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	match kind:
		"grass":
			_fill(img, ox, oy, base, rng, 0.1)
			for i in range(70):
				var x := rng.randi_range(0, S - 1)
				var y := rng.randi_range(1, S - 1)
				var c := base.lightened(0.12) if rng.randf() < 0.5 else base.darkened(0.25)
				img.set_pixel(ox + x, oy + y, c)
				img.set_pixel(ox + x, oy + (y + S - 1) % S, c.lightened(0.05))
		"dirt":
			_fill(img, ox, oy, base, rng, 0.1)
			for i in range(24):
				var x := rng.randi_range(0, S - 2)
				var y := rng.randi_range(0, S - 2)
				var c := base.lightened(0.18)
				img.set_pixel(ox + x, oy + y, c)
				img.set_pixel(ox + x + 1, oy + y, base.darkened(0.25))
		"rock":
			_fill(img, ox, oy, base, rng, 0.08)
			for i in range(5):
				var x := rng.randi_range(0, S - 1)
				var y := rng.randi_range(0, S - 1)
				for k in range(rng.randi_range(5, 12)):
					x = (x + rng.randi_range(-1, 1) + S) % S
					y = (y + 1) % S
					img.set_pixel(ox + x, oy + y, base.darkened(0.35))
			for y in range(0, S, 8):
				for x in range(S):
					if rng.randf() < 0.7:
						img.set_pixel(ox + x, oy + (y + int(x / 6)) % S, base.lightened(0.08))
		"road":
			_fill(img, ox, oy, base, rng, 0.08)
			for i in range(14):
				var cx := rng.randi_range(0, S - 1)
				var cy := rng.randi_range(0, S - 1)
				var r := rng.randi_range(1, 3)
				var c := base.lightened(rng.randf_range(0.05, 0.2))
				for y in range(-r, r + 1):
					for x in range(-r, r + 1):
						if x * x + y * y <= r * r:
							img.set_pixel(ox + (cx + x + S) % S, oy + (cy + y + S) % S, c)
				img.set_pixel(ox + (cx + S) % S, oy + (cy + r + S) % S, base.darkened(0.3))
		"snow":
			_fill(img, ox, oy, base, rng, 0.04)
			for i in range(20):
				img.set_pixel(ox + rng.randi_range(0, S - 1), oy + rng.randi_range(0, S - 1), Color(0.95, 0.97, 1.0))
		"mud":
			_fill(img, ox, oy, base, rng, 0.07)
			for i in range(8):
				var cx := rng.randi_range(0, S - 1)
				var cy := rng.randi_range(0, S - 1)
				for x in range(-3, 4):
					img.set_pixel(ox + (cx + x + S) % S, oy + cy, base.lightened(0.15))
		"crystal":
			_fill(img, ox, oy, base, rng, 0.1)
			for i in range(10):
				var cx := rng.randi_range(0, S - 1)
				var cy := rng.randi_range(0, S - 1)
				img.set_pixel(ox + cx, oy + cy, Color("#C2307A"))
				img.set_pixel(ox + (cx + 1) % S, oy + cy, Color("#8A4AB8"))
		"floor":
			_fill(img, ox, oy, base, rng, 0.06)
			for y in range(S):
				for x in range(S):
					if y % 16 == 0 or (x + (8 if (y / 16) % 2 == 1 else 0)) % 16 == 0:
						img.set_pixel(ox + x, oy + y, base.darkened(0.35))
		"planks":
			_fill(img, ox, oy, base, rng, 0.06)
			for y in range(S):
				for x in range(S):
					if x % 8 == 0:
						img.set_pixel(ox + x, oy + y, base.darkened(0.4))
					elif rng.randf() < 0.05:
						img.set_pixel(ox + x, oy + y, base.darkened(0.2))
			for i in range(6):
				var x := rng.randi_range(0, 3) * 8 + rng.randi_range(2, 6)
				img.set_pixel(ox + x, oy + rng.randi_range(0, S - 1), Color("#2A1E16"))
		"logs":
			_fill(img, ox, oy, base, rng, 0.05)
			for y in range(S):
				for x in range(S):
					if y % 8 == 0 or y % 8 == 7:
						img.set_pixel(ox + x, oy + y, base.darkened(0.35))
					elif y % 8 == 3 and rng.randf() < 0.6:
						img.set_pixel(ox + x, oy + y, base.lightened(0.08))
		"brick":
			_fill(img, ox, oy, base, rng, 0.07)
			for y in range(S):
				for x in range(S):
					var row := y / 8
					if y % 8 == 0 or (x + (8 if row % 2 == 1 else 0)) % 16 == 0:
						img.set_pixel(ox + x, oy + y, base.darkened(0.45))
		"thatch":
			_fill(img, ox, oy, base, rng, 0.1)
			for x in range(S):
				for y in range(S):
					if (y + x * 3) % 7 == 0 or rng.randf() < 0.08:
						img.set_pixel(ox + x, oy + y, base.darkened(0.3))
					if y % 10 == 9:
						img.set_pixel(ox + x, oy + y, base.darkened(0.45))
		"plaster":
			_fill(img, ox, oy, base, rng, 0.05)
			for i in range(3):
				var x := rng.randi_range(0, S - 1)
				var y := rng.randi_range(0, S - 1)
				for k in range(6):
					img.set_pixel(ox + (x + k) % S, oy + (y + k / 2) % S, base.darkened(0.25))
		"lava":
			_fill(img, ox, oy, base, rng, 0.1)
			for i in range(30):
				img.set_pixel(ox + rng.randi_range(0, S - 1), oy + rng.randi_range(0, S - 1), Color("#FFD060"))
		_:
			_fill(img, ox, oy, base, rng, 0.1)


## Atlas 4 × 4 do terreno da região: 0-2 cores do chão, 3 estrada, 4 rocha, 5 lama, 6 neve, 7 piso.
static func terrain_atlas(region: Dictionary) -> ImageTexture:
	var key := "atlas|" + str(region.get("id", ""))
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(S * 4, S * 4, false, Image.FORMAT_RGB8)
	var ter: Dictionary = region.get("terrain", {})
	var g: Array = ter.get("ground", ["#4A4436", "#5A5240", "#3E4A36"])
	var seed_i := int(region.get("seed", 1)) * 1000
	var kinds := ["grass", "dirt", "grass"]
	if ter.get("snow", false):
		kinds = ["snow", "rock", "dirt"]
	elif ter.get("cave", false):
		kinds = ["rock", "dirt", "floor"]
	elif ter.get("islands", false):
		kinds = ["crystal", "rock", "dirt"]
	elif ter.get("marsh", false):
		kinds = ["grass", "mud", "mud"]
	elif ter.get("ruins", 0.0) > 0.0:
		kinds = ["grass", "dirt", "floor"]
	for i in range(3):
		_tile(kinds[i], Color(str(g[i % g.size()])), img, (i % 4) * S, (i / 4) * S, seed_i + i)
	var road_c := Color(str(g[1 % g.size()])).lightened(0.12)
	_tile("road", road_c, img, 3 * S, 0, seed_i + 3)
	_tile("rock", Color("#5C5A57"), img, 0, S, seed_i + 4)
	_tile("mud", Color("#3A3A2A"), img, S, S, seed_i + 5)
	_tile("snow", Color("#DCE0E8"), img, 2 * S, S, seed_i + 6)
	_tile("floor", Color("#4A4850"), img, 3 * S, S, seed_i + 7)
	_tile("lava", Color("#C04010"), img, 0, 2 * S, seed_i + 8)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


static func surface(kind: String, base: Color = Color(0, 0, 0, 0)) -> ImageTexture:
	var defaults := {"planks": "#5A4632", "logs": "#4B3A2C", "brick": "#6A6670", "thatch": "#7A6A48", "plaster": "#9A9080", "floor": "#4A4850", "rock": "#5C5A57", "road": "#6A6050", "dirt": "#4B3A2C", "snow": "#DCE0E8"}
	if base.a == 0.0:
		base = Color(str(defaults.get(kind, "#808080")))
	var key := "s|%s|%s" % [kind, base.to_html()]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	_tile(kind, base, img, 0, 0, kind.hash())
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


## Ícone simples (16 × 16) desenhado por código para a interface, por categoria e cor.
static func icon(kind: String, c: Color) -> ImageTexture:
	var key := "i|%s|%s" % [kind, c.to_html()]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var o := Color(0.07, 0.05, 0.07)
	var d := c.darkened(0.35)
	var l := c.lightened(0.3)
	var pts: Array = []
	match kind:
		"sword", "shortsword", "greatsword":
			for i in range(11):
				pts.append([3 + i, 12 - i, c])
			pts += [[2, 11, d], [3, 12, d], [4, 13, d], [2, 14, o], [1, 13, d], [3, 10, d], [5, 12, d]]
		"axe", "waraxe":
			for i in range(12):
				pts.append([4 + i / 2, 14 - i, Color("#5A4632")])
			for y in range(2, 8):
				for x in range(8, 13):
					if x - 8 < (y - 1):
						pts.append([x, y, c])
		"mace", "warhammer":
			for i in range(10):
				pts.append([4 + i / 2, 14 - i, Color("#5A4632")])
			for y in range(2, 7):
				for x in range(7, 12):
					pts.append([x, y, c])
		"dagger":
			for i in range(7):
				pts.append([5 + i, 10 - i, c])
			pts += [[4, 11, d], [3, 12, d], [5, 12, o]]
		"bow", "shortbow", "longbow", "crossbow":
			for i in range(13):
				var x := 6 - int(round(3.0 * sin(float(i) / 12.0 * PI)))
				pts.append([x, 1 + i, Color("#7A5A3A")])
				pts.append([9, 1 + i, Color("#D8D0B8")])
		"staff", "wand":
			for i in range(12):
				pts.append([3 + i / 2 + i / 4, 14 - i, Color("#5A4632")])
			pts += [[10, 2, c], [11, 2, l], [10, 3, c], [11, 3, c]]
		"shield", "shield_small", "shield_medium", "shield_tower", "offhand":
			for y in range(2, 14):
				for x in range(3, 13):
					if y < 9 or abs(x - 7.5) < (14 - y):
						pts.append([x, y, c if (x + y) % 5 else d])
		"head":
			for y in range(3, 11):
				for x in range(3, 13):
					if (x - 8) * (x - 8) + (y - 9) * (y - 9) < 30:
						pts.append([x, y, c])
			for x in range(3, 13):
				pts.append([x, 10, d])
		"chest":
			for y in range(2, 14):
				for x in range(3, 13):
					pts.append([x, y, c if x not in [3, 12] else d])
			pts += [[1, 3, c], [2, 3, c], [13, 3, c], [14, 3, c], [7, 2, o], [8, 2, o]]
		"hands":
			for y in range(5, 13):
				for x in range(4, 11):
					pts.append([x, y, c])
			for i in range(4):
				pts.append([5 + i * 2, 3, c])
				pts.append([5 + i * 2, 4, c])
		"legs":
			for y in range(2, 14):
				pts.append([5, y, c])
				pts.append([6, y, c])
				pts.append([9, y, c])
				pts.append([10, y, c])
			for x in range(5, 11):
				pts.append([x, 2, d])
		"feet":
			for y in range(4, 12):
				pts.append([6, y, c])
				pts.append([7, y, c])
			for x in range(4, 12):
				pts.append([x, 12, c])
				pts.append([x, 13, d])
		"ring":
			for a in range(16):
				var ang := a * TAU / 16.0
				pts.append([8 + int(round(cos(ang) * 4)), 9 + int(round(sin(ang) * 4)), c])
			pts += [[8, 4, l], [7, 4, l], [8, 3, Color("#E8F0FF")]]
		"amulet":
			for i in range(8):
				pts.append([4 + i, 2 + abs(i - 3), Color("#B8A050")])
			for y in range(8, 13):
				for x in range(6, 11):
					pts.append([x, y, c])
		"cape":
			for y in range(2, 14):
				for x in range(4 - y / 4, 12 + y / 4):
					pts.append([x, y, c if (x + y) % 3 else d])
		"potion", "consumable":
			for y in range(6, 14):
				for x in range(5, 11):
					pts.append([x, y, c])
			pts += [[7, 4, Color("#8A7A5A")], [8, 4, Color("#8A7A5A")], [7, 5, l], [8, 5, l], [6, 7, l]]
		"food":
			for y in range(6, 13):
				for x in range(3, 13):
					if (x - 8) * (x - 8) / 2 + (y - 9) * (y - 9) < 12:
						pts.append([x, y, c])
		"material":
			for y in range(5, 12):
				for x in range(4, 12):
					if abs(x - 8) + abs(y - 8) < 5:
						pts.append([x, y, c if (x * y) % 4 else d])
		"scroll", "note":
			for y in range(3, 13):
				for x in range(4, 12):
					pts.append([x, y, Color("#D8D0B8")])
			for y in range(5, 12, 2):
				for x in range(5, 11):
					pts.append([x, y, Color("#6A5A48")])
		"rune":
			for y in range(3, 13):
				for x in range(4, 12):
					pts.append([x, y, Color("#5C5A57")])
			for i in range(6):
				pts.append([6 + i % 3, 5 + i, c])
		"artifact":
			for y in range(3, 13):
				for x in range(3, 13):
					if abs(x - 8) + abs(y - 8) < 6:
						pts.append([x, y, c if (x + y) % 2 else l])
		"gold":
			for y in range(6, 12):
				for x in range(4, 12):
					if (x - 8) * (x - 8) + (y - 9) * (y - 9) < 10:
						pts.append([x, y, Color("#D4B040")])
		"quest":
			for y in range(4, 13):
				for x in range(4, 12):
					pts.append([x, y, c])
			pts += [[7, 6, o], [8, 6, o], [8, 7, o], [7, 9, o]]
		"arrow":
			for i in range(11):
				pts.append([3 + i, 13 - i, Color("#7A5A3A")])
			pts += [[13, 3, c], [14, 2, c], [12, 2, c], [14, 4, c], [13, 2, l], [2, 12, Color("#D8D0B8")], [3, 14, Color("#D8D0B8")], [2, 13, Color("#D8D0B8")], [4, 14, Color("#B8B0A0")]]
		"bomb":
			for y in range(6, 15):
				for x in range(3, 13):
					if (x - 8) * (x - 8) + (y - 10) * (y - 10) < 20:
						pts.append([x, y, c if (x + y) % 4 else l])
			pts += [[8, 5, Color("#8A7A5A")], [9, 4, Color("#8A7A5A")], [10, 3, Color("#FFB040")], [11, 2, Color("#FFE080")]]
		"torch":
			for i in range(9):
				pts.append([7, 6 + i, Color("#5A4632")])
			pts += [[6, 3, Color("#FFB040")], [7, 2, Color("#FFE080")], [8, 3, Color("#FFB040")], [7, 4, Color("#FF8020")], [7, 5, Color("#3A2A1E")]]
		_:
			for y in range(4, 12):
				for x in range(4, 12):
					pts.append([x, y, c])
	for p in pts:
		if p[0] >= 0 and p[0] < 16 and p[1] >= 0 and p[1] < 16:
			img.set_pixel(p[0], p[1], p[2])
	# contorno
	var out: Image = img.duplicate()
	for y in range(16):
		for x in range(16):
			if img.get_pixel(x, y).a > 0.0:
				continue
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + dd
				if q.x >= 0 and q.x < 16 and q.y >= 0 and q.y < 16 and img.get_pixel(q.x, q.y).a > 0.0:
					out.set_pixel(x, y, o)
					break
	var t := ImageTexture.create_from_image(out)
	_cache[key] = t
	return t
