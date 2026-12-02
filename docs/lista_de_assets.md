# Lista de assets — Doki Doki Padaria!

O que o jogo usa, onde fica, em que tamanho e o que já existe. Os ids vêm da bíblia (seções 3.1, 4 e 17).
Asset que não existe **não quebra o jogo**: imagem vira arte provisória gerada na hora e som vira
silêncio com um aviso no console. O validador lista os que faltam (`AVISO … asset faltando`).

Legenda: ✅ pronto · ⏳ provisório (falta a arte de verdade) · ➖ opcional

## Regras gerais

- **Resolução base:** 640×360. O jogo amplia por número inteiro (1280×720 na janela), sem borrar.
- **Pixel art:** sem anti-serrilhado, sem filtro. PNG com transparência.
- **Paleta da interface:** rosa-morango `#E8506E`, creme `#FFF4E0`, caramelo `#C68642`, marrom-texto `#4A2C21`.
- **Áudio:** OGG Vorbis. Música em loop; efeitos curtos. Tudo original (nada de DDLC nem de outros jogos).
- **Identidade própria:** nada copiado de Doki Doki Literature Club (personagens, textos, arte, músicas, interface).

## Personagens

### Pretendentes ✅

`assets/personagens/<id>/<id>_<emocao>.png` · **240×360** (altura inteira da tela, pés fora dela) · `<id>_chibi.png` **32×32**

Feitos a partir da **arte original do dono do projeto**, guardada em `arte_fonte/personagens/<id>.webp`
(corpo inteiro, 1024×1536; o `.gdignore` faz o Godot ignorar essa pasta). Pra gerar de novo:

```bash
python3 ferramentas/arte/converter_personagens.py
```

Duas fontes de arte por personagem: o **corpo inteiro** (`arte_fonte/personagens/<id>.webp`) e a
**folha de 8 poses** de meio corpo (`arte_fonte/poses/<id>.webp`, convertida por
`ferramentas/arte/converter_poses.py` na mesma escala e com a cabeça no mesmo lugar).

| id | Do corpo inteiro | Da folha de poses (na ordem da folha) | Pintadas por cima |
|---|---|---|---|
| `mel` | feliz (desenho original), neutra | emburrada, piscadinha, pensativa, brava, corada, triste, determinada, surpresa | — |
| `cida` | desconfiada (original), rindo, emocionada | neutra, bronca, pensativa, brava, encabulada, entediada, ciumenta, surpresa | — |
| `geraldo` | — (só a folha, de camiseta preta) | serio, animado, pensativo, bravo, envergonhado, entediado, orgulhoso, surpreso | neutro, gargalhada, apaixonado, choro |
| `stef` | neutra (original) | seria, empolgada, pensativa, irritada, corada, insegura, convencida, surpresa | — |
| `edilaine` | neutra (original), gargalhada, emocionada | seria, sorriso, pensativa, brava, encabulada, saudosa, orgulhosa, surpresa | — |

Como funciona: `converter_personagens.py` tira o fundo (e os vãos entre cachos e braços), reduz pra
pixel art limpa e põe os pés num "chão" abaixo da tela (quem é mais baixo aparece mais baixo).
`expressoes.py` pinta olhos, sobrancelhas, boca e efeitos (rubor, gota, lágrimas, veia de raiva,
corações, estrelinhas, reflexo nos óculos, aura de ciúme) por cima do rosto original, usando um
mapa do rosto de cada um. **Se a arte de um personagem mudar**, o mapa do rosto dele em
`expressoes.py` (posição dos olhos, boca, sobrancelhas) precisa ser conferido de novo.

### Secundários ➖

Opcionais: sem arte, aparece um boneco provisório na cor do personagem com o nome e a emoção.
Mesmo formato dos pretendentes (240×360, pés fora da tela).

| id | Quem é | Expressões |
|---|---|---|
| `juvenal` ✅ | Seu Juvenal, 74, aposentado fofoqueiro: careca de lado grisalho, bigodão, casaco de lã e bengala | neutro, fofocando, rindo |
| `mae` ✅ | Dona Rosângela, mãe do B3nny: coque, avental florido, chinelo, mãos na cintura | sorriso, brava |
| `tadeu` ✅ | Seu Tadeu, 61, dono da lan house: bigode, camisa polo listrada, braços cruzados | neutro, empolgado |
| `renan` ✅ | Renan, 33, ex do Geraldo: barba, camiseta preta de banda, bermuda | neutro, envergonhado |
| `tiao` ✅ | Seu Tião, dono do bar do karaokê: cabelo grisalho preso, camisa de notas musicais, avental "Karaokê", microfone | neutro |
| `denis` ✅ | Dênis, 28, um dos Irmãos Turbo: óculos, fone no pescoço, camiseta com o raio da dupla | neutro, convencido |
| `doris` ✅ | Dóris, 28, a outra metade dos Irmãos Turbo: óculos, cabelo comprido, raio rosa na camiseta | neutra, convencida |
| `jessica` ✅ | Jéssica, 25, filha da Edilaine, numa janelinha de videochamada (do ombro pra cima) | video |
| `farofa` | gato laranja da padaria, gordinho | neutro, dormindo |
| `zepalha` | o espantalho do Arraiá, chapéu de palha e camisa xadrez | neutro |

