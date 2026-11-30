# Progresso — Doki Doki Padaria!

> **Pra retomar uma sessão:** leia este arquivo e depois `docs/biblia.md` (a fonte da verdade).
> Atualizado a cada lote: falas e escolhas por arquivo, o que falta, avisos do validador.

## Status das fases

| Fase | Conteúdo | Status |
|---|---|---|
| 1 | Bíblia: personagens, variáveis, flags, cronograma, rotas, ★, finais, plano de falas | ✅ concluída (v1.1) |
| 2 | Motor: projeto, autoloads, parser, palco, menus, save/load, opções, debug, validador, demo | 🚧 em andamento: arte dos 5 pretendentes e fonte prontas; motor a seguir |
| 3 | Prólogo, Ato 1 e minigame do bilhete (lotes de até ~400 falas) | ⏳ |
| 4 | Arraiá e Atos 2 e 3, uma rota por vez | ⏳ |
| 5 | Os 7 finais, galeria e final secreto | ⏳ |
| 6 | Polimento, balanceamento com bots, revisão e exportação | ⏳ |

## Falas e escolhas por arquivo

| Arquivo | Meta falas | Escritas | Meta escolhas | Escritas | Status |
|---|---|---|---|---|---|
| `roteiro/prologo.dlg` | 300 | 0 | 15 | 0 | 📝 |
| `roteiro/ato1/dia01.dlg` | 200 | 0 | 15 | 0 | 📝 |
| `roteiro/ato1/dia02.dlg` | 200 | 0 | 15 | 0 | 📝 |
| `roteiro/ato1/dia03.dlg` | 200 | 0 | 15 | 0 | 📝 |
| `roteiro/ato1/dia04.dlg` | 200 | 0 | 15 | 0 | 📝 |
| `roteiro/ato1/dia05.dlg` | 200 | 0 | 15 | 0 | 📝 |
| `roteiro/ato1/dia06.dlg` | 200 | 0 | 15 | 0 | 📝 |
| `roteiro/arraia.dlg` | 200 | 0 | 10 | 0 | 📝 |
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
| `roteiro/extras/reacoes_bilhete.dlg` | 135 | 0 | 25 | 0 | 📝 |
| `roteiro/extras/extras.dlg` | 15 | 0 | 7 | 0 | 📝 |
| **Total** | **5.000** | **0** | **300** | **0** | |
| `roteiro/demo.dlg` (fora da contagem) | ~60 | 0 | ~4 | 0 | 📝 Fase 2 |

## Próximo passo: Fase 2 (motor)

- [ ] `project.godot`: 640×360, stretch `viewport`, aspect `keep`, scale `integer`, filtro `Nearest`, janela 1280×720, tela cheia nas opções
- [ ] Autoloads: `GameState`, `Roteiro`, `SaveSystem`, `Audio`, `Transicao`
- [ ] Parser `.dlg` (`class_name`, sem depender de autoload) + executor, com as extensões da bíblia 7.2
- [ ] Cenas: MenuPrincipal, Palco, MapaDoBairro, Bilhete, TelaDeFinal, Galeria (+ Opções, Créditos, Histórico, Salvar/Carregar)
- [ ] Placeholders de imagem gerados em tempo de execução; áudio ausente = silêncio + aviso no console
- [x] Fonte pixel com acentos (Pixel Operator, CC0, em `assets/fontes/`; acentos ok; faltam ♥ ♪ ★ ª º, que o motor troca por ícones ou o validador acusa)
- [x] Sprites dos 5 pretendentes (6 expressões + chibi cada), gerados por `ferramentas/arte/gerar_sprites.py`
- [ ] Debug (F1, só em build de debug)
- [ ] `ferramentas/validar.gd` (sintaxe, referências, contagem, bots)
- [ ] `roteiro/demo.dlg` (~60 falas usando todos os comandos)
- [ ] `docs/lista_de_assets.md` e `README.md`
- [ ] `.gitignore` de projeto Godot (o atual é de Android)

## Pendências e riscos

- **Godot pra testar:** o Godot 4.7.2 foi baixado pelo redirecionador oficial do site (downloads.godotengine.org → espelho oficial), mas o sistema de permissões desta sessão bloqueou executar o binário. Precisa da autorização do usuário pra rodar o validador e testar as cenas. Sem isso, o código é escrito sem teste.
- **Fonte:** a Pixel Operator (CC0) também precisa ser baixada. Se o host dela estiver bloqueado, uma alternativa com acentos e licença livre pelo npm (que funciona aqui) é usar uma fonte pixel do pacote `@fontsource` (licença OFL); decidir na Fase 2.
- **Decisões ⚠️** da seção 18 da bíblia: esperando aprovação ou veto.

## Diário de lotes

| Data | Fase / lote | O que foi feito | Validador |
|---|---|---|---|
| 30/11/2026 | Fase 1 | `docs/biblia.md` v1.0 e este arquivo | — (ainda sem código) |
| 30/11/2026 | Fase 2 (arte) | Fonte Pixel Operator; sprites estilo VN anime dos 5 pretendentes (Geraldo a partir de foto de referência); bíblia v1.1 | — (Godot bloqueado) |
