#!/usr/bin/env python3
"""Gera os sprites em pixel art dos 5 pretendentes, no estilo de visual novel anime
semi-realista (proporção de anime, cabeça ~1/7 do corpo, enquadramento da cabeça à coxa).

Uso (na raiz do projeto):
    python3 ferramentas/arte/gerar_sprites.py [--previa PASTA] [id ...]

Saída: assets/personagens/<id>/<id>_<emocao>.png  (200x320, escala 1:1 da resolução base 640x360;
       a caixa de texto cobre a parte de baixo, como nas VNs)
       assets/personagens/<id>/<id>_chibi.png     (32x32, pulinhos do minigame do bilhete)

Montagem: corpo (tronco com ombros caídos, cintura e quadril; braços com cotovelo; mãos) +
roupa com lineart e sombra chapada + cabeça (rosto, cabelo em mechas com brilho) + camadas de
expressão (sobrancelhas, olhos de anime com brilho, boca, efeitos). Cada peça tem o próprio
traço, como lineart de anime. Descrições visuais: docs/biblia.md, seção 4.
O Geraldo foi desenhado a partir de uma foto de referência (que não fica no repositório).
"""
import math
import os
import sys

from PIL import Image, ImageDraw

W, H = 200, 320
CX = 100
N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))

COMUM = {
    "linha": (58, 34, 44),
    "olho_branco": (255, 250, 244),
    "cilio": (40, 22, 30),
    "pupila": (26, 12, 14),
    "brilho": (255, 255, 255),
    "boca": (112, 40, 54),
    "dente": (255, 252, 246),
    "lingua": (236, 120, 126),
    "rubor": (246, 140, 144),
    "rubor_luz": (252, 182, 182),
    "lagrima": (132, 202, 255),
    "lagrima_luz": (222, 244, 255),
    "coracao": (255, 92, 132),
    "coracao_luz": (255, 196, 212),
    "veia": (226, 58, 74),
    "ciume": (64, 30, 86),
    "estrela": (255, 238, 150),
}


def dentro_elipse(x, y, cx, cy, rx, ry):
    return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0


def interpola(pts, x, fora):
    if x < pts[0][0] or x > pts[-1][0]:
        return fora
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            return int(round(y0 + (y1 - y0) * (x - x0) / max(1, x1 - x0)))
    return fora


def curva(controles):
    """[(y, meia_largura)] -> {y: meia_largura} com interpolação suave (cosseno)."""
    out = {}
    for (y0, w0), (y1, w1) in zip(controles, controles[1:]):
        for y in range(int(y0), int(y1) + 1):
            t = (y - y0) / max(1, y1 - y0)
            out[y] = w0 + (w1 - w0) * (1 - math.cos(t * math.pi)) / 2
    return out


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


class Sprite:
    def __init__(self, paleta, w=W, h=H):
        self.pal = paleta
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def cor(self, nome):
        c = self.pal[nome] if isinstance(nome, str) else nome
        return tuple(c[:3]) + (255,)

    def p(self, x, y, nome):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img.putpixel((x, y), self.cor(nome))

    def get(self, x, y):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.img.getpixel((x, y))
        return (0, 0, 0, 0)

    def opaco(self, x, y):
        return self.get(x, y)[3] > 0

    def eh(self, x, y, *nomes):
        c = self.get(x, y)
        return c[3] > 0 and any(c[:3] == tuple(self.pal[n][:3]) for n in nomes)

    def elipse(self, cx, cy, rx, ry, nome=None, contorno=None):
        caixa = [cx - rx, cy - ry, cx + rx, cy + ry]
        if nome:
            self.d.ellipse(caixa, fill=self.cor(nome))
        if contorno:
            self.d.ellipse(caixa, outline=self.cor(contorno))

    def retangulo(self, x0, y0, x1, y1, nome):
        self.d.rectangle([x0, y0, x1, y1], fill=self.cor(nome))

    def poli(self, pts, nome):
        self.d.polygon([(round(x), round(y)) for x, y in pts], fill=self.cor(nome))

    def linha(self, pts, nome, largura=1):
        self.d.line([(round(x), round(y)) for x, y in pts], fill=self.cor(nome), width=largura)

    def hline(self, x0, x1, y, nome):
        for x in range(int(min(x0, x1)), int(max(x0, x1)) + 1):
            self.p(x, y, nome)

    def capsula(self, p0, p1, larg, nome):
        self.linha([p0, p1], nome, int(larg))
        r = larg / 2 - .5
        self.elipse(p0[0], p0[1], r, r, nome)
        self.elipse(p1[0], p1[1], r, r, nome)

    def escurecer(self, x, y, alvo, t):
        c = self.get(x, y)
        if c[3] == 0:
            return
        a = self.pal[alvo]
        self.img.putpixel((int(x), int(y)), tuple(int(c[i] + (a[i] - c[i]) * t) for i in range(3)) + (255,))

    def copia(self):
        s = Sprite(self.pal, self.w, self.h)
        s.img = self.img.copy()
        s.d = ImageDraw.Draw(s.img)
        return s


