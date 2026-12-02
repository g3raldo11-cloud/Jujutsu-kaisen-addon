# Doki Doki Padaria!

Visual novel / dating sim em pixel art, em português do Brasil, feita no **Godot 4** (GDScript).
O B3nny se muda pra Vila Fermento e vira freguês da Panificadora Doce Destino, onde cinco adultos
muito diferentes disputam (sem saber) o coração dele, enquanto a Dona Cida vigia tudo do caixa.
Romance leve, comédia, um Ciúmetro em forma de rolo de macarrão e sete finais.

![Menu principal](docs/capturas/menu.png)

| Palco | Minigame do bilhete |
|---|---|
| ![Palco](docs/capturas/palco.png) | ![Bilhete no saquinho](docs/capturas/bilhete.png) |

> **Status:** Fase 3 de 6 concluída: o prólogo e o Ato 1 inteiro (dias 1 a 6, com o mapa do bairro e
> três bilhetes) já dão pra jogar, até o "Continua no Arraiá...". O Arraiá, as rotas e os finais vêm nas próximas fases.
> Planejamento completo em [`docs/biblia.md`](docs/biblia.md); andamento em [`docs/progresso.md`](docs/progresso.md).

## Como jogar

1. Instale o **Godot 4.6 ou mais novo** (testado no 4.7.2), versão padrão (não precisa da .NET).
2. Abra o Godot, clique em **Importar** e escolha o arquivo `project.godot` desta pasta.
3. Aperte **F5** (ou o botão ▶).

No menu, **Novo jogo** começa a história (prólogo e Ato 1, até o Arraiá). Rodando pelo editor, o botão
**Demo do motor** mostra tudo o que o motor sabe fazer.

### Controles

| Ação | Teclas |
|---|---|
| Avançar | clique, Espaço ou Enter |
| Pular texto | segurar Ctrl (ou o botão **Pular**) |
| Histórico | rodinha do mouse pra cima (ou o botão **Histórico**) |
| Esconder a interface | clique direito ou H |
| Pausa (salvar, carregar, opções, menu) | Esc |
| Painel de debug (só rodando pelo editor) | F1 |

Os saves ficam na pasta de dados do usuário do Godot (`user://saves`), com 6 espaços, salvamento
automático a cada dia e uma miniatura da tela.

## Para quem vai mexer no projeto

### Validador (rode depois de qualquer mudança no roteiro)

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://ferramentas/validar.gd
```

O primeiro comando só é necessário uma vez (ou quando entrar arquivo novo): ele prepara a pasta
`.godot/`. O validador confere a sintaxe dos `.dlg`, os nós e pulos, personagens e emoções, se todo
nó tem saída, flags lidas e nunca escritas (e o contrário), o limite de 140 caracteres por fala, os
símbolos que a fonte não tem, a contagem de falas e escolhas por bloco e simula milhares de partidas
com bots. **Só siga em frente com 0 erros.** Avisos de asset faltando são normais enquanto a arte é
provisória.

### Teste de fumaça (joga a demo inteira sozinho)

```bash
godot --headless --path . --script res://ferramentas/teste_fumaca.gd
```

Passa pelo menu, falas, escolhas, mapa, bilhete, salvar/carregar, CG e final. Termina com `TUDO CERTO`.

### Prints de todas as telas

Precisa de uma tela (não funciona com `--headless`). Num servidor sem monitor, use `xvfb-run`:

```bash
xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://ferramentas/capturar_telas.gd -- --saida=/tmp/capturas
```

### Sprites dos personagens

A arte original dos cinco pretendentes (feita pelo dono do projeto) fica em
`arte_fonte/personagens/`. O conversor transforma cada desenho em sprite do jogo e pinta as seis
expressões por cima do rosto original (precisa de Python 3 com Pillow e NumPy):

```bash
python3 ferramentas/arte/converter_personagens.py
```

As poses de meio corpo vêm das folhas de 8 poses em `arte_fonte/poses/` (o mesmo comando converte).
O recorte segue o contorno do desenho (`ferramentas/arte/recorte.py`): só o fundo de fora sai, nada
vira buraco dentro do personagem, e nas folhas cada pose é separada da vizinha pelo traço desenhado
entre elas (ombro com ombro, cabelo com cabelo).
Os personagens secundários (`arte_fonte/npcs/`) têm um conversor próprio, que também separa a dupla
dos Irmãos Turbo, troca estampas de personagens de outros jogos por estampas inventadas e monta a
janelinha de videochamada da Jéssica:

```bash
python3 ferramentas/arte/converter_npcs.py
```

### Cenários

Os fundos (padaria, caixa, cozinha, rua, lan house, floricultura, kitnet, Bar do Tião e o quintal do
Arraiá, em várias horas do dia) e o mapa do bairro são desenhados em pixel art por código:

```bash
python3 ferramentas/arte/gerar_cenarios.py
```

Detalhes e a lista do que ainda falta (outros fundos, CGs, música, efeitos) em
[`docs/lista_de_assets.md`](docs/lista_de_assets.md).

### Escrevendo o roteiro

O roteiro fica em `roteiro/*.dlg`, num formato próprio e simples. A especificação completa está na
seção 7 da bíblia. Um gostinho:

```
== dia03_tarde_floricultura
@bg floricultura_tarde
@mostrar edilaine sorriso centro
edilaine [sorriso]: Ai, meu amor, chegou bem na hora do bolo de fubá!
? (O que eu digo?)
* Elogiar as flores. {edilaine += 2}
    edilaine [gargalhada]: Ah, para! Fala mais!
* Pedir o bolo. {edilaine += 1; ciume += 2} -> dia03_bolo
[se furou_fila_d0] edilaine [brava]: E não pensa que eu esqueci da fila, hein!
-> dia03_noite
```

### Estrutura

| Pasta | O que tem |
|---|---|
| `autoload/` | `GameState`, `SaveSystem`, `Audio`, `Transicao`, `Roteiro` |
| `motor/` | parser e executor do `.dlg`, estado do jogo, lógica do bilhete, dados do elenco |
| `cenas/` | menu, palco, mapa do bairro, bilhete, tela de final, galeria, créditos |
| `ui/` | tema, painéis (histórico, opções, salvar/carregar, debug), Ciúmetro, arte provisória |
| `roteiro/` | os `.dlg` (por enquanto, a demo) |
| `data/` | palavras do minigame do bilhete |
| `assets/` | sprites, fonte, ícones (e, no futuro, fundos, CGs, música e efeitos) |
| `arte_fonte/` | desenhos originais dos personagens (o Godot ignora esta pasta) |
| `ferramentas/` | validador, teste de fumaça, prints e o conversor de sprites |
| `docs/` | bíblia, progresso, lista de assets e prints |

### Exportar (Windows e Linux)

A exportação entra na Fase 6. Ao criar os presets em **Projeto > Exportar**, coloque
`*.dlg, *.json` em **Filtros para exportar arquivos que não são recursos**, senão o roteiro e as
palavras do bilhete ficam de fora do executável.

## Créditos e licenças

- Arte dos personagens: dono do projeto.
- Fonte: Pixel Operator, de Jayvee Enaguas (CC0 1.0).
- Motor: Godot Engine (licença MIT; o aviso completo aparece nos créditos do jogo).
- Jogo inspirado no *formato* das visual novels de romance, com identidade própria: personagens,
  textos, arte, músicas e interface são originais.
