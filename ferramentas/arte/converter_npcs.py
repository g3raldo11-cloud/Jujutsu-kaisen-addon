#!/usr/bin/env python3
"""Converte a arte dos personagens secundários (feita pelo dono do projeto) nos sprites do jogo.

Uso (na raiz do projeto):
    python3 ferramentas/arte/converter_npcs.py [--previa PASTA] [id ...]

Entrada: arte_fonte/npcs/<arquivo>.webp (corpo inteiro; fundo preto, branco ou transparente)
Saída:   assets/personagens/<id>/<id>_<emocao>.png (240x360, mesma escala dos pretendentes)

O processo é o de converter_personagens.py (tira o fundo, reduz por média de área, paleta curta,
contorno escuro, pés num "chão" abaixo da tela). O desenho em dupla (os Irmãos Turbo) vira dois
sprites. A Jéssica vem de uma videochamada: vira uma janelinha de vídeo, do ombro pra cima.
As expressões extras são pintadas por cima do rosto com as ferramentas de expressoes.py.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import converter_personagens as cp  # noqa: E402
import expressoes as ex  # noqa: E402

RAIZ = cp.RAIZ
FONTE = os.path.join(RAIZ, "arte_fonte", "npcs")
DESTINO = cp.DESTINO
FONTE8 = os.path.join(RAIZ, "assets", "fontes", "PixelOperator8.ttf")

# arquivo, tipo de fundo, altura do corpo inteiro (px do jogo), metade da folha (pra dupla)
CONFIG = {
    "juvenal": {"arquivo": "juvenal", "fundo": "preto", "altura": 418},
    "mae": {"arquivo": "mae", "fundo": "preto", "altura": 398},
    "tadeu": {"arquivo": "tadeu", "fundo": "preto", "altura": 436},
    "renan": {"arquivo": "renan", "fundo": "preto", "altura": 452},
    "tiao": {"arquivo": "tiao", "fundo": "transparente", "altura": 446, "centro": "corpo"},
    "denis": {"arquivo": "turbo", "fundo": "branco", "altura": 448, "lado": "esquerda", "franja": 4},
    # o cabelo da Dóris prende fundo branco entre as mechas (só da cintura pra cima: a meia listrada fica)
    "doris": {"arquivo": "turbo", "fundo": "branco", "altura": 420, "lado": "direita", "franja": 4, "vaos_ate_y": 760},
}


def mascara(cfg):
    """(rgb, máscara do personagem) na resolução da fonte."""
    a = np.array(Image.open(os.path.join(FONTE, cfg["arquivo"] + ".webp")).convert("RGBA")).astype(int)
    rgb = a[:, :, :3]
    if cfg["fundo"] == "transparente":
        fundo = a[:, :, 3] < 128
    else:
        parede = rgb.max(axis=2) > 28 if cfg["fundo"] == "preto" else rgb.min(axis=2) < 232
        parede = cp._filtro(parede, ImageFilter.MaxFilter(5))
        im = Image.fromarray((parede * 255).astype(np.uint8)).convert("L")
        cp._encher_pela_borda(im, 0, 128)
        fundo = cp._filtro(np.array(im) == 128, ImageFilter.MaxFilter(5))
        if cfg["fundo"] == "preto" and cfg.get("buracos", True):  # vãos pretos fechados (entre braço e corpo)
            ys = np.where((~fundo).any(axis=1))[0]
            buracos = cp._buracos(rgb)
            buracos[: ys.min() + int(0.25 * (ys.max() - ys.min()))] = False  # na cabeça, o preto é olho
            fundo |= buracos
        if cfg["fundo"] == "branco" and cfg.get("vaos_ate_y"):  # vãos fechados de fundo branco
            fundo |= _vaos_brancos(rgb, ate_y=cfg["vaos_ate_y"])
    fundo = cp._filtro(fundo, ImageFilter.MaxFilter(2 * cfg.get("franja", 3) + 1))
    m = ~fundo
    if cfg.get("lado"):
        m = _metade(m, cfg["lado"])
    return rgb, m


def _vaos_brancos(rgb, area_min=40, ate_y=None):
    """Regiões de branco puro fechadas (fundo preso entre mechas de cabelo), acima de `ate_y`."""
    branco = rgb.min(axis=2) >= 248
    if ate_y is not None:
        branco[ate_y:, :] = False
    saida = np.zeros(branco.shape, bool)
    vistos = np.zeros(branco.shape, bool)
    h, w = branco.shape
    for y0, x0 in zip(*np.where(branco)):
        if vistos[y0, x0]:
            continue
        pilha, pts = [(y0, x0)], []
        vistos[y0, x0] = True
        while pilha:
            cy, cx = pilha.pop()
            pts.append((cy, cx))
            for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                if 0 <= ny < h and 0 <= nx < w and branco[ny, nx] and not vistos[ny, nx]:
                    vistos[ny, nx] = True
                    pilha.append((ny, nx))
        if len(pts) >= area_min:
            ys, xs = zip(*pts)
            saida[list(ys), list(xs)] = True
    return saida


def _metade(m, lado):
    """Separa a dupla: corta na coluna mais vazia do meio da folha."""
    w = m.shape[1]
    meio = slice(int(w * 0.38), int(w * 0.62))
    colunas = m[:, meio].sum(axis=0)
    corte = int(w * 0.38) + int(np.argmin(colunas))
    saida = np.zeros_like(m)
    if lado == "esquerda":
        saida[:, :corte] = m[:, :corte]
    else:
        saida[:, corte:] = m[:, corte:]
    return saida


def _vizinhos_vazios(alfa):
    v = np.zeros_like(alfa)
    v[1:, :] |= ~alfa[:-1, :]
    v[:-1, :] |= ~alfa[1:, :]
    v[:, 1:] |= ~alfa[:, :-1]
    v[:, :-1] |= ~alfa[:, 1:]
    return v


def _fiapos_escuros(rgb, alfa, limiar=24, desde_y=90):
    """Pixels quase pretos ligados ao lado de fora: sobra do fundo presa entre braço e corpo.
    Só do pescoço pra baixo (desde_y): no rosto, o preto do olho encosta na borda e não é fundo."""
    escuro = alfa & (rgb.max(axis=2) < limiar)
    escuro[:desde_y, :] = False
    tirar = np.zeros_like(alfa)
    fila = list(zip(*np.where(escuro & _vizinhos_vazios(alfa))))
    for y, x in fila:
        tirar[y, x] = True
    while fila:
        y, x = fila.pop()
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < alfa.shape[0] and 0 <= nx < alfa.shape[1] and escuro[ny, nx] and not tirar[ny, nx]:
                tirar[ny, nx] = True
                fila.append((ny, nx))
    return tirar


def _sem_ilhas(alfa, minimo=24):
    """Tira pedacinhos soltos (pontos de fundo ou da figura vizinha)."""
    vistos = np.zeros_like(alfa)
    saida = alfa.copy()
    h, w = alfa.shape
    for y0, x0 in zip(*np.where(alfa)):
        if vistos[y0, x0]:
            continue
        pilha, pts = [(y0, x0)], []
        vistos[y0, x0] = True
        while pilha:
            y, x = pilha.pop()
            pts.append((y, x))
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < h and 0 <= nx < w and alfa[ny, nx] and not vistos[ny, nx]:
                    vistos[ny, nx] = True
                    pilha.append((ny, nx))
        if len(pts) < minimo:
            for y, x in pts:
                saida[y, x] = False
    return saida


def reduzir(cfg):
    """Corpo inteiro na altura do jogo, já em pixel art (RGBA, alfa 0 ou 255)."""
    rgb, m = mascara(cfg)
    ys, xs = np.where(m)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    escala = cfg["altura"] / (y1 - y0 + 1)
    rgb = rgb[y0:y1 + 1, x0:x1 + 1].astype(np.float32)
    m = m[y0:y1 + 1, x0:x1 + 1].astype(np.float32)
    tw, th = max(1, round(m.shape[1] * escala)), cfg["altura"]

    def media(canal):
        return np.array(Image.fromarray(canal, mode="F").resize((tw, th), Image.BOX))

    peso = media(m)
    out = np.zeros((th, tw, 4), np.uint8)
    for c in range(3):
        out[:, :, c] = np.clip(media(rgb[:, :, c] * m) / np.maximum(peso, 1e-6), 0, 255)
    alfa = peso >= 0.5
    if cfg["fundo"] == "preto":
        alfa &= ~_fiapos_escuros(out[:, :, :3], alfa)
    alfa = _sem_ilhas(alfa)
    q = Image.fromarray(out[:, :, :3]).quantize(colors=cfg.get("cores", 40), method=Image.Quantize.MEDIANCUT,
                                                kmeans=4, dither=Image.Dither.NONE)
    cores = np.array(q.convert("RGB"))
    borda = alfa & _vizinhos_vazios(alfa)
    escuro = (cores.astype(np.float32) * 0.42 + np.array([18, 8, 16]) * 0.58).astype(np.uint8)
    cores[borda] = escuro[borda]
    return Image.fromarray(np.dstack([cores, np.where(alfa, 255, 0).astype(np.uint8)]), "RGBA")


def enquadrar(corpo, centro="cabeca"):
    """Tela 240x360 com os pés no chão de converter_personagens e a cabeça no meio."""
    tela = Image.new("RGBA", (cp.TELA_W, cp.TELA_H), (0, 0, 0, 0))
    topo = cp.CHAO - corpo.height
    a = np.array(corpo)[:, :, 3] > 0
    # o meio da cabeça centraliza (braço aberto não puxa o corpo pro lado); "corpo" usa tudo o que aparece
    cabeca = a[: 70] if centro == "cabeca" else a[: cp.TELA_H - topo]
    xs = np.where(cabeca.any(axis=0))[0]
    cx = (xs.min() + xs.max()) // 2 if len(xs) else corpo.width // 2
    tela.alpha_composite(corpo.crop((0, 0, corpo.width, cp.TELA_H - topo)), (cp.TELA_W // 2 - cx, topo))
    return tela


# ------------------------------------------------------------------ estampa dos Irmãos Turbo
# O desenho original tem estampas de personagens de outros jogos. No jogo, os dois usam a marca
# da dupla: um raio (no Dênis, num escudo vermelho; na Dóris, rosa, entre as estrelinhas dela).
RAIO = [
    "......####",
    ".....####.",
    "....####..",
    "...####...",
    "..####....",
    ".#########",
    "#########.",
    ".....###..",
    "....###...",
    "...###....",
    "..###.....",
    ".###......",
    "###.......",
]
ESTAMPA = {  # janela onde procurar a estampa antiga, cor do raio, luz, contorno, escudo
    "denis": {"janela": (92, 100, 150, 156), "raio": (255, 212, 72), "luz": (255, 244, 170),
              "linha": (120, 70, 20), "escudo": (196, 58, 52), "escudo_linha": (104, 26, 30)},
    "doris": {"janela": (88, 132, 134, 182), "raio": (244, 118, 176), "luz": (255, 196, 224),
              "linha": (120, 36, 78), "escudo": None},
}


def _remendar_camiseta(a, buraco):
    """Preenche os pixels do buraco com a média dos vizinhos já conhecidos (de fora pra dentro)."""
    conhecido = (a[..., 3] > 0) & ~buraco & (a[..., :3].max(axis=2) < 70)  # só a camiseta escura serve de modelo
    falta = buraco.copy()
    while falta.any():
        mudou = False
        for y, x in zip(*np.where(falta)):
            viz = [(y + dy, x + dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]
            cores = [a[vy, vx, :3] for vy, vx in viz if conhecido[vy, vx]]
            if len(cores) >= 3:
                a[y, x, :3] = np.mean(cores, axis=0)
                conhecido[y, x] = True
                falta[y, x] = False
                mudou = True
        if not mudou:
            break
    if falta.any():  # sobrou ilha sem vizinho escuro: cor mediana da camiseta
        a[falta, :3] = np.median(a[conhecido][:, :3], axis=0)


def trocar_estampa(tela, nome):
    cfg = ESTAMPA[nome]
    a = np.array(tela).astype(int)
    x0, y0, x1, y1 = cfg["janela"]
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    opaco = a[..., 3] > 0
    janela = np.zeros(opaco.shape, bool)
    janela[y0:y1, x0:x1] = True
    amarelo = (r > 140) & (g > 90) & (b < 95) & (r >= g)                    # estrelinhas ficam
    pele = (r > 150) & (g > 95) & (r > b + 25) & (g > b)
    if nome == "denis":
        alvo = (g > 80) & (g > r + 25) & (g > b + 25) & opaco & janela         # o quadrado verde
        ys, xs = np.where(alvo)
        buraco = np.zeros(opaco.shape, bool)
        buraco[ys.min() - 1:ys.max() + 2, xs.min() - 1:xs.max() + 2] = True  # com a carinha preta dentro
        buraco &= opaco
    else:
        alvo = ((r > 170) & (b > g + 15)) | ((r > 170) & (g < 70) & (b < 100))
        alvo &= opaco & janela
        ys, xs = np.where(alvo)
        # na janela do peito, tudo o que não é camiseta escura, pele ou estrelinha é o desenho antigo
        buraco = opaco & janela & ~amarelo & ~(pele & ~alvo) & (a[..., :3].max(axis=2) >= 62)
        dil = buraco.copy()                                                   # contorno escuro do desenho
        dil[1:, :] |= buraco[:-1, :]
        dil[:-1, :] |= buraco[1:, :]
        dil[:, 1:] |= buraco[:, :-1]
        dil[:, :-1] |= buraco[:, 1:]
        buraco = dil & opaco & ~amarelo & ~(pele & ~alvo) & janela
    cx, cy = (xs.min() + xs.max()) // 2, (ys.min() + ys.max()) // 2
    _remendar_camiseta(a, buraco)
    if cfg["escudo"]:
        for yy in range(cy - 13, cy + 14):
            for xx in range(cx - 12, cx + 13):
                d = ((xx - cx) / 12.5) ** 2 + ((yy - cy) / 13.5) ** 2
                if d <= 1.0 and opaco[yy, xx]:
                    a[yy, xx, :3] = cfg["escudo_linha"] if d > 0.78 else cfg["escudo"]
    escala = 1 if cfg["escudo"] else 2
    alt, larg = len(RAIO) * escala, len(RAIO[0]) * escala
    ox, oy = cx - larg // 2, cy - alt // 2
    pontos = set()
    for j, linha in enumerate(RAIO):
        for i, ch in enumerate(linha):
            if ch == "#":
                for dy in range(escala):
                    for dx in range(escala):
                        pontos.add((ox + i * escala + dx, oy + j * escala + dy))
    for (x, y) in pontos:   # contorno por fora do raio
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in pontos and opaco[ny, nx]:
                a[ny, nx, :3] = cfg["linha"]
    for (x, y) in pontos:
        a[y, x, :3] = cfg["luz"] if (x - 1, y) not in pontos or (x, y - 1) not in pontos else cfg["raio"]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


# ------------------------------------------------------------------ a Jéssica na videochamada

def jessica_video():
    """Janelinha de videochamada (do ombro pra cima) numa tela 240x360, flutuando acima da caixa de texto."""
    src = Image.open(os.path.join(FONTE, "jessica.webp")).convert("RGB")
    recorte = src.crop((506, 92, 1190, 605))           # 4:3, rosto e ombros, sem o resto do quadro
    vw, vh = 216, 162
    video = recorte.resize((vw, vh), Image.BOX)
    video = video.quantize(colors=48, method=Image.Quantize.MEDIANCUT, kmeans=4,
                           dither=Image.Dither.NONE).convert("RGB")
    tela = Image.new("RGBA", (cp.TELA_W, cp.TELA_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(tela)
    d.fontmode = "1"
    x0, y0 = (cp.TELA_W - vw) // 2 - 4, 36
    x1, y1 = x0 + vw + 7, y0 + 16 + vh + 18
    d.rectangle([x0, y0, x1, y1], fill=(34, 26, 40, 255), outline=(14, 8, 18, 255))
    d.rectangle([x0 + 1, y0 + 1, x1 - 1, y0 + 14], fill=(52, 40, 62, 255))
    f = ImageFont.truetype(FONTE8, 8)
    d.ellipse([x0 + 5, y0 + 4, x0 + 11, y0 + 10], fill=(109, 191, 90, 255))
    d.text((x0 + 15, y0 + 3), "Jéssica · Lisboa", fill=(255, 244, 224, 255), font=f)
    for k, cx in enumerate((x1 - 26, x1 - 16)):
        d.rectangle([cx, y0 + 5, cx + 6, y0 + 9], outline=(200, 190, 210, 255))
    tela.paste(video, (x0 + 4, y0 + 16))
    d.rectangle([x0 + 3, y0 + 15, x0 + 4 + vw, y0 + 16 + vh], outline=(14, 8, 18, 255))
    by = y0 + 16 + vh + 4
    for k, cx in enumerate((cp.TELA_W // 2 - 26, cp.TELA_W // 2 + 14)):
        cor = (90, 82, 104, 255) if k == 0 else (224, 64, 64, 255)
        d.ellipse([cx, by, cx + 12, by + 11], fill=cor)
    d.rectangle([cp.TELA_W // 2 + 17, by + 4, cp.TELA_W // 2 + 23, by + 6], fill=(255, 255, 255, 255))
    d.rectangle([cp.TELA_W // 2 - 23, by + 3, cp.TELA_W // 2 - 17, by + 7], fill=(230, 230, 240, 255))
    return {"video": tela}


# ------------------------------------------------------------------ expressões
# Mapas do rosto (px da tela 240x360) e receitas, no formato de expressoes.py. As cores de pele
# são lidas do próprio sprite nos pontos de "amostra" (pele limpa, longe de olho e de barba).
ROSTOS = {
    "juvenal": {
        "amostra": [(115, 100), (135, 101), (124, 74)], "cilio": (30, 14, 22), "iris": (70, 90, 110),
        "olhos": [
            {"c": (121, 93), "w": 20, "h": 6, "lado": -1, "apagar": [(110, 88, 131, 97)]},
            {"c": (149, 91), "w": 9, "h": 5, "lado": 1, "apagar": [(143, 87, 155, 95)]},
        ],
        "bochechas": [(116, 103), (147, 103)], "gota": (158, 66), "enfeites": [(90, 58), (160, 50), (166, 74)],
        "original": "neutro",
        "receitas": {"rindo": {"olhos": "feliz", "extras": ["rubor"]}, "fofocando": {"olhos": "meio"}},
    },
    "tadeu": {
        "amostra": [(120, 76), (136, 74), (124, 50)], "cilio": (30, 14, 22), "iris": (80, 60, 50),
        "olhos": [
            {"c": (122, 67), "w": 18, "h": 5, "lado": -1, "apagar": [(113, 64, 131, 71)]},
            {"c": (145, 69), "w": 9, "h": 4, "lado": 1, "apagar": [(141, 66, 150, 72)]},
        ],
        "bochechas": [(116, 77), (146, 78)], "gota": (156, 50), "enfeites": [(96, 44), (156, 36), (160, 60)],
        "original": "neutro",
        "receitas": {"empolgado": {"olhos": "feliz", "extras": ["estrelinhas"]}},
    },
    "renan": {
        "amostra": [(114, 57), (140, 57), (125, 38)], "cilio": (24, 12, 20), "iris": (60, 50, 60),
        "olhos": [], "bochechas": [(114, 59), (142, 59)], "gota": (151, 36),
        "original": "neutro",
        "receitas": {"envergonhado": {"extras": ["rubor", "gota"]}},
    },
    "denis": {
        "amostra": [(114, 62), (130, 66)], "cilio": (24, 12, 20), "iris": (60, 50, 60), "olhos": [],
        "bochechas": [(110, 64), (136, 64)], "lente": (108, 51, 120, 57),
        "original": "neutro",
        "receitas": {"convencido": {"extras": ["brilho_oculos"]}},
    },
    "doris": {
        "amostra": [(112, 93), (122, 91)], "cilio": (24, 12, 20), "iris": (90, 60, 50), "olhos": [],
        "bochechas": [(108, 93), (127, 90)], "lente": (114, 76, 126, 84),
        "original": "neutra",
        "receitas": {"convencida": {"extras": ["brilho_oculos"]}},
    },
    "mae": {
        "amostra": [(135, 113), (146, 99), (150, 116)], "cilio": (26, 10, 18), "iris": (60, 36, 30),
        "boca_linha": (130, 60, 62),
        "olhos": [
            {"c": (131, 104), "w": 14, "h": 5, "lado": -1, "apagar": [(124, 101, 138, 107)]},
            {"c": (151, 104), "w": 8, "h": 4, "lado": 1, "apagar": [(147, 102, 155, 107)]},
        ],
        "boca": {"c": (141, 121), "w": 10, "apagar": [(135, 119, 148, 123)]},
        "bochechas": [(131, 114), (152, 114)],
        "original": "brava",
        "receitas": {"sorriso": {"olhos": "feliz", "boca": "sorriso"}},
    },
}
ORIGINAL = {"tiao": "neutro"}  # quem não tem mapa do rosto: nome da emoção do desenho
_FIXO = {"boca_dentro": (90, 30, 40), "lingua": (214, 104, 104), "sobrancelhas": [],
         "veia": (0, 0), "lagrimas": [], "enfeites": []}


def _mapa(nome, base):
    P = dict(_FIXO)
    P.update(ROSTOS[nome])
    tons = [tuple(int(v) for v in base[y, x, :3]) for x, y in P["amostra"]]
    P["pele_tons"] = tons
    P["pele"] = tons[0]
    P["pele_sombra"] = tuple(int(v * 0.88) for v in tons[0])
    escura = sum(tons[0]) / 3 < 150
    P.setdefault("rubor", (214, 92, 96) if escura else (236, 112, 112))
    P.setdefault("rubor_linha", (176, 66, 74) if escura else (206, 80, 86))
    P.setdefault("boca_linha", tuple(int(v * 0.55) for v in tons[0]))
    P.setdefault("sobr", P["cilio"])
    return P


def expressoes(nome, tela):
    if nome not in ROSTOS:
        return {}
    base = np.array(tela)
    P = _mapa(nome, base)
    saida = {P["original"]: tela}
    for emocao, receita in P["receitas"].items():
        saida[emocao] = Image.fromarray(ex.aplicar(base, P, receita), "RGBA")
    return saida


def main():
    args = sys.argv[1:]
    previa = None
    if "--previa" in args:
        i = args.index("--previa")
        previa = args[i + 1]
        del args[i:i + 2]
    ids = args or list(CONFIG) + ["jessica"]
    for nome in ids:
        if nome == "jessica":
            imagens = jessica_video()
        else:
            tela = enquadrar(reduzir(CONFIG[nome]), CONFIG[nome].get("centro", "cabeca"))
            if nome in ESTAMPA:
                tela = trocar_estampa(tela, nome)
            imagens = expressoes(nome, tela) or {ORIGINAL.get(nome, "neutro"): tela}
        pasta = os.path.join(DESTINO, nome)
        os.makedirs(pasta, exist_ok=True)
        for arquivo in os.listdir(pasta):
            if arquivo.split(".")[0].split("_", 1)[-1] not in imagens:
                os.remove(os.path.join(pasta, arquivo))
        for emocao, img in imagens.items():
            img.save(os.path.join(pasta, "%s_%s.png" % (nome, emocao)))
            if previa:
                os.makedirs(previa, exist_ok=True)
                img.save(os.path.join(previa, "%s_%s.png" % (nome, emocao)))
        print(nome, sorted(imagens))


if __name__ == "__main__":
    main()
