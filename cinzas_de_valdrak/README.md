# Cinzas de Valdrak — Marco 1 (fatia vertical do combate)

RPG de ação em primeira pessoa, dark fantasy, feito em **Godot 4** a partir do documento
*"Cinzas de Valdrak — Prompt de design completo"*. Tem dois estilos visuais: **retrô**
(padrão, com cara de jogo de console dos anos 90) e **moderno** (cel shading).

O documento divide o jogo em 4 marcos (seção 20). Este projeto entrega o **Marco 1**:
o Guerreiro completo, três inimigos com IA (Goblin Saqueador, Goblin Arqueiro e o
elite Ogro Acorrentado), atributos, XP e níveis, e uma área de teste de 200 × 200 m
no estilo do Bosque dos Enforcados. Mago, Arqueiro, inventário com equipamentos,
criação de itens, artefatos, Brumavale e o resto da campanha são dos Marcos 2 a 4.

Todos os modelos, texturas, sons e músicas são **gerados por código**, sem assets
externos. As únicas exceções são as fontes (todas com licença SIL OFL, em `LICENSES/`):
Cinzel e Alegreya no estilo moderno; Jacquard 24 e Jersey 10, 15 e 20 no retrô.

**Estilo retrô (padrão)**

| Goblins na fogueira | Acampamento visto do mato alto | Noite, com a tocha |
|---|---|---|
| ![Goblins, retrô](docs/prints/retro_goblins.jpg) | ![Acampamento, retrô](docs/prints/retro_acampamento.jpg) | ![Noite, retrô](docs/prints/retro_noite.jpg) |

**Estilo moderno (cel shading)**

| Goblins na fogueira | Acampamento visto do mato alto | Noite, com a tocha |
|---|---|---|
| ![Goblins](docs/prints/goblins_fogueira.jpg) | ![Acampamento](docs/prints/acampamento.jpg) | ![Noite](docs/prints/noite_tocha.jpg) |

*(Prints tirados com renderização por software: os retrô a 1600 × 900, os modernos a 1280 × 720.)*

## Estilo retrô (padrão)

O jogo inteiro muda de cara, não só um filtro por cima:

- **Imagem:** o 3D é desenhado em baixa resolução (240 linhas, como os consoles dos
  anos 90) com pixels grandes. As cores têm 15 bits e pontilhado ordenado (Bayer 4 × 4).
  Também há linhas de TV de tubo (opcionais).
- **Modelos:** goblins, ogro, árvores, pedras, construções, armas e braços são montados
  com menos polígonos, faces chapadas (uma cor de luz por triângulo) e uma "textura" de
  pixels grandes. Os vértices tremem presos a uma grade, e os olhos dos goblins e do
  ogro viram quadradinhos acesos.
- **Cenário:** a névoa é mais fechada (só no visual; a furtividade não muda) e o céu é
  pintado em blocos. Faíscas e respingos viram cubinhos. Os contornos ficam com
  1 "pixel grande" e aparecem só de perto.
- **Interface:** fontes em pixel art (Jacquard 24 nos títulos, Jersey no texto), sempre
  num tamanho que fica nítido na janela atual. Janelas com cantos retos, bordas grossas
  e sombra dura.
- **Som:** o som passa por um filtro lo-fi (menos agudos e bits). As músicas têm versões
  em chip (onda quadrada, triângulo e ruído), com as mesmas melodias, andamento e camadas.

Para trocar: **Opções → Gráficos → Estilo visual** (Retrô ou Moderno). Na mesma aba:
**Resolução retrô** (180, 240 ou 360 linhas) e **Efeito de TV antiga**. A interface, o
filtro e a música mudam na hora. Os modelos 3D mudam ao carregar o jogo ou voltar ao menu.

## Como abrir e jogar

1. Instale o **Godot 4.3** ou mais novo (versão padrão, não precisa da .NET).
2. No Gerenciador de Projetos, clique em **Importar** e escolha
   `cinzas_de_valdrak/project.godot`.
