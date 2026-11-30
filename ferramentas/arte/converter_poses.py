"""Converte as folhas de 8 poses de cada personagem (arte do dono do projeto) em sprites do jogo.

Entrada: arte_fonte/poses/<id>.webp  (1199x1312, fundo preto, 4 colunas x 2 linhas, meio corpo)
Saída:   imagens 240x360 no mesmo enquadramento dos sprites de corpo inteiro (converter_personagens.py):
         mesma escala da cabeça e a cabeça no mesmo lugar, pra trocar de pose sem o personagem pular.
Como a folha corta o corpo na altura do quadril, a parte de baixo é completada esticando a última
faixa de roupa até o pé da tela (fica quase toda atrás da caixa de texto).

As 8 poses da folha, na ordem: 1 braços cruzados · 2 apontando · 3 mão no queixo · 4 bravo (💢) ·
5 mão na nuca, sem graça · 6 mão no rosto, desanimado · 7 olhos fechados, braços cruzados · 8 susto.
"""
import os
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FOLHAS = os.path.join(RAIZ, "arte_fonte", "poses")
TELA_W, TELA_H = 240, 360

# escala da folha pro jogo (cabeça do mesmo tamanho do sprite de corpo inteiro), cor do cabelo
# (pra achar o centro da cabeça sem confundir com braço levantado), cores da paleta, buracos
CONFIG = {
    "cida": {"escala": 0.40, "cabelo": (184, 168, 214), "cores": 48, "buracos": True},
    "mel": {"escala": 0.41, "cabelo": (150, 62, 48), "cores": 48, "buracos": True},
    "edilaine": {"escala": 0.395, "cabelo": (48, 22, 34), "cores": 48, "buracos": False},
    "stef": {"escala": 0.395, "cabelo": (88, 36, 138), "cores": 48, "buracos": True},
    "geraldo": {"escala": 0.41, "cabelo": (34, 26, 30), "cores": 48, "buracos": False},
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


def _filtro(m, f):
    return np.array(Image.fromarray((m * 255).astype(np.uint8)).filter(f)) > 127


def _encher_pela_borda(img_l, alvo, valor):
    w, h = img_l.size
    for x in range(0, w, 3):
        for y in (0, h - 1):
            if img_l.getpixel((x, y)) == alvo:
                ImageDraw.floodfill(img_l, (x, y), valor)
    for y in range(0, h, 3):
        for x in (0, w - 1):
            if img_l.getpixel((x, y)) == alvo:
                ImageDraw.floodfill(img_l, (x, y), valor)


def mascara(rgb, buracos=True, limiar=8, franja=3):
    """Fundo preto puro: enche pela borda (parede engrossada pra não vazar em roupa escura),
    tira vãos pretos fechados (entre cachos, braço e corpo) e come a franja do recorte."""
    mx = rgb.max(axis=2)
    parede = _filtro(mx > limiar, ImageFilter.MaxFilter(5))
    im = Image.fromarray((parede * 255).astype(np.uint8)).convert("L")
    _encher_pela_borda(im, 0, 128)
    fundo = _filtro(np.array(im) == 128, ImageFilter.MaxFilter(5))
    if buracos:
        escuro = Image.fromarray(((mx <= limiar) * 255).astype(np.uint8)).convert("L")
        _encher_pela_borda(escuro, 255, 100)
        fechado = np.array(escuro) == 255
        fundo |= _filtro(_filtro(fechado, ImageFilter.MinFilter(9)), ImageFilter.MaxFilter(9))
    fundo = _filtro(fundo, ImageFilter.MaxFilter(2 * franja + 1))
    return ~fundo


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


def cortes_das_fileiras(m):
    """Linha de corte entre as duas fileiras em cada coluna: o vão mais vazio perto do meio
    (o coque de baixo sobe além da metade da folha)."""
    h, w = m.shape
    cortes = []
    for col in range(4):
        x0, x1 = col * w // 4, (col + 1) * w // 4
        perfil = m[:, x0 + (x1 - x0) // 5: x1 - (x1 - x0) // 5].sum(axis=1)
        a, b = int(h * 0.40), int(h * 0.58)
        cortes.append(a + int(np.argmin(perfil[a:b])))
    return cortes


def separar_figuras(r, cortes, escala):
    """Na folha inteira já reduzida: acha o corpo de cada uma das 8 células (maior pedaço com o
    centro dentro dela; se duas figuras se encostam, corta no vão), e dá cada enfeite pequeno
    (💢, !!, gotinha, risquinhos) pra figura mais próxima. Devolve 8 máscaras."""
    h, w = r.shape[:2]
    alfa = r[:, :, 3] > 0
    rot, tam = componentes(alfa)
    centros = {}
    for n in range(1, len(tam)):
        ys, xs = np.nonzero(rot == n)
        centros[n] = (xs.mean(), ys.mean(), ys.min(), ys.max())
    corpos = []
    for lin in range(2):
        for col in range(4):
            x0, x1 = col * w / 4, (col + 1) * w / 4
            corte = cortes[col] * escala
            y0, y1 = (0, corte) if lin == 0 else (corte, h)
            dentro = rot[int(y0):int(y1), int(x0):int(x1)].ravel()
            contagem = np.bincount(dentro, minlength=len(tam))
            contagem[0] = 0
            n = int(np.argmax(contagem)) if contagem.max() > 0 else 0
            corpo = (rot == n) if n else np.zeros_like(alfa)
            # pedaço que encosta em outras figuras: fica só perto da própria célula
            margem = np.zeros_like(alfa)
            margem[max(0, int(y0) - 12):int(y1) + 12, max(0, int(x0) - 6):int(x1) + 6] = True
            corpo &= margem
            # figura grudada na vizinha: corta na coluna mais vazia perto da divisa
            for divisa, lado in ((x0, -1), (x1, 1)):
                cols = np.nonzero(corpo.any(axis=0))[0]
                if not len(cols):
                    continue
                passou = (divisa - cols.min()) if lado < 0 else (cols.max() - divisa)
                if passou > 3:
                    a, b = max(0, int(divisa - 6)), min(w - 1, int(divisa + 6))
                    corte_x = a + int(np.argmin(corpo[:, a:b + 1].sum(axis=0)))
                    if lado < 0:
                        corpo[:, :corte_x] = False
                    else:
                        corpo[:, corte_x + 1:] = False
            # e o mesmo pra fileira de cima/baixo
            ys = np.nonzero(corpo.any(axis=1))[0]
            if len(ys):
                if lin == 0:
                    corpo[int(corte) + 1:, :] = False
                else:
                    corpo[:max(0, int(corte) - 1), :] = False
            # depois dos cortes, fica só o maior pedaço (some com lasquinha da vizinha)
            if corpo.any():
                r2, t2 = componentes(corpo)
                corpo = r2 == (int(np.argmax(t2[1:])) + 1)
            corpos.append((n, corpo))
    principais = {n for n, _ in corpos if n}
    menor = min((tam[n] for n in principais), default=1)
    finais = [c.copy() for _, c in corpos]
    pontos = [np.argwhere(c) for _, c in corpos]
    for n, (mx, my, ymin, ymax) in centros.items():
        if n in principais or not (4 <= tam[n] < menor * 0.05):
            continue
        pts = np.argwhere(rot == n)
        melhor, melhor_d = -1, 1e9
        for i, pc in enumerate(pontos):
            if not len(pc):
                continue
            amostra = pc[:: max(1, len(pc) // 1500)]
            d = np.sqrt(((pts[:, None, :] - amostra[None, :, :]) ** 2).sum(axis=2)).min()
            if d < melhor_d:
                melhor, melhor_d = i, d
        if melhor < 0 or melhor_d > 14:
            continue
        ys = pontos[melhor][:, 0]
        if my < ys.min() + (ys.max() - ys.min()) * 0.45:  # enfeite fica perto da cabeça
            finais[melhor] |= rot == n
    return finais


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
    rgb = np.array(Image.open(os.path.join(FOLHAS, nome + ".webp")).convert("RGB")).astype(np.float32)
    m = mascara(rgb.astype(int), cfg["buracos"])
    folha = reduzir(rgb, m, cfg["escala"])
    mascaras = separar_figuras(folha, cortes_das_fileiras(m), cfg["escala"])
    reduzidas = []
    for mk in mascaras:
        ys, xs = np.nonzero(mk)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        r = folha[y0:y1, x0:x1].copy()
        r[~mk[y0:y1, x0:x1], 3] = 0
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
        r = contorno(r)
        tela = np.zeros((TELA_H, TELA_W, 4), np.uint8)
        dx, dy = int(round(alvo_cx - cx)), int(round(alvo_topo - topo))
        img = Image.fromarray(tela, "RGBA")
        img.alpha_composite(Image.fromarray(r, "RGBA"), (max(0, dx), max(0, dy)),
                            (max(0, -dx), max(0, -dy)))
        tela = esticar_base(np.array(img))
        saida[EMOCOES[nome][i + 1]] = Image.fromarray(tela, "RGBA")
    return saida