Os ✅ vêm da arte do dono do projeto (`arte_fonte/npcs/`), convertida por `ferramentas/arte/converter_npcs.py`.
O Valdir, a Dona Nice e o Marcinho só aparecem por áudio (sem sprite). As estampas originais com personagens
de outros jogos (no Dênis e na Dóris) e o pôster do quarto da Jéssica não entram no jogo.

## Fundos (17 ✅, o resto ⏳)

`assets/fundos/<local>_<hora>.png` · **640×360** · sem arte, o jogo pinta um degradê na cor do lugar
(mais escuro de noite). `preto` e `branco` o motor gera sozinho.

Os prontos são desenhados por código em pixel art por `ferramentas/arte/gerar_cenarios.py`
(cada lugar uma vez; a hora muda a vista das janelas, acende as lâmpadas e pinta a luz):

```bash
python3 ferramentas/arte/gerar_cenarios.py
```

Prontos: `padaria_manha`, `padaria_tarde`, `padaria_noite`, `rua_manha`, `rua_tarde`, `rua_noite`,
`lanhouse_tarde`, `lanhouse_noite`, `floricultura_manha`, `floricultura_tarde`, `casa_b3nny_manha`,
`casa_b3nny_noite`, `caixa_manha`, `caixa_tarde`, `cozinha_tarde`, `bar_tiao_noite`, `arraia_noite`.
Os outros da tabela abaixo continuam provisórios.

| Fundo | Descrição |
|---|---|
| `casa_b3nny_manha`, `casa_b3nny_noite` | kitnet do B3nny: caixas de mudança, colchão no chão, geladeira só com ketchup, janela pra rua |
| `rua_manha`, `rua_tarde`, `rua_noite` | Rua do Fermento: poste com fiação, vitrines da padaria e da floricultura lado a lado |
| `padaria_manha`, `padaria_tarde`, `padaria_noite` | salão da Doce Destino: balcão de vidro com doces, caixa com TV pequena, foto antiga, mesinhas |
| `balcao_manha`, `balcao_tarde` | close da vitrine de doces da Mel, bandejas de sonho |
| `caixa_manha`, `caixa_tarde` ✅ | close do caixa: registradora antiga, caderninho de fiado, rolo de macarrão no balcão, TVzinha, retrato do Seu Arlindo, placa "Fiado só amanhã", porta de vidro com o sino |
| `cozinha_madrugada`, `cozinha_manha`, `cozinha_tarde` (✅ só a tarde) | cozinha: forno de lastro, azulejo com faixa azul, rádio velho, o pote da Teimosa, sacos de farinha com o Farofa, mesa de inox |
| `camara_fria_noite` | câmara fria: porta de inox, prateleiras, fumacinha gelada |
| `arraia_noite` ✅ | quintal dos fundos no Arraiá: faixa "Arraiá da Doce Destino", bandeirinhas, barracas, portão com o espantalho, fogueira cenográfica |
| `lanhouse_tarde`, `lanhouse_noite` | Pixel Point: PCs antigos com luz colorida, pôsteres de jogos inventados, sofá remendado |
| `floricultura_manha`, `floricultura_tarde` | Flores da Edi: baldes de flores, balcão de madeira, rádio, vitrine virada pra padaria |
| `praca_tarde`, `praca_noite` | praça: coreto, bancos, sorveteria, ponto de ônibus, sapataria com placa "Aluga-se" |
| `fogueira_noite` | praça no São João: fogueira, quentão, barracas |
| `bar_tiao_noite` ✅ | Bar do Tião: karaokê, palquinho com microfone de fita isolante, luzinhas de Natal, fotos das quintas |
| `galpao_noite` | Forró do Galpão: salão de forró com sanfoneiro |
| `casa_cida_noite` | sala da Cida: paninhos de crochê, TV de tubo, fotos do Seu Arlindo |
| `quintal_edi_tarde` | quintal da Edi: horta, capuchinhas, varal, cadeira de fio |
| `escola_tarde` | escola de confeitaria Açúcar & Arte: bancadas, batedeiras |
| `feira_manha` | feira de sábado: barracas de frutas e pastel |
| `baile_noite` | Baile da Saudade no centro comunitário: bola espelhada |

