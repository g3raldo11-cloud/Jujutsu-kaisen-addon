# Progresso — Doki Doki Padaria!

> **Pra retomar uma sessão:** leia este arquivo e depois `docs/biblia.md` (a fonte da verdade).
> Atualizado a cada lote: falas e escolhas por arquivo, o que falta, avisos do validador.

## Status das fases

| Fase | Conteúdo | Status |
|---|---|---|
| 1 | Bíblia: personagens, variáveis, flags, cronograma, rotas, ★, finais, plano de falas | ✅ concluída (v1.1) |
| 2 | Motor: projeto, autoloads, parser, palco, menus, save/load, opções, debug, validador, demo | ✅ concluída |
| 3 | Prólogo, Ato 1 e minigame do bilhete (lotes de até ~400 falas) | ✅ concluída (esperando o "ok" pra Fase 4) |
| 4 | Arraiá e Atos 2 e 3, uma rota por vez | ⏳ |
| 5 | Os 7 finais, galeria e final secreto | ⏳ |
| 6 | Polimento, balanceamento com bots, revisão e exportação | ⏳ |

## Falas e escolhas por arquivo

| Arquivo | Meta falas | Escritas | Meta escolhas | Escritas | Status |
|---|---|---|---|---|---|
| `roteiro/prologo.dlg` | 300 | 296 | 15 | 15 | ✅ |
| `roteiro/ato1/dia01.dlg` | 200 | 191 | 15 | 15 | ✅ |
| `roteiro/ato1/dia02.dlg` | 200 | 191 | 15 | 15 | ✅ |
| `roteiro/ato1/dia03.dlg` | 200 | 190 | 15 | 15 | ✅ |
| `roteiro/ato1/dia04.dlg` | 200 | 189 | 15 | 15 | ✅ |
| `roteiro/ato1/dia05.dlg` | 200 | 191 | 15 | 15 | ✅ |
| `roteiro/ato1/dia06.dlg` | 200 | 193 | 15 | 15 | ✅ |
| `roteiro/arraia.dlg` | 200 | 4 | 10 | 0 | 🚧 (só o `arraia_inicio` provisório; o Arraiá de verdade é da Fase 4) |
| `roteiro/rotas/mel/ato2.dlg` | 300 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/mel/ato3.dlg` | 260 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/cida/ato2.dlg` | 300 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/cida/ato3.dlg` | 260 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/geraldo/ato2.dlg` | 300 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/geraldo/ato3.dlg` | 260 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/stef/ato2.dlg` | 300 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/stef/ato3.dlg` | 260 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/edilaine/ato2.dlg` | 300 | 0 | 15 | 0 | 📝 |
| `roteiro/rotas/edilaine/ato3.dlg` | 260 | 0 | 15 | 0 | 📝 |
| `roteiro/finais/checagem.dlg` | 0 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final1_mel.dlg` | 40 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final2_cida.dlg` | 40 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final3_geraldo.dlg` | 40 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final4_stef.dlg` | 40 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final5_edilaine.dlg` | 40 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final6_pao_dormido.dlg` | 40 | 0 | 0 | 0 | 📝 |
| `roteiro/finais/final7_secreto.dlg` | 110 | 0 | 3 | 0 | 📝 |
| `roteiro/extras/reacoes_bilhete.dlg` | 135 | 59 | 25 | 10 | 🚧 (dias 3 e 5 ✅; 7, 11 e 14 na Fase 4) |
| `roteiro/extras/extras.dlg` | 15 | 36 | 7 | 6 | 🚧 (fofocas, alertas, Farofa, Solzinho ✅; `extra_pos_final7` na Fase 5) |
| **Total** | **5.000** | **1.540** | **300** | **121** | |
| `roteiro/demo.dlg` (fora da contagem) | ~60 | 60 | ~2 | 2 | ✅ Fase 2 |

## Fase 2 (motor): o que ficou pronto

- [x] `project.godot`: 640×360, stretch `viewport`, aspect `keep`, scale `integer`, filtro `Nearest`, janela 1280×720, tela cheia nas opções
- [x] Autoloads: `GameState`, `SaveSystem`, `Audio`, `Transicao`, `Roteiro`
- [x] Parser `.dlg` (`motor/dlg_parser.gd`, `class_name DlgParser`) + estado (`DlgEstado`) + executor (`DlgMotor`) com as extensões da bíblia 7.2
- [x] Cenas: MenuPrincipal, Palco, MapaDoBairro, Bilhete, TelaDeFinal, Galeria, Créditos (+ painéis de Opções, Histórico, Salvar/Carregar, Pausa e Debug)
- [x] Placeholders de imagem gerados em tempo de execução; áudio ausente = silêncio + aviso no console
- [x] Fonte pixel com acentos (Pixel Operator, CC0; ♥ ♪ ★ viram ícones 8×8)
- [x] Sprites dos 5 pretendentes **feitos a partir da arte do dono do projeto** (`arte_fonte/personagens/`): 240×360, 6 expressões + chibi cada, por `ferramentas/arte/converter_personagens.py`
- [x] Debug (F1, só em build de debug): editar variáveis e flags, pular pra nó, dar ingrediente, marcar finais
- [x] `ferramentas/validar.gd` (sintaxe, referências, alcance, flags, contagem, 140 caracteres, glifos da fonte, bots)
- [x] `ferramentas/teste_fumaca.gd` (joga a demo inteira sozinho: menu, falas, escolhas, mapa, bilhete, salvar/carregar, CG, final)
- [x] `ferramentas/capturar_telas.gd` (tira prints de todas as telas jogando a demo; precisa de tela ou `xvfb-run`)
- [x] `roteiro/demo.dlg` (60 falas usando todos os comandos)
- [x] `docs/lista_de_assets.md` e `README.md`
- [x] `.gitignore` de projeto Godot

