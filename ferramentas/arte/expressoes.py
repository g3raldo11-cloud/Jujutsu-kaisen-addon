"""Expressões pintadas por cima do rosto original de cada personagem (arte do dono do projeto).

Cada personagem tem um mapa do rosto (olhos, sobrancelhas, boca, bochechas, em px da tela
240x360 que sai de converter_personagens.py) e uma receita por emoção: o que trocar nos olhos,
nas sobrancelhas e na boca, e quais efeitos pôr por cima (rubor, gota, lágrimas, veia...).
A emoção marcada como original é o desenho como veio, sem mexer.
Rostos inclinados (a Mel) usam "ang": as peças são desenhadas num referencial girado.
"""
import math

import numpy as np
from PIL import Image

COMUM = {
    "branco": (255, 250, 246),
    "lagrima": (120, 196, 255),
    "lagrima_luz": (226, 246, 255),
    "lagrima_linha": (58, 110, 186),
    "veia": (222, 44, 64),
    "coracao": (255, 84, 128),
    "coracao_luz": (255, 206, 222),
    "coracao_linha": (150, 30, 70),
    "estrela": (255, 236, 140),
    "estrela_luz": (255, 255, 255),
    "sombra": (52, 22, 74),
}

# ------------------------------------------------------------------ primitivas


def _dentro(a, x, y):
    return 0 <= x < a.shape[1] and 0 <= y < a.shape[0]


def px(a, x, y, cor):
    x, y = int(round(x)), int(round(y))
    if _dentro(a, x, y):
        a[y, x, :3] = cor
        a[y, x, 3] = 255


def mistura(a, x, y, cor, t):
    x, y = int(round(x)), int(round(y))
    if _dentro(a, x, y) and a[y, x, 3] > 0:
        a[y, x, :3] = np.clip(a[y, x, :3] * (1 - t) + np.array(cor) * t, 0, 255).astype(np.uint8)


def girar(x, y, centro, ang):
    c, s = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    return centro[0] + x * c - y * s, centro[1] + x * s + y * c


def curva(a, centro, ang, f, x0, x1, cor, esp=1):
    """Desenha y = f(x) no referencial local (x de x0 a x1) girado por ang em volta do centro."""
    pts = set()
    n = max(2, int((x1 - x0) * 4) + 1)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        for e in range(esp):
            gx, gy = girar(x, f(x) + e, centro, ang)
            pts.add((int(round(gx)), int(round(gy))))
    for p in pts:
        px(a, p[0], p[1], cor)
    return pts


def regiao(centro, ang, raio, pred):
    """Pixels da tela cujo ponto local (já desfeita a rotação) satisfaz pred(lx, ly)."""
    cx, cy = centro
    c, s = math.cos(math.radians(-ang)), math.sin(math.radians(-ang))
    for y in range(int(cy - raio) - 1, int(cy + raio) + 2):
        for x in range(int(cx - raio) - 1, int(cx + raio) + 2):
            dx, dy = x - cx, y - cy
            lx, ly = dx * c - dy * s, dx * s + dy * c
            if pred(lx, ly):
                yield x, y, lx, ly


def lum(cor):
    return 0.3 * cor[0] + 0.59 * cor[1] + 0.11 * cor[2]


def _eh_pele(P, cor, tol=46):
    tons = np.array(P.get("pele_tons", [P["pele"]]), dtype=float)
    return float(np.min(np.sum((tons - np.asarray(cor[:3], dtype=float)) ** 2, axis=1))) < tol * tol


def remendar(a, pixels, P):
    """Preenche os pixels com a pele de volta (média dos vizinhos que são pele, puxada pro tom
    mais próximo da paleta do rosto). Assim o remendo segue a sombra do rosto, sem caixa lisa."""
    tons = np.array(P.get("pele_tons", [P["pele"]]), dtype=float)
    falta = {p for p in pixels if _dentro(a, p[0], p[1]) and a[p[1], p[0], 3] > 0}
    while falta:
        novos = {}
        for (x, y) in falta:
            cs = []
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    v = (x + dx, y + dy)
                    if (dx or dy) and v not in falta and _dentro(a, v[0], v[1]) and a[v[1], v[0], 3] \
                            and _eh_pele(P, a[v[1], v[0]]):
                        cs.append(a[v[1], v[0], :3].astype(float))
            if len(cs) >= 2:
                novos[(x, y)] = np.mean(cs, axis=0)
        if not novos:
            for (x, y) in falta:
                px(a, x, y, P["pele"])
            break
        for (x, y), c in novos.items():
            k = int(np.argmin(np.sum((tons - c) ** 2, axis=1)))
            px(a, x, y, tuple(int(v) for v in tons[k]))
            falta.discard((x, y))


