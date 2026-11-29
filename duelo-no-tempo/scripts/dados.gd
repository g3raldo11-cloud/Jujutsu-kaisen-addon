class_name Dados
## Dados fixos do jogo: matemáticos, golpes, tipos e itens.
##
## Os textos históricos foram conferidos em fontes como o MacTutor (Univ. de St Andrews)
## e a Britannica. Lendas aparecem marcadas com "conta-se que".

const TIPOS := {
	"aritmetica": {"nome": "Aritmética", "cor": Color("ff9f2e"), "icone": "+"},
	"geometria": {"nome": "Geometria", "cor": Color("3fa7ff"), "icone": "△"},
	"algebra": {"nome": "Álgebra", "cor": Color("b46bff"), "icone": "x"},
	"logica": {"nome": "Lógica", "cor": Color("43d17a"), "icone": "∴"},
}

## Ciclo de vantagens: cada tipo é super eficaz contra o próximo.
const VENCE := {
	"algebra": "geometria",
	"geometria": "aritmetica",
	"aritmetica": "logica",
	"logica": "algebra",
}

const MOTIVO_VANTAGEM := {
	"algebra": "Descartes transformou figuras em equações!",
	"geometria": "Os gregos provavam contas desenhando figuras!",
	"aritmetica": "Contra números, não há argumentos!",
	"logica": "Toda regra da álgebra precisa de uma prova lógica!",
}

static func multiplicador(tipo_ataque: String, tipo_defesa: String) -> float:
	if VENCE.get(tipo_ataque, "") == tipo_defesa:
		return 2.0
	if VENCE.get(tipo_defesa, "") == tipo_ataque:
		return 0.5
	return 1.0


## Golpes do aluno. Os golpes "base" começam liberados; os outros são aprendidos
## ao vencer cada matemático e substituem o golpe do mesmo tipo.
const GOLPES := {
	"conta_relampago": {"nome": "Conta Relâmpago", "tipo": "aritmetica", "poder": 40, "gerador": "aritmetica",
		"desc": "Contas de mais, menos, vezes e dividir."},
	"compasso_certeiro": {"nome": "Compasso Certeiro", "tipo": "geometria", "poder": 40, "gerador": "geometria",
		"desc": "Perímetros, áreas e ângulos."},
	"equacao_explosiva": {"nome": "Equação Explosiva", "tipo": "algebra", "poder": 40, "gerador": "algebra",
		"desc": "Descubra o valor de x."},
	"padrao_mental": {"nome": "Padrão Mental", "tipo": "logica", "poder": 40, "gerador": "logica",
		"desc": "Sequências e padrões numéricos."},
	"sombra_de_tales": {"nome": "Sombra de Tales", "tipo": "geometria", "poder": 50, "gerador": "tales",
		"desc": "Proporções com sombras, como Tales."},
	"teorema_de_pitagoras": {"nome": "Teorema de Pitágoras", "tipo": "geometria", "poder": 60, "gerador": "pitagoras",
		"desc": "a² + b² = c² em triângulos retângulos."},
	"algoritmo_de_euclides": {"nome": "Algoritmo de Euclides", "tipo": "logica", "poder": 55, "gerador": "euclides",
		"desc": "MDC, MMC e números primos."},
	"eureka": {"nome": "Eureka!", "tipo": "geometria", "poder": 70, "gerador": "arquimedes",
		"desc": "Círculos, volumes e alavancas."},
	"conica_de_hipatia": {"nome": "Cônica de Hipátia", "tipo": "algebra", "poder": 60, "gerador": "hipatia",
		"desc": "Sistemas e problemas de Diofanto."},
	"regra_do_zero": {"nome": "Regra do Zero", "tipo": "aritmetica", "poder": 60, "gerador": "brahmagupta",
		"desc": "Contas com zero e números negativos."},
	"al_jabr": {"nome": "Al-Jabr", "tipo": "algebra", "poder": 70, "gerador": "alkhwarizmi",
		"desc": "Equações equilibrando os dois lados."},
	"espiral_de_fibonacci": {"nome": "Espiral de Fibonacci", "tipo": "logica", "poder": 65, "gerador": "fibonacci",
		"desc": "A sequência 1, 1, 2, 3, 5, 8..."},
	"nota_g": {"nome": "Nota G", "tipo": "logica", "poder": 75, "gerador": "ada",
		"desc": "Binário e algoritmos, como Ada."},
	"soma_de_gauss": {"nome": "Soma de Gauss", "tipo": "aritmetica", "poder": 80, "gerador": "gauss",
		"desc": "Somas rápidas e restos de divisão."},
}

