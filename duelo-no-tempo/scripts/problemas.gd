class_name Problemas
## Geradores de contas. Cada gerador recebe uma dificuldade de 1 a 10 e devolve:
## {"texto": String, "resposta": int, "explicacao": String, "opcoes": Array[int]}
## Todas as respostas são números inteiros (podem ser negativos).

static var rng := RandomNumberGenerator.new()
static var _iniciado := false


static func gerar(gerador: String, dificuldade: int) -> Dictionary:
	if not _iniciado:
		rng.randomize()
		_iniciado = true
	var d := clampi(dificuldade, 1, 10)
	var p: Dictionary
	match gerador:
		"aritmetica": p = aritmetica(d)
		"geometria": p = geometria(d)
		"algebra": p = algebra(d)
		"logica": p = logica(d)
		"tales": p = tales(d)
		"pitagoras": p = pitagoras(d)
		"euclides": p = euclides(d)
		"arquimedes": p = arquimedes(d)
		"hipatia": p = hipatia(d)
		"brahmagupta": p = brahmagupta(d)
		"alkhwarizmi": p = alkhwarizmi(d)
		"fibonacci": p = fibonacci(d)
		"ada": p = ada(d)
		"gauss": p = gauss(d)
		_: p = aritmetica(d)
	if not p.has("opcoes"):
		p["opcoes"] = opcoes(int(p["resposta"]), p.get("permite_negativo", false))
	return p


static func r(a: int, b: int) -> int:
	return rng.randi_range(a, b)


static func escolha(arr: Array) -> int:
	return int(arr[rng.randi_range(0, arr.size() - 1)])


static func opcoes(resp: int, negativos := false) -> Array:
	var cand: Array = []
	for dlt in [1, -1, 2, -2, 3, -3, 5, -5, 10, -10]:
		cand.append(resp + dlt)
	cand.append(resp * 2)
	cand.append(-resp)
	cand.shuffle()
	var lista: Array = [resp]
	for v in cand:
		if lista.size() >= 4:
			break
		if v in lista:
			continue
		if not negativos and v < 0:
			continue
		lista.append(v)
	var k := 4
	while lista.size() < 4:
		if not ((resp + k) in lista):
			lista.append(resp + k)
		k += 1
	lista.shuffle()
	return lista


static func pacote(texto: String, resposta: int, explicacao: String, neg := false) -> Dictionary:
	return {"texto": texto, "resposta": resposta, "explicacao": explicacao, "permite_negativo": neg}


# ===================================================================== TIPOS BASE
static func aritmetica(d: int) -> Dictionary:
	if d <= 2:
		var a := r(3, 20)
		var b := r(2, 15)
		if rng.randf() < 0.5:
			return pacote("%d + %d = ?" % [a, b], a + b, "%d + %d = %d" % [a, b, a + b])
		var m := maxi(a, b)
		var n := mini(a, b)
		return pacote("%d − %d = ?" % [m, n], m - n, "%d − %d = %d" % [m, n, m - n])
	elif d <= 4:
		if rng.randf() < 0.6:
			var a := r(2, 9)
			var b := r(3, 10)
			return pacote("%d × %d = ?" % [a, b], a * b, "%d × %d = %d (tabuada do %d)" % [a, b, a * b, a])
		var x := r(25, 99)
		var y := r(11, 60)
		return pacote("%d + %d = ?" % [x, y], x + y, "%d + %d = %d" % [x, y, x + y])
	elif d <= 6:
		if rng.randf() < 0.5:
			var b := r(2, 9)
			var q := r(3, 12)
			return pacote("%d ÷ %d = ?" % [b * q, b], q, "%d ÷ %d = %d, porque %d × %d = %d" % [b * q, b, q, q, b, b * q])
		var a := r(6, 12)
		var c := r(6, 12)
		return pacote("%d × %d = ?" % [a, c], a * c, "%d × %d = %d" % [a, c, a * c])
	elif d <= 8:
		var a := r(2, 20)
		var b := r(2, 9)
		var c := r(2, 9)
		if rng.randf() < 0.5:
			return pacote("%d + %d × %d = ?" % [a, b, c], a + b * c,
				"Primeiro a multiplicação: %d × %d = %d. Depois %d + %d = %d." % [b, c, b * c, a, b * c, a + b * c])
		return pacote("(%d + %d) × %d = ?" % [a, b, c], (a + b) * c,
			"Primeiro o parêntese: %d + %d = %d. Depois %d × %d = %d." % [a, b, a + b, a + b, c, (a + b) * c])
	else:
		if rng.randf() < 0.5:
			var n := r(11, 20)
			return pacote("%d² = ?" % n, n * n, "%d² = %d × %d = %d" % [n, n, n, n * n])
		var a := r(12, 25)
		var b := r(3, 9)
		var c := r(2, 9)
		var e := r(2, 9)
		return pacote("%d × %d − %d × %d = ?" % [a, b, c, e], a * b - c * e,
			"%d × %d = %d; %d × %d = %d; %d − %d = %d" % [a, b, a * b, c, e, c * e, a * b, c * e, a * b - c * e], true)


