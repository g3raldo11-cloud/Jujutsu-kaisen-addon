"""Recorte dos personagens pelo contorno (arte do dono do projeto).

Regra: o personagem é tudo o que fica dentro do contorno de fora. Nada dentro do desenho vira
buraco: cabelo escuro, sombra e roupa preta ficam inteiros.

1. O fundo é cheio a partir da borda da imagem, andando só por pixel que é fundo de verdade
   (preto quase puro, branco quase puro ou transparente). Como o limite é bem baixo, a sombra
   do cabelo (que nunca é preto puro) segura o enchimento.
2. A arte tem um brilho roxo de uns 4 px em volta do contorno e uma rampa escura antes dele:
   isso é descascado de fora pra dentro, só enquanto o pixel for brilho ou quase preto.
3. Vão fechado (entre o braço e o corpo) só sai se for grande e todo de fundo puro.
4. Numa folha com várias figuras, cada pixel do desenho vai pra figura mais perto andando por
   dentro do desenho (distância geodésica): cabelo que encosta no vizinho não é cortado em reta.
"""
import numpy as np
from PIL import Image, ImageDraw


def _encher_pela_borda(livre):
    """Pixels de `livre` ligados à borda da imagem (4-conexo)."""
    im = Image.fromarray((livre * 255).astype(np.uint8)).convert("L")
    w, h = im.size
    for x in range(w):
        for y in (0, h - 1):
            if im.getpixel((x, y)) == 255:
                ImageDraw.floodfill(im, (x, y), 128)
    for y in range(h):
        for x in (0, w - 1):
            if im.getpixel((x, y)) == 255:
                ImageDraw.floodfill(im, (x, y), 128)
    return np.array(im) == 128


def _vizinho(m):
    """Pixels que encostam (4-conexo) em algum pixel de m."""
    v = np.zeros_like(m)
    v[1:, :] |= m[:-1, :]
    v[:-1, :] |= m[1:, :]
    v[:, 1:] |= m[:, :-1]
    v[:, :-1] |= m[:, 1:]
    return v


def rotular(m):
    """Componentes 4-conexos: (rótulos, tamanhos) com 0 = vazio."""
    from collections import deque
    h, w = m.shape
    rot = np.zeros((h, w), np.int32)
    tam = [0]
    for y0, x0 in zip(*np.nonzero(m)):
        if rot[y0, x0]:
            continue
        n = len(tam)
        rot[y0, x0] = n
        fila = deque([(y0, x0)])
        c = 0
        while fila:
            y, x = fila.popleft()
            c += 1
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < h and 0 <= xx < w and m[yy, xx] and not rot[yy, xx]:
                    rot[yy, xx] = n
                    fila.append((yy, xx))
        tam.append(c)
    return rot, tam


def mascara(rgba, fundo="preto", limiar=6, area_vao=500, descascar=6, vaos_ate_y=None, area_vao_alto=40):
    """Máscara do personagem (True = desenho) na resolução da fonte.

    fundo: "preto", "branco" ou "transparente". vaos_ate_y: acima dessa linha, vão fechado de
    fundo puro sai a partir de `area_vao_alto` px (fundo preso entre mechas de cabelo).
    """
    a = np.asarray(rgba).astype(np.int32)
    rgb = a[:, :, :3]
    mx, mn = rgb.max(axis=2), rgb.min(axis=2)
    if fundo == "transparente":
        puro = a[:, :, 3] < 128
    elif fundo == "branco":
        puro = mn >= 255 - limiar
    else:
        puro = mx <= limiar
    fora = _encher_pela_borda(puro)
    # vãos fechados de fundo puro (entre braço e corpo): só os grandes
    if fundo != "transparente":
        presos = puro & ~fora
        rot, tam = rotular(presos)
        for n in range(1, len(tam)):
            area = tam[n]
            if area < area_vao_alto:
                continue
            ys = np.nonzero(rot == n)[0]
            alto = vaos_ate_y is not None and ys.max() < vaos_ate_y
            if area >= area_vao or alto:
                fora |= rot == n
    # descasca a rampa escura e o brilho roxo que a arte tem por fora do contorno
    if fundo == "preto":
        g, r, b = rgb[:, :, 1], rgb[:, :, 0], rgb[:, :, 2]
        casca = (mx <= 22) | ((g <= 18) & (r >= 40) & (b >= 50))
    elif fundo == "branco":
        casca = mn >= 228
    else:
        casca = np.zeros(mx.shape, bool)
    for _ in range(descascar):
        tirar = casca & ~fora & _vizinho(fora)
        if not tirar.any():
            break
        fora |= tirar
    return ~fora