const GOLPES_INICIAIS := {
	"aritmetica": "conta_relampago",
	"geometria": "compasso_certeiro",
	"algebra": "equacao_explosiva",
	"logica": "padrao_mental",
}

const ITENS := {
	"suco": {"nome": "Suco de Laranja", "desc": "Recupera 30 de energia.", "cura": 30},
	"pao_de_queijo": {"nome": "Pão de Queijo", "desc": "Recupera 70 de energia.", "cura": 70},
	"regua": {"nome": "Régua Mágica", "desc": "A próxima conta vem com 4 alternativas.", "cura": 0},
	"cafe": {"nome": "Café Turbo", "desc": "Seu próximo acerto causa 50% a mais de dano.", "cura": 0},
}

const ITENS_INICIAIS := {"suco": 3, "pao_de_queijo": 1, "regua": 2, "cafe": 1}

## Ordem de apresentação (álbum e progresso).
const ORDEM := ["tales", "pitagoras", "euclides", "arquimedes", "hipatia",
	"brahmagupta", "alkhwarizmi", "fibonacci", "ada", "gauss"]

const MATEMATICOS := {
	"tales": {
		"nome": "Tales de Mileto", "curto": "Tales", "datas": "c. 624 – 546 a.C.", "lugar": "Mileto, Grécia Antiga",
		"tipo": "geometria", "nivel": 1, "sala": "grecia", "fundo": "grecia", "chefe": false,
		"golpes": [["Sombra da Pirâmide", 32], ["Teorema de Tales", 36]],
		"gerador": "tales", "ensina": "sombra_de_tales", "premio": "suco",
		"bio": "Considerado um dos primeiros matemáticos e filósofos gregos. Conta-se que mediu a altura das pirâmides do Egito comparando a sombra delas com a sombra de uma vara, no momento em que a sombra tinha o mesmo tamanho do objeto.",
		"fatos": ["Um triângulo desenhado dentro de um semicírculo, com um lado no diâmetro, sempre tem um ângulo reto: é o teorema de Tales.",
			"Segundo o historiador Heródoto, Tales previu um eclipse do Sol (provavelmente o de 585 a.C.).",
			"Ele usava proporções: se a vara e a pirâmide fazem sombras ao mesmo tempo, altura e sombra crescem juntas."],
		"fala": "Sou Tales de Mileto! Será que você consegue medir uma pirâmide só olhando a sombra dela?",
		"fala_vitoria": "Volte quando dominar as proporções, viajante!",
		"fala_derrota": "Que raciocínio afiado! A proporção está do seu lado.",
		"frase": "Conhece-te a ti mesmo.",
	},
	"pitagoras": {
		"nome": "Pitágoras de Samos", "curto": "Pitágoras", "datas": "c. 570 – 495 a.C.", "lugar": "Samos e Crotona, Grécia Antiga",
		"tipo": "geometria", "nivel": 2, "sala": "grecia", "fundo": "grecia", "chefe": false,
		"golpes": [["Triângulo Retângulo", 36], ["Tudo é Número!", 40]],
		"gerador": "pitagoras", "ensina": "teorema_de_pitagoras", "premio": "regua",
		"bio": "Fundou em Crotona uma escola onde se estudava matemática, música e filosofia. Seu nome ficou no famoso teorema a² + b² = c², que liga os três lados de um triângulo retângulo (os babilônios já conheciam essa relação muito antes).",
		"fatos": ["Os pitagóricos estudaram as notas musicais como razões entre números inteiros.",
			"O trio 3, 4 e 5 é o mais famoso: 3² + 4² = 9 + 16 = 25 = 5².",
			"O lema da escola pitagórica era: \"tudo é número\"."],
		"fala": "Eu sou Pitágoras! Em todo triângulo retângulo, a² + b² = c². Prove que você sabe!",
		"fala_vitoria": "Os triângulos ainda guardam segredos para você...",
		"fala_derrota": "Impressionante! Você tem a harmonia dos números.",
		"frase": "Tudo é número!",
	},
	"euclides": {
		"nome": "Euclides de Alexandria", "curto": "Euclides", "datas": "c. 300 a.C.", "lugar": "Alexandria, mundo grego",
		"tipo": "logica", "nivel": 3, "sala": "grecia", "fundo": "grecia", "chefe": false,
		"golpes": [["Algoritmo de Euclides", 40], ["Axioma Inabalável", 44]],
		"gerador": "euclides", "ensina": "algoritmo_de_euclides", "premio": "suco",
		"bio": "Escreveu \"Os Elementos\", 13 livros que organizaram a geometria a partir de definições e axiomas e foram usados para ensinar matemática por mais de dois mil anos. Lá estão o Algoritmo de Euclides (para achar o MDC) e a prova de que existem infinitos números primos.",
		"fatos": ["O Algoritmo de Euclides é um dos algoritmos mais antigos ainda usados hoje.",
			"Ele provou que a lista de números primos nunca acaba.",
			"Diz a tradição que ele falou a um rei: \"não há estrada real para a geometria\"."],
		"fala": "Sou Euclides. Tudo começa com axiomas e termina com provas. Vamos ver sua lógica!",
		"fala_vitoria": "Seus argumentos ainda precisam de mais axiomas!",
		"fala_derrota": "Q.E.D.! Está demonstrado: você é muito bom.",
		"frase": "Não há estrada real para a geometria.",
	},
	"arquimedes": {
		"nome": "Arquimedes de Siracusa", "curto": "Arquimedes", "datas": "c. 287 – 212 a.C.", "lugar": "Siracusa, Sicília",
		"tipo": "geometria", "nivel": 4, "sala": "grecia", "fundo": "grecia", "chefe": false,
		"golpes": [["Eureka!", 44], ["Alavanca Gigante", 48]],
		"gerador": "arquimedes", "ensina": "eureka", "premio": "pao_de_queijo",
		"bio": "Mostrou que π fica entre 3 10/71 e 3 1/7 usando polígonos de 96 lados. Estudou alavancas, áreas e volumes. Conta-se que gritou \"Eureka!\" na banheira ao descobrir como testar se a coroa do rei Hierão II era de ouro puro.",
		"fatos": ["22/7 (cerca de 3,14) é chamado de aproximação de Arquimedes para π.",
			"Um objeto mergulhado na água desloca um volume de água igual ao seu próprio volume.",
			"A ele é atribuída a frase: \"dê-me uma alavanca e um ponto de apoio e moverei o mundo\"."],
		"fala": "Eureka! Sou Arquimedes. Círculos, alavancas e banheiras: mostre o que sabe!",
		"fala_vitoria": "Faltou um ponto de apoio no seu raciocínio!",
		"fala_derrota": "Eureka! Encontrei um grande matemático: você!",
		"frase": "Eureka!",
	},
	"hipatia": {
		"nome": "Hipátia de Alexandria", "curto": "Hipátia", "datas": "c. 355 – 415", "lugar": "Alexandria, Egito Romano",
		"tipo": "algebra", "nivel": 5, "sala": "alexandria", "fundo": "alexandria", "chefe": false,
		"golpes": [["Cônica Brilhante", 46], ["Astrolábio Celeste", 50]],
		"gerador": "hipatia", "ensina": "conica_de_hipatia", "premio": "regua",
		"bio": "Matemática, astrônoma e filósofa, filha de Teon de Alexandria. É lembrada como a primeira mulher a deixar uma marca importante na matemática. Ensinava e escreveu comentários sobre a Aritmética de Diofanto e as Cônicas de Apolônio, explicando ideias difíceis para seus alunos.",
		"fatos": ["Elipse, parábola e hipérbole são as cônicas: aparecem ao cortar um cone.",
			"Ela também estudava astronomia e instrumentos como o astrolábio.",
			"A Aritmética de Diofanto trata de equações com números inteiros."],
		"fala": "Sou Hipátia. Equações são como estrelas: basta observar com atenção. Pronto?",
		"fala_vitoria": "Continue estudando: o céu das equações é imenso!",
		"fala_derrota": "Excelente! Você explicaria Diofanto melhor que muitos alunos meus.",
		"frase": "Vamos estudar as cônicas!",
	},
	"brahmagupta": {
		"nome": "Brahmagupta", "curto": "Brahmagupta", "datas": "598 – c. 668", "lugar": "Bhillamala, Índia",
		"tipo": "aritmetica", "nivel": 6, "sala": "bagda", "fundo": "bagda", "chefe": false,
		"golpes": [["Dívida Negativa", 48], ["Poder do Zero", 52]],
		"gerador": "brahmagupta", "ensina": "regra_do_zero", "premio": "cafe",
		"bio": "Em 628 escreveu o Brahmasphutasiddhanta, um dos primeiros textos a dar regras para fazer contas com o zero e com números negativos. Ele chamava os negativos de \"dívidas\" e os positivos de \"fortunas\". Seus livros foram traduzidos em Bagdá.",
		"fatos": ["Para ele, um número menos ele mesmo dá zero.",
			"Dívida vezes dívida dá fortuna: (−2) × (−3) = 6.",
			"Também criou uma fórmula para a área de quadriláteros inscritos num círculo."],
		"fala": "Sou Brahmagupta. Dívidas, fortunas e o poderoso zero! Sabe fazer contas com eles?",
		"fala_vitoria": "Você ficou devendo pontos... uma dívida!",
		"fala_derrota": "Uma fortuna de acertos! Muito bem.",
		"frase": "Zero menos zero é zero.",
	},
	"alkhwarizmi": {
		"nome": "Al-Khwarizmi", "curto": "Al-Khwarizmi", "datas": "c. 780 – 850", "lugar": "Bagdá, Casa da Sabedoria",
		"tipo": "algebra", "nivel": 7, "sala": "bagda", "fundo": "bagda", "chefe": false,
		"golpes": [["Al-Jabr", 52], ["Algoritmo Ancestral", 56]],
		"gerador": "alkhwarizmi", "ensina": "al_jabr", "premio": "pao_de_queijo",
		"bio": "Trabalhou na Casa da Sabedoria, em Bagdá. Seu livro sobre \"al-jabr\" (por volta de 820) deu origem à palavra \"álgebra\", e seu nome em latim, Algoritmi, virou \"algoritmo\". Ajudou a espalhar os algarismos indo-arábicos que usamos até hoje.",
		"fatos": ["\"Al-jabr\" quer dizer restauração: passar um termo para o outro lado da equação.",
			"Um exemplo famoso do livro dele é x² + 10x = 39, cuja solução positiva é x = 3.",
			"O livro foi traduzido para o latim em 1145 e usado por séculos na Europa."],
		"fala": "Sou Al-Khwarizmi. Restaure e equilibre: isso é al-jabr! Vamos resolver equações?",
		"fala_vitoria": "Sua equação ficou desequilibrada desta vez!",
		"fala_derrota": "Equilíbrio perfeito! Você domina o al-jabr.",
		"frase": "Restaurar e equilibrar!",
	},
	"fibonacci": {
		"nome": "Leonardo Fibonacci", "curto": "Fibonacci", "datas": "c. 1170 – 1250", "lugar": "Pisa, Itália",
		"tipo": "logica", "nivel": 8, "sala": "pisa", "fundo": "pisa", "chefe": false,
		"golpes": [["Coelhos Infinitos", 54], ["Espiral Dourada", 58]],
		"gerador": "fibonacci", "ensina": "espiral_de_fibonacci", "premio": "suco",
		"bio": "No livro Liber Abaci (1202) apresentou à Europa os algarismos indo-arábicos (de 0 a 9) e o famoso problema dos coelhos. A resposta é a sequência 1, 1, 2, 3, 5, 8, 13... em que cada número é a soma dos dois anteriores.",
		"fatos": ["O nome \"sequência de Fibonacci\" só foi dado no século XIX.",
			"Girassóis e conchas mostram espirais ligadas a essa sequência.",
			"Ele aprendeu os números indo-arábicos viajando pelo norte da África."],
		"fala": "Sou Fibonacci! Meus coelhos não param de se multiplicar. Consegue contar todos?",
		"fala_vitoria": "1, 1, 2, 3... você perdeu a conta!",
		"fala_derrota": "Bravissimo! Você é o próximo número da sequência dos gênios.",
		"frase": "1, 1, 2, 3, 5, 8...",
	},
	"ada": {
		"nome": "Ada Lovelace", "curto": "Ada", "datas": "1815 – 1852", "lugar": "Londres, Inglaterra",
		"tipo": "logica", "nivel": 9, "sala": "seculo19", "fundo": "londres", "chefe": false,
		"golpes": [["Nota G", 56], ["Cartão Perfurado", 60]],
		"gerador": "ada", "ensina": "nota_g", "premio": "regua",
		"bio": "Em 1843 publicou notas sobre a Máquina Analítica de Charles Babbage. Na \"Nota G\" descreveu passo a passo como a máquina poderia calcular os números de Bernoulli — por isso muitos a consideram a primeira programadora. Ela imaginou máquinas criando até música.",
		"fatos": ["A Máquina Analítica usaria cartões perfurados, como os teares de Jacquard.",
			"Ada escreveu que a máquina \"tece padrões algébricos como o tear tece flores e folhas\".",
			"A linguagem de programação Ada recebeu esse nome em sua homenagem."],
		"fala": "Sou Ada Lovelace. Algoritmos são receitas para máquinas pensarem. Vamos programar?",
		"fala_vitoria": "Seu programa travou! Revise o algoritmo.",
		"fala_derrota": "Que algoritmo elegante! Babbage ficaria orgulhoso.",
		"frase": "A máquina tece padrões algébricos.",
	},
	"gauss": {
		"nome": "Carl Friedrich Gauss", "curto": "Gauss", "datas": "1777 – 1855", "lugar": "Göttingen, Alemanha",
		"tipo": "aritmetica", "nivel": 10, "sala": "seculo19", "fundo": "observatorio", "chefe": true,
		"golpes": [["Soma Relâmpago", 60], ["Curva Normal", 66]],
		"gerador": "gauss", "ensina": "soma_de_gauss", "premio": "pao_de_queijo",
		"bio": "Chamado de \"Príncipe da Matemática\". Aos 19 anos mostrou como construir um polígono regular de 17 lados com régua e compasso. Em 1801 publicou as Disquisitiones Arithmeticae. Conta-se que, ainda criança, somou de 1 a 100 em segundos juntando pares que somam 101.",
		"fatos": ["1 + 2 + ... + 100 = 50 pares de 101 = 5050.",
			"Ele criou a notação de congruência, a base da aritmética do relógio (restos).",
			"Também dirigiu o observatório de Göttingen e estudou astronomia e magnetismo."],
		"fala": "Sou Gauss, o Príncipe da Matemática. Chegou até aqui? Então mostre do que é capaz!",
		"fala_vitoria": "Ainda falta muito para alcançar um príncipe!",
		"fala_derrota": "Extraordinário! Você é digno do título de gênio da matemática!",
		"frase": "A matemática é a rainha das ciências.",
	},
}

