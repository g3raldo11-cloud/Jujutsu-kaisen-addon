# Cinzas de Valdrak

RPG de ação em primeira pessoa, em pixel 3D e fantasia sombria, feito em **Godot 4** a partir do
documento de design *"Cinzas de Valdrak — Prompt de Design Completo (versão 2)"*. O documento é a
fonte da verdade: números, fórmulas, textos, inimigos, chefes, missões e itens vêm dele.

- 6 classes (Guerreiro, Mago, Arqueiro, Ladino, Clérigo, Necromante), cada uma com 5 habilidades de
  5 graus, recurso próprio e árvore de talentos de 3 ramos (40 pontos).
- Brumavale e mais 6 regiões, com dia e noite, clima, Lanternas, segredos, notas e 6 chefes.
- Regiões de 448 × 448 m cercadas por uma cordilheira que não se escala (não há mais borda com
  vazio); cada saída fica num vale da montanha, no fim de uma estrada.
- Mais monstros: encontros em maior número, 13 acampamentos (com chefe, baú de guerra e estandarte),
  patrulhas que andam pelas estradas e grupos que surgem longe da vista quando há poucos inimigos
  por perto.
- 4 atos (17 missões principais), 36 missões secundárias (13 de acampamento, 8 do Quadro de
  Contratos e a do Marco Antigo de Brumavale), contratos que se renovam a cada descanso e 3 finais.
- Itens com 6 raridades, afixos, maldições, lendários e únicos; 20 artefatos com Poder, Preço e
  Despertar; criação com 4 profissões; Novo Jogo+, modo Brasa Única e conquistas.
- Render em baixa resolução (480 × 270 por padrão) ampliado sem filtro, paleta, contorno de 1 pixel,
  arma em primeira pessoa e sombra e reflexo do corpo inteiro.

O estado de cada parte do documento, os critérios de aceite e o que falta estão em
[PROGRESS.md](PROGRESS.md).

![Bosque dos Enforcados](docs/screenshots/06_hanged_woods.png)

![Acampamento de goblins no anel externo do Bosque](docs/screenshots/13_acampamento.png)

## Como rodar

1. Instale o **Godot 4.7** ou mais novo da série 4. O jogo usa o renderizador **Compatibilidade**
   (OpenGL 3.3 / OpenGL ES 3), o mais leve. Não há plugins nem dependências.
2. Abra o projeto de uma destas formas:
   - no Godot: **Importar** → escolha `cinzas-de-valdrak/project.godot` → **F5**;
   - na linha de comando: `godot --path cinzas-de-valdrak`.
3. Na primeira abertura o Godot importa fontes e sons (alguns segundos).

Para gerar executáveis, use **Projeto → Exportar** (há predefinições para Windows e Linux em
`export_presets.cfg`; é preciso instalar os modelos de exportação do Godot).

Opções, salvamentos e conquistas ficam na pasta de dados do usuário do Godot
(`user://settings.json`, `user://saves/`, `user://achievements.json`).

## Controles

Padrão de teclado e mouse (tudo pode ser trocado em **Opções → Controles**; também há suporte a
controle):

| Ação | Tecla | Ação | Tecla |
|---|---|---|---|
| Andar | W A S D | Habilidades 1–5 | Q, F, Z, X, V |
| Olhar | mouse ou setas | Cinto (itens rápidos) | 1–4, roda do mouse |
| Atacar (segurar: ataque forte / tensionar arco) | botão esquerdo | Travar alvo | botão do meio |
| Bloquear, aparar ou mirar | botão direito | Recarregar / tipo de flecha | R |
| Correr | Shift | Trocar conjunto de armas | H |
| Pular (parado) / esquivar (com direção) | Espaço | Tocha | T |
| Agachar (alternar / segurar) | C / Ctrl | Arremessar pedra | G |
| Interagir | E | Inventário | Tab |
| Habilidades e talentos | K | Personagem | P |
| Mapa | M | Diário | J |
| Pausa | Esc | Salvamento rápido | F5 |
| Captura de tela | F12 | Console de depuração | F1 ou ` |

Em **Opções** há o esquema alternativo de esquiva (Alt), alternar em vez de segurar para as ações
de segurar, sensibilidade e suavização do mouse, inverter eixo, assistência de mira e todas as opções
de acessibilidade.

## Console de depuração

Abre com **F1** ou **`** (crase). Funciona ao rodar pelo editor (build de depuração) ou num
executável aberto com `--debug` (por exemplo `godot --path cinzas-de-valdrak -- --debug`).
`help` lista tudo.

