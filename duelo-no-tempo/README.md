# Duelo no Tempo

Jogo em **Godot 4** e pixel art: um aluno encontra uma **máquina do tempo** e viaja por épocas diferentes para duelar com os grandes matemáticos da história. Para atacar e se defender, você **resolve contas**.

![Tela de título](docs/titulo.png)

## A história

Você é um aluno apaixonado por matemática. Um dia, no porão da escola, encontra uma máquina cheia de engrenagens e números brilhantes: uma Máquina do Tempo! Ao ligá-la, um portal se abre para o passado. Viaje por épocas diferentes, desafie os maiores matemáticos da história e prove que você é um gênio dos números.

## Como abrir e jogar

1. Instale o [Godot 4](https://godotengine.org/download) (testado no 4.7.2; funciona a partir do 4.3).
2. No Godot, clique em **Importar** e escolha o arquivo `duelo-no-tempo/project.godot`.
3. Aperte **F5** (ou o botão ▶) para jogar.

### Controles

| Onde | O que fazer |
|---|---|
| Laboratório e épocas | Clique no chão para andar (ou setas / WASD). Clique em um matemático para conversar e duelar. Clique na máquina do tempo para viajar. |
| Barra de baixo | Máquina do Tempo, Álbum de cartas, Mochila, Como jogar, Som. Digite no chat e aperte Enter para falar (balão). |
| Duelo | Escolha **LUTAR**, **MOCHILA**, **ANALISAR** ou **FUGIR** (mouse ou teclas 1 a 4). |
| Contas | Digite a resposta no teclado (Enter confirma, − para negativos) ou use o teclado na tela. No modo alternativas, aperte 1 a 4. **H** = Dica (mostra 4 opções). |
| Golpe do Tempo | Quando a barra TEMPO ⚡ enche, aperte **G** (ou o botão azul) no menu do duelo. |
| Objetos | Clique nos objetos das salas: muitos têm segredos e dão moedas na primeira vez. |

## Como funciona o duelo

É como uma batalha de monstrinhos, só que com matemática:

- **Seu turno:** escolha um golpe. Aparece uma conta; acertou, o golpe acerta. Respondeu rápido? **Acerto crítico!**
- **Turno do matemático:** ele ataca com uma conta do assunto dele. Acerte para **se defender** e levar só 25% do dano.
- **Errou?** O jogo mostra a resposta certa e a explicação, para você aprender.
- **Tipos:** Álgebra → vence Geometria → vence Aritmética → vence Lógica → vence Álgebra. Golpe do tipo certo causa dano em dobro (o botão mostra "×2!").
- **Evoluir:** vencer dá experiência, sobe de nível, ensina o golpe especial do matemático e libera a carta dele no **Álbum**, com a biografia e curiosidades.
- **Opções** (tela inicial): responder digitando ou com 4 alternativas, e ligar/desligar o cronômetro.

![Duelo contra Pitágoras](docs/batalha.png)
![Conta durante o duelo](docs/conta.png)

## Diversão extra

- **Combo:** acertos seguidos aumentam o dano (até +50%) e acendem uma aura de fogo no aluno.
- **Golpe do Tempo:** cada acerto enche a barra TEMPO ⚡. Cheia, libera uma rajada de 3 contas com o tempo desacelerado. Acertou as 3? EXPLOSÃO DO TEMPO!
- **Matemáticos falam durante a luta:** provocam, reclamam quando apanham e se surpreendem com acertos críticos.
- **Gauss tem segunda fase:** com metade da vida ele fica sério, ganha uma aura dourada e ataca mais forte.
- **Dica:** travou? A dica transforma a conta em 4 alternativas (mas sem acerto crítico).
- **Pergunta bônus** sobre o matemático no fim de cada vitória, valendo moedas.
- **Moedas do tempo:** ganhe em duelos, na pergunta bônus, no Desafio Relâmpago, no ábaco e descobrindo objetos.
- **Loja do Tempo e guarda-roupa:** compre lanches e itens, e 5 roupas novas para o aluno (Gênio Azul, Ninja dos Números, Viajante do Tempo, Cientista e Realeza do π com coroa).
- **Desafio Relâmpago:** no computador do laboratório, o máximo de contas em 60 segundos, com combo e recorde.
- **Objetos com segredos:** coelhos de Fibonacci que se multiplicam (1, 1, 2, 3, 5), a banheira do Eureka, a Máquina Analítica que imprime um cartão em binário, o telescópio do Gauss, o ábaco e muito mais.
- **Matemáticos passeiam** pela sala e se viram para você quando chega perto.
- **12 conquistas** para desbloquear (troféu na barra de baixo).

![Combo e fala do Pitágoras](docs/combo.png)
![Golpe do Tempo contra Gauss](docs/golpe_do_tempo.png)
![Gauss na segunda fase](docs/gauss_fase2.png)
![Coelhos de Fibonacci](docs/coelhos.png)
![Loja do Tempo](docs/loja.png)
![Desafio Relâmpago](docs/desafio.png)

## As épocas e os 10 matemáticos (versão de teste)

![O aluno e os 10 matemáticos](docs/personagens.png)

| Época (sala) | Matemático | Tipo | Contas que ele cobra |
|---|---|---|---|
| Grécia Antiga | Tales de Mileto (c. 624–546 a.C.) | Geometria | Proporções com sombras (altura da pirâmide) |
| Grécia Antiga | Pitágoras de Samos (c. 570–495 a.C.) | Geometria | Teorema de Pitágoras, quadrados |
| Grécia Antiga | Euclides de Alexandria (c. 300 a.C.) | Lógica | MDC, MMC, números primos |
| Grécia Antiga | Arquimedes de Siracusa (c. 287–212 a.C.) | Geometria | Círculos (π = 3), volume da coroa, alavancas |
| Alexandria (ano 400) | Hipátia de Alexandria (c. 355–415) | Álgebra | Sistemas e problemas de Diofanto |
| Casa da Sabedoria | Brahmagupta (598–c. 668) | Aritmética | Zero e números negativos ("dívidas e fortunas") |
| Casa da Sabedoria | Al-Khwarizmi (c. 780–850) | Álgebra | Equações (al-jabr), inclusive x² + 10x = 39 |
| Pisa Medieval (1202) | Leonardo Fibonacci (c. 1170–1250) | Lógica | Sequência de Fibonacci e o problema dos coelhos |
| Europa do Século XIX | Ada Lovelace (1815–1852) | Lógica | Números binários e algoritmos (laços) |
| Europa do Século XIX | Carl Friedrich Gauss (1777–1855) — **chefe final** | Aritmética | Soma 1 + 2 + … + n, restos, relógio |

As épocas vão sendo liberadas conforme você vence: Alexandria com 3 vitórias, Casa da Sabedoria com 5, Pisa com 7 e Século XIX com 8. Gauss só aceita o duelo depois que você vence os outros 9.

![Grécia Antiga](docs/grecia.png)
![Casa da Sabedoria](docs/bagda.png)

## O visual

- **Mundo (laboratório e épocas):** salas isométricas em pixel art no estilo dos hotéis em pixel (piso 64×32, paredes com papel de parede da época, móveis detalhados, balões de chat).
- **Personagens e duelos:** estilo inspirado no **Dead Cells**. Cada personagem é modelado em 3D (corpo, roupas, cabelo e o objeto que segura) e convertido em pixel art com 5 tons, luz quente e sombra fria, contorno de luz e olhos brilhando na cor do tipo. Os cenários de batalha também são modelados em 3D (templo grego, biblioteca, arcadas de Bagdá, torre de Pisa, Londres com névoa, observatório de Göttingen) e convertidos em pixel.
- Toda a arte, as fontes e os sons são **gerados por código** (pasta `ferramentas/`).

## Estrutura do projeto

```
duelo-no-tempo/
├── project.godot
├── cenas/          titulo.tscn, mundo.tscn, batalha.tscn
├── scripts/        jogo.gd (estado/salvar), mundo.gd, batalha.gd, problemas.gd (contas),
│                   dados.gd (matemáticos, golpes, itens), avatar.gd, som.gd, ...
├── dados/          salas.json, moveis.json, personagens.json (gerados)
├── assets/         personagens, móveis, salas, cenários de batalha, interface, fontes, sons (gerados)
├── ferramentas/    geradores em Python (arte 3D → pixel, salas, fonte, sons)
├── testes/         teste automático que joga o jogo e tira fotos de tela
└── docs/           imagens deste README
```

### Gerar a arte de novo (opcional)

Precisa de Python 3 com `numpy` e `Pillow`:

```bash
cd ferramentas
python3 gerar_arte.py
```

Também dá para gerar só uma parte: `python3 gerar_arte.py personagens moveis salas fundos ui fontes sons`.

### Teste automático (opcional)

Joga o título, a loja, objetos com segredos, duelos (com combo, Golpe do Tempo, pergunta bônus e a fase 2 do Gauss), uma derrota e o Desafio Relâmpago, gera 5.600 contas para conferir as respostas e tira fotos de tela:

```bash
godot --path . res://testes/teste.tscn -- /caminho/para/fotos
```

## Fontes históricas

Os textos das cartas foram conferidos em fontes como o [MacTutor History of Mathematics (Universidade de St Andrews)](https://mathshistory.st-andrews.ac.uk/) e a [Britannica](https://www.britannica.com/). Histórias que são lendas (a sombra da pirâmide de Tales, o "Eureka!" de Arquimedes, a soma de 1 a 100 de Gauss) aparecem no jogo com "conta-se que".