static func geometria(d: int) -> Dictionary:
	var tipo := r(0, mini(6, 2 + d / 2))
	match tipo:
		0:
			var l := r(2, 6 + d)
			return pacote("Perímetro de um quadrado de lado %d = ?" % l, 4 * l, "Quadrado tem 4 lados iguais: 4 × %d = %d" % [l, 4 * l])
		1:
			var a := r(2, 5 + d)
			var b := r(2, 5 + d)
			return pacote("Área de um retângulo %d × %d = ?" % [a, b], a * b, "Área = base × altura = %d × %d = %d" % [a, b, a * b])
		2:
			var a := r(3, 6 + d)
			var b := r(2, 5 + d)
			return pacote("Perímetro de um retângulo %d × %d = ?" % [a, b], 2 * (a + b), "2 × (%d + %d) = %d" % [a, b, 2 * (a + b)])
		3:
			var x := r(30, 80)
			var y := r(20, 150 - x)
			return pacote("Um triângulo tem ângulos de %d° e %d°. Quanto mede o terceiro?" % [x, y], 180 - x - y,
				"A soma dos ângulos de um triângulo é 180°: 180 − %d − %d = %d" % [x, y, 180 - x - y])
		4:
			var b := r(2, 6 + d) * 2
			var h := r(2, 5 + d)
			return pacote("Área de um triângulo de base %d e altura %d = ?" % [b, h], b * h / 2, "Área = base × altura ÷ 2 = %d × %d ÷ 2 = %d" % [b, h, b * h / 2])
		5:
			var n := r(5, 8)
			return pacote("Soma dos ângulos internos de um polígono de %d lados = ?" % n, (n - 2) * 180,
				"Fórmula: (n − 2) × 180 = (%d − 2) × 180 = %d" % [n, (n - 2) * 180])
		_:
			var l := r(2, 6)
			return pacote("Volume de um cubo de aresta %d = ?" % l, l * l * l, "Volume = aresta³ = %d × %d × %d = %d" % [l, l, l, l * l * l])


static func algebra(d: int) -> Dictionary:
	if d <= 2:
		var x := r(2, 15)
		var a := r(2, 12)
		return pacote("x + %d = %d. Quanto vale x?" % [a, x + a], x, "x = %d − %d = %d" % [x + a, a, x])
	elif d <= 4:
		var x := r(2, 10)
		var a := r(2, 9)
		if rng.randf() < 0.5:
			return pacote("%dx = %d. Quanto vale x?" % [a, a * x], x, "x = %d ÷ %d = %d" % [a * x, a, x])
		return pacote("x − %d = %d. Quanto vale x?" % [a, x], x + a, "x = %d + %d = %d" % [x, a, x + a])
	elif d <= 6:
		var x := r(2, 10)
		var a := r(2, 7)
		var b := r(1, 15)
		return pacote("%dx + %d = %d. Quanto vale x?" % [a, b, a * x + b], x,
			"%dx = %d − %d = %d, então x = %d ÷ %d = %d" % [a, a * x + b, b, a * x, a * x, a, x])
	elif d <= 8:
		var x := r(2, 9) * 2
		var a := 2
		var b := r(1, 12)
		if rng.randf() < 0.5:
			var a2 := r(2, 6)
			var b2 := r(1, 10)
			var xx := r(3, 12)
			return pacote("%dx − %d = %d. Quanto vale x?" % [a2, b2, a2 * xx - b2], xx,
				"%dx = %d + %d = %d, então x = %d" % [a2, a2 * xx - b2, b2, a2 * xx, xx])
		return pacote("x ÷ %d + %d = %d. Quanto vale x?" % [a, b, x / a + b], x,
			"x ÷ %d = %d − %d = %d, então x = %d × %d = %d" % [a, x / a + b, b, x / a, x / a, a, x])
	else:
		var x := r(2, 9)
		var a := r(3, 7)
		var c := r(1, a - 1)
		var b := r(1, 10)
		var e := (a - c) * x + b
		return pacote("%dx + %d = %dx + %d. Quanto vale x?" % [a, b, c, e], x,
			"Passe %dx para a esquerda: %dx = %d − %d = %d, então x = %d" % [c, a - c, e, b, e - b, x])