def apagar(a, P, caixas, limiar=None):
    """Apaga o que não é pele nas caixas (x0, y0, x1, y1, inclusivas) e remenda com a pele em
    volta; a pele que já estava lá (com a sombra do desenho) fica. Com limiar, só some com os
    pixels mais escuros que ele (a sobrancelha)."""
    alvo = set()
    for x0, y0, x1, y1 in caixas:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if not _dentro(a, x, y) or a[y, x, 3] == 0:
                    continue
                if limiar is not None:
                    if lum(a[y, x, :3]) < limiar:
                        alvo.add((x, y))
                elif not _eh_pele(P, a[y, x], 22):
                    alvo.add((x, y))
    remendar(a, alvo, P)


def apagar_olho(a, P, o):
    if "apagar" in o:
        apagar(a, P, o["apagar"])
    else:
        rx, ry = o["w"] / 2 + 1, o["h"] / 2 + 1
        alvo = {(x, y) for x, y, lx, ly in regiao(o["c"], o.get("ang", 0), max(rx, ry) + 1,
                                                  lambda lx, ly: (lx / rx) ** 2 + (ly / ry) ** 2 <= 1.0)
                if a[y, x, 3] and not _eh_pele(P, a[y, x], 22)}
        remendar(a, alvo, P)


def bitmap(a, x, y, linhas, cores):
    for dy, lin in enumerate(linhas):
        for dx, ch in enumerate(lin):
            if ch in cores:
                px(a, x + dx, y + dy, cores[ch])


# ------------------------------------------------------------------ olhos

def olho_feliz(a, P, o):
    """^ ^ (olho fechado de alegria)."""
    apagar_olho(a, P, o)
    hw = o["w"] / 2 - 1
    alt = max(2.0, o["w"] / 5)
    curva(a, o["c"], o.get("ang", 0), lambda x: -alt * (1 - (x / hw) ** 2) + alt / 2, -hw, hw, P["cilio"], 2)
    gx, gy = girar(o["lado"] * (hw + 1), alt / 2 + 1, o["c"], o.get("ang", 0))
    px(a, gx, gy, P["cilio"])


def olho_fechado(a, P, o, caido=0.0):
    """Olho fechado em ‿ (calmo); com caido > 0 a ponta de fora desce (choro, tristeza)."""
    apagar_olho(a, P, o)
    hw = o["w"] / 2 - 1
    alt = max(1.0, o["w"] / 8)
    lado = o["lado"]
    f = lambda x: alt * (1 - (x / hw) ** 2) - alt / 2 + caido * max(0.0, x * lado / hw)
    curva(a, o["c"], o.get("ang", 0), f, -hw, hw, P["cilio"], 2)
    for k in (1, 2):  # cílios na ponta de fora
        gx, gy = girar(lado * (hw + k), f(lado * hw) + k, o["c"], o.get("ang", 0))
        px(a, gx, gy, P["cilio"])


def olho_meio(a, P, o, frac=0.45):
    """Pálpebra caída: a parte de cima do olho vira pálpebra (pele remendada) e a linha dos
    cílios desce."""
    ang = o.get("ang", 0)
    hw = o["w"] / 2
    topo = -o["h"] / 2
    corte = topo + o["h"] * frac
    cx0, cy0, cx1, cy1 = o.get("caixa_meio", (-10 ** 6, -10 ** 6, 10 ** 6, 10 ** 6))
    alvo = {(x, y) for x, y, lx, ly in regiao(o["c"], ang, max(hw, o["h"]) + 2,
                                              lambda lx, ly: abs(lx) <= hw + 1 and topo - 2 <= ly < corte)
            if cx0 <= x <= cx1 and cy0 <= y <= cy1}
    remendar(a, alvo, P)
    curva(a, o["c"], ang, lambda x: corte + 0.5 * (x * o["lado"]) / hw, -hw + 1, hw, P["cilio"], 2)


