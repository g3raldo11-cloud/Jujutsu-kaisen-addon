"""Converte as folhas de 8 poses de cada personagem (arte do dono do projeto) em sprites do jogo.

Entrada: arte_fonte/poses/<id>.webp  (1199x1312, fundo preto, 4 colunas x 2 linhas, meio corpo)
Saída:   imagens 240x360 no mesmo enquadramento dos sprites de corpo inteiro (converter_personagens.py):
         mesma escala da cabeça e a cabeça no mesmo lugar, pra trocar de pose sem o personagem pular.
Como a folha corta o corpo na altura do quadril, a parte de baixo é completada esticando a última
faixa de roupa até o pé da tela (fica quase toda atrás da caixa de texto).

Recorte (recorte.py): a folha é recortada pelo contorno (nada vira buraco dentro do desenho) e
as figuras que se encostam são separadas pelo traço desenhado entre elas (mascaras_das_figuras).

As 8 poses da folha, na ordem: 1 braços cruzados · 2 apontando · 3 mão no queixo · 4 bravo (💢) ·
5 mão na nuca, sem graça · 6 mão no rosto, desanimado · 7 olhos fechados, braços cruzados · 8 susto.
"""
import os
from collections import deque

import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import recorte  # noqa: E402

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FOLHAS = os.path.join(RAIZ, "arte_fonte", "poses")
TELA_W, TELA_H = 240, 360

# escala da folha pro jogo (cabeça do mesmo tamanho do sprite de corpo inteiro), cor do cabelo
# (pra achar o centro da cabeça sem confundir com braço levantado), cores da paleta
CONFIG = {
    "cida": {"escala": 0.40, "cabelo": (184, 168, 214), "cores": 48, "furos": 120},
    "mel": {"escala": 0.41, "cabelo": (150, 62, 48), "cores": 48, "furos": 300},
    "edilaine": {"escala": 0.395, "cabelo": (48, 22, 34), "cores": 48, "furos": 300},
    "stef": {"escala": 0.395, "cabelo": (88, 36, 138), "cores": 48, "furos": 300},
    "geraldo": {"escala": 0.41, "cabelo": (34, 26, 30), "cores": 48, "furos": 120},
}

# pose da folha (1 a 8) -> emoção do jogo
EMOCOES = {
    "mel": {1: "emburrada", 2: "piscadinha", 3: "pensativa", 4: "brava", 5: "corada", 6: "triste",
            7: "determinada", 8: "surpresa"},
    "cida": {1: "neutra", 2: "bronca", 3: "pensativa", 4: "brava", 5: "encabulada", 6: "entediada",
             7: "ciumenta", 8: "surpresa"},
    "edilaine": {1: "seria", 2: "sorriso", 3: "pensativa", 4: "brava", 5: "encabulada", 6: "saudosa",
                 7: "orgulhosa", 8: "surpresa"},
    "stef": {1: "seria", 2: "empolgada", 3: "pensativa", 4: "irritada", 5: "corada", 6: "insegura",
             7: "convencida", 8: "surpresa"},
    "geraldo": {1: "serio", 2: "animado", 3: "pensativo", 4: "bravo", 5: "envergonhado", 6: "entediado",
                7: "orgulhoso", 8: "surpreso"},
}


def reduzir(rgb, m, escala):
    """Média de área só dentro da máscara; alfa 0 ou 255."""
    h, w = m.shape
    tw, th = max(1, round(w * escala)), max(1, round(h * escala))
    mf = m.astype(np.float32)

    def media(canal):
        return np.array(Image.fromarray(canal.astype(np.float32), mode="F").resize((tw, th), Image.BOX))

    peso = media(mf)
    out = np.zeros((th, tw, 4), np.uint8)
    for c in range(3):
        out[:, :, c] = np.clip(media(rgb[:, :, c] * mf) / np.maximum(peso, 1e-6), 0, 255)
    out[:, :, 3] = np.where(peso >= 0.5, 255, 0)
    return out