static func logica(d: int) -> Dictionary:
	var tipo := r(0, mini(5, 1 + d / 2))
	match tipo:
		0:
			var s := r(1, 10)
			var k := r(2, 3 + d)
			var seq := [s, s + k, s + 2 * k, s + 3 * k]
			return pacote("Próximo número: %d, %d, %d, %d, ?" % seq, s + 4 * k, "Soma %d a cada passo: %d + %d = %d" % [k, s + 3 * k, k, s + 4 * k])
		1:
			var s := r(1, 4)
			var k := r(2, 3)
			var seq := [s, s * k, s * k * k, s * k * k * k]
			return pacote("Próximo número: %d, %d, %d, %d, ?" % seq, s * k * k * k * k, "Multiplica por %d: %d × %d = %d" % [k, seq[3], k, seq[3] * k])
		2:
			var n := r(1, 5)
			return pacote("Próximo número: %d, %d, %d, %d, ?" % [n * n, (n + 1) * (n + 1), (n + 2) * (n + 2), (n + 3) * (n + 3)],
				(n + 4) * (n + 4), "São quadrados: %d² = %d" % [n + 4, (n + 4) * (n + 4)])
		3:
			var n := r(5, 12) * 2
			return pacote("Quantos números pares existem de 1 até %d?" % n, n / 2, "Um em cada dois é par: %d ÷ 2 = %d" % [n, n / 2])
		4:
			var primos := [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53]
			var i := r(3, primos.size() - 2)
			return pacote("Qual é o primeiro número primo depois de %d?" % primos[i], primos[i + 1],
				"Primo só divide por 1 e por ele mesmo: depois de %d vem %d" % [primos[i], primos[i + 1]])
		_:
			var a := r(1, 4)
			return pacote("Próximo número: 1, 3, 6, 10, 15, ?" if a < 3 else "Próximo número: 1, 4, 9, 16, 25, ?",
				21 if a < 3 else 36, "Números triangulares: soma 6 → 21" if a < 3 else "Quadrados: 6² = 36")


# ===================================================================== MATEMÁTICOS
static func tales(d: int) -> Dictionary:
	if d <= 1 and rng.randf() < 0.3:
		return pacote("Um triângulo dentro de um semicírculo (com um lado no diâmetro) tem um ângulo de quantos graus?", 90,
			"Teorema de Tales: esse ângulo é sempre reto, 90°.")
	if rng.randf() < 0.65:
		var vara := escolha([1, 2, 2, 3])
		var sombra := escolha([2, 3, 4])
		if sombra == vara:
			sombra += 1
		var k := r(3, 6 + d * 2)
		return pacote("Uma vara de %d m faz sombra de %d m. Uma pirâmide faz sombra de %d m. Qual a altura dela?" % [vara, sombra, sombra * k],
			vara * k, "Proporção: %d ÷ %d = %d, então altura = %d × %d = %d m" % [sombra * k, sombra, k, vara, k, vara * k])
	var a := r(2, 5)
	var b := r(a + 1, a + 4)
	var k2 := r(2, 2 + d)
	return pacote("Teorema de Tales: %d está para %d assim como %d está para x. Quanto vale x?" % [a, b, a * k2], b * k2,
		"Multiplicou por %d: x = %d × %d = %d" % [k2, b, k2, b * k2])