const AJUDA := [
	["Como jogar", "Você encontrou uma Máquina do Tempo no porão da escola! Clique na máquina para viajar por épocas diferentes e desafiar os grandes matemáticos da história."],
	["Andar", "Clique no chão para andar (ou use as setas / WASD). Clique em um matemático para conversar e duelar."],
	["Duelos", "É como uma batalha de monstrinhos: escolha um golpe, resolva a conta e cause dano. Se errar, o golpe falha! No turno do matemático, acerte a conta de defesa para levar bem menos dano."],
	["Tipos", "Álgebra vence Geometria, Geometria vence Aritmética, Aritmética vence Lógica e Lógica vence Álgebra. Golpe do tipo certo causa dano em dobro!"],
	["Evoluir", "Vencer dá experiência, sobe seu nível e ensina o golpe especial do matemático. Cada vitória também desbloqueia uma carta no seu Álbum."],
	["Combo e Golpe do Tempo", "Acertos seguidos fazem COMBO e aumentam o dano. Cada acerto também enche a barra TEMPO ⚡: cheia, aparece o GOLPE DO TEMPO (tecla G), uma rajada de 3 contas que causa muito dano!"],
	["Dica", "Travou numa conta? Use o botão Dica (tecla H) para ver 4 alternativas. Responda rápido para dar ACERTO CRÍTICO. Prefere sem pressa? Desligue o cronômetro nas opções."],
	["Moedas e loja", "Ganhe moedas vencendo duelos, acertando a pergunta bônus, no Desafio Relâmpago (computador do laboratório) e descobrindo objetos. Gaste na Loja do Tempo: itens e roupas novas!"],
	["Explore", "Clique nos objetos das salas: alguns têm segredos (tente a banheira do Arquimedes e a coelheira do Fibonacci!). Veja suas Conquistas no troféu da barra de baixo."],
]