def olho_susto(a, P, o):
    """Olho arregalado: branco grande e pupila pequena (susto de anime)."""
    apagar_olho(a, P, o)
    ang = o.get("ang", 0)
    rx, ry = o["w"] / 2 - 0.5, o["h"] / 2 + 0.5
    for x, y, lx, ly in regiao(o["c"], ang, max(rx, ry) + 1,
                               lambda lx, ly: (lx / rx) ** 2 + (ly / ry) ** 2 <= 1.0):
        borda = (lx / (rx - 1.1)) ** 2 + (ly / (ry - 1.1)) ** 2 > 1.0
        px(a, x, y, P["cilio"] if borda and ly < ry * 0.6 else (P["pele_sombra"] if borda else COMUM["branco"]))
    cx, cy = girar(0, 0.5, o["c"], ang)
    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        px(a, cx + dx - 0.5, cy + dy - 0.5, P["iris"])
    px(a, cx - 0.5, cy - 0.5, COMUM["branco"])


CORACAO = {
    "p": [".LL.LL.", "LCCLCCL", "LCWCCCL", ".LCCCL.", "..LCL..", "...L..."],
    "g": [".LLL.LLL.", "LCCCLCCCL", "LCWWCCCCL", "LCWCCCCCL", ".LCCCCCL.", "..LCCCL..", "...LCL...", "....L...."],
}


def olho_coracao(a, P, o):
    apagar_olho(a, P, o)
    bm = CORACAO["g" if o["w"] >= 14 else "p"]
    x0 = int(round(o["c"][0] - len(bm[0]) / 2 + 0.5))
    y0 = int(round(o["c"][1] - len(bm) / 2))
    bitmap(a, x0, y0, bm, {"L": COMUM["coracao_linha"], "C": COMUM["coracao"], "W": COMUM["coracao_luz"]})


def olho_brilho(a, P, o):
    """Olho original com brilho de estrela (empolgação, emoção)."""
    cx, cy = girar(-o["lado"] * o["w"] * 0.12, -0.5, o["c"], o.get("ang", 0))
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        px(a, cx + dx, cy + dy, COMUM["estrela_luz"])
    px(a, cx + 2 * o["lado"], cy + 2, COMUM["estrela_luz"])


def olho_marejado(a, P, o):
    """Olho original cheio d'água: brilho a mais e uma lágrima no canto de fora."""
    olho_brilho(a, P, o)
    lagrima_canto(a, girar(o["lado"] * (o["w"] / 2 - 1), o["h"] / 2, o["c"], o.get("ang", 0)))


OLHOS = {
    "feliz": olho_feliz,
    "fechado": olho_fechado,
    "choro": lambda a, P, o: olho_fechado(a, P, o, caido=1.5),
    "meio": olho_meio,
    "meio_baixo": lambda a, P, o: olho_meio(a, P, o, 0.6),
    "susto": olho_susto,
    "coracao": olho_coracao,
    "brilho": olho_brilho,
    "marejado": olho_marejado,
}

# ------------------------------------------------------------------ sobrancelhas

FORMAS = {  # (desce o lado de dentro, desce o lado de fora, arco)
    "neutra": (0, 0, 1),
    "relaxada": (1, 1, 1),
    "brava": (3, -1, 0),
    "muito_brava": (4, -2, 0),
    "triste": (-3, 1, 0),
    "preocupada": (-2, 1, 1),
    "surpresa": (-3, -2, 2),
    "erguida": (-2, -2, 1),
}


def sobrancelha(a, P, s, forma):
    di, df, arco = FORMAS[forma]
    (xi, yi), (xf, yf) = s["ini"], s["fim"]
    yi, yf = yi + di, yf + df
    n = max(abs(xf - xi), abs(yf - yi)) * 4 + 1
    pts = set()
    for i in range(n + 1):
        t = i / n
        x = xi + (xf - xi) * t
        y = yi + (yf - yi) * t - arco * 4 * t * (1 - t)
        esp = s.get("esp", 2) if t < 0.8 else 1
        for e in range(esp):
            pts.add((int(round(x)), int(round(y)) + e))
    for p in pts:
        px(a, p[0], p[1], s.get("cor", P["sobr"]))


def trocar_sobrancelhas(a, P, forma):
    if not forma:
        return
    formas = forma if isinstance(forma, (list, tuple)) else (forma, forma)
    for s in P["sobrancelhas"]:
        if s.get("apagar"):
            apagar(a, P, s["apagar"], s.get("limiar", 110))
    for s, f in zip(P["sobrancelhas"], formas):
        if f:
            sobrancelha(a, P, s, f)

# ------------------------------------------------------------------ bocas