## CGs (ilustrações dos finais) ⏳

`assets/cgs/<id>.png` · **640×360** · sem arte, aparece "Ilustração: <id> (arte provisória)".

| id | Cena |
|---|---|
| `final_1` | fachada rosa da *Sonhos da Mel*, a Mel e o B3nny com um sonho na mão |
| `final_2` | a Cida e o B3nny dançando bolero entre potes de massa madre com laço |
| `final_3` | palco do Arraiá, dois microfones, chuva de confete de farinha (Geraldo) |
| `final_4` | sofá da Pixel Point, dois controles; a Mel ao fundo com o cartaz "VAI STEF" |
| `final_5` | a Edilaine gargalhando com o bolo torto e o Solzinho (muda de girassol) florido |
| `final_6` | o B3nny sozinho no degrau da padaria com um pão dormido, a festa ao fundo |
| `final_6_flagra` | a Cida lendo o "caderninho de flagra", a vila de braços cruzados |
| `final_7` | a grande festa na padaria, todo mundo junto, a Cida olhando pra tela |

## Música ⏳

`assets/musica/<nome>.ogg` · loop · todas originais.

| Nome | Clima |
|---|---|
| `tema_menu` | tema principal, fofo e animado (sanfona + chiptune) |
| `manha_padaria` | manhã tranquila na padaria, alegre |
| `tranquila` | conversa calma |
| `comedia` | trapalhada, saltitante |
| `romance` | momento doce, piano suave |
| `ciume` | tensão cômica (a Cida de olho) |
| `triste` | momento triste, lento |
| `decisao` | escolha importante, suspense leve |
| `arraia` | festa junina, forró animado |
| `noite_em_casa` | noite na kitnet, calma e solitária |
| `lanhouse` | chiptune de fliperama (Pixel Point) |
| `forro` | forró pé de serra |
| `serenata` | violão romântico (músicas do Geraldo) |
| `mapa` | tema do mapa do bairro, leve |
| `bilhete` | tema do minigame do bilhete, caixinha de música |
| `festa` | festa grande, final |
| `glitch` | ruído e distorção (quarta parede) |
| `creditos` | créditos, nostálgico |

## Efeitos sonoros ⏳

`assets/sfx/<nome>.ogg` · curtos.

`sino_porta` (sininho da porta da padaria), `caixa_registradora`, `rolo_macarrao` (batida na palma da mão),
`coracao` (batida de coração), `clique` (aparecem as escolhas), `confirma` (escolha feita), `papel`
(palavra no bilhete), `glitch`, `porta`, `celular`, `mensagem`, `risadas`, `sanfona`, `fogos`, `camera`
(flash), `forno`, `sova` (massa batendo), `pulo` (chibi pulando), `miau` (Farofa), `aplausos`,
`vento_frio`, `ingrediente` (achou ingrediente secreto), `jingle_final`, `despertador`, `chuva`,
`fogueira`, `microfone` (microfonia), `tropeco`.

**Voz (blips):** o autoload `Audio` gera um bipe curto com o tom de cada personagem. Se existir
`assets/sfx/blip.ogg`, ele vira a base.

## Interface

| Arquivo | Status | Descrição |
|---|---|---|
| `assets/ui/icones/coracao.png`, `nota.png`, `estrela.png` | ✅ | ícones 8×8 que trocam ♥ ♪ ★ no texto (a fonte não tem esses símbolos) |
| `assets/ui/mapa_bairro.png` | ✅ | mapa do bairro 640×360 visto de cima (gerado por `gerar_cenarios.py`): padaria (balcão, caixa e cozinha), floricultura ao lado, praça com coreto, Pixel Point do outro lado da praça, casas e a kitnet do B3nny. Os botões do mapa ficam em cima dos prédios |
| `assets/ui/ciumetro.png` | ➖ | rolo de macarrão em 4 estados (frio, morno, quente, pegando fogo); hoje é desenhado por código |
| `assets/ui/papel_bilhete.png` | ➖ | papelzinho do bilhete; hoje é um painel creme |
| ícones dos 5 ingredientes, moldura da Galeria, logo | ➖ | hoje são texto e painéis |

## Fonte ✅

`assets/fontes/PixelOperator.ttf`, `PixelOperator-Bold.ttf`, `PixelOperator8.ttf` (Pixel Operator,
de Jayvee Enaguas, licença CC0). Tem todos os acentos do português. Não tem ♥ ♪ ★ ª º ¹²³: o motor
troca ♥ ♪ ★ por ícones e o validador avisa se aparecer outro símbolo que a fonte não tem.