# =====================================================================
#  DIVERSÃO: falas na batalha, perguntas bônus, objetos, conquistas, loja
# =====================================================================

## Falas genéricas dos matemáticos durante o duelo.
const REACOES := {
	"apanhou": ["Ai! Essa doeu!", "Hmm, nada mal!", "Bom cálculo!", "Ei! Calma aí!"],
	"critico": ["Que rapidez!", "Impossível!", "Como você fez isso tão rápido?!", "Uau!"],
	"errou": ["Errou! Confira de novo.", "Quase! Mas não.", "Hehe, faltou atenção!", "Conte nos dedos!"],
	"defendeu": ["Você bloqueou?!", "Boa defesa!", "Hmm, você é esperto.", "Não acredito!"],
	"acertou_voce": ["Toma essa!", "Essa você não esperava!", "Sinta o poder dos números!"],
	"pouca_vida": ["Ainda não acabou!", "Estou só aquecendo...", "Você é mais forte do que parece!"],
}

## Falas próprias de cada matemático (aparecem misturadas com as genéricas).
const PROVOCACOES := {
	"tales": ["Minha sombra é maior que a sua!", "Proporção é tudo!"],
	"pitagoras": ["Meus triângulos são invencíveis!", "Tudo é número, até a sua derrota!"],
	"euclides": ["Isso é um axioma: eu venço!", "Q.E.D.: está demonstrado!"],
	"arquimedes": ["Eureka! Achei seu ponto fraco!", "Me dê uma alavanca e eu te derrubo!"],
	"hipatia": ["As cônicas brilham por mim!", "Observe as estrelas... e perca!"],
	"brahmagupta": ["Seus pontos viraram dívida!", "Zero chance para você!"],
	"alkhwarizmi": ["Restaurar e equilibrar!", "Meu algoritmo é perfeito!"],
	"fibonacci": ["Meus coelhos vão te cercar!", "1, 1, 2, 3... você perde!"],
	"ada": ["Meu programa não tem bugs!", "A máquina calcula mais rápido!"],
	"gauss": ["Isso é elementar!", "Um príncipe não perde!"],
}