def boca(a, P, tipo):
    m = P["boca"]
    apagar(a, P, m["apagar"])
    c, ang, hw = m["c"], m.get("ang", 0), m["w"] / 2
    linha, dentro = P["boca_linha"], P["boca_dentro"]
    lingua, dente = P.get("lingua", (232, 112, 120)), P.get("dente", (252, 246, 240))

    def aberta(hw, alt, dentes, invertida=False):
        # meia elipse embaixo de uma reta (sorriso) ou em cima (grito, invertida)
        def pred(lx, ly):
            yy = -ly if invertida else ly
            return -0.5 <= yy <= alt + 0.5 and (lx / (hw + 0.5)) ** 2 + (yy / (alt + 0.6)) ** 2 <= 1.0
        cel = list(regiao(c, ang, max(hw, alt) + 2, pred))
        dentroset = {(x, y) for x, y, _, _ in cel}
        for x, y, lx, ly in cel:
            yy = -ly if invertida else ly
            viz = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
            if yy < 0.5 or any(v not in dentroset for v in viz):
                cor = linha
            elif dentes and yy < 1.5:
                cor = dente
            elif yy > alt - 1.6 and abs(lx) < hw * 0.55:
                cor = lingua
            else:
                cor = dentro
            px(a, x, y, cor)

    if tipo == "reta":
        curva(a, c, ang, lambda x: 0, -hw + 1, hw - 1, linha)
    elif tipo == "sorriso":
        d = 1.0 if m["w"] < 10 else 2.0
        curva(a, c, ang, lambda x: d * (1 - (x / hw) ** 2) - d / 2, -hw, hw, linha)
    elif tipo == "sorriso_leve":
        curva(a, c, ang, lambda x: 1.0 * (1 - (x / (hw - 1)) ** 2) - 0.5, -hw + 1, hw - 1, linha)
    elif tipo == "triste":
        d = 1.0 if m["w"] < 10 else 2.0
        curva(a, c, ang, lambda x: -d * (1 - (x / hw) ** 2) + d / 2, -hw, hw, linha)
    elif tipo == "sorriso_aberto":
        aberta(hw, max(2, round(m["w"] / 3.2)), dentes=m["w"] >= 9)
    elif tipo == "gargalhada":
        aberta(hw + 2, max(4, round(m["w"] / 2) + 1), dentes=True)
    elif tipo == "grito":
        aberta(hw + 1, max(4, round(m["w"] / 2.3)), dentes=True, invertida=True)
    elif tipo == "chorando":
        aberta(hw, max(2, round(m["w"] / 3.4)), dentes=False, invertida=True)
    elif tipo == "o":
        rx = max(1.5, m["w"] / 5)
        aberta(rx, rx + 1.0, dentes=False)
    elif tipo == "ondulada":
        curva(a, c, ang, lambda x: 0.75 * math.sin(x * 1.7), -hw, hw, linha)
    elif tipo == "sorriso_lado":
        lado = m.get("lado_sorriso", 1)
        curva(a, c, ang, lambda x: 0.4 - 2.2 * max(0.0, x * lado / hw) ** 1.6, -hw + 1, hw, linha)
    else:
        raise ValueError("boca desconhecida: " + tipo)

# ------------------------------------------------------------------ efeitos


def lagrima_canto(a, pos):
    x, y = int(round(pos[0])), int(round(pos[1]))
    bitmap(a, x - 1, y, [".L.", "LCL", "CWC", ".C."],
           {"L": COMUM["lagrima_linha"], "C": COMUM["lagrima"], "W": COMUM["lagrima_luz"]})


def e_rubor(a, P, forte=False):
    rx, ry = (6.5, 2.6) if forte else (5.0, 2.0)
    for (cx, cy) in P["bochechas"]:
        for x, y, lx, ly in regiao((cx, cy), 0, rx + 1, lambda lx, ly: (lx / rx) ** 2 + (ly / ry) ** 2 <= 1):
            mistura(a, x, y, P["rubor"], 0.75 if forte else 0.55)
        for k in range(4 if forte else 3):
            bx = cx - (5 if forte else 4) + k * 3
            for j in range(3):
                mistura(a, bx + j, cy + 1 - j, P["rubor_linha"], 0.85)


def e_gota(a, P):
    x, y = P["gota"]
    bitmap(a, x - 2, y, ["..L..", "..L..", ".LCL.", "LCWCL", "LCWCL", "LCCCL", ".LLL."],
           {"L": COMUM["lagrima_linha"], "C": COMUM["lagrima"], "W": COMUM["lagrima_luz"]})