3. Abra o projeto e aperte **F5**. Na primeira vez o Godot importa as fontes e os sons
   (leva alguns segundos).

Renderizador: **Forward+** (precisa de placa com Vulkan). Os contornos do cenário usam
o buffer de normais, que só existe no Forward+.

## Controles

| Ação | Teclado e mouse | Controle (Xbox) |
|---|---|---|
| Mover / olhar | W A S D / mouse | analógico esquerdo / direito |
| Correr | Shift | clicar o analógico esquerdo |
| Esquivar | Espaço (toque) | B |
| Saltar | segurar Espaço parado | A |
| Subir borda | Espaço olhando para a borda | A |
| Agachar | C (alterna) ou Ctrl (segura) | — |
| Ataque leve / pesado | botão esquerdo (toque / segurar) | RT |
| Bloquear / aparar | botão direito (aparar = apertar logo antes do golpe) | LT |
| Golpe de escudo | ataque leve enquanto bloqueia | RT bloqueando |
| Habilidades 1–4 | Q, F, Z, X | LB + A / B / X / Y |
| Suprema (Fúria de Sangue) | V | LB + RB |
| Itens do cinto | 1, 2, 3, 4 (roda do mouse escolhe) | X usa, direcional troca |
| Interagir / finalizar / assassinar | E | A |
| Tocha | T | Y |
| Pedra de distração | G | direcional para baixo |
| Travar mira | botão do meio | clicar o analógico direito |
| Inventário / Personagem / Habilidades | Tab / P / K | Visualizar |
| Pausa | Esc | Menu |
| Console de depuração | F1 ou ' | — |

Todas as teclas podem ser trocadas em **Opções → Controles**. Também há a opção
"Esquiva no Alt, salto no Espaço" (alternativa prevista na seção 4.7).

## O que está implementado (Marco 1, seção 20.1)

**Câmera e movimentação (seção 4)**
- FOV 90° horizontal (ajustável de 70° a 110°), olhos a 1,70 m em pé e 1,05 m agachado.
- Andar 3,5 m/s, correr 6,0 m/s gastando 8 de stamina por segundo, agachado 1,8 m/s.
  Para trás anda a 70% e de lado a 85%, com aceleração de 0,15 s e 30% de controle no ar.
- Salto de 1,1 m com tolerância (coyote) de 0,12 s. Sobe sozinho em bordas de até 1,8 m.
- Dano de queda: nada até 4 m, 8% da vida por metro acima disso e morte acima de 12 m.
  Rolamento de aterrissagem reduz o dano pela metade.
- Esquiva de 4 m com 0,35 s de invulnerabilidade, dentro dos 0,5 s de duração. Tem fila de
  comando de 0,2 s e cancela a recuperação dos ataques.
- Câmera: balanço da cabeça, atraso da arma ao girar, inclinação de 2° de lado e 6° na esquiva.
  Tremor por tipo de impacto e câmera de morte.
- Furtividade: indicador em forma de olho e assassinato por trás.
  - A detecção muda com postura, corrida, luz, tocha, noite, neblina e grama alta.
  - A pedra (G) faz barulho onde cai e atrai os inimigos.
- Trava de alvo e suporte a controle.

**Cel shading e pós-processamento (seção 2)** — pasta `shaders/`
- Rampa de 3 faixas: luz acima de 0,45; meia-sombra azulada (×0,65); sombra arroxeada (×0,35).
  As bordas entre as faixas são quase duras e a sombra projetada vira a faixa de sombra.
- Brilho especular em mancha dura, luz de borda (rim) e emissão.
- Efeitos no próprio material: dissolver, flash de dano, congelado e queimando.
- Contorno por **casco invertido** em personagens e armas: 2 px para personagens e
  1,5 px para as armas na mão. Fica vermelho no alerta e dourado no elite.
- Contornos do cenário por **detecção de bordas** (profundidade e normais), que somem
  entre 60 e 120 m (no estilo retrô, só a silhueta, entre 10 e 26 m).