## Pergunta bônus depois de vencer: [pergunta, certa, errada, errada, errada]
const QUIZ := {
	"tales": ["O que Tales usou para medir a altura das pirâmides?", "A sombra", "Uma corda", "Uma escada", "Um balão"],
	"pitagoras": ["Qual é o teorema de Pitágoras?", "a² + b² = c²", "a + b = c", "a × b = c²", "a² − b² = c"],
	"euclides": ["Como se chama o famoso livro de Euclides?", "Os Elementos", "Liber Abaci", "O Livro dos Números", "A Geometria Mágica"],
	"arquimedes": ["O que Arquimedes gritou na banheira, segundo a lenda?", "Eureka!", "Bingo!", "Socorro!", "Pitágoras!"],
	"hipatia": ["Em que cidade Hipátia ensinava?", "Alexandria", "Roma", "Atenas", "Bagdá"],
	"brahmagupta": ["Brahmagupta criou regras para fazer contas com qual número?", "O zero", "O pi", "O infinito", "O sete"],
	"alkhwarizmi": ["Que palavra vem do NOME de Al-Khwarizmi?", "Algoritmo", "Geometria", "Calculadora", "Ábaco"],
	"fibonacci": ["Qual número vem depois em 1, 1, 2, 3, 5, 8...?", "13", "11", "12", "16"],
	"ada": ["Sobre qual máquina Ada Lovelace escreveu suas famosas notas?", "Máquina Analítica", "Máquina a vapor", "Telégrafo", "Calculadora de bolso"],
	"gauss": ["Quanto é 1 + 2 + 3 + ... + 100?", "5050", "5000", "4950", "10100"],
}