def mascara(pal, desenho, w=W, h=H):
    tmp = Sprite(pal, w, h)
    desenho(tmp)
    alfa = tmp.img.getchannel("A").tobytes()
    return {(i % w, i // w) for i, v in enumerate(alfa) if v}


def pintar(s, mask, cor, sombra=None, desloc=(3, 1), linha=None, luz=None):
    """Preenche a máscara com sombra chapada no lado oposto à luz (que vem de cima/esquerda)."""
    for (x, y) in mask:
        c = cor
        if sombra and (x + desloc[0], y + desloc[1]) not in mask:
            c = sombra
        elif luz and (x - 2, y - 2) not in mask and (x - 2, y) not in mask:
            c = luz
        s.p(x, y, c)
    if linha:
        for (x, y) in mask:
            if any((x + a, y + b) not in mask for a, b in N4):
                s.p(x, y, linha)


# ======================================================== personagem base ===

class Personagem:
    id = "?"
    estilo = "f"            # "m" (masculino), "f" (feminino), "idosa"
    paleta = {}
    rosto = []              # elipses (cx, cy, rx, ry): a união é o rosto
    olhos_x = (88, 112)
    olho_y = 45
    olho_rx = 7
    abertura = 5
    sobr_y = 35
    sobr_grossura = 2
    sobr_meia = 5
    boca_y = 63
    boca_meia = 3
    gota_pos = (128, 22)
    veia_pos = (120, 18)
    ginga = 0               # deslocamento do quadril (px) pra pose com peso numa perna
    ginga_ini = 112
    ginga_fim = 206
    emocoes = {}

    def __init__(self):
        self.pal = dict(COMUM)
        self.pal.update(self.paleta)
        if "iris_clara" in self.pal and "iris_brilho" not in self.pal:
            self.pal["iris_brilho"] = tuple(int(c + (255 - c) * .5) for c in self.pal["iris_clara"])
        self.R = {(x, y) for y in range(H) for x in range(W)
                  if any(dentro_elipse(x + .5, y + .5, *e) for e in self.rosto)}
        self.fundo, self.dir, self.esq = {}, {}, {}
        for (x, y) in self.R:
            self.fundo[x] = max(self.fundo.get(x, -1), y)
            self.dir[y] = max(self.dir.get(y, -1), x)
            self.esq[y] = min(self.esq.get(y, 999), x)

    # --- partes que cada personagem desenha ---
    def atras(self, s):
        """Coisas atrás do corpo (cabelo comprido, capuz)."""

    def pescoco(self, s):
        """Pescoço (fica atrás da roupa)."""

    def corpo(self, s):
        """Tronco, roupa, braços, mãos e objetos."""

    def orelhas(self, s):
        pass

    def detalhes_rosto(self, s):
        pass

    def cabelo_frente(self, s):
        return set()

    def acessorios(self, s):
        pass

    def sobre_olhos(self, s, receita):
        pass

    def frente(self, s, receita):
        """Coisas na frente do rosto (mão ajeitando os óculos etc.)."""

    # --- montagem ---
    def pintar_rosto(self, s):
        for (x, y) in self.R:
            cor = "pele"
            if x >= self.dir[y] - 3 and y > self.olho_y - 8:
                cor = "pele_sombra"
            if y >= self.fundo[x] - 2 and abs(x - CX) > 6:
                cor = "pele_sombra"
            s.p(x, y, cor)
        for x, yb in self.fundo.items():  # sombra do queixo no pescoço
            for k in range(1, 5):
                if s.eh(x, yb + k, "pele", "pele_sombra"):
                    s.p(x, yb + k, "pele_sombra2")

    def sombra_franja(self, s, cabelo):
        for (x, y) in self.R:
            if (x, y) in cabelo:
                continue
            if any((x, y - k) in cabelo for k in (1, 2)) and s.eh(x, y, "pele", "pele_sombra", "pele_luz"):
                s.p(x, y, "pele_sombra")

    def base(self):
        s = Sprite(self.pal)
        self.atras(s)
        corpo = Sprite(self.pal)
        self.pescoco(corpo)
        self.corpo(corpo)
        if self.ginga:
            corpo = gingar(corpo, self.ginga, self.ginga_ini, self.ginga_fim)
        s.img.alpha_composite(corpo.img)
        self.orelhas(s)
        self.pintar_rosto(s)
        self.detalhes_rosto(s)
        cabelo = self.cabelo_frente(s)
        self.sombra_franja(s, cabelo)
        self.acessorios(s)
        return s

    def expressao(self, base, nome):
        s = base.copia()
        r = self.emocoes[nome]
        e, d = self.olhos_x
        sb = r.get("sobr", "neutra")
        se, sd = (sb, sb) if isinstance(sb, str) else sb
        sobrancelha(s, self, e, -1, se)
        sobrancelha(s, self, d, 1, sd)
        o = r.get("olho", {})
        if o == "feliz":
            olho_feliz(s, self, e, -1)
            olho_feliz(s, self, d, 1)
        elif o == "choro":
            olho_choro(s, self, e, -1)
            olho_choro(s, self, d, 1)
        else:
            olho(s, self, e, -1, **o)
            olho(s, self, d, 1, **o)
        boca(s, self, r.get("boca", "neutra"))
        for extra in r.get("extras", []):
            EXTRAS[extra](s, self)
        self.sobre_olhos(s, r)
        self.frente(s, r)
        return contorno(s, self)


def gingar(s, amp, y0, y1):
    """Desloca cada linha horizontalmente (suave) a partir de y0: quadril pro lado, pose com peso numa perna."""
    novo = Sprite(s.pal, s.w, s.h)
    for y in range(s.h):
        t = min(1.0, max(0.0, (y - y0) / (y1 - y0)))
        off = int(round(amp * t * t * (3 - 2 * t)))
        linha = s.img.crop((0, y, s.w, y + 1))
        novo.img.paste(linha, (off, y))
    return novo


def contorno(s, P):
    """Linha escura em volta da silhueta (a base de baixo fica aberta) + traço do queixo."""
    novo = s.copia()
    for y in range(s.h - 1):
        for x in range(s.w):
            if s.opaco(x, y):
                continue
            if any(s.opaco(x + a, y + b) for a, b in N4):
                novo.p(x, y, "linha")
    grosso = novo.copia()
    for y in range(s.h - 2):
        for x in range(s.w):
            if novo.opaco(x, y):
                continue
            if any(novo.opaco(x + a, y + b) for a, b in N4):
                grosso.p(x, y, "linha")
    novo = grosso
    for x, yb in P.fundo.items():
        if novo.eh(x, yb + 1, "pele_sombra2", "pele", "pele_sombra"):
            novo.p(x, yb, "pele_linha")
    return novo


# ================================================================ corpo ===

def tronco_poligono(controles):
    hw = curva(controles)
    ys = sorted(hw)
    return [(CX - hw[y], y) for y in ys] + [(CX + hw[y], y) for y in reversed(ys)]


def braco(s, P, ombro, cotovelo, pulso, larg_braco, larg_ante, manga, cores_manga, sombra_pele=True):
    """Desenha um braço (pele + manga). manga: 'curta', 'dobrada' (até o cotovelo), 'longa'."""
    sup = mascara(P.pal, lambda t: t.capsula(ombro, cotovelo, larg_braco, "pele"))
    ant = mascara(P.pal, lambda t: t.capsula(cotovelo, pulso, larg_ante, "pele"))
    pintar(s, ant, "pele", "pele_sombra" if sombra_pele else None, linha="pele_linha")
    pintar(s, sup, "pele", "pele_sombra" if sombra_pele else None, linha="pele_linha")
    cor, sombra, linha = cores_manga
    if manga == "curta":
        fim = lerp(ombro, cotovelo, .5)
        m = mascara(P.pal, lambda t: t.capsula(ombro, fim, larg_braco + 3, "pele"))
        pintar(s, m, cor, sombra, linha=linha)
    elif manga == "dobrada":
        m = mascara(P.pal, lambda t: t.capsula(ombro, lerp(ombro, cotovelo, .92), larg_braco + 2, "pele"))
        pintar(s, m, cor, sombra, linha=linha)
        dobra = mascara(P.pal, lambda t: t.capsula(lerp(ombro, cotovelo, .78), lerp(ombro, cotovelo, 1.02),
                                                   larg_braco + 4, "pele"))
        pintar(s, dobra, cor, sombra, linha=linha)
    elif manga == "longa":
        m1 = mascara(P.pal, lambda t: t.capsula(cotovelo, pulso, larg_ante + 3, "pele"))
        m2 = mascara(P.pal, lambda t: t.capsula(ombro, cotovelo, larg_braco + 3, "pele"))
        pintar(s, m1, cor, sombra, linha=linha)
        pintar(s, m2, cor, sombra, linha=linha)
        cx, cy = cotovelo
        s.linha([(cx - 2, cy - 1), (cx + 2, cy + 1)], sombra)


def mao(s, P, pulso, para, larg=5.5, comp=10, polegar=1, dedos=True):
    """Mão simplificada (luva com dedos riscados), apontando de 'pulso' para 'para'."""
    dx, dy = para[0] - pulso[0], para[1] - pulso[1]
    L = math.hypot(dx, dy) or 1
    ux, uy = dx / L, dy / L
    vx, vy = -uy, ux
    px, py = pulso

    def pt(a, b):
        return (px + ux * a + vx * b, py + uy * a + vy * b)

    pts = [pt(0, -larg * .8), pt(comp * .55, -larg), pt(comp, -larg * .55), pt(comp + 1, 0),
           pt(comp, larg * .55), pt(comp * .55, larg), pt(0, larg * .8)]
    m = mascara(P.pal, lambda t: (t.poli(pts, "pele"),
                                  t.elipse(*pt(comp * .35, larg * polegar * 1.05), 2.5, 2.5, "pele")))
    pintar(s, m, "pele", "pele_sombra", linha="pele_linha")
    if dedos:
        for b in (-larg * .35, larg * .3):
            s.linha([pt(comp * .62, b), pt(comp - .5, b)], "pele_linha")


def mao_aberta(s, P, pulso, para, larg=6.5, comp=13):
    """Mão aberta com a palma pra frente e os dedos separados (aceno, abraço)."""
    dx, dy = para[0] - pulso[0], para[1] - pulso[1]
    L = math.hypot(dx, dy) or 1
    ux, uy = dx / L, dy / L
    vx, vy = -uy, ux
    px, py = pulso

    def pt(a, b):
        return (px + ux * a + vx * b, py + uy * a + vy * b)

    def desenho(t):
        t.poli([pt(0, -larg * .8), pt(comp * .5, -larg), pt(comp * .5, larg), pt(0, larg * .8)], "pele")
        for b, extra in ((-larg * .75, -1), (-larg * .25, 1), (larg * .25, 1.5), (larg * .75, 0)):
            t.capsula(pt(comp * .45, b), pt(comp + extra, b * 1.55), 3, "pele")
        t.capsula(pt(comp * .1, larg * .9), pt(comp * .45, larg * 2.0), 3, "pele")

    m = mascara(P.pal, desenho)
    pintar(s, m, "pele", "pele_sombra", desloc=(1, 1), linha="pele_linha")


def cupcake(s, P, cx, cy):
    forma = mascara_poligonos(P.pal, [(cx - 6, cy), (cx + 6, cy), (cx + 4, cy + 8), (cx - 4, cy + 8)])
    pintar(s, forma, "avental", "avental_sombra", desloc=(2, 0), linha="avental_linha")
    for x in range(cx - 4, cx + 5, 2):
        s.linha([(x, cy + 1), (x - (1 if x < cx else -1) * 0, cy + 7)], "avental_sombra")
    cobertura = mascara(P.pal, lambda t: (t.elipse(cx, cy - 1, 7, 3, "pele"), t.elipse(cx, cy - 4, 5, 3, "pele"),
                                         t.elipse(cx, cy - 7, 3, 2, "pele")))
    pintar(s, cobertura, "renda", "roupa_sombra", desloc=(2, 1), linha="roupa_linha")
    for x, y, c in ((cx - 3, cy - 2, "morango"), (cx + 2, cy - 4, "folha"), (cx - 1, cy - 5, "semente"),
                    (cx + 4, cy - 1, "semente")):
        s.p(x, y, c)
    s.elipse(cx, cy - 10, 2, 2, "morango")
    s.p(cx - 1, cy - 11, "morango_luz")
    s.p(cx, cy - 13, "folha")


def controle(s, P, cx, cy):
    corpo = mascara(P.pal, lambda t: (t.retangulo(cx - 13, cy - 5, cx + 13, cy + 3, "pele"),
                                      t.elipse(cx - 11, cy + 3, 5, 5, "pele"), t.elipse(cx + 11, cy + 3, 5, 5, "pele")))
    pintar(s, corpo, "fone", "linha", desloc=(0, 2), linha="linha")
    s.hline(cx - 9, cx - 5, cy - 1, "ciano")
    s.linha([(cx - 7, cy - 3), (cx - 7, cy + 1)], "ciano")
    for bx, by in ((cx + 6, cy - 1), (cx + 9, cy - 3), (cx + 9, cy + 1), (cx + 12, cy - 1)):
        s.p(bx, by, "ciano_luz")
    s.hline(cx - 2, cx + 2, cy - 3, "roupa_luz")


def girassolzinho(s, P, cx, cy, r=4):
    for a in range(0, 360, 45):
        s.elipse(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a)), 2, 2,
                 "petala" if a < 180 else "petala_sombra")
    s.elipse(cx, cy, 2, 2, "miolo")


# ================================================================= olhos ===

def olho(s, P, cx, lado, abertura=None, desvio=0, desvio_y=0, coracao=False, estrela=False,
         palpebra=0, iris_escala=1.0, marejado=False):
    """Olho de anime. lado = -1 (olho da esquerda da tela; canto externo à esquerda) ou +1."""
    rx = P.olho_rx
    ab = P.abertura if abertura is None else abertura
    cy = P.olho_y
    aberto = [(x, y) for y in range(cy - ab - 2, cy + ab + 4) for x in range(cx - rx - 1, cx + rx + 2)
              if dentro_elipse(x + .5, y + .5, cx, cy + 1, rx + .5, ab + .5)]
    if palpebra:
        t0 = min(y for _, y in aberto)
        aberto = [(x, y) for (x, y) in aberto if y >= t0 + palpebra]
    if not aberto:
        return
    A = set(aberto)
    topo = {}
    for x, y in aberto:
        topo[x] = min(topo.get(x, 999), y)
    fundo = max(y for _, y in aberto)
    for x, y in aberto:
        s.p(x, y, "olho_branco")
    ix, iy = cx + desvio, cy + 1 + desvio_y
    grande = P.estilo == "f"
    irx = max(2.8, rx * (.72 if grande else .6)) * iris_escala
    iry = (P.abertura * 1.2 + 1) * iris_escala
    for x, y in aberto:
        if dentro_elipse(x + .5, y + .5, ix, iy, irx, iry):
            rel = (y + .5 - (iy - iry)) / (2 * iry)
            if grande:
                cor = "iris_escura" if rel < .36 else ("iris" if rel < .6 else ("iris_clara" if rel < .84 else "iris_brilho"))
                if rel > .3 and not dentro_elipse(x + .5, y + .5, ix, iy, irx - 1, iry - 1):
                    cor = "iris_escura"  # aro da íris
            else:
                cor = "iris_escura" if rel < .42 else ("iris" if rel < .72 else "iris_clara")
            s.p(x, y, cor)
    if coracao:
        forma = [".H.H.", "HHHHH", ".HHH.", "..H.."]
        for dy, lin in enumerate(forma):
            for dx, ch in enumerate(lin):
                if ch == "H" and (ix - 2 + dx, iy - 2 + dy) in A:
                    s.p(ix - 2 + dx, iy - 2 + dy, "coracao")
        s.p(ix - 1, iy - 2, "coracao_luz")
    else:
        for x, y in aberto:
            if dentro_elipse(x + .5, y + .5, ix, iy, irx * .42, iry * .45):
                s.p(x, y, "pupila")
    if marejado:
        for x in range(cx - rx + 2, cx + rx - 1):
            if (x, fundo) in A:
                s.p(x, fundo, "lagrima_luz")
    g0 = {"m": 2, "f": 2, "idosa": 1}[P.estilo]
    for x, y0 in topo.items():
        g = g0 if abs(x - cx) < rx - 1 else max(1, g0 - 1)
        if P.estilo == "f" and (x - cx) * -lado > rx * .3:
            g += 1
        for k in range(g):
            s.p(x, y0 - (g - 1) + k, "cilio")
    xe = cx - lado * rx
    ye = topo.get(xe, topo.get(xe + lado, cy))
    s.p(xe - lado, ye, "cilio")
    s.p(xe - lado, ye + 1, "cilio")
    if P.estilo == "f":
        s.p(xe - 2 * lado, ye - 1, "cilio")
        bx = cx - lado * (rx - 2)
        s.p(bx - lado, topo.get(bx, ye) - g0 - 1, "cilio")
    for x in range(cx - rx + 2, cx + rx - 1):  # dobra da pálpebra
        if x in topo:
            s.p(x, topo[x] - g0 - 1, "pele_sombra")
    for k in range(3):  # cílio de baixo, do lado de fora
        s.p(cx - lado * (rx - 1 - k), fundo + 1, "cilio" if P.estilo == "f" else "pele_linha")
    if P.estilo == "idosa":
        for x in range(cx - rx + 2, cx + rx - 1):
            s.p(x, fundo + 3, "pele_sombra")
        s.p(xe - 2 * lado, cy - 1, "pele_sombra")
        s.p(xe - 2 * lado, cy + 2, "pele_sombra")
    if not coracao:  # brilhos: sempre em cima à esquerda (a luz vem do mesmo lado nos dois olhos)
        tops = [y for (x, y) in aberto if abs(x - ix) <= 2]
        ti = min(tops) if tops else cy
        brilhos = [(ix - 2, ti + 1), (ix - 1, ti + 1), (ix - 2, ti + 2), (ix - 1, ti + 2)]
        if grande:
            brilhos += [(ix - 2, ti + 3), (ix - 3, ti + 2), (ix + 2, ti + 1), (ix + 2, iy + 2)]
        for b in brilhos:
            if b in A:
                s.p(b[0], b[1], "brilho")
        pb = (ix + 1, min(fundo - 1, int(iy + iry * .5)))
        if pb in A:
            s.p(pb[0], pb[1], "brilho")
        if estrela:
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                if (ix + 1 + dx, iy + 2 + dy) in A:
                    s.p(ix + 1 + dx, iy + 2 + dy, "estrela")