def sem_ilhas(m, minimo):
    """Tira pedacinhos soltos menores que `minimo` px."""
    rot, tam = rotular(m)
    tam = np.array(tam)
    pequenos = np.nonzero(tam < minimo)[0]
    saida = m.copy()
    saida[np.isin(rot, pequenos[pequenos > 0])] = False
    return saida


def maior_pedaco(m, junto=0.02):
    """Fica o maior pedaço e os pedaços com pelo menos `junto` do tamanho dele (bengala, enfeite)."""
    rot, tam = rotular(m)
    if len(tam) <= 1:
        return m
    tam = np.array(tam)
    grande = tam[1:].max()
    fica = np.nonzero(tam >= grande * junto)[0]
    return np.isin(rot, fica[fica > 0])


def separar(m, sementes, tinta=None, lento=10):
    """Rótulos (1..n, 0 = nenhum) de cada pixel de m pela semente mais perto andando por dentro
    de m (onda 4-conexa saindo de todas as sementes ao mesmo tempo). Com `tinta` (os traços
    pretos do desenho), a onda atravessa traço `lento` vezes mais devagar: cada figura enche a
    própria pele e roupa primeiro, e a divisa entre duas figuras que se encostam cai em cima do
    contorno desenhado (cotovelo com cotovelo, braço na frente do cabelo da vizinha)."""
    rot = np.zeros(m.shape, np.int16)
    for i, s in enumerate(sementes, 1):
        rot[s & m] = i
    livre = m & (rot == 0)
    h, w = m.shape
    volta = 0
    while livre.any():
        volta += 1
        restrita = tinta is not None and volta % lento != 0
        mudou = False
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            viz = np.zeros_like(rot)
            viz[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = \
                rot[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
            novo = livre & (viz > 0)
            if restrita:
                novo &= ~tinta
            if novo.any():
                rot[novo] = viz[novo]
                livre &= ~novo
                mudou = True
        if not mudou and not restrita:
            break
    return rot


def fechar_furos(rgba, maximo=120):
    """No sprite já reduzido: furo pequeno fechado por dentro do personagem (fresta de fundo entre
    cachos, que no tamanho do jogo parece buraco no cabelo) é pintado com a cor escura em volta.
    Vão grande (entre o braço e o corpo) continua vazado. Recebe e devolve um array RGBA."""
    a = np.array(rgba, copy=True)
    vazio = a[:, :, 3] == 0
    fora = _encher_pela_borda(vazio)
    furos = vazio & ~fora
    if not furos.any():
        return a
    rot, tam = rotular(furos)
    h, w = vazio.shape
    for n in range(1, len(tam)):
        if tam[n] > maximo:
            continue
        ys, xs = np.nonzero(rot == n)
        cores = []
        for y, x in zip(ys, xs):
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < h and 0 <= xx < w and a[yy, xx, 3] > 0 and rot[yy, xx] != n:
                    cores.append(a[yy, xx, :3])
        cor = (np.mean(cores, axis=0) * 0.85).astype(np.uint8) if cores else np.array([30, 16, 24], np.uint8)
        a[ys, xs, :3] = cor
        a[ys, xs, 3] = 255
    return a