def componentes(alfa):
    """Rótulos 4-conexos (0 = vazio) e tamanhos."""
    h, w = alfa.shape
    rot = np.zeros((h, w), np.int32)
    tam = [0]
    for y0, x0 in zip(*np.nonzero(alfa)):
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
                if 0 <= yy < h and 0 <= xx < w and alfa[yy, xx] and not rot[yy, xx]:
                    rot[yy, xx] = n
                    fila.append((yy, xx))
        tam.append(c)
    return rot, tam


def ancora(rgba, cor_cabelo, faixa=0.11, tol=60):
    """(topo, centro x da cabeça) do corpo principal: topo = primeira linha com pixel dele;
    centro = média do x dos pixels com cor de cabelo na faixa de cima (ignora braço levantado)."""
    alfa = rgba[:, :, 3] > 0
    rot, tam = componentes(alfa)
    principal = int(np.argmax(tam[1:])) + 1
    corpo = rot == principal
    ys, xs = np.nonzero(corpo)
    topo, base = ys.min(), ys.max()
    y1 = topo + max(6, int((base - topo) * faixa))
    banda = corpo[topo:y1]
    cor = rgba[topo:y1, :, :3].astype(int)
    perto = np.sum((cor - np.array(cor_cabelo)) ** 2, axis=2) < tol * tol
    sel = banda & perto
    if sel.sum() < 10:
        sel = banda
    return int(topo), float(np.nonzero(sel)[1].mean()), rot, principal