VEIA = ["..XX.XX..", ".XXX.XXX.", "XX.....XX", "XX.....XX", ".........",
        "XX.....XX", "XX.....XX", ".XXX.XXX.", "..XX.XX.."]


def e_veia(a, P):
    x, y = P["veia"]
    bitmap(a, x - 4, y - 4, VEIA, {"X": COMUM["veia"]})


def e_lagrimas(a, P):
    for (x0, y0) in P["lagrimas"]:
        comp = P.get("lagrima_comp", 12)
        for k in range(comp):
            onda = int(round(math.sin(k / 2.5) * 0.7))
            px(a, x0 + onda, y0 + k, COMUM["lagrima"])
            px(a, x0 + onda + 1, y0 + k, COMUM["lagrima_luz"] if k % 4 == 1 else COMUM["lagrima"])
        lagrima_canto(a, (x0 + 1, y0 + comp - 1))


def e_lagrima_canto(a, P):
    for pos in P["lagrimas"]:
        lagrima_canto(a, pos)


def e_sombra(a, P):
    """Aura de ciúme: testa escurecida com riscos verticais (clássico de anime)."""
    x0, y0, x1, y1 = P["sombra"]
    for y in range(y0, y1 + 1):
        t = 0.62 * (1 - (y - y0) / max(1, y1 - y0))
        for x in range(x0, x1 + 1):
            if a[y, x, 3] and _eh_pele(P, a[y, x], 70):
                mistura(a, x, y, COMUM["sombra"], t if x % 3 else min(0.85, t + 0.22))


def coracaozinho(a, x, y):
    bitmap(a, x, y, [".C.C.", "CWCCC", "CCCCC", ".CCC.", "..C.."], {"C": COMUM["coracao"], "W": COMUM["coracao_luz"]})


def estrelinha(a, x, y):
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (2, 0), (-2, 0), (0, 2), (0, -2)):
        px(a, x + dx, y + dy, COMUM["estrela"])
    px(a, x, y, COMUM["estrela_luz"])


def e_coracoes(a, P):
    for x, y in P["enfeites"]:
        coracaozinho(a, x, y)


def e_estrelinhas(a, P):
    for x, y in P["enfeites"]:
        estrelinha(a, x, y)


def e_brilho_oculos(a, P):
    """Reflexo branco na lente (óculos brilhando de convencida)."""
    x0, y0, x1, y1 = P["lente"]
    for k, (dx, larg) in enumerate(((1, 2), (5, 1))):
        for i in range(y1 - y0 + 1):
            for w in range(larg):
                x = x0 + dx + i + w
                y = y1 - i
                if x <= x1:
                    mistura(a, x, y, COMUM["estrela_luz"], 0.9)


def e_exclamacao(a, P):
    x, y = P.get("susto", P["veia"])
    for (dx0, dy0, dx1, dy1) in ((0, 2, 2, -3), (5, 4, 9, 1), (-5, 3, -6, -2)):
        n = 6
        for i in range(n + 1):
            px(a, x + dx0 + (dx1 - dx0) * i / n, y + dy0 + (dy1 - dy0) * i / n, P["cilio"])


EXTRAS = {
    "rubor": e_rubor,
    "rubor_forte": lambda a, P: e_rubor(a, P, forte=True),
    "gota": e_gota,
    "veia": e_veia,
    "lagrimas": e_lagrimas,
    "lagrima_canto": e_lagrima_canto,
    "sombra": e_sombra,
    "coracoes": e_coracoes,
    "estrelinhas": e_estrelinhas,
    "brilho_oculos": e_brilho_oculos,
    "exclamacao": e_exclamacao,
}

# ------------------------------------------------------------------ rostos
# Coordenadas na tela 240x360. "lado" do olho: -1 = olho da esquerda da tela (canto de fora à
# esquerda), 1 = olho da direita. Sobrancelha: ini = ponta de dentro, fim = ponta de fora.