static func pitagoras(d: int) -> Dictionary:
	var trios := [[3, 4, 5], [6, 8, 10], [5, 12, 13], [9, 12, 15], [8, 15, 17], [12, 16, 20], [7, 24, 25], [15, 20, 25], [10, 24, 26], [20, 21, 29]]
	var lim := clampi(2 + d, 3, trios.size())
	var t: Array = trios[r(0, lim - 1)]
	if d >= 4 and rng.randf() < 0.45:
		return pacote("Triângulo retângulo: hipotenusa %d e um cateto %d. Quanto mede o outro cateto?" % [t[2], t[0]], t[1],
			"%d² − %d² = %d − %d = %d = %d²" % [t[2], t[0], t[2] * t[2], t[0] * t[0], t[1] * t[1], t[1]])
	if d <= 2 and rng.randf() < 0.35:
		var n := r(3, 12)
		return pacote("Quanto é %d²?" % n, n * n, "%d² = %d × %d = %d" % [n, n, n, n * n])
	return pacote("Triângulo retângulo com catetos %d e %d. Quanto mede a hipotenusa?" % [t[0], t[1]], t[2],
		"a² + b² = %d + %d = %d = %d², então c = %d" % [t[0] * t[0], t[1] * t[1], t[2] * t[2], t[2], t[2]])


static func mdc(a: int, b: int) -> int:
	while b != 0:
		var t := a % b
		a = b
		b = t
	return a


static func euclides(d: int) -> Dictionary:
	var modo := r(0, 2 if d >= 6 else 1)
	if modo == 0:
		var g := r(2, 3 + d)
		var pares := [[2, 3], [3, 4], [2, 5], [3, 5], [4, 5], [5, 6], [3, 7], [4, 7], [5, 7]]
		var p: Array = pares[r(0, pares.size() - 1)]
		var a: int = g * p[0]
		var b: int = g * p[1]
		return pacote("Qual é o MDC de %d e %d?" % [a, b], g, "Maior número que divide os dois: %d (%d = %d×%d e %d = %d×%d)" % [g, a, g, p[0], b, g, p[1]])
	elif modo == 1:
		var primos := [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61]
		var i := r(2, mini(primos.size() - 2, 6 + d))
		var n: int = primos[i] + r(0, primos[i + 1] - primos[i] - 1)
		return pacote("Qual é o primeiro número primo maior que %d?" % n, primos[i + 1],
			"Os primos perto daí são %d e %d. O primeiro maior que %d é %d." % [primos[i], primos[i + 1], n, primos[i + 1]])
	var a2 := escolha([4, 6, 8, 9, 10, 12])
	var b2 := escolha([3, 5, 6, 8, 15])
	var m := a2 * b2 / mdc(a2, b2)
	return pacote("Qual é o MMC de %d e %d?" % [a2, b2], m, "Menor múltiplo comum: %d" % m)


static func arquimedes(d: int) -> Dictionary:
	var modo := r(0, 3)
	match modo:
		0:
			var raio := r(2, 3 + d)
			return pacote("Use π = 3. Qual a área de um círculo de raio %d?" % raio, 3 * raio * raio,
				"Área = π × r² = 3 × %d² = 3 × %d = %d" % [raio, raio * raio, 3 * raio * raio])
		1:
			var raio2 := r(2, 4 + d)
			return pacote("Use π = 3. Qual o comprimento da circunferência de raio %d?" % raio2, 6 * raio2,
				"C = 2 × π × r = 2 × 3 × %d = %d" % [raio2, 6 * raio2])
		2:
			var lado := escolha([10, 10, 20])
			var sobe := r(1, 2 + d / 3)
			return pacote("Eureka! Uma coroa afunda num tanque de base %d cm × %d cm e a água sobe %d cm. Qual o volume da coroa (cm³)?" % [lado, lado, sobe],
				lado * lado * sobe, "Volume de água deslocada = %d × %d × %d = %d cm³" % [lado, lado, sobe, lado * lado * sobe])
		_:
			var w2 := r(2, 4 + d)
			var d2 := r(2, 5)
			var d1 := escolha([1, 2, 3, 4, 6])
			while (w2 * d2) % d1 != 0:
				d1 = escolha([1, 2, 3, 4, 6])
			var w1 := w2 * d2 / d1
			return pacote("Alavanca: %d kg a %d m do apoio equilibram quantos kg a %d m do outro lado?" % [w2, d2, d1], w1,
				"Peso × distância igual dos dois lados: %d × %d = %d = x × %d, então x = %d" % [w2, d2, w2 * d2, d1, w1])