def _casas(m, faixa=24):
    """(casa, perto): rótulo do lugar de cada figura na folha (1..8) e quem está a menos de
    `faixa` px de uma divisa entre casas. 4 colunas iguais; a divisa entre as fileiras é a linha
    mais vazia perto do meio de cada coluna (o coque de baixo sobe além dela)."""
    h, w = m.shape
    casa = np.zeros((h, w), np.int16)
    perto = np.zeros((h, w), bool)
    for col in range(4):
        x0, x1 = col * w // 4, (col + 1) * w // 4
        perfil = m[:, x0 + (x1 - x0) // 5: x1 - (x1 - x0) // 5].sum(axis=1)
        a, b = int(h * 0.40), int(h * 0.58)
        corte = a + int(np.argmin(perfil[a:b]))
        casa[:corte, x0:x1] = col + 1
        casa[corte:, x0:x1] = 5 + col
        perto[max(0, corte - faixa):corte + faixa, x0:x1] = True
        if col:
            perto[:, max(0, x0 - faixa):x0 + faixa] = True
    return casa, perto


def _pedacos(rgba, m, limiar_tinta=45, cores=12):
    """Pedaços do desenho: áreas fechadas pelos traços pretos e, dentro delas, separadas por cor
    (pele, roupa, cabelo). Um braço de pele que encosta numa camiseta preta sem traço no meio
    vira pedaço próprio. Devolve (rótulos, tamanhos)."""
    rgb = rgba[:, :, :3]
    tinta = rgb.max(axis=2) < limiar_tinta
    dentro = m & ~tinta
    amostra = rgb[dentro][::7][None, :, :].astype(np.uint8)
    pal = Image.fromarray(amostra).quantize(colors=cores, method=Image.Quantize.MEDIANCUT, kmeans=2)
    classe = np.array(Image.fromarray(rgb.astype(np.uint8)).quantize(palette=pal, dither=Image.Dither.NONE))
    rot = np.zeros(m.shape, np.int32)
    tam = [0]
    for k in range(cores):
        r, t = recorte.rotular(dentro & (classe == k))
        sel = r > 0
        rot[sel] = r[sel] + len(tam) - 1
        tam.extend(t[1:])
    return rot, tam


def _arestas(regioes, raio=3):
    """Pares de pedaços que se encostam (até `raio` px, pra atravessar o traço preto entre eles)
    e quanto se encostam."""
    h, w = regioes.shape
    pares = []
    for d in range(1, raio + 1):
        for dy, dx in ((0, d), (d, 0)):
            a = regioes[:h - dy, :w - dx]
            b = regioes[dy:, dx:]
            sel = (a > 0) & (b > 0) & (a != b)
            pa, pb = a[sel].astype(np.int64), b[sel].astype(np.int64)
            pares.append(np.minimum(pa, pb) * (1 << 31) + np.maximum(pa, pb))
    if not pares:
        return np.zeros(0, np.int64), np.zeros(0, np.int64), np.zeros(0, np.int64)
    chaves, cont = np.unique(np.concatenate(pares), return_counts=True)
    return chaves >> 31, chaves & ((1 << 31) - 1), cont


def _partir_emendados(regioes, tam, casa, perto, minimo=1500, quadro=12):
    """Pedaço grande espalhado por duas casas (mechas de figuras vizinhas emendadas sem traço):
    a parte de cada casa vira um pedaço, e a faixa da divisa vira quadradinhos, que cada figura
    disputa pela ligação. Devolve (rótulos, tamanhos)."""
    n = len(tam)
    sel = regioes > 0
    cont = np.zeros((n, 9), np.int64)
    np.add.at(cont, (regioes[sel], casa[sel]), 1)
    tam_a = np.array(tam)
    emendado = (cont.max(axis=1) < 0.85 * np.maximum(1, tam_a)) & (tam_a >= minimo)
    emendado[0] = False
    if not emendado.any():
        return regioes, tam
    rot = regioes.astype(np.int64).copy()
    alvo = emendado[regioes] & sel
    ys, xs = np.nonzero(alvo)
    chave = np.where(perto[ys, xs],
                     1_000_000 + (ys // quadro) * 1000 + xs // quadro,   # quadradinho da faixa
                     casa[ys, xs].astype(np.int64))                     # parte de cada casa
    combo = regioes[ys, xs].astype(np.int64) * 10_000_000 + chave
    _, novos = np.unique(combo, return_inverse=True)
    rot[ys, xs] = n + novos
    _, rot_compacto = np.unique(rot, return_inverse=True)
    rot = rot_compacto.reshape(regioes.shape).astype(np.int32)
    return rot, np.bincount(rot.ravel()).tolist()


def _crescer(rgba, regioes, tam, casa, nucleo, sigma=40.0):
    """Dono de cada pedaço (0 = sem ligação com figura nenhuma). Cada figura começa pelos pedaços
    do meio da própria casa e vai crescendo sempre pela ligação mais forte da folha inteira:
    pedaços que se encostam muito e têm cor parecida (pele com pele, mecha com mecha). A divisa
    entre duas figuras cai onde a ligação é fraca (pele encostando em cabelo, traço preto)."""
    import heapq
    n = len(tam)
    rgb = rgba[:, :, :3].astype(np.float64)
    ys, xs = np.nonzero(regioes)
    lab = regioes[ys, xs]
    media = np.zeros((n, 3))
    for c in range(3):
        np.add.at(media[:, c], lab, rgb[ys, xs, c])
    media /= np.maximum(1, np.array(tam))[:, None]
    # semente: pedaço com a maior parte no meio da casa
    cont = np.zeros((n, 9), np.int64)
    np.add.at(cont, (lab, np.where(nucleo[ys, xs], casa[ys, xs], 0)), 1)
    dono = np.zeros(n, np.int16)
    for r in range(1, n):
        k = int(np.argmax(cont[r, 1:])) + 1
        if cont[r, k] >= 0.6 * tam[r]:
            dono[r] = k
    a, b, c_ = _arestas(regioes)
    viz = [[] for _ in range(n)]
    for x, y, q in zip(a.tolist(), b.tolist(), c_.tolist()):
        d2 = float(((media[x] - media[y]) ** 2).sum())
        forca = q * np.exp(-d2 / (2 * sigma * sigma))
        viz[x].append((forca, y))
        viz[y].append((forca, x))
    fila = []
    for r in range(1, n):
        if dono[r]:
            for f, v in viz[r]:
                if not dono[v]:
                    heapq.heappush(fila, (-f, v, int(dono[r])))
    while fila:
        f, v, k = heapq.heappop(fila)
        if dono[v]:
            continue
        dono[v] = k
        for f2, u in viz[v]:
            if not dono[u]:
                heapq.heappush(fila, (-f2, u, k))
    # revisão sem depender da ordem: cada pedaço que não é semente fica com a figura a que ele
    # está mais ligado somando todos os vizinhos (o cotovelo grudado no antebraço volta pra dona)
    semente = np.zeros(n, bool)
    for r in range(1, n):
        k = int(np.argmax(cont[r, 1:])) + 1
        semente[r] = cont[r, k] >= 0.6 * tam[r]
    for _ in range(4):
        mudou = False
        for r in range(1, n):
            if semente[r] or not viz[r]:
                continue
            votos = np.zeros(9)
            for f2, u in viz[r]:
                if dono[u]:
                    votos[dono[u]] += f2
            k = int(np.argmax(votos))
            if votos[k] > 0 and k != dono[r]:
                dono[r] = k
                mudou = True
        if not mudou:
            break
    return dono


def mascaras_das_figuras(rgba, limiar_tinta=45):
    """As 8 figuras da folha, cada uma inteira e separada da vizinha pelo contorno desenhado.

    O desenho é dividido em pedaços (_pedacos: cada área fechada pelos traços pretos e da mesma
    cor: um braço, uma mecha, a blusa). Cada pedaço vai inteiro pra figura em cuja casa ele está quase todo, então
    a divisa entre duas figuras que se encostam (ombro com ombro, cabelo com cabelo, cotovelo na
    frente do cabelo da vizinha) cai sempre em cima de um traço, nunca no meio de um braço. Os
    traços vão pra figura do pedaço mais perto. Pedaço que ficou solto do resto da própria figura
    (mecha que passou pra casa vizinha) volta pra figura em que ele encosta."""
    m = recorte.sem_ilhas(recorte.mascara(rgba, "preto"), 30)
    casa, perto = _casas(m)
    h, w = m.shape
    nucleo = np.ones(m.shape, bool)  # o meio de cada casa, longe das divisas
    for k in (1, 2, 3):
        nucleo[:, k * w // 4 - 70:k * w // 4 + 70] = False
    nucleo &= ~perto
    regioes, tam = _pedacos(rgba, m, limiar_tinta)
    regioes, tam = _partir_emendados(regioes, tam, casa, perto)
    tam[0] = 0
    dono_r = _crescer(rgba, regioes, tam, casa, nucleo)
    # pedaço sem ligação nenhuma (enfeite solto, 💢, !!): fica com a casa onde está quase todo
    sem = np.nonzero(dono_r == 0)[0]
    if len(sem) > 1:
        cont = np.zeros((len(tam), 9), np.int64)
        sel = regioes > 0
        np.add.at(cont, (regioes[sel], casa[sel]), 1)
        dono_r[sem] = cont[sem].argmax(axis=1)
    dono_r[0] = 0
    dono = dono_r[regioes]
    # traços pretos e pedaços emendados vão pra figura mais perto (onda que anda só por dentro do desenho)
    dono = recorte.separar(m, [dono == i for i in range(1, 9)])
    # pedaço solto da própria figura: volta pra figura em que ele mais encosta
    for i in range(1, 9):
        pecas, t2 = recorte.rotular(dono == i)
        if len(t2) <= 2:
            continue
        principal = int(np.argmax(t2[1:])) + 1
        for n in range(1, len(t2)):
            if n == principal:
                continue
            peca = pecas == n
            borda = recorte._vizinho(peca) & ~peca & m
            vizinhos = dono[borda]
            vizinhos = vizinhos[(vizinhos > 0) & (vizinhos != i)]
            if len(vizinhos):
                dono[peca] = np.bincount(vizinhos).argmax()
    return [dono == i for i in range(1, 9)]


def esticar_base(tela, y_corte_min=200):
    """Completa o corpo cortado: repete a última faixa de roupa até o pé da tela, escurecendo
    de leve, e mantém o contorno dos lados."""
    a = tela
    alfa = a[:, :, 3] > 0
    linhas = np.nonzero(alfa.any(axis=1))[0]
    if len(linhas) == 0:
        return a
    ult = linhas.max()
    if ult >= TELA_H - 1 or ult < y_corte_min:
        return a
    fonte = ult - 2  # a última linha costuma vir meio comida pela redução
    linha = a[fonte].copy()
    # só estica trechos de pelo menos 4 px (fio de cabelo solto vira risco comprido)
    op = linha[:, 3] > 0
    x = 0
    while x < len(op):
        if op[x]:
            x2 = x
            while x2 < len(op) and op[x2]:
                x2 += 1
            if x2 - x < 4:
                linha[x:x2, 3] = 0
            x = x2
        else:
            x += 1
    cols = np.nonzero(linha[:, 3] > 0)[0]
    for y in range(fonte + 1, TELA_H):
        k = (y - fonte) / max(1, TELA_H - fonte)
        nova = linha.copy()
        nova[:, :3] = (linha[:, :3].astype(np.float32) * (1 - 0.18 * k)).astype(np.uint8)
        a[y] = nova
    # contorno escuro nas laterais do trecho esticado
    if len(cols):
        for y in range(fonte + 1, TELA_H):
            for x in range(a.shape[1]):
                if a[y, x, 3] and (x == 0 or not a[y, x - 1, 3] or x == a.shape[1] - 1 or not a[y, x + 1, 3]):
                    a[y, x, :3] = (a[y, x, :3].astype(np.float32) * 0.42 + np.array([18, 8, 16]) * 0.58).astype(np.uint8)
    return a


def contorno(rgba):
    alfa = rgba[:, :, 3] > 0
    viz = np.zeros_like(alfa)
    viz[1:, :] |= ~alfa[:-1, :]
    viz[:-1, :] |= ~alfa[1:, :]
    viz[:, 1:] |= ~alfa[:, :-1]
    viz[:, :-1] |= ~alfa[:, 1:]
    borda = alfa & viz
    cor = rgba[:, :, :3].astype(np.float32)
    escuro = (cor * 0.42 + np.array([18, 8, 16]) * 0.58).astype(np.uint8)
    rgba[borda, :3] = escuro[borda]
    return rgba


def poses(nome, alvo_topo, alvo_cx):
    """{emoção: Image 240x360} com as 8 poses da folha, a cabeça em (alvo_cx, alvo_topo)."""
    cfg = CONFIG[nome]
    rgba = np.array(Image.open(os.path.join(FOLHAS, nome + ".webp")).convert("RGBA"))
    rgb = rgba[:, :, :3].astype(np.float32)
    reduzidas = []
    for mk in mascaras_das_figuras(rgba):
        ys, xs = np.nonzero(mk)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        r = reduzir(rgb[y0:y1, x0:x1], mk[y0:y1, x0:x1], cfg["escala"])
        r[~recorte.sem_ilhas(r[:, :, 3] > 0, 6), 3] = 0
        reduzidas.append(r)
    # paleta única pras 8 poses (a pele não muda de tom quando troca a pose)
    junta = np.concatenate([r[r[:, :, 3] > 0][:, :3] for r in reduzidas], axis=0)[None, :, :]
    pal = Image.fromarray(junta).quantize(colors=cfg["cores"], method=Image.Quantize.MEDIANCUT, kmeans=4,
                                         dither=Image.Dither.NONE)
    saida = {}
    for i, r in enumerate(reduzidas):
        q = np.array(Image.fromarray(r[:, :, :3]).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
        r = np.dstack([q, r[:, :, 3]])
        topo, cx, rot, principal = ancora(r, cfg["cabelo"])
        r = recorte.fechar_furos(contorno(r), cfg["furos"])
        tela = np.zeros((TELA_H, TELA_W, 4), np.uint8)
        dx, dy = int(round(alvo_cx - cx)), int(round(alvo_topo - topo))
        img = Image.fromarray(tela, "RGBA")
        img.alpha_composite(Image.fromarray(r, "RGBA"), (max(0, dx), max(0, dy)),
                            (max(0, -dx), max(0, -dy)))
        tela = esticar_base(np.array(img))
        saida[EMOCOES[nome][i + 1]] = Image.fromarray(tela, "RGBA")
    return saida