def olho_feliz(s, P, cx, lado):
    rx = P.olho_rx
    for dx in range(-rx, rx + 1):
        y = P.olho_y + 2 - int(round(3 * math.cos(dx / rx * math.pi / 2)))
        s.p(cx + dx, y, "cilio")
        if abs(dx) < rx - 1 and P.estilo != "idosa":
            s.p(cx + dx, y + 1, "cilio")
    if P.estilo == "f":
        s.p(cx - lado * (rx + 1), P.olho_y + 1, "cilio")
    if P.estilo == "idosa":
        s.p(cx - lado * (rx + 2), P.olho_y, "pele_sombra")
        s.p(cx - lado * (rx + 2), P.olho_y + 3, "pele_sombra")


def olho_choro(s, P, cx, lado):
    rx = P.olho_rx
    for k in range(rx + 1):
        x = cx - lado * (rx - k)
        y1 = P.olho_y - 2 + k * 2 // rx
        y2 = P.olho_y + 4 - k * 2 // rx
        for y in (y1, y2):
            s.p(x, y, "cilio")
        if k < rx - 1:
            s.p(x, y1 + 1, "cilio")
            s.p(x, y2 - 1, "cilio")


# ========================================================== sobrancelhas ===

def sobrancelha(s, P, cx, lado, forma):
    m = P.sobr_meia
    for i in range(-m, m + 1):  # i > 0: em direção ao centro do rosto
        x = cx - lado * i
        t = (i + m) / (2 * m)
        arco = -int(round(1.2 * math.sin(t * math.pi)))
        if forma == "neutra":
            dy = arco
        elif forma == "suave":
            dy = arco - 1
        elif forma == "alta":
            dy = arco - 3
        elif forma == "triste":
            dy = int(round(1.5 - 4 * t))
        elif forma == "brava":
            dy = int(round(-1.5 + 4 * t))
        else:
            raise ValueError(forma)
        g = P.sobr_grossura
        if P.estilo == "m" and .2 < t < .85:
            g += 1
        if t < .15:
            g = max(1, g - 1)
        for k in range(g):
            s.p(x, P.sobr_y + dy + k, "sobrancelha")


# ================================================================= bocas ===