## Fase 3: o que ficou pronto

- [x] Prólogo (296 falas, 15 escolhas) e Ato 1 inteiro (dias 1–6: 1145 falas, 90 escolhas): cada dia tem manhã, 5 tardes (o jogador vê 1) e noite; bilhetes #1, #2 e #3 nas noites dos dias 2, 4 e 6
- [x] Reações aos bilhetes #1 e #2 (dias 3 e 5) e os extras (fofocas do Juvenal, alertas do Ciúmetro, Farofa, Solzinho)
- [x] Fim provisório: `arraia_inicio` → "Continua no Arraiá..." (`@final 0 continua`)
- [x] Afeto rebalanceado pro orçamento da bíblia (5.2): apaixonado 80–88 no fim do dia 6, galinha abaixo de 40
- [x] Fundos novos: caixa (manhã e tarde), cozinha (tarde), Bar do Tião (noite), quintal do Arraiá (noite); 17 no total
- [x] Bot de interface jogou do "Novo jogo" até "Continua no Arraiá..." sem erro
- [x] Sprites dos personagens secundários (Juvenal, mãe do B3nny, Tadeu, Renan, Tião, Dênis, Dóris e a Jéssica em videochamada)

## Próximo passo: Fase 4

O Arraiá (`roteiro/arraia.dlg`: reação ao bilhete #3, barracas, quadrilha que trava a rota) e os Atos 2 e 3, uma rota por vez (bíblia 11 e 12).

## Pendências e riscos

- **Arte que falta:** os fundos das rotas (praça, galpão, casa da Cida, quintal da Edi...), as CGs, a música e os efeitos ainda são provisórios (o jogo roda com degradês e silêncio). A lista do que falta, com descrição, está em `docs/lista_de_assets.md`.
- **Idade da Edilaine:** a bíblia diz 47 anos; a arte nova parece mais jovem. Confirmar com o dono do projeto antes de escrever a rota dela.
- **Decisões ⚠️** da seção 18 da bíblia: esperando aprovação ou veto.

## Diário de lotes

| Data | Fase / lote | O que foi feito | Validador |
|---|---|---|---|
| 02/12/2026 | Fase 3 (recorte) | Recorte de todos os 67 sprites refeito pelo contorno: sem buraco no cabelo, sem corte reto entre as poses da folha, sem pedaço da vizinha; bíblia v1.7 | 0 erros; nenhum furo na cabeça de sprite nenhum |
| 02/12/2026 | Fase 3 (secundários) | Sprites dos personagens secundários (8 desenhos, 15 expressões); Juvenal, Tadeu e Tião entram em cena no Ato 1; bíblia v1.6 | 0 erros |
| 02/12/2026 | Fase 3, lote 4 | Dias 5 e 6 (bilhete #3), reações do dia 5, Arraiá provisório; +160 falas nos dias 2–6 (callbacks, Juvenal, Seu Tadeu, Seu Tião, a mãe); afeto rebalanceado; fundos do caixa, cozinha, Bar do Tião e Arraiá; bíblia v1.5 | 0 erros; Ato 1 1145/1200 ok; apaixonado 80–88, galinha ≤ 38, aleatório 23–29; fumaça ok; bot de interface ok |
| 30/11/2026 | Fase 1 | `docs/biblia.md` v1.0 e este arquivo | — (ainda sem código) |
| 30/11/2026 | Fase 2 (arte) | Fonte Pixel Operator; sprites estilo VN anime dos 5 pretendentes (Geraldo a partir de foto de referência); bíblia v1.1 | — (Godot bloqueado) |
| 02/12/2026 | Fase 3, lotes 2 e 3 | Dias 1 a 4 (manhã, 5 tardes, noite; bilhetes #1 e #2), reações do dia 3, extras (fofocas do Juvenal, alertas do Ciúmetro, Farofa, Solzinho) | 0 erros; os dias 2–4 ficaram abaixo de 200 falas (compensar nos dias 5–6); bots "perfeitos" já em 71–76 de afeto no dia 4 (rever) |
| 30/11/2026 | Fase 3, lote 1 | Prólogo completo (8 cenas, 15 escolhas, flags do 6.1); fim provisório "Continua no Arraiá..." (`@final 0 continua`); bots parciais no validador | 0 erros; avisos: flags do prólogo ainda sem callback (entram no Ato 1 e nas rotas) |
| 30/11/2026 | Fase 2 (motor) | Motor completo, telas, demo de 60 falas, validador, teste de fumaça e prints; sprites trocados pela arte do dono do projeto (30 expressões + 5 chibis); bíblia v1.2 | Godot 4.7.2: 0 erros, 13 avisos (só assets provisórios); demo 200/200 partidas ok; fumaça ok |
