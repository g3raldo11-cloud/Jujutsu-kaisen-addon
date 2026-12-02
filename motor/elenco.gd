class_name Elenco
extends RefCounted
## Dados fixos do elenco, dos locais e dos finais (espelho da bíblia, seções 3, 4 e 14).

const PRETENDENTES: Array[String] = ["mel", "cida", "geraldo", "stef", "edilaine"]

## emocoes vazias = personagem sem sprite (qualquer emoção é aceita e ignorada no palco)
const PERSONAGENS := {
	"b3nny": {"nome": "B3nny", "cor": "5b7fd1", "tom": 1.10, "emocoes": []},
	"mel": {"nome": "Mel", "cor": "f06c8f", "tom": 1.35,
		"emocoes": ["neutra", "feliz", "emburrada", "piscadinha", "pensativa", "brava", "corada", "triste",
			"determinada", "surpresa"]},
	"cida": {"nome": "Dona Cida", "cor": "9b6bc2", "tom": 0.85,
		"emocoes": ["neutra", "desconfiada", "bronca", "pensativa", "brava", "encabulada", "entediada",
			"ciumenta", "surpresa", "rindo", "emocionada"]},
	"geraldo": {"nome": "Geraldo", "cor": "f0973c", "tom": 0.75,
		"emocoes": ["neutro", "serio", "animado", "pensativo", "bravo", "envergonhado", "entediado",
			"orgulhoso", "surpreso", "gargalhada", "apaixonado", "choro"]},
	"stef": {"nome": "Stef", "cor": "2fc0d8", "tom": 1.50,
		"emocoes": ["neutra", "seria", "empolgada", "pensativa", "irritada", "corada", "insegura",
			"convencida", "surpresa"]},
	"edilaine": {"nome": "Edilaine", "cor": "6dbf5a", "tom": 1.00,
		"emocoes": ["neutra", "seria", "sorriso", "pensativa", "brava", "encabulada", "saudosa",
			"orgulhosa", "surpresa", "gargalhada", "emocionada"]},
	"juvenal": {"nome": "Seu Juvenal", "cor": "a68a64", "tom": 0.80, "emocoes": ["neutro", "fofocando", "rindo"]},
	"farofa": {"nome": "Farofa", "cor": "e0a040", "tom": 1.80, "emocoes": ["neutro", "dormindo"]},
	"mae": {"nome": "Mãe", "cor": "c07090", "tom": 1.15, "emocoes": ["sorriso", "brava"]},
	"tadeu": {"nome": "Seu Tadeu", "cor": "7a8fa6", "tom": 0.90, "emocoes": ["neutro", "empolgado"]},
	"renan": {"nome": "Renan", "cor": "8a8a8a", "tom": 0.85, "emocoes": ["neutro", "envergonhado"]},
	"nice": {"nome": "Dona Nice", "cor": "d9a066", "tom": 1.05, "emocoes": []},
	"marcinho": {"nome": "Marcinho", "cor": "8a8a8a", "tom": 0.90, "emocoes": []},
	"jessica": {"nome": "Jéssica", "cor": "8fbf7f", "tom": 1.25, "emocoes": ["video"]},
	"valdir": {"nome": "Valdir", "cor": "8a8a8a", "tom": 0.80, "emocoes": []},
	"tiao": {"nome": "Seu Tião", "cor": "c46a3a", "tom": 0.80, "emocoes": ["neutro"]},
	"turbo": {"nome": "Irmãos Turbo", "cor": "c04040", "tom": 1.00, "emocoes": []},
	"denis": {"nome": "Dênis", "cor": "c04040", "tom": 0.95, "emocoes": ["neutro", "convencido"]},
	"doris": {"nome": "Dóris", "cor": "e0609a", "tom": 1.30, "emocoes": ["neutra", "convencida"]},
	"zepalha": {"nome": "Espantalho", "cor": "c8a040", "tom": 0.60, "emocoes": ["neutro"]},
}

