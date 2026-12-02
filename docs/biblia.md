# 📖 Bíblia — Doki Doki Padaria!

> **Fonte da verdade do projeto.** Personagens, variáveis, flags, nós, cronologia e plano de falas.
> Se o roteiro (`.dlg`) contradizer esta bíblia, um dos dois está errado: corrija e registre no histórico (seção 19).
>
> Versão **1.7** · Fase 3 (prólogo e Ato 1) · Retomada de sessão: ler `docs/progresso.md` e este arquivo.

Legenda de status: ✅ escrito · 📝 planejado · ⚠️ decisão pendente de aprovação.

## Índice

0. [Logline e tom](#0-logline-e-tom)
1. [Visão geral e regras de ouro](#1-visão-geral-e-regras-de-ouro)
2. [Calendário](#2-calendário)
3. [Mundo: Vila Fermento](#3-mundo-vila-fermento)
4. [Elenco](#4-elenco)
5. [Sistemas de jogo](#5-sistemas-de-jogo)
6. [Dicionário de flags](#6-dicionário-de-flags)
7. [Formato `.dlg`](#7-formato-dlg)
8. [Fluxo geral e mapa de nós](#8-fluxo-geral-e-mapa-de-nós)
9. [Prólogo (dia 0)](#9-prólogo-dia-0)
10. [Ato 1 (dias 1–6)](#10-ato-1-dias-16)
11. [Arraiá da Doce Destino (dia 7)](#11-arraiá-da-doce-destino-dia-7)
12. [Rotas (Atos 2 e 3)](#12-rotas-atos-2-e-3)
13. [Reações do bilhete e extras](#13-reações-do-bilhete-e-extras)
14. [Os 7 finais](#14-os-7-finais)
15. [Plano de falas por arquivo](#15-plano-de-falas-por-arquivo)
16. [Plano de testes (validador e bots)](#16-plano-de-testes-validador-e-bots)
17. [Assets (ids)](#17-assets-ids)
18. [Decisões para aprovar](#18-decisões-para-aprovar)
19. [Histórico de versões](#19-histórico-de-versões)

---

## 0. Logline e tom

**Logline:** B3nny se muda pra Vila Fermento sem saber fritar um ovo e descobre que a padaria do bairro tem mais drama que a novela das seis.

**Tom:** comédia romântica brasileira, fofa e caótica. O riso vem das personalidades e das situações (fila de padaria, maquininha quebrada, festa junina, grupo do bairro), nunca de humilhar alguém. O coração da história é **família escolhida**: um rapaz sozinho numa cidade nova que, de bilhete em bilhete, vira parte de um bairro.

**Inspiração de formato:** Doki Doki Literature Club (caixa de texto, sprites com expressões, escolhas, minigame de palavras, final secreto que quebra a quarta parede). **Identidade própria:** nenhum personagem, texto, arte, música ou elemento de interface de DDLC. O final secreto é comédia, sem terror e sem temas sombrios.

---

## 1. Visão geral e regras de ouro

| Item | Definição |
|---|---|
| Título | Doki Doki Padaria! |
| Gênero | Visual novel / dating sim em pixel art |
| Plataforma | PC (Windows e Linux), mouse e teclado |
| Idioma | Português do Brasil |
| Motor | Godot 4.6+, GDScript tipado, sem plugins |
| Resolução | base 640×360, janela inicial 1280×720, opção de tela cheia |
| Escopo | 5 pretendentes · 7 finais · ≥ 5.000 falas · ~300 escolhas |
| Duração | prólogo + 21 dias · uma partida ≈ 1.400–1.500 falas (~1h30) |

### Regras de ouro (valem pra todo lote)

1. **Todo texto fica em `.dlg`** em `res://roteiro/`. Nada de fala dentro do código.
2. **≤ 140 caracteres visíveis por fala.** Quebre as longas em duas.
3. **Toda opção de escolha tem pelo menos um efeito** `{...}` (o validador acusa erro).
4. **Sem opção "certa" óbvia.** Misture tons: fofo, engraçado, sincero, cara de pau, nerd.
5. **≥ 10 callbacks por rota** (personagem lembrando escolha antiga). Lista na seção 12.
6. **Humor carinhoso:** nenhuma piada que rebaixe orientação sexual, idade, corpo ou altura.
7. **Todos os pretendentes e NPCs são adultos.** Romance leve: flerte, encontros, mãos dadas, no máximo um beijo nos finais. Sem conteúdo sexual.
8. **Tudo inventado:** músicas do Geraldo, jogos da Stef, novela da Cida, causos da Edi. Nada de letra real ou trecho de obra existente.
9. **Final 7 é seguro:** nenhum efeito destrutivo de verdade (não apaga arquivos, não fecha o jogo, não mexe no sistema). É tudo encenação.
10. **Esta bíblia é atualizada a cada lote** (flags novas, nós novos, mudanças de plano).

---

## 2. Calendário

Junho, ano não citado no jogo (as datas batem com um calendário em que 6 de junho cai num sábado).
Três datas reais da cultura brasileira dão o ritmo: **Dia dos Namorados (12/jun)**, **Santo Antônio, o santo casamenteiro (13/jun)** e **São João (24/jun)**.

| Dia | Data | Bloco | Evento principal | Bilhete |
|---|---|---|---|---|
| 0 | sáb 6/jun | Prólogo | Mudança; primeira ida à Doce Destino; convite pro bilhete | — |
| 1 | dom 7/jun | Ato 1 | Pão de domingo; "bolacha ou biscoito?" | — |
| 2 | seg 8/jun | Ato 1 | Treta no balcão (Stef × Mel) | ✍️ #1 à noite |
| 3 | ter 9/jun | Ato 1 | O dia da farinha | reação #1 de manhã |
| 4 | qua 10/jun | Ato 1 | Pane na maquininha; último capítulo da novela | ✍️ #2 |
| 5 | qui 11/jun | Ato 1 | Preparativos do Arraiá; o espantalho | reação #2 |
| 6 | sex 12/jun | Ato 1 | Dia dos Namorados | ✍️ #3 |
| 7 | sáb 13/jun | Arraiá | Arraiá da Doce Destino (Santo Antônio): **a quadrilha trava a rota** | reação #3 na festa |
| 8 | dom 14/jun | Ato 2 | O dia seguinte ao Arraiá | — |
| 9 | seg 15/jun | Ato 2 | — | — |
| 10 | ter 16/jun | Ato 2 | — | ✍️ #4 |
| 11 | qua 17/jun | Ato 2 | ★1 da Mel | reação #4 |
| 12 | qui 18/jun | Ato 2 | ★1 das outras rotas | — |
| 13 | sex 19/jun | Ato 2 | — | ✍️ #5 |
| 14 | sáb 20/jun | Ato 2 | Encontro que fecha o Ato 2 | reação #5 |
| 15 | dom 21/jun | Ato 3 | Complicação da rota | — |
| 16 | seg 22/jun | Ato 3 | — | — |
| 17 | ter 23/jun | Ato 3 | ★2 | — |
| 18 | qua 24/jun | Ato 3 | São João: fogueira na praça (todas as rotas; muitas tentações) | — |
| 19 | qui 25/jun | Ato 3 | — | — |
| 20 | sex 26/jun | Ato 3 | **★3 Clímax** (ativa a flag do final bom) | — |
| 21 | sáb 27/jun | Ato 3 | **Festa de 40 anos da Doce Destino** → checagem do final | — |

O comando `@dia N` mostra a vinheta "Dia N · <dia da semana>, DD de junho" e faz autosave.

---

## 3. Mundo: Vila Fermento

Bairro fictício de uma cidade grande brasileira (não nomeada): ruas de paralelepípedo, casas geminadas, muito fio no poste, grupo de mensagens do bairro ("Vila Fermento Unida") e todo mundo se conhece. O centro de tudo é a **Panificadora Doce Destino**, aberta há 40 anos (completa 40 em 27/jun, dia 21).

### 3.1 Locais e fundos

Id do fundo = `<local>_<hora>` → arquivo `assets/fundos/<local>_<hora>.png`. Horas: `madrugada`, `manha`, `tarde`, `noite`.

| Local | Descrição visual | Fundos |
|---|---|---|
| Kitnet do B3nny (Rua do Fermento, 42) | caixas de mudança, colchão no chão, geladeira só com ketchup, janela pra rua | `casa_b3nny_manha`, `casa_b3nny_noite` |
| Rua do Fermento | rua principal, poste com fiação, vitrines da padaria e da floricultura lado a lado | `rua_manha`, `rua_tarde`, `rua_noite` |
| Doce Destino: salão | balcão de vidro com doces, caixa com TV pequena, foto antiga na parede, mesinhas | `padaria_manha`, `padaria_tarde`, `padaria_noite` |
| Doce Destino: balcão (close) | vitrine de doces da Mel, bandejas de sonho | `balcao_manha`, `balcao_tarde` |
| Doce Destino: caixa (close) | caixa registradora antiga, caderninho de fiado, TVzinha, rolo de macarrão pendurado | `caixa_manha`, `caixa_tarde` |
| Doce Destino: cozinha | forno de lastro, masseira, rádio velho, sacos de farinha | `cozinha_madrugada`, `cozinha_manha`, `cozinha_tarde` |
| Doce Destino: câmara fria | porta de inox, prateleiras, fumacinha gelada | `camara_fria_noite` |
| Doce Destino: quintal dos fundos (Arraiá) | bandeirinhas, barracas, fogueira cenográfica | `arraia_noite` |
| Pixel Point (lan house) | PCs antigos com luz colorida, pôsteres de jogos inventados, sofá remendado, o PC 07 | `lanhouse_tarde`, `lanhouse_noite` |
| Flores da Edi | baldes de flores, balcão de madeira, rádio de forró, vitrine virada pra padaria | `floricultura_manha`, `floricultura_tarde` |
| Praça da Vila Fermento | coreto, bancos, sorveteria, ponto de ônibus, sapataria fechada com placa "Aluga-se" | `praca_tarde`, `praca_noite` |
| Praça no São João | fogueira, quentão, barracas | `fogueira_noite` |
| Bar do Tião | karaokê das quintas, palquinho, luzinhas de Natal o ano inteiro | `bar_tiao_noite` |
| Forró do Galpão | salão de forró com sanfoneiro | `galpao_noite` |
| Casa da Dona Cida | sala com paninhos de crochê, TV de tubo, fotos do Seu Arlindo | `casa_cida_noite` |
| Quintal da Edi | horta, capuchinhas, varal, cadeira de fio | `quintal_edi_tarde` |
| Escola de Confeitaria Açúcar & Arte | bancadas, batedeiras (rota Mel) | `escola_tarde` |
| Feira de sábado | barracas de frutas e pastel | `feira_manha` |
| Centro Comunitário: Baile da Saudade | salão com bola espelhada (rota Cida) | `baile_noite` |
| Especiais | tela preta e branca | `preto`, `branco` |

### 3.2 Mapa do bairro (Ato 1)

Cena `MapaDoBairro`, arte `assets/ui/mapa_bairro.png`. Cinco pontos clicáveis:

| Ponto | Pretendente | Nó da tarde | Distância da Cida |
|---|---|---|---|
| Balcão | Mel | `diaNN_tarde_balcao` | dentro da padaria: ela **vê** tudo |
| Caixa | Dona Cida | `diaNN_tarde_caixa` | é ela |
| Cozinha | Geraldo | `diaNN_tarde_cozinha` | dentro da padaria: ela **ouve** pela porta |
| Pixel Point | Stef | `diaNN_tarde_lanhouse` | do outro lado da praça: ela **não vê**, mas o Seu Juvenal conta |
| Flores da Edi | Edilaine | `diaNN_tarde_floricultura` | ao lado, vitrine com vitrine: ela **vê** |

### 3.3 Objetos, tradições e mídia inventada

- **Bilhete no saquinho:** tradição criada pelo Seu Arlindo (marido da Cida, falecido há 5 anos). Todo saco de pão saía com um bilhetinho escrito à mão. A tradição morreu com ele. No prólogo, a Cida descobre que o B3nny "escreve" e pede pra ele ressuscitar o costume. É a justificativa do minigame.
- **A Teimosa:** a massa madre de 40 anos que o Arlindo começou. A Cida alimenta todo dia às 4h. Ninguém mais encosta.
- **O rolo de macarrão:** a Cida ameaça todo mundo com ele (só de brincadeira). Revelação no dia 6: foi o primeiro presente do Arlindo. Ela não carrega uma arma, carrega uma lembrança.
- **O caderninho de fiado:** a Cida anota todos os clientes desde a inauguração. No Final 6 (flagra) vira "caderninho de flagra".
- **O Solzinho:** muda de girassol que a Edi dá ao B3nny na primeira visita. Ele pode regar à noite (`muda_regada`).
- **O espantalho:** o B3nny constrói pro Arraiá e dá nome a ele no dia 5 (`nome_espantalho`).
- **Novela:** *A Herdeira do Engenho*, a novela das seis da Cida (vilã: Valquíria).
- **Jogos (Stef):** *Pancadaria Celestial* (luta), *Masmorra Infinita* (roguelike) e o protótipo dela, *Bolacha ou Biscoito: O Jogo* (as duas facções brigam pelo nome certo).
- **RPG de mesa (Seu Tadeu):** campanha *Lendas de Farinhópolis*.
- **Músicas do Geraldo (letras originais, escritas no roteiro):** "Sova, Coração", "Balada do Pão Francês", "Bolero da Massa Mole" e a grande, "Fermento no Coração".
- **Torneio (rota Stef):** Copa Pixel Point de Pancadaria, em duplas, no dia 20.
- **Grupo do bairro:** "Vila Fermento Unida" (a Cida manda áudio de dois minutos com o celular de cabeça pra baixo).

---

## 4. Elenco

Formato de cada ficha: quem é, voz (com falas de exemplo originais), gostos, arco, visual, cor da plaquinha, tom do blip de voz (multiplicador de *pitch*) e expressões (ids usados no `.dlg` e nos nomes de arquivo).

### 4.1 B3nny (protagonista, 24)

- **Nome:** "B3nny. Sim, com 3. Erro do cartório que a minha mãe achou moderno."
- **Trabalho:** redator freelancer de descrição de produto pra lojas online, de casa. "Sabe 'chinelo confortável, ideal para o verão'? Fui eu." É por isso que a Cida acha que ele "escreve".
- **Situação:** acabou de se mudar pra Rua do Fermento, 42, saindo da casa da mãe (Dona Rosângela, que liga toda noite: "Já comeu, filho?").
- **Personalidade:** coração enorme, zero noção, não sabe fritar um ovo, humor autodepreciativo.
- **Voz:** narra em 1ª pessoa (linhas `>`); fala com o id `b3nny`. **Tique:** descreve pessoas e coisas como anúncio de produto.
- **Visual:** sem sprite (é o ponto de vista do jogador); aparece só nas CGs. Cabelo bagunçado, moletom com estampa de jogo inventado.
- **Romance:** pode namorar qualquer pretendente; o jogo não transforma isso em tema ("Eu nunca fui de rótulo. Sou de recheio.").
- **Plaquinha:** azul `#5B7FD1` · **blip:** 1,10

Exemplos de voz:
```
> Minha geladeira tem um ketchup e um eco.
> Dona Cida: modelo clássico, acabamento em avental floral. Resistente a impacto. Não acompanha paciência.
b3nny: Eu sei cozinhar, juro. Miojo conta?
> Nota mental: nunca furar fila numa padaria onde a dona tem um rolo de macarrão.
```

### 4.2 Mel — "a menina da padaria" (21)

- **Quem é:** atendente do balcão da Doce Destino há 3 anos; estuda confeitaria à noite na Escola Açúcar & Arte. Mora com a mãe. Aprendeu a confeitar com a Vó Zezé (falecida), dona do lendário bolo de morango.
- **Personalidade:** fofa, gentil, perfeccionista, fica vermelha fácil. Escreve o nome dos clientes nos bolos e sempre erra a grafia.
- **Voz:** diminutivos ("um pãozinho rapidinho?", "só um minutinho!"); gagueja quando recebe elogio.
- **Gosta:** sinceridade, gentileza, morango. **Odeia:** grosseria, quem fura fila.
- **Arco:** sonha abrir a própria confeitaria, *Sonhos da Mel* (a especialidade é o sonho, o doce), mas tem medo de decepcionar a Dona Cida, que deu a ela o primeiro emprego e a trata como neta. Aprende a acreditar no próprio sonho e a conversar com a Cida olhando no olho.
- **Segredo:** o *Caderno de Sonhos* (desenhos da loja, receitas da vó e, na rota dela, os bilhetes do B3nny colados nas páginas).
- **Visual (arte do dono do projeto):** cabelo castanho-avermelhado comprido e ondulado, com um coque bagunçado no alto e presilha rosa; olhos castanhos grandes; bochechas sempre rosadas; camisa polo creme de manga curta com gola marrom e um pãozinho bordado no peito; avental marrom com bolso; saia pregueada marrom-escura; meias 7/8 brancas com duas listras marrons; tênis branco com estampa de pãozinho. **Pose:** mãos pra trás, inclinada pra frente com a cabeça de lado, sorrindo ("Bom diiia!").
- **Plaquinha:** rosa-morango `#F06C8F` · **blip:** 1,35 (agudo e rápido)
- **Expressões:** `neutra`, `feliz`, `corada`, `triste`, `surpresa`, `determinada` · lista completa (com as poses) na seção 17
- **Final:** 1, *Sonho de Padaria* (flag `mel_acreditou_no_sonho`)

```
mel [feliz]: Bom diiia! Vai um pãozinho quentinho? Acabou de sair, ó!
mel [corada]: B-bonita? Eu? N-não, é o vapor do forno que deixa o rosto assim...
mel [determinada]: Um dia vai ter uma plaquinha rosa escrito "Sonhos da Mel". Um dia.
```

### 4.3 Dona Cida — "a senhora da padaria" (68)

- **Quem é:** Aparecida Moreira, a Dona Cida. Abriu a Doce Destino há 40 anos com o marido, Seu Arlindo (falecido há 5 anos). Um filho, Marcinho (42), mora em Curitiba e "só liga no Natal".
- **Personalidade:** ranzinza, ciumenta e possessiva com "os clientes dela", principalmente o B3nny ("o menino do 42"). Vê tudo do caixa. Por trás disso: solidão e medo de ser esquecida.
- **Voz:** "Ô, criatura!", "No meu tempo...", reclama de tudo, ameaça com o rolo de macarrão (só de brincadeira: ela nunca bate em ninguém, o rolo é o "cetro" dela).
- **Gosta:** pontualidade, elogio ao pão francês dela, novela. **Odeia:** ver o B3nny dando atenção pra outra pessoa.
- **Mecânica exclusiva:** o Ciúmetro (5.3).
- **Arco:** aprender que amor não é posse. Na rota dela, divide a Teimosa com o bairro inteiro.
- **Tom do romance:** carinho, novela no sofá, baile, mãos dadas, beijo na testa no final. A graça vem da personalidade dela (dramática, novelesca, mandona), **nunca de piada sobre idade**.
- **Visual (arte do dono do projeto):** cabelo grisalho-lilás preso num coque; óculos retangulares de aro marrom; brinquinho dourado; rugas de quem já viu de tudo; casaco de tricô roxo aberto com bolsos; blusa rosa; saia longa roxo-escura; chinelo. O rolo de macarrão fica no caixa (não aparece no sprite). **Pose:** mãos na cintura, cara fechada e olhar de lado (de olho em tudo).
- **Plaquinha:** lilás `#9B6BC2` · **blip:** 0,85
- **Expressões:** `neutra`, `brava`, `ciumenta` (olhar de canto), `rindo`, `emocionada`, `desconfiada` · lista completa (com as poses) na seção 17
- **Final:** 2, *Massa Madre* (flag `cida_aprendeu_a_confiar` e ciúme < 50)

```
cida [brava]: Ô, criatura! Isso é hora? O pão francês não espera ninguém!
cida [ciumenta]: Hum. Conversando muito com a florista, né? Eu vejo tudo daqui do caixa.
cida [emocionada]: No meu tempo... no meu tempo eu tinha com quem dançar.
```

### 4.4 Geraldo (31)

- **Quem é:** padeiro-chefe da Doce Destino há 9 anos. Acorda às 4h. Sova a massa cantando músicas que ele mesmo inventa. Canta no karaokê do Bar do Tião toda quinta.
- **Personalidade:** gay, gentil, engraçado, romântico incurável, drama de novela, muito carinho.
- **Voz:** trocadilhos de padaria ("você é o fermento do meu dia", "tô sovando sentimentos", "isso é muita areia pro meu caminhão de farinha"), "meu bem", "meu fermento", desmaios dramáticos ("É O FIM!").
- **Gosta:** humor, gestos românticos, karaokê, pão de queijo (receita da mãe, Dona Nice, com o queijo da Tia Nena). **Odeia:** frieza, deboche com o sentimento dos outros.
- **Arco:** namorou dois anos escondido com o Renan, que tinha vergonha de assumir. Quer ser escolhido de verdade, em público.
- **Regra de escrita:** o humor dele vem da personalidade, nunca de piada sobre ser gay. A família apoia (Dona Nice é a fã número 1). O conflito da rota não é "sair do armário": é o medo de ser escondido de novo.
- **Visual (arte do dono do projeto, a partir de uma foto de referência):** pele morena, rosto redondo, cabelo preto curto com volume em cima, sobrancelhas grossas, barbinha rala no queixo; camiseta preta lisa e calça escura (o dólmã fica na cozinha). **Pose:** braços cruzados com cara de bravo, que desmancha na primeira gargalhada.
- **Plaquinha:** laranja-forno `#F0973C` · **blip:** 0,75 (grave e caloroso)
- **Expressões:** `neutro`, `gargalhada`, `apaixonado`, `choro` (choro de novela), `envergonhado`, `serio` · lista completa (com as poses) na seção 17
- **Final:** 3, *Fermento no Coração* (flag `assumiu_em_publico`)

```
geraldo [gargalhada]: Cliente novo! Fresquinho igual pão das seis!
geraldo [choro]: Ninguém me ama, B3nny. Só o forno. E o forno é QUENTE comigo.
geraldo [apaixonado]: ♪ Sova, sova, coração, que a massa sente a emoção... ♪
```

### 4.5 Stef (24)

- **Quem é:** programadora júnior ("eu programo sistema de boleto, ninguém me respeita"). Vive na lan house Pixel Point porque a internet de casa é péssima e porque ajuda o Seu Tadeu a manter os PCs vivos.
- **Personalidade:** nerd (games, anime, RPG de mesa), competitiva, sarcástica, 1,50 m, *pick me girl*: "eu não sou como as outras garotas". Vive se comparando com a Mel.
- **Voz:** gírias gamer ("GG", "nerfaram meu café", "deu lag no meu cérebro", "isso é build de iniciante") e sarcasmo.
- **Gosta:** ser levada a sério, competir, papo nerd. **Odeia:** ser tratada como criança por ser baixinha, perder.
- **Segredo:** toma café preto sem açúcar pra parecer durona, mas odeia. Esconde sachês de açúcar mascavo dentro do gabinete do PC 07.
- **Arco:** perceber que não precisa diminuir outras mulheres pra ser especial e virar amiga da Mel (que, descobre-se, admira a Stef em segredo).
- **Regra de escrita:** o jogo satiriza a *atitude* "pick me" com carinho; a graça é a pose desmoronando, nunca humilhar a Stef. Ninguém do elenco faz piada com a altura dela; quando um NPC faz, o jogo trata como errado. Ela mesma pode brincar com isso nos termos dela (ex.: joga de paladina anã no RPG).
- **Visual (arte do dono do projeto):** cabelo roxo bem comprido e liso com presilha; olhos violeta; óculos retangulares de aro preto; camisa branca de manga curta com laço vermelho; saia pregueada azul-marinho; meias 7/8 escuras; mocassim; mochila preta; caderno com um gatinho na capa (onde ela anota as builds). Adulta, sem traços infantilizados. **Pose:** ajeitando os óculos com uma mão e abraçando o caderno com a outra.
- **Plaquinha:** ciano-neon `#2FC0D8` · **blip:** 1,50 (agudo, "digitado")
- **Expressões:** `neutra`, `convencida`, `irritada`, `empolgada`, `insegura`, `corada` · lista completa (com as poses) na seção 17
- **Final:** 4, *Player 2* (flag `stef_fez_as_pazes_com_mel`)

```
stef [convencida]: Café preto. Sem açúcar. Eu não sou como as outras garotas.
stef [irritada]: Nerfaram meu café. Tá mais fraco que o Wi-Fi daqui.
stef [insegura]: ...Você acha que alguém escolheria eu em vez da Mel? Pergunta hipotética. Pra um jogo.
```

### 4.6 Edilaine Santos (47)

- **Quem é:** dona da floricultura Flores da Edi, ao lado da padaria. Divorciada do Valdir ("vinte anos e nunca me deu uma flor, acredita? Eu, florista!"). Uma filha, Jéssica (25), que mora em Lisboa.
- **Personalidade:** amor de sobra. Chama todo mundo de "meu amor", distribui bolo de fubá e abraço, ri alto, conta causos da família (Tia Lurdinha, que casou com o moço do gás; Tio Zico, que dançava mal mas com alma).
- **Voz:** "Ai, meu amor...", "Senta aqui e me conta tudo", "Senhora tá no céu, meu amor!", gargalhadas ("HAHAHA, ai, ai!").
- **Gosta:** ser ouvida, gentileza, plantas, forró. **Odeia:** pressa, quem não dá bom-dia.
- **Arco:** dá amor pra todo mundo, mas não se acha digna de receber. Aprende a aceitar cuidado.
- **Visual (arte do dono do projeto):** pele negra, cabelo preto bem comprido e cacheado, argolas douradas grandes, regata branca, cinto marrom de fivela dourada, calça jeans larga, tênis branco. O avental de florista e a tesoura de poda ficam na loja. **Pose:** mãos na cintura, olhar confiante (o "vem cá, meu amor!" sai no sorriso).
- **Plaquinha:** verde-folha `#6DBF5A` · **blip:** 1,00
- **Expressões:** `neutra`, `sorriso`, `gargalhada`, `saudosa`, `emocionada`, `brava` · lista completa (com as poses) na seção 17
- **Final:** 5, *Recheio de Amor* (flag `edilaine_aceitou_cuidado`)

```
edilaine [sorriso]: Ai, meu amor, chegou bem na hora do bolo de fubá!
edilaine [gargalhada]: HAHAHA! Igualzinho minha tia Lurdinha, que casou com o moço do gás!
edilaine [saudosa]: Eu rego tudo que é planta, sabe? Mas ninguém rega a florista.
```

### 4.7 Personagens secundários

Todos adultos. Os que têm sprite vieram da arte do dono do projeto (`arte_fonte/npcs/`, convertida por `ferramentas/arte/converter_npcs.py`); sem arte, o placeholder resolve.

| id | Nome | Quem é | Onde aparece | Expressões | Cor |
|---|---|---|---|---|---|
| `juvenal` | Seu Juvenal (74) | cliente mais antigo, aposentado, a "rádio-fofoca" da vila, apresentador do Arraiá. "Não fui eu que te contei, hein!" Bigodão, casaco de lã e bengala | o jogo todo | `neutro`, `fofocando`, `rindo` | `#A68A64` |
| `farofa` | Farofa | gato laranja da padaria, dorme no saco de farinha. A Cida diz que odeia, mas dá sardinha escondido | manhãs, extras | `neutro`, `dormindo` | `#E0A040` |
| `mae` | Dona Rosângela | mãe do B3nny. Por telefone nas noites; com sprite (avental florido, mãos na cintura) pra quando aparecer em pessoa | noites; visita nas Fases 4–5 | `sorriso`, `brava` | `#C07090` |
| `tadeu` | Seu Tadeu (61) | dono da Pixel Point, mestre de RPG. Bigode, camisa polo listrada, braços cruzados | tardes da Stef, rota Stef | `neutro`, `empolgado` | `#7A8FA6` |
| `renan` | Renan (33) | ex do Geraldo; não é vilão, é covarde. Barba, camiseta preta de banda | rota Geraldo | `neutro`, `envergonhado` | `#8A8A8A` |
| `nice` | Dona Nice (voz) | mãe do Geraldo | rota Geraldo | — | `#D9A066` |
| `marcinho` | Marcinho (voz, 42) | filho da Cida | rota Cida | — | `#8A8A8A` |
| `jessica` | Jéssica (25, videochamada) | filha da Edi, em Lisboa. Aparece numa janelinha de vídeo, do ombro pra cima | rota Edilaine | `video` | `#8FBF7F` |
| `valdir` | Valdir (voz, 52) | ex-marido da Edi; só por áudio | rota Edilaine | — | `#8A8A8A` |
| `tiao` | Seu Tião | dono do bar do karaokê; canta junto. Cabelo grisalho preso, avental "Karaokê" | dia 5, rotas Geraldo e Mel | `neutro` | `#C46A3A` |
| `denis`, `doris` | Dênis e Dóris (28), os Irmãos Turbo | dupla rival do torneio; o raio da dupla na camiseta | rota Stef | Dênis: `neutro`, `convencido` · Dóris: `neutra`, `convencida` | `#C04040`, `#E0609A` |
| `turbo` | Irmãos Turbo (os dois juntos) | fala em coro, sem sprite | rota Stef | — | `#C04040` |
| `zepalha` | o espantalho (nome = `$nome_espantalho`) | construído pelo B3nny | dia 5, Arraiá, Final 6 | `neutro` | `#C8A040` |

Só mencionados: Seu Arlindo (marido falecido da Cida), Vó Zezé (avó falecida da Mel), Tia Nena (tia do Geraldo, faz queijo no interior), Tia Lurdinha e Tio Zico (causos da Edi).

Voz ainda não apresentada: usar o id real com nome exibido, ex.: `geraldo (Voz da cozinha): ...` (seção 7.3).

---

## 5. Sistemas de jogo

### 5.1 Variáveis do `GameState`

| Variável | Tipo | Início | Faixa | Quem mexe |
|---|---|---|---|---|
| `dia` | int | 0 | 0–21 | `@dia N` |
| `rota` | String | `""` | `""`, `mel`, `cida`, `geraldo`, `stef`, `edilaine`, `espantalho` | escolha da quadrilha (dia 7) |
| `mel`, `cida`, `geraldo`, `stef`, `edilaine` | int | 10 | 0–100, com *clamp* | efeitos (afeto, escondido do jogador) |
| `ciume` | int | 20 | 0–100, com *clamp* | efeitos (visível no Ciúmetro) |
| `flertes_fora` | int | 0 | 0+ | tentações aceitas nos Atos 2–3 |
| `pego_no_flagra` | bool | false | — | **automático:** vira `true` quando `flertes_fora >= 3` |
| `visitas_<id>` | int | 0 | 0–6 | **automático** no mapa |
| `visitou_<id>_dNN` | bool | false | — | **automático** no mapa (ex.: `visitou_mel_d03`) |
| `bilhete_vencedor` | String | `""` | ids | **automático** no fim do bilhete |
| `bilhetes_<id>` | int | 0 | 0–5 | **automático**: quantos bilhetes cada um "ganhou" |
| `pontual` | int | 0 | 0+ | manhãs em que chegou na hora |
| `trocadilhos` | int | 0 | 0+ | trocadilhos que o B3nny escolheu (o Geraldo conta) |
| `pressa` | int | 0 | 0+ | vezes que apressou a Edi |
| `tem_muda` | bool | false | — | ganhou o Solzinho (1ª visita à floricultura) |
| `muda_regada` | int | 0 | 0+ | noites em que regou o Solzinho |
| `nome_espantalho` | String | `"Zé Palha"` | — | escolha do dia 5 |
| `lado_bolacha` | String | `""` | `bolacha`, `biscoito`, `muro` | escolha do dia 1 |
| `defeito` | bool | false | — | Novo Jogo, quando o Final 7 está liberado |

Valores de **só leitura** vindos do sistema ou do save persistente (prefixo `p_`):

| Nome | Conteúdo |
|---|---|
| `usuario` | nome de usuário do sistema (`USERNAME` no Windows, `USER` no Linux); se vazio, `"jogador"` |
| `p_finais_bons` | quantos dos finais 1–5 já foram vistos |
| `p_ingredientes` | quantos ingredientes secretos já foram achados |
| `p_final7_visto` | se o Final 7 já foi visto |
| `p_partidas` | quantas partidas já foram iniciadas |
| `p_primeiro_final` | número do primeiro final visto (0 se nenhum) |

**Regra de leitura:** flag não definida vale `false`, número não definido vale `0`, texto não definido vale `""`. O executor injeta esses valores na `Expression` antes de avaliar.

### 5.2 Afeto

Escondido do jogador (sem números na tela). Começa em 10, vai de 0 a 100.

**Escala de efeitos:**

| Tamanho | Valor | Uso típico |
|---|---|---|
| pequeno | ±1 a ±2 | manhãs, noites, opções neutras |
| médio | ±3 a ±4 | tardes, cenas de rota, opção preferida |
| grande | ±5 a ±8 | ★1 e ★2, dança do Arraiá, traição de confiança |
| enorme | ±10 | ★3 (clímax) |

**Orçamento** (ganho máximo possível pra **um** pretendente, jogando perfeito):

| Bloco | Máximo | Como |
|---|---|---|
| Prólogo | +8 | cada pretendente aparece em ~5 escolhas |
| Manhãs do Ato 1 (6) | +12 | até +2 por manhã |
| Tardes do Ato 1 (até 6 visitas) | +42 | chegada +2 (`@efeito`), escolha A até +3, escolha B até +2 |
| Noites do Ato 1 (6) | +6 | atividade noturna +1 |
| Reações ao bilhete do Ato 1 (3) | +12 | vencedor +3 na chegada, escolha até +1 |
| Arraiá | +8 | barraca +3, dança +5 |
| Atos 2–3 (30 escolhas) | sobra | escolha certa +3/+4, neutra +1, errada −2/−3; ★1/★2 certa +8; ★3 certa +10 |

**Faixas-alvo** (o validador confere com os bots):

| Perfil | Antes da quadrilha | Fim do dia 14 | Fim do dia 21 |
|---|---|---|---|
| Bot apaixonado (perfeito) | 75–95 | 95–100 | 100 |
| Jogador focado (visita a pessoa 4 de 6 tardes, acerta ~60%) | 40–50 | 55–70 | 70–85 |
| Jogador espalhado (visita todo mundo um pouco) | 25–38 | — (espantalho) | — |

O afeto ≥ 70 é o teste "você prestou atenção". O portão de verdade de cada final bom é a flag do ★3.

**Valores finais do Ato 1 (rebalanceamento do lote 4).** As tabelas por dia da seção 10 mostram a intenção; os
números que valem são os dos `.dlg`, que seguem o orçamento acima:

- manhã: no máximo +2 por pretendente (o pão de coração do dia 6 vale +2; o resto da manhã do dia 6 dá no máximo +1 por pessoa);
- despertador (dias 1, 3 e 5): sem afeto, só `pontual` e ciúme;
- tarde: chegada +2, escolha A até +3, escolha B até +2;
- noite: "Antes de dormir" +1; "Quem eu conto pra minha mãe?" (d1) grava `contou_pra_mae` sem afeto; o grupo do bairro (d3) só mexe no ciúme e em `trocadilhos`; a roupa do espantalho (d5) +1;
- reação ao bilhete: chegada +3, escolha +1;
- prólogo: no máximo +8 por pretendente.

Medido pelo validador no fim do dia 6: bot apaixonado mel 87, cida 87, geraldo 88, stef 82, edilaine 80 (ciúme 0–24);
bot galinha 17–38 (ninguém chega a 40 antes do Arraiá); 1000 partidas aleatórias com média 23–29. Com a reação #3
(+4) e a barraca (+3), o apaixonado chega na quadrilha com 87–95.

### 5.3 Ciúme e Ciúmetro

- `ciume` vai de 0 a 100 e começa em **20** ("ela já nasceu desconfiada").
- **Ciúmetro** (⚠️ proposta): ícone no canto superior esquerdo a partir do dia 1, um rolo de macarrão que "esquenta": verde (0–39), amarelo (40–69), laranja (70–89), vermelho pulsando (90+). Pisca e treme quando o valor muda. Some durante CGs e menus. Apresentado no prólogo, no caixa ("> Sinto que tem um medidor invisível em cima da cabeça dela. E ele tá enchendo.").

**Sobe** (o B3nny flertando perto da padaria; ela vê tudo do caixa):

| Situação | Ciúme |
|---|---|
| Chegar na tarde do balcão (Mel) | +2 |
| Chegar na tarde da cozinha (Geraldo, ela ouve pela porta) | +1 |
| Chegar na tarde da floricultura (Edi, vitrine com vitrine) | +2 |
| Chegar na tarde da Pixel Point (Stef) | 0 (mas o Seu Juvenal pode fofocar na manhã seguinte: +3) |
| Opção de flerte perto da padaria (Ato 1) | +2 a +3 |
| Chegar atrasado | +2 |
| Bilhete vencido por outra pessoa (ela lê todos: vão nos saquinhos DELA) | +3 |
| Dançar a quadrilha com outra pessoa | +10 |
| Atos 2–3: flerte explícito com a rota perto da padaria | +2 |
| Atos 2–3: tentação aceita perto da padaria | +4 a +6 (rota Cida: +8) |

**Desce** (atenção pra ela):

| Situação | Ciúme |
|---|---|
| Chegar na tarde do caixa | −6 |
| Escolhas carinhosas no caixa | −2 a −5 |
| Chegar na hora | −3 |
| Elogiar o pão francês | −4 |
| Bilhete vencido por ela | −6 |
| Dançar a quadrilha com ela | −15 |
| "Válvulas" nos Atos 2–3 (cenas em que ela pede atenção) | −5 a −10 |

**Limiares:** 50 → cena de alerta (`extra_alerta_ciume_50`, uma vez) · 75 → segundo alerta (`extra_alerta_ciume_75`) · **≥ 90 no fim do dia 21 → Final 6 (flagra) em qualquer rota** · rota Cida exige **< 50**.

**Regras de design:**
- Toda rota tem **≥ 4 válvulas** de ciúme nos Atos 2–3, e pelo menos 2 delas têm uma opção boa pra rota **e** pra Cida ao mesmo tempo (ex.: "incluir a Dona Cida no encontro").
- Cenas de rota perto da padaria só sobem ciúme em flerte explícito, não em toda cena.
- Meta de validação: o bot apaixonado termina com ciúme **≤ 75** (≤ 35 na rota Cida). Se passar, rebalancear.

### 5.4 Flertes fora e "pego no flagra"

- Só contam a partir do dia 8 (rota travada). No Ato 1, flertar com todo mundo é livre (mas sobe o ciúme).
- **Tentação** = opção que aceita o flerte de alguém que não é a rota:
  `{flertes_fora += 1; <tentador> += 3; <rota> -= 2; ciume += N; tentacao_<tentador>_dNN = true}`
- Recusar com jeito: `{<rota> += 1}` (às vezes `<tentador> -= 1`).
- Cada rota tem **≥ 5 oportunidades** de tentação, de pelo menos 3 pretendentes diferentes, mais as reações de bilhete dos dias 11 e 14 quando o vencedor não é a rota.
- **A Cida não "tenta" nas outras rotas:** ela pede atenção (válvula). Dar atenção a ela baixa o ciúme e **não** conta como flerte fora.
- `pego_no_flagra` vira `true` sozinho quando `flertes_fora >= 3` (o `GameState` confere depois de cada efeito).
- **Aviso suave obrigatório:** em cada rota, entre os dias 15 e 19, uma fala `[se flertes_fora >= 2]` em que a pessoa da rota desconfia.

### 5.5 Mapa do bairro e visitas (Ato 1)

- `@mapa` abre a cena `MapaDoBairro`; o jogador escolhe 1 de 5 locais (tabela 3.2).
- Ao escolher, o motor faz `visitas_<id> += 1`, `visitou_<id>_dNN = true` e pula pra `diaNN_tarde_<local>`.
- ⚠️ Proposta: cada ponto mostra **0 a 3 coraçõezinhos** por faixa de afeto (0–24: nenhum · 25–39: 1 · 40–69: 2 · 70+: 3), pra o jogador perceber quem já pode chamar pra quadrilha (2 corações = ≥ 40). Nunca números.
- **Cada tarde funciona sozinha:** o jogador pode estar visitando aquela pessoa pela primeira vez. Linhas de "primeira visita" usam `[se visitas_x == 1]`; callbacks usam `[se flag]`.
- A tarde começa com `@efeito` de chegada (afeto +2 e o ciúme da tabela 5.3) e termina com `-> diaNN_noite`.

### 5.6 Minigame "Bilhete no Saquinho"

**Ficção:** o B3nny escreve à noite o bilhete que vai dentro dos saquinhos de pão do dia seguinte. Todo mundo da padaria lê. Quem mais se identificar reage.

**Quando:** noites dos dias 2, 4 e 6 (em casa, Ato 1) e 10 e 13 (dentro da rota). Reação na manhã seguinte: dias 3, 5, 7 (no Arraiá), 11 e 14.

**Como funciona:**
1. 8 rodadas. Em cada uma aparecem 4 palavras sorteadas de `data/palavras.json`; o jogador escolhe 1.
2. Cada palavra dá de 0 a 3 pontos a cada pretendente.
3. Cinco mini-sprites (chibis) ficam embaixo do papel e **pulam** quando a palavra dá ≥ 2 pontos pra eles (pulo duplo com 3).
4. Sorteio: as 4 palavras de uma rodada têm pelo menos 3 "donos" diferentes; nenhuma palavra se repete no mesmo bilhete; a semente do sorteio fica no save (o validador reproduz).
5. No fim, o bilhete pronto aparece num papel de pão e o botão "Colocar no saquinho" encerra.
6. **Vencedor:** maior soma. Empate: quem é a rota → maior afeto → ordem fixa `mel, cida, geraldo, stef, edilaine`.
7. O motor grava `bilhete_vencedor` e `bilhetes_<vencedor> += 1`.

**Reação** (`@reacao` chama `reacao_dNN_<vencedor>`):
- Chegada: vencedor `+3`. Uma escolha curta (+1/+2 ou mexe no ciúme).
- Regra da Cida: vencedor ≠ `cida` → `ciume += 3`; vencedor = `cida` → `ciume -= 6`.
- Dias 11 e 14: se o vencedor não for a rota, a reação vira **tentação** (uma das opções aceita o flerte). Se for a Cida, vira válvula.

**Formato de `data/palavras.json`:**
```json
{
  "versao": 1,
  "palavras": [
    {"texto": "morango", "pontos": {"mel": 3, "cida": 0, "geraldo": 1, "stef": 0, "edilaine": 1}},
    {"texto": "save", "pontos": {"mel": 0, "cida": 0, "geraldo": 0, "stef": 3, "edilaine": 0}}
  ]
}
```

**Banco planejado (85 palavras).** O "dono" ganha 3; afinidades secundárias levam 1–2 (definidas no lote do minigame).

| Dono | Palavras |
|---|---|
| Mel (13) | morango, sonho, glacê, lacinho, cupcake, chantilly, granulado, coragem, gentileza, docinho, confeitaria, vitrine, avental |
| Cida (13) | tradição, novela, pontualidade, pão francês, rolo de macarrão, caderninho, antigamente, respeito, crochê, freguesia, fiado, quarenta anos, bolero |
| Geraldo (13) | serenata, karaokê, fermento, refrão, paixão, drama, pão de queijo, madrugada, forno, microfone, trocadilho, aplauso, sovar |
| Stef (13) | save, GG, combo, chefão, pixel, respawn, código, d20, ranking, conquista, controle, lag, café preto |
| Edilaine (13) | abraço, girassol, forró, fubá, quintal, colo, cafuné, causo, bom-dia, regador, sanfona, raiz, primavera |
| Mistas (15) | domingo, risada, estrela, chuva, festa, coração, saudade, família, café, segredo, sincero, quentinho, lua, bandeirinha, fogueira |
| Piadas (5) | boleto, ketchup, chinelo, segunda-feira, Wi-Fi (quase ninguém pula; a Stef pula com Wi-Fi) |

Exemplos pedidos: "morango" agrada a Mel; "tradição", a Dona Cida; "serenata", o Geraldo; "save", a Stef; "abraço", a Edilaine.

### 5.7 Arraiá da Doce Destino (dia 7): trava a rota

- Na quadrilha, só aparece como opção quem tiver **afeto ≥ 40** (`* [se mel >= 40] ...`).
- Se ninguém tiver: `@se mel < 40 and cida < 40 and geraldo < 40 and stef < 40 and edilaine < 40 -> arraia_espantalho`.
- ⚠️ Proposta: a opção **"Dançar com o espantalho"** aparece sempre, como a última (piada e escolha consciente). Escolhê-la leva ao mesmo epílogo.
- Dançar com X: `{rota = "x"; x += 5; ciume += 10}`. Com a Cida: `{rota = "cida"; cida += 5; ciume -= 15}`.
- Espantalho: `{rota = "espantalho"}` → `arraia_espantalho` → epílogo curto (dias 8–21 em montagem) → Final 6 (sozinho).
- Antes da quadrilha: reação ao bilhete #3 e 3 rodadas de barracas (a última chance de chegar a 40).

### 5.8 Escolhas ★

- Cada rota tem três: **★1** (Ato 2, dia 11 ou 12), **★2** (Ato 3, dia 17) e **★3** (clímax, dia 20).
- ★1 e ★2: a opção certa dá a flag da estrela e +8; as erradas vão de −4 a +3, sem flag. As flags ★1/★2 mudam falas do clímax e do final (callbacks), mas **não** são exigidas pelo final.
- ★3: a opção certa dá a flag do final bom e +10. Sem ela, Final 6.
- O jogador não vê estrela nenhuma (sem spoiler); a música `decisao` toca e o jogo faz autosave antes.
- A certa nunca é a mais óbvia: muitas vezes a errada parece mais carinhosa (ex.: obedecer a Cida baixa o Ciúmetro, mas reforça a posse). Opções de cada ★ na seção 12.

### 5.9 Ingredientes secretos

- Um por rota, atrás de uma escolha opcional (uma opção "fora do caminho", nunca obrigatória).
- `@ingrediente <id>` grava no save persistente na hora (mesmo que a partida não termine), marca `achou_ingrediente_<id> = true` e mostra o aviso "Ingrediente secreto encontrado! (N/5)".
- A Galeria mostra os 5 espaços; os que faltam aparecem como charada.
- Regra de balanceamento: a opção do ingrediente dá +2 pra pessoa da rota e é a de maior afeto naquela escolha (assim o bot apaixonado acha o ingrediente e o validador prova que os 5 são alcançáveis).

| Rota | Ingrediente | Dia | Escolha opcional | Charada na Galeria |
|---|---|---|---|---|
| Mel | Raspas de limão-cravo da Vó Zezé | 13 | ler a receita manchada contra a luz da vitrine | "Uma avó escrevia com letra miúda." |
| Cida | Uma colher da Teimosa | 9 | pedir pra ir junto alimentar a Teimosa às 4h | "Quem acorda às quatro ganha um pedacinho da história." |
| Geraldo | Lasca do queijo meia-cura da Tia Nena | 13 | ajudar a contrabandear o queijo pra câmara fria sem a Cida ver | "Todo padeiro tem um segredo na câmara fria." |
| Stef | Sachês de açúcar mascavo do PC 07 | 10 | abrir o gabinete do PC mais velho da lan house | "Até a pessoa mais amarga esconde um doce." |
| Edilaine | Pétalas de capuchinha do quintal | 16 | ficar pra colher as capuchinhas antes da chuva | "Tem flor que se come. Mas só antes da chuva." |

**A Receita Secreta (Final 7): Pão da Família.** Farinha da Doce Destino, uma colher da Teimosa, queijo da Tia Nena, raspas de limão-cravo, açúcar mascavo e pétalas de capuchinha. Modo de preparo: "junte todo mundo".

### 5.10 Save e persistência

- **6 slots + autosave** (no `@dia`, ao abrir o mapa e antes de cada ★) **+ save persistente**.
- Arquivos: `user://saves/slot_1.json` … `slot_6.json`, `user://saves/auto.json`, miniaturas `slot_N.png`, `user://persistente.json`.
- **Slot:** versão, data/hora, tempo de jogo, dia, rota, nó atual + posição, pilha do `@chamar`, todas as variáveis e flags, música atual, palco (fundo e sprites), semente do sorteio.
- **Persistente:** finais vistos (e a ordem), variações do Final 6 vistas, ingredientes, CGs da galeria, falas lidas (ids), opções, partidas iniciadas, `final7_visto`.

```json
{
  "versao": 1,
  "finais_vistos": [3, 1],
  "final6_variacoes": ["sozinho"],
  "ingredientes": ["mel", "geraldo"],
  "galeria": ["final_3", "final_1"],
  "falas_lidas": {"prologo_inicio:1": true},
  "partidas": 4,
  "final7_visto": false,
  "opcoes": {"velocidade_texto": 40, "auto_segundos": 2.5, "vol_musica": 80, "vol_efeitos": 80, "vol_voz": 70, "tela_cheia": false, "pular_so_lido": true}
}
```

**Gatilho do Final 7:** ao clicar em Novo Jogo, se os finais 1–5 estão em `finais_vistos`, os 5 ingredientes foram achados e `final7_visto` é falso → a partida nasce com `defeito = true`. A primeira linha do prólogo desvia: `@se defeito -> final7_inicio`. Depois de visto, as próximas partidas voltam ao normal (com uma piscadinha da Cida no prólogo: `extra_pos_final7`).

### 5.11 Opções, controles e debug

- **Opções:** velocidade do texto (lento 20, normal 40, rápido 80 caracteres/s, ou instantâneo), tempo do Auto, volumes (música, efeitos, voz), tela cheia, pular só texto lido (padrão: ligado).
- **Controles:** clique, Espaço ou Enter avança · segurar Ctrl pula · roda do mouse pra cima abre o histórico · Esc abre o menu · ⚠️ proposta extra: H ou botão direito esconde a caixa de texto pra ver o fundo.
- **Debug (F1, só em build de debug):** editar dia, afetos, ciúme, `flertes_fora`, rota e flags; pular pra qualquer nó (com busca); atalhos "dar os 5 ingredientes" e "marcar finais 1–5 vistos" (pra testar o Final 7).

---

## 6. Dicionário de flags

Convenção: `snake_case`, sufixo `_dNN` quando a flag é de um dia específico. Flags de rota começam com o id da rota. Coluna "Citada em" = onde vira callback (planejado; atualizar a cada lote).

### 6.1 Prólogo (dia 0)

| Flag | Nasce em | Citada em |
|---|---|---|
| `queimou_ovo_d0` | tentou fritar um ovo e queimou | Mel d14 (aula de ovo frito), Final 6 |
| `comeu_ketchup_d0` | comeu ketchup de colher | noites (piada recorrente) |
| `saiu_com_fome_d0` | saiu direto pra caçar comida | prólogo (chega primeiro na fila) |
| `contou_verdade_mae_d0` | contou à mãe que não tinha comida | noites (a mãe manda marmita pelo correio, piada) |
| `mentiu_pra_mae_d0` | disse à mãe que fez omelete | noites (a mãe descobre) |
| `desligou_mae_d0` | fingiu que a ligação caiu | noite do dia 1 ("caiu de novo, filho?") |
| `deu_bom_dia_edi_d0` | respondeu o bom-dia da Edi | Edilaine d08 |
| `aceitou_flor_d0` | aceitou a florzinha da Edi | Edilaine d17 |
| `mentiu_alergia_d0` | disse que era alérgico a flor | Edilaine d17 ("você não era alérgico?") |
| `furou_fila_d0` | furou a fila | Mel d08, Cida d08, Final 6 (flagra) |
| `cedeu_vez_juvenal_d0` | deixou o Seu Juvenal passar na frente | Arraiá (Juvenal elogia no microfone) |
| `pediu_recomendacao_d0` | perguntou à Mel o que ela recomendava | dia 1 (o sonho), Mel d09 |
| `cantou_junto_d0` | cantou junto com o Geraldo | Geraldo d09 |
| `discutiu_games_d0` | papo nerd com a Stef | Stef d08 |
| `mentiu_cafe_d0` | disse que também tomava café sem açúcar | Stef d19 |
| `disse_escritor_d0` | se apresentou como "escritor" | Cida (passa a chamá-lo de "o escritor") |
| `elogiou_pao_frances_d0` | elogiou o pão francês | Cida d08, Mel d16, Final 2 |
| `bilhete_animado_d0` | aceitou o bilhete com empolgação | Cida d13 |
| `inseguro_d0` | "Eu? Eu escrevo sobre chinelo!" | reações do dia 3 (alguém diz que o bilhete ficou lindo) |

### 6.2 Ato 1 (dias 1–6)

Contadores e textos:

| Variável | Nasce em | Citada em |
|---|---|---|
| `pontual` | despertador dos dias 1, 3 e 5 | Cida d09 |
| `lado_bolacha` | manhã do dia 1 | Stef d10 (facções do jogo), Cida d14, Geraldo d14, Mel d14 |
| `trocadilhos` | toda opção de trocadilho | Geraldo d08 |
| `pressa` | apressar a Edi | Edilaine d12 |
| `tem_muda`, `muda_regada` | 1ª visita à floricultura; noites | Edilaine d17 (★2) |
| `classe_rpg` (`bardo`, `barbaro`, `clerigo`) | tarde da lan house, dia 3 | Stef d13 |
| `descricao_bolo` (`anuncio`, `abraco`, `honesta`) | tarde do balcão, dia 4 | Mel d09 |
| `nome_espantalho` | manhã do dia 5 | Arraiá, São João (d18) de todas as rotas, Final 6 |
| `roupa_espantalho` (id de quem emprestou a roupa) | noite do dia 5 | Arraiá |
| `resposta_rant` (`concordou`, `questionou`, `mudou`) | tarde da lan house, dia 5 | Stef d12 |
| `pao_coracao` (id) | manhã do dia 6 | d08 da rota escolhida, Cida d15 |
| `contou_pra_mae` (id) | noite do dia 1 ("Quem eu conto pra minha mãe?") | a mãe, na noite do dia 3 |

Flags:

| Flag | Nasce em | Citada em |
|---|---|---|
| `provou_sonho_d1` | manhã d1: comeu o último sonho | Mel d09 |
| `dividiu_sonho_stef_d1` | manhã d1: dividiu o sonho com a Stef | Stef d11 |
| `sonho_pra_cida_d1` | manhã d1: comprou o sonho pra Cida | Cida d15 |
| `nome_no_bolo_d1` | tarde balcão d1: a Mel escreveu "Benny" | Mel d09 |
| `viu_foto_arlindo` | tarde caixa d1 ou d3 | Cida d10 |
| `sovou_massa_d1` | tarde cozinha d1 | Geraldo d09 |
| `jogou_stef_d1` | tarde lan house d1 (perdeu feio) | Stef d09 |
| `ouviu_causo` | ouviu um causo da Edi até o fim | Edilaine d11 |
| `defendeu_mel_d2` | manhã d2 | Mel d10, Stef d11 |
| `riu_com_stef_d2` | manhã d2 | Mel d10, Stef d11 |
| `convite_karaoke_d2` | tarde cozinha d2 | Geraldo d10 |
| `viu_caderninho_d2` | tarde caixa d2 | Cida d13, Final 6 (flagra) |
| `patinho_de_borracha_d2` | tarde lan house d2 | Stef d10 |
| `falou_da_jessica_d2` | tarde floricultura d2 | Edilaine d11 |
| `carregou_farinha_d3` | manhã d3 (o vexame) | Geraldo d13 |
| `lembrou_cafe_sem_acucar` | manhã d3: levou café sem açúcar pra Stef | Stef d19, Final 4 |
| `viu_caderno_rosa_d3` | tarde balcão d3 | Mel d11 |
| `chorou_junto_d3` | tarde cozinha d3 | Geraldo d12 |
| `aprendeu_forro_d3` | tarde floricultura d3 | Edilaine d10 |
| `ajudou_stef_maquininha_d4` | manhã d4 | Stef d15 |
| `acalmou_cida_d4` | manhã d4 | Cida d15 |
| `consolou_mel_d4` | manhã d4 | Mel d15 |
| `cobriu_caixa_d4` | tarde caixa d4 | Cida d10, Mel d16 |
| `receita_nice_d4` | tarde cozinha d4 | Geraldo d15 |
| `jogo_da_stef_d4` | tarde lan house d4 | Stef d10 |
| `defendeu_edi_d4` | tarde floricultura d4 | Edilaine d13 |
| `mel_contou_sonho_d5` | tarde balcão d5 | Mel d11 |
| `foto_quadrilha_d5` | tarde caixa d5 | Cida d18 |
| `foi_karaoke_d5` | tarde cozinha d5 (Bar do Tião) | Geraldo d12 |
| `coroa_de_flores_d5` | tarde floricultura d5 | tarde floricultura d6, Arraiá, Edilaine d08 |
| `segredo_quadrilha` | manhã d6: "É segredo" pro Juvenal | Arraiá (o Juvenal quer anunciar o segredo no microfone) |
| `devolveu_rosa_d6` | manhã d6: devolveu a rosa pra Edi | tarde floricultura d6, rota Edilaine |

As visitas do Dia dos Namorados usam as flags automáticas `visitou_<id>_d06` (citadas no d14 de cada rota).

### 6.3 Arraiá (dia 7)

| Flag/var | Nasce em | Citada em |
|---|---|---|
| `roupa_arraia` (`xadrez`, `dente_pintado`, `espantalho`) | início do Arraiá | d08 de todas as rotas |
| `barraca_mel` … `barraca_edilaine` | barracas visitadas | d08 da rota |
| `arraia_chuva` (`protegeu`, `pulou_na_poca`, `correu`) | "Olha a chuva!" na dança | d18 (São João) de todas as rotas |

### 6.4 Rotas

| Tipo | Flags |
|---|---|
| ★ Mel | `mel_mostrou_caderno` (★1), `mel_crescer_nao_e_abandonar` (★2), **`mel_acreditou_no_sonho`** (★3) |
| ★ Cida | `cida_limite_com_carinho` (★1), `cida_nao_fica_sozinha` (★2), **`cida_aprendeu_a_confiar`** (★3) |
| ★ Geraldo | `geraldo_foi_ouvido` (★1), `geraldo_mao_na_praca` (★2), **`assumiu_em_publico`** (★3) |
| ★ Stef | `stef_especial_sem_comparar` (★1), `stef_mostrou_vulnerabilidade` (★2), **`stef_fez_as_pazes_com_mel`** (★3) |
| ★ Edilaine | `edilaine_foi_cuidada` (★1), `edilaine_ganhou_flor` (★2), **`edilaine_aceitou_cuidado`** (★3) |
| Ingredientes (da partida) | `achou_ingrediente_mel`, `_cida`, `_geraldo`, `_stef`, `_edilaine` (via `@ingrediente`) |
| Tentações | `tentacao_<tentador>_dNN` (ex.: `tentacao_stef_d10`) |
| Mel | `pediu_pra_mel_ficar` (★2 errada), `aula_ovo_d14`, `contou_segredo_da_mel_d16` (traição) |
| Cida | `cida_obedecido` (★1 errada), `cida_ligou_pro_filho` (★2), `caneca_cliente1` |
| Geraldo | `soltou_a_mao_d14`, `verso_geraldo` (texto, d19) |
| Stef | `stef_rivalidade` (★1 errada), `ensinou_mel_a_jogar`, `cafe_doce_d19` |
| Edilaine | `canja_d16` (texto: quem fez), `aniversario_surpresa_d19` |

### 6.5 Extras e sistema

| Flag | Uso |
|---|---|
| `viu_alerta_ciume_50`, `viu_alerta_ciume_75` | alertas do Ciúmetro já mostrados |
| `fofoca_1`, `fofoca_2`, `fofoca_3` | fofocas do Seu Juvenal já contadas |
| `defeito` | partida "com defeito" (Final 7) |

---

## 7. Formato `.dlg`

Todo o texto fica em arquivos `.dlg` em `res://roteiro/`. O motor tem o próprio interpretador (sem plugins). O parser é uma classe com `class_name` (sem depender de autoloads) pra ser reaproveitada pelo validador.

### 7.1 Sintaxe oficial (do pedido)

```
== dia03_tarde_floricultura
@bg floricultura_tarde
@musica tranquila
@mostrar edilaine sorriso centro
edilaine [sorriso]: Ai, meu amor, chegou bem na hora do bolo de fubá!
b3nny: Eu juro que não vim só pelo bolo.
> (Eu vim só pelo bolo.)
@se ciume >= 50 -> dia03_cida_aparece
? O que eu respondo?
* Vim pela companhia. {edilaine += 5} -> dia03_companhia
* Sendo sincero? Pelo bolo. {edilaine += 2; sincero_com_edi = true}
* [se stef >= 30] Você viu a Stef hoje? {edilaine -= 2} -> dia03_stef
edilaine [gargalhada]: Adoro gente sincera! Toma, leva um pedaço pra casa.
-> dia03_noite
```

- `== id` abre um nó (id único no projeto, com prefixo do bloco).
- `personagem [emoção]: texto` é fala; `> texto` é narração ou pensamento do B3nny.
- `@comando` controla o palco: `bg`, `musica`, `sfx`, `mostrar`, `esconder`, `tremer`, `flash`, `esperar`, `glitch`, `mapa`, `bilhete`, `final N`.
- `?` seguido de linhas `*` é uma escolha. `[se ...]` só mostra a opção se a condição for verdadeira, `{...}` aplica efeitos e `-> id` pula; opção sem `->` continua logo abaixo do bloco de escolha.
- `@se condição -> id` é desvio condicional; `-> id` sozinho é pulo.
- Condições usam a sintaxe de expressão do GDScript (`and`, `or`, `not`), avaliadas com a classe `Expression`.
- Cada fala recebe um ID (nó + posição), usado pelo "pular texto lido" e pelo histórico.

### 7.2 Extensões propostas ⚠️

Pequenas adições pra o roteiro de 5.000 falas ficar legível e com menos erro. Todas são opcionais pro roteirista e o validador entende todas.

| # | Extensão | Sintaxe | Por quê |
|---|---|---|---|
| E1 | Comentários e linhas vazias | `# anotação` | notas de roteiro; linhas vazias são ignoradas |
| E2 | **Sub-bloco de opção** | linhas com 4 espaços (ou tab) logo abaixo de um `*` | resposta de 1–3 falas sem criar nó (evita centenas de nós minúsculos). Depois do sub-bloco, segue abaixo da escolha. Sub-bloco não pode ter outra escolha dentro |
| E3 | Condição em qualquer linha | `[se furou_fila_d0] mel [brava]: Você furou a fila!` | callbacks de uma linha só |
| E4 | Nome exibido | `geraldo (Voz da cozinha) [neutro]: ...` | vozes fora de cena e "???" com o blip certo |
| E5 | Interpolação | `$usuario`, `$nome_espantalho` (`$$` = cifrão literal; "R$ 2,50" não interpola); vale no texto, nas perguntas, nas opções e no nome exibido | nome do jogador no Final 7, nome do espantalho |
| E6 | BBCode limitado | `[b]`, `[i]`, `[color=#hex]`, `[wave]`, `[shake]` | ênfase cômica; o limite de 140 conta só o texto visível |
| E7 | `@dia N` | `@dia 3` | vinheta do dia, `dia = N` e autosave |
| E8 | `@efeito {…}` | `@efeito {mel += 2; ciume += 2}` | efeito sem escolha (ex.: chegada numa tarde) |
| E9 | `@chamar id` / `@voltar` | — | sub-cena com retorno (reações, fofocas, alertas). Pilha salva no save |
| E10 | `@reacao` | — | atalho pra `@chamar reacao_dNN_<bilhete_vencedor>` |
| E11 | `@cg id` | `@cg final_1` | ilustração em tela cheia + desbloqueio na Galeria |
| E12 | `@ingrediente id` | `@ingrediente mel` | registra o ingrediente secreto no save persistente |
| E13 | Variação de final | `@final 6 flagra` | as duas versões do Final 6 |
| E14 | Nó sem queda | — | todo nó termina em `->`, `@final`, `@voltar` ou `@mapa`. Nada de "cair" no nó de baixo sem querer |

### 7.3 Tipos de linha

| Linha | Forma | Conta como |
|---|---|---|
| Nó | `== id` | — |
| Fala | `id: texto` · `id [emoção]: texto` · `id (Nome exibido) [emoção]: texto` | 1 fala |
| Narração | `> texto` | 1 fala |
| Comando | `@comando argumentos` | — |
| Desvio | `@se condição -> id` | — |
| Pulo | `-> id` | — |
| Pergunta | `? texto` (aparece na caixa enquanto as opções estão na tela) | abre 1 escolha |
| Opção | `* [se condição] texto {efeitos} -> id` (o `[se]` e o `->` são opcionais; o `{efeitos}` é obrigatório) | — |
| Sub-bloco | linhas indentadas abaixo de um `*` | as falas contam normalmente |
| Linha condicional | `[se condição] <qualquer linha acima>` | conta igual à linha sem condição |
| Comentário | `# texto` | — |

Mudança de emoção numa fala: se o personagem estiver no palco, o sprite troca de expressão; se não estiver, só aparece a plaquinha (não entra sozinho no palco).

### 7.4 Comandos

| Comando | Argumentos | Efeito | Exemplo |
|---|---|---|---|
| `@bg` | fundo [transição: `fade`, `corte`, `flash`] | troca o fundo (fade de 0,5 s) | `@bg floricultura_tarde` |
| `@musica` | nome [segundos de crossfade] ou `parar` | música com crossfade (1 s) | `@musica tranquila` |
| `@sfx` | nome | efeito sonoro | `@sfx sino_porta` |
| `@mostrar` | id emoção posição [entrada: `fade`, `pulo`, `desliza`, `nenhum`] | mostra ou atualiza sprite. Posições: `esquerda`, `centro`, `direita` e `close` (dobro do tamanho, rosto no meio, fica na frente) | `@mostrar edilaine sorriso centro` |
| `@esconder` | id ou `todos` | tira do palco | `@esconder todos` |
| `@tremer` | [força em px] [duração s] | treme a tela (4 px, 0,4 s) | `@tremer 6 0.5` |
| `@flash` | [cor] [duração s] | flash de tela (branco, 0,2 s) | `@flash branco` |
| `@esperar` | segundos | pausa sem esperar clique | `@esperar 1.5` |
| `@glitch` | [alvo] [força 1–3] [duração s]. Alvos: `tela`, `texto`, `nomes`, `menu`, `ciumetro`, `titulo` | efeitos de quarta parede | `@glitch nomes 2 3` |
| `@mapa` | [prefixo] | abre o mapa do bairro (só Ato 1); o local escolhido pula pra `<prefixo>_tarde_<local>` (prefixo padrão: `diaNN`) | `@mapa` |
| `@bilhete` | — | abre o minigame | `@bilhete` |
| `@final` | N [variação] | tela "Final N/7 — Nome", grava no persistente, créditos, volta ao menu. `@final 0 demo` encerra a demo do motor sem gravar nada | `@final 6 sozinho` |
| `@dia` | N | vinheta + autosave | `@dia 3` |
| `@efeito` | {efeitos} | aplica efeitos | `@efeito {cida += 2; ciume -= 6}` |
| `@chamar` | id | executa o nó e volta | `@chamar extra_fofoca_1` |
| `@voltar` | — | volta pra linha seguinte ao último `@chamar` | `@voltar` |
| `@reacao` | [prefixo] | chama `<prefixo>_<vencedor>` (prefixo padrão: `reacao_dNN`); se o nó não existe, segue sem reação e avisa | `@reacao` |
| `@cg` | id | CG em tela cheia; clique continua | `@cg final_1` |
| `@ingrediente` | id | ingrediente secreto encontrado | `@ingrediente stef` |

### 7.5 Efeitos e condições

- **Efeitos:** `{a += 2; b -= 1; flag = true; texto = "biscoito"}`. Operadores `=`, `+=`, `-=`. O valor pode ser número, `true`/`false`, texto entre aspas duplas ou expressão.
- Afetos e `ciume` sofrem *clamp* automático em 0–100. Mudar `flertes_fora` atualiza `pego_no_flagra`.
- **Condições:** expressão do GDScript com a classe `Expression`: `and`, `or`, `not`, `==`, `!=`, `<`, `<=`, `>`, `>=`, parênteses, textos entre aspas duplas. Ex.: `rota == "mel" and mel >= 70 and not pego_no_flagra`.
- Variável que não existe vale `false` / `0` / `""` (o executor junta os nomes usados na expressão e injeta os valores).

### 7.6 O que o validador cobra

**Erros** (o lote só passa com zero):
- sintaxe inválida (sempre com arquivo e linha);
- id de nó duplicado;
- `->`, `@se` ou `@chamar` pra nó inexistente;
- nó inalcançável (raízes: `prologo_inicio` e `demo_inicio`; `@mapa` liga um nó `diaNN_*` às 5 tardes do dia e `@reacao` liga às 5 reações do dia, deduzido pelo prefixo do nó);
- personagem ou emoção desconhecidos;
- opção sem efeito, ou bloco de escolha sem nenhuma opção;
- escolha dentro de sub-bloco;
- nó que termina sem `->`, `@final`, `@voltar` ou `@mapa`;
- condição ou efeito que a `Expression` não consegue interpretar;
- fala com mais de 140 caracteres visíveis.

**Avisos:**
- asset faltando (fundo, sprite, música, efeito, CG);
- flag lida mas nunca definida (provável erro de digitação);
- flag definida mas nunca lida (callback perdido);
- bloco fora da meta de falas ou escolhas (seção 15);
- rota com menos de 10 callbacks.

### 7.7 ID de fala

`<nó>:<n>`, em que `n` é a posição da fala dentro do nó (a partir de 1, na ordem do arquivo, contando sub-blocos e linhas com `[se]`). Ex.: `prologo_caixa:12`. Usado pelo "pular só texto lido" e pelo histórico. Editar um nó muda os ids das falas seguintes dele: quem já leu vai ver de novo, e tudo bem.

### 7.8 Exemplo usando as extensões

```
== dia03_tarde_floricultura
# Tarde do dia 3 com a Edi. Chegada: afeto +2, ciúme +2 (vitrine com vitrine).
@bg floricultura_tarde
@musica forro
@efeito {edilaine += 2; ciume += 2}
@mostrar edilaine sorriso centro
[se visitas_edilaine == 1] edilaine [sorriso]: Primeira visita? Ai, meu amor, senta aqui e me conta tudo.
edilaine [sorriso]: Chegou bem na hora do bolo de fubá!
b3nny: Eu juro que não vim só pelo bolo.
> (Eu vim só pelo bolo.)
[se ciume >= 50 and not viu_alerta_ciume_50] @chamar extra_alerta_ciume_50
? O que eu respondo?
* Vim pela companhia. {edilaine += 3}
    edilaine [gargalhada]: Ai, que menino bom! Toma, leva dois pedaços.
* Sendo sincero? Pelo bolo. {edilaine += 2; ouviu_causo = true}
    edilaine [gargalhada]: Adoro gente sincera! Isso me lembra a minha tia Lurdinha...
    > Ela contou o causo inteiro. Eu ouvi o causo inteiro.
* [se stef >= 30] Você viu a Stef hoje? {edilaine -= 2} -> dia03_floricultura_stef
edilaine [neutra]: Agora me ajuda com esse vaso, que a minha coluna tem 47 anos.
-> dia03_noite
```

---

## 8. Fluxo geral e mapa de nós

### 8.1 Visão geral

```mermaid
flowchart TD
    MENU["Menu principal: Novo Jogo"] --> DEF{"Finais 1 a 5 vistos e 5 ingredientes?"}
    DEF -- "sim, e o Final 7 ainda não foi visto" --> F7["Final 7: A Receita Secreta"]
    DEF -- "não" --> P["Prólogo (dia 0)"]
    P --> A1["Ato 1 (dias 1 a 6): manhã, mapa, noite. Bilhetes nos dias 2, 4 e 6"]
    A1 --> AR["Arraiá (dia 7): a quadrilha trava a rota"]
    AR -- "ninguém com 40 ou espantalho" --> EP["Epílogo do espantalho"]
    EP --> F6S["Final 6: Pão Dormido (sozinho)"]
    AR -- "Mel" --> RM["Rota Mel (Atos 2 e 3)"]
    AR -- "Cida" --> RC["Rota Cida (Atos 2 e 3)"]
    AR -- "Geraldo" --> RG["Rota Geraldo (Atos 2 e 3)"]
    AR -- "Stef" --> RS["Rota Stef (Atos 2 e 3)"]
    AR -- "Edilaine" --> RE["Rota Edilaine (Atos 2 e 3)"]
    RM --> CK{"Checagem no fim do dia 21"}
    RC --> CK
    RG --> CK
    RS --> CK
    RE --> CK
    CK -- "pego no flagra ou ciúme 90+" --> F6F["Final 6: Pão Dormido (flagra)"]
    CK -- "Mel: afeto 70+ e flag" --> F1["Final 1: Sonho de Padaria"]
    CK -- "Cida: afeto 70+, ciúme abaixo de 50 e flag" --> F2["Final 2: Massa Madre"]
    CK -- "Geraldo: afeto 70+ e flag" --> F3["Final 3: Fermento no Coração"]
    CK -- "Stef: afeto 70+ e flag" --> F4["Final 4: Player 2"]
    CK -- "Edilaine: afeto 70+ e flag" --> F5["Final 5: Recheio de Amor"]
    CK -- "qualquer outro caso" --> F6S
```

### 8.2 Um dia do Ato 1

```mermaid
flowchart LR
    M["diaNN_manha (cena comum)"] --> MAPA{"@mapa"}
    MAPA --> T1["tarde_balcao (Mel)"]
    MAPA --> T2["tarde_caixa (Cida)"]
    MAPA --> T3["tarde_cozinha (Geraldo)"]
    MAPA --> T4["tarde_lanhouse (Stef)"]
    MAPA --> T5["tarde_floricultura (Edilaine)"]
    T1 --> N["diaNN_noite (bilhete nos dias 2, 4 e 6)"]
    T2 --> N
    T3 --> N
    T4 --> N
    T5 --> N
    N --> PROX["manhã do dia seguinte"]
```

### 8.3 Convenção de nós

| Bloco | Arquivo | Prefixo | Exemplos |
|---|---|---|---|
| Demo (fora da contagem) | `roteiro/demo.dlg` | `demo_` | `demo_inicio` |
| Prólogo | `roteiro/prologo.dlg` | `prologo_` | `prologo_inicio`, `prologo_caixa`, `prologo_noite` |
| Ato 1 | `roteiro/ato1/diaNN.dlg` | `diaNN_` | `dia03_manha`, `dia03_tarde_balcao`, `dia03_noite` |
| Arraiá | `roteiro/arraia.dlg` | `arraia_` | `arraia_inicio`, `arraia_quadrilha`, `arraia_danca_mel` |
| Rotas | `roteiro/rotas/<id>/ato2.dlg` e `ato3.dlg` | `<id>_dNN_` | `mel_d08_inicio`, `mel_d11_estrela1`, `mel_d20_climax` |
| Checagem | `roteiro/finais/checagem.dlg` | `checagem_` | `checagem_final` |
| Finais | `roteiro/finais/finalN_<nome>.dlg` | `finalN_` | `final1_inicio`, `final6_sozinho`, `final6_flagra` |
| Final secreto | `roteiro/finais/final7_secreto.dlg` | `final7_` | `final7_inicio`, `final7_camara_fria` |
| Reações | `roteiro/extras/reacoes_bilhete.dlg` | `reacao_dNN_<id>` | `reacao_d03_mel`, `reacao_d11_stef` |
| Extras | `roteiro/extras/extras.dlg` | `extra_` | `extra_fofoca_1`, `extra_alerta_ciume_50` |

Sub-nós de uma cena usam o id da cena como prefixo: `dia03_tarde_floricultura_stef`, `mel_d20_climax_depois`.

### 8.4 Ligações entre blocos

| De | Para |
|---|---|
| Novo Jogo | `prologo_inicio` (1ª linha: `@se defeito -> final7_inicio`) |
| `prologo_noite` | `dia01_manha` |
| `diaNN_manha` | `@mapa` → `diaNN_tarde_<local>` → `diaNN_noite` → `dia(NN+1)_manha` |
| `dia06_noite` | `arraia_inicio` |
| `arraia_danca_<id>` | `<id>_d08_inicio` |
| `arraia_espantalho` | `arraia_epilogo_espantalho` → `final6_sozinho` |
| último nó do d14 da rota | `<id>_d15_inicio` (arquivo `ato3.dlg`) |
| `<id>_d21_festa` | `checagem_final` |
| `finalN_*` | `@final N` → créditos → menu |

### 8.5 Nó de checagem (exato)

Ordem importa: o flagra e o ciúme extremo vencem qualquer final bom.

```
== checagem_final
@se pego_no_flagra or ciume >= 90 -> final6_flagra
@se rota == "mel" and mel >= 70 and mel_acreditou_no_sonho -> final1_inicio
@se rota == "cida" and cida >= 70 and ciume < 50 and cida_aprendeu_a_confiar -> final2_inicio
@se rota == "geraldo" and geraldo >= 70 and assumiu_em_publico -> final3_inicio
@se rota == "stef" and stef >= 70 and stef_fez_as_pazes_com_mel -> final4_inicio
@se rota == "edilaine" and edilaine >= 70 and edilaine_aceitou_cuidado -> final5_inicio
-> final6_sozinho
```

---

## 9. Prólogo (dia 0)

Arquivo `roteiro/prologo.dlg` · meta **300 falas / 15 escolhas** · sábado, 6 de junho.
Função: apresentar o B3nny, os 5 pretendentes, o Seu Juvenal, o Ciúmetro e a tradição do bilhete. Quase linear: numa partida o jogador vê ~90% das falas.

| # | Nó | Fundo · música | Elenco | O que acontece | Falas |
|---|---|---|---|---|---|
| 1 | `prologo_inicio` | `casa_b3nny_manha` · `tranquila` | b3nny, mae (voz) | 1ª linha: `@se defeito -> final7_inicio`. Apresentação ("B3nny, com 3"), o trabalho de descrição de chinelo, as caixas, a geladeira com um ketchup e um eco. A mãe liga | 40 |
| 2 | `prologo_rua` | `rua_manha` · `manha_padaria` | edilaine | A Rua do Fermento; a Flores da Edi abrindo; o bom-dia; a florzinha de boas-vindas | 35 |
| 3 | `prologo_padaria` | `padaria_manha` | mel, juvenal | O cheiro de pão; a fila; o Seu Juvenal; a Mel no balcão; o pedido; o troco gaguejado | 55 |
| 4 | `prologo_cozinha` | `padaria_manha` | geraldo | Cantoria vinda da cozinha (`geraldo (Voz da cozinha)`); o Geraldo sai com uma bandeja de pão de queijo | 40 |
| 5 | `prologo_stef` | `padaria_manha` | stef, mel | A Stef entra pedindo café preto sem açúcar "porque não é como as outras"; papo nerd; o cupcake rosa | 40 |
| 6 | `prologo_caixa` | `caixa_manha` · `comedia` | cida | O interrogatório no caixa; **tutorial do Ciúmetro**; o pão francês; "aqui você é MEU cliente" | 55 |
| 7 | `prologo_convite` | `padaria_manha` · `tranquila` | cida, todos (a Edi chega com as flores das mesas) | A tradição do bilhete do Seu Arlindo; o convite; o anúncio do Arraiá de sábado que vem | 25 |
| 8 | `prologo_noite` | `casa_b3nny_noite` · `noite_em_casa` | b3nny | Reflexão: "Vila Fermento. Acho que vou gostar daqui." → `dia01_manha` | 10 |

**Escolhas** (valores de referência; o lote do prólogo ajusta e atualiza aqui):

| # | Nó | Situação | Opções (tom → efeito) |
|---|---|---|---|
| E1 | inicio | Café da manhã do primeiro dia | fritar um ovo, como é que faz? (cara de pau) → `queimou_ovo_d0` · ketchup de colher (engraçado) → `comeu_ketchup_d0` · sair pra caçar comida (sincero) → `saiu_com_fome_d0` |
| E2 | inicio | A mãe pergunta se ele comeu | contar a verdade → `contou_verdade_mae_d0` · "Fiz omelete!" → `mentiu_pra_mae_d0` · fingir que a ligação caiu → `desligou_mae_d0` |
| E3 | rua | "Bom dia, meu amor!" | "Bom dia!" bem alto → edilaine +2, `deu_bom_dia_edi_d0` · aceno tímido → edilaine +1 · fingir que tá no celular → edilaine −2 |
| E4 | rua | A florzinha de boas-vindas | aceitar e cheirar → edilaine +2, `aceitou_flor_d0` · "Quanto custa?" → edilaine +1 (ela ri: é presente) · "Sou alérgico" (mentira) → edilaine −1, `mentiu_alergia_d0` |
| E5 | padaria | A fila | esperar → mel +1 · furar ("só um pãozinho") → mel −3, cida −1, `furou_fila_d0` · deixar o Seu Juvenal passar → mel +1, cida +1, `cedeu_vez_juvenal_d0` |
| E6 | padaria | O pedido | "Um pão francês" → cida +1 · "O que você recomenda?" → mel +2, `pediu_recomendacao_d0` · "Tem pão sem glúten, sem lactose e sem carboidrato?" → mel −1, geraldo +1, stef +1 (risadas da cozinha e da fila) |
| E7 | padaria | A Mel gagueja no troco | "Que sorriso bonito" (flerte) → mel +2, ciume +3 · "Obrigado, Mel" (lendo o crachá) → mel +1 · avaliação cinco estrelas com voz de anúncio → mel +2 |
| E8 | cozinha | A cantoria | cantar junto → geraldo +3, `cantou_junto_d0` · aplaudir → geraldo +2 · "Essa música existe?" → geraldo +1 ("Do meu álbum imaginário!") |
| E9 | cozinha | "Fresquinho igual pão das seis!" | devolver um trocadilho → geraldo +3, `trocadilhos += 1` · ficar sem graça → geraldo +2 · "Isso foi uma cantada?" → geraldo +1, ciume +2 |
| E10 | stef | A camiseta de jogo dele | papo nerd → stef +3, `discutiu_games_d0` · "Eu também tomo café sem açúcar" → stef +1, `mentiu_cafe_d0` · "Quais outras garotas?" → stef −1, mel +1 |
| E11 | stef | "Cupcake ROSA, dá pra acreditar?" | defender o cupcake → mel +2, stef −1 · rir da piada → stef +2, mel −2 · "Eu gosto de rosa e de café preto" → mel +1, stef +1 |
| E12 | caixa | "Trabalha com quê?" | "Descrição de chinelo, sim senhora" (orgulho) → cida +1 · "Sou escritor" (exagero) → cida −1, `disse_escritor_d0` · uma piada → cida +1, ciume −1 |
| E13 | caixa | "E o pão? Tá bom ou não tá?" | "O melhor pão francês que eu já comi" → cida +2, ciume −4, `elogiou_pao_frances_d0` · "Bom, mas o sonho da Mel..." → mel +2, cida −2, ciume +4 · "Pão é pão, né?" → cida −3 |
| E14 | caixa | "Aqui você é MEU cliente, entendeu?" | "Sim, senhora" → cida +2, ciume −2 · "Juro fidelidade eterna ao pão francês" → cida +2, ciume −3 · "Depende do preço" → cida −2, ciume +2 |
| E15 | convite | O bilhete do Seu Arlindo | aceitar empolgado → cida +2, `bilhete_animado_d0` · "Topo, se tiver pão de graça" → cida +1, geraldo +1 · "Eu? Eu escrevo sobre chinelo!" → mel +1, edilaine +2, `inseguro_d0` |

Ganho máximo no prólogo: Cida +9, Mel +8, Geraldo +8, Stef +6, Edilaine +6 (a Cida aparece mais porque é a dona; o Ato 1 compensa).

---

## 10. Ato 1 (dias 1–6)

Arquivos `roteiro/ato1/dia01.dlg` … `dia06.dlg` · meta **200 falas / 15 escolhas por dia**.

**Estrutura de cada dia:**

| Parte | Nó | Falas | Escolhas |
|---|---|---|---|
| Manhã (cena comum na padaria) | `diaNN_manha` (+ sub-nós) | 45 | 3 (4 nos dias de bilhete) |
| 5 tardes (o jogador vê 1) | `diaNN_tarde_balcao`, `_caixa`, `_cozinha`, `_lanhouse`, `_floricultura` | 5 × 25 | 5 × 2 |
| Noite em casa | `diaNN_noite` | 30 | 2 (1 + `@bilhete` nos dias 2, 4 e 6) |

**Padrões fixos:**
- A manhã começa com `@dia N`. Nos dias 3 e 5 começa com `@reacao` (bilhete da noite anterior). Nos dias 1, 3 e 5 tem o despertador (pontualidade).
- Fofoca: se o B3nny foi à Pixel Point na tarde anterior, a manhã chama a fofoca do Seu Juvenal (`[se visitou_stef_dNN and not fofoca_N] @chamar extra_fofoca_N`).
- Alertas: as manhãs checam `[se ciume >= 50 and not viu_alerta_ciume_50] @chamar extra_alerta_ciume_50` (e o de 75).
- A tarde começa com `@efeito` de chegada (afeto +2 e ciúme da tabela 5.3) e termina em `-> diaNN_noite`.
- **"Antes de dormir"** (toda noite): uma opção por pretendente, sempre +1 pra pessoa. A da Edi só aparece com `[se tem_muda]` e rega o Solzinho (`muda_regada += 1`). A da Cida também baixa o ciúme em 1–2.
- Cada tarde tem pelo menos uma linha de callback (`[se ...]`) de uma escolha anterior.
- Do dia 2 em diante, se o B3nny ainda não tem a muda, a tarde da floricultura chama `extra_solzinho` (`[se not tem_muda]`).
- ⚠️ Os valores de afeto das tabelas abaixo são a intenção original; os finais estão nos `.dlg` (ver 5.2, "Valores finais do Ato 1").

### Dia 1 · domingo, 7/jun · "Pão de Domingo"

**Manhã** (`casa_b3nny_manha` → `padaria_manha`, `manha_padaria`): o despertador das 6h50. Fila de domingo. O Seu Juvenal se apresenta ("Não fui eu que te contei, mas a Cida já sabe até o teu signo"). A eterna briga "bolacha ou biscoito?" explode no balcão: Mel é biscoito, Stef é bolacha ("pra ser diferente"), Cida diz que "no meu tempo era tudo bolacha", Geraldo "ama os dois, não me obriga a escolher", Edi é "biscoito de polvilho, meu amor". Sobra um sonho na bandeja.

| # | Situação | Opções → efeito |
|---|---|---|
| E1 | Despertador | levantar na hora → `pontual += 1`, ciume −3, cida +1 · "mais cinco minutinhos" → ciume +2 · jogar o celular longe e levantar no susto → `pontual += 1`, ciume −2, geraldo +1 (ri do cabelo dele) |
| E2 | Bolacha ou biscoito? | "Bolacha" → `lado_bolacha = "bolacha"`, stef +2, cida +1 · "Biscoito" → `"biscoito"`, mel +2, edilaine +1 · "Depende do recheio" → `"muro"`, geraldo +2, `trocadilhos += 1` |
| E3 | O último sonho | provar ali mesmo → `provou_sonho_d1`, mel +2 · dividir com a Stef, que também queria → `dividiu_sonho_stef_d1`, stef +2, mel +1 · levar pra Dona Cida, que não tomou café → `sonho_pra_cida_d1`, cida +2, ciume −2 |

**Tardes:**

| Local | Cena | Escolha A | Escolha B | Flags |
|---|---|---|---|---|
| Balcão | A Mel treina bico de confeitar e escreve "Bem-vindo, Benny" (com E) num bolo. Morre de vergonha | elogio sincero (mel +3) · "Com 3. Mas pra você pode ser com E" (mel +2, ciume +2) · "Me ensina?" (mel +2; ele escreve torto) | levar o bolo pra casa (mel +1) · dividir com todo mundo (mel +2, geraldo +1) · dar pra Dona Cida (cida +2, ciume −2) | `nome_no_bolo_d1` |
| Caixa | A Cida conta moedas vendo a reprise de *A Herdeira do Engenho*. As regras da casa. A foto do Seu Arlindo | perguntar da foto (cida +3, `viu_foto_arlindo`) · comentar a novela (cida +2) · piada do mercado (cida −1, ciume +2) | prometer voltar amanhã cedo (cida +1, ciume −2) · pedir pra ela contar da vilã Valquíria (cida +2) · "a senhora devia descansar" (cida −1: "descansar é pra defunto") | `viu_foto_arlindo` |
| Cozinha | A massa de segunda. "Balada do Pão Francês". Aula de sova | sovar com vontade e errar (geraldo +2) · cantar junto (geraldo +3) · trocadilho (geraldo +2, `trocadilhos += 1`) | perguntar por que ele acorda às 4h (geraldo +2) · "você devia ser cantor" (geraldo +3) · roubar um pão de queijo (geraldo +1) | `sovou_massa_d1` |
| Pixel Point | Ranqueada de *Pancadaria Celestial*. Ela desafia. Ele perde feio | "Me ensina?" (stef +3) · "Eu deixei você ganhar" (stef +1, pede revanche) · "Você é muito boa nisso" (stef +2) | perguntar do trabalho dela (stef +2) · elogiar o setup (stef +1) · "Tá, mas você já comeu hoje?" (stef +1) | `jogou_stef_d1` |
| Floricultura | Buquês de domingo. O causo da Tia Lurdinha. Bolo de fubá. Na 1ª visita: ganha o Solzinho | ouvir o causo até o fim (edilaine +3, `ouviu_causo`) · contar um causo da família dele (edilaine +2) · apressar (edilaine −2, `pressa += 1`) | aceitar o Solzinho com cerimônia (edilaine +2) · "Eu mato até cacto" (edilaine +1) · perguntar o nome da flor (edilaine +2) | `tem_muda` |

**Noite** (`casa_b3nny_noite`): a mãe liga de novo (callbacks de E2 do prólogo). E1 "Fez amigos, filho?" → citar a Mel, a Cida, o Geraldo, a Stef ou a Edi (grava `contou_pra_mae`; a mãe pergunta dessa pessoa na noite do dia 3). E2 "Antes de dormir".

### Dia 2 · segunda, 8/jun · "Treta no Balcão"

**Manhã:** a internet da lan house caiu e a Stef chega cedo; debocha do cupcake rosa da Mel ("básico"). A Mel gagueja. O Geraldo solta "você é o fermento do meu dia" pro B3nny. A Cida cobra a conta. A Edi chega com as flores das mesas.

| # | Situação | Opções → efeito |
|---|---|---|
| E1 | A treta | defender a Mel → `defendeu_mel_d2`, mel +2, stef −1 · rir com a Stef → `riu_com_stef_d2`, stef +2, mel −2 · trocadilho pra apaziguar → geraldo +2, `trocadilhos += 1` |
| E2 | "Você é o fermento do meu dia" | devolver um trocadilho → geraldo +2, `trocadilhos += 1` · ficar vermelho → geraldo +1, mel +1 · "Fermento faz crescer, né? Tô crescendo aqui" → geraldo +2, ciume +2 |
| E3 | A conta | pagar trocado certinho → cida +2 · pedir fiado → cida −1 ("fiado só com dez anos de casa") · pagar o café da Stef também → stef +2, ciume +1 |
| E4 | A saída | segurar a porta pra Edi e as flores → edilaine +2 · pegar o último pão de queijo → geraldo +1 · desejar boa aula pra Mel → mel +2 |

**Tardes:**

| Local | Cena | Escolha A | Escolha B | Flags |
|---|---|---|---|---|
| Balcão | Lição do curso: 12 cupcakes com o tema "minha infância". A Mel pede opinião das cores | sincero (mel +3) · elogio exagerado (mel +1) · descrição de anúncio (mel +2) | ajudar a decorar, um desastre (mel +2) · incentivar de longe (mel +1) · contar da infância dele (mel +2) | — |
| Caixa | A Cida ensina o caixa ("no meu tempo era no caderninho") e mostra o caderninho de fiado | perguntar do fiado mais antigo (cida +2) · "posso entrar no caderninho?" (cida +1, ciume −2) · "isso é dado pessoal, Dona Cida" (cida −1) | ajudar a conferir as contas (cida +2, ciume −2) · ler os apelidos engraçados (cida +1) · "a senhora lembra de todo mundo" (cida +3) | `viu_caderninho_d2` |
| Cozinha | Batalha de trocadilhos. Convite pro karaokê de quinta | entrar na batalha (geraldo +3, `trocadilhos += 1`) · ser plateia (geraldo +1) · pedir pra ele cantar (geraldo +2) | aceitar o karaokê (geraldo +2, `convite_karaoke_d2`) · "eu canto muito mal" (geraldo +1) · "só se tiver pão de queijo" (geraldo +2) | — |
| Pixel Point | A Stef caça um bug do sistema de boleto; o B3nny vira o "patinho de borracha" | explicar o bug de volta pra ela (stef +3, `patinho_de_borracha_d2`) · "desliga e liga de novo" (stef +1) · silêncio respeitoso (stef +2) | comemorar o bug resolvido (stef +2) · pedir pra ela explicar o código (stef +2) · "você devia fazer jogos" (stef +3) | — |
| Floricultura | Dia de adubo. Ela fala da Jéssica em Lisboa. Abraço | perguntar da Jéssica (edilaine +3, `falou_da_jessica_d2`) · ajudar com o adubo e se sujar (edilaine +2) · falar da mãe dele (edilaine +2) | aceitar o abraço (edilaine +2) · abraçar de volta com força (edilaine +3) · fugir do abraço (edilaine −1) | — |

**Noite:** áudio de dois minutos da Cida, com o celular de cabeça pra baixo: "Capricha no bilhete, criatura." E1 "Antes de dormir". **`@bilhete` #1** (com tutorial).

### Dia 3 · terça, 9/jun · "O Dia da Farinha"

**Manhã:** `@reacao` (bilhete #1). O caminhão deixa 30 sacos de farinha na calçada; todo mundo carrega. O B3nny passa vexame; a Stef carrega mais que ele ("eu não sou como as outras, eu faço supino"); o Geraldo leva três cantando.

| # | Situação | Opções → efeito |
|---|---|---|
| E1 | Despertador | igual ao dia 1 |
| E2 | Carregar a farinha | tentar dois sacos de uma vez → `carregou_farinha_d3`, geraldo +2 · segurar a porta → cida +2, ciume −2 · filmar pro grupo do bairro → stef +1, cida −1 |
| E3 | Café pra galera | café sem açúcar pra Stef → `lembrou_cafe_sem_acucar`, stef +3 · café com leite pra Mel → mel +2 · pingado pra Cida → cida +2, ciume −2 |

**Tardes:**

| Local | Cena | Escolha A | Escolha B | Flags |
|---|---|---|---|---|
| Balcão | A Mel esconde um caderno rosa quando ele chega (o Caderno de Sonhos) | fingir que não viu (mel +3, alívio) · perguntar com jeito (mel +1) · espiar (mel −2) | elogiar a letra dela (mel +2) · perguntar do curso (mel +2) · pedir um sonho pra viagem (mel +1) | `viu_caderno_rosa_d3` |
| Caixa | O álbum da inauguração. "O Arlindo escrevia os bilhetes" | pedir pra ver mais fotos (cida +3, `viu_foto_arlindo`) · "vocês pareciam felizes" (cida +3) · mudar de assunto (cida −1) | prometer caprichar nos bilhetes (cida +2) · perguntar como eles se conheceram (cida +2, ciume −2) · "ele tinha um bigode e tanto" (cida +1) | — |
| Cozinha | Rádio-novela. O Geraldo cai no choro de novela e deixa escapar: "já me esconderam uma vez" | consolar (geraldo +3) · chorar junto (geraldo +3) · fazer piada (geraldo +1) | "aqui ninguém te esconde" (geraldo +2) · oferecer um lenço (geraldo +2) · perguntar "esconderam como?" (geraldo +1, ele desconversa) | `chorou_junto_d3` (consolar ou chorar) |
| Pixel Point | O Seu Tadeu abre uma ficha de *Lendas de Farinhópolis*; o B3nny escolhe a classe | bardo (stef +1, ela ri) · bárbaro (stef +2) · clérigo (stef +3: "finalmente alguém que cura!") | nome do personagem: trocadilho de padaria (stef +1, `trocadilhos += 1`) · nome épico (stef +2) · "B3nny" mesmo (stef +1) | `classe_rpg` |
| Floricultura | Aula de forró entre os baldes | dançar e pisar no pé dela (edilaine +3, `aprendeu_forro_d3`) · "eu não sei dançar" (edilaine +1) · fingir que sabe e cair (edilaine +2, `aprendeu_forro_d3`) | perguntar quem ensinou ela (edilaine +2, `ouviu_causo`) · pedir outra aula (edilaine +2) · "você dança melhor que todo mundo" (edilaine +2) | — |

**Noite:** a Cida mandou figurinha de bom-dia às 22h no grupo "Vila Fermento Unida". E1 responder: figurinha de volta (cida +1, ciume −1) · "Boa noite, vizinhos!" (edilaine +1, responde com 12 florzinhas) · meme da padaria no privado da Stef (stef +1) · perguntar no grupo quem faz o melhor bolo do bairro (mel +1, é marcada por todo mundo) · trocadilho no grupo (geraldo +1). E2 "Antes de dormir".

### Dia 4 · quarta, 10/jun · "Pane na Maquininha"

**Manhã:** a maquininha de cartão quebra; a fila dobra. A Cida entra em pânico ("no meu tempo era dinheiro vivo!"). A Stef conserta com um clipe. A Mel chora no estoque. O Geraldo distribui pão de queijo pra acalmar a fila.

| # | Situação | Opções → efeito |
|---|---|---|
| E1 | Quem ajudar primeiro | a Stef → `ajudou_stef_maquininha_d4`, stef +2 · a Cida → `acalmou_cida_d4`, cida +2, ciume −3 · a Mel → `consolou_mel_d4`, mel +2 |
| E2 | A fila | senha de papel de pão → cida +1, mel +1 · cantar com o Geraldo pra distrair → geraldo +2 · "quem tiver dinheiro vivo, por aqui!" → cida +2 |
| E3 | "Culpa dessa tal de tecnologia!" | concordar com a Cida → cida +2, stef −1 · defender a Stef → stef +2, cida −1 · "na verdade era só o cabo" → stef +1, cida +1 |
| E4 | Depois do caos | recolher as flores que caíram da mesa → edilaine +2 · pagar um pão de queijo pro Seu Juvenal → geraldo +1, cida +1 · piada pra Mel parar de chorar → mel +2 |

**Tardes:**

| Local | Cena | Escolha A | Escolha B | Flags |
|---|---|---|---|---|
| Balcão | A Mel faz o bolo de morango da Vó Zezé pra ele provar | "textura aveludada, ideal para momentos especiais" (mel +2, `descricao_bolo = "anuncio"`) · "tem gosto de abraço de vó" (mel +3, `"abraco"`) · "tá bom, mas falta alguma coisa" (mel +1, `"honesta"`: semente do ingrediente secreto dela) | pedir a receita (mel +1, "é segredo da vó") · pedir outro pedaço (mel +2) · "você vai ser famosa" (mel +2) | `descricao_bolo` |
| Caixa | Último capítulo de *A Herdeira do Engenho*; a Cida não pode largar o caixa | cobrir o caixa pra ela assistir (cida +3, ciume −4, caos cômico) · assistir junto no celular (cida +2) · contar o final, spoiler! (cida −3) | comentar a vilã (cida +2) · prometer cobrir de novo (cida +1, ciume −2) · chorar no final junto com ela (cida +2) | `cobriu_caixa_d4` |
| Cozinha | Pão de queijo da receita da Dona Nice; o Geraldo conta do sonho de cantar num palco grande | elogiar (geraldo +2) · pedir a receita (geraldo +1, "segredo de família") · comer cinco (geraldo +3) | "você vai cantar num palco grande ainda" (geraldo +3) · "canta no Arraiá!" (geraldo +2) · "palco é superestimado" (geraldo −1) | `receita_nice_d4` |
| Pixel Point | O protótipo *Bolacha ou Biscoito: O Jogo* (callback de `lado_bolacha`: "você é do time inimigo") | opinião sincera (stef +2) · zerar a fase de primeira (stef +1) · elogiar a arte (stef +2) | sugerir o "time torrada" (stef +2) · pedir pra virar personagem (stef +1) · "isso podia ser vendido" (stef +3) | `jogo_da_stef_d4` |
| Floricultura | Um cliente grosso não dá bom-dia; a Edi fica chateada | defender a Edi com educação (edilaine +3, `defendeu_edi_d4`) · dar bom-dia bem alto pro cliente (edilaine +2) · fingir que não viu (edilaine −2) | comprar uma flor pra alegrar o dia dela (edilaine +2) · contar uma piada (edilaine +2) · "deixa pra lá" (edilaine +0, `pressa += 1`) | — |

**Noite:** E1 "Antes de dormir". **`@bilhete` #2.**

### Dia 5 · quinta, 11/jun · "Preparativos"

**Manhã:** `@reacao` (bilhete #2). A Cida distribui as tarefas do Arraiá: Edi nas flores, Geraldo e Mel na comida, Stef no som, Seu Juvenal no microfone. E o B3nny... no espantalho.

| # | Situação | Opções → efeito |
|---|---|---|
| E1 | Despertador | igual ao dia 1 |
| E2 | A tarefa | aceitar com orgulho → cida +2 · reclamar → cida −1, geraldo +1 ("espantalho é arte!") · pedir pra ajudar a Mel na comida → mel +2, ciume +2 |
| E3 | O nome do espantalho | "Zé Palha" → cida +1 · "Palhaçildo" → geraldo +1 · "Sir Espantalhão III" → stef +1 · "Benny com E" → mel +1 · "Seu Girassol" → edilaine +1 (todas gravam `nome_espantalho`) |

**Tardes:**

| Local | Cena | Escolha A | Escolha B | Flags |
|---|---|---|---|---|
| Balcão | A Mel conta do sonho da confeitaria (mais aberta com `mel >= 25`) | "qual seria o primeiro doce?" (mel +3) · "você vai conseguir" (mel +2) · "e a Dona Cida?" (mel −1) | pedir pra ser o primeiro cliente (mel +2) · sugerir um nome pra loja (mel +1) · "eu ajudo a pintar a placa" (mel +2) | `mel_contou_sonho_d5` |
| Caixa | Fotos dos arraiás antigos: a Cida e o Arlindo dançando quadrilha | "a senhora dançava bem" (cida +3) · "esse Arraiá vai ser o melhor" (cida +2) · "quer dançar comigo este ano?" (cida +3, ciume −4) | ajudar a escolher a foto pro mural (cida +2) · perguntar da música preferida deles (cida +2) · "hoje em dia ninguém dança assim" (cida +1) | `foto_quadrilha_d5` |
| Cozinha | Fim de tarde no karaokê do Bar do Tião (`bar_tiao_noite`): o Geraldo canta "Bolero da Massa Mole" | cantar junto (geraldo +3) · torcer de pé na cadeira (geraldo +2) · pedir "a do pão francês" (geraldo +2) | dueto desafinado (geraldo +3) · filmar pra Dona Nice (geraldo +2) · ir embora cedo (geraldo −1) | `foi_karaoke_d5` |
| Pixel Point | A Stef reclama da Mel ("ela é tão... normal, todo mundo gosta dela") | concordar (stef +2, mel −1, `resposta_rant = "concordou"`) · "por que você se compara com ela?" (stef +1, `"questionou"`) · mudar pra um jogo (stef +2, `"mudou"`) | duelo de revanche (stef +2) · perguntar o que ela vai fazer no Arraiá (stef +1) · "você vai arrasar no som" (stef +2) | `resposta_rant` |
| Floricultura | Coroas de flores pro Arraiá; a história do divórcio (o Valdir nunca deu uma flor) | ouvir quieto (edilaine +3) · "ele não sabia o que perdeu" (edilaine +2) · "quer que eu te dê uma flor?" (edilaine +2, ela ri e desconversa) | experimentar a coroa (edilaine +2) · fazer uma coroa pra ela (edilaine +3) · "flor no cabelo não combina comigo" (edilaine +0) | `coroa_de_flores_d5` |

**Noite:** montar o espantalho na kitnet (`@mostrar zepalha neutro centro`; ele conversa com o espantalho). E1 a roupa do espantalho: avental velho da Mel / lenço do Geraldo / moletom velho da Stef / flor da Edi no chapéu / óculos de reserva da Cida (+1 pra quem emprestou, `roupa_espantalho = "<id>"`). E2 "Antes de dormir".

### Dia 6 · sexta, 12/jun · "Dia dos Namorados"

**Manhã:** pão de coração na vitrine. A Cida: "data inventada pelo comércio". O Seu Juvenal pergunta bem alto quem o B3nny vai chamar pra quadrilha; todo mundo finge que não ouviu.

| # | Situação | Opções → efeito |
|---|---|---|
| E1 | "Vai chamar quem pra quadrilha?" | "Ainda não sei" → ciume −1 · "Segredo" → ciume +2, `segredo_quadrilha` · trocadilho → geraldo +1, `trocadilhos += 1` · "Vou com o espantalho" → cida +1 (ela ri pela primeira vez) |
| E2 | Comprar um pão de coração pra alguém | Mel / Dona Cida / Geraldo / Stef / Edi → `pao_coracao = "<id>"`, +2 pra pessoa, ciume +2 (ou ciume −5 se for a Cida) |
| E3 | A Edi dá uma rosa pra cada cliente | aceitar (edilaine +1) · dar a rosa pra Mel (mel +1, edilaine +1) · devolver a rosa pra Edi (edilaine +1, `devolveu_rosa_d6`) |
| E4 | O Geraldo pergunta se o B3nny tem "um amor" | "tenho um pão de queijo" → geraldo +1 · "ainda não" → ciume +1 (a Mel, a Stef e a Cida param tudo pra ouvir) · "tenho a padaria inteira" → ciume −3 |

**Tardes** (cada um sozinho do seu jeito; as visitas ficam em `visitou_<id>_d06`):

| Local | Cena | Escolhas (temas) |
|---|---|---|
| Balcão | A Mel faz biscoitos de coração pros casais; nenhum é pra ela | A: comprar um biscoito pra ela / dizer que ela merece um / ajudar a embalar · B: convidar pra ver as bandeirinhas / brincar de "casal de clientes" / perguntar se ela vai no Arraiá |
| Caixa | **Revelação:** o rolo de macarrão foi o primeiro presente do Arlindo | A: "por isso a senhora anda com ele" / pedir pra segurar / ficar em silêncio · B: "a senhora não tá sozinha" / prometer ir no Arraiá / piada pra ela rir |
| Cozinha | O ritual do Geraldo: filme romântico sozinho, choro e pão de queijo | A: assistir junto / trazer pipoca de padaria / zoar o filme · B: "você vai ser escolhido" / sugerir um final melhor / chorar mais que ele |
| Pixel Point | "Dia dos Namorados é evento de NPC"; mas tem um evento de casal no jogo online e ela pede pra ele ser o par "só pela skin" | A: topar / "só se for oficial" / recusar · B: elogiar a jogada / admitir que gostou / pedir revanche |
| Floricultura | A Edi vendeu 300 buquês e não ganhou nenhum | A: montar um buquê pra ela com as sobras / ajudar a fechar a loja / sentar e ouvir · B: "você merece flor" / convidar pro Arraiá / prometer regar o Solzinho todo dia |

**Noite:** E1 "Antes de dormir". **`@bilhete` #3** ("o último antes do Arraiá"). → `arraia_inicio`.

---

## 11. Arraiá da Doce Destino (dia 7)

Arquivo `roteiro/arraia.dlg` · meta **200 falas / 10 escolhas** · sábado, 13 de junho, dia de Santo Antônio · fundo `arraia_noite` · música `arraia`.

Até a Fase 4, `arraia.dlg` tem só um `arraia_inicio` provisório (4 falas) que termina em `@final 0 continua` ("Continua no Arraiá...").

| Nó | O que acontece | Falas | Escolhas |
|---|---|---|---|
| `arraia_inicio` | Bandeirinhas; o $nome_espantalho na entrada com a roupa emprestada; a Cida de vestido caipira no bingo; o Seu Juvenal no microfone. `@reacao` (bilhete #3: o vencedor procura o B3nny na festa) | 25 | 1 (a roupa) |
| `arraia_barracas` | 3 rodadas: escolher uma barraca ainda não visitada (5 opções na 1ª, 4 na 2ª, 3 na 3ª) | 15 | 3 |
| `arraia_barraca_mel` | Correio elegante: a Mel é a "carteira" e um dos bilhetinhos anônimos é pra ele | 8 | — |
| `arraia_barraca_cida` | Bingo da Dona Cida: ela "rouba" pra ele ganhar uma panela | 8 | — |
| `arraia_barraca_geraldo` | Quentão (sem álcool pra quem pedir), pinhão e o Geraldo cantando no palquinho | 8 | — |
| `arraia_barraca_stef` | Pescaria: a Stef "otimizou" as varas de pescar | 8 | — |
| `arraia_barraca_edilaine` | Simpatia de Santo Antônio com a Edi | 8 | — |
| `arraia_quadrilha` | "Cavalheiros e damas, escolham seus pares!" **A escolha que trava a rota** | 15 | 1 |
| `arraia_danca_<id>` (×5) | A quadrilha com o par: "Anarriê!", "Olha a cobra! É mentira!" e o momento "Olha a chuva!" | 15 cada | 1 cada |
| `arraia_espantalho` | Dança com o espantalho; o Juvenal narra; a vila aplaude meio com pena | 15 | — |
| `arraia_epilogo_espantalho` | Montagem dos dias 8 a 21: o B3nny e o espantalho viram dupla inseparável. Ninguém olha pra ele daquele jeito | 15 | — |

**Efeitos das barracas** (`@efeito` na chegada): +3 pra dona da barraca; barraca da Cida também ciume −4; as outras ciume +1 (ela vê tudo do bingo). Grava `barraca_<id> = true`.

**A roupa** (E1): camisa xadrez clássica (cida +1) · bigode e dente pintados (geraldo +1, stef +1) · fantasiado de espantalho, combinando com o $nome_espantalho (mel +1, edilaine +1) → `roupa_arraia`.

**A quadrilha:**
```
@se mel < 40 and cida < 40 and geraldo < 40 and stef < 40 and edilaine < 40 -> arraia_espantalho
? (Quem eu chamo pra dançar?)
* [se mel >= 40] Chamar a Mel. {rota = "mel"; mel += 5; ciume += 10} -> arraia_danca_mel
* [se cida >= 40] Chamar a Dona Cida. {rota = "cida"; cida += 5; ciume -= 15} -> arraia_danca_cida
* [se geraldo >= 40] Chamar o Geraldo. {rota = "geraldo"; geraldo += 5; ciume += 10} -> arraia_danca_geraldo
* [se stef >= 40] Chamar a Stef. {rota = "stef"; stef += 5; ciume += 10} -> arraia_danca_stef
* [se edilaine >= 40] Chamar a Edi. {rota = "edilaine"; edilaine += 5; ciume += 10} -> arraia_danca_edilaine
* Dançar com o $nome_espantalho. {rota = "espantalho"} -> arraia_espantalho
```
(⚠️ A última opção, sempre visível, é proposta.)

**"Olha a chuva!"** (escolha dentro de cada dança, grava `arraia_chuva`): proteger o par com o chapéu (`protegeu`) · pular na poça junto (`pulou_na_poca`) · correr pro toldo puxando o par (`correu`). Cada par prefere uma: Mel `protegeu` · Cida `correu` ("meu cabelo, criatura!") · Geraldo `pulou_na_poca` · Stef `pulou_na_poca` · Edi `pulou_na_poca`. Preferida +3, as outras +1.

Cada dança termina com `-> <id>_d08_inicio`. O espantalho termina com `-> arraia_epilogo_espantalho` → `-> final6_sozinho`.

---

## 12. Rotas (Atos 2 e 3)

Arquivos `roteiro/rotas/<id>/ato2.dlg` (dias 8–14, meta **300 falas / 15 escolhas**) e `ato3.dlg` (dias 15–21, meta **260 falas / 15 escolhas**).

### 12.0 Esqueleto comum

| Dia | O que toda rota tem | Falas · escolhas |
|---|---|---|
| 8 | o dia seguinte ao Arraiá: fofoca do Juvenal, reação da Cida, callbacks de `roupa_arraia`, `barraca_<id>` e `pao_coracao` | 45 · 2 |
| 9 | — | 40 · 2 |
| 10 | noite: `@bilhete` #4 | 40 · 2 |
| 11 | manhã: `@reacao` | 40 · 2 |
| 12 | ★1 (Mel: dia 11) | 45 · 3 |
| 13 | noite: `@bilhete` #5 | 40 · 2 |
| 14 | manhã: `@reacao`; encontro que fecha o Ato 2 | 50 · 2 |
| 15 | complicação que abre o Ato 3 | 35 · 2 |
| 16 | — | 35 · 2 |
| 17 | ★2 | 40 · 2 |
| 18 | São João na praça: tentação, válvula da Cida, momento com a rota; callbacks de `arraia_chuva` e `nome_espantalho` | 40 · 3 |
| 19 | — | 35 · 2 |
| 20 | **★3 clímax** (autosave antes; música `decisao`) | 45 · 3 |
| 21 | abertura da Festa de 40 anos (`<id>_d21_festa`) → `-> checagem_final` | 30 · 1 |

Entre os dias 15 e 19, cada rota tem a fala de desconfiança `[se flertes_fora >= 2]`. Cada dia começa num nó `<id>_dNN_<cena>`; o primeiro do ato tem `@dia`.

**Tentação padrão:** `{flertes_fora += 1; <tentador> += 3; <rota> -= 2; ciume += 4; tentacao_<tentador>_dNN = true}` (na rota Cida, `ciume += 8`). Recusar com jeito: `{<rota> += 1}`.

---

### 12.1 Rota Mel · "Sonho de Padaria"

**Arco:** a sapataria fechada da praça está pra alugar e a Mel tem até a meia-noite do dia 20 pra assinar. Ela não contou pra Cida. O B3nny vira o "provador oficial" dela; o ingrediente que faltava no bolo da Vó Zezé é a raspa de limão-cravo. A Cida, com ciúme em dobro (do B3nny e da "menina dela"), desconfia. No clímax, a Mel precisa acreditar no próprio sonho e encarar a Cida.

**Ato 2**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 8 dom | `mel_d08_inicio`, `mel_d08_balcao` | "Bom dia, par de quadrilha": a vila fofoca; a Mel derruba tudo quando olha pra ele; a Cida provoca ("Dançou bem com a MINHA funcionária, hein?") | cumprimentar a Mel (fofo / engraçado / discreto) · responder a Cida (válvula) |
| 9 seg | `mel_d09_provador` | "Provador oficial": a prova final do curso (dia 19) pede uma receita original. Ela nomeia o B3nny provador; ele descreve sabores como anúncio | descrever o bolo · levar a Mel até o ponto de ônibus (mel +, ciume +2) |
| 10 ter | `mel_d10_treta`, `mel_d10_noite` | "A treta do cupcake": a Stef flerta com o B3nny no balcão pra provocar a Mel. Noite: bilhete #4 | **tentação Stef** · "antes de dormir" |
| 11 qua | `mel_d11_manha`, `mel_d11_estrela1` | `@reacao`. No estoque, depois do expediente, a Mel mostra o Caderno de Sonhos | **★1** · o que fazer com o caderno depois |
| 12 qui | `mel_d12_placa`, `mel_d12_karaoke` | A placa "Aluga-se" na praça. À noite, com a Mel na aula, o Geraldo chama pro karaokê: "um dueto, só nós dois" | a placa (incentivar / brincar / ignorar) · **tentação Geraldo** · acompanhar a Cida até em casa no fechamento (válvula) |
| 13 sex | `mel_d13_receita`, `mel_d13_noite` | "A receita da Vó Zezé": o bolo solou e a receita está manchada. Noite: bilhete #5 | **ingrediente** · consolar |
| 14 sáb | `mel_d14_manha`, `mel_d14_ovo` | `@reacao`. "Aula de ovo frito" na kitnet: primeiro encontro de verdade; mãos dadas | o ovo (virar sozinho / deixar ela virar / drama) · o fim do encontro (`aula_ovo_d14`) |

**Ato 3**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 15 dom | `mel_d15_prazo` | "O prazo": sexta, meia-noite. Ela ainda não teve coragem de falar com a Cida | reação · oferecer ajuda pra ensaiar a conversa |
| 16 seg | `mel_d16_forro`, `mel_d16_caixa` | De manhã, a Edi chama pro forró. À tarde, a Cida encurrala o B3nny: "Tá enchendo a cabeça da menina, criatura?" | **tentação Edilaine** · a Cida: honesto sem contar o segredo / mentir / contar o segredo (`contou_segredo_da_mel_d16`, mel −8) / elogiar a Cida como mestra da Mel (mel +2, cida +3, ciume −8: boa pras duas) |
| 17 ter | `mel_d17_estrela2` | No banco da praça: "Você me acha egoísta?" | **★2** · um gesto depois |
| 18 qua | `mel_d18_saojoao` | São João: quentão, pinhão, fogueira. A Stef desafia na pescaria; a Cida sozinha num banco; a Mel e o B3nny olhando o fogo | **tentação Stef** · sentar com a Cida (válvula) · momento com a Mel (callback `arraia_chuva`) |
| 19 qui | `mel_d19_prova` | "A prova final" na Açúcar & Arte: o sonho de morango (com limão-cravo, se achou o ingrediente) | apoio (esperar com cartaz / mensagem / entrar escondido) · comemorar |
| 20 sex | `mel_d20_climax` | Noite, padaria vazia, a Mel segura o contrato. Faltam três horas | antes · **★3** · depois |
| 21 sáb | `mel_d21_festa` | Abertura da festa; a Mel tremendo com o contrato no bolso do avental | 1 escolha → `checagem_final` |

**Escolhas ★** (a certa em negrito)

| ★ | Situação | Opções |
|---|---|---|
| ★1 · d11 | Ela abre o Caderno de Sonhos e espera a reação | "Isso tá pronto! Abre amanhã!" (mel +1: é pressão, ela entra em pânico) · **"Qual é a página que você mais gosta?" (mel +8, `mel_mostrou_caderno`)** · "E a Dona Cida sabe disso?" (mel −4: toca na ferida) · "Tem página de pão com ovo? Pergunto por mim." (mel +2) |
| ★2 · d17 | "Você me acha egoísta por querer ir?" | "Um pouquinho, né? Mas eu também seria." (mel −4) · **"Crescer não é abandonar ninguém. A Dona Cida também começou do zero um dia." (mel +8, `mel_crescer_nao_e_abandonar`)** · "Então não vai. Fica aqui comigo." (mel +1, `pediu_pra_mel_ficar`) · "Se você for, eu vou junto carregar as caixas. Mal, mas vou." (mel +3) |
| ★3 · d20 | "E se eu decepcionar todo mundo?" | "Assina. Depois a gente vê como conta pra ela." (mel +2) · "Rasga isso. A Doce Destino é a sua casa." (mel −5) · **"Eu acredito em você. Agora só falta você acreditar." (mel +10, `mel_acreditou_no_sonho`)** · "Me dá a caneta que eu assino por você." (mel −2) |

Por que a certa não é óbvia: no ★1, a empolgação parece apoio, mas é pressão; no ★3, "assina" parece coragem, mas foge da conversa com a Cida.

**Tentações:** d10 Stef (flerte no balcão, ciume +4) · d12 Geraldo (dueto) · d16 Edilaine (forró, ciume +4) · d18 Stef (pescaria: "quem perder paga um quentão... ou um beijo") · d11/d14 reação do bilhete se o vencedor não for a Mel.
**Válvulas da Cida:** d08, d12, d16 (boa pras duas), d18, d21.
**Ingrediente (d13):** "Ler a receita contra a luz da vitrine" → `@ingrediente mel` (mel +2). A mancha escondia "raspas de limão-cravo". Se `descricao_bolo == "honesta"`: "Você disse que faltava alguma coisa!"
**Desconfiança (d17):** `[se flertes_fora >= 2] mel [triste]: Você tá diferente... Tá tudo bem com a gente?`

**Callbacks (13)**

| # | Variável | Origem | Onde | Como |
|---|---|---|---|---|
| 1 | `furou_fila_d0` | prólogo | d08 | "Você furou a fila no primeiro dia. Eu lembro." (ou "você esperou direitinho") |
| 2 | `provou_sonho_d1` / `pediu_recomendacao_d0` | prólogo, d1 | d09 | "Você foi o primeiro a provar meu sonho" |
| 3 | `nome_no_bolo_d1` | d1 | d09 | ela escreve "B3nny" certinho, com 3, no bolo de teste |
| 4 | `descricao_bolo` | d4 | d09, d13 | ela imita a descrição de anúncio dele |
| 5 | `defendeu_mel_d2` / `riu_com_stef_d2` | d2 | d10 | na treta com a Stef |
| 6 | `bilhetes_mel` | bilhetes | d11 | os bilhetes dele colados no Caderno de Sonhos |
| 7 | `mel_contou_sonho_d5` / `viu_caderno_rosa_d3` | d5, d3 | d11 | "Lembra do caderno rosa?" |
| 8 | `queimou_ovo_d0` | prólogo | d14 | a aula de ovo frito |
| 9 | `lado_bolacha` | d1 | d14 | briga de casal: bolacha ou biscoito |
| 10 | `cobriu_caixa_d4` / `elogiou_pao_frances_d0` | d4, prólogo | d16 | a Cida mais mole no interrogatório |
| 11 | `arraia_chuva` | Arraiá | d18 | "Olha a chuva!" na fogueira |
| 12 | `nome_espantalho` | d5 | d18 | o espantalho levado pra praça |
| 13 | `mel_mostrou_caderno` | ★1 | d20 | ela abre na página favorita |

---

### 12.2 Rota Cida · "Massa Madre"

**Arco:** depois de dançar com o B3nny no Arraiá (a vila inteira de queixo caído), a Cida fica mandona e derretida. O carinho dela vem embrulhado em posse: caneca "CLIENTE Nº 1", proibições, celular conferido. A ligação do filho, que quer que ela venda a padaria, acende o medo de ser esquecida. O B3nny precisa mostrar que confiar não é prender, e que a Teimosa, dividida, só cresce. **O desafio mecânico é o contrário das outras rotas:** escolher confiança mesmo quando o Ciúmetro sobe um pouco, e terminar com ciúme < 50.

**Ato 2**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 8 dom | `cida_d08_inicio`, `cida_d08_caneca` | "Escândalo na Vila": todo mundo comenta a dança. A Cida, emburrada e derretida, dá a ele a caneca "CLIENTE Nº 1 — PROPRIEDADE DA DOCE DESTINO" | a caneca (orgulho / piada / vergonha; `caneca_cliente1`) · responder a fofoca do Juvenal |
| 9 seg | `cida_d09_madrugada` | "Quatro da manhã": aula de pão francês com a Cida e o Geraldo. À tarde, a Mel, corada, oferece um bolo "só pra você" | **ingrediente** · **tentação Mel** |
| 10 ter | `cida_d10_novela` | "Noite de novela" na casa dela: paninhos de crochê, a reprise, as fotos do Arlindo. Depois: bilhete #4 | o que dizer do Arlindo · comentar a novela |
| 11 qua | `cida_d11_manha`, `cida_d11_vitrine` | `@reacao`. A Edi oferece bolo de fubá e "meu amor" na floricultura, com a Cida olhando pela vitrine | **tentação Edilaine** · o que fazer depois com a Cida |
| 12 qui | `cida_d12_estrela1` | A Stef chama pro torneio da lan house; a Cida proíbe: "Lá não é lugar pra você." | o convite (aceitar como encontro = **tentação Stef** / como amigo / recusar) · **★1** · um gesto depois |
| 13 sex | `cida_d13_caderninho` | "O caderninho": 40 anos de clientes anotados; o Arlindo escrevia os bilhetes. O Geraldo chama pro karaokê. Noite: bilhete #5 | **tentação Geraldo** · o caderninho (pedir pra ver a própria página / prometer continuar os bilhetes) |
| 14 sáb | `cida_d14_manha`, `cida_d14_baile` | `@reacao`. "Baile da Saudade" no centro comunitário: bolero, o Juvenal com outra senhora, mãos dadas | o jeito de dançar · o fim da noite |

**Ato 3**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 15 dom | `cida_d15_ligacao` | "A ligação do Marcinho": o filho quer que ela venda a padaria e vá pra Curitiba. Ela desaba e exige que o B3nny passe todas as tardes no caixa | consolar · a exigência (topar tudo / negociar / se irritar) |
| 16 seg | `cida_d16_celular` | Ela confere o celular dele e vê a mensagem da Stef: "bora jogar hoje? só nós dois" | responder a Stef (**tentação Stef**) · o celular conferido (limite com carinho / deixar / brigar) |
| 17 ter | `cida_d17_estrela2` | "Promete?", de madrugada, alimentando a Teimosa | **★2** · um gesto depois |
| 18 qua | `cida_d18_saojoao` | São João: ela lembra de dançar com o Arlindo na fogueira e não quer dançar. A Edi faz a simpatia de São João; o Geraldo chama a Cida pra dançar | **tentação Edilaine** · incentivar a Cida a dançar com o Geraldo e o Juvenal (confiança: cida +3, ciume −5) ou segurar ela só pra si (posse: cida +2, ciume −2) · momento a dois |
| 19 qui | `cida_d19_bolo` | "O bolo dos 40": a Mel quer sair pra abrir a confeitaria e a Cida tem medo de perder mais alguém | conselho sobre a Mel · o bolo da festa |
| 20 sex | `cida_d20_climax` | 4h da manhã, véspera da festa: a Cida e a Teimosa. O Geraldo pediu um pedaço pro pão da festa; a Mel, pra loja nova | antes · **★3** · depois |
| 21 sáb | `cida_d21_festa` | Abertura da festa; a Cida de vestido novo | 1 escolha → `checagem_final` |

**Escolhas ★**

| ★ | Situação | Opções |
|---|---|---|
| ★1 · d12 | "Lá não é lugar pra você." | "Sim, senhora." (cida +2, ciume −10, `cida_obedecido`) · **"Eu vou onde eu quiser. Mas eu sempre volto pro café das sete." (cida +8, ciume +3, `cida_limite_com_carinho`)** · "A senhora não manda em mim, Dona Cida!" (cida −6, ciume +8) · "Só vou se a senhora for junto." (cida +3, ciume −4) |
| ★2 · d17 | "Promete que nunca vai embora? Que nunca mais fala com aquela florista?" | "Prometo. Juro de dedinho." (cida +3, ciume −5) · **"Não prometo. Mas a senhora não vai ficar sozinha. Isso eu garanto." (cida +8, ciume +2, `cida_nao_fica_sozinha`)** · "A senhora tá parecendo a vilã da novela." (cida −2, ciume +4) · "Só prometo se a senhora ligar pro Marcinho." (cida +2, `cida_ligou_pro_filho`) |
| ★3 · d20 | "Se eu dividir a Teimosa, ela deixa de ser minha?" | "Guarda só pra senhora. Ninguém precisa saber." (cida +2) · "Me dá que eu cuido dela pra senhora." (cida +1, ciume −3) · **"Divide. Massa madre não diminui: ela multiplica." (cida +10, `cida_aprendeu_a_confiar`)** · "Joga fora e compra fermento de pacote." (cida −8, ciume +10) |

Por que a certa não é óbvia: no ★1, obedecer derruba o Ciúmetro (parece o melhor pra quem vigia o medidor), mas reforça a posse; a certa sobe o ciúme um pouco. No ★3, "eu cuido dela" parece carinho, mas é só trocar o dono.

**Tentações** (todas com `ciume += 8`): d09 Mel (bolo "só pra você") · d11 Edilaine (bolo e "meu amor" na vitrine) · d12 Stef (torneio como encontro) · d13 Geraldo (karaokê a dois) · d16 Stef (mensagem) · d18 Edilaine (simpatia "pra ver com quem você casa") · d11/d14 bilhete.
**Ingrediente (d09):** no fim da aula, ela vai alimentar a Teimosa "sozinha, como sempre". Opção "Posso ver?" → ela mostra e dá "uma colherzinha pra você guardar" → `@ingrediente cida` (cida +2).
**Desconfiança (d15):** `[se flertes_fora >= 2] cida [desconfiada]: Você acha que eu não vejo, criatura? Eu vejo TUDO do caixa.`

**Callbacks (14)**

| # | Variável | Origem | Onde | Como |
|---|---|---|---|---|
| 1 | `elogiou_pao_frances_d0` | prólogo | d08 | "O único que elogiou meu pão de verdade" |
| 2 | `furou_fila_d0` | prólogo | d08 | "E eu vi você furando fila, criatura" |
| 3 | `pontual` ≥ 2 | dias 1, 3, 5 | d09 | "Até que você chega na hora" |
| 4 | `viu_foto_arlindo` | d1/d3 | d10 | as fotos na casa dela |
| 5 | `cobriu_caixa_d4` | d4 | d10 | "Você me deixou ver o final da Herdeira" |
| 6 | `bilhete_animado_d0` / `bilhetes_cida` | prólogo, bilhetes | d13 | "O Arlindo também escrevia assim" |
| 7 | `viu_caderninho_d2` | d2 | d13 | "Você já viu meu caderninho uma vez" |
| 8 | `lado_bolacha == "bolacha"` | d1 | d14 | "No meu tempo era bolacha! Você é dos meus" |
| 9 | dança do Arraiá (`arraia_chuva`) | Arraiá | d14 | "A última vez que dancei foi com você, na chuva" |
| 10 | `sonho_pra_cida_d1` / `pao_coracao == "cida"` | d1, d6 | d15 | "Você me deu o sonho... o pão de coração..." |
| 11 | `acalmou_cida_d4` | d4 | d15 | "Você me acalmou no dia da maquininha" |
| 12 | `foto_quadrilha_d5` | d5 | d18 | as fotos dela com o Arlindo na fogueira |
| 13 | `nome_espantalho` | d5 | d19 | o espantalho guardado no estoque "pra próxima festa" |
| 14 | `achou_ingrediente_cida` / `cida_limite_com_carinho` | d09, ★1 | d20 | "Você já tem um pedacinho dela" / "você sempre voltou pro café das sete" |

---

### 12.3 Rota Geraldo · "Fermento no Coração"

**Arco:** dançaram quadrilha juntos e a vila aplaudiu; o Geraldo está radiante e com medo ("foi só uma dança, né?"). O Renan reaparece pedindo uma segunda chance "discreta, igual antes". O Geraldo precisa ser escolhido em público. O B3nny escreve o segundo verso de "Fermento no Coração" e, no clímax, sobe no palco do Bar do Tião.

**Ato 2**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 8 dom | `geraldo_d08_inicio`, `geraldo_d08_cozinha` | "Quadrilha a dois": a vila comenta com carinho (o Juvenal: "no meu tempo não podia, e que bom que agora pode"). A Cida: "Geraldo, você roubou meu cliente!" O Geraldo, radiante e cauteloso: "Foi só uma dança, né?" | responder ("foi mais que uma dança" / "foi só uma dança" / trocadilho) · a Cida (válvula) |
| 9 seg | `geraldo_d09_sova` | "Sova, Coração" às 4h, a música inteira. À tarde, a Stef chama pra uma ranqueada "só nós dois" | cantar junto · **tentação Stef** |
| 10 ter | `geraldo_d10_caixa`, `geraldo_d10_noite` | A Cida "sequestra" o B3nny pro caixa ("pra não ficar no meio da massa"); o Geraldo fica tristinho. Noite: bilhete #4 | ajudar a Cida (válvula) / voltar pra cozinha · mensagem pro Geraldo |
| 11 qua | `geraldo_d11_manha`, `geraldo_d11_renan` | `@reacao`. O Renan compra pão; o Geraldo congela e derruba uma bandeja | abordar o Renan / cuidar do Geraldo / piada pra quebrar o gelo · depois, na câmara fria |
| 12 qui | `geraldo_d12_biscoito`, `geraldo_d12_estrela1` | A Mel dá ao B3nny um biscoito de coração que "sobrou do Dia dos Namorados". Depois do fechamento, o Geraldo conta a história do Renan | **tentação Mel** · **★1** · um gesto depois |
| 13 sex | `geraldo_d13_queijo` | "O queijo da Tia Nena" chegou do interior e a Cida não pode ver (queijo de fora é ofensa ao pão dela). Noite: bilhete #5 | **ingrediente** · onde esconder o queijo (atrás da margarina / dentro de um saco de farinha, callback do vexame / na bolsa do B3nny) |
| 14 sáb | `geraldo_d14_manha`, `geraldo_d14_feira` | `@reacao`. Feira de sábado de mãos dadas; o Geraldo solta a mão quando vê um vizinho | quando ele solta (segurar de novo / perguntar / fingir que não viu; `soltou_a_mao_d14`) · o fim do passeio |

**Ato 3**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 15 dom | `geraldo_d15_nice` | A Dona Nice no viva-voz convida o B3nny pro almoço "quando o Geraldo criar coragem". A Edi pede ajuda com as flores "e um cafezinho, meu amor" | a Dona Nice · **tentação Edilaine** |
| 16 seg | `geraldo_d16_renan` | O Renan pede uma segunda chance "discreta, igual antes" e o Geraldo conta pro B3nny | reação (ciúme / apoio / silêncio) · o que dizer do "discreto" |
| 17 ter | `geraldo_d17_estrela2` | De madrugada, forno ligado: "Se eu te pedir a mão no meio da praça, você dá?" | **★2** · um gesto depois |
| 18 qua | `geraldo_d18_saojoao` | São João: o Geraldo canta na fogueira; a Stef chama o B3nny pra quadrilha improvisada; a Cida no banco | **tentação Stef** · válvula Cida · momento com o Geraldo |
| 19 qui | `geraldo_d19_verso` | Ensaio de "Fermento no Coração" pro karaokê especial; o Geraldo pede ao B3nny, que "escreve", o segundo verso | o estilo do verso (`verso_geraldo`: `romantico`, `engracado`, `padaria`) · o ensaio |
| 20 sex | `geraldo_d20_climax` | Karaokê especial no Bar do Tião, a vila inteira (e o Renan) na plateia. O Geraldo congela no palco olhando pro B3nny | antes · **★3** · depois |
| 21 sáb | `geraldo_d21_festa` | Abertura da festa; o Geraldo assando o pão da festa | 1 escolha → `checagem_final` |

**Escolhas ★**

| ★ | Situação | Opções |
|---|---|---|
| ★1 · d12 | A história do Renan | "Que covarde! Me passa o endereço dele." (geraldo +2: ele ri, mas o momento vira do B3nny) · **"Obrigado por me contar. Tô aqui, pode continuar." (geraldo +8, `geraldo_foi_ouvido`)** · "Talvez ele não estivesse pronto..." (geraldo −4) · "Quer que eu cante uma música pra você? Eu canto mal." (geraldo +3) |
| ★2 · d17 | "Se eu te pedir a mão no meio da praça?" | **"Dou a mão, o braço e o pão de queijo. Na praça, no palco, onde for." (geraldo +8, `geraldo_mao_na_praca`)** · "Claro, mas quem sabe primeiro num lugar mais tranquilo?" (geraldo −5: ecoa o Renan) · "Na praça? Só se for na frente da Dona Cida, pra ela ter um troço." (geraldo +3, ciume +5) · "Pra que esperar a praça? Me dá a mão aqui." (geraldo +4) |
| ★3 · d20 | O Geraldo congelado no palco | **subir no palco e cantar com ele, desafinado mesmo, de mãos dadas (geraldo +10, `assumiu_em_publico`)** · gritar "VAI, GERALDO!" da plateia (geraldo +2) · mandar um bilhete anônimo pelo Tião: "alguém aqui te ama" (geraldo −6: segredo, a ferida dele) · fingir uma queda de energia pra salvar ele (geraldo −2) |

Por que a certa não é óbvia: no ★2, a certa é um trocadilho (parece piada); no ★3, o bilhete anônimo parece romântico e é exatamente o que machuca.

**Tentações:** d09 Stef (ranqueada a dois) · d12 Mel (biscoito de coração) · d15 Edilaine (cafezinho) · d18 Stef (quadrilha improvisada) · d11/d14 bilhete.
**Válvulas da Cida:** d08, d10, d18, d21.
**Ingrediente (d13):** "Ajudar a contrabandear o queijo da Tia Nena pra câmara fria sem a Cida ver" (cena de espionagem cômica) → `@ingrediente geraldo` (geraldo +2).
**Desconfiança (d16):** `[se flertes_fora >= 2] geraldo [serio]: Eu vi você ontem... É impressão minha, meu bem?`

**Callbacks (14)**

| # | Variável | Origem | Onde | Como |
|---|---|---|---|---|
| 1 | `trocadilhos` ≥ 3 | o jogo todo | d08 | "Você é o único que me acompanha nos trocadilhos" |
| 2 | `pao_coracao == "geraldo"` | d6 | d08 | o pão de coração guardado no congelador "de lembrança" |
| 3 | `cantou_junto_d0` | prólogo | d09 | "Você cantou comigo no primeiro dia!" |
| 4 | `sovou_massa_d1` | d1 | d09 | "Ainda sova igual quem sova briga" |
| 5 | `convite_karaoke_d2` / `foi_karaoke_d5` | d2, d5 | d10 | "Você foi no karaokê aquela quinta" |
| 6 | `chorou_junto_d3` | d3 | d12 | "Você chorou comigo aquele dia" |
| 7 | `carregou_farinha_d3` | d3 | d13 | "Não vai derrubar o queijo igual a farinha!" |
| 8 | `lado_bolacha == "muro"` | d1 | d14 | "Você também ama os dois?" |
| 9 | `visitou_geraldo_d06` | d6 | d14 | o filme romântico do Dia dos Namorados |
| 10 | `receita_nice_d4` | d4 | d15 | a Dona Nice: "Foi você que comeu cinco pão de queijo?" |
| 11 | `geraldo_foi_ouvido` | ★1 | d16 | "Você me ouviu quando eu precisei" |
| 12 | `arraia_chuva` | Arraiá | d18 | a poça do Arraiá |
| 13 | `nome_espantalho` | d5 | d18 | o espantalho de plateia no São João |
| 14 | `achou_ingrediente_geraldo` / `verso_geraldo` | d13, d19 | d21 e Final 3 | o pão de queijo da Tia Nena na festa; o verso que ele escreveu |

---

### 12.4 Rota Stef · "Player 2"

**Arco:** a Stef jura que a quadrilha "foi um coop casual". Entre ranqueadas, RPG e o protótipo *Bolacha ou Biscoito*, a pose de "não sou como as outras" vai rachando. A Mel, que admira a Stef em segredo, pede ao B3nny pra aprender o jogo. No clímax, a final da Copa Pixel Point: ganhar sozinho ou passar o controle pra Mel.

**Ato 2**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 8 dom | `stef_d08_inicio`, `stef_d08_padaria` | "Coop casual": ela jura que não foi um encontro. Na padaria, a Mel cumprimenta a Stef com carinho e ela trava | "foi um encontro sim" / "claro, coop" / trocadilho · incentivar a Stef a responder a Mel com gentileza |
| 9 seg | `stef_d09_treino` | Treino de *Pancadaria Celestial*; um adulto chama a Stef de "tampinha". De manhã, o Geraldo convidou o B3nny pro karaokê ("vem cantar comigo, meu fermento") | **tentação Geraldo** · reagir ao "tampinha": "ela responde no jogo" (respeito; ela destrói o cara) / brigar por ela / ignorar |
| 10 ter | `stef_d10_prototipo`, `stef_d10_noite` | *Bolacha ou Biscoito: O Jogo*, versão nova; o PC 07 trava. Noite: bilhete #4 | opinião sobre o jogo · **ingrediente** |
| 11 qua | `stef_d11_manha`, `stef_d11_climao` | `@reacao`. "Climão na padaria": a Stef solta uma de "pick me" e a Mel fica magoada; a Cida reclama que a lan house "rouba" o B3nny | o climão (defender a Mel com gentileza / rir / mediar) · válvula Cida |
| 12 qui | `stef_d12_entrega`, `stef_d12_estrela1` | A Edi pede ajuda numa entrega "e um abraço de agradecimento". No terraço da lan house, a Stef diz "eu não sou como as outras" pela décima vez | **tentação Edilaine** · **★1** · um gesto depois |
| 13 sex | `stef_d13_rpg` | Sessão de *Lendas de Farinhópolis*: a Stef joga de paladina anã e brinca com a própria altura, nos termos dela. Noite: bilhete #5 | a jogada do personagem (callback `classe_rpg`) · depois da sessão |
| 14 sáb | `stef_d14_manha`, `stef_d14_sorvete` | `@reacao`. "O encontro que não era encontro": sorvete na praça; ela admite que é um encontro | o sabor (o dela é morango, igual ao da Mel) · o fim do encontro |

**Ato 3**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 15 dom | `stef_d15_copa` | A Copa Pixel Point é anunciada (duplas, sexta). A Stef chama o B3nny de "Player 2". Depois, a Mel pede, como amiga, pra ele ensinar o jogo: quer conversar com a Stef e tem vergonha | aceitar ser Player 2 · o pedido da Mel (ensinar como amigo → `ensinou_mel_a_jogar` / transformar em flerte → **tentação Mel** / recusar) |
| 16 seg | `stef_d16_ciume` | A Stef vê o B3nny treinando com a Mel: "Claro. A Mel. Todo mundo prefere a Mel." O Juvenal já contou pra Cida | explicar a verdade / mentir / ficar na defensiva · válvula Cida (fofoca) |
| 17 ter | `stef_d17_estrela2` | No terraço, de noite: "a anã do 3º B", a história da escola | **★2** · um gesto depois |
| 18 qua | `stef_d18_saojoao` | São João: a Stef ganha a pescaria e não sabe o que fazer com o prêmio (um bichinho de pelúcia); o Geraldo chama pra quadrilha; a Cida no banco | **tentação Geraldo** · sugerir dar o prêmio pra Mel (semente da paz) · válvula Cida |
| 19 qui | `stef_d19_cafe` | "Café com açúcar": ela confessa que odeia café preto. Ele faz um café doce pra ela (com o mascavo, se achou o ingrediente) | a confissão · o café (`cafe_doce_d19`) |
| 20 sex | `stef_d20_climax` | Final da Copa contra os Irmãos Turbo, que provocam a Stef. Na plateia, a Mel com um cartaz "VAI STEF ♥". Último round | antes · **★3** · depois |
| 21 sáb | `stef_d21_festa` | Abertura da festa; a Stef montando o som | 1 escolha → `checagem_final` |

**Escolhas ★**

| ★ | Situação | Opções |
|---|---|---|
| ★1 · d12 | "Eu não sou como as outras garotas." | "Verdade. Você é muito mais legal que a Mel." (stef +3, mel −3, `stef_rivalidade`) · **"Você não precisa ser diferente das outras pra ser especial." (stef +8, `stef_especial_sem_comparar`)** · "Ninguém é. Isso é tipo 'não sou como os outros pães'." (stef +2, `trocadilhos += 1`) · "Tá, mas quem são 'as outras'? Me apresenta." (stef +1) |
| ★2 · d17 | "A anã do 3º B" | "Quer que eu descubra quem foi e mande um e-mail bem educado?" (stef +3) · **"Comigo você não precisa ser durona. Pode ser só a Stef." (stef +8, `stef_mostrou_vulnerabilidade`)** · "Mas isso já passou, né? Supera." (stef −6) · "Eu também fui zoado. Por causa do 3 no nome." (stef +2) |
| ★3 · d20 | Último round da final | jogar com tudo e tentar ganhar sozinho por ela (stef +2) · **passar o controle pra Mel: "Ela treinou escondido. Por você." (stef +10, `stef_fez_as_pazes_com_mel`)** · responder as provocações no microfone (stef +1) · desistir e levar a Stef pra tomar sorvete (stef −3) |

Resultado do ★3 certo: com `ensinou_mel_a_jogar`, a dupla Stef + Mel ganha; sem, perde gloriosamente e as duas riem juntas (a paz vale mais que o troféu, e a Stef aprende a perder).
Por que a certa não é óbvia: no ★1, concordar faz a Stef sorrir na hora e o afeto sobe, mas alimenta a rivalidade; no ★3, a opção "heroica" é ganhar por ela.

**Tentações:** d09 Geraldo (karaokê) · d12 Edilaine (abraço de agradecimento) · d15 Mel (transformar a aula em flerte) · d18 Geraldo (quadrilha) · d11/d14 bilhete.
**Válvulas da Cida:** d11, d16, d18, d21 (a lan house fica longe: é a rota de ciúme mais baixo).
**Ingrediente (d10):** "Abrir o gabinete do PC 07" → dezenas de sachês de açúcar mascavo; "ISSO NÃO É MEU." (é) → `@ingrediente stef` (stef +2).
**Desconfiança (d16):** `[se flertes_fora >= 2] stef [irritada]: E não é só a Mel, né? Eu sou dev, B3nny. Eu leio log.`

**Callbacks (15)**

| # | Variável | Origem | Onde | Como |
|---|---|---|---|---|
| 1 | `discutiu_games_d0` | prólogo | d08 | "Você foi o primeiro a falar de jogo comigo aqui" |
| 2 | `jogou_stef_d1` | d1 | d09 | "Você perdeu 47 vezes no primeiro dia" |
| 3 | `patinho_de_borracha_d2` | d2 | d10 | "Meu patinho de borracha oficial" |
| 4 | `jogo_da_stef_d4` + `lado_bolacha` | d4, d1 | d10 | a facção dele no jogo dela |
| 5 | `dividiu_sonho_stef_d1` | d1 | d11 | a Mel: "Você dividiu o sonho com ela, né?" |
| 6 | `defendeu_mel_d2` / `riu_com_stef_d2` | d2 | d11 | o climão lembra a primeira treta |
| 7 | `resposta_rant` | d5 | d12 | "Daquela vez você me perguntou por que eu me comparo..." |
| 8 | `classe_rpg` | d3 | d13 | o personagem dele na mesa |
| 9 | `visitou_stef_d06` | d6 | d14 | a skin do evento de casal |
| 10 | `ajudou_stef_maquininha_d4` | d4 | d15 | "Você me levou a sério no dia da maquininha" |
| 11 | `stef_especial_sem_comparar` | ★1 | d16 | "Você disse que eu não precisava ser diferente..." |
| 12 | `arraia_chuva` | Arraiá | d18 | a poça do Arraiá |
| 13 | `nome_espantalho` | d5 | d18 | o espantalho de "torcida" |
| 14 | `lembrou_cafe_sem_acucar` / `mentiu_cafe_d0` | d3, prólogo | d19 | "Você lembrou do meu café... e eu odeio ele" / "você mentiu que também tomava!" |
| 15 | `achou_ingrediente_stef` / `ensinou_mel_a_jogar` | d10, d15 | d19, d20 | o café com mascavo; a Mel sabendo jogar |

---

### 12.5 Rota Edilaine · "Recheio de Amor"

**Arco:** a Edi cuida de todo mundo e não deixa ninguém cuidar dela. Depois da quadrilha, entrega um bolo inteiro e o coração em causos. O ex aparece comprando flores pra namorada nova; o aniversário dela (dia 19) é segredo; ela fica gripada e não para. O B3nny aprende a cuidar de quem cuida e devolve a ela a frase dela mesma.

**Ato 2**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 8 dom | `edilaine_d08_inicio`, `edilaine_d08_bolo` | "Bolo inteiro": um bolo de fubá inteiro ("você dança igual o meu tio Zico: mal, mas com alma"). A Cida pela vitrine: "aquela florista oferecida!" | o bolo (dividir com a vila / comer sozinho / levar um pedaço pra Cida: boa pras duas) · a Cida (válvula) |
| 9 seg | `edilaine_d09_casamento` | Encomenda de casamento: 200 arranjos; ela não deixa ninguém ajudar. A Mel oferece um sonho "de graça, só pra você" | insistir em ajudar / respeitar / ajudar escondido · **tentação Mel** |
| 10 ter | `edilaine_d10_galpao`, `edilaine_d10_noite` | Antes, a Cida chama o B3nny pro caixa "conferir troco". À noite, "Forró do Galpão": ele pisa no pé dela. Depois: bilhete #4 | válvula Cida · a dança |
| 11 qua | `edilaine_d11_manha`, `edilaine_d11_jessica` | `@reacao`. Videochamada com a Jéssica; depois, a Edi saudosa. A Stef manda "ranqueada agora? só nós dois" | o que dizer depois da chamada · **tentação Stef** |
| 12 qui | `edilaine_d12_estrela1` | Ela passou o dia sem comer, dando bolo pra todo mundo. O Geraldo chama o B3nny pro karaokê | **tentação Geraldo** · **★1** · um gesto depois |
| 13 sex | `edilaine_d13_valdir` | O Valdir compra flores pra namorada nova; a Edi ri, mas dói. Noite: bilhete #5 | reagir ao Valdir · depois, com a Edi |
| 14 sáb | `edilaine_d14_manha`, `edilaine_d14_quintal` | `@reacao`. Tarde no quintal dela: horta, capuchinhas, cadeira de fio; mãos dadas | a horta · o fim da tarde |

**Ato 3**

| Dia | Nós | Cena | Escolhas |
|---|---|---|---|
| 15 dom | `edilaine_d15_segredo` | O Juvenal conta que o aniversário da Edi é quinta e ela nunca comemora. A Cida desconfia do cochicho | o segredo (guardar / contar pra Mel e o Geraldo / perguntar pra Edi) · válvula Cida |
| 16 seg | `edilaine_d16_gripe` | A Edi gripada e trabalhando; nuvem de chuva chegando | a canja (`canja_d16`: ele mesmo / o Geraldo / a Mel) · **ingrediente** |
| 17 ter | `edilaine_d17_estrela2` | "Eu não sou mulher de ganhar flor. Eu sou mulher de dar flor." | **★2** · um gesto depois |
| 18 qua | `edilaine_d18_saojoao` | São João: a Edi dança forró com a vila inteira; o Geraldo faz uma serenata pro B3nny "de brincadeira"; a Cida no banco | **tentação Geraldo** · válvula Cida · forró com a Edi |
| 19 qui | `edilaine_d19_aniversario` | O aniversário secreto: surpresa ou não? | organizar a surpresa (`aniversario_surpresa_d19`; com quem) · o presente |
| 20 sex | `edilaine_d20_climax` | Véspera da festa: a Edi sozinha na floricultura fazendo 40 arranjos pros 40 anos da Cida, exausta, com um corte no dedo. "Tá tudo bem, meu amor, vai descansar." | antes · **★3** · depois |
| 21 sáb | `edilaine_d21_festa` | Abertura da festa, decorada pela Edi | 1 escolha → `checagem_final` |

**Escolhas ★**

| ★ | Situação | Opções |
|---|---|---|
| ★1 · d12 | Ela não comeu nada o dia inteiro | "Você devia se cuidar mais, Edi." (edilaine −2: "Ai, meu amor, eu tô ótima") · **fazer um misto quente pra ela, mesmo sem saber cozinhar (edilaine +8, `edilaine_foi_cuidada`; ele queima, ela come tudo rindo e chorando)** · comprar um sonho da Mel pra ela (edilaine +3, mel +1) · "Me dá um pedaço desse bolo aí?" (edilaine +1: ela adora dar, mas é o padrão de sempre) |
| ★2 · d17 | "Eu sou mulher de dar flor" | **[se muda_regada >= 3] o Solzinho florido: "Você plantou. Eu só reguei." (edilaine +10)** · **[se tem_muda and muda_regada < 3] o Solzinho meio murcho: "Eu tentei, juro." (edilaine +7)** · **[se not tem_muda] comprar a flor mais bonita da loja dela pra dar a ela (edilaine +5)** · "Você merece flor todo dia, Edi." (edilaine +1) · "Florista ganhar flor é igual padeiro ganhar pão." (edilaine −2) · "O seu ex era um bobo." (edilaine +2). As três em negrito gravam `edilaine_ganhou_flor`, e só uma delas aparece |
| ★3 · d20 | "Tá tudo bem, meu amor, vai descansar." | "Tá bom. Boa noite, Edi." (edilaine −3) · **puxar uma cadeira: "Senta aqui e me conta tudo." (edilaine +10, `edilaine_aceitou_cuidado`)** · chamar a Mel, o Geraldo e a Stef pra ajudar (edilaine +3) · "Você é forte. Você dá conta." (edilaine −2) |

Por que a certa não é óbvia: no ★1, um doce pronto parece mais sensato que um misto queimado; no ★3, chamar ajuda parece prático, mas o que ela precisa é ser cuidada por alguém que fica.

**Tentações:** d09 Mel (sonho "só pra você") · d11 Stef (ranqueada a dois) · d12 Geraldo (karaokê) · d18 Geraldo (serenata) · d11/d14 bilhete.
**Válvulas da Cida:** d08, d10, d15, d18, d21 (a floricultura fica do lado: é a rota de ciúme mais alto).
**Ingrediente (d16):** "Ficar pra colher as capuchinhas antes da chuva (e me molhar todo)" → `@ingrediente edilaine` (edilaine +2).
**Desconfiança (d18):** `[se flertes_fora >= 2] edilaine [saudosa]: Ai, meu amor... eu conheço esse olhar. Já fui casada com ele.`

**Callbacks (14)**

| # | Variável | Origem | Onde | Como |
|---|---|---|---|---|
| 1 | `deu_bom_dia_edi_d0` | prólogo | d08 | "Você me deu bom-dia no primeiro dia, bem alto" |
| 2 | `coroa_de_flores_d5` | d5 | d08 | a coroa do Arraiá pendurada na parede dela |
| 3 | `aprendeu_forro_d3` | d3 | d10 | "Continua pisando no mesmo pé!" |
| 4 | `ouviu_causo` | d1/d3 | d11 | "Você é o único que ouve meus causos até o fim" |
| 5 | `falou_da_jessica_d2` | d2 | d11 | "Você perguntou da Jéssica uma vez. Ninguém pergunta." |
| 6 | `pressa` ≥ 2 | Ato 1 | d12 | "Você vive com pressa, meu amor" |
| 7 | `defendeu_edi_d4` | d4 | d13 | "Você me defendeu daquele cliente sem educação" |
| 8 | `visitou_edilaine_d06` | d6 | d14 | o buquê de sobras do Dia dos Namorados |
| 9 | `pao_coracao == "edilaine"` | d6 | d15 | o pão de coração que ele deu |
| 10 | `edilaine_foi_cuidada` | ★1 | d16 | "Aquele misto queimado..." |
| 11 | `aceitou_flor_d0` / `mentiu_alergia_d0` | prólogo | d17 | "Você não era alérgico, meu amor?" |
| 12 | `tem_muda` / `muda_regada` | Ato 1 | d17 | o Solzinho |
| 13 | `arraia_chuva` e `nome_espantalho` | Arraiá, d5 | d18 | a poça e o espantalho no São João |
| 14 | `achou_ingrediente_edilaine` | d16 | Final 5 | pétalas de capuchinha no bolo torto |

---

## 13. Reações do bilhete e extras

Arquivos `roteiro/extras/reacoes_bilhete.dlg` (meta **135 falas / 25 escolhas**) e `roteiro/extras/extras.dlg` (meta **15 falas / 7 escolhas**). Juntos: o bloco "Reações do bilhete e extras" da tabela do pedido (150 falas; 32 escolhas + 3 que foram pro Final 7, ver seção 15).

### 13.1 Reações (25 nós)

Todo nó segue o mesmo molde e termina em `@voltar`:

```
== reacao_d03_stef
@efeito {stef += 3; ciume += 3}
@mostrar stef convencida centro
stef [convencida]: "Save", "combo", "respawn"... Esse bilhete foi escrito pra mim. Admite.
> Ela segurava o bilhete como quem segura um troféu.
? (O que eu digo?)
* Fui eu. Escrevi pensando em você. {stef += 1; ciume += 1}
    stef [corada]: ...GG. Digo. Tanto faz. Obrigada.
* Foi o algoritmo do pão. {stef += 1}
    stef [empolgada]: Algoritmo do pão? Eu respeito.
@esconder stef
@voltar
```

| Dia da reação | Bilhete | Onde | Tom | Nós | Falas · escolhas |
|---|---|---|---|---|---|
| 3 | #1 | manhã na padaria | surpresa: quem escreveu isso? o vencedor fica orgulhoso ou envergonhado | `reacao_d03_<id>` ×5 | 5 · 1 cada |
| 5 | #2 | manhã na padaria | pessoal: o vencedor conta por que a palavra mexeu com ele | `reacao_d05_<id>` ×5 | 5 · 1 cada |
| 7 | #3 | no Arraiá | o vencedor procura o B3nny na festa (uma dica pra quadrilha) | `reacao_d07_<id>` ×5 | 5 · 1 cada |
| 11 | #4 | manhã, dentro da rota | se o vencedor é a rota: romântico; se não: **tentação**; se é a Cida fora da rota dela: válvula | `reacao_d11_<id>` ×5 | 6 · 1 cada |
| 14 | #5 | manhã, dentro da rota | igual ao dia 11, com callback do dia 11 | `reacao_d14_<id>` ×5 | 6 · 1 cada |

Nos dias 11 e 14, a parte que muda com a rota usa linhas `[se rota == "<id>"]`. Exemplo de opção de tentação: `* [se rota != "stef"] Aceitar o convite dela pra jogar a dois. {flertes_fora += 1; stef += 2; tentacao_stef_d11 = true}`. Sempre há uma opção que recusa com jeito.

### 13.2 Extras (8 nós)

| Nó | Quando é chamado | O que acontece | Falas · escolhas |
|---|---|---|---|
| `extra_fofoca_1`, `_2`, `_3` | manhã seguinte a uma tarde na Pixel Point (Ato 1), uma vez cada | o Seu Juvenal conta pra Cida que viu o B3nny na lan house; ele nega, confirma ou suborna o Juvenal com uma coxinha | 3 · 1 cada |
| `extra_alerta_ciume_50` | primeira manhã com `ciume >= 50` | a Cida afia o rolo de macarrão olhando pra ele | 2 · 1 |
| `extra_alerta_ciume_75` | primeira manhã com `ciume >= 75` | a Cida abre o caderninho e anota alguma coisa, devagar | 2 · 1 |
| `extra_farofa` | manhã do dia 2, se o Farofa estiver dormindo no saco de farinha | fazer carinho (a Cida finge que não viu, mas gosta) ou dar um pedaço de pão | 1 · 1 |
| `extra_solzinho` | tarde da floricultura nos dias 2–6, `[se not tem_muda]` (no dia 1 a muda vem na própria cena) | a Edi dá a muda de girassol (`tem_muda = true`) e ensina a regar | 3 · 0 |
| `extra_pos_final7` | prólogo, se `p_final7_visto` | a Cida olha pra tela: "Você de novo, $usuario? Hum. Entra, que o pão tá saindo." | 1 · 1 |

---

## 14. Os 7 finais

Checados no fim do dia 21 pelo nó `checagem_final` (seção 8.5). Todo final mostra uma CG exclusiva (`@cg`), a tela "Final X/7 — Nome" (`@final`) e entra na Galeria. Depois de cada final rodam os créditos (dá pra pular).

| # | Final | Arquivo | Condição | Falas |
|---|---|---|---|---|
| 1 | Sonho de Padaria (Mel) | `finais/final1_mel.dlg` | rota Mel, `mel >= 70`, `mel_acreditou_no_sonho` | 40 |
| 2 | Massa Madre (Dona Cida) | `finais/final2_cida.dlg` | rota Cida, `cida >= 70`, `ciume < 50`, `cida_aprendeu_a_confiar` | 40 |
| 3 | Fermento no Coração (Geraldo) | `finais/final3_geraldo.dlg` | rota Geraldo, `geraldo >= 70`, `assumiu_em_publico` | 40 |
| 4 | Player 2 (Stef) | `finais/final4_stef.dlg` | rota Stef, `stef >= 70`, `stef_fez_as_pazes_com_mel` | 40 |
| 5 | Recheio de Amor (Edilaine) | `finais/final5_edilaine.dlg` | rota Edilaine, `edilaine >= 70`, `edilaine_aceitou_cuidado` | 40 |
| 6 | Pão Dormido (final ruim) | `finais/final6_pao_dormido.dlg` | qualquer outro caso: sem rota, afeto < 70, flag da rota faltando, `pego_no_flagra` ou `ciume >= 90`. Variações "sozinho" e "flagra" | 40 |
| 7 | A Receita Secreta (secreto) | `finais/final7_secreto.dlg` | finais 1 a 5 vistos + os 5 ingredientes → o próximo Novo Jogo começa "com defeito" | 110 (3 escolhas) |

### 14.1 Finais bons (1 a 5)

Todos acontecem na Festa de 40 anos da Doce Destino, usam as flags ★1/★2 e o ingrediente da rota como callbacks e terminam com no máximo um beijo leve.

| # | Resumo | CG (`assets/cgs/`) |
|---|---|---|
| 1 | A Mel, tremendo, conta pra Cida sobre a loja. A Cida faz uma pausa dramática, diz "Ô, criatura..." e revela que já sabia ("eu vejo tudo do caixa"): ela é a primeira cliente da *Sonhos da Mel* e dá um pote da Teimosa pra loja nova. Sob as bandeirinhas, a Mel e o B3nny dividem um sonho e um beijo rápido | `final_1.png`: fachada rosa da *Sonhos da Mel*, os dois com um sonho na mão |
| 2 | A Cida distribui potes da Teimosa com laço pra vila inteira ("massa madre não é de ninguém, é de quem alimenta"); anuncia que vai tirar os domingos de folga pela primeira vez em 40 anos; liga pro Marcinho (se `cida_ligou_pro_filho`). Dança bolero com o B3nny: "Pode ir pra onde quiser, criatura. Só volta pro café das sete." "Sete em ponto." Beijo na testa | `final_2.png`: os dois dançando entre potes de massa madre |
| 3 | O Geraldo canta "Fermento no Coração" e chama o B3nny pro palco; a vila canta o refrão; a Dona Nice chora na videochamada; o Renan vai embora com um aceno (ponto final, sem raiva). "Você me escolheu na frente de todo mundo." Beijo | `final_3.png`: palco, dois microfones, chuva de confete de farinha |
| 4 | A Stef e a Mel tocam juntas a barraca de pescaria (amigas). A Stef pede um café com açúcar em voz alta, na frente de todo mundo. Dá ao B3nny um controle com laço: "Player 2. Pra sempre. Ou até o servidor cair." Beijo rápido "tático" | `final_4.png`: sofá da Pixel Point, dois controles; a Mel ao fundo com o cartaz "VAI STEF" |
| 5 | A festa toda decorada pela Edi, mas desta vez alguém fez algo pra ela: o B3nny (com a Mel e o Geraldo) preparou um bolo torto, "recheio de amor", com pétalas de capuchinha. A Jéssica na videochamada. A Edi senta e deixa que sirvam ela. Forró e beijo | `final_5.png`: a Edi gargalhando com o bolo torto e o Solzinho florido |

### 14.2 Final 6 · Pão Dormido

| Nó | Variação | Resumo | Falas |
|---|---|---|---|
| `final6_sozinho` | sozinho | A festa segue; cada um ocupado ou acompanhado. O B3nny sentado no degrau da padaria com um pão dormido. Linhas `[se rota == "..."]` dizem, com delicadeza, o que faltou (uma por rota; a do espantalho tem o $nome_espantalho de companhia). A Cida senta do lado: "Pão dormido também serve, criatura. Vira torrada." (esperança, convite pra jogar de novo) → `@cg final_6` · `@final 6 sozinho` | 20 |
| `final6_flagra` | flagra | Na festa, os tentados comparam histórias ("Ele disse que EU era o fermento do dia dele!"). A Cida abre o caderninho de fiado, agora "caderninho de flagra", e lê tudo o que viu do caixa (callbacks de `furou_fila_d0` e das `tentacao_*`). A festa vira as costas. Com ciúme ≥ 90 e sem flertes, o caderninho lista as tardes que ele passou longe dela → `@cg final_6_flagra` · `@final 6 flagra` | 20 |

Tom: tristinho e engraçado, nunca cruel. Ninguém é humilhado; o B3nny só fica sem ninguém naquela noite.

### 14.3 Final 7 · A Receita Secreta

Gatilho: seção 5.10. A Dona Cida descobre que vive num jogo e fica com ciúme **do próprio jogador**, por ter jogado as outras rotas. Comédia, sem terror, sem temas sombrios, sem efeito destrutivo de verdade.

| Nó | Fundo · música | O que acontece | Falas · escolhas |
|---|---|---|---|
| `final7_inicio` | `casa_b3nny_manha` · `tranquila` → `glitch` | O prólogo começa normal ("Meu nome é B3nny. Sim, com 3...") e trava, repetindo a frase. A Cida aparece *dentro da kitnet* (onde nunca esteve): "De novo essa história do cartório, criatura? Eu já ouvi CINCO vezes." | 15 · 0 |
| `final7_caixa` | `caixa_manha` com `@glitch tela` | Todas as plaquinhas viram "CIDA" (`@glitch nomes`); os botões do menu rápido viram "Cidar" (`@glitch menu`); o Ciúmetro estoura em "999" (`@glitch ciumetro`). Ela fala direto com quem joga: "Não você, B3nny. Você aí. $usuario." Ela lembra a ordem dos finais ("a primeira foi a Mel, né? Eu anotei no caderninho"; usa `p_primeiro_final`) e diz que achou os saves "numa pasta chamada user". Escolha 1: as três opções dizem "Ficar com a Dona Cida" | 25 · 1 |
| `final7_camara_fria` | `camara_fria_noite` | Ela trancou todo mundo na câmara fria "com cobertor e pão de queijo, que eu não sou monstro". Vozes pela porta: o Geraldo canta pra esquentar, a Edi acha "aconchegante", a Mel pergunta se a Cida está bem, e a Stef: "Eu tô vendo o código daqui! Ela editou o arquivo do roteiro!" Escolha 2: a Stef "hackeia" as opções, que mudam uma por uma até aparecer "Abrir a câmara fria" | 25 · 1 |
| `final7_receita` | `cozinha_madrugada` · `festa` (baixinho) | Todo mundo sai, com frio e rindo. Juntos, fazem A Receita Secreta com os 5 ingredientes: cada um entrega o seu com uma fala que lembra o próprio final. A Cida entende que a receita é a família que ela tem medo de perder e nunca vai perder: "Ninguém esquece a senhora, Dona Cida. A senhora é a massa madre de todo mundo." Escolha 3: o que o jogador diz pra ela ("Eu joguei todas as rotas porque queria conhecer todo mundo" / "Eu sempre voltei pra padaria" / "Desculpa, Dona Cida"), todas `{ciume = 0}` | 30 · 1 |
| `final7_festa` | `arraia_noite` · `festa` | A grande festa na padaria, o B3nny cercado pela família que escolheu. A Cida, pra tela: "Pode jogar de novo, $usuario. Mas volta pra comprar pão, viu?" → `@cg final_7` · `@final 7` | 15 · 0 |

**Efeitos de quarta parede** (implementados na Fase 5, todos reversíveis e só visuais):

| Efeito | Comando |
|---|---|
| Tela tremida/rasgada por instantes | `@glitch tela` |
| Todas as plaquinhas mostram "CIDA" | `@glitch nomes` |
| Botões do menu rápido com nomes trocados | `@glitch menu` |
| Ciúmetro estourado em "999" | `@glitch ciumetro` |
| Título da janela vira "Doki Doki Padaria! — a Cida tá vendo" | `@glitch titulo` |
| A Cida em close, maior que a tela | `@mostrar cida ciumenta close` |
| Nome do jogador | `$usuario` (nome de usuário do sistema ou "jogador") |
| Linha que repete e trava | texto repetido + `@glitch texto` |

**Limites de segurança:** não apaga nem mexe em save nenhum além do persistente normal; não fecha o jogo; não abre arquivos nem programas; não mostra caminhos completos de pastas do usuário (só "uma pasta chamada user"); sem sustos, sons altos ou imagens perturbadoras.

**Depois do Final 7:** `final7_visto = true`; o menu principal ganha a Cida espiando no canto; novas partidas são normais, com o `extra_pos_final7` no prólogo.

---

## 15. Plano de falas por arquivo

"Fala" = cada linha de fala (`personagem: ...`) ou narração (`> ...`). A pergunta `?` e as opções `*` contam como escolha, não como fala.

| Arquivo | Falas | Escolhas | Observação |
|---|---|---|---|
| `roteiro/prologo.dlg` | 300 | 15 | |
| `roteiro/ato1/dia01.dlg` | 200 | 15 | manhã 45/3 · 5 tardes de 25/2 · noite 30/2 |
| `roteiro/ato1/dia02.dlg` | 200 | 15 | manhã 45/4 · tardes · noite 30/1 + bilhete |
| `roteiro/ato1/dia03.dlg` | 200 | 15 | |
| `roteiro/ato1/dia04.dlg` | 200 | 15 | bilhete |
| `roteiro/ato1/dia05.dlg` | 200 | 15 | |
| `roteiro/ato1/dia06.dlg` | 200 | 15 | bilhete |
| `roteiro/arraia.dlg` | 200 | 10 | |
| `roteiro/rotas/mel/ato2.dlg` | 300 | 15 | |
| `roteiro/rotas/mel/ato3.dlg` | 260 | 15 | |
| `roteiro/rotas/cida/ato2.dlg` | 300 | 15 | |
| `roteiro/rotas/cida/ato3.dlg` | 260 | 15 | |
| `roteiro/rotas/geraldo/ato2.dlg` | 300 | 15 | |
| `roteiro/rotas/geraldo/ato3.dlg` | 260 | 15 | |
| `roteiro/rotas/stef/ato2.dlg` | 300 | 15 | |
| `roteiro/rotas/stef/ato3.dlg` | 260 | 15 | |
| `roteiro/rotas/edilaine/ato2.dlg` | 300 | 15 | |
| `roteiro/rotas/edilaine/ato3.dlg` | 260 | 15 | |
| `roteiro/finais/checagem.dlg` | 0 | 0 | só desvios |
| `roteiro/finais/final1_mel.dlg` | 40 | 0 | |
| `roteiro/finais/final2_cida.dlg` | 40 | 0 | |
| `roteiro/finais/final3_geraldo.dlg` | 40 | 0 | |
| `roteiro/finais/final4_stef.dlg` | 40 | 0 | |
| `roteiro/finais/final5_edilaine.dlg` | 40 | 0 | |
| `roteiro/finais/final6_pao_dormido.dlg` | 40 | 0 | sozinho 20 + flagra 20 |
| `roteiro/finais/final7_secreto.dlg` | 110 | 3 | |
| `roteiro/extras/reacoes_bilhete.dlg` | 135 | 25 | |
| `roteiro/extras/extras.dlg` | 15 | 7 | |
| **Total** | **5.000** | **300** | |
| `roteiro/demo.dlg` | ~60 | ~4 | fora da contagem (Fase 2) |

**Por bloco** (é o que o validador compara com a tabela do pedido):

| Bloco | Meta falas | Meta escolhas |
|---|---|---|
| Prólogo | 300 | 15 |
| Ato 1 | 1.200 | 90 |
| Arraiá | 200 | 10 |
| Ato 2 (5 rotas) | 1.500 | 75 |
| Ato 3 (5 rotas) | 1.300 | 75 |
| Finais | 350 | 3 (todas no Final 7) |
| Reações e extras | 150 | 32 |
| **Total** | **5.000** | **300** |

**Tolerância do validador:** falas ±5% por bloco, escolhas ±10% por bloco; no total, ≥ 5.000 falas e 300 ± 10 escolhas.

**Estimativa de uma partida** (o que o jogador vê):

| Bloco | Falas vistas |
|---|---|
| Prólogo | ~270 |
| Ato 1 (manhã + 1 tarde + noite, 6 dias) | ~530 |
| Reações (5) | ~27 |
| Arraiá | ~90 |
| Ato 2 | ~255 |
| Ato 3 | ~220 |
| Final | ~25–40 |
| **Total** | **~1.400–1.450** (≈ 1h20–1h30) |

---

## 16. Plano de testes (validador e bots)

`res://ferramentas/validar.gd` (`extends SceneTree`), rodado com:
```
godot --headless --script res://ferramentas/validar.gd
```
Não depende de autoloads: usa o parser como `class_name` e um executor "sem palco" que ignora comandos visuais.

**1. Sintaxe e referências:** todos os erros e avisos da seção 7.6, sempre com arquivo e linha.

**2. Contagem:** falas e escolhas por arquivo e por bloco, comparadas com a seção 15; callbacks por rota (flags lidas nos arquivos da rota que nasceram em blocos anteriores).

**3. Simulação:** o executor roda partidas inteiras com uma "política" de escolha:

| Bot | Mapa | Escolhas | Bilhete | Quadrilha | Esperado |
|---|---|---|---|---|---|
| `apaixonado_<id>` (×5) | sempre o local da pessoa | maior ganho pra pessoa; desempate: flag ★/final da rota → menor ciúme (e, com ciúme ≥ 60, aceita perder até 2 de afeto pra baixar o ciúme) → evita `flertes_fora` | palavra com mais pontos pra pessoa | a pessoa | **Final da pessoa**, com afeto ≥ 85, ciúme ≤ 75 (≤ 35 na rota Cida), os 3 ★ e o ingrediente |
| `galinha` | um local diferente por dia | prefere `flertes_fora` → opção que sobe ciúme → afeto de quem está mais baixo | palavra com mais pontos no total | a primeira opção que não seja o espantalho | **Final 6** |
| `galinha_<id>` (×5) | igual ao apaixonado no Ato 1 | aceita todas as tentações nos Atos 2–3 | igual ao apaixonado | a pessoa | **Final 6 (flagra)** |
| `indeciso` | rodízio (todo mundo igual) | aleatório, sem ★ | aleatório | — | **Final 6 (sozinho, pelo espantalho)** |
| `sem_climax_<id>` (×5) | igual ao apaixonado | igual, mas erra o ★3 | igual | a pessoa | **Final 6 (sozinho)** |
| `aleatorio` | aleatório | aleatório | aleatório | aleatório | 1.000 partidas (sementes 1–1000): imprime a distribuição dos finais, médias de afeto e ciúme, e zero travamentos |
| `secreto` | qualquer | qualquer | qualquer | — | com um save persistente simulado (finais 1–5 + 5 ingredientes): Novo Jogo → **Final 7**. Sem as condições → prólogo normal |

**4. Regra de ouro:** cada lote só segue com **zero erros** no validador. Os avisos ficam listados no `docs/progresso.md`.

---

## 17. Assets (ids)

A descrição visual de cada item (pra artista ou gerador de imagens) fica em `docs/lista_de_assets.md` (Fase 2). Asset que não existe vira placeholder (imagem) ou silêncio + aviso no console (áudio).

**Sprites** (240×360 = altura inteira da tela base; corpo inteiro com os pés num "chão" abaixo da tela, então aparece da cabeça à coxa e quem é mais baixo aparece mais baixo; ficam em y = 0 no palco) · `assets/personagens/<id>/<id>_<emocao>.png` · **arte original do dono do projeto** (`arte_fonte/personagens/<id>.webp`, corpo inteiro), convertida por `ferramentas/arte/converter_personagens.py` (recorta pelo contorno com `recorte.py`, sem abrir buraco dentro do desenho; reduz pra pixel art limpa e enquadra) e com as expressões pintadas por cima do rosto original por `ferramentas/arte/expressoes.py`. A expressão em que cada um foi desenhado fica igual ao desenho: Mel `feliz`, Cida `desconfiada`, Geraldo `serio`, Stef `neutra`, Edilaine `neutra`.

| id | Expressões |
|---|---|
| `mel` | neutra, feliz, emburrada, piscadinha, pensativa, brava, corada, triste, determinada, surpresa |
| `cida` | neutra, desconfiada, bronca, pensativa, brava, encabulada, entediada, ciumenta, surpresa, rindo, emocionada |
| `geraldo` | neutro, serio, animado, pensativo, bravo, envergonhado, entediado, orgulhoso, surpreso, gargalhada, apaixonado, choro |
| `stef` | neutra, seria, empolgada, pensativa, irritada, corada, insegura, convencida, surpresa |
| `edilaine` | neutra, seria, sorriso, pensativa, brava, encabulada, saudosa, orgulhosa, surpresa, gargalhada, emocionada |

As poses de meio corpo vêm das **folhas de 8 poses** do dono do projeto (`arte_fonte/poses/<id>.webp`: braços cruzados, apontando, mão no queixo, bravo com 💢, mão na nuca, mão no rosto, olhos fechados de braços cruzados, susto com "!!"), convertidas por `ferramentas/arte/converter_poses.py` na mesma escala e com a cabeça no mesmo lugar do sprite de corpo inteiro. O Geraldo usa só a folha (camiseta preta); o neutro, a gargalhada, o apaixonado e o choro dele são pintados por cima das poses da folha.
| NPCs | `juvenal` (neutro, fofocando, rindo), `mae` (sorriso, brava), `tadeu` (neutro, empolgado), `renan` (neutro, envergonhado), `tiao` (neutro), `denis` (neutro, convencido), `doris` (neutra, convencida), `jessica` (video) ✅ · ainda sem arte: `farofa` (neutro, dormindo), `zepalha` (neutro) |
| Chibis do bilhete | `<id>_chibi.png` pros 5 pretendentes: medalhinha redonda 32×32 com o rosto e a cor do personagem |

Total: 53 expressões dos pretendentes + 15 de NPCs prontas (faltam 3: Farofa e espantalho) + 5 chibis.

**Fundos** · `assets/fundos/<local>_<hora>.png` · a lista completa está na seção 3.1 (33 fundos, contando `preto` e `branco`, que o motor pode gerar sozinho). Já existem 17, desenhados em pixel art por `ferramentas/arte/gerar_cenarios.py`: padaria, rua, Pixel Point, Flores da Edi, kitnet, caixa (manhã e tarde), cozinha (tarde), Bar do Tião (noite) e o quintal do Arraiá (noite, com a fogueira cenográfica), além do mapa do bairro.

**CGs** · `assets/cgs/`: `final_1.png` … `final_5.png`, `final_6.png` (sozinho), `final_6_flagra.png`, `final_7.png` (8 imagens, 640×360).

**Música** · `assets/musica/<nome>.ogg` (18): `tema_menu`, `manha_padaria`, `tranquila`, `comedia`, `romance`, `ciume`, `triste`, `decisao`, `arraia`, `noite_em_casa`, `lanhouse`, `forro`, `serenata`, `mapa`, `bilhete`, `festa`, `glitch`, `creditos`. Todas originais.

**Efeitos** · `assets/sfx/<nome>.ogg`: `sino_porta`, `caixa_registradora`, `rolo_macarrao`, `coracao`, `clique`, `confirma`, `papel`, `glitch`, `porta`, `celular`, `mensagem`, `risadas`, `sanfona`, `fogos`, `camera`, `forno`, `sova`, `pulo`, `miau`, `aplausos`, `vento_frio`, `ingrediente`, `jingle_final`, `despertador`, `chuva`, `fogueira`, `microfone`, `tropeco`.

**Blips de voz:** gerados pelo autoload `Audio` (onda curta com o *pitch* de cada personagem, seção 4). Se existir `assets/sfx/blip.ogg`, ele é usado como base.

**Interface** · `assets/ui/`: `mapa_bairro.png`, caixa de texto, plaquinha, botões, `ciumetro.png` (rolo de macarrão em 4 estados), `coracao_mapa.png`, `papel_bilhete.png`, ícones dos 5 ingredientes, moldura da Galeria, logo.

**Fonte:** Pixel Operator (CC0), em `assets/fontes/`. Teste dos acentos (ç ã õ á é ê í ó ú â à) na Fase 2.

**Paleta da interface:** rosa-morango `#E8506E`, creme `#FFF4E0`, caramelo `#C68642`, marrom-texto `#4A2C21`. Caixa de texto creme com borda caramelo e cantos arredondados.

**Créditos:** incluir o aviso de licença MIT do Godot e a licença da fonte.

---

## 18. Decisões para aprovar

Tudo abaixo já está aplicado nesta bíblia; se você vetar algum item, eu ajusto antes da Fase 2.

| # | Proposta | Onde |
|---|---|---|
| 1 | Extensões da sintaxe `.dlg` (comentários, sub-blocos de opção, `[se]` em qualquer linha, nome exibido, `$variavel`, BBCode limitado, `@dia`, `@efeito`, `@chamar`/`@voltar`, `@reacao`, `@cg`, `@ingrediente`, nó sem queda) | 7.2 |
| 2 | Ciúmetro visível na tela (rolo de macarrão que esquenta) | 5.3 |
| 3 | Corações no mapa indicando a faixa de afeto (sem números) | 5.5 |
| 4 | Opção "dançar com o espantalho" sempre disponível no Arraiá | 5.7 |
| 5 | Ciúme começando em 20 | 5.3 |
| 6 | Calendário em junho: Dia dos Namorados no dia 6, Arraiá no dia de Santo Antônio, São João no dia 18, festa de 40 anos da padaria no dia 21 | 2 |
| 7 | 3 escolhas no Final 7, tiradas do bloco de extras (32 + 3) | 15 |
| 8 | Final 6 com duas CGs (`final_6` e `final_6_flagra`) | 14.2 |
| 9 | B3nny sem sprite (ponto de vista do jogador) | 4.1 |
| 10 | Revelações de arco: o rolo de macarrão foi presente do Arlindo; a Stef odeia café sem açúcar; a Mel admira a Stef em segredo | 3.3, 4 |
| 11 | ~~Sprites com 200×320 px~~ (substituída pela 12) | 17 |
| 12 | Sprites feitos a partir da arte do dono do projeto, em 240×360 com os pés fora da tela (enquadramento de VN, da cabeça à coxa); `@mostrar … close` liberado em qualquer cena (dobra o tamanho, rosto no meio) | 7.4, 17 |

---

## 19. Histórico de versões

| Versão | Data | Lote | Mudanças |
|---|---|---|---|
| 1.0 | 30/11/2026 | Fase 1 | Bíblia inicial: mundo, elenco, sistemas, flags, formato `.dlg`, cronograma dos 21 dias, rotas, escolhas ★, finais, plano de falas, testes e assets |
| 1.1 | 30/11/2026 | Fase 2 (arte) | Visual final dos 5 pretendentes (roupas e poses; olhos e poses no estilo das referências de VN anime enviadas pelo usuário, sem copiar personagens de outro jogo), Geraldo baseado na foto de referência, sprites 200×320, fonte Pixel Operator instalada (sem ♥ ♪ ★ ª º: o motor troca ♥ ♪ ★ por ícones) |
| 1.7 | 02/12/2026 | Fase 3 (recorte) | Recorte de todos os sprites refeito pelo contorno (`recorte.py`): sem buraco no cabelo, poses da folha separadas pelo traço entre elas (sem corte reto), frestas pequenas entre mechas tapadas; mapas de rosto das expressões pintadas acertados (17) |
| 1.6 | 02/12/2026 | Fase 3 (personagens secundários) | Sprites dos secundários a partir da arte do dono do projeto (Juvenal, a mãe do B3nny, Tadeu, Renan, Tião, Dênis e Dóris, Jéssica em videochamada); Valdir só por áudio; `turbo` vira `denis` e `doris` (+ `turbo` em coro); o Juvenal troca a boina pela bengala e o Tadeu, o colete pela camisa listrada; estampas de outros jogos trocadas pelo raio da dupla (4.7, 17) |
| 1.5 | 02/12/2026 | Fase 3, lote 4 | Dias 5 e 6, reações do dia 5 e o Arraiá provisório; Ato 1 com 1145 falas; rebalanceamento do afeto (5.2) e novas flags `contou_pra_mae`, `segredo_quadrilha`, `devolveu_rosa_d6` (6.2); 5º nome do espantalho, "Seu Girassol"; `extra_solzinho` (13.2); nome exibido aceita `$variavel` (7.2); fundos do caixa, da cozinha, do Bar do Tião e do quintal do Arraiá (17) |
| 1.4 | 30/11/2026 | Fase 2 (cenários) | Primeiros fundos em pixel art (padaria, rua, Pixel Point, Flores da Edi, kitnet; manhã/tarde/noite) e o mapa do bairro visto de cima |
| 1.3 | 30/11/2026 | Fase 2 (poses) | Folhas de 8 poses dos 5 pretendentes viraram sprites (53 expressões no total); Geraldo passa a usar a camiseta preta da folha |
| 1.2 | 30/11/2026 | Fase 2 (motor) | Sprites trocados pela arte do dono do projeto (240×360, 6 expressões pintadas sobre o rosto original, chibi em medalhinha); visual da seção 4 atualizado; `@mostrar` com entrada `desliza` e `close` liberado; `@mapa`/`@reacao` com prefixo; `@final 0 demo`; decisão 12 |
