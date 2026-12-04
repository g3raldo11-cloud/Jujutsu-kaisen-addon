# Progresso — Cinzas de Valdrak

Estado em 4 de dezembro de 2026. Este arquivo compara o jogo com o roteiro e os critérios de aceite
do documento de design (seção 20) e traz os resultados dos testes da seção 19.7.

**Como foi verificado.** Só com testes automáticos (veja o [README](README.md#testes-automáticos)):

| Teste | Resultado |
|---|---|
| `check` — todos os scripts compilam | 0 erros |
| `tools/check_data.py` — referências entre os arquivos de dados | 0 problemas |
| `smoke` — o jogo rodando sem tela, do menu às 7 regiões, ao mapa grande e às 6 classes | 125 verificações, 0 falhas, 0 erros de script (cerca de 45 s) |
| `balance` — fórmulas e balanceamento (19.7) | 262 verificações, 0 falhas |

As capturas de `docs/screenshots/` saíram do mesmo teste de fumaça numa tela virtual, com
renderização por software. **Quase nada foi jogado ainda.** O primeiro teste de jogo, no Windows,
achou a câmera parada: o mouse não girava a visão, porque o jogador fica no SubViewport do mundo,
que não recebia os eventos do mouse. Foi corrigido, e o teste de fumaça agora manda o movimento do
mouse pela janela, como o sistema faz (também numa tela virtual, com o cursor preso de verdade). A
duração da campanha, a sensação dos golpes e a dificuldade real só se confirmam com testes de jogo
(a 19.7 pede 3 sessões por ato).

**Depois do primeiro teste de jogo** o mapa cresceu e ganhou conteúdo, a pedido de quem jogou (o
mapa parecia pequeno e vazio, e dava para cair no vazio da borda):

- cada região tem agora 448 × 448 m (eram 256 × 256 m); o centro de cada região continua igual, e o
  anel novo em volta dele traz acampamentos, recursos, baús e encontros;
- a borda é uma cordilheira íngreme com uma barreira invisível na encosta: não dá para escalar
  (nem se agarrar em beiradas) nem cair para fora do mapa; cada saída fica num vale da montanha, no
  fim de uma estrada, com pedras fechando o vale atrás da placa;
- mais monstros: 1,7 vez mais encontros, 13 acampamentos com chefe (elite com nome), baú de guerra e
  estandarte, 2 a 3 patrulhas por região andando pelas estradas, e grupos que surgem longe da vista
  do jogador (atrás dele, a 70–115 m, fora da vila e da luz das Lanternas) quando há menos de 9
  inimigos por perto (13 à noite); esses grupos somem quando ficam a mais de 175 m. Os acampamentos
  limpos voltam a ser ocupados 2 dias depois, num descanso;
- 20 missões novas: uma por acampamento (descobrir → limpar → queimar o estandarte), 6 caçadas no
  Quadro de Contratos (uma por região) e "As Pedras do Caminho", em Brumavale. O quadro agora oferece
  as missões dele (antes, "Caçada ao Alfa" e "Fagulha" nunca começavam), e as recompensas podem dar
  moedas;
- o mapa da tela, a navegação dos inimigos e o cenário seguem o tamanho novo; o cenário é dividido em
  blocos de 64 m que somem além da distância de visão, e os inimigos longe da vista ficam invisíveis;
- saves da versão anterior continuam abrindo: se o relevo mudou onde o jogador estava, ele volta para
  cima do chão. Morrer caindo num buraco da Fenda deixa o Eco de Brasa no último chão firme, e
  inimigos que caem nesses buracos morrem (contam para as missões).

Nada disso foi jogado ainda: densidade de inimigos, distâncias e recompensas são um primeiro ajuste
(todos os números estão em `world` de `data/balance_config.json`).

Legenda: ✅ feito e verificado por teste · 🟡 feito, mas só se confirma jogando (ou verificado em
parte) · ❌ não medido.

## Marco 1 — Protótipo jogável (20.1)

Conteúdo: câmera em primeira pessoa e movimentação da seção 4; pipeline pixel 3D com contorno de
1 pixel, paleta e pós-processamento; Guerreiro com ataques básicos, bloqueio, aparar e as
5 habilidades; Goblin Saqueador, Goblin Arqueiro e Ogro Acorrentado com IA completa; atributos,
derivados, XP e níveis; e o Bosque dos Enforcados inteiro (448 × 448 m, com a cordilheira da borda)
no lugar da área de teste. ✅

| Critério de aceite | Estado | Observação |
|---|---|---|
| O jogador sente o peso dos golpes (hitstop, tremor, som) | 🟡 | Há hitstop por tipo de golpe e no aparar, tremor de câmera e som de impacto por material (carne, metal, quitina, escudo); a sensação só se confirma jogando. |
| Todos os ataques inimigos têm aviso claro | ✅ | Os 127 ataques de inimigos e chefes têm tempo de aviso nos dados (pose de preparação, som e, nos de área, a área desenhada no chão). Os avisos mais curtos (0,25–0,35 s) são golpes fracos de goblins e lobos; o de 0,1 s é o bloqueio do Cavaleiro Oco, que não causa dano. |
| O Ogro Acorrentado pode ser derrotado sem tomar dano | 🟡 | Os 6 ataques dele têm de 0,7 a 1,5 s de aviso e a esquiva tem invencibilidade; falta um jogador habilidoso tentar. |
| 60 FPS no hardware mínimo | ❌ | Não há o hardware de referência aqui; os testes rodam sem placa de vídeo. |

## Marco 2 — Primeira região completa (20.2)

Conteúdo: Mago e Arqueiro completos; inventário, equipamentos, raridades, afixos e durabilidade;
Bosque dos Enforcados com 6 Lanternas, segredos, notas, as elites e o chefe Grizzik; Brumavale com
os NPCs, as bancadas das 4 profissões (forja, alquimia, couro e madeira, altar da capela) e o baú;
criação de todas as faixas e melhoria até +10 (o marco pede I, II e +5); Ato I; salvamento. ✅

| Critério de aceite | Estado | Observação |
|---|---|---|
| As 6 classes conseguem zerar o Ato I com estilos diferentes | 🟡 | O teste de fumaça joga com cada classe e usa as 5 habilidades em combate; a simulação mostra todas derrotando Grizzik (1,7 a 4 minutos). Zerar o Ato I inteiro com cada uma precisa de teste de jogo. |
| O jogador consegue criar um conjunto completo de Faixa I | ✅ | O teste de fumaça cria a arma da classe e as 5 peças de armadura de Faixa I pelos projetos de equipamento, com as profissões no nível 1. |
| O Ato I dura de 3 a 4 horas para um jogador novo | ❌ | Não medido. |

## Marco 3 — Conteúdo completo (20.3)

Conteúdo: as 7 regiões, os 16 inimigos, as 6 elites fixas, os Maculados e os 6 chefes; os 20
artefatos; criação completa (5 faixas, runas, purificação, reforja, melhoria até +10); Atos II, III e
IV, os 3 finais, as 16 missões secundárias e o quadro de contratos; árvores de talentos; música e
efeitos sonoros. ✅

| Critério de aceite | Estado | Observação |
|---|---|---|
| Campanha jogável do início ao fim com as 6 classes | 🟡 | Todo objetivo de missão aponta para algo que existe no mundo (`check_data.py`) e o teste de fumaça entra nas 7 regiões; ninguém jogou a campanha inteira. |
| Campanha de 15 a 20 horas | ❌ | Não medido. |
| Nenhum bloqueio de progresso conhecido | 🟡 | Nenhum conhecido. A verificação de dados achou e corrigiu uma recompensa que não existia (o pergaminho do Túmulo do Guarda-Caça), mas só uma partida completa confirma o critério. |

## Marco 4 — Polimento e pós-jogo (20.4)

| Conteúdo | Estado | Observação |
|---|---|---|
| Novo Jogo+ | ✅ | Mantém nível, equipamentos, artefatos, receitas e profissões; inimigos e chefes com +60% de vida e dano, do nível 40 ao 60 na Fenda; nível máximo 70; afixos de Faixa VI (+20% sobre a V); Despertar até o nível 4. |
| Modo Brasa Única | ✅ | Liberado depois de zerar; a morte apaga o salvamento. |
| Conquistas | ✅ | 21 conquistas por perfil, com as 5 do documento (zerar com cada classe, todos os artefatos, item +10, Grok sem levar dano, zerar sem o Frasco Vigilante). O modo lento as desativa na partida em que for ligado. |
| Acessibilidade completa (19.4) | ✅ | Todos os itens da 19.4 estão em Opções. |
| Otimização final | 🟡 | Render em baixa resolução, orçamento de IA (20 inimigos com IA completa, IA simplificada além de 60 m), teto de partículas (300 por sistema, 5.000 no total), reaproveitamento de partículas e textos flutuantes, corte por distância de visão e neblina. Projéteis e inimigos não são reaproveitados e não há níveis de detalhe (LOD) por malha. |

| Critério de aceite | Estado | Observação |
|---|---|---|
| Todos os testes de 19.7 aprovados | 🟡 | Fórmulas, sobrevivência e artefatos: aprovados. Tempo para matar: simulado para todas as classes e alvos, 70 das 132 combinações dentro da meta (abaixo). Testes com pessoas: não feitos. |
| Nenhum erro crítico em 10 horas de teste contínuo | ❌ | O teste de fumaça joga todas as partes sem erro de script, mas não houve uma sessão de 10 horas. |
| Tempo de carregamento dentro da meta | 🟡 | No teste sem tela, cada região carrega em 0,3 a 0,9 s (meta: até 15 s em SSD); falta medir no hardware de referência, com placa de vídeo. |

## Lista final de verificação (20.5)

- [x] As 6 classes têm 5 habilidades com 5 graus cada e modificadores nos graus 3 e 5 (30 habilidades; o teste de fumaça usa as 30 no grau 5).
- [x] Cada classe tem 3 ramos de talentos com 40 pontos no total (14 + 13 + 13).
- [x] Sistema de nível de 1 a 50 com 3 pontos de atributo e 1 de habilidade por nível.
- [x] 6 atributos com limites suaves e fórmulas de derivados funcionando (verificados com os valores do documento no teste de balanceamento).
- [x] 13 espaços de equipamento + 3 de artefato + cinto + aljava.
- [x] 6 raridades, afixos (33), maldições (8) e lendários (10, mais 3 únicos).
- [x] Vestimentas com aparência e tinturas (12 tinturas; tela de aparência).
- [x] 20 artefatos com Poder, Preço e Despertar.
- [x] Consumíveis, munição, bombas, comida e materiais.
- [x] Criação com 4 profissões, qualidade, melhoria +1 a +10, runas, desmontagem, purificação e reforja.
- [x] 6 tipos de goblin, 5 tipos de ogro, 5 outros inimigos, versões Maculadas, elites e 6 chefes.
- [x] 7 regiões com clima, dia e noite e Lanternas (36 Lanternas).
- [x] 4 atos (17 missões principais), 16 missões secundárias, contratos e 3 finais.
- [x] Pixel 3D (render em baixa resolução, paleta, contornos de 1 pixel) e atmosfera dark fantasy em todas as regiões — veja as capturas.
- [x] Primeira pessoa com braços e arma na tela, sombra e reflexo do corpo inteiro.
- [x] Interface completa (28 telas), áudio dinâmico, salvamento, opções e acessibilidade.

## Testes da seção 19.7

| Teste | Resultado |
|---|---|
| Fórmulas (dano, defesa, XP, derivados) com valores conhecidos | ✅ Aprovado: tabela de XP, escala dos inimigos (A6), limites suaves, derivados iniciais de cada classe, defesa e dano (piso de 50% na fraqueza, teto de 80% de resistência, dano mínimo 1, críticos), escala de arma e as builds de referência A2–A4D. |
| Simulação de builds: tempo para matar no nível nativo | 🟡 70 de 132 combinações dentro da meta (tabela abaixo). |
| Sobrevivência: nenhum comum mata de vida cheia com um golpe | ✅ Aprovado. O golpe mais forte leva 28% da vida (Agarrão do Ogro Brutamontes contra o Necromante no nível 30); à noite no Mártir, 42%. |
| Artefatos: nenhuma combinação de 3 deixa imortal ou com dano infinito | ✅ Aprovado nas 1.140 combinações, com Despertar 3 e 4. |
| Testes de jogo com pessoas (3 sessões por ato) | ❌ Não feitos. |

### Tempo para matar

Segundos no nível nativo do alvo: **com o modelo de luta / só o dano**. Cada classe usa a build de
referência do apêndice A, equipamento médio da faixa (incomum, sem afixos) e as habilidades no grau
do nível. O modelo de luta conta a aproximação, uma esquiva para cada ataque do inimigo (tempo e
stamina), a recuperação, as fases, ondas e curas dos chefes e os cristais do Arauto; contra comuns,
é a média de 6 lutas seguidas com 8 s de caminhada entre elas e sem as supremas. "−" está abaixo da
meta e "+" acima. Metas: comuns de 2 a 8 s, ogros de 15 a 35 s, chefes de 3 a 8 minutos.

| Alvo | Nv | Guerreiro | Mago | Arqueiro | Ladino | Clérigo | Necromante |
|---|---|---|---|---|---|---|---|
| Goblin Saqueador | 2 | 2,8 / 1,3 | 2,1 / 1,3 | 3,9 / 3,0 | 3,3 / 1,8 | 2,2 / 0,7 | 2,7 / 1,8 |
| Goblin Arqueiro | 3 | 2,2 / 0,7 | 0,4 / 0,1 − | 2,1 / 1,3 | 2,8 / 1,3 | 1,0 / 0,1 − | 1,5 / 0,7 − |
| Goblin Lanceiro | 4 | 2,8 / 1,3 | 3,0 / 2,2 | 6,7 / 5,2 | 3,7 / 2,2 | 2,9 / 1,4 | 4,2 / 2,9 |
| Goblin Xamã | 6 | 2,2 / 0,7 | 1,8 / 1,0 − | 2,1 / 1,3 | 2,8 / 1,3 | 2,2 / 0,7 | 2,7 / 1,8 |
| Goblin Sapador | 10 | 2,2 / 0,7 | 1,5 / 0,7 − | 3,0 / 2,2 | 2,2 / 0,7 | 1,6 / 0,4 − | 1,2 / 0,7 − |
| Goblin Montador de Lobo | 8 | 4,0 / 2,6 | 3,4 / 3,1 | 8,2 / 6,4 + | 4,1 / 2,6 | 3,9 / 2,4 | 3,3 / 2,7 |
| Lobo Maculado | 4 | 2,8 / 1,3 | 1,8 / 1,0 − | 3,3 / 2,2 | 3,1 / 1,6 | 2,2 / 0,7 | 3,2 / 2,4 |
| Afogado | 12 | 5,1 / 3,1 | 5,5 / 4,2 | 7,8 / 7,1 | 4,4 / 2,9 | 4,7 / 3,1 | 3,3 / 2,6 |
| Aranha Tecelã | 18 | 5,1 / 3,1 | 2,5 / 1,7 | 6,1 / 5,3 | 3,8 / 2,3 | 3,7 / 2,4 | 5,6 / 4,2 |
| Cavaleiro Oco | 24 | 12,1 / 9,5 + | 10,4 / 9,7 + | 23,1 / 20,2 + | 17,6 / 11,9 + | 7,2 / 5,3 | 24,5 / 20,8 + |
| Cultista da Fenda | 26 | 2,0 / 1,7 | 2,2 / 1,4 | 4,4 / 3,7 | 3,5 / 2,0 | 3,5 / 2,0 | 2,3 / 2,5 |
| Ogro Brutamontes | 30 | 18,7 / 15,1 | 11,4 / 9,7 − | 31,3 / 27,4 | 23,8 / 19,2 | 19,9 / 15,7 | 15,0 / 12,2 |
| Ogro Arremessador | 18 | 16,6 / 13,4 | 12,7 / 12,0 − | 28,4 / 24,0 | 19,2 / 14,8 | 16,5 / 13,0 | 13,3 / 11,0 − |
| Ogro Açougueiro | 34 | 17,0 / 13,9 | 7,9 / 6,7 − | 27,4 / 24,0 | 21,0 / 15,3 | 21,9 / 19,3 | 11,6 / 11,0 − |
| Ogro Totêmico | 36 | 11,8 / 8,4 − | 8,6 / 7,3 − | 19,9 / 16,4 | 14,3 / 9,2 − | 10,4 / 7,8 − | 11,6 / 11,0 − |
| Ogro Couraçado | 20 | 36,2 / 29,3 + | 14,4 / 12,6 − | 58,2 / 51,7 + | 46,1 / 41,0 + | 18,0 / 15,2 | 22,3 / 19,1 |
| Grizzik | 10 | 169 / 136 − | 122 / 92 − | 244 / 175 | 172 / 153 − | 103 / 88 − | 129 / 102 − |
| A Afogada-Mãe | 18 | 102 / 77 − | 128 / 99 − | 177 / 128 − | 126 / 112 − | 65 / 58 − | 77 / 68 − |
| Mãe-Tecelã | 25 | 98 / 72 − | 64 / 54 − | 149 / 123 − | 133 / 111 − | 88 / 74 − | 104 / 90 − |
| O Bispo Sem Rosto | 32 | 86 / 69 − | 106 / 104 − | 209 / 122 | 113 / 105 − | 96 / 88 − | 164 / 116 − |
| Grok | 40 | 120 / 95 − | 92 / 81 − | 202 / 166 | 170 / 142 − | 109 / 97 − | 92 / 83 − |
| O Arauto da Fenda | 48 | 114 / 113 − | 120 / 150 − | 177 / 199 − | 152 / 170 − | 112 / 117 − | 115 / 131 − |

O que a tabela mostra:

- **Comuns**: quase todos entre 2 e 8 s. Mago, Clérigo e Necromante matam goblins frágeis em menos de
  2 s com habilidades de área; o Arqueiro passa um pouco da meta contra o Montador de Lobo.
- **Cavaleiro Oco** (comum, 7 a 25 s) e **Ogro Couraçado** (36 a 58 s para corte e perfuração)
  passam da meta por causa das resistências do documento: são feitos para pedir esmagamento ou magia
  (o Clérigo e o Mago ficam dentro ou abaixo).
- **Ogros**: dentro da meta para Guerreiro, Arqueiro, Ladino e Clérigo; Mago e Necromante ficam um
  pouco abaixo de 15 s.
- **Chefes**: de 1 a 4 minutos, abaixo da meta de 3 a 8, com a vida dos chefes do documento. Ajustar
  isso (vida, fases ou defesa dos chefes) depende de testes de jogo, porque esquivar, curar e
  posicionar-se de verdade costuma alongar bastante as lutas.
- No Arauto da Fenda o modelo de luta sai mais rápido que o de só dano. É uma distorção do modelo,
  ligada à janela de dano dobrado depois dos cristais, que não investiguei a fundo.

## Desempenho (19.6)

- Render em 480 × 270 (ajustável de 320 × 180 a 960 × 540) ampliado por vizinho mais próximo, com
  contorno por detecção de bordas no render pequeno.
- No máximo 20 inimigos com IA completa (os atentos ao jogador primeiro, depois os mais próximos);
  inimigos calmos a mais de 60 m usam a IA simplificada (4 atualizações por segundo, sem percepção
  nem animação). O console mostra a contagem com `fps`.
- No máximo 300 partículas por sistema e 5.000 ao mesmo tempo; sistemas de partículas, números de
  dano e textos flutuantes são reaproveitados.
- Árvores, pedras, grama e ruínas em MultiMesh, em blocos de 64 m que somem além da distância de
  visão (a grama antes, a 70 m); inimigos longe da vista ficam invisíveis; neblina.
- População: no máximo 160 inimigos vivos por região contando os grupos que surgem perto do jogador;
  no Bosque são cerca de 130 à noite (os testes mostram de 54 a 129 por região).
- Cada região é carregada inteira de uma vez, sem telas de carregamento dentro dela.
- Não medido: FPS no hardware mínimo e no recomendado e chamadas de desenho por quadro.

## O que falta e limitações conhecidas

- **Testes com pessoas**: nenhum. Duração do Ato I e da campanha, sensação de combate, dificuldade e
  clareza das missões não foram medidas.
- **Balanceamento dos chefes**: os tempos simulados ficam abaixo da meta (veja acima).
- **Desempenho no hardware de referência**: não medido; falta também um teste contínuo de 10 horas.
- **Otimização**: projéteis e inimigos não são reaproveitados e não há LOD por malha.
- **Arte e som**: tudo é gerado por código (modelos voxel, texturas, efeitos e música). Não há
  modelos, animações nem vozes feitos à mão como os da lista de produção do apêndice E.
- **Idioma**: só português do Brasil (os textos estão na tabela `data/strings_pt_BR.json`, pronta
  para outros idiomas). O console de depuração, ferramenta de desenvolvimento, tem textos fixos no
  código.
- **Valores assumidos** onde o documento não dá número: os de mergulho e fôlego debaixo d'água.
- **Capturas**: feitas com renderização por software numa tela virtual; numa placa de vídeo o
  resultado é o mesmo, mas a velocidade não é representativa.
