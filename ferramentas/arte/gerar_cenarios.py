#!/usr/bin/env python3
"""Gera os cenários (fundos 640x360) em pixel art: assets/fundos/<local>_<hora>.png

Uso (na raiz do projeto):
    python3 ferramentas/arte/gerar_cenarios.py [--previa PASTA] [local ...]

Cada lugar é desenhado por uma função que recebe a hora (manha, tarde, noite, madrugada): a vista
das janelas e as lâmpadas mudam com a hora, e depois um filtro de luz pinta o resto (tarde
alaranjada, noite azulada com poças de luz das lâmpadas). Sem anti-serrilhado: os degradês e as
luzes usam pontilhado ordenado (Bayer), como em pixel art feita à mão.
Lembrete de composição: a caixa de texto cobre y >= 262 e os personagens ocupam o meio da tela,
então o que importa fica em cima e nas laterais.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

W, H = 640, 360
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DESTINO = os.path.join(RAIZ, "assets", "fundos")
FONTE8 = os.path.join(RAIZ, "assets", "fontes", "PixelOperator8.ttf")
FONTE16 = os.path.join(RAIZ, "assets", "fontes", "PixelOperator-Bold.ttf")

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0 + 1 / 32


def cor(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mistura(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


# ======================================================================= tela

class Cena:
    def __init__(self, hora):
        self.hora = hora
        self.noite = hora in ("noite", "madrugada")
        self.img = Image.new("RGB", (W, H), (0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.d.fontmode = "1"
        self.lampadas = []   # (x, y, raio, cor, força): acesas à noite
        self.feixes = []     # polígonos de luz do sol entrando (dia)
        self.vidros = []     # caixas de janela (à noite ficam escuras; o resto escurece menos)

    # ---------------------------------------------------------------- básicos
    def ret(self, x0, y0, x1, y1, c):
        if x1 >= x0 and y1 >= y0:
            self.d.rectangle([x0, y0, x1, y1], fill=c)

    def borda(self, x0, y0, x1, y1, c):
        self.d.rectangle([x0, y0, x1, y1], outline=c)

    def linha(self, pts, c, larg=1):
        self.d.line(pts, fill=c, width=larg)

    def px(self, x, y, c):
        if 0 <= x < W and 0 <= y < H:
            self.img.putpixel((int(x), int(y)), c)

    def poli(self, pts, c):
        self.d.polygon(pts, fill=c)

    def elipse(self, x0, y0, x1, y1, c, contorno=None):
        self.d.ellipse([x0, y0, x1, y1], fill=c, outline=contorno)

    def degrade(self, x0, y0, x1, y1, cores, vertical=True):
        """Degradê pontilhado entre várias cores (sem criar cores novas)."""
        n = len(cores) - 1
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                t = ((y - y0) / max(1, y1 - y0)) if vertical else ((x - x0) / max(1, x1 - x0))
                t *= n
                i = min(n - 1, int(t))
                f = t - i
                c = cores[i + 1] if f > BAYER[y % 4, x % 4] else cores[i]
                self.img.putpixel((x, y), c)

    def texto(self, x, y, s, c, grande=False, centro=False):
        f = ImageFont.truetype(FONTE16 if grande else FONTE8, 16 if grande else 8)
        if centro:
            w = self.d.textlength(s, font=f)
            x = int(x - w / 2)
        self.d.text((x, y), s, fill=c, font=f)

    # ---------------------------------------------------------------- materiais
    def madeira(self, x0, y0, x1, y1, base, escura, clara, tabua=12, horizontal=False, semente=1):
        """Tábuas com veio e frestas."""
        rnd = random.Random(semente)
        self.ret(x0, y0, x1, y1, base)
        if horizontal:
            for y in range(y0, y1 + 1, tabua):
                self.linha([(x0, y), (x1, y)], escura)
                for _ in range(max(1, (x1 - x0) // 40)):
                    vx = rnd.randint(x0, x1)
                    vy = y + rnd.randint(2, max(2, tabua - 3))
                    if vy < y1:
                        self.linha([(vx, vy), (min(x1, vx + rnd.randint(6, 18)), vy)], clara)
        else:
            for x in range(x0, x1 + 1, tabua):
                self.linha([(x, y0), (x, y1)], escura)
                self.linha([(x + 1, y0), (x + 1, y1)], clara)
                for _ in range(max(1, (y1 - y0) // 30)):
                    vx = x + rnd.randint(3, max(3, tabua - 3))
                    vy = rnd.randint(y0, y1)
                    if vx < x1:
                        self.linha([(vx, vy), (vx, min(y1, vy + rnd.randint(5, 14)))], escura)

    def listras(self, x0, y0, x1, y1, base, listra, passo=16, larg=2):
        self.ret(x0, y0, x1, y1, base)
        for x in range(x0 + passo // 2, x1 + 1, passo):
            self.ret(x, y0, x + larg - 1, y1, listra)

    def xadrez(self, x0, y0, x1, y1, c1, c2, tam=16):
        for y in range(y0, y1 + 1, tam):
            for x in range(x0, x1 + 1, tam):
                c = c1 if ((x - x0) // tam + (y - y0) // tam) % 2 == 0 else c2
                self.ret(x, y, min(x1, x + tam - 1), min(y1, y + tam - 1), c)

    def tijolos(self, x0, y0, x1, y1, base, junta, escuro, alt=8, larg=20, semente=3):
        rnd = random.Random(semente)
        self.ret(x0, y0, x1, y1, junta)
        for i, y in enumerate(range(y0, y1 + 1, alt)):
            off = (larg // 2) if i % 2 else 0
            for x in range(x0 - off, x1 + 1, larg):
                c = base if rnd.random() > 0.25 else escuro
                self.ret(max(x0, x + 1), y + 1, min(x1, x + larg - 1), min(y1, y + alt - 1), c)

    def sombrear(self, x0, y0, x1, y1, forca=0.25, de_cima=True, tom=(40, 20, 30)):
        """Escurece em degradê pontilhado (canto de parede, embaixo de móvel)."""
        x0, y0, x1, y1 = max(0, x0), max(0, y0), min(W - 1, x1), min(H - 1, y1)
        for y in range(y0, y1 + 1):
            t = (y - y0) / max(1, y1 - y0)
            f = forca * ((1 - t) if de_cima else t)
            for x in range(x0, x1 + 1):
                k = f * (1.0 if BAYER[y % 4, x % 4] < 0.5 else 0.6)
                r, g, b = self.img.getpixel((x, y))
                self.img.putpixel((x, y), (int(r + (tom[0] - r) * k), int(g + (tom[1] - g) * k), int(b + (tom[2] - b) * k)))

    def quadro_giz(self, x0, y0, x1, y1, linhas):
        self.ret(x0 - 4, y0 - 4, x1 + 4, y1 + 4, cor("8a5634"))
        self.borda(x0 - 4, y0 - 4, x1 + 4, y1 + 4, cor("5a3a28"))
        self.ret(x0, y0, x1, y1, cor("2f3b34"))
        rnd = random.Random(x0 + y0)
        for _ in range((x1 - x0) * (y1 - y0) // 60):  # pó de giz
            self.px(rnd.randint(x0, x1), rnd.randint(y0, y1), cor("3f4c44"))
        y = y0 + 4
        for texto, c in linhas:
            self.texto(x0 + 5, y, texto, c)
            y += 10

    # ---------------------------------------------------------------- objetos
    def janela(self, x0, y0, x1, y1, vista, moldura=cor("f4efe6"), sombra=cor("bfb3a3"), divisoes=(2, 2)):
        """Janela: a vista é desenhada por uma função (x0, y0, x1, y1) e depois a moldura."""
        vista(x0, y0, x1, y1)
        self.vidros.append((x0, y0, x1, y1))
        nx, ny = divisoes
        for i in range(1, nx):
            x = x0 + (x1 - x0) * i // nx
            self.ret(x - 2, y0, x + 2, y1, moldura)
            self.linha([(x + 3, y0), (x + 3, y1)], sombra)
        for j in range(1, ny):
            y = y0 + (y1 - y0) * j // ny
            self.ret(x0, y - 2, x1, y + 2, moldura)
            self.linha([(x0, y + 3), (x1, y + 3)], sombra)
        self.ret(x0 - 6, y0 - 6, x1 + 6, y0 - 1, moldura)
        self.ret(x0 - 6, y0, x0 - 1, y1, moldura)
        self.ret(x1 + 1, y0, x1 + 6, y1, moldura)
        self.ret(x0 - 10, y1 + 1, x1 + 10, y1 + 6, moldura)   # peitoril
        self.ret(x0 - 10, y1 + 7, x1 + 10, y1 + 8, sombra)
        self.linha([(x0, y0), (x0, y1)], sombra)
        self.linha([(x0, y0), (x1, y0)], sombra)
        if not self.noite:  # reflexo no vidro
            for k in range(0, 18):
                self.px(x0 + 6 + k, y0 + 20 - k, cor("ffffff"))
                self.px(x0 + 10 + k, y0 + 20 - k, cor("ffffff"))

    def ceu(self, x0, y0, x1, y1, cores_extra=None):
        h = self.hora
        cores = {
            "manha": [cor("7fc4ef"), cor("a9d8f4"), cor("dff1fa")],
            "tarde": [cor("e88a5b"), cor("f4b27a"), cor("fbe0a8")],
            "noite": [cor("141a3a"), cor("1f2a55"), cor("2f3b6e")],
            "madrugada": [cor("0b0f24"), cor("141a3a"), cor("1f2a55")],
        }[h]
        self.degrade(x0, y0, x1, y1, cores)
        rnd = random.Random(x0 * 7 + y0)
        if self.noite:
            for _ in range((x1 - x0) * (y1 - y0) // 400):
                self.px(rnd.randint(x0, x1), rnd.randint(y0, y1), cor("fff6d0"))
        else:
            nuvem = cor("ffffff") if h == "manha" else cor("ffe6c4")
            for _ in range(max(1, (x1 - x0) // 120)):
                cx, cy = rnd.randint(x0 + 10, x1 - 10), rnd.randint(y0 + 6, y0 + max(8, (y1 - y0) // 3))
                for k in range(3):
                    self.elipse(cx - 14 + k * 9, cy - 4 - (k % 2) * 3, cx + k * 9, cy + 4, nuvem)

    def pao_frances(self, x, y):
        self.elipse(x, y, x + 13, y + 7, cor("c47b3e"), cor("7a4320"))
        self.linha([(x + 4, y + 2), (x + 9, y + 2)], cor("f2cf95"))
        self.linha([(x + 5, y + 4), (x + 8, y + 4)], cor("e8b878"))

    def baguete(self, x, y, comp=34, deitada=True):
        if deitada:
            self.elipse(x, y, x + comp, y + 6, cor("c98a4b"), cor("7a4a26"))
            for k in range(4, comp - 4, 7):
                self.linha([(x + k, y + 2), (x + k + 4, y + 1)], cor("f3d29a"))
        else:
            self.elipse(x, y, x + 6, y + comp, cor("c98a4b"), cor("7a4a26"))
            for k in range(4, comp - 4, 7):
                self.linha([(x + 2, y + k), (x + 1, y + k + 4)], cor("f3d29a"))

    def pao_forma(self, x, y):
        self.ret(x, y + 4, x + 17, y + 13, cor("c98a4b"))
        self.elipse(x, y, x + 17, y + 9, cor("b8743c"))
        self.borda(x, y + 4, x + 17, y + 13, cor("7a4a26"))
        self.linha([(x + 3, y + 3), (x + 13, y + 3)], cor("e8b878"))

    def sonho(self, x, y):
        self.elipse(x, y, x + 11, y + 8, cor("e3a85c"), cor("8a5a2a"))
        self.elipse(x + 2, y + 1, x + 9, y + 4, cor("fff6ea"))
        self.px(x + 5, y + 5, cor("e8506e"))
        self.px(x + 6, y + 5, cor("e8506e"))

    def cupcake(self, x, y, cobertura=cor("f08aa8")):
        self.poli([(x + 1, y + 6), (x + 10, y + 6), (x + 9, y + 12), (x + 2, y + 12)], cor("d96f8f"))
        for k in range(2, 10, 2):
            self.linha([(x + k, y + 7), (x + k, y + 11)], cor("b8506e"))
        self.elipse(x, y, x + 11, y + 8, cobertura, cor("9c3f5a"))
        self.px(x + 5, y - 1, cor("e8323f"))
        self.px(x + 3, y + 2, cor("ffffff"))

    def fatia_bolo(self, x, y):
        self.poli([(x, y + 4), (x + 14, y), (x + 14, y + 10), (x, y + 12)], cor("f2d3a2"))
        self.linha([(x, y + 7), (x + 14, y + 5)], cor("c0507a"))
        self.poli([(x, y + 4), (x + 14, y), (x + 14, y + 2), (x, y + 6)], cor("fff7f0"))
        self.linha([(x, y + 12), (x + 14, y + 10)], cor("9c6a3a"))

    def pao_de_queijo(self, x, y):
        self.elipse(x, y, x + 8, y + 7, cor("f2c46a"), cor("a87a2a"))
        self.px(x + 2, y + 2, cor("fff0b8"))
        self.px(x + 3, y + 2, cor("fff0b8"))

    def brigadeiros(self, x, y, n=4):
        for k in range(n):
            self.elipse(x + k * 7, y, x + k * 7 + 6, y + 6, cor("4a2a1a"), cor("2a160c"))
            self.px(x + k * 7 + 2, y + 1, cor("8a5a3a"))

    def cesta(self, x, y, w):
        self.poli([(x, y), (x + w, y), (x + w - 4, y + 12), (x + 4, y + 12)], cor("b98a4e"))
        for k in range(x + 3, x + w - 2, 4):
            self.linha([(k, y + 1), (k - 1, y + 11)], cor("8a5f2c"))
        self.linha([(x, y), (x + w, y)], cor("e0b878"))
        self.linha([(x + 4, y + 12), (x + w - 4, y + 12)], cor("6b4520"))

    def prateleira(self, x0, x1, y):
        self.ret(x0, y, x1, y + 4, cor("8a5634"))
        self.linha([(x0, y), (x1, y)], cor("c48a5c"))
        self.ret(x0, y + 5, x1, y + 6, cor("6b3f26"))
        for bx in (x0 + 8, x1 - 12):
            self.poli([(bx, y + 5), (bx + 4, y + 5), (bx + 4, y + 13)], cor("5a3a28"))
        # sombra na parede embaixo
        for x in range(x0, x1 + 1):
            for yy in range(y + 7, y + 10):
                if (x + yy) % 2 == 0:
                    r, g, b = self.img.getpixel((x, yy))
                    self.px(x, yy, (int(r * 0.88), int(g * 0.86), int(b * 0.86)))

    def luminaria(self, x, y_fio, y):
        self.linha([(x, y_fio), (x, y - 1)], cor("3a2a22"))
        self.poli([(x - 12, y + 10), (x - 5, y), (x + 5, y), (x + 12, y + 10)], cor("c47a3a"))
        self.linha([(x - 12, y + 10), (x + 12, y + 10)], cor("8a4f22"))
        self.linha([(x - 4, y + 1), (x - 9, y + 9)], cor("e8a060"))
        self.elipse(x - 4, y + 9, x + 4, y + 14, cor("fff3c4") if self.noite else cor("f4e6c0"))
        self.lampadas.append((x, y + 12, 120, cor("ffcf7a"), 0.55))

    def relogio(self, x, y, r=11):
        self.elipse(x - r - 2, y - r - 2, x + r + 2, y + r + 2, cor("5a3a28"))
        self.elipse(x - r, y - r, x + r, y + r, cor("fffaf0"))
        for k in range(12):
            a = k * math.pi / 6
            self.px(x + int(round(math.cos(a) * (r - 2))), y + int(round(math.sin(a) * (r - 2))), cor("5a3a28"))
        h = {"manha": 7, "tarde": 16, "noite": 20, "madrugada": 4}[self.hora]
        a = (h % 12) / 12 * 2 * math.pi - math.pi / 2
        self.linha([(x, y), (x + int(math.cos(a) * (r - 5)), y + int(math.sin(a) * (r - 5)))], cor("2a1a12"), 2)
        self.linha([(x, y), (x, y - r + 3)], cor("2a1a12"))

    def quadro_foto(self, x0, y0, x1, y1):
        self.ret(x0, y0, x1, y1, cor("c49a5a"))
        self.borda(x0, y0, x1, y1, cor("7a5a2a"))
        self.ret(x0 + 3, y0 + 3, x1 - 3, y1 - 3, cor("d9c3a0"))
        cx = (x0 + x1) // 2
        # duas pessoas na porta da padaria, foto antiga em sépia
        self.ret(x0 + 3, y1 - 12, x1 - 3, y1 - 3, cor("b8a07a"))
        for dx, alt in ((-6, 16), (5, 13)):
            self.elipse(cx + dx - 3, y1 - alt - 9, cx + dx + 3, y1 - alt - 3, cor("6b5640"))
            self.ret(cx + dx - 4, y1 - alt - 3, cx + dx + 4, y1 - 4, cor("8a7458"))
        self.ret(x0 + 3, y0 + 3, x1 - 3, y0 + 6, cor("a68a64"))

    def placa(self, x0, y0, x1, y1, texto, fundo=cor("5a3a28"), letra=cor("fff1d6"), coracao=True):
        self.ret(x0, y0, x1, y1, fundo)
        self.borda(x0, y0, x1, y1, cor("2e1c12"))
        self.linha([(x0 + 1, y0 + 1), (x1 - 1, y0 + 1)], mistura(fundo, cor("ffffff"), 0.25))
        self.texto((x0 + x1) // 2, y0 + (y1 - y0) // 2 - 8, texto, letra, grande=True, centro=True)
        if coracao:
            for cxx in (x0 + 8, x1 - 15):
                self.coracao(cxx, (y0 + y1) // 2 - 3)

    def coracao(self, x, y, c=cor("e8506e")):
        for dy, lin in enumerate([".C.C.", "CCCCC", "CCCCC", ".CCC.", "..C.."]):
            for dx, ch in enumerate(lin):
                if ch == "C":
                    self.px(x + dx, y + dy, c)

    def planta(self, x, y, alt=26):
        self.poli([(x - 8, y), (x + 8, y), (x + 6, y + 12), (x - 6, y + 12)], cor("c2603a"))
        self.linha([(x - 8, y), (x + 8, y)], cor("e08050"))
        rnd = random.Random(x * 3 + y)
        for k in range(9):
            a = -math.pi / 2 + (k - 4) * 0.32
            comp = alt * (0.6 + rnd.random() * 0.4)
            ex, ey = x + math.cos(a) * comp * 0.7, y + math.sin(a) * comp
            self.linha([(x, y), (ex, ey)], cor("3f7a3a"), 2)
            self.elipse(ex - 3, ey - 2, ex + 3, ey + 2, cor("5aa04a"))

    def bandeirinhas(self, x0, x1, y, curva=10, cores=None):
        cores = cores or [cor("e8506e"), cor("f2c14e"), cor("4aa3df"), cor("6dbf5a"), cor("9b6bc2")]
        self.linha([(x0, y), ((x0 + x1) // 2, y + curva), (x1, y)], cor("5a3a28"))
        n = max(2, (x1 - x0) // 14)
        for k in range(n):
            t = (k + 0.5) / n
            bx = x0 + (x1 - x0) * t
            by = y + curva * (1 - (2 * t - 1) ** 2)
            self.poli([(bx - 5, by), (bx + 5, by), (bx, by + 9)], cores[k % len(cores)])

    # ---------------------------------------------------------------- luz
    def finalizar(self):
        """Filtro de luz da hora + lâmpadas (noite) + feixes de sol (dia)."""
        a = np.asarray(self.img).astype(np.float32)
        vid = np.zeros((H, W), bool)
        for x0, y0, x1, y1 in self.vidros:
            vid[y0:y1 + 1, x0:x1 + 1] = True
        if self.hora == "tarde":
            a[~vid] *= np.array([1.03, 0.95, 0.86])
            a[~vid] += np.array([8, 2, 0])
        elif self.noite:
            escuro = np.array([0.58, 0.55, 0.68]) if self.hora == "noite" else np.array([0.40, 0.40, 0.55])
            a[~vid] *= escuro
            yy, xx = np.mgrid[0:H, 0:W]
            limiar = BAYER[yy % 4, xx % 4]
            for x, y, raio, c, forca in self.lampadas:
                d = np.sqrt((xx - x) ** 2 + ((yy - y) * 1.25) ** 2)
                t = np.clip(1 - d / raio, 0, 1)
                nivel = np.floor(t * 4 + limiar) / 4
                a += nivel[:, :, None] * np.array(c) * forca
        if not self.noite and self.feixes:
            sol = Image.new("L", (W, H), 0)
            ds = ImageDraw.Draw(sol)
            for pts in self.feixes:
                ds.polygon(pts, fill=255)
            m = np.asarray(sol) > 0
            yy, xx = np.mgrid[0:H, 0:W]
            pont = ((xx + yy) % 2 == 0)
            luz = np.array([255, 244, 214]) if self.hora == "manha" else np.array([255, 200, 140])
            sel = m & ~vid
            a[sel] = a[sel] * 0.82 + luz * 0.18
            a[sel & pont] = a[sel & pont] * 0.9 + luz * 0.1
        return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


# ======================================================================= lugares

def vitrine(c, y0, y1, semente=5):
    """Balcão-vitrine: tampo, vidro com fundo mais escuro, duas bandejas de doces, base de madeira."""
    c.ret(0, y0, W - 1, y0 + 9, cor("f6efe6"))
    c.linha([(0, y0), (W - 1, y0)], cor("ffffff"))
    c.linha([(0, y0 + 9), (W - 1, y0 + 9)], cor("bfb3a3"))
    topo = y0 + 10
    c.ret(0, topo, W - 1, y1, cor("efe3d4"))                 # fundo da vitrine
    c.sombrear(0, topo, W - 1, topo + 14, 0.35)
    meio = (topo + y1) // 2
    for yb in (meio - 2, y1 - 6):                           # bandejas
        c.ret(0, yb, W - 1, yb + 2, cor("ffffff"))
        c.linha([(0, yb + 3), (W - 1, yb + 3)], cor("d7cabb"))
    for x in range(0, W, 128):                              # colunas de madeira
        c.ret(x, topo, x + 4, y1, cor("8a5634"))
        c.linha([(x + 1, topo), (x + 1, y1)], cor("b07448"))
    rnd = random.Random(semente)
    tipos = ["cupcake", "sonho", "bolo", "brigadeiro", "queijo"]
    for k in range(12):
        x = 10 + k * 52 + (6 if k % 2 else 0)
        t1, t2 = tipos[k % 5], tipos[(k + 2) % 5]
        for tipo, yb in ((t1, meio - 2), (t2, y1 - 6)):
            if tipo == "cupcake":
                for j in range(3):
                    c.cupcake(x + j * 13, yb - 13, [cor("f08aa8"), cor("fff0e6"), cor("c9a0e8")][(j + k) % 3])
            elif tipo == "sonho":
                for j in range(3):
                    c.sonho(x + j * 13, yb - 9)
            elif tipo == "bolo":
                c.fatia_bolo(x + 2, yb - 13)
                c.fatia_bolo(x + 20, yb - 12)
            elif tipo == "brigadeiro":
                c.brigadeiros(x + 2, yb - 7, 5)
            else:
                for j in range(4):
                    c.pao_de_queijo(x + j * 10, yb - 8)
    for k in range(0, W, 46):                               # reflexo no vidro
        c.linha([(k + 6, y1 - 2), (k + 26, topo + 2)], cor("fbfdfd"))
        c.linha([(k + 10, y1 - 2), (k + 30, topo + 2)], cor("f1f7f8"))
    c.ret(0, y1 + 1, W - 1, y1 + 2, cor("6b3f26"))
    c.madeira(0, y1 + 3, W - 1, H - 1, cor("a86b45"), cor("7a4a30"), cor("c48a5c"), tabua=16)


def padaria(hora):
    """Salão da Doce Destino: prateleiras de pão, placa, janela pra rua, quadro de giz, caixa com
    TVzinha, foto antiga e o balcão-vitrine na frente."""
    c = Cena(hora)
    # parede listrada creme-rosa, faixa do teto
    c.listras(0, 0, W - 1, 200, cor("f3d9c4"), cor("ead0b8"), passo=18, larg=3)
    c.ret(0, 0, W - 1, 7, cor("c9a28a"))
    c.linha([(0, 8), (W - 1, 8)], cor("fff0e0"))
    c.linha([(0, 9), (W - 1, 9)], cor("b58f78"))
    c.sombrear(0, 10, W - 1, 30, 0.22)
    # placa e prateleiras de pão (esquerda)
    c.placa(44, 16, 284, 44, "Doce Destino")
    for y in (74, 120, 166):
        c.prateleira(24, 300, y)
    for k in range(5):
        c.cesta(32 + k * 54, 60, 42)
        for j in range(3):
            c.pao_frances(35 + k * 54 + j * 11, 52 + (j % 2) * 3)
    for k in range(6):
        c.pao_forma(30 + k * 45, 103)
        c.sombrear(30 + k * 45, 117, 48 + k * 45, 119, 0.2, False)
    for k in range(4):
        c.baguete(28 + k * 68, 158, 32)
        c.baguete(42 + k * 68, 152, 28)
    # janela pra rua com a vista da hora
    def vista(x0, y0, x1, y1):
        c.ceu(x0, y0, x1, y1)
        c.ret(x0, y0 + 62, x1, y1, cor("d8b4a0"))
        c.tijolos(x0, y0 + 62, x1, y1 - 18, cor("d8b4a0"), cor("c49d88"), cor("cfa892"), alt=7, larg=16)
        for wx in range(x0 + 10, x1 - 20, 40):
            for wy in (y0 + 72, y0 + 104):
                acesa = c.noite and (wx // 40 + wy) % 3 != 0
                c.ret(wx, wy, wx + 20, wy + 20, cor("ffd98a") if acesa else cor("7a8fa6"))
                c.borda(wx - 1, wy - 1, wx + 21, wy + 21, cor("8f6f5c"))
                c.linha([(wx + 10, wy), (wx + 10, wy + 20)], cor("8f6f5c"))
        c.ret(x0, y0 + 58, x1, y0 + 62, cor("b08a74"))
        for k, tx in enumerate(range(x0, x1, 12)):
            c.ret(tx, y1 - 18, tx + 11, y1 - 10, cor("6dbf5a") if k % 2 else cor("f6f3e8"))
        c.ret(x0, y1 - 10, x1, y1, cor("9aa0a6"))
        c.linha([(x0, y1 - 10), (x1, y1 - 10)], cor("c4c9cd"))
    c.janela(354, 34, 512, 168, vista, divisoes=(2, 2))
    if not c.noite:
        c.feixes.append([(354, 174), (512, 174), (440, 252), (282, 252)])
    # quadro de giz com o cardápio (entre a janela e o caixa)
    c.quadro_giz(532, 22, 628, 92, [("CARDÁPIO", cor("ffffff")), ("Pão fr. 0,80", cor("f6e7b0")),
                                    ("Sonho   4,50", cor("f6c6d0")), ("P.queijo 1,20", cor("f6e7b0")),
                                    ("Café    3,00", cor("cfe8f6")), ("Fiado? NÃO.", cor("f2a0a0"))])
    # relógio e foto antiga (meio, atrás de quem estiver no centro)
    c.relogio(326, 58)
    c.quadro_foto(306, 92, 346, 132)
    # TVzinha na prateleira em cima do caixa
    c.ret(548, 118, 634, 122, cor("8a5634"))
    c.linha([(548, 118), (634, 118)], cor("c48a5c"))
    c.ret(562, 94, 622, 118, cor("3b3b40"))
    c.ret(566, 97, 610, 114, cor("6aa1c9"))
    c.ret(566, 107, 610, 114, cor("5a8a4a"))
    c.elipse(580, 99, 594, 106, cor("f2c14e"))
    c.px(616, 100, cor("e8323f"))
    c.lampadas.append((588, 106, 46, cor("8ab8e0"), 0.4))
    # luminárias (fora da placa)
    for x in (330, 446):
        c.luminaria(x, 10, 18 if x != 446 else 14)
    # cantos escuros e vitrine
    c.sombrear(0, 176, W - 1, 196, 0.18, False)
    vitrine(c, 196, 262)
    c.xadrez(0, 302, W - 1, H - 1, cor("e8ddd0"), cor("c9b8a8"), 20)
    # caixa registradora no balcão (direita)
    c.ret(560, 168, 626, 195, cor("7d8a8f"))
    c.linha([(560, 168), (626, 168)], cor("c9d3d6"))
    c.ret(566, 152, 610, 168, cor("4a5458"))
    c.ret(569, 155, 607, 164, cor("2e3b2f"))
    c.texto(571, 155, "R$2,50", cor("9be37a"))
    for kx in range(564, 622, 7):
        for ky in (173, 181):
            c.ret(kx, ky, kx + 4, ky + 4, cor("e6e6e6"))
            c.linha([(kx, ky + 4), (kx + 4, ky + 4)], cor("9aa3a6"))
    c.ret(560, 189, 626, 195, cor("5f6a6f"))
    # vaso com plantinha no balcão (esquerda)
    c.planta(16, 184, 20)
    return c.finalizar()


def caixa_papelao(c, x, y, w, h, fita=True, texto=None):
    c.ret(x, y, x + w, y + h, cor("c8955a"))
    c.borda(x, y, x + w, y + h, cor("7a5228"))
    c.ret(x + 1, y + 1, x + w - 1, y + 3, cor("dcae74"))
    c.linha([(x + w // 2, y), (x + w // 2, y + h)], cor("a8763e"))
    if fita:
        c.ret(x + w // 2 - 3, y, x + w // 2 + 3, y + h // 3, cor("e6d2a0"))
    if texto:
        c.texto(x + 4, y + h // 2, texto, cor("5a3a1c"))


def rua(hora):
    """Rua do Fermento: a padaria e a floricultura lado a lado, poste com fiação, calçada."""
    c = Cena(hora)
    c.ceu(0, 0, W - 1, 150)
    # casas do fundo (mais claras, longe)
    rnd = random.Random(11)
    x = -10
    while x < W:
        w = rnd.randint(60, 110)
        h = rnd.randint(40, 80)
        base = rnd.choice([cor("d9c7b8"), cor("cbd6dc"), cor("e2d0c0"), cor("d6cbe0")])
        c.ret(x, 150 - h, x + w, 150, base)
        c.poli([(x - 4, 150 - h), (x + w // 2, 150 - h - 18), (x + w + 4, 150 - h)], cor("b98f7a"))
        for wx in range(x + 10, x + w - 14, 24):
            acesa = c.noite and rnd.random() < 0.6
            c.ret(wx, 150 - h + 12, wx + 10, 150 - h + 26, cor("ffd98a") if acesa else cor("9fb3c4"))
        x += w + rnd.randint(2, 12)
    # fachada da padaria (esquerda)
    c.ret(20, 70, 360, 262, cor("f6e6d2"))
    c.tijolos(20, 226, 360, 262, cor("c98a6a"), cor("a86b55"), cor("b97a5e"), alt=8, larg=20)
    c.ret(20, 66, 360, 72, cor("d9b49b"))
    c.placa(70, 76, 310, 104, "Doce Destino")
    for k, tx in enumerate(range(16, 364, 14)):   # toldo listrado rosa e branco
        c.poli([(tx, 110), (tx + 14, 110), (tx + 16, 134), (tx + 2, 134)], cor("e8506e") if k % 2 else cor("fff4e0"))
    for k, tx in enumerate(range(16, 364, 14)):
        c.elipse(tx + 2, 130, tx + 16, 140, cor("e8506e") if k % 2 else cor("fff4e0"))
    c.linha([(16, 110), (364, 110)], cor("b8405a"))
    # vitrine da padaria
    def dentro_padaria(x0, y0, x1, y1):
        c.ret(x0, y0, x1, y1, cor("f3d9c4") if not c.noite else cor("ffe2b0"))
        for yy in (y0 + 24, y0 + 52):
            c.ret(x0 + 4, yy, x1 - 4, yy + 3, cor("8a5634"))
            for k in range(x0 + 8, x1 - 16, 16):
                c.pao_frances(k, yy - 8)
        c.ret(x0, y1 - 14, x1, y1, cor("efe3d4"))
        for k in range(x0 + 6, x1 - 10, 14):
            c.cupcake(k, y1 - 13)
    c.janela(40, 146, 220, 222, dentro_padaria, moldura=cor("8a5634"), sombra=cor("5a3a28"), divisoes=(2, 1))
    if c.noite:
        c.lampadas.append((130, 184, 150, cor("ffcf7a"), 0.5))
    # porta com sininho
    c.ret(250, 142, 330, 262, cor("8a5634"))
    c.ret(256, 148, 324, 210, cor("cfe6ee") if not c.noite else cor("ffd98a"))
    c.linha([(290, 148), (290, 210)], cor("8a5634"))
    c.elipse(316, 226, 322, 232, cor("f2c14e"))
    c.texto(262, 214, "ABERTO" if hora != "madrugada" else "FECHADO", cor("fff1d6"))
    c.elipse(280, 136, 288, 144, cor("f2c14e"), cor("a87a2a"))
    # floricultura (direita)
    c.ret(372, 92, W - 1, 262, cor("cfe3c4"))
    c.ret(372, 88, W - 1, 94, cor("8ab07a"))
    c.placa(410, 98, 610, 124, "Flores da Edi", fundo=cor("3f7a3a"), coracao=False)
    for k, tx in enumerate(range(368, W + 10, 16)):
        c.poli([(tx, 130), (tx + 16, 130), (tx + 18, 150), (tx + 2, 150)], cor("6dbf5a") if k % 2 else cor("f6f3e8"))
    def dentro_flores(x0, y0, x1, y1):
        c.ret(x0, y0, x1, y1, cor("e9f2dc") if not c.noite else cor("ffe9b8"))
        for k in range(x0 + 8, x1 - 10, 18):
            c.planta(k + 6, y1 - 14, 22)
    c.janela(392, 160, 560, 226, dentro_flores, moldura=cor("f6f3e8"), sombra=cor("9aa58f"), divisoes=(2, 1))
    if c.noite:
        c.lampadas.append((476, 192, 130, cor("ffdf9a"), 0.45))
    # baldes de flores na calçada
    for k, (bx, fl) in enumerate(((392, "e8506e"), (430, "f2c14e"), (468, "ffffff"), (506, "c9a0e8"),
                                  (582, "f2c14e"))):
        c.ret(bx, 236, bx + 26, 260, cor("8a8f94"))
        c.linha([(bx, 236), (bx + 26, 236)], cor("c4c9cd"))
        for j in range(7):
            fx = bx + 3 + j * 3 + (j % 2)
            fy = 224 - (j % 3) * 4
            c.linha([(fx, fy + 4), (fx, 236)], cor("3f7a3a"))
            c.elipse(fx - 2, fy - 2, fx + 3, fy + 3, cor(fl))
            c.px(fx, fy, cor("f2c14e") if fl != "f2c14e" else cor("7a4a26"))
    # poste com fiação e luminária de rua
    c.ret(8, 30, 15, 262, cor("8a8f94"))
    c.linha([(8, 30), (8, 262)], cor("c4c9cd"))
    c.ret(0, 40, 40, 44, cor("6b7075"))
    for k, yy in enumerate((42, 48, 54)):
        c.linha([(40, yy), (W - 1, yy + 22 + k * 4)], cor("2e2e33"))
    c.ret(14, 52, 44, 56, cor("6b7075"))
    c.elipse(36, 54, 50, 62, cor("fff3c4") if c.noite else cor("d9dde0"))
    if c.noite:
        c.lampadas.append((43, 60, 170, cor("ffd98a"), 0.55))
    # calçada e meio-fio
    c.xadrez(0, 262, W - 1, 300, cor("d9d4cc"), cor("c9c2b8"), 16)
    c.ret(0, 300, W - 1, 306, cor("a9a39a"))
    c.ret(0, 306, W - 1, H - 1, cor("55575c"))
    for k in range(20, W, 80):
        c.ret(k, 330, k + 40, 333, cor("e6e2d6"))
    if not c.noite:
        c.sombrear(16, 140, 364, 160, 0.25)
    return c.finalizar()


def lanhouse(hora):
    """Pixel Point: PCs antigos com luz colorida, letreiro de neon, pôsteres de jogos inventados,
    sofá remendado e o geladinho de refrigerante."""
    c = Cena(hora)
    c.ret(0, 0, W - 1, 262, cor("3a3354"))
    c.listras(0, 0, W - 1, 262, cor("3a3354"), cor("352f4d"), passo=24, larg=2)
    c.ret(0, 0, W - 1, 10, cor("2a2540"))
    # letreiro de neon
    c.ret(214, 16, 426, 52, cor("1e1a30"))
    c.borda(214, 16, 426, 52, cor("5a4f80"))
    c.texto(320, 22, "PIXEL POINT", cor("6ef2ff"), grande=True, centro=True)
    c.linha([(226, 46), (414, 46)], cor("ff6ec7"))
    c.lampadas.append((320, 34, 150, cor("6ef2ff"), 0.45))
    c.lampadas.append((320, 46, 90, cor("ff6ec7"), 0.35))
    # pôsteres de jogos inventados
    def poster(x0, y0, titulo, c1, c2, c3):
        c.ret(x0, y0, x0 + 64, y0 + 86, c1)
        c.borda(x0, y0, x0 + 64, y0 + 86, cor("1a1626"))
        c.degrade(x0 + 3, y0 + 3, x0 + 61, y0 + 60, [c1, c2])
        c.elipse(x0 + 20, y0 + 18, x0 + 44, y0 + 50, c3)
        c.poli([(x0 + 14, y0 + 60), (x0 + 32, y0 + 30), (x0 + 50, y0 + 60)], cor("1a1626"))
        for i, palavra in enumerate(titulo.split()):
            c.texto(x0 + 32, y0 + 62 + i * 9, palavra, cor("fff1d6"), centro=True)
    poster(30, 40, "Pancadaria Celestial", cor("7a2a4a"), cor("e8506e"), cor("f2c14e"))
    poster(110, 54, "Masmorra Infinita", cor("1f3a4a"), cor("4aa3df"), cor("9be37a"))
    poster(540, 40, "Bolacha ou Biscoito", cor("4a3a1a"), cor("f2c14e"), cor("c48a5c"))
    # janela (direita, alta)
    c.janela(452, 30, 520, 100, lambda x0, y0, x1, y1: c.ceu(x0, y0, x1, y1), moldura=cor("5a4f80"),
             sombra=cor("2a2540"), divisoes=(1, 1))
    # fita de LED no rodapé da parede
    for x in range(0, W, 4):
        c.px(x, 186, [cor("ff6ec7"), cor("6ef2ff"), cor("9be37a")][(x // 16) % 3])
    # bancada com PCs (meio, atrás dos personagens) e cadeiras
    c.ret(0, 196, W - 1, 204, cor("5a4a3a"))
    c.linha([(0, 196), (W - 1, 196)], cor("7a6a5a"))
    rnd = random.Random(4)
    for k, x in enumerate(range(16, W - 40, 78)):
        tela = [cor("4aa3df"), cor("9be37a"), cor("ff6ec7"), cor("f2c14e")][k % 4]
        c.ret(x, 140, x + 52, 194, cor("cfc8b8"))                # monitor de tubo
        c.borda(x, 140, x + 52, 194, cor("8a8478"))
        c.ret(x + 5, 145, x + 47, 182, cor("10141f"))
        c.degrade(x + 7, 147, x + 45, 180, [mistura(tela, cor("10141f"), 0.4), tela])
        for j in range(4):
            yy = 152 + j * 7
            c.linha([(x + 10, yy), (x + 10 + rnd.randint(10, 30), yy)], mistura(tela, cor("ffffff"), 0.6))
        if k == 3:
            c.texto(x + 11, 166, "PC 07", cor("ffffff"))
        c.ret(x + 18, 194, x + 34, 196, cor("8a8478"))
        c.ret(x + 4, 198, x + 48, 202, cor("2a2a2e"))         # teclado
        c.lampadas.append((x + 26, 164, 70, tela, 0.5))
    c.ret(0, 205, W - 1, 262, cor("2a2540"))
    for x in range(30, W, 78):                                # cadeiras
        c.ret(x, 214, x + 30, 250, cor("3f4a6a"))
        c.borda(x, 214, x + 30, 250, cor("1e2438"))
        c.linha([(x + 4, 218), (x + 26, 218)], cor("5a6a92"))
    c.sombrear(0, 205, W - 1, 262, 0.35, False)
    c.xadrez(0, 262, W - 1, H - 1, cor("3a3354"), cor("2f2a45"), 24)
    return c.finalizar()


def floricultura(hora):
    """Flores da Edi: baldes de flor em degraus, plantas penduradas, balcão de madeira com rádio
    e a vitrine que dá de cara pra padaria."""
    c = Cena(hora)
    c.listras(0, 0, W - 1, 262, cor("dfeccf"), cor("d3e3c2"), passo=20, larg=2)
    c.ret(0, 0, W - 1, 8, cor("8ab07a"))
    c.sombrear(0, 9, W - 1, 30, 0.2)
    c.placa(200, 14, 440, 40, "Flores da Edi", fundo=cor("3f7a3a"), coracao=False)
    for x in (226, 414):
        c.coracao(x - 8, 24, cor("f2c14e"))
    # vitrine pra padaria (esquerda): toldo rosa listrado do outro lado da rua
    def vista(x0, y0, x1, y1):
        c.ceu(x0, y0, x1, y1)
        c.ret(x0, y0 + 40, x1, y1, cor("f6e6d2"))
        for k, tx in enumerate(range(x0, x1, 12)):
            c.ret(tx, y0 + 48, tx + 11, y0 + 62, cor("e8506e") if k % 2 else cor("fff4e0"))
        c.texto(x0 + 10, y0 + 66, "Doce Destino", cor("8a5634"))
        c.ret(x0, y1 - 12, x1, y1, cor("9aa0a6"))
    c.janela(30, 40, 170, 160, vista, moldura=cor("f6f3e8"), sombra=cor("9aa58f"), divisoes=(2, 2))
    # plantas penduradas no teto
    for x in (220, 330, 440, 560):
        c.linha([(x, 8), (x, 46)], cor("6b5a3a"))
        c.elipse(x - 12, 44, x + 12, 58, cor("c2603a"))
        for k in range(7):
            vx = x - 12 + k * 4
            c.linha([(vx, 54), (vx + (k % 3) - 1, 70 + (k * 5) % 14)], cor("3f7a3a"), 2)
            c.elipse(vx - 2, 64 + (k * 5) % 14, vx + 2, 68 + (k * 5) % 14, cor("5aa04a"))
    # estantes com vasos (direita)
    for y in (96, 140):
        c.prateleira(470, 634, y)
        for k, x in enumerate(range(486, 630, 30)):
            c.planta(x, y - 12, 18 + (k % 3) * 4)
    # degraus com baldes de flores (meio e esquerda, atrás dos personagens)
    flores = ["e8506e", "f2c14e", "ffffff", "c9a0e8", "ff9a3c", "e8506e", "f2c14e"]
    for fila, (y, x0) in enumerate(((176, 24), (200, 0))):
        c.ret(0, y + 18, W - 1, y + 24, cor("8a5634"))
        c.linha([(0, y + 18), (W - 1, y + 18)], cor("c48a5c"))
        for k, bx in enumerate(range(x0 + 10, W - 20, 44)):
            fl = flores[(k + fila * 3) % len(flores)]
            c.ret(bx, y, bx + 26, y + 18, cor("8a8f94"))
            c.linha([(bx, y), (bx + 26, y)], cor("c4c9cd"))
            for j in range(8):
                fx = bx + 2 + j * 3
                fy = y - 10 - ((j * 7 + k) % 4) * 3
                c.linha([(fx, fy + 3), (fx, y)], cor("3f7a3a"))
                if fl == "f2c14e" and j % 3 == 0:   # girassol
                    c.elipse(fx - 3, fy - 3, fx + 3, fy + 3, cor("f2c14e"))
                    c.px(fx, fy, cor("7a4a26"))
                else:
                    c.elipse(fx - 2, fy - 2, fx + 2, fy + 2, cor(fl))
    # balcão com rádio de forró (direita)
    c.ret(470, 176, W - 1, 262, cor("a86b45"))
    c.madeira(470, 180, W - 1, 262, cor("a86b45"), cor("7a4a30"), cor("c48a5c"), tabua=14)
    c.ret(466, 172, W - 1, 180, cor("c48a5c"))
    c.ret(520, 150, 580, 172, cor("b8402a"))
    c.borda(520, 150, 580, 172, cor("6b2418"))
    c.elipse(526, 154, 542, 170, cor("3a2a22"))
    c.elipse(558, 154, 574, 170, cor("3a2a22"))
    c.ret(545, 155, 555, 160, cor("f2e6c4"))
    c.linha([(548, 150), (540, 136)], cor("8a8f94"))
    c.planta(608, 160, 18)
    c.xadrez(0, 262, W - 1, H - 1, cor("c9b8a8"), cor("b8a796"), 20)
    return c.finalizar()


def casa_b3nny(hora):
    """Kitnet do B3nny: caixas de mudança, colchão no chão, geladeira, janela pra rua, mesinha com
    notebook (a luz da tela aparece de noite)."""
    c = Cena(hora)
    c.ret(0, 0, W - 1, 262, cor("d8d2c4"))
    c.listras(0, 0, W - 1, 262, cor("d8d2c4"), cor("cfc8b8"), passo=40, larg=1)
    c.ret(0, 0, W - 1, 6, cor("bdb5a4"))
    c.sombrear(0, 7, W - 1, 26, 0.2)
    c.ret(0, 236, W - 1, 262, cor("a38a6a"))                 # rodapé
    c.linha([(0, 236), (W - 1, 236)], cor("c4ab8a"))
    # janela com a rua lá fora (meio)
    def vista(x0, y0, x1, y1):
        c.ceu(x0, y0, x1, y1)
        c.ret(x0, y0 + 50, x1, y1, cor("c9b3a0"))
        for wx in range(x0 + 6, x1 - 10, 26):
            acesa = c.noite and (wx // 26) % 2 == 0
            c.ret(wx, y0 + 60, wx + 12, y0 + 76, cor("ffd98a") if acesa else cor("8fa3b4"))
        c.ret(x0 + 12, y0 + 30, x0 + 15, y1, cor("6b7075"))   # poste da rua
        if c.noite:
            c.elipse(x0 + 8, y0 + 26, x0 + 20, y0 + 32, cor("fff3c4"))
    c.janela(250, 40, 390, 150, vista, moldura=cor("f4f1ea"), sombra=cor("aaa395"), divisoes=(2, 1))
    if c.noite:
        c.lampadas.append((320, 120, 120, cor("9fb8ff"), 0.25))
    else:
        c.feixes.append([(250, 156), (390, 156), (430, 236), (290, 236)])
    # pôster de jogo inventado
    c.ret(84, 50, 150, 136, cor("1f3a4a"))
    c.degrade(87, 53, 147, 110, [cor("1f3a4a"), cor("4aa3df")])
    c.elipse(104, 66, 130, 96, cor("9be37a"))
    c.texto(117, 114, "Masmorra", cor("fff1d6"), centro=True)
    c.texto(117, 123, "Infinita", cor("fff1d6"), centro=True)
    c.borda(84, 50, 150, 136, cor("10141f"))
    # geladeira pequena (direita) com ímãs
    c.ret(540, 96, 618, 236, cor("eef0ee"))
    c.borda(540, 96, 618, 236, cor("9aa3a6"))
    c.linha([(540, 150), (618, 150)], cor("9aa3a6"))
    c.ret(606, 110, 610, 140, cor("c4c9cd"))
    c.ret(606, 160, 610, 200, cor("c4c9cd"))
    c.coracao(556, 112)
    c.ret(570, 170, 582, 182, cor("f2c14e"))
    c.texto(552, 124, "ketchup", cor("b8402a"))
    # mesinha com notebook (direita, perto da geladeira)
    c.ret(430, 186, 530, 192, cor("8a6a4a"))
    c.ret(436, 192, 440, 236, cor("6b4f36"))
    c.ret(520, 192, 524, 236, cor("6b4f36"))
    c.poli([(452, 186), (500, 186), (504, 182), (456, 182)], cor("4a4f5a"))
    c.ret(458, 150, 498, 182, cor("4a4f5a"))
    c.ret(461, 153, 495, 179, cor("6ef2ff") if c.noite else cor("2a3040"))
    if c.noite:
        c.lampadas.append((478, 166, 110, cor("6ef2ff"), 0.45))
    # caixas de mudança empilhadas (esquerda)
    caixa_papelao(c, 10, 160, 70, 50, texto="LIVROS")
    caixa_papelao(c, 18, 116, 56, 44, texto="COZINHA")
    caixa_papelao(c, 84, 182, 60, 54, texto="FRÁGIL")
    caixa_papelao(c, 24, 210, 80, 26, fita=False)
    # colchão no chão (meio-direita, atrás dos personagens)
    c.ret(150, 214, 420, 240, cor("f2efe8"))
    c.ret(150, 214, 420, 218, cor("ffffff"))
    c.ret(150, 222, 330, 240, cor("4aa3df"))                 # cobertor
    for k in range(150, 330, 12):
        c.linha([(k, 222), (k + 6, 240)], cor("3a8ac4"))
    c.elipse(350, 206, 400, 222, cor("ffffff"), cor("cfc8b8"))  # travesseiro
    # luminária de chão (acesa de noite)
    c.ret(206, 70, 210, 214, cor("3a3a40"))
    c.poli([(192, 70), (224, 70), (216, 50), (200, 50)], cor("f2e6c4"))
    if c.noite:
        c.lampadas.append((208, 66, 160, cor("ffcf7a"), 0.55))
    c.madeira(0, 262, W - 1, H - 1, cor("b08a64"), cor("8a6a4a"), cor("c8a27a"), tabua=20, horizontal=True)
    return c.finalizar()


def mapa_bairro():
    """Mapa da Vila Fermento visto de cima (assets/ui/mapa_bairro.png). Os botões do mapa ficam em
    cima dos prédios (cenas/mapa_do_bairro.gd): balcão (150,132), caixa (262,112), cozinha
    (206,196), floricultura (356,132) e Pixel Point (486,222), do outro lado da praça."""
    c = Cena("tarde")
    c.ret(0, 0, W - 1, H - 1, cor("a8d18d"))
    rnd = random.Random(21)
    for _ in range(900):  # textura da grama
        x, y = rnd.randint(0, W - 1), rnd.randint(0, H - 1)
        c.px(x, y, cor("94c27a") if rnd.random() < 0.7 else cor("bfe0a4"))

    def rua_h(y0, y1, x0=0, x1=W - 1):
        c.ret(x0, y0 - 4, x1, y1 + 4, cor("d8cbb4"))
        c.ret(x0, y0, x1, y1, cor("8e949a"))
        for x in range(x0 + 6, x1, 26):
            c.ret(x, (y0 + y1) // 2, x + 12, (y0 + y1) // 2 + 1, cor("f4f1ea"))

    def rua_v(x0, x1, y0=0, y1=H - 1):
        c.ret(x0 - 4, y0, x1 + 4, y1, cor("d8cbb4"))
        c.ret(x0, y0, x1, y1, cor("8e949a"))
        for y in range(y0 + 6, y1, 26):
            c.ret((x0 + x1) // 2, y, (x0 + x1) // 2 + 1, y + 12, cor("f4f1ea"))

    def telhado(x0, y0, x1, y1, base, escura, clara, toldo=None):
        c.ret(x0 + 3, y0 + 3, x1 + 3, y1 + 4, cor("6f8f5c"))           # sombra no chão
        c.ret(x0, y0, x1, y1, base)
        for y in range(y0 + 4, y1, 6):                                   # fileiras de telha
            c.linha([(x0, y), (x1, y)], escura)
            for x in range(x0 + (0 if (y // 6) % 2 else 5), x1, 10):
                c.px(x, y - 2, escura)
        c.linha([(x0, y0), (x1, y0)], clara)
        c.borda(x0, y0, x1, y1, cor("4a2c21"))
        if toldo:
            for k, tx in enumerate(range(x0, x1, 8)):
                c.ret(tx, y0 - 6, min(x1, tx + 7), y0 - 1, toldo[k % 2])

    def arvore(x, y, r=9):
        c.elipse(x - r + 2, y - r + 4, x + r + 2, y + r + 4, cor("6f8f5c"))
        c.elipse(x - r, y - r, x + r, y + r, cor("4f8f45"))
        c.elipse(x - r + 2, y - r + 1, x + r - 4, y + r - 5, cor("68a85a"))
        c.elipse(x - r // 2, y - r + 2, x, y - r // 2 + 2, cor("8cc77a"))

    # ruas: Rua do Fermento (em cima), travessa (direita da floricultura) e rua de baixo
    rua_h(50, 70)
    rua_v(404, 426, 50, H - 1)
    rua_h(262, 282, 0, W - 1)
    c.texto(12, 54, "Rua do Fermento", cor("f4f1ea"))
    for x0 in (150, 280):  # bandeirinhas atravessando a rua (é junho)
        c.bandeirinhas(x0, x0 + 130, 46, 8)
    # quarteirão da padaria: frente (balcão e caixa) e cozinha nos fundos, com chaminé
    telhado(92, 80, 318, 160, cor("e8907a"), cor("c8705a"), cor("f6b8a4"),
            toldo=[cor("e8506e"), cor("fff4e0")])
    telhado(140, 160, 286, 228, cor("d8806a"), cor("b8604a"), cor("eea08a"))
    c.ret(262, 170, 276, 186, cor("8a5a4a"))
    c.borda(262, 170, 276, 186, cor("4a2c21"))
    for k, (dx, dy) in enumerate(((0, 0), (4, -6), (-2, -13), (5, -20))):  # fumacinha do forno
        c.elipse(266 + dx, 160 + dy, 274 + dx, 166 + dy, cor("f4f1ea") if k % 2 else cor("e6e2d6"))
    # Farofa, o gato, dormindo no telhado
    c.elipse(110, 140, 124, 150, cor("e0a040"), cor("8a5a1a"))
    c.elipse(120, 137, 128, 145, cor("e0a040"), cor("8a5a1a"))
    c.px(122, 140, cor("4a2c21"))
    # floricultura do lado
    telhado(322, 92, 392, 176, cor("7fbf6a"), cor("5f9f4a"), cor("a8dc94"),
            toldo=[cor("6dbf5a"), cor("f6f3e8")])
    for k, fx in enumerate(range(326, 390, 9)):  # vasinhos na calçada
        c.elipse(fx, 74, fx + 6, 80, [cor("e8506e"), cor("f2c14e"), cor("c9a0e8")][k % 3])
    # praça: grama clara, caminhos, coreto, bancos e árvores
    c.ret(440, 78, W - 12, 248, cor("b9dc9c"))
    c.borda(440, 78, W - 12, 248, cor("8cbf74"))
    c.ret(440, 158, W - 12, 168, cor("e6d6b0"))
    c.ret(532, 78, 542, 248, cor("e6d6b0"))
    c.elipse(510, 136, 564, 190, cor("e6d6b0"))
    c.elipse(518, 144, 556, 182, cor("c8402a"), cor("7a2418"))     # telhado do coreto
    c.elipse(530, 156, 544, 170, cor("e8604a"))
    c.px(537, 163, cor("f2c14e"))
    c.texto(450, 82, "Praça", cor("4a6a3a"))
    for bx, by in ((466, 150), (590, 150), (466, 172), (590, 172)):
        c.ret(bx, by, bx + 16, by + 4, cor("8a5634"))
    for ax, ay in ((462, 104), (500, 96), (584, 100), (618, 122), (470, 214), (612, 206), (578, 230)):
        arvore(ax, ay)
    # Pixel Point do outro lado da praça (telhado roxo)
    telhado(440, 200, 534, 252, cor("8a7ac2"), cor("6a5aa2"), cor("b0a4e0"))
    # casas e a kitnet do B3nny na rua de baixo
    casas = ((20, 292, 80, 340, "d9a07a"), (96, 296, 156, 344, "c9b3e0"), (172, 292, 230, 338, "e8c87a"),
             (246, 298, 306, 346, "a8c8e0"), (330, 292, 392, 340, "e0a0a0"), (448, 296, 520, 344, "c8d8a0"),
             (540, 292, 620, 340, "e8b89a"))
    for x0, y0, x1, y1, base in casas:
        b = cor(base)
        telhado(x0, y0, x1, y1, b, mistura(b, cor("000000"), 0.2), mistura(b, cor("ffffff"), 0.3))
    c.texto(250, 348, "Kitnet do B3nny", cor("4a2c21"))
    for ax, ay in ((14, 110), (40, 200), (22, 236), (360, 220), (380, 196), (620, 290)):
        arvore(ax, ay, 8)
    # carrinho na rua
    c.ret(560, 54, 584, 66, cor("4aa3df"))
    c.ret(565, 56, 579, 64, cor("cfe6ee"))
    c.borda(560, 54, 584, 66, cor("1f3a4a"))
    return c.finalizar()


def caixa(hora):
    """O caixa da Dona Cida: registradora antiga, caderninho de fiado e rolo de macarrão no balcão,
    retrato do Seu Arlindo, TVzinha da novela, calendário e a porta de vidro com o sino."""
    c = Cena(hora)
    # papel de parede creme com florzinha lilás, rodameio de madeira e lambri lilás
    c.ret(0, 0, W - 1, 177, cor("efe2cf"))
    for i, y in enumerate(range(18, 108, 16)):
        for x in range(8 + (i % 2) * 12, W, 24):
            for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
                c.px(x + dx, y + dy, cor("b99ad0") if (dx, dy) == (0, 0) else cor("d4c0e2"))
    c.ret(0, 110, W - 1, 115, cor("8a5634"))
    c.linha([(0, 110), (W - 1, 110)], cor("c48a5c"))
    c.listras(0, 116, W - 1, 177, cor("b99ad0"), cor("a987c2"), passo=14, larg=2)
    c.ret(0, 0, W - 1, 7, cor("c9a28a"))
    c.linha([(0, 8), (W - 1, 8)], cor("fff0e0"))
    c.sombrear(0, 9, W - 1, 28, 0.2)
    # calendário de junho com o sábado 13 marcado
    c.ret(24, 22, 92, 98, cor("fbf7ee"))
    c.borda(24, 22, 92, 98, cor("9a8a76"))
    c.ret(25, 23, 91, 36, cor("d0463c"))
    c.texto(58, 26, "JUNHO", cor("ffffff"), centro=True)
    for k in range(35):
        gx, gy = 28 + (k % 7) * 9, 41 + (k // 7) * 11
        c.ret(gx, gy, gx + 6, gy + 7, cor("e6ddd0"))
        if k == 12:   # sábado, 13: Arraiá
            c.borda(gx - 1, gy - 1, gx + 7, gy + 8, cor("d0463c"))
    c.ret(56, 18, 60, 22, cor("7a7a7a"))
    # prateleira com a TVzinha da novela (antena de coelho)
    c.prateleira(104, 196, 104)
    c.ret(116, 66, 184, 103, cor("3b3b40"))
    c.ret(120, 70, 170, 98, cor("6aa1c9"))
    c.ret(120, 86, 170, 98, cor("c9a86a"))
    c.elipse(134, 74, 150, 90, cor("e8b0a0"))
    c.px(178, 74, cor("e8323f"))
    for k in range(3):
        c.ret(175, 80 + k * 5, 180, 82 + k * 5, cor("5a5a60"))
    c.linha([(150, 66), (136, 46)], cor("8a8f94"))
    c.linha([(150, 66), (166, 44)], cor("8a8f94"))
    c.lampadas.append((146, 84, 40, cor("8ab8e0"), 0.35))
    # retrato do Seu Arlindo (moldura oval dourada, foto sépia, bigode e bandeja de pão)
    c.elipse(206, 24, 262, 100, cor("c9a24a"), cor("7a5a1a"))
    c.elipse(211, 29, 257, 95, cor("d9c3a0"))
    c.ret(222, 70, 246, 95, cor("f4efe6"))
    c.elipse(224, 40, 244, 64, cor("b08a64"))
    c.ret(225, 38, 243, 44, cor("5a4632"))
    c.linha([(228, 57), (240, 57)], cor("3a2a1a"), 2)
    c.ret(214, 72, 254, 75, cor("8a7458"))
    for bx in (218, 228, 238, 246):
        c.elipse(bx, 67, bx + 7, 72, cor("a8784a"))
    c.linha([(250, 30), (258, 22)], cor("3f7a3a"))
    c.elipse(254, 18, 262, 26, cor("e8b0c8"))
    # placa "Fiado só amanhã" e relógio
    c.ret(380, 24, 486, 66, cor("8a5634"))
    c.borda(380, 24, 486, 66, cor("4a2e1c"))
    c.linha([(381, 25), (485, 25)], cor("b07448"))
    c.texto(433, 27, "FIADO SÓ", cor("fff1d6"), grande=True, centro=True)
    c.texto(433, 45, "AMANHÃ", cor("fff1d6"), grande=True, centro=True)
    c.linha([(394, 24), (433, 12), (472, 24)], cor("3a2a22"))
    c.relogio(433, 90, 12)
    # porta de vidro com a rua, plaquinha ABERTO e o sino
    def vista(x0, y0, x1, y1):
        c.ceu(x0, y0, x1, y1)
        c.tijolos(x0, y0 + 70, x1, y1 - 20, cor("d8b4a0"), cor("c49d88"), cor("cfa892"), alt=7, larg=16)
        for k, tx in enumerate(range(x0, x1, 12)):
            c.ret(tx, y0 + 64, tx + 11, y0 + 74, cor("6dbf5a") if k % 2 else cor("f6f3e8"))
        c.ret(x0, y1 - 20, x1, y1, cor("9aa0a6"))
        c.linha([(x0, y1 - 20), (x1, y1 - 20)], cor("c4c9cd"))
    c.ret(500, 14, 620, 177, cor("8a5634"))
    c.janela(510, 26, 610, 174, vista, moldura=cor("8a5634"), sombra=cor("5a3a28"), divisoes=(1, 1))
    c.linha([(535, 26), (560, 64)], cor("3a2a22"))
    c.linha([(585, 26), (560, 64)], cor("3a2a22"))
    c.ret(536, 64, 584, 80, cor("fbf7ee"))
    c.borda(536, 64, 584, 80, cor("9a8a76"))
    c.texto(560, 68, "ABERTO", cor("d0463c"), centro=True)
    c.poli([(553, 12), (567, 12), (571, 22), (549, 22)], cor("d9a520"))
    c.linha([(549, 22), (571, 22)], cor("8a6410"))
    c.ret(558, 22, 562, 25, cor("8a6410"))
    c.ret(558, 6, 562, 11, cor("5a3a28"))
    if not c.noite:
        c.feixes.append([(510, 178), (610, 178), (520, 262), (400, 262)])
    # balcão do caixa
    c.ret(0, 178, W - 1, 186, cor("d9c7b0"))
    c.linha([(0, 178), (W - 1, 178)], cor("f4ead8"))
    c.linha([(0, 186), (W - 1, 186)], cor("9a8a76"))
    c.madeira(0, 187, W - 1, H - 1, cor("a86b45"), cor("7a4a30"), cor("c48a5c"), tabua=18, semente=8)
    c.ret(0, 187, W - 1, 191, cor("9b6bc2"))
    c.sombrear(0, 192, W - 1, 210, 0.25)
    # rolo de macarrão (o primeiro presente do Arlindo)
    c.ret(40, 166, 48, 172, cor("8a5a2a"))
    c.ret(116, 166, 124, 172, cor("8a5a2a"))
    c.elipse(46, 162, 118, 176, cor("d9a86a"), cor("8a5a2a"))
    c.linha([(54, 165), (110, 165)], cor("f2d29a"))
    c.sombrear(42, 176, 124, 178, 0.3, False)
    # caderninho de fiado, aberto, com a caneta
    c.poli([(146, 176), (204, 176), (210, 160), (152, 160)], cor("efe1b8"))
    c.linha([(178, 160), (175, 176)], cor("b8a274"))
    for k in range(4):
        c.linha([(156 + k, 164 + k * 3), (172 + k, 164 + k * 3)], cor("6a6a9a"))
        c.linha([(183 + k, 164 + k * 3), (200 + k, 164 + k * 3)], cor("6a6a9a"))
    c.texto(150, 150, "FIADO", cor("8a5634"))
    c.linha([(196, 158), (214, 150)], cor("2a4a9a"), 2)
    # pratinho de moedas
    c.elipse(270, 170, 300, 178, cor("e6e2d6"), cor("9a9a9a"))
    for mx in (276, 284, 290):
        c.elipse(mx, 170, mx + 5, 174, cor("d9b44a"))
    # registradora antiga
    c.poli([(372, 177), (486, 177), (478, 132), (380, 132)], cor("3f7f7a"))
    c.linha([(380, 132), (478, 132)], cor("8ac6c0"))
    c.ret(392, 104, 466, 132, cor("2f5f5a"))
    c.ret(398, 110, 460, 126, cor("1e2a24"))
    c.texto(402, 113, "R$2,50", cor("9be37a"))
    for kx in range(388, 470, 11):
        for ky in (140, 152):
            c.elipse(kx, ky, kx + 7, ky + 7, cor("f4efe6"), cor("8a8478"))
    c.ret(372, 166, 486, 177, cor("2f5f5a"))
    c.ret(420, 168, 440, 171, cor("d9c7b0"))
    c.linha([(492, 150), (492, 132)], cor("8a8f94"), 2)
    c.elipse(488, 126, 496, 134, cor("d0463c"))
    # pote de balas
    c.ret(522, 150, 556, 177, cor("dfeef2"))
    c.borda(522, 150, 556, 177, cor("9ab0b6"))
    c.ret(520, 144, 558, 150, cor("d0463c"))
    rnd = random.Random(9)
    for _ in range(40):
        c.px(rnd.randint(524, 554), rnd.randint(158, 175),
             [cor("e8506e"), cor("f2c14e"), cor("6dbf5a"), cor("4aa3df")][rnd.randint(0, 3)])
    return c.finalizar()


def cozinha(hora):
    """A cozinha do Geraldo: forno de lastro com a fornada dourando, azulejo branco com faixa azul,
    rádio, potes (e a Teimosa, que ninguém mexe), sacos de farinha com o Farofa e a mesa de inox."""
    c = Cena(hora)
    c.ret(0, 0, W - 1, 186, cor("f4f4ee"))
    for x in range(0, W, 16):
        c.linha([(x, 10), (x, 186)], cor("d8dad4"))
    for y in range(10, 187, 16):
        c.linha([(0, y), (W - 1, y)], cor("d8dad4"))
    for x in range(0, W, 16):   # faixa de azulejo azul
        c.ret(x + 1, 107, x + 15, 121, cor("dfe9f4"))
        c.poli([(x + 8, 108), (x + 14, 114), (x + 8, 120), (x + 2, 114)], cor("3f6fb0"))
        c.px(x + 8, 114, cor("f4f4ee"))
    c.ret(0, 0, W - 1, 9, cor("b8bcb4"))
    c.sombrear(0, 10, W - 1, 30, 0.2)
    # janela alta (direita)
    c.janela(566, 26, 626, 76, lambda x0, y0, x1, y1: c.ceu(x0, y0, x1, y1), divisoes=(1, 1))
    if not c.noite:
        c.feixes.append([(566, 84), (626, 84), (560, 186), (470, 186)])
    # forno de lastro com duas portas e a fornada
    c.ret(14, 44, 200, 186, cor("b8bec4"))
    c.borda(14, 44, 200, 186, cor("6a7076"))
    c.ret(14, 44, 200, 58, cor("8a9096"))
    for k, dx in enumerate((40, 70, 100, 130)):
        c.elipse(dx, 47, dx + 9, 56, cor("2a2e32"))
        c.px(dx + 4, 48 + k % 3, cor("e6e6e6"))
    c.ret(160, 47, 190, 55, cor("1e2a24"))
    c.texto(162, 47, "220°", cor("f2803c"))
    for y0 in (66, 128):
        c.ret(26, y0, 188, y0 + 50, cor("9aa0a6"))
        c.borda(26, y0, 188, y0 + 50, cor("5a6066"))
        c.ret(36, y0 + 8, 178, y0 + 40, cor("3a1e10"))
        c.degrade(38, y0 + 10, 176, y0 + 38, [cor("5a2a10"), cor("c0581e"), cor("f2a040")])
        for bx in range(42, 172, 20):
            c.elipse(bx, y0 + 26, bx + 15, y0 + 34, cor("c47b3e"), cor("7a4320"))
            c.linha([(bx + 4, y0 + 28), (bx + 10, y0 + 28)], cor("f2cf95"))
        c.ret(46, y0 + 2, 168, y0 + 5, cor("e6e6e6"))
    # varal de utensílios
    c.ret(214, 26, 300, 29, cor("8a9096"))
    for k, ux in enumerate(range(222, 296, 16)):
        c.linha([(ux, 29), (ux, 58 + (k % 2) * 8)], cor("6a7076"), 2)
        if k % 3 == 0:
            c.elipse(ux - 5, 56, ux + 5, 66, cor("6a7076"))
        elif k % 3 == 1:
            c.elipse(ux - 4, 62, ux + 4, 74, cor("d9dde0"), cor("6a7076"))
        else:
            c.ret(ux - 4, 58, ux + 4, 70, cor("8a9096"))
    # prateleiras (direita): rádio, a Teimosa e os potes
    c.prateleira(430, 630, 96)
    c.ret(446, 72, 500, 95, cor("d0463c"))
    c.borda(446, 72, 500, 95, cor("6b2418"))
    c.elipse(450, 76, 466, 92, cor("3a2a22"))
    c.ret(470, 77, 494, 84, cor("f2e6c4"))
    c.linha([(494, 72), (510, 56)], cor("8a8f94"))
    c.ret(512, 58, 568, 95, cor("e6eef0"))
    c.borda(512, 58, 568, 95, cor("9ab0b6"))
    c.ret(514, 74, 566, 94, cor("efe2c6"))
    for bx, by in ((520, 80), (534, 86), (552, 78), (544, 89), (558, 85)):
        c.elipse(bx, by, bx + 4, by + 3, cor("fff6e0"))
    c.ret(508, 52, 572, 58, cor("8a5634"))
    c.ret(515, 61, 565, 71, cor("fbf7ee"))
    c.borda(515, 61, 565, 71, cor("d0463c"))
    c.texto(540, 62, "TEIMOSA", cor("d0463c"), centro=True)
    c.prateleira(430, 630, 150)
    for k, (rot, tampa, dentro) in enumerate((("FUBÁ", "f2c14e", "f2d27a"), ("AÇÚCAR", "e8506e", "fbf7ee"),
                                              ("COCO", "4aa3df", "ffffff"), ("SAL", "6dbf5a", "eef0f2"))):
        px0 = 436 + k * 48
        c.ret(px0, 114, px0 + 42, 149, cor("e6eef0"))
        c.borda(px0, 114, px0 + 42, 149, cor("9ab0b6"))
        c.ret(px0 + 2, 128, px0 + 40, 148, cor(dentro))
        c.ret(px0 - 1, 109, px0 + 43, 114, cor(tampa))
        c.texto(px0 + 21, 117, rot, cor("5a3a28"), centro=True)
    # sacos de farinha empilhados, com o Farofa dormindo em cima
    for sx, sy in ((300, 150), (334, 150), (316, 124)):
        c.elipse(sx, sy, sx + 40, sy + 36, cor("efe6d2"), cor("b8a888"))
        c.texto(sx + 20, sy + 14, "TRIGO", cor("8a6a3a"), centro=True)
    c.elipse(320, 110, 350, 126, cor("e0a040"), cor("8a5a1a"))
    c.poli([(344, 112), (350, 104), (352, 114)], cor("e0a040"))
    c.poli([(338, 112), (341, 104), (346, 112)], cor("e0a040"))
    c.linha([(320, 120), (306, 124)], cor("c08030"), 2)
    for k in range(3):
        c.linha([(326 + k * 6, 112), (328 + k * 6, 118)], cor("c08030"))
    # mesa de inox com massa, rolo e pão de queijo
    c.ret(0, 186, W - 1, 194, cor("d9dde0"))
    c.linha([(0, 186), (W - 1, 186)], cor("ffffff"))
    c.ret(0, 195, W - 1, H - 1, cor("aab0b6"))
    for x in range(0, W, 64):
        c.linha([(x + 20, 196), (x + 4, 260)], cor("c8ced2"))
    c.sombrear(0, 195, W - 1, 214, 0.3)
    c.elipse(40, 162, 110, 188, cor("f4ead6"), cor("c8b890"))
    c.elipse(54, 166, 76, 172, cor("fffaf0"))
    c.ret(120, 176, 196, 182, cor("d9a86a"))
    c.ret(112, 177, 120, 181, cor("8a5a2a"))
    c.ret(196, 177, 204, 181, cor("8a5a2a"))
    c.poli([(456, 166), (596, 166), (606, 186), (446, 186)], cor("6a7076"))
    c.linha([(456, 166), (596, 166)], cor("9aa0a6"))
    for k in range(6):
        c.pao_de_queijo(464 + k * 22, 166)
    for k in range(6):
        c.pao_de_queijo(456 + k * 24, 175)
    rnd = random.Random(12)
    for _ in range(120):   # farinha espalhada na mesa
        c.px(rnd.randint(20, 220), rnd.randint(180, 194), cor("ffffff"))
    return c.finalizar()


def bar_tiao(hora):
    """Bar do Tião: luzinhas de Natal o ano inteiro, palquinho do tamanho de uma mesa, microfone com
    fita isolante, TV do karaokê, balcão com garrafas, fotos das quintas e mesas de plástico."""
    c = Cena(hora)
    c.ret(0, 0, W - 1, 130, cor("2f5d50"))
    c.listras(0, 0, W - 1, 130, cor("2f5d50"), cor("2b564a"), passo=20, larg=2)
    c.madeira(0, 131, W - 1, 200, cor("7a4a30"), cor("5a3420"), cor("9a6a48"), tabua=10, horizontal=True, semente=4)
    c.ret(0, 128, W - 1, 131, cor("c48a5c"))
    c.ret(0, 0, W - 1, 6, cor("1e3a32"))
    # placa pintada e prateleira de garrafas (esquerda)
    c.ret(22, 44, 186, 76, cor("e8d4a0"))
    c.borda(22, 44, 186, 76, cor("5a3420"))
    c.texto(104, 51, "BAR DO TIÃO", cor("b8402a"), grande=True, centro=True)
    c.prateleira(18, 190, 120)
    for k, bx in enumerate(range(26, 184, 16)):
        vidro = [cor("3f7a3a"), cor("8a5a2a"), cor("cfe6ee"), cor("d0463c")][k % 4]
        c.ret(bx, 98, bx + 8, 119, vidro)
        c.ret(bx + 3, 90, bx + 5, 98, vidro)
        c.px(bx + 2, 102, cor("ffffff"))
    c.prateleira(18, 190, 160)
    for k, bx in enumerate(range(26, 184, 22)):
        c.ret(bx, 146, bx + 12, 159, cor("f4efe6"))
        c.borda(bx, 146, bx + 12, 159, cor("b8b0a0"))
    # fotos das quintas (dos dois lados do meio)
    rnd = random.Random(6)
    for fx, fy in ((206, 84), (240, 96), (210, 122), (392, 86), (418, 108), (396, 140)):
        c.ret(fx, fy, fx + 22, fy + 26, cor("fbf7ee"))
        c.ret(fx + 2, fy + 2, fx + 20, fy + 18, cor("3a2a3a"))
        c.elipse(fx + 8, fy + 5, fx + 14, fy + 11, cor("c9a070"))
        c.ret(fx + 7, fy + 11, fx + 15, fy + 18, [cor("f0973c"), cor("e8506e"), cor("4aa3df")][rnd.randint(0, 2)])
        c.px(fx + 17, fy + 6, cor("fff3c4"))
    # TV do karaokê e caixa de som
    c.ret(470, 52, 606, 132, cor("1a1a1e"))
    c.ret(476, 58, 600, 124, cor("2a4ab0"))
    c.degrade(478, 60, 598, 122, [cor("1e2f80"), cor("3a5ad0")])
    c.texto(538, 62, "KARAOKE", cor("f2c14e"), centro=True)
    for k, larg in enumerate((96, 80, 104)):
        y = 82 + k * 12
        c.ret(538 - larg // 2, y, 538 + larg // 2, y + 5, cor("ffffff") if k == 0 else cor("9ab0f0"))
    c.ret(492, 82, 520, 87, cor("f2c14e"))
    c.ret(530, 132, 546, 140, cor("1a1a1e"))
    c.lampadas.append((538, 92, 110, cor("6a8aff"), 0.5))
    c.ret(600, 132, 636, 196, cor("1e1e22"))
    c.borda(600, 132, 636, 196, cor("4a4a52"))
    for cy0, r in ((150, 10), (180, 7)):
        c.elipse(618 - r, cy0 - r, 618 + r, cy0 + r, cor("3a3a42"), cor("5a5a62"))
        c.elipse(618 - 3, cy0 - 3, 618 + 3, cy0 + 3, cor("1a1a1e"))
    # palquinho com o microfone de fita isolante
    c.ret(440, 196, W - 1, 210, cor("8a3a2a"))
    c.linha([(440, 196), (W - 1, 196)], cor("c46a4a"))
    c.ret(440, 210, W - 1, 214, cor("5a2418"))
    c.linha([(520, 196), (520, 140)], cor("8a8f94"), 2)
    c.linha([(512, 196), (528, 196)], cor("8a8f94"), 2)
    c.elipse(514, 128, 526, 142, cor("3a3a42"), cor("1a1a1e"))
    for ty in (152, 166, 178):
        c.ret(518, ty, 522, ty + 3, cor("101010"))
    c.lampadas.append((520, 150, 120, cor("ffcf7a"), 0.45))
    # luzinhas de Natal em zigue-zague
    cores_luz = [cor("ff4a4a"), cor("6dff6a"), cor("ffe04a"), cor("4ab0ff"), cor("ff7ad0")]
    pontos = [(0, 14), (80, 34), (160, 16), (240, 36), (320, 18), (400, 36), (480, 16), (560, 34), (639, 14)]
    for (ax, ay), (bx2, by2) in zip(pontos, pontos[1:]):
        c.linha([(ax, ay), (bx2, by2)], cor("1a2a22"))
        for k in range(1, 8):
            t = k / 8
            lx, ly = int(ax + (bx2 - ax) * t), int(ay + (by2 - ay) * t) + 2
            luz = cores_luz[(lx // 10) % len(cores_luz)]
            c.elipse(lx - 2, ly, lx + 2, ly + 4, luz)
            if k % 2 == 0:
                c.lampadas.append((lx, ly + 2, 26, luz, 0.6))
    # chão e mesas de plástico
    c.xadrez(0, 214, W - 1, H - 1, cor("3a3036"), cor("30282c"), 20)
    c.ret(0, 200, 439, 213, cor("4a3a3a"))
    for mx in (60, 300):
        c.ret(mx, 216, mx + 70, 222, cor("e8c020"))
        c.ret(mx + 4, 222, mx + 66, 226, cor("b89010"))
        c.linha([(mx + 8, 226), (mx + 4, 260)], cor("b89010"), 3)
        c.linha([(mx + 62, 226), (mx + 66, 260)], cor("b89010"), 3)
        c.ret(mx - 26, 226, mx - 4, 250, cor("d0463c"))
        c.ret(mx + 74, 226, mx + 96, 250, cor("d0463c"))
    c.sombrear(0, 200, W - 1, 262, 0.3, False)
    return c.finalizar()


def arraia(hora):
    """O Arraiá no quintal dos fundos da Doce Destino: os fundos da padaria com a faixa da festa,
    bandeirinhas em fileiras, barraquinhas, o portão com o espantalho e a fogueira cenográfica
    (lenha com papel celofane e uma lâmpada dentro), no chão de terra batida."""
    c = Cena(hora)
    c.ceu(0, 0, W - 1, 150)
    if c.noite:
        c.elipse(566, 14, 590, 38, cor("fff6d0"))
        c.elipse(572, 12, 594, 34, cor("1f2a55"))
    # muros dos vizinhos (com a copa de uma mangueira) e os fundos da padaria
    c.ret(0, 112, W - 1, 200, cor("c9b8a0"))
    c.tijolos(0, 116, W - 1, 200, cor("cdb79c"), cor("b8a288"), cor("c2ab90"), alt=8, larg=18, semente=7)
    c.ret(0, 110, W - 1, 115, cor("9a8a76"))
    for cx0, cy0 in ((40, 96), (78, 84), (600, 92)):
        c.elipse(cx0 - 34, cy0 - 26, cx0 + 34, cy0 + 26, cor("2f5a2a"))
        c.elipse(cx0 - 22, cy0 - 30, cx0 + 18, cy0 + 4, cor("3f7a3a"))
    c.ret(170, 58, 470, 200, cor("e6cdb4"))
    c.tijolos(170, 58, 470, 200, cor("d8b4a0"), cor("c49d88"), cor("cfa892"), alt=7, larg=16, semente=2)
    c.ret(166, 52, 474, 58, cor("8a5634"))
    c.ret(296, 128, 344, 200, cor("8a5634"))          # porta dos fundos, aberta e iluminada
    c.ret(300, 132, 340, 200, cor("ffd98a"))
    c.lampadas.append((320, 168, 90, cor("ffcf7a"), 0.55))
    c.ret(372, 120, 430, 160, cor("ffd98a"))           # janela da cozinha
    c.borda(372, 120, 430, 160, cor("8a5634"))
    c.linha([(401, 120), (401, 160)], cor("8a5634"))
    c.lampadas.append((401, 140, 60, cor("ffcf7a"), 0.45))
    c.ret(204, 124, 262, 160, cor("5a6a8a"))           # janelinha do estoque, apagada
    c.borda(204, 124, 262, 160, cor("8a5634"))
    # faixa de pano da festa
    c.poli([(186, 68), (454, 68), (450, 94), (190, 94)], cor("fbf2dc"))
    c.linha([(186, 68), (454, 68)], cor("c8b890"))
    c.texto(320, 72, "ARRAIÁ DA DOCE DESTINO", cor("b8402a"), grande=True, centro=True)
    for kx in (186, 454):
        c.linha([(kx, 68), (kx + (6 if kx < 300 else -6), 52)], cor("5a4a3a"))
    # postes e bandeirinhas em três fileiras
    for px0 in (6, 630):
        c.ret(px0, 18, px0 + 4, 200, cor("5a4a3a"))
    for y, curva in ((22, 14), (40, 12), (58, 10)):
        c.bandeirinhas(8, 320, y, curva)
        c.bandeirinhas(320, 632, y, curva)
    for k in range(0, W, 32):
        c.lampadas.append((k + 16, 34, 34, cor("ffd98a"), 0.45))
    # barraquinhas encostadas nos muros
    def barraca(x0, x1, nome, c1, c2):
        for k, tx in enumerate(range(x0, x1, 10)):
            c.poli([(tx, 126), (min(x1, tx + 10), 126), (min(x1, tx + 10), 138), (tx, 138)], c1 if k % 2 else c2)
        c.ret(x0 + 4, 138, x0 + 7, 200, cor("8a5634"))
        c.ret(x1 - 7, 138, x1 - 4, 200, cor("8a5634"))
        c.madeira(x0, 172, x1, 200, cor("a86b45"), cor("7a4a30"), cor("c48a5c"), tabua=12, horizontal=True)
        c.ret(x0 + 10, 144, x1 - 10, 158, cor("fbf7ee"))
        c.texto((x0 + x1) // 2, 147, nome, cor("8a3a2a"), centro=True)
        c.lampadas.append(((x0 + x1) // 2, 150, 60, cor("ffcf7a"), 0.5))
    barraca(14, 104, "CORREIO", cor("e8506e"), cor("fff4e0"))
    barraca(484, 562, "QUENTÃO", cor("f2c14e"), cor("b8402a"))
    barraca(562, 634, "BINGO", cor("9b6bc2"), cor("fff4e0"))
    for k in range(4):
        c.coracao(24 + k * 18, 182)
    # portão de madeira com o espantalho na entrada
    c.ret(112, 118, 166, 200, cor("6b4a2a"))
    for gx in range(114, 166, 8):
        c.ret(gx, 122, gx + 5, 200, cor("9a6a3a"))
    c.linha([(112, 150), (166, 150)], cor("5a3a1a"), 2)
    c.linha([(140, 138), (140, 200)], cor("7a5a2a"), 2)
    c.linha([(126, 158), (154, 158)], cor("7a5a2a"), 2)
    c.ret(132, 154, 148, 182, cor("c0503a"))
    c.elipse(133, 138, 147, 154, cor("d9c08a"), cor("8a6a3a"))
    c.poli([(126, 140), (154, 140), (146, 132), (134, 132)], cor("e8c050"))
    c.px(137, 145, cor("3a2a1a"))
    c.px(143, 145, cor("3a2a1a"))
    for k in range(5):
        c.linha([(126 + k, 158), (123 + k, 164)], cor("e8c050"))
    # chão de terra batida com serragem
    c.ret(0, 200, W - 1, H - 1, cor("8a6a4a"))
    rnd = random.Random(14)
    for _ in range(900):
        x, y = rnd.randint(0, W - 1), rnd.randint(201, H - 1)
        c.px(x, y, cor("a8865e") if rnd.random() < 0.6 else cor("745638"))
    for _ in range(160):
        x, y = rnd.randint(0, W - 1), rnd.randint(204, H - 1)
        c.px(x, y, cor("e8d4a0"))
    # fogueira cenográfica: lenha empilhada, papel celofane e uma lâmpada dentro
    fx = 560
    for k in range(5):
        c.linha([(fx - 34 + k * 4, 254), (fx + 10 + k * 4, 224 + k * 2)], cor("6b3f26"), 4)
        c.linha([(fx + 34 - k * 4, 254), (fx - 10 - k * 4, 224 + k * 2)], cor("7a4a30"), 4)
    for pts, cel in (([(fx - 24, 238), (fx - 14, 208), (fx - 6, 222), (fx, 192), (fx + 8, 216), (fx + 14, 202), (fx + 24, 238)], "e8402a"),
                     ([(fx - 14, 238), (fx - 6, 216), (fx, 204), (fx + 6, 218), (fx + 14, 238)], "f28a2a"),
                     ([(fx - 6, 238), (fx, 218), (fx + 6, 238)], "f2d040")):
        c.poli(pts, cor(cel))
        c.linha(pts + [pts[0]], mistura(cor(cel), cor("ffffff"), 0.45))
    c.lampadas.append((fx, 222, 190, cor("ff9a4a"), 0.65))
    c.sombrear(0, 200, W - 1, 214, 0.25)
    return c.finalizar()


LUGARES = {
    "padaria": (padaria, ["manha", "tarde", "noite"]),
    "rua": (rua, ["manha", "tarde", "noite"]),
    "lanhouse": (lanhouse, ["tarde", "noite"]),
    "floricultura": (floricultura, ["manha", "tarde"]),
    "casa_b3nny": (casa_b3nny, ["manha", "noite"]),
    "caixa": (caixa, ["manha", "tarde"]),
    "cozinha": (cozinha, ["tarde"]),
    "bar_tiao": (bar_tiao, ["noite"]),
    "arraia": (arraia, ["noite"]),
}


def main():
    args = sys.argv[1:]
    previa = None
    if "--previa" in args:
        i = args.index("--previa")
        previa = args[i + 1]
        del args[i:i + 2]
    os.makedirs(DESTINO, exist_ok=True)
    so_mapa = args == ["mapa"]
    if not args or "mapa" in args:
        img = mapa_bairro()
        img.save(os.path.join(RAIZ, "assets", "ui", "mapa_bairro.png"))
        if previa:
            os.makedirs(previa, exist_ok=True)
            img.save(os.path.join(previa, "mapa_bairro.png"))
        print("mapa_bairro.png")
        args = [x for x in args if x != "mapa"]
    if so_mapa:
        return
    for lugar in args or LUGARES:
        funcao, horas = LUGARES[lugar]
        for hora in horas:
            img = funcao(hora)
            nome = "%s_%s.png" % (lugar, hora)
            img.save(os.path.join(DESTINO, nome))
            if previa:
                os.makedirs(previa, exist_ok=True)
                img.save(os.path.join(previa, nome))
            print(nome)


if __name__ == "__main__":
    main()