| Comando | O que faz |
|---|---|
| `xp <n>` · `level <n>` · `points <atrib> <hab>` | dá XP, sobe até um nível, dá pontos |
| `item <id> [qtd]` | dá material, consumível, acessório, lendário (`leg_*`) ou único (`unique_*`) |
| `item weapon <tipo> [faixa] [raridade]` · `item armor <tipo> <espaço> [faixa] [raridade]` · `item random [raridade]` | gera equipamento |
| `gold <n>` · `heal` · `god` · `noclip` · `macula <v>` | moedas, cura, invencibilidade, atravessar paredes, Mácula |
| `tp <região> [spawn]` · `tp <x> <y> <z>` · `tp lantern <id>` | teleporta (sem argumentos, lista as regiões) |
| `spawn <inimigo> [nível] [qtd]` · `kill` | gera inimigos à frente; mata os que estão a até 60 m |
| `flag <nome> [0\|1]` · `quest <id> start\|complete` | marcadores e missões |
| `time <hora>` · `weather <tipo>` | hora do dia e clima |
| `artifact <id>` · `lanterns` · `reveal` | dá artefato, acende as Lanternas da região, revela o mapa |
| `save [auto\|m1\|m2\|m3]` · `fps` | salva; mostra o FPS e quantos inimigos estão com a IA completa |

## Testes automáticos

Rode da pasta `cinzas-de-valdrak` (troque `godot` pelo caminho do executável):

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . res://tests/check.tscn
```

```bash
godot --headless --fixed-fps 60 --audio-driver Dummy --path . res://tests/smoke.tscn
```

```bash
godot --headless --audio-driver Dummy --path . res://tests/balance.tscn
```

```bash
python3 tools/check_data.py
```

- **check**: compila todos os scripts (`CHECK_DONE erros=0`).
- **smoke** (cerca de 45 s): menu, novo jogo, movimento, olhar (mouse pela janela, suavização e
  setas), combate, poderes dos artefatos, Frasco e fôlego, todas as telas, salvar e carregar,
  conquistas, pergaminhos de receita e Novo Jogo+, as 7 regiões de dia e de noite (com o tempo de
  carregamento e o orçamento de IA), o mapa grande (cordilheira alta em toda a borda, barreira
  invisível, nada de escalar a montanha, acampamento com a missão inteira, patrulhas, grupos que
  surgem longe e somem quando ficam longe, missão do quadro e o Marco Antigo) e as 6 classes usando
  as 5 habilidades (`SMOKE_DONE falhas=0`).
- **balance** (cerca de 3 s): os testes da seção 19.7. Fórmulas com os valores do documento (XP,
  escala dos inimigos, limites suaves, derivados, defesa e dano, escala de arma), as builds de
  referência A2–A4D, a simulação de tempo para matar de cada classe contra cada inimigo e chefe, a
  sobrevivência a um golpe e as 1.140 combinações de 3 artefatos (`BALANCE_DONE falhas=0`).
- **check_data.py** (Python 3, sem dependências): confere as referências entre os arquivos de
  `data/` — inimigos, chefes, elites, NPCs, itens, notas, Lanternas, locais, acampamentos, missões,
  receitas e pontos de entrada citados por missões, regiões e recompensas — e o mapa: conteúdo dentro
  da área de jogo, saídas no vale antes da barreira e acampamentos longe de estradas, saídas, vilas e
  outros locais (`DATA_DONE problemas=0`).

Com uma tela (ou `xvfb-run`), `-- shots dir=<pasta>` no teste de fumaça grava capturas como as de
`docs/screenshots/`. `res://tests/world_shots.tscn -- dir=<pasta>` grava só as do mapa grande
(cordilheira, vales das saídas, acampamentos e o mapa da tela).