static func hipatia(d: int) -> Dictionary:
	var modo := r(0, 2 if d >= 5 else 1)
	if modo == 0:
		var x := r(3, 8 + d)
		var y := r(1, x - 1)
		return pacote("x + y = %d e x − y = %d. Quanto vale x?" % [x + y, x - y], x,
			"Somando as duas: 2x = %d + %d = %d, então x = %d" % [x + y, x - y, 2 * x, x])
	elif modo == 1:
		var n := r(2, 10 + d)
		var a := r(2, 3)
		var b := r(1, 9)
		var palavra := "dobro" if a == 2 else "triplo"
		return pacote("O %s de um número mais %d é %d. Que número é esse?" % [palavra, b, a * n + b], n,
			"%d × n = %d − %d = %d, então n = %d" % [a, a * n + b, b, a * n, n])
	var k := r(3, 12)
	return pacote("x² = %d e x é positivo. Quanto vale x?" % (k * k), k, "%d × %d = %d, então x = %d" % [k, k, k * k, k])


static func brahmagupta(d: int) -> Dictionary:
	var modo := r(0, 5)
	var a := r(2, 6 + d)
	var b := r(2, 6 + d)
	match modo:
		0:
			return pacote("(−%d) + %d = ?" % [a, b], -a + b, "Dívida de %d com fortuna de %d: %d" % [a, b, b - a], true)
		1:
			var m := mini(a, b)
			var n := maxi(a, b) + 1
			return pacote("%d − %d = ?" % [m, n], m - n, "Tirar mais do que se tem gera dívida: %d − %d = %d" % [m, n, m - n], true)
		2:
			return pacote("(−%d) × (−%d) = ?" % [a, b], a * b, "Dívida × dívida = fortuna: %d" % (a * b), true)
		3:
			return pacote("(−%d) × %d = ?" % [a, b], -a * b, "Dívida × fortuna = dívida: −%d" % (a * b), true)
		4:
			if rng.randf() < 0.5:
				return pacote("%d × 0 = ?" % (a * 7), 0, "Qualquer número vezes zero dá zero.", true)
			return pacote("%d − %d = ?" % [a * 3, a * 3], 0, "Um número menos ele mesmo dá zero (regra de Brahmagupta).", true)
		_:
			return pacote("(−%d) − (−%d) = ?" % [a, b], -a + b, "Tirar uma dívida é somar: −%d + %d = %d" % [a, b, b - a], true)


static func alkhwarizmi(d: int) -> Dictionary:
	if d >= 9 and rng.randf() < 0.25:
		return pacote("O problema clássico de al-Khwarizmi: x² + 10x = 39, com x positivo. Quanto vale x?", 3,
			"Teste x = 3: 9 + 30 = 39. Ele resolvia completando um quadrado!")
	if d >= 5 and rng.randf() < 0.55:
		var x := r(2, 10)
		var a := r(3, 8)
		var c := r(1, a - 1)
		var b := r(1, 12)
		var e := (a - c) * x - b
		if e <= 0:
			e += (a - c) * 5
			x += 5
		return pacote("Equilibre (al-jabr): %dx − %d = %dx + %d. Quanto vale x?" % [a, b, c, e], x,
			"%dx − %dx = %d + %d → %dx = %d → x = %d" % [a, c, e, b, a - c, e + b, x])
	var x2 := r(2, 12)
	var a2 := r(2, 9)
	var b2 := r(1, 20)
	return pacote("%dx + %d = %d. Quanto vale x?" % [a2, b2, a2 * x2 + b2], x2,
		"%dx = %d − %d = %d → x = %d" % [a2, a2 * x2 + b2, b2, a2 * x2, x2])