ROSTOS = {
    "geraldo": {
        "pele": (238, 155, 123), "pele_sombra": (214, 127, 107),
        "pele_tons": [(238, 155, 123), (236, 152, 120), (214, 127, 107)], "cilio": (18, 7, 15), "sobr": (40, 20, 30),
        "iris": (60, 40, 70), "boca_linha": (118, 49, 51), "boca_dentro": (110, 32, 42),
        "lingua": (226, 110, 116), "rubor": (242, 112, 112), "rubor_linha": (214, 80, 86),
        "olhos": [
            {"c": (116, 47), "w": 18, "h": 6, "lado": -1, "apagar": [(106, 44, 127, 50)]},
            {"c": (137, 51), "w": 11, "h": 5, "lado": 1, "apagar": [(131, 48, 143, 54)]},
        ],
        "sobrancelhas": [
            {"ini": (124, 41), "fim": (107, 39), "esp": 3,
             "apagar": [(104, 36, 125, 43)], "limiar": 150},
            {"ini": (133, 46), "fim": (146, 44), "esp": 3,
             "apagar": [(131, 42, 147, 47)], "limiar": 150},
        ],
        "boca": {"c": (125, 66), "w": 12, "apagar": [(117, 64, 134, 69)]},
        "bochechas": [(112, 57), (141, 59)],
        "gota": (151, 36), "veia": (136, 33),
        "lagrimas": [(108, 50), (142, 54)],
        "enfeites": [(86, 22), (156, 18), (160, 40)],
        "original": "serio",
        "receitas": {},  # o Geraldo vem todo da folha de poses (camiseta preta); ver DERIVADAS
    },
    "cida": {
        "pele": (233, 145, 110), "pele_sombra": (209, 111, 88),
        "pele_tons": [(233, 145, 110), (223, 130, 101), (209, 111, 88)], "cilio": (20, 3, 9), "sobr": (65, 35, 72),
        "iris": (66, 21, 22), "boca_linha": (153, 64, 62), "boca_dentro": (90, 26, 30),
        "lingua": (214, 104, 104), "rubor": (238, 110, 110), "rubor_linha": (200, 76, 80),
        "olhos": [
            {"c": (128, 126), "w": 14, "h": 4, "lado": -1, "apagar": [(121, 124, 137, 129)]},
            {"c": (156, 126), "w": 12, "h": 4, "lado": 1, "apagar": [(150, 124, 162, 129)]},
        ],
        "sobrancelhas": [
            {"ini": (141, 118), "fim": (131, 116), "esp": 2, "apagar": [(129, 114, 143, 120)], "limiar": 120},
            {"ini": (150, 118), "fim": (159, 115), "esp": 2, "apagar": [(148, 113, 160, 120)], "limiar": 120},
        ],
        "boca": {"c": (144, 146), "w": 14, "apagar": [(134, 144, 155, 149)]},
        "bochechas": [(125, 141), (160, 141)],
        "gota": (166, 112), "veia": (152, 104),
        "lagrimas": [(122, 129), (161, 129)],
        "sombra": (114, 100, 168, 122),
        "enfeites": [(104, 96), (176, 92), (180, 116)],
        "original": "desconfiada",
        "receitas": {
            "rindo": {"olhos": "feliz", "sobr": "erguida", "boca": "gargalhada"},
            "emocionada": {"olhos": "marejado", "sobr": "triste", "boca": "sorriso"},
        },
    },
    "mel": {
        "pele": (252, 204, 181), "pele_sombra": (244, 190, 172),
        "pele_tons": [(252, 204, 181), (244, 190, 172), (238, 172, 158), (249, 211, 189), (237, 138, 130)], "cilio": (15, 1, 3), "sobr": (93, 28, 37),
        "iris": (87, 45, 53), "boca_linha": (93, 28, 37), "boca_dentro": (130, 40, 48),
        "lingua": (237, 138, 130), "rubor": (237, 138, 130), "rubor_linha": (212, 111, 106),
        "olhos": [
            {"c": (81, 116), "w": 11, "h": 8, "lado": -1, "ang": -25},
            {"c": (104, 105), "w": 12, "h": 8, "lado": 1, "ang": -25},
        ],
        "sobrancelhas": [
            {"ini": (83, 106), "fim": (74, 110), "esp": 2},
            {"ini": (98, 100), "fim": (105, 96), "esp": 2},
        ],
        "boca": {"c": (100, 126), "w": 8, "ang": -25, "apagar": [(95, 121, 106, 131)]},
        "bochechas": [(85, 123), (109, 111)],
        "gota": (116, 94), "veia": (112, 92), "susto": (134, 82),
        "lagrimas": [(76, 120), (111, 108)],
        "enfeites": [(58, 82), (122, 76), (126, 98)],
        "original": "feliz",
        "receitas": {
            "neutra": {"boca": "sorriso"},
        },
    },
    "stef": {
        "pele": (251, 200, 174), "pele_sombra": (239, 160, 148),
        "pele_tons": [(251, 200, 174), (251, 205, 184), (239, 160, 148)], "cilio": (24, 6, 30), "sobr": (60, 20, 78),
        "iris": (140, 99, 161), "boca_linha": (188, 94, 99), "boca_dentro": (120, 40, 54),
        "lingua": (232, 120, 126), "rubor": (244, 138, 140), "rubor_linha": (214, 104, 112),
        "olhos": [
            {"c": (115, 81), "w": 13, "h": 4, "lado": -1, "apagar": [(109, 79, 122, 83)]},
            {"c": (136, 84), "w": 8, "h": 5, "lado": 1, "apagar": [(133, 81, 139, 87)]},
        ],
        "sobrancelhas": [
            {"ini": (121, 75), "fim": (110, 74), "esp": 2},
            {"ini": (131, 76), "fim": (139, 75), "esp": 2},
        ],
        "boca": {"c": (126, 98), "w": 7, "lado_sorriso": -1, "apagar": [(121, 96, 131, 100)]},
        "bochechas": [(114, 92), (133, 93)],
        "gota": (103, 72), "veia": (106, 68),
        "lagrimas": [(109, 84), (139, 88)],
        "lente": (108, 79, 124, 87),
        "enfeites": [(92, 58), (148, 52), (94, 96)],
        "original": "neutra",
        "receitas": {},  # as outras emoções da Stef vêm da folha de poses
    },
    "edilaine": {
        "pele": (193, 107, 87), "pele_sombra": (166, 86, 73),
        "pele_tons": [(193, 107, 87), (187, 102, 83), (166, 86, 73)], "cilio": (10, 2, 6), "sobr": (35, 15, 28),
        "iris": (94, 71, 116), "boca_linha": (106, 50, 51), "boca_dentro": (70, 26, 32),
        "lingua": (200, 96, 100), "rubor": (214, 92, 96), "rubor_linha": (176, 66, 74),
        "olhos": [
            {"c": (122, 65), "w": 16, "h": 7, "lado": -1, "apagar": [(114, 61, 130, 69)]},
            {"c": (147, 69), "w": 9, "h": 6, "lado": 1, "apagar": [(143, 66, 151, 73)]},
        ],
        "sobrancelhas": [
            {"ini": (130, 58), "fim": (116, 57), "esp": 2, "apagar": [(117, 57, 131, 59)], "limiar": 90},
            {"ini": (143, 61), "fim": (152, 59), "esp": 2, "apagar": [(143, 59, 151, 62)], "limiar": 90},
        ],
        "boca": {"c": (134, 84), "w": 9, "apagar": [(129, 82, 140, 86)]},
        "bochechas": [(120, 75), (146, 78)],
        "gota": (154, 50), "veia": (142, 50),
        "lagrimas": [(114, 68), (151, 73)],
        "enfeites": [(96, 38), (166, 36), (170, 60)],
        "original": "neutra",
        "receitas": {
            "gargalhada": {"olhos": "feliz", "boca": "gargalhada"},
            "emocionada": {"olhos": "marejado", "boca": "sorriso"},
        },
    },
}