- Vinheta, granulação e aberração em golpes pesados.
  - Vida baixa: vinheta vermelha e cores 30% mais apagadas.
  - Fúria de Sangue: contornos vermelhos e tudo dessaturado, menos o vermelho.
- Céu estilizado, neblina por hora do dia, ciclo de dia e noite (48 min reais).
- Partículas de cinza e folhas, brasas e chamas em 3 tons.
- Braços e armas renderizados em **câmera separada** (FOV 60°), como pede a seção 2.9,
  para nunca atravessarem paredes. Também há pernas visíveis ao olhar para baixo,
  sombra do corpo inteiro e a Brasa brilhando no peito.

**Guerreiro (seção 6)**
- Combo leve de 3 golpes (100%, 100% e 120%, o terceiro em estocada) e ataque pesado
  carregado de 0,4 a 1,0 s (150% a 220%).
- Bloqueio com o Escudo de Tábuas: 90% de redução, estabilidade 55 e quebra de guarda.
- Aparar: janela de 0,15 s, tira 50 de Postura do inimigo e deixa ele aberto por 1 s (+50% de dano).
- Golpe de escudo e ricochete em paredes.
- As 5 habilidades, cada uma com 5 graus e os modificadores dos graus 3 e 5:
  - **Investida Brutal** (Q): empurra, atordoa e dobra o atordoamento contra parede.
  - **Grito de Guerra** (F): Fúria, bônus de dano e Postura, Medo nos goblins e provocação.
  - **Golpe Sísmico** (Z): onda de choque, derruba goblins e tira 40 de Postura dos ogros.
  - **Redemoinho de Aço** (X): canalizado, 4 golpes por segundo e Sangramento.
  - **Fúria de Sangue** (V): roubo de vida, imunidade a controle e explosão no grau 5.
- Recurso Fúria, com todas as regras de ganho e perda.
- Passivas: Couro Curtido, **Último Fôlego** e Treinamento Militar.
- Finalização com 400% do Poder em inimigos de joelhos e assassinato furtivo.
- Hitstop de 0,04 / 0,08 / 0,10 s, mais tremor e som em cada golpe.

**Combate (seção 9)**
- Fórmula de dano completa da seção 9.3: defesa, perfuração, resistências, crítico,
  ponto fraco e furtividade.
- Postura e Sangramento/Queimadura com barra de acúmulo.
- Pontos fracos: cabeça; no ogro também costas e joelhos.
- Fichas de ataque: no máximo 2 inimigos atacam corpo a corpo e 2 atiram ao mesmo tempo.

**Inimigos (seção 14)**
- **IA comum**:
  - Estados Patrulha → Suspeita (?) → Alerta (!) → Combate → Fuga → Busca → Retorno.
  - Visão em cone de 110° (25 m de dia, 15 m à noite) com visão periférica, e audição.
  - Grito de alerta para os aliados a 15 m e distância máxima de perseguição de 40 m.
  - Navegação por NavMesh gerada em tempo de execução.
- **Goblin Saqueador**:
  - Ataques: Golpe de Faca (aviso de 0,35 s), Pulo Selvagem (0,5 s) e Arremesso de Lixo.
  - Comportamento: roubo de moedas, cerco em arco, recuo depois de golpear e fuga com pouca vida.
- **Goblin Arqueiro**:
  - Fica em postos altos e puxa o arco por 0,8 s com brilho na ponta da flecha e assobio.
  - Muda de posição a cada 3 tiros e usa flecha incendiária perto de fogueiras.
  - Dá a facada de pânico se o jogador chegar perto.
- **Ogro Acorrentado** (elite, Nv 9, 620 de vida):
  - Fica preso ao poste até um goblin tocar o **gongo do acampamento**. Se você matar o
    goblin que corre para o gongo, o alarme não toca.
  - Ataques, todos com aviso:
    - Porretada: porrete erguido e grunhido.
    - Golpe Duplo: o segundo golpe pega quem esquiva cedo.
    - Pisão: pé levantado e chão tremendo.
    - Agarrão: imbloqueável, com a mão brilhando em vermelho.
    - Investida: raspa o pé no chão antes; se bater numa árvore, fica atordoado.
  - Gira devagar, então dá para circular por trás. Fica ofegante por 2 s depois de 3 ataques.
  - Quebrar a Postura deixa o ogro de joelhos, com **[E] Finalizar**.