## Estrutura

```
cinzas-de-valdrak/
├── project.godot          configuração, autoloads e tela de 640 × 360 (interface) ampliada por inteiros
├── main.tscn              cena única; tudo é montado por código a partir de src/main.gd
├── data/                  todo o conteúdo e o balanceamento, em JSON (ver abaixo)
├── src/
│   ├── autoload/          Events (barramento de eventos), DB (dados), T (textos), Settings, InputSetup,
│   │                      Audio, Game (estado e progressão), QuestSys, SaveSys, Achievements, Debug
│   ├── core/stats.gd      fórmulas das seções 5, 9.3 e A6 (atributos, derivados, XP, dano)
│   ├── combat/            golpes e dano, projéteis, áreas de efeito, estados, efeitos visuais
│   ├── player/            controle em primeira pessoa, combate, habilidades, recursos de classe,
│   │                      servos, poderes de artefato, arma em primeira pessoa, corpo (sombra e reflexo)
│   ├── enemies/           IA dos inimigos (percepção, grupos, elites, Maculados) e dos 6 chefes
│   ├── items/             geração de itens, inventário, criação e lojas
│   ├── world/             regiões, terreno, construções, céu e clima, NPCs, interações
│   ├── render/            vista em baixa resolução, shaders, modelos voxel, texturas em pixel art
│   └── ui/                HUD, gerenciador de telas e as 28 telas do jogo
├── assets/                fontes (OFL), efeitos sonoros e amostras de instrumentos gerados
├── tools/                 gen_audio.py (gera os sons; Python + numpy) e check_data.py (confere os dados)
├── tests/                 check, smoke, balance e world_shots (capturas do mapa grande)
└── docs/screenshots/      capturas do teste de fumaça e do world_shots
```

### Dados (`data/`)

| Arquivo | Conteúdo |
|---|---|
| `balance_config.json` | todas as fórmulas e constantes (atributos, XP, dano, escala de inimigos, faixas, durabilidade, preços, dificuldade, Novo Jogo+) |
| `classes.json`, `abilities.json`, `talents.json` | classes, ataques básicos, 30 habilidades e 18 ramos de talentos |
| `enemies.json`, `bosses.json` | 16 inimigos, elites fixas, Maculados, encontros e os 6 chefes com fases |
| `weapons.json`, `armors.json`, `accessories.json`, `legendaries.json`, `affixes.json` | equipamento, afixos e maldições |
| `consumables.json`, `materials.json`, `recipes.json`, `loot_tables.json`, `merchants.json` | itens, criação, saque e comércio |
| `artifacts.json` | os 20 artefatos com Poder, Preço e Despertar |
| `regions.json`, `npcs.json`, `dialogue.json`, `quests.json`, `notes.json` | mundo, personagens, diálogos, missões, finais e notas |
| `achievements.json` | conquistas |
| `strings_pt_BR.json` | tabela de textos da interface (pt-BR) |

Identificadores no código e nos dados são em inglês; os textos mostrados ao jogador são em
português do Brasil.

## Arte, áudio e fontes

- Não há arquivos de arte prontos: modelos voxel (malha gulosa), texturas de 32 × 32, céu, água e
  efeitos são gerados por código (`src/render/`).
- Os 104 efeitos sonoros e as 13 amostras de instrumentos foram sintetizados por
  `tools/gen_audio.py` (ruído filtrado, osciladores, Karplus-Strong, FM). A música é composta em
  tempo real por camadas (exploração, suspeita, combate, chefe) com um tema por região.
  Para gerar de novo: `python3 tools/gen_audio.py` (requer numpy).
- Fontes Pixelify Sans, Pirata One e Silkscreen, sob a SIL Open Font License 1.1
  (`assets/fonts/LICENSES.txt`).