## Objetos clicáveis do mundo. "efeito" define a animação; "textos" um deles aparece no balão.
const INTERACOES := {
	"computador": {"efeito": "computador", "textos": ["O computador do laboratório tem jogos de matemática!"]},
	"bau": {"efeito": "guarda_roupa", "textos": ["Seu baú de roupas. Que tal trocar de visual?"]},
	"cama": {"efeito": "dormir", "textos": ["Zzz... Um cochilo rápido! Energia cheia."]},
	"estante_livros_u": {"efeito": "livro", "textos": []},
	"estante_livros_v": {"efeito": "livro", "textos": []},
	"estante_pergaminhos_u": {"efeito": "livro", "textos": ["A Biblioteca de Alexandria guardava dezenas de milhares de rolos de papiro."]},
	"estante_pergaminhos_v": {"efeito": "livro", "textos": ["Os rolos eram copiados à mão. Livros eram tesouros!"]},
	"banheira": {"efeito": "eureka", "textos": ["EUREKA! O volume de água que sobe é igual ao volume do que você mergulha!"]},
	"piramide": {"efeito": "balancar", "textos": ["Quando a sombra de uma vara é do tamanho da vara, a sombra da pirâmide também é do tamanho da pirâmide! (Tales)"]},
	"mesa_areia": {"efeito": "balancar", "textos": ["Conta-se que Arquimedes disse: \"Não perturbe meus círculos!\""]},
	"anfora": {"efeito": "balancar", "textos": ["Dentro da ânfora tem um bilhete: \"3, 4 e 5 formam um triângulo retângulo\"."]},
	"coluna": {"efeito": "balancar", "textos": ["Colunas gregas usam proporções para parecer perfeitas."]},
	"esfera_armilar": {"efeito": "girar", "textos": ["A esfera armilar mostra os círculos do céu. Hipátia estudava astronomia!"]},
	"mesa_abaco": {"efeito": "abaco", "textos": ["Um ábaco! Vamos fazer uma conta rápida?"]},
	"lanterna": {"efeito": "luz", "textos": ["Você acendeu a lanterna."]},
	"coelheira": {"efeito": "coelhos", "textos": ["Os coelhos de Fibonacci: 1, 1, 2, 3, 5... eles não param!"]},
	"girassol": {"efeito": "brilho", "textos": ["As sementes do girassol formam espirais. Contando, aparecem números de Fibonacci, como 34 e 55!"]},
	"maquina_analitica": {"efeito": "maquina", "textos": ["A máquina imprimiu um cartão: 01001111 01001001 = \"OI\" em binário!"]},
	"telescopio": {"efeito": "brilho", "textos": ["Em 1801, Gauss calculou onde o asteroide Ceres iria reaparecer no céu. E acertou!"]},
	"mesa_globo": {"efeito": "girar", "textos": ["A Terra gira uma volta a cada 24 horas: 360° ÷ 24 = 15° por hora!"]},
	"relogio": {"efeito": "balancar", "textos": ["Tic-tac! No relógio, 10 h + 5 h = 3 h. É a aritmética dos restos de Gauss!"]},
	"mesa_cha": {"efeito": "lanche", "textos": ["Chá com biscoitos! +10 de energia."]},
	"oliveira": {"efeito": "balancar", "textos": ["Na Grécia Antiga, a oliveira era uma árvore sagrada."]},
	"planta": {"efeito": "balancar", "textos": ["Uma planta muito bem cuidada."]},
	"vaso": {"efeito": "balancar", "textos": ["Que vaso bonito! Os desenhos têm simetria."]},
	"almofada": {"efeito": "balancar", "textos": ["Almofadas para estudar sentado no chão, como na Casa da Sabedoria."]},
	"lamparina": {"efeito": "luz", "textos": ["A lamparina de óleo ilumina a leitura dos pergaminhos."]},
	"mesa_leitura": {"efeito": "livro", "textos": []},
	"poltrona": {"efeito": "balancar", "textos": ["Uma poltrona confortável para pensar em problemas."]},
	"luminaria": {"efeito": "luz", "textos": ["Luz para estudar até tarde!"]},
}