- Avisos de ataques fora da tela aparecem como marcas vermelhas na borda.

**Atributos, XP e níveis (seção 5)**
- 6 atributos com limites suaves em 40 e 60 e todos os status derivados.
- Curva de XP do Apêndice A1 e modificador por diferença de nível.
- Por nível: 3 pontos de atributo e 1 de habilidade, distribuídos em **Aplicar/Desfazer** (P).
- Habilidades liberadas por nível, com melhoria dos graus na tela K.
- Morte com **Eco de Brasa**: perde 25% do XP do nível atual, que fica no local para recuperar.

**Mundo de teste (Bosque dos Enforcados)**
- Abertura na **vala comum** (Apêndice B), com o Irmão Osvin ao longe levando uma tocha.
- Estrada do Rei, carroça tombada (só passa agachado), riacho e **Ponte Caída**.
- **Torre de vigia queimada**, **Clareira das Forcas** (acampamento goblin) e a
  **Árvore-Mãe** com 50 forcas.
- 2 **Lanternas de Vigília**:
  - Acender dá +100 XP.
  - Descansar cura, reabastece o Frasco Vigilante, traz os inimigos de volta e salva o jogo.
  - No menu da Lanterna dá para esperar 1 hora e viajar entre Lanternas acesas.
- 4 notas do Apêndice C, cenas de narrativa ambiental, locais descobertos (+50 XP)
  e saque nos corpos.
- Tutorial integrado com dicas de 6 s e objetivos na bússola.

**Interface, áudio e técnico (seções 17 a 19)**
- **HUD completo**:
  - Barras com a vida perdida em amarelo, habilidades com anel de recarga, cinto e bússola.
  - Olho de furtividade, barra do elite com Postura dourada, vida dos inimigos e marcas de dano.
  - Notificações, dicas, legendas e o aviso de "NÍVEL X".
- **Telas**:
  - Personagem (P), Habilidades (K), Inventário (Tab), Lanterna e leitor de notas.
  - Pausa, morte ("A BRASA SE APAGA") e menu principal.
  - Opções: gráficos, câmera, controles com remapeamento, áudio, jogo e acessibilidade
    (contornos grossos, menos efeitos de tela, jogo 25% mais lento e escala da interface).
- **Áudio**:
  - 99 efeitos sintetizados: golpes, avisos de cada ataque, vozes de goblin e ogro, passos e interface.
  - Música em camadas (exploração, tensão e combate) com transição de 1,5 s, mais os temas do
    menu e da Lanterna. O tema de 5 notas é Ré, Fá, Mi, Dó, Ré.
  - Abafamento e batidas do coração na Fúria de Sangue.
- **Salvamento**:
  - Arquivo JSON com versão e verificação SHA-256.
  - Cópia de segurança automática.
  - Salva ao descansar numa Lanterna e pela pausa, fora de combate.
- **Dificuldades**: Peregrino, Portador e Mártir (19.3).
- **Dados em JSON** na pasta `data/`: balanceamento, classes, habilidades, inimigos, itens,
  mapa e textos. Nada de número de balanceamento fica fixo no código.

## Critérios de aceite do Marco 1

| Critério | Situação |
|---|---|
| O jogador sente o peso dos golpes (hitstop, tremor, som) | Feito: hitstop e tremor por tipo de golpe, faíscas, sangue e sons de impacto. |
| Todos os ataques inimigos têm aviso claro | Feito: pose de preparação e som próprio em cada ataque; brilho vermelho nos imbloqueáveis; marcas na borda da tela para ataques fora da visão. |
| O Ogro Acorrentado pode ser derrotado sem tomar dano | Projetado para isso: todos os ataques têm aviso e podem ser esquivados. **Não foi testado por uma pessoa jogando.** |
| 60 quadros por segundo no hardware mínimo | **Não medido.** O jogo foi testado aqui com renderização por software, que não serve para medir FPS. O cenário usa MultiMesh e poucas luzes com sombra. Use o console (F1) e o comando `fps` para conferir. |