static func fibonacci(d: int) -> Dictionary:
	var modo := r(0, 2)
	if modo == 0:
		var s1 := escolha([1, 1, 2, 3])
		var s2 := escolha([1, 2, 3, 4])
		var seq := [s1, s2]
		for i in 4:
			seq.append(seq[-1] + seq[-2])
		var prox: int = seq[-1] + seq[-2]
		return pacote("Cada número é a soma dos dois anteriores: %d, %d, %d, %d, %d, %d, ?" % seq, prox,
			"%d + %d = %d" % [seq[-2], seq[-1], prox])
	elif modo == 1:
		var f := [1, 1]
		var mes := r(5, 6 + d / 2)
		while f.size() < mes:
			f.append(f[-1] + f[-2])
		return pacote("Problema dos coelhos: os casais seguem 1, 1, 2, 3, 5... Quantos casais no mês %d?" % mes, f[mes - 1],
			"Sequência: " + ", ".join(PackedStringArray(f.map(func(v): return str(v)))))
	var g := [1, 1]
	var n := r(7, 8 + d / 2)
	while g.size() < n:
		g.append(g[-1] + g[-2])
	return pacote("Qual é o %dº número da sequência 1, 1, 2, 3, 5, 8...?" % n, g[n - 1],
		"Sequência: " + ", ".join(PackedStringArray(g.map(func(v): return str(v)))))


static func ada(d: int) -> Dictionary:
	var modo := r(0, 2)
	if modo == 0:
		var n := r(3, 7 + d * 3)
		var bin := String.num_int64(n, 2)
		return pacote("Na máquina, números são binários. Quanto vale %s (binário) em decimal?" % bin, n,
			"Cada casa vale o dobro da anterior (…8, 4, 2, 1): %s = %d" % [bin, n])
	elif modo == 1:
		var ini := r(1, 5)
		var vezes := r(2, 3 + d / 3)
		var k := r(2, 9)
		return pacote("Algoritmo: x começa em %d. Repita %d vezes: x = x + %d. Quanto vale x no fim?" % [ini, vezes, k], ini + vezes * k,
			"%d + %d × %d = %d" % [ini, vezes, k, ini + vezes * k])
	var ini2 := r(1, 3)
	var vezes2 := r(2, 3 + d / 4)
	var res := ini2
	for i in vezes2:
		res *= 2
	return pacote("Algoritmo: x começa em %d. Repita %d vezes: x = x × 2. Quanto vale x no fim?" % [ini2, vezes2], res,
		"Dobrou %d vezes: %d × 2^%d = %d" % [vezes2, ini2, vezes2, res])


static func gauss(d: int) -> Dictionary:
	var modo := r(0, 3)
	match modo:
		0:
			var n := escolha([10, 20, 30, 40, 50, 100] if d >= 7 else [10, 12, 20])
			return pacote("Como o pequeno Gauss: 1 + 2 + 3 + ... + %d = ?" % n, n * (n + 1) / 2,
				"Junte pares: %d pares de %d → %d × %d ÷ 2 = %d" % [n / 2, n + 1, n, n + 1, n * (n + 1) / 2])
		1:
			var a := r(20, 99)
			var b := r(3, 9)
			return pacote("Qual é o resto de %d ÷ %d?" % [a, b], a % b, "%d = %d × %d + %d" % [a, b, a / b, a % b])
		2:
			var h := r(1, 12)
			var k := r(3, 20)
			var resp := ((h + k - 1) % 12) + 1
			return pacote("Relógio de 12 horas: agora são %d h. Que horas serão daqui a %d horas?" % [h, k], resp,
				"Aritmética do relógio (resto por 12): %d + %d → %d h" % [h, k, resp])
		_:
			var m := r(5, 10 + d)
			return pacote("2 + 4 + 6 + ... + %d = ?" % (2 * m), m * (m + 1),
				"São %d pares: 2 × (1 + ... + %d) = %d" % [m, m, m * (m + 1)])