def boca(s, P, tipo):
    y, m = P.boca_y, P.boca_meia
    if tipo == "neutra":
        s.hline(CX - m, CX + m - 1, y, "labio_escuro")
        s.p(CX + m, y - 1, "labio_escuro")
        s.hline(CX - 1, CX + 1, y + 2, "labio")
    elif tipo == "seria":
        s.hline(CX - m, CX + m, y, "labio_escuro")
        s.hline(CX - 1, CX + 1, y + 2, "labio")
    elif tipo == "sorriso":
        for dx in range(-m - 1, m + 2):
            s.p(CX + dx, y - 1 + int(round(1.6 * math.cos(dx / (m + 1) * math.pi / 2))), "labio_escuro")
        s.p(CX, y + 2, "labio")
    elif tipo == "sorriso_triste":
        for dx in range(-m, m + 1):
            s.p(CX + dx, y + 1 - int(round(1.2 * math.cos(dx / m * math.pi / 2))), "labio_escuro")
        s.p(CX - m - 1, y - 1, "labio_escuro")
        s.p(CX + m + 1, y - 1, "labio_escuro")
    elif tipo == "tremido":
        for dx in range(-m - 1, m + 2):
            s.p(CX + dx, y + (1 if dx % 2 == 0 else 0), "labio_escuro")
    elif tipo == "triste":
        for dx in range(-m, m + 1):
            s.p(CX + dx, y + 1 - int(round(1.6 * math.cos(dx / m * math.pi / 2))), "labio_escuro")
    elif tipo == "ondinha":
        for dx in range(-m - 1, m + 2):
            s.p(CX + dx, y + (1 if (dx // 2) % 2 == 0 else 0), "labio_escuro")
    elif tipo == "smirk":
        s.hline(CX - m + 1, CX + m - 1, y, "labio_escuro")
        s.p(CX + m, y - 1, "labio_escuro")
        s.p(CX - m, y + 1, "labio_escuro")
    elif tipo == "bico":
        s.hline(CX - 1, CX + 1, y, "labio_escuro")
        s.p(CX, y + 1, "labio")
        s.p(CX - 2, y + 1, "labio_escuro")
        s.p(CX + 2, y + 1, "labio_escuro")
    elif tipo == "determinada":
        s.hline(CX - m + 1, CX + m - 1, y, "labio_escuro")
        s.p(CX - m, y - 1, "labio_escuro")
        s.p(CX + m, y - 1, "labio_escuro")
        s.p(CX, y + 2, "labio")
    elif tipo == "sorriso_aberto":
        boca_aberta(s, P, m + 1, 4)
    elif tipo == "gargalhada":
        boca_aberta(s, P, m + 3, 6)
    elif tipo == "surpresa":
        boca_aberta(s, P, 1, 4, dentes=False, lingua=False, forma="o")
    elif tipo == "choro":
        boca_aberta(s, P, m + 1, 5, lingua=False, forma="triste")
    elif tipo == "brava":
        boca_aberta(s, P, m + 1, 5, lingua=False, forma="brava")
    elif tipo == "brava_fechada":
        s.hline(CX - m - 1, CX + m + 1, y - 1, "labio_escuro")
        s.hline(CX - m, CX + m, y, "dente")
        s.hline(CX - m - 1, CX + m + 1, y + 1, "labio_escuro")
        for x in range(CX - m + 1, CX + m, 2):
            s.p(x, y, "labio_escuro")
    else:
        raise ValueError(tipo)


def boca_aberta(s, P, meia, altura, dentes=True, lingua=True, forma="d"):
    y0 = P.boca_y - 1
    cheio = set()
    for y in range(altura):
        t = y / max(1, altura - 1)
        if forma == "d":
            mw = int(round(meia * math.sqrt(max(0.0, 1 - t ** 2))))
        elif forma == "o":
            mw = int(round(meia * math.sqrt(max(0.0, 1 - (2 * t - 1) ** 2)))) + 1
        elif forma == "triste":
            mw = int(round(meia * (.5 + .5 * t)))
        else:
            mw = meia if 0 < y < altura - 1 else meia - 1
        for x in range(CX - mw, CX + mw + 1):
            cheio.add((x, y0 + y))
            s.p(x, y0 + y, "boca")
    if dentes:
        for x in range(CX - meia + 1, CX + meia):
            if (x, y0) in cheio:
                s.p(x, y0, "dente")
        if forma == "brava":
            for x in range(CX - meia + 1, CX + meia):
                if (x, y0 + altura - 1) in cheio:
                    s.p(x, y0 + altura - 1, "dente")
    if lingua and altura >= 4:
        s.hline(CX - max(1, meia // 2), CX + max(1, meia // 2), y0 + altura - 2, "lingua")
    for (x, y) in list(cheio):
        for vx, vy in N4:
            if (x + vx, y + vy) not in cheio:
                s.p(x + vx, y + vy, "labio_escuro")


# ================================================================ extras ===

def e_rubor(s, P, hachura=False):
    y = P.olho_y + P.abertura + 5
    for cx in (P.olhos_x[0] - 2, P.olhos_x[1] + 2):
        if hachura:
            for k in range(3):
                bx = cx - 4 + k * 3
                for j in range(3):
                    if (bx + j, y + 1 - j) in P.R:
                        s.p(bx + j, y + 1 - j, "rubor")
        else:
            for x in range(cx - 5, cx + 6):
                for yy in (y, y + 1):
                    if dentro_elipse(x + .5, yy + .5, cx, y + 1, 5.5, 1.6) and (x, yy) in P.R:
                        s.p(x, yy, "rubor")
            s.hline(cx - 3, cx - 2, y, "rubor_luz")


def e_rubor_hachura(s, P):
    e_rubor(s, P, hachura=True)


def e_lagrimas(s, P):
    for x0 in (P.olhos_x[0] - P.olho_rx + 2, P.olhos_x[1] + P.olho_rx - 2):
        fim = P.fundo.get(x0, P.boca_y + 8) - 1
        for y in range(P.olho_y + 3, fim):
            onda = int(round(math.sin(y / 3.0)))
            s.p(x0 + onda, y, "lagrima")
            s.p(x0 + onda + 1, y, "lagrima" if y % 4 else "lagrima_luz")
        s.elipse(x0, fim + 1, 1.5, 1.5, "lagrima")


def e_lagrima_canto(s, P):
    for x0 in (P.olhos_x[0] + P.olho_rx - 2, P.olhos_x[1] - P.olho_rx + 2):
        yb = P.olho_y + P.abertura + 3
        for x, y in ((x0, yb), (x0, yb + 1), (x0 - 1, yb + 2), (x0, yb + 2), (x0 + 1, yb + 2), (x0, yb + 3)):
            s.p(x, y, "lagrima")
        s.p(x0 - 1, yb + 1, "lagrima_luz")


def e_gota(s, P):
    x, y = P.gota_pos
    s.poli([(x, y), (x - 3, y + 7), (x + 3, y + 7)], "lagrima")
    s.elipse(x, y + 8, 3, 3, "lagrima")
    s.p(x - 1, y + 7, "lagrima_luz")
    s.p(x - 1, y + 8, "lagrima_luz")


VEIA = ["..XX.XX..",
        ".XXX.XXX.",
        "XX.....XX",
        "XX.....XX",
        ".........",
        "XX.....XX",
        "XX.....XX",
        ".XXX.XXX.",
        "..XX.XX.."]


def e_veia(s, P):
    x, y = P.veia_pos
    for dy, lin in enumerate(VEIA):
        for dx, ch in enumerate(lin):
            if ch == "X":
                s.p(x - 4 + dx, y - 4 + dy, "veia")


def e_sombra_ciume(s, P):
    """Linhas escuras verticais na testa (aura de ciúme de anime)."""
    y0, y1 = P.sobr_y - 8, P.olho_y - 1
    for x in range(P.esq.get(P.sobr_y, 80) + 2, P.dir.get(P.sobr_y, 120) - 1):
        if x % 3 == 0:
            for y in range(y0, y1):
                if (x, y) in P.R and not s.eh(x, y, "cilio", "olho_branco", "brilho"):
                    s.escurecer(x, y, "ciume", .55 if (y - y0) < (y1 - y0) * .6 else .3)


def e_vincos(s, P):
    for x in (CX - 1, CX + 1):
        for y in range(P.sobr_y - 2, P.sobr_y + 1):
            s.p(x, y, "pele_sombra")


def coracaozinho(s, x, y):
    for dy, lin in enumerate([".H.H.", "HHHHH", ".HHH.", "..H.."]):
        for dx, ch in enumerate(lin):
            if ch == "H":
                s.p(x + dx, y + dy, "coracao")
    s.p(x + 1, y + 1, "coracao_luz")


def e_coracoes(s, P):
    x, y = P.gota_pos
    coracaozinho(s, x - 2, y - 8)
    coracaozinho(s, x + 5, y)


def estrelinha(s, x, y):
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (2, 0), (-2, 0), (0, 2), (0, -2)):
        s.p(x + dx, y + dy, "estrela")
    s.p(x, y, "brilho")


def e_estrelinhas(s, P):
    x, y = P.gota_pos
    estrelinha(s, x, y - 6)
    estrelinha(s, x + 6, y + 4)
    estrelinha(s, 2 * CX - x - 4, y - 2)


def e_exclamacao(s, P):
    x, y = P.veia_pos
    s.linha([(x + 3, y - 1), (x + 6, y - 6)], "linha", 2)
    s.linha([(x + 7, y + 2), (x + 12, y - 1)], "linha", 2)
    s.linha([(x - 2, y - 3), (x - 1, y - 9)], "linha", 2)


EXTRAS = {
    "rubor": e_rubor, "rubor_hachura": e_rubor_hachura, "lagrimas": e_lagrimas,
    "lagrima_canto": e_lagrima_canto, "gota": e_gota, "veia": e_veia, "sombra_ciume": e_sombra_ciume,
    "vincos": e_vincos, "coracoes": e_coracoes, "estrelinhas": e_estrelinhas, "exclamacao": e_exclamacao,
}


def pintar_cabelo(s, mask, brilho_arco=None, divisorias=(), lado_sombra=125):
    """Cabelo com 3 tons: base, sombra embaixo/à direita, faixa de brilho em arco quebrada."""
    for (x, y) in mask:
        c = "cabelo"
        if (x, y + 2) not in mask or x > lado_sombra:
            c = "cabelo_sombra"
        s.p(x, y, c)
    for x0, y0, x1, y1 in divisorias:
        s.linha([(x0, y0), (x1, y1)], "cabelo_sombra")
    if brilho_arco:
        xa, xb, yc, k = brilho_arco
        for x in range(xa, xb):
            if (x - xa) % 9 in (7, 8):
                continue
            y = int(round(yc + k * (x - CX) ** 2))
            if (x, y) in mask and (x, y + 2) in mask:
                s.p(x, y, "cabelo_brilho")
                s.p(x, y + 1, "cabelo_brilho" if x % 3 else "cabelo_luz")
                s.p(x, y + 2, "cabelo_luz")


def mascara_poligonos(pal, *poligonos):
    return mascara(pal, lambda t: [t.poli(p, "pele") for p in poligonos])


def pernas(s, P, topo_y, afast=10, larg=15, cor="pele", sombra="pele_sombra", linha="pele_linha", livre=0, dobra=5):
    for lado in sorted((-1, 1), key=lambda l: l == livre):
        quadril = (CX + lado * afast, topo_y)
        if lado == livre:
            joelho = (CX + lado * (afast - dobra), 292)
            pe = (CX + lado * (afast - dobra + 3), H + 10)
            m = mascara(P.pal, lambda t, q=quadril, j=joelho, p=pe: (t.capsula(q, j, larg, "pele"),
                                                                    t.capsula(j, p, larg - 1, "pele")))
        else:
            m = mascara(P.pal, lambda t, q=quadril: t.capsula(q, (q[0] - lado, H + 10), larg, "pele"))
        pintar(s, m, cor, sombra, linha=linha)


def calca_duas_pernas(s, P, cintura_y, gancho_y, meia_cint, meia_barra, cor, sombra):
    m = mascara_poligonos(P.pal,
                          [(CX - meia_cint, cintura_y), (CX + meia_cint, cintura_y), (CX + meia_cint + 2, gancho_y),
                           (CX - meia_cint - 2, gancho_y)],
                          [(CX - meia_cint - 2, gancho_y), (CX, gancho_y), (CX - 3, H), (CX - meia_barra, H)],
                          [(CX + meia_cint + 2, gancho_y), (CX, gancho_y), (CX + 3, H), (CX + meia_barra, H)])
    pintar(s, m, cor, sombra, linha="linha")
    s.linha([(CX, gancho_y - 10), (CX, H)], "linha")


# =============================================================== GERALDO ===

class Geraldo(Personagem):
    id = "geraldo"
    estilo = "m"
    paleta = {
        "pele_luz": (255, 226, 200), "pele": (246, 199, 164), "pele_sombra": (226, 160, 128),
        "pele_sombra2": (196, 126, 102), "pele_linha": (150, 84, 72), "barba": (224, 178, 152),
        "cabelo": (46, 40, 56), "cabelo_sombra": (28, 24, 36), "cabelo_luz": (86, 80, 108),
        "cabelo_brilho": (150, 146, 182), "sobrancelha": (36, 28, 36),
        "iris_escura": (60, 32, 28), "iris": (104, 62, 42), "iris_clara": (164, 110, 70),
        "labio": (218, 126, 116), "labio_escuro": (150, 72, 70),
        "roupa": (252, 250, 246), "roupa_sombra": (222, 216, 232), "roupa_linha": (128, 116, 138),
        "botao": (88, 68, 76), "calca": (70, 66, 84), "calca_sombra": (50, 46, 62),
        "lenco": (248, 152, 66), "lenco_sombra": (210, 104, 46), "lenco_luz": (255, 196, 126),
        "metal": (176, 180, 192), "metal_sombra": (128, 132, 148), "metal_luz": (226, 230, 238),
        "pao": (236, 186, 96), "pao_sombra": (198, 140, 64), "pao_luz": (255, 226, 150),
    }
    rosto = [(100, 42, 26, 29), (100, 55, 27, 21), (100, 66, 15, 10)]
    olhos_x = (87, 113)
    olho_y = 46
    olho_rx = 7
    abertura = 5
    sobr_y = 35
    sobr_grossura = 2
    sobr_meia = 7
    boca_y = 66
    boca_meia = 4
    gota_pos = (134, 20)
    veia_pos = (124, 14)
    emocoes = {
        "neutro": {"sobr": "neutra", "olho": {}, "boca": "neutra"},
        "gargalhada": {"sobr": "alta", "olho": "feliz", "boca": "gargalhada", "extras": ["rubor"]},
        "apaixonado": {"sobr": "suave", "olho": {"abertura": 5, "coracao": True}, "boca": "sorriso",
                       "extras": ["rubor", "coracoes"]},
        "choro": {"sobr": "triste", "olho": "choro", "boca": "choro", "extras": ["lagrimas"]},
        "envergonhado": {"sobr": "triste", "olho": {"abertura": 3, "desvio": 2}, "boca": "ondinha",
                         "extras": ["rubor_hachura", "gota"]},
        "serio": {"sobr": "brava", "olho": {"abertura": 3}, "boca": "seria", "extras": ["vincos"]},
    }
    FRANJA = [(72, 52), (74, 38), (78, 30), (82, 35), (86, 27), (91, 33), (96, 25), (101, 32), (106, 24),
              (111, 31), (116, 26), (121, 34), (125, 30), (128, 52)]
    TUFOS = [(72, 0), (76, 3), (80, 1), (84, 4), (88, 1), (93, 5), (97, 2), (102, 6), (106, 2), (111, 4),
             (115, 1), (120, 3), (128, 0)]

    def no_cabelo(self, x, y):
        k = 1 - ((x + .5 - CX) / 29) ** 2
        if k <= 0:
            return False
        if y < 38 - 31 * math.sqrt(k) - interpola(self.TUFOS, x, 0):
            return False
        if 72 <= x <= 128:
            return y <= interpola(self.FRANJA, x, 52)
        return y <= 50

    def pescoco(self, s):
        m = mascara_poligonos(self.pal, [(86, 62), (114, 62), (117, 100), (83, 100)])
        pintar(s, m, "pele_sombra", "pele_sombra2")

    def corpo(self, s):
        P = self
        tronco = tronco_poligono([(90, 13), (94, 22), (98, 36), (103, 45), (110, 48), (122, 46), (140, 45),
                                  (165, 46), (190, 46), (215, 44), (260, 43), (320, 41)])
        calca_duas_pernas(s, P, 212, 256, 42, 40, "calca", "calca_sombra")
        dolma = mascara_poligonos(P.pal, tronco)
        dolma = {(x, y) for (x, y) in dolma if y <= 236}
        pintar(s, dolma, "roupa", "roupa_sombra", desloc=(5, 1), linha="roupa_linha")
        s.linha([(108, 96), (113, 150), (116, 236)], "roupa_linha")  # aba transpassada
        for by in (122, 146, 170, 194, 218):
            for bx in (90, 124):
                s.retangulo(bx, by, bx + 2, by + 2, "botao")
        s.linha([(70, 230), (130, 230)], "roupa_sombra")
        s.linha([(80, 150), (86, 158)], "roupa_sombra")
        s.linha([(120, 150), (114, 158)], "roupa_sombra")
        gola = mascara_poligonos(P.pal, [(86, 86), (114, 86), (118, 100), (82, 100)])
        pintar(s, gola, "roupa", "roupa_sombra", linha="roupa_linha")
        lenco = mascara_poligonos(P.pal, [(84, 97), (116, 97), (112, 102), (88, 102)],
                                  [(92, 101), (108, 101), (100, 116)])
        pintar(s, lenco, "lenco", "lenco_sombra", linha="lenco_sombra")
        s.hline(92, 96, 98, "lenco_luz")
        # braços segurando a assadeira de pão de queijo (mangas dobradas até o cotovelo)
        cores = ("roupa", "roupa_sombra", "roupa_linha")
        braco(s, P, (58, 112), (50, 168), (70, 196), 18, 16, "dobrada", cores)
        braco(s, P, (142, 112), (150, 168), (130, 196), 18, 16, "dobrada", cores)
        bandeja = mascara_poligonos(P.pal, [(62, 186), (138, 186), (146, 200), (54, 200)])
        pintar(s, bandeja, "metal", "metal_sombra", desloc=(0, 2), linha="linha")
        s.hline(58, 142, 198, "metal_sombra")
        s.hline(64, 136, 187, "metal_luz")
        for y, xs in ((190, range(70, 132, 10)), (195, range(65, 138, 10))):
            for x in xs:
                m = mascara(P.pal, lambda t, x=x, y=y: t.elipse(x, y, 4, 3, "pele"))
                pintar(s, m, "pao", "pao_sombra", desloc=(1, 1), linha="pao_sombra")
                s.p(x - 1, y - 1, "pao_luz")
        mao(s, P, (66, 198), (62, 186), larg=5.5, comp=9, polegar=-1)
        mao(s, P, (134, 198), (138, 186), larg=5.5, comp=9, polegar=1)

    def orelhas(self, s):
        for ox, lado in ((73, -1), (127, 1)):
            s.elipse(ox, 50, 4, 7, "pele" if lado < 0 else "pele_sombra")
            s.elipse(ox - lado, 51, 2, 4, "pele_sombra2")

    def detalhes_rosto(self, s):
        for (x, y) in self.R:  # barba rala
            if dentro_elipse(x + .5, y + .5, CX, 68, 13, 9) and not dentro_elipse(x + .5, y + .5, CX, 66, 7, 2.5):
                if s.eh(x, y, "pele"):
                    s.p(x, y, "barba")
        for x in range(CX - 6, CX + 7, 3):
            s.p(x, 63 + (x % 2), "pele_sombra")
        s.hline(80, 82, 55, "pele_luz")
        s.linha([(102, 51), (103, 56)], "pele_sombra")
        s.p(99, 56, "pele_luz")
        s.hline(97, 103, 59, "pele_sombra")
        s.p(96, 58, "pele_sombra")
        s.p(104, 58, "pele_sombra2")

    def cabelo_frente(self, s):
        mask = {(x, y) for y in range(4, 54) for x in range(68, 133) if self.no_cabelo(x, y)}
        pintar_cabelo(s, mask, (78, 124, 20, .008),
                      [(82, 33, 83, 24), (91, 31, 91, 20), (101, 30, 100, 19), (111, 29, 110, 20), (121, 32, 119, 24)],
                      lado_sombra=124)
        s.poli([(71, 44), (75, 44), (74, 52)], "cabelo")
        s.poli([(125, 44), (129, 44), (126, 52)], "cabelo")
        return mask

    def chibi(self, s):
        s.elipse(16, 18, 11, 11, "pele")
        s.poli([(5, 16), (6, 8), (10, 4), (16, 2), (23, 4), (27, 9), (27, 16), (22, 11), (16, 13), (10, 11)], "cabelo")
        s.poli([(9, 6), (11, 0), (14, 4)], "cabelo")
        s.poli([(16, 4), (19, 0), (21, 5)], "cabelo")
        s.hline(10, 14, 6, "cabelo_brilho")
        s.hline(9, 13, 15, "sobrancelha")
        s.hline(19, 23, 15, "sobrancelha")
        chibi_olhos(s, (11, 21), 18)
        s.hline(14, 18, 24, "labio_escuro")
        s.p(19, 23, "labio_escuro")
        s.poli([(9, 28), (23, 28), (21, 31), (11, 31)], "lenco")


# =================================================================== MEL ===

class Mel(Personagem):
    id = "mel"
    estilo = "f"
    paleta = {
        "pele_luz": (255, 234, 218), "pele": (253, 212, 186), "pele_sombra": (236, 172, 150),
        "pele_sombra2": (212, 140, 124), "pele_linha": (166, 96, 88), "sardas": (226, 150, 122),
        "cabelo": (132, 80, 54), "cabelo_sombra": (96, 54, 38), "cabelo_luz": (172, 114, 76),
        "cabelo_brilho": (218, 164, 116), "sobrancelha": (104, 60, 42),
        "iris_escura": (96, 52, 30), "iris": (160, 98, 50), "iris_clara": (222, 160, 88),
        "labio": (238, 136, 140), "labio_escuro": (186, 82, 94),
        "bandana": (240, 108, 143), "bandana_sombra": (200, 74, 110), "bandana_luz": (255, 170, 192),
        "roupa": (255, 247, 232), "roupa_sombra": (232, 214, 198), "roupa_linha": (168, 136, 128),
        "avental": (250, 168, 190), "avental_sombra": (222, 126, 156), "avental_linha": (176, 82, 112),
        "renda": (255, 255, 255), "saia": (150, 96, 72), "saia_sombra": (112, 68, 50),
        "morango": (226, 54, 72), "morango_luz": (255, 120, 130), "folha": (96, 170, 90), "semente": (255, 226, 120),
    }
    rosto = [(100, 40, 22.5, 26), (100, 52, 20, 19), (100, 64, 9.5, 10)]
    olhos_x = (88, 112)
    olho_y = 45
    olho_rx = 8
    abertura = 7
    sobr_y = 31
    sobr_grossura = 2
    sobr_meia = 5
    boca_y = 63
    boca_meia = 3
    gota_pos = (130, 26)
    veia_pos = (122, 20)
    ginga = 5
    emocoes = {
        "neutra": {"sobr": "neutra", "olho": {}, "boca": "neutra"},
        "feliz": {"sobr": "alta", "olho": "feliz", "boca": "sorriso_aberto", "extras": ["rubor"]},
        "corada": {"sobr": "triste", "olho": {"abertura": 4, "desvio": -2}, "boca": "ondinha",
                   "extras": ["rubor_hachura", "gota"]},
        "triste": {"sobr": "triste", "olho": {"abertura": 4, "desvio_y": 1, "marejado": True}, "boca": "triste",
                   "extras": ["lagrima_canto"]},
        "surpresa": {"sobr": "alta", "olho": {"abertura": 6, "iris_escala": .72}, "boca": "surpresa",
                     "extras": ["exclamacao"]},
        "determinada": {"sobr": "brava", "olho": {"estrela": True}, "boca": "determinada", "extras": ["estrelinhas"]},
    }
    FRANJA = [(74, 60), (76, 40), (79, 30), (83, 36), (87, 26), (92, 35), (97, 26), (102, 36), (107, 26),
              (112, 34), (117, 27), (121, 36), (124, 44), (126, 60)]

    def atras(self, s):
        m = {(x, y) for y in range(20, 96) for x in range(70, 131)
             if dentro_elipse(x + .5, y + .5, CX, 46, 29, 40) and y >= 24
             and y <= 84 + 8 * ((x - CX) / 29) ** 2 + math.sin(x * .6)}
        pintar_cabelo(s, m, lado_sombra=120)

    def pescoco(self, s):
        m = mascara_poligonos(self.pal, [(92, 62), (108, 62), (110, 94), (90, 94)])
        pintar(s, m, "pele", "pele_sombra")

    def corpo(self, s):
        P = self
        tronco = tronco_poligono([(88, 9), (91, 13), (94, 23), (98, 31), (103, 34), (110, 34), (120, 31),
                                  (132, 31), (146, 28), (168, 24), (190, 29), (212, 35), (250, 35), (320, 33)])
        pernas(s, P, 240, livre=-1)
        saia = mascara_poligonos(P.pal, [(74, 172), (126, 172), (134, 210), (142, 262), (58, 262), (66, 210)])
        pintar(s, saia, "saia", "saia_sombra", linha="linha")
        s.hline(60, 140, 259, "saia_sombra")
        for k in range(-3, 4):  # pregas
            s.linha([(CX + k * 7, 178), (CX + k * 11, 258)], "saia_sombra")
        blusa = mascara_poligonos(P.pal, tronco)
        blusa = {(x, y) for (x, y) in blusa if y <= 176}
        pintar(s, blusa, "roupa", "roupa_sombra", desloc=(4, 1), linha="roupa_linha")
        s.linha([(88, 122), (94, 128)], "roupa_sombra")
        s.linha([(112, 122), (106, 128)], "roupa_sombra")
        # avental rosa: peitilho, alças, cintura e saia do avental
        aventais = mascara_poligonos(P.pal, [(84, 120), (116, 120), (118, 170), (82, 170)],
                                     [(80, 170), (120, 170), (126, 220), (128, 254), (72, 254), (74, 220)])
        pintar(s, aventais, "avental", "avental_sombra", desloc=(4, 1), linha="avental_linha")
        s.linha([(85, 120), (80, 96)], "avental_linha", 3)
        s.linha([(115, 120), (120, 96)], "avental_linha", 3)
        s.linha([(85, 120), (80, 97)], "avental", 1)
        s.linha([(115, 120), (120, 97)], "avental", 1)
        cint = mascara_poligonos(P.pal, [(76, 168), (124, 168), (124, 173), (76, 173)])
        pintar(s, cint, "avental_sombra", linha="avental_linha")
        for x in range(85, 116, 2):
            s.p(x, 121, "renda")
        s.elipse(100, 140, 4, 5, "morango")
        s.p(98, 138, "morango_luz")
        for sx, sy in ((99, 140), (101, 142), (102, 139)):
            s.p(sx, sy, "semente")
        s.poli([(97, 135), (100, 134), (103, 135), (100, 137)], "folha")
        # golinha redonda com lacinho
        for gx in (95, 105):
            m = mascara(P.pal, lambda t, gx=gx: t.elipse(gx, 96, 6, 3, "pele"))
            pintar(s, m, "renda", linha="roupa_linha")
        s.poli([(97, 96), (100, 98), (97, 100)], "bandana")
        s.poli([(103, 96), (100, 98), (103, 100)], "bandana")
        s.p(100, 98, "bandana_sombra")
        # braços: mangas bufantes curtas, mãos juntinhas na frente (pose tímida)
        cores = ("roupa", "roupa_sombra", "roupa_linha")
        braco(s, P, (132, 104), (142, 152), (116, 172), 13, 11, "curta", cores)
        cupcake(s, P, 107, 166)
        mao(s, P, (116, 172), (106, 175), larg=5.5, comp=9, polegar=1)
        braco(s, P, (68, 104), (48, 128), (52, 92), 13, 11, "curta", cores)
        mao_aberta(s, P, (52, 92), (53, 78))

    def detalhes_rosto(self, s):
        for cx in (82, 118):
            s.hline(cx - 3, cx + 3, 56, "rubor_luz")
            s.hline(cx - 2, cx + 2, 57, "rubor_luz")
        for x, y in ((81, 55), (83, 54), (82, 57), (117, 55), (119, 54), (118, 57)):
            s.p(x, y, "sardas")
        s.p(101, 55, "pele_sombra")
        s.p(100, 56, "pele_sombra")
        s.p(99, 54, "pele_luz")
        s.hline(82, 84, 51, "pele_luz")

    def cabelo_frente(self, s):
        mask = {(x, y) for y in range(10, 62) for x in range(72, 129)
                if dentro_elipse(x + .5, y + .5, CX, 38, 26, 28) and y <= interpola(self.FRANJA, x, 62)}
        for pts in ([(74, 32), (80, 32), (80, 56), (78, 72), (75, 78), (73, 60)],
                    [(126, 32), (120, 32), (120, 56), (122, 72), (125, 78), (127, 60)]):
            mask |= mascara_poligonos(self.pal, pts)
        pintar_cabelo(s, mask, None, [(83, 35, 84, 28), (92, 34, 92, 27), (102, 35, 101, 28), (112, 33, 111, 27)],
                      lado_sombra=121)
        for x, y in ((78, 31), (79, 30), (96, 30), (97, 29), (116, 30), (117, 29), (76, 60), (77, 56)):
            s.p(x, y, "cabelo_brilho")
        for (x, y) in mask:  # bandana rosa de bolinhas cobrindo o topo
            yb = 24 + .012 * (x - CX) ** 2
            if y < yb:
                c = "bandana_sombra" if (y >= yb - 1.5 or x > 120) else (
                    "renda" if (x % 5 == 0 and y % 5 == 0) else "bandana")
                s.p(x, y, c)
        s.hline(86, 94, 14, "bandana_luz")
        s.elipse(122, 17, 4, 3, "bandana")
        s.elipse(129, 12, 4, 3, "bandana_sombra")
        s.elipse(125, 16, 2, 2, "bandana_sombra")
        s.poli([(125, 18), (132, 24), (127, 25)], "bandana")
        return mask

    def chibi(self, s):
        s.elipse(16, 19, 11, 11, "cabelo")
        s.elipse(16, 19, 9, 9, "pele")
        s.poli([(6, 16), (8, 8), (16, 5), (24, 8), (26, 16), (21, 12), (16, 14), (11, 12)], "cabelo")
        s.poli([(6, 10), (10, 3), (16, 1), (22, 3), (26, 10), (16, 7)], "bandana")
        s.elipse(26, 5, 3, 2, "bandana")
        s.p(12, 5, "renda")
        s.p(19, 4, "renda")
        chibi_olhos(s, (12, 20), 18)
        s.p(9, 22, "rubor")
        s.p(23, 22, "rubor")
        s.hline(15, 17, 24, "labio_escuro")
        s.poli([(10, 28), (22, 28), (20, 31), (12, 31)], "avental")


# ============================================================= DONA CIDA ===

class Cida(Personagem):
    id = "cida"
    estilo = "idosa"
    paleta = {
        "pele_luz": (252, 224, 204), "pele": (240, 198, 170), "pele_sombra": (216, 160, 136),
        "pele_sombra2": (188, 128, 110), "pele_linha": (144, 88, 78),
        "cabelo": (198, 176, 216), "cabelo_sombra": (158, 134, 186), "cabelo_luz": (226, 210, 240),
        "cabelo_brilho": (248, 240, 254), "sobrancelha": (146, 116, 156),
        "iris_escura": (64, 40, 30), "iris": (108, 72, 52), "iris_clara": (150, 104, 76),
        "labio": (204, 100, 116), "labio_escuro": (154, 64, 84),
        "oculos": (150, 92, 58), "corrente": (222, 184, 92),
        "roupa": (178, 142, 208), "roupa_sombra": (146, 108, 180), "roupa_linha": (100, 70, 132),
        "gola": (255, 250, 246), "avental": (255, 247, 238), "avental_sombra": (230, 214, 204),
        "avental_linha": (170, 140, 136), "saia": (120, 90, 140), "saia_sombra": (92, 66, 110),
        "flor1": (232, 92, 104), "flor2": (246, 200, 80), "flor3": (112, 152, 222), "folha": (112, 172, 100),
        "madeira": (204, 152, 98), "madeira_sombra": (164, 112, 70), "perola": (255, 252, 246),
        "meia": (226, 194, 170), "meia_sombra": (196, 160, 138),
    }
    rosto = [(100, 42, 23.5, 26), (100, 54, 23, 20), (100, 64, 13, 11)]
    olhos_x = (88, 112)
    olho_y = 47
    olho_rx = 6
    abertura = 4
    sobr_y = 39
    sobr_grossura = 2
    sobr_meia = 5
    boca_y = 66
    boca_meia = 4
    gota_pos = (132, 26)
    veia_pos = (124, 18)
    ginga = 2
    emocoes = {
        "neutra": {"sobr": "neutra", "olho": {}, "boca": "seria"},
        "brava": {"sobr": "brava", "olho": {"abertura": 3}, "boca": "brava", "extras": ["veia"]},
        "ciumenta": {"sobr": "brava", "olho": {"palpebra": 1, "desvio": -2}, "boca": "bico",
                     "extras": ["sombra_ciume"]},
        "rindo": {"sobr": "alta", "olho": "feliz", "boca": "gargalhada", "extras": ["rubor"]},
        "emocionada": {"sobr": "triste", "olho": {"abertura": 4, "marejado": True}, "boca": "tremido",
                       "extras": ["lagrima_canto", "rubor"]},
        "desconfiada": {"sobr": ("brava", "alta"), "olho": {"palpebra": 1, "desvio": 2}, "boca": "smirk"},
    }
    CACHOS = [(76, 40), (77, 48), (77, 56), (79, 31), (86, 25), (94, 22), (106, 22), (114, 25), (121, 31),
              (123, 40), (123, 48), (123, 56), (100, 20), (84, 27), (116, 27)]
    FRANJA_CACHOS = [(84, 32), (90, 30), (95, 29), (100, 29), (105, 29), (110, 30), (116, 32)]

    def pescoco(self, s):
        m = mascara_poligonos(self.pal, [(90, 64), (110, 64), (112, 98), (88, 98)])
        pintar(s, m, "pele", "pele_sombra")

    def corpo(self, s):
        P = self
        tronco = tronco_poligono([(92, 10), (95, 16), (98, 27), (102, 35), (107, 38), (116, 37), (130, 38),
                                  (148, 38), (170, 37), (192, 39), (214, 41), (250, 41), (320, 39)])
        pernas(s, P, 280, afast=9, larg=15, cor="meia", sombra="meia_sombra", linha="saia_sombra", livre=1, dobra=3)
        saia = mascara_poligonos(P.pal, [(66, 196), (134, 196), (142, 250), (148, 300), (52, 300), (58, 250)])
        pintar(s, saia, "saia", "saia_sombra", linha="linha")
        blusa = mascara_poligonos(P.pal, tronco)
        blusa = {(x, y) for (x, y) in blusa if y <= 200}
        pintar(s, blusa, "roupa", "roupa_sombra", desloc=(5, 1), linha="roupa_linha")
        avental = mascara_poligonos(P.pal, [(82, 118), (118, 118), (122, 190), (78, 190)],
                                    [(74, 190), (126, 190), (134, 250), (136, 286), (64, 286), (66, 250)])
        pintar(s, avental, "avental", "avental_sombra", desloc=(4, 1), linha="avental_linha")
        cores = ("flor1", "flor2", "flor3")
        for j, y in enumerate(range(124, 286, 9)):
            for i, x in enumerate(range(78 + (j % 2) * 5, 126, 10)):
                if (x, y) in avental and (x + 1, y + 1) in avental:
                    c = cores[(i + j) % 3]
                    for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                        s.p(x + dx, y + dy, c)
                    s.p(x, y, "flor2" if c != "flor2" else "flor1")
        s.linha([(83, 118), (78, 98)], "avental_linha", 3)
        s.linha([(117, 118), (122, 98)], "avental_linha", 3)
        s.linha([(83, 118), (78, 99)], "avental", 1)
        s.linha([(117, 118), (122, 99)], "avental", 1)
        # rolo de macarrão no bolso do avental (o "cetro" da Cida)
        rolo = mascara(P.pal, lambda t: t.capsula((112, 236), (132, 206), 6, "pele"))
        pintar(s, rolo, "madeira", "madeira_sombra", linha="madeira_sombra")
        s.capsula((132, 206), (136, 200), 3, "madeira_sombra")
        bolso = mascara_poligonos(P.pal, [(96, 222), (128, 222), (128, 246), (96, 246)])
        pintar(s, bolso, "avental", "avental_sombra", linha="avental_linha")
        # gola branca pontuda
        gola = mascara_poligonos(P.pal, [(90, 94), (100, 104), (84, 108)], [(110, 94), (100, 104), (116, 108)])
        pintar(s, gola, "gola", "avental_sombra", linha="roupa_linha")
        # braços cruzados (pose de quem está de olho em tudo)
        cores = ("roupa", "roupa_sombra", "roupa_linha")
        braco(s, P, (134, 108), (144, 158), (82, 152), 15, 13, "longa", cores)
        mao(s, P, (82, 152), (74, 144), larg=5.5, comp=9, polegar=1)
        braco(s, P, (66, 108), (56, 158), (120, 156), 15, 13, "longa", cores)
        mao(s, P, (120, 156), (128, 148), larg=5.5, comp=9, polegar=-1)

    def orelhas(self, s):
        for ox, lado in ((77, -1), (123, 1)):
            s.elipse(ox, 51, 3, 5, "pele" if lado < 0 else "pele_sombra")
            s.elipse(ox - lado, 52, 1, 3, "pele_sombra2")
            s.elipse(ox, 57, 1.5, 1.5, "perola")

    def detalhes_rosto(self, s):
        s.linha([(102, 51), (103, 56)], "pele_sombra")
        s.hline(97, 103, 59, "pele_sombra")
        s.p(100, 56, "pele_luz")
        s.linha([(94, 59), (92, 65)], "pele_sombra")  # marquinhas do sorriso
        s.linha([(106, 59), (108, 65)], "pele_sombra")
        for cx in (82, 118):
            s.hline(cx - 3, cx + 3, 56, "rubor_luz")
        s.hline(90, 94, 31, "pele_sombra")
        s.hline(106, 110, 31, "pele_sombra")

    def cabelo_frente(self, s):
        mask = set()
        for y in range(8, 64):
            for x in range(66, 135):
                d = dentro_elipse(x + .5, y + .5, CX, 34, 25, 18) and y <= 30
                d = d or any(dentro_elipse(x + .5, y + .5, cx, cy, 6, 6) for cx, cy in self.CACHOS)
                d = d or any(dentro_elipse(x + .5, y + .5, cx, cy, 3.5, 3.5) for cx, cy in self.FRANJA_CACHOS)
                if d:
                    mask.add((x, y))
        pintar_cabelo(s, mask, None, lado_sombra=120)
        for cx, cy in self.CACHOS + self.FRANJA_CACHOS:
            r = 4 if (cx, cy) in self.CACHOS else 2
            for a in range(20, 160, 25):
                x = int(round(cx + r * math.cos(math.radians(a))))
                y = int(round(cy + r * math.sin(math.radians(a))))
                if (x, y) in mask:
                    s.p(x, y, "cabelo_sombra")
            if (cx - 1, cy - 2) in mask:
                s.p(cx - 1, cy - 2, "cabelo_brilho")
        return mask

    def sobre_olhos(self, s, r):
        for cx in self.olhos_x:
            s.elipse(cx, self.olho_y + 1, 9, 7, None, "oculos")
            s.p(cx - 5, self.olho_y - 2, "brilho")
            s.p(cx - 4, self.olho_y - 3, "brilho")
        s.hline(97, 103, self.olho_y, "oculos")
        s.linha([(79, self.olho_y), (74, self.olho_y - 1)], "oculos")
        s.linha([(121, self.olho_y), (126, self.olho_y - 1)], "oculos")
        for i in range(0, 50, 3):
            t = i / 49
            for x0, lado in ((75, -1), (125, 1)):
                x = int(round(x0 + lado * 3 * math.sin(t * math.pi) - lado * 8 * t))
                s.p(x, int(round(self.olho_y + 50 * t)), "corrente")

    def chibi(self, s):
        for cx, cy in ((9, 12), (16, 8), (23, 12), (8, 19), (24, 19), (12, 9), (20, 9)):
            s.elipse(cx, cy, 5, 5, "cabelo")
        s.elipse(16, 19, 10, 10, "pele")
        for cx in (11, 16, 21):
            s.elipse(cx, 11, 3, 2, "cabelo")
        s.elipse(11, 19, 3, 3, None, "oculos")
        s.elipse(21, 19, 3, 3, None, "oculos")
        s.hline(15, 17, 19, "oculos")
        chibi_olhos(s, (11, 21), 19, pequeno=True)
        s.hline(14, 18, 25, "labio_escuro")
        s.poli([(9, 29), (23, 29), (21, 31), (11, 31)], "roupa")


# ================================================================== STEF ===

class Stef(Personagem):
    id = "stef"
    estilo = "f"
    paleta = {
        "pele_luz": (255, 236, 224), "pele": (250, 216, 198), "pele_sombra": (228, 174, 156),
        "pele_sombra2": (200, 142, 128), "pele_linha": (156, 94, 92),
        "cabelo": (44, 42, 62), "cabelo_sombra": (26, 26, 40), "cabelo_luz": (78, 80, 110),
        "cabelo_brilho": (138, 146, 186), "ciano": (47, 192, 216), "ciano_sombra": (28, 138, 170),
        "ciano_luz": (150, 236, 246), "sobrancelha": (40, 36, 54),
        "iris_escura": (72, 58, 120), "iris": (116, 100, 180), "iris_clara": (170, 160, 226),
        "labio": (236, 140, 150), "labio_escuro": (176, 84, 100), "oculos": (44, 38, 56),
        "roupa": (78, 74, 96), "roupa_sombra": (56, 52, 72), "roupa_luz": (108, 104, 128),
        "roupa_linha": (30, 28, 42), "cordao": (240, 240, 246), "fone": (40, 40, 54),
        "jeans": (70, 96, 150), "jeans_sombra": (50, 72, 120),
    }
    rosto = [(100, 58, 21.5, 25), (100, 69, 19, 18), (100, 80, 9, 9.5)]
    olhos_x = (89, 111)
    olho_y = 63
    olho_rx = 8
    abertura = 7
    sobr_y = 49
    sobr_grossura = 2
    sobr_meia = 5
    boca_y = 80
    boca_meia = 3
    gota_pos = (126, 42)
    veia_pos = (120, 36)
    ginga = -5
    ginga_ini = 140
    emocoes = {
        "neutra": {"sobr": "neutra", "olho": {"palpebra": 1}, "boca": "seria"},
        "convencida": {"sobr": ("alta", "brava"), "olho": {"palpebra": 2}, "boca": "smirk"},
        "irritada": {"sobr": "brava", "olho": {"abertura": 4}, "boca": "brava_fechada", "extras": ["veia"]},
        "empolgada": {"sobr": "alta", "olho": {"estrela": True}, "boca": "sorriso_aberto", "extras": ["estrelinhas"]},
        "insegura": {"sobr": "triste", "olho": {"abertura": 4, "desvio": -2, "desvio_y": 1}, "boca": "bico",
                     "extras": ["gota"]},
        "corada": {"sobr": "triste", "olho": {"abertura": 4, "desvio": 2}, "boca": "ondinha",
                   "extras": ["rubor_hachura"]},
    }
    FRANJA = [(74, 80), (75, 64), (78, 54), (81, 62), (84, 50), (89, 58), (93, 47), (99, 54), (104, 44),
              (110, 50), (115, 43), (121, 50), (125, 58), (126, 76)]

    def atras(self, s):
        capuz = mascara_poligonos(self.pal, [(76, 100), (124, 100), (132, 124), (68, 124)])
        pintar(s, capuz, "roupa_sombra", linha="roupa_linha")
        m = {(x, y) for y in range(36, 100) for x in range(72, 129)
             if dentro_elipse(x + .5, y + .5, CX, 62, 27, 34) and y >= 44 and y <= 90 + (3 - abs((x % 6) - 3))}
        pintar_cabelo(s, m, lado_sombra=118)
        for (x, y) in m:
            if y >= 86 + (3 - abs((x % 6) - 3)):
                s.p(x, y, "ciano_sombra")

    def pescoco(self, s):
        m = mascara_poligonos(self.pal, [(93, 80), (107, 80), (108, 110), (92, 110)])
        pintar(s, m, "pele", "pele_sombra")

    def corpo(self, s):
        P = self
        tronco = tronco_poligono([(104, 8), (107, 15), (110, 27), (114, 36), (120, 40), (132, 39), (152, 39),
                                  (180, 38), (206, 37), (236, 36), (320, 34)])
        calca_duas_pernas(s, P, 226, 266, 33, 32, "jeans", "jeans_sombra")
        moletom = mascara_poligonos(P.pal, tronco)
        moletom = {(x, y) for (x, y) in moletom if y <= 232}
        pintar(s, moletom, "roupa", "roupa_sombra", desloc=(5, 1), linha="roupa_linha")
        s.hline(66, 134, 228, "roupa_sombra")
        gola = mascara(P.pal, lambda t: t.elipse(100, 110, 11, 5, "pele"))
        pintar(s, gola, "roupa_sombra", linha="roupa_linha")
        s.linha([(95, 114), (93, 140)], "cordao")
        s.linha([(105, 114), (107, 140)], "cordao")
        s.retangulo(92, 140, 94, 142, "cordao")
        s.retangulo(106, 140, 108, 142, "cordao")
        s.retangulo(92, 160, 108, 166, "ciano")  # estampa: controlezinho em pixel
        s.retangulo(90, 162, 110, 168, "ciano")
        s.hline(94, 97, 164, "roupa")
        s.p(95, 163, "roupa")
        s.p(95, 165, "roupa")
        s.p(105, 163, "roupa")
        s.p(107, 165, "roupa")
        s.hline(92, 108, 160, "ciano_luz")
        # braços nas mangas compridas, mãos escondidas no bolso canguru
        cores = ("roupa", "roupa_sombra", "roupa_linha")
        bolso = mascara_poligonos(P.pal, [(78, 196), (122, 196), (128, 222), (72, 222)])
        pintar(s, bolso, "roupa", "roupa_sombra", desloc=(4, 1), linha="roupa_linha")
        s.linha([(80, 198), (76, 220)], "roupa_sombra")
        s.linha([(120, 198), (124, 220)], "roupa_sombra")
        braco(s, P, (70, 122), (44, 158), (64, 192), 16, 14, "longa", cores)
        mao(s, P, (64, 192), (73, 197), larg=5.5, comp=9, polegar=-1)

    def acessorios(self, s):
        s.linha([(84, 108), (92, 114), (108, 114), (116, 108)], "fone", 3)  # fone no pescoço
        for cx in (82, 118):
            m = mascara(self.pal, lambda t, cx=cx: t.elipse(cx, 112, 6, 7, "pele"))
            pintar(s, m, "fone", linha="linha")
            s.elipse(cx, 112, 3, 4, "ciano")
            s.p(cx - 2, 109, "ciano_luz")

    def detalhes_rosto(self, s):
        s.p(101, 73, "pele_sombra")
        s.p(100, 74, "pele_sombra")
        s.p(99, 72, "pele_luz")
        s.hline(83, 85, 69, "pele_luz")
        for cx in (83, 117):
            s.hline(cx - 2, cx + 2, 75, "rubor_luz")

    def cabelo_frente(self, s):
        mask = {(x, y) for y in range(28, 92) for x in range(72, 129)
                if dentro_elipse(x + .5, y + .5, CX, 57, 25, 27) and y <= interpola(self.FRANJA, x, 92)}
        for pts in ([(74, 52), (81, 52), (81, 76), (78, 90), (76, 86), (74, 92), (72, 72)],
                    [(126, 52), (119, 52), (119, 76), (122, 90), (124, 86), (126, 92), (128, 72)]):
            mask |= mascara_poligonos(self.pal, pts)
        pintar_cabelo(s, mask, (80, 122, 37, .010),
                      [(81, 60, 82, 52), (89, 56, 90, 47), (99, 52, 100, 44), (110, 48, 110, 41), (121, 48, 119, 41)],
                      lado_sombra=119)
        for (x, y) in mask:
            if y > 84:
                s.p(x, y, "ciano" if x < CX else "ciano_sombra")
            elif 113 <= x <= 115 and y >= 44:
                s.p(x, y, "ciano")
        s.linha([(99, 32), (100, 27), (102, 23), (105, 21), (108, 22)], "cabelo", 2)  # antena (ahoge)
        return mask

    def frente(self, s, r):
        # braço levantado: ajeitando os óculos pela haste (gesto de nerd)
        cores = ("roupa", "roupa_sombra", "roupa_linha")
        braco(s, self, (130, 122), (152, 150), (132, 86), 16, 14, "longa", cores)
        m = mascara(self.pal, lambda t: (t.elipse(130, 80, 5, 6, "pele"),
                                         t.capsula((128, 75), (122, 63), 3, "pele")))
        pintar(s, m, "pele", "pele_sombra", desloc=(1, 1), linha="pele_linha")
        s.linha([(131, 79), (135, 81)], "pele_linha")

    def sobre_olhos(self, s, r):
        y0, y1 = self.olho_y - 9, self.olho_y + 9
        for cx in self.olhos_x:
            s.hline(cx - 9, cx + 9, y0, "oculos")
            s.hline(cx - 9, cx + 9, y1, "oculos")
            for y in range(y0 + 1, y1):
                s.p(cx - 10, y, "oculos")
                s.p(cx + 10, y, "oculos")
            s.p(cx - 5, y0 + 2, "brilho")
            s.p(cx - 4, y0 + 1, "brilho")
        s.hline(98, 102, self.olho_y - 2, "oculos")
        s.linha([(80, self.olho_y - 4), (76, self.olho_y - 5)], "oculos")
        s.linha([(120, self.olho_y - 4), (124, self.olho_y - 5)], "oculos")

    def chibi(self, s):
        s.elipse(16, 18, 12, 12, "cabelo")
        s.elipse(16, 20, 9, 9, "pele")
        s.poli([(6, 18), (8, 9), (16, 6), (24, 9), (26, 14), (20, 12), (14, 15), (9, 13)], "cabelo")
        s.hline(6, 9, 27, "ciano")
        s.hline(23, 26, 27, "ciano")
        s.linha([(16, 7), (17, 2), (20, 1)], "cabelo")
        for cx in (12, 21):
            s.hline(cx - 3, cx + 3, 17, "oculos")
            s.hline(cx - 3, cx + 3, 23, "oculos")
            s.p(cx - 3, 20, "oculos")
            s.p(cx + 3, 20, "oculos")
        chibi_olhos(s, (12, 21), 20)
        s.hline(15, 17, 26, "labio_escuro")
        s.poli([(9, 29), (23, 29), (22, 31), (10, 31)], "roupa")


# ============================================================== EDILAINE ===

class Edilaine(Personagem):
    id = "edilaine"
    estilo = "f"
    paleta = {
        "pele_luz": (226, 172, 132), "pele": (198, 136, 98), "pele_sombra": (170, 108, 76),
        "pele_sombra2": (140, 86, 60), "pele_linha": (100, 58, 46),
        "cabelo": (62, 38, 32), "cabelo_sombra": (40, 24, 22), "cabelo_luz": (112, 68, 48),
        "cabelo_brilho": (172, 108, 72), "sobrancelha": (44, 28, 24),
        "iris_escura": (48, 28, 20), "iris": (94, 58, 36), "iris_clara": (146, 96, 60),
        "labio": (212, 84, 78), "labio_escuro": (150, 48, 50),
        "ouro": (238, 192, 82), "ouro_sombra": (190, 140, 52),
        "petala": (252, 206, 62), "petala_sombra": (222, 160, 40), "miolo": (112, 70, 40),
        "caule": (96, 160, 80), "caule_sombra": (66, 120, 60), "vaso": (204, 112, 70), "vaso_sombra": (162, 80, 50),
        "roupa": (246, 142, 82), "roupa_sombra": (212, 106, 60), "roupa_linha": (150, 70, 40),
        "florzinha": (255, 240, 220), "jeans": (88, 122, 176), "jeans_sombra": (64, 94, 144),
        "jeans_linha": (44, 66, 110), "costura": (236, 204, 124), "saia": (110, 60, 90), "saia_sombra": (84, 44, 70),
        "tesoura": (224, 72, 62), "metal": (196, 202, 212),
    }
    rosto = [(100, 40, 23, 27), (100, 53, 22, 20), (100, 63, 12.5, 11)]
    olhos_x = (88, 112)
    olho_y = 45
    olho_rx = 7
    abertura = 5
    sobr_y = 33
    sobr_grossura = 2
    sobr_meia = 6
    boca_y = 64
    boca_meia = 4
    gota_pos = (138, 22)
    veia_pos = (128, 14)
    ginga = -4
    emocoes = {
        "neutra": {"sobr": "neutra", "olho": {}, "boca": "sorriso"},
        "sorriso": {"sobr": "suave", "olho": "feliz", "boca": "sorriso_aberto", "extras": ["rubor"]},
        "gargalhada": {"sobr": "alta", "olho": "feliz", "boca": "gargalhada", "extras": ["rubor"]},
        "saudosa": {"sobr": "triste", "olho": {"palpebra": 2, "desvio_y": 1}, "boca": "sorriso_triste"},
        "emocionada": {"sobr": "triste", "olho": {"marejado": True}, "boca": "tremido",
                       "extras": ["lagrima_canto", "rubor"]},
        "brava": {"sobr": "brava", "olho": {"abertura": 4}, "boca": "brava", "extras": ["veia"]},
    }
    FRANJA = [(72, 58), (74, 44), (78, 34), (84, 28), (92, 25), (99, 24), (100, 28), (101, 24), (108, 25),
              (116, 28), (122, 34), (126, 44), (128, 58)]

    def atras(self, s):
        cachos = [(100 + 33 * math.cos(math.radians(a)), 52 + 42 * math.sin(math.radians(a))) for a in range(0, 360, 24)]
        m = set()
        for y in range(4, 104):
            for x in range(58, 143):
                if (dentro_elipse(x + .5, y + .5, CX, 50, 33, 44) or any(
                        dentro_elipse(x + .5, y + .5, cx, cy, 7, 7) for cx, cy in cachos)) and y <= 100:
                    m.add((x, y))
        pintar_cabelo(s, m, lado_sombra=126)
        for j, y in enumerate(range(12, 100, 10)):
            for x in range(62 + (j % 2) * 5, 140, 11):
                if (x, y) in m:
                    for a in range(20, 170, 25):
                        s.p(x + int(round(3 * math.cos(math.radians(a)))), y + int(round(3 * math.sin(math.radians(a)))),
                            "cabelo_sombra")
                    s.p(x - 1, y - 2, "cabelo_luz")

    def pescoco(self, s):
        m = mascara_poligonos(self.pal, [(91, 62), (109, 62), (110, 94), (90, 94)])
        pintar(s, m, "pele", "pele_sombra")

    def corpo(self, s):
        P = self
        tronco = tronco_poligono([(88, 9), (91, 13), (94, 23), (98, 32), (103, 35), (110, 35), (122, 33),
                                  (136, 33), (166, 28), (188, 33), (210, 38), (250, 38), (320, 35)])
        pernas(s, P, 262, afast=10, larg=15, livre=1)
        saia = mascara_poligonos(P.pal, [(70, 176), (130, 176), (138, 226), (146, 274), (54, 274), (62, 226)])
        pintar(s, saia, "saia", "saia_sombra", linha="linha")
        for k in (-4, -2, 2, 4):  # dobras da saia rodada
            s.linha([(CX + k * 6, 180), (CX + k * 11, 272)], "saia_sombra")
        blusa = mascara_poligonos(P.pal, tronco)
        blusa = {(x, y) for (x, y) in blusa if y <= 180}
        pintar(s, blusa, "roupa", "roupa_sombra", desloc=(4, 1), linha="roupa_linha")
        for j, y in enumerate(range(100, 180, 7)):
            for x in range(64 + (j % 2) * 4, 138, 8):
                if (x, y) in blusa and (x + 1, y + 1) in blusa:
                    s.p(x, y, "florzinha")
                    s.p(x + 1, y, "florzinha")
                    s.p(x, y + 1, "florzinha")
        decote = mascara_poligonos(P.pal, [(91, 92), (109, 92), (100, 108)])
        pintar(s, decote, "pele", "pele_sombra")
        s.linha([(92, 94), (100, 101), (108, 94)], "ouro")
        s.p(100, 102, "ouro")
        avental = mascara_poligonos(P.pal, [(84, 122), (116, 122), (118, 176), (82, 176)],
                                    [(78, 176), (122, 176), (128, 226), (130, 266), (70, 266), (72, 226)])
        pintar(s, avental, "jeans", "jeans_sombra", desloc=(4, 1), linha="jeans_linha")
        for x in range(85, 116, 2):
            s.p(x, 124, "costura")
        for y in range(124, 264, 2):
            s.p(CX - 14 - (y - 124) * 4 // 140, y, "costura")
            s.p(CX + 14 + (y - 124) * 4 // 140, y, "costura")
        s.linha([(85, 122), (80, 96)], "jeans_linha", 3)
        s.linha([(115, 122), (120, 96)], "jeans_linha", 3)
        s.linha([(85, 122), (80, 97)], "jeans", 1)
        s.linha([(115, 122), (120, 97)], "jeans", 1)
        bolso = mascara_poligonos(P.pal, [(106, 212), (128, 212), (130, 236), (106, 236)])
        s.linha([(114, 214), (120, 200)], "metal", 2)  # tesoura de poda no bolso
        s.elipse(121, 198, 2, 2, None, "tesoura")
        s.elipse(125, 200, 2, 2, None, "tesoura")
        pintar(s, bolso, "jeans", "jeans_sombra", linha="jeans_linha")
        # braços abertos: "vem cá, meu amor!" (ela distribui abraço)
        cores = ("roupa", "roupa_sombra", "roupa_linha")
        girassolzinho(s, P, 111, 134, 4)
        braco(s, P, (68, 104), (46, 136), (28, 154), 13, 11, "curta", cores)
        braco(s, P, (132, 104), (154, 136), (172, 154), 13, 11, "curta", cores)
        mao_aberta(s, P, (28, 154), (14, 147))
        mao_aberta(s, P, (172, 154), (186, 147))

    def orelhas(self, s):
        for ox, lado in ((77, -1), (123, 1)):
            s.elipse(ox, 50, 3, 5, "pele" if lado < 0 else "pele_sombra")
            s.elipse(ox - lado, 51, 1, 3, "pele_sombra2")

    def detalhes_rosto(self, s):
        s.linha([(102, 51), (103, 56)], "pele_sombra")
        s.hline(98, 103, 58, "pele_sombra")
        s.p(100, 55, "pele_luz")
        s.hline(82, 84, 51, "pele_luz")
        for cx in (82, 118):
            s.hline(cx - 2, cx + 2, 56, "rubor")
        s.p(93, 63, "pele_sombra")
        s.p(107, 63, "pele_sombra")

    def cabelo_frente(self, s):
        mask = {(x, y) for y in range(10, 60) for x in range(70, 131)
                if dentro_elipse(x + .5, y + .5, CX, 38, 27, 28) and y <= interpola(self.FRANJA, x, 60)}
        pintar_cabelo(s, mask, (78, 124, 20, .012), [(100, 26, 100, 16)], lado_sombra=124)
        return mask

    def acessorios(self, s):
        cx, cy = 79, 28  # girassol no cabelo (igual ao Solzinho que ela dá de presente)
        for a in range(0, 360, 45):
            s.elipse(cx + 4 * math.cos(math.radians(a)), cy + 4 * math.sin(math.radians(a)), 2, 2,
                     "petala" if a < 180 else "petala_sombra")
        s.elipse(cx, cy, 2, 2, "miolo")
        for ox in (77, 123):  # argolas douradas
            s.elipse(ox, 59, 3, 4, None, "ouro")

    def chibi(self, s):
        for cx, cy in ((6, 14), (8, 7), (16, 4), (24, 7), (26, 14), (5, 22), (27, 22)):
            s.elipse(cx, cy, 6, 6, "cabelo")
        s.elipse(16, 18, 10, 10, "pele")
        s.poli([(6, 17), (8, 9), (15, 7), (16, 10), (17, 7), (24, 9), (26, 17), (22, 12), (16, 12), (10, 12)], "cabelo")
        s.elipse(7, 10, 3, 3, "petala")
        s.p(7, 10, "miolo")
        chibi_olhos(s, (12, 20), 18)
        s.hline(13, 19, 24, "labio_escuro")
        s.p(12, 23, "labio_escuro")
        s.p(20, 23, "labio_escuro")
        s.poli([(9, 29), (23, 29), (21, 31), (11, 31)], "jeans")


# ================================================================ chibis ===

def chibi_olhos(s, xs, y, pequeno=False):
    for ex in xs:
        if pequeno:
            s.hline(ex - 1, ex + 1, y, "cilio")
            continue
        s.hline(ex - 1, ex + 1, y - 1, "cilio")
        s.p(ex - 1, y, "iris")
        s.p(ex, y, "pupila")
        s.p(ex + 1, y, "iris")
        s.p(ex - 1, y + 1, "iris_clara")
        s.p(ex, y + 1, "iris")
        s.p(ex - 1, y, "brilho")


def gerar_chibi(P):
    s = Sprite(P.pal, 32, 32)
    P.chibi(s)
    novo = s.copia()
    for y in range(32):
        for x in range(32):
            if not s.opaco(x, y) and any(s.opaco(x + a, y + b) for a, b in N4):
                novo.p(x, y, "linha")
    return novo.img


PERSONAGENS = [Mel, Cida, Geraldo, Stef, Edilaine]


def main():
    args = sys.argv[1:]
    previa = None
    if "--previa" in args:
        i = args.index("--previa")
        previa = args[i + 1]
        args = args[:i] + args[i + 2:]
    raiz = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    folhas = []
    for classe in PERSONAGENS:
        if args and classe.id not in args:
            continue
        P = classe()
        destino = os.path.join(raiz, "assets", "personagens", P.id)
        os.makedirs(destino, exist_ok=True)
        for velho in os.listdir(destino):
            if velho.endswith(".png"):
                os.remove(os.path.join(destino, velho))
        b = P.base()
        imagens = []
        for emocao in P.emocoes:
            img = P.expressao(b, emocao).img
            img.save(os.path.join(destino, f"{P.id}_{emocao}.png"))
            imagens.append((emocao, img))
        ch = gerar_chibi(P)
        ch.save(os.path.join(destino, f"{P.id}_chibi.png"))
        print(f"{P.id}: {len(imagens)} expressões + chibi")
        if previa:
            os.makedirs(previa, exist_ok=True)
            rostos = Image.new("RGBA", (6 * 70, 70), (255, 244, 224, 255))
            topo = 14 if P.id != "stef" else 32
            for i, (emocao, img) in enumerate(imagens):
                rostos.alpha_composite(img.crop((65, topo, 135, topo + 70)), (i * 70, 0))
            rostos.resize((rostos.width * 3, rostos.height * 3), Image.NEAREST).save(
                os.path.join(previa, f"rostos_{P.id}.png"))
            folhas.append(imagens[0][1])
    if previa and folhas:
        # "palco": todos lado a lado sobre um fundo, como no jogo (640x360 ampliado 2x)
        palco = Image.new("RGBA", (len(folhas) * 130 + 70, 360), (255, 236, 214, 255))
        for i, img in enumerate(folhas):
            palco.alpha_composite(img, (i * 130, 40))
        caixa = Image.new("RGBA", (palco.width - 32, 90), (255, 244, 224, 235))
        palco.alpha_composite(caixa, (16, 262))
        palco.resize((palco.width * 2, palco.height * 2), Image.NEAREST).save(os.path.join(previa, "elenco_palco.png"))
        inteiro = Image.new("RGBA", (len(folhas) * 205, 325), (255, 236, 214, 255))
        for i, img in enumerate(folhas):
            inteiro.alpha_composite(img, (i * 205, 2))
        inteiro.resize((inteiro.width * 2, inteiro.height * 2), Image.NEAREST).save(os.path.join(previa, "elenco_inteiro.png"))


if __name__ == "__main__":
    main()