## Console de depuração (F1)

`xp N` · `nivel N` · `item ID N` · `curar` · `deus` (invencível) · `furia` ·
`habilidades` (libera as 5, inclusive Redemoinho e Fúria de Sangue, que pelo
documento abrem só nos níveis 12 e 20) · `tp LOCAL` (inicio, lanterna_estrada,
fogueira, ponte, torre, acampamento, ogro, arvore_mae, lanterna_arvore_mae, cabana) ·
`spawn TIPO [nivel] [quantidade]` · `hora H` · `noite` · `dia` · `matar` · `arma` · `fps`

## Testes

```bash
godot --headless --path cinzas_de_valdrak res://tests/test_formulas.tscn
```

Confere as fórmulas com os valores do documento (52 verificações): tabela de XP (A1),
status do Guerreiro (5.5 e A2), limites suaves, escala dos inimigos (A6), dano (9.3),
subida de nível e simulações de tempo para matar e de sobrevivência (19.7).

```bash
godot --path cinzas_de_valdrak -- --novo-jogo --sem-intro --teste-bot
```

Roda um robô que joga sozinho por uns 45 s e testa os principais sistemas:
- ataques, bloqueio, esquiva e as 5 habilidades;
- o ogro, a Lanterna, a morte e o reaparecimento;
- as telas, o salvamento, a volta ao menu e o Continuar.

Os prints vão para `tests/output/`. Outros argumentos úteis (depois do `--`):
- `--teste-visual`: roteiro curto só para prints do cenário, dia e noite;
- `--teste-telas`: prints das telas (personagem, habilidades, inventório, nota, pausa,
  opções, subida de nível, morte e menu);
- `--retro` ou `--moderno`: escolhe o estilo visual só nessa execução, sem salvar.

Para gerar os sons de novo: `python3 tools/generate_audio.py` (precisa de numpy e ffmpeg).
Só as músicas em chip do estilo retrô: `python3 tools/generate_audio.py --so-retro`.

## Estrutura

```
cinzas_de_valdrak/
  data/            fichas em JSON (balance_config, abilities, enemies, items_base, classes, world_bosque, strings_pt_BR)
  shaders/         cel shading, contorno, bordas, efeitos de tela (e o filtro retrô), céu, chama, água, rastro
  scripts/
    autoload/      Events, Settings, DataDB, Balance, Loc, Game, AIDirector, Audio, SaveSystem, DebugConsole
    core/          Stats, PlayerData, DamageInfo, StatusEffects, MeshKit (malhas procedurais), Mat (materiais)
    player/        Player, WarriorKit, Viewmodel
    enemies/       Enemy (IA comum), GoblinRaider, GoblinArcher, OgreChained, modelos, projéteis
    world/         GameWorld, Terrain, ForestBuilder, Lanternas, dia e noite, tutorial
    ui/            HUD, telas, tema, efeitos de tela
  assets/          fontes (OFL) e áudio gerado
  tests/           testes de fórmulas e robô de testes
  tools/           gerador de sons e música
```

## O que ainda não existe (próximos marcos)

- **Mago e Arqueiro** (aparecem bloqueados na escolha de classe) e a árvore de
  talentos (40 pontos) — Marco 2.
- Inventário com equipar/trocar peças, raridades, afixos, durabilidade, comerciantes
  e criação de itens — Marcos 2 e 3. Hoje o inventário mostra os itens e o equipamento inicial.
- Brumavale, NPCs, diálogos, missões do Ato I, Grizzik e os demais inimigos/regiões.
- Mapa (M) e diário (J).
- Mácula: a barra existe no HUD, mas o Bosque não tem áreas corrompidas.
- Modelos e animações são procedurais (formas simples), não arte final.