def aplicar(base, P, receita):
    a = base.copy()
    trocar_sobrancelhas(a, P, receita.get("sobr"))
    if receita.get("olhos"):
        for o in P["olhos"]:
            OLHOS[receita["olhos"]](a, P, o)
    if receita.get("boca"):
        boca(a, P, receita["boca"])
    for e in receita.get("extras", []):
        EXTRAS[e](a, P)
    return a


def gerar(nome, tela, desloc=None):
    """{emoção: Image} com o original e as variações do personagem."""
    P = ROSTOS[nome]
    base = np.array(tela.convert("RGBA"))
    saida = {P["original"]: Image.fromarray(base.copy(), "RGBA")}
    for emocao, receita in P["receitas"].items():
        saida[emocao] = Image.fromarray(aplicar(base, P, receita), "RGBA")
    return saida


# ------------------------------------------------------------------ derivadas das folhas de poses
# Emoções que a folha de 8 poses não tem, pintadas por cima de uma pose dela.
# (pose de origem, mapa do rosto nessa pose em px da tela 240x360, receita)
_PELE_G = {"pele": (224, 131, 99), "pele_sombra": (209, 113, 91), "cilio": (25, 12, 20), "sobr": (40, 22, 30),
           "pele_tons": [(224, 131, 99), (221, 127, 98), (224, 134, 102), (209, 113, 91), (198, 99, 81)],
           "boca_linha": (128, 48, 50), "boca_dentro": (100, 30, 40), "lingua": (222, 108, 114)}