const LOCAIS := {"balcao": "mel", "caixa": "cida", "cozinha": "geraldo", "lanhouse": "stef", "floricultura": "edilaine"}
const NOMES_LOCAIS := {"balcao": "Balcão", "caixa": "Caixa", "cozinha": "Cozinha",
	"lanhouse": "Pixel Point", "floricultura": "Flores da Edi"}

## centro x (na resolução base 640x360) de cada posição do palco
const POSICOES := {"esquerda": 150, "centro": 320, "direita": 490, "close": 320}
## Sprites: tela de 240x360 (altura inteira da tela, pés fora dela); ficam em y = 0 no palco.
const SPRITE_W := 240
const SPRITE_H := 360
## centro do rosto dentro do sprite (para o close, que dobra o tamanho)
const ROSTO := {"mel": Vector2(93, 112), "cida": Vector2(142, 132), "geraldo": Vector2(125, 50),
	"stef": Vector2(122, 88), "edilaine": Vector2(133, 70), "juvenal": Vector2(130, 98),
	"tadeu": Vector2(130, 72), "renan": Vector2(128, 56), "denis": Vector2(122, 58), "doris": Vector2(116, 88),
	"mae": Vector2(140, 110), "tiao": Vector2(126, 62)}

const FINAIS := {0: "Fim da demonstração", 1: "Sonho de Padaria", 2: "Massa Madre", 3: "Fermento no Coração",
	4: "Player 2", 5: "Recheio de Amor", 6: "Pão Dormido", 7: "A Receita Secreta"}

const INGREDIENTES := {
	"mel": {"nome": "Raspas de limão-cravo da Vó Zezé", "dica": "Uma avó escrevia com letra miúda."},
	"cida": {"nome": "Uma colher da Teimosa", "dica": "Quem acorda às quatro ganha um pedacinho da história."},
	"geraldo": {"nome": "Queijo meia-cura da Tia Nena", "dica": "Todo padeiro tem um segredo na câmara fria."},
	"stef": {"nome": "Açúcar mascavo do PC 07", "dica": "Até a pessoa mais amarga esconde um doce."},
	"edilaine": {"nome": "Pétalas de capuchinha", "dica": "Tem flor que se come. Mas só antes da chuva."},
}

const CGS: Array[String] = ["final_1", "final_2", "final_3", "final_4", "final_5", "final_6", "final_6_flagra", "final_7"]

## dia 0 = sábado, 6 de junho
const SEMANA: Array[String] = ["sábado", "domingo", "segunda", "terça", "quarta", "quinta", "sexta"]


static func existe(id: String) -> bool:
	return PERSONAGENS.has(id)


static func nome(id: String) -> String:
	return PERSONAGENS[id]["nome"] if PERSONAGENS.has(id) else id.capitalize()


static func cor(id: String) -> Color:
	return Color.html(PERSONAGENS[id]["cor"]) if PERSONAGENS.has(id) else Color(0.55, 0.55, 0.55)


static func tom(id: String) -> float:
	return float(PERSONAGENS[id]["tom"]) if PERSONAGENS.has(id) else 1.0


static func emocao_valida(id: String, emocao: String) -> bool:
	if not PERSONAGENS.has(id):
		return false
	var lista: Array = PERSONAGENS[id]["emocoes"]
	return lista.is_empty() or emocao in lista


static func tem_sprite(id: String) -> bool:
	return PERSONAGENS.has(id) and not (PERSONAGENS[id]["emocoes"] as Array).is_empty()


static func caminho_sprite(id: String, emocao: String) -> String:
	return "res://assets/personagens/%s/%s_%s.png" % [id, id, emocao]


static func texto_do_dia(dia: int) -> String:
	if dia <= 0:
		return "Prólogo · sábado, 6 de junho"
	return "Dia %d · %s, %d de junho" % [dia, SEMANA[dia % 7], 6 + dia]