const CURIOSIDADES_LIVRO := [
	"O símbolo = foi criado por Robert Recorde em 1557, porque \"nada é mais igual que duas retas paralelas\".",
	"O zero como número veio da Índia e chegou à Europa pelos árabes.",
	"Um googol é 1 seguido de 100 zeros!",
	"Os egípcios já usavam frações há mais de 3.500 anos.",
	"Os maias também tinham um símbolo para o zero.",
	"O símbolo π passou a ser usado para esse número no século XVIII.",
	"Os babilônios contavam em base 60. Por isso a hora tem 60 minutos!",
	"Um hexágono regular cabe perfeitamente com outros: as abelhas usam isso nos favos.",
	"Todo número par maior que 2 parece ser a soma de dois primos (Conjectura de Goldbach, ainda sem prova!).",
	"O número 1729 é famoso: é o menor que é soma de dois cubos de dois jeitos diferentes.",
]

const CONQUISTAS := {
	"primeira_vitoria": {"nome": "Primeira vitória", "desc": "Vença seu primeiro duelo.", "moedas": 10},
	"combo5": {"nome": "Em chamas!", "desc": "Faça um combo de 5 acertos seguidos.", "moedas": 15},
	"golpe_tempo": {"nome": "Senhor do Tempo", "desc": "Use o Golpe do Tempo.", "moedas": 15},
	"perfeito": {"nome": "Sem errar", "desc": "Vença um duelo sem errar nenhuma conta.", "moedas": 25},
	"grecia": {"nome": "Filósofo grego", "desc": "Vença os 4 matemáticos da Grécia Antiga.", "moedas": 20},
	"todos": {"nome": "Lenda da Matemática", "desc": "Vença os 10 matemáticos.", "moedas": 100},
	"coelhos": {"nome": "Coelhos infinitos", "desc": "Solte os coelhos de Fibonacci.", "moedas": 5},
	"eureka": {"nome": "Eureka!", "desc": "Descubra o segredo da banheira de Arquimedes.", "moedas": 5},
	"desafio20": {"nome": "Calculadora humana", "desc": "Faça 20 pontos no Desafio Relâmpago.", "moedas": 30},
	"estilo": {"nome": "Estiloso", "desc": "Compre uma roupa nova na loja.", "moedas": 10},
	"curioso": {"nome": "Curioso", "desc": "Descubra 12 objetos interativos.", "moedas": 20},
	"historiador": {"nome": "Historiador", "desc": "Acerte 5 perguntas bônus.", "moedas": 20},
}

const ROUPAS := {
	"classico": {"nome": "Clássico", "preco": 0, "desc": "Camiseta do infinito e cachecol vermelho."},
	"genio_azul": {"nome": "Gênio Azul", "preco": 40, "desc": "Azul, cachecol amarelo e tênis branco."},
	"ninja": {"nome": "Ninja dos Números", "preco": 60, "desc": "Todo de preto, cachecol vermelho."},
	"viajante": {"nome": "Viajante do Tempo", "preco": 80, "desc": "Com óculos de aviador e botas."},
	"cientista": {"nome": "Cientista", "preco": 90, "desc": "Jaleco, óculos e cachecol verde."},
	"realeza_pi": {"nome": "Realeza do π", "preco": 150, "desc": "Roupa roxa com coroa de ouro!"},
}

const PRECOS := {"suco": 8, "pao_de_queijo": 20, "regua": 15, "cafe": 18}