DERIVADAS = {
    "geraldo": {
        # calmo: sobrancelhas relaxadas e meio sorriso por cima do "sério" (braços cruzados)
        "neutro": ("serio", dict(_PELE_G, **{
            "sobrancelhas": [
                {"ini": (120, 42), "fim": (101, 41), "esp": 3, "apagar": [(98, 38, 123, 46)], "limiar": 150},
                {"ini": (130, 45), "fim": (144, 43), "esp": 3, "apagar": [(128, 42, 146, 47)], "limiar": 150},
            ],
            "boca": {"c": (119, 70), "w": 12, "apagar": [(110, 67, 130, 75)]},
        }), {"sobr": "neutra", "boca": "sorriso_leve"}),
        # rindo alto: olhos ^^ e bocão por cima do "animado" (apontando)
        "gargalhada": ("animado", dict(_PELE_G, **{
            "olhos": [
                {"c": (110, 49), "w": 15, "h": 5, "lado": -1, "apagar": [(101, 46, 118, 53)]},
                {"c": (137, 52), "w": 12, "h": 5, "lado": 1, "apagar": [(130, 49, 144, 56)]},
            ],
            "boca": {"c": (120, 70), "w": 14, "apagar": [(110, 65, 131, 77)]},
        }), {"olhos": "feliz", "boca": "gargalhada"}),
        # apaixonado: o "sem graça" (mão na nuca, corado) com coraçõezinhos
        "apaixonado": ("envergonhado", dict(_PELE_G, **{
            "enfeites": [(148, 24), (157, 40), (139, 8)],
        }), {"extras": ["coracoes"]}),
        # choro: olhos fechados do "orgulhoso" com lágrimas escorrendo e boca de choro
        "choro": ("orgulhoso", dict(_PELE_G, **{
            "lagrimas": [(104, 48), (142, 44)], "lagrima_comp": 14,
            "boca": {"c": (123, 61), "w": 9, "apagar": [(116, 58, 131, 64)]},
        }), {"boca": "chorando", "extras": ["lagrimas"]}),
    },
}


# ------------------------------------------------------------------ acerto dos mapas
# O recorte pelo contorno (recorte.py, 02/12/2026) deixou o sprite 1 a 2 px mais largo e o
# personagem andou um pouco na tela. Os mapas de rosto acima foram medidos no recorte antigo:
# aqui eles andam junto (dx, dy), medido comparando o sprite antigo com o novo.
_COORD = {"c", "ini", "fim", "gota", "veia", "susto", "bochechas", "lagrimas", "enfeites", "amostra",
          "apagar", "sombra", "lente", "caixa_meio"}


def deslocar(v, dx, dy, chave=None):
    """Cópia do mapa do rosto com todas as coordenadas andando (dx, dy)."""
    if isinstance(v, dict):
        return {k: deslocar(x, dx, dy, k) for k, x in v.items()}
    if isinstance(v, list):
        return [deslocar(x, dx, dy, chave) for x in v]
    if isinstance(v, tuple) and chave in _COORD and all(isinstance(x, int) for x in v):
        if len(v) == 2:
            return (v[0] + dx, v[1] + dy)
        if len(v) == 4:
            return (v[0] + dx, v[1] + dy, v[2] + dx, v[3] + dy)
    return v


AJUSTE = {"cida": (1, 0), "mel": (-1, 0)}
AJUSTE_DERIVADAS = {("geraldo", "neutro"): (1, 0), ("geraldo", "choro"): (2, 0)}
for _nome, (_dx, _dy) in AJUSTE.items():
    ROSTOS[_nome] = deslocar(ROSTOS[_nome], _dx, _dy)
for (_nome, _emocao), (_dx, _dy) in AJUSTE_DERIVADAS.items():
    _pose, _rosto, _receita = DERIVADAS[_nome][_emocao]
    DERIVADAS[_nome][_emocao] = (_pose, deslocar(_rosto, _dx, _dy), _receita)


def derivadas(nome, poses):
    saida = {}
    for emocao, (pose, rosto, receita) in DERIVADAS.get(nome, {}).items():
        P = dict(ROSTOS[nome])
        P.update(rosto)
        saida[emocao] = Image.fromarray(aplicar(np.array(poses[pose].convert("RGBA")), P, receita), "RGBA")
    return saida
