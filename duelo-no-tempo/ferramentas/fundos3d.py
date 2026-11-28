"""Cenarios de batalha modelados em 3D e convertidos em pixel art (estilo Dead Cells).

480x270 (exibidos em 2x). Camera em perspectiva, luz principal + luzes
pontuais quentes (tochas, lampioes), luar frio, nevoa por distancia, texturas
procedurais (tijolos, ladrilhos) e pos-processo 2D (ceu, brilhos, feixes,
vinheta, pontilhado leve).
"""
import numpy as np
from PIL import Image
from render3d import (Scene, Group, Sphere, Ellipsoid, Capsule, Box, Torus, Cyl, Cone,
                      Repeat, Fluted, Plane, PCam, render_cena, nv, roty, rotx, rotz, frame_y)
from bonecos import Shell, HalfSpace, TriPrism
from pixel import hexc

W, H = 480, 270


class Union:
    def __init__(self, *prims):
        self.prims = prims

    def d(self, P):
        d = self.prims[0].d(P)
        for p in self.prims[1:]:
            d = np.minimum(d, p.d(P))
        return d


def C(h):
    return np.array(hexc(h)[:3], float)


# ---------------------------------------------------------------- ceus
def ceu_degrade(cores, estrelas=0, seed=1, lua=None, sol=None, nebulosa=None):
    """cores: lista [(y_frac, hex)]. Retorna funcao (xs, ys) -> rgb."""
    rng = np.random.RandomState(seed)
    est = set()
    for _ in range(estrelas):
        est.add((rng.randint(0, W), rng.randint(0, int(H * 0.6))))

    def fn(xs, ys):
        f = ys / H
        out = np.zeros((len(xs), 3))
        pts = sorted(cores)
        for k in range(len(pts) - 1):
            y0, c0 = pts[k]
            y1, c1 = pts[k + 1]
            m = (f >= y0) & (f <= y1)
            tt = ((f[m] - y0) / max(1e-6, y1 - y0))[:, None]
            out[m] = C(c0) * (1 - tt) + C(c1) * tt
        out[f > pts[-1][0]] = C(pts[-1][1])
        if nebulosa:
            cx, cy, r, cor = nebulosa
            d = np.sqrt((xs - cx) ** 2 + ((ys - cy) * 1.6) ** 2) / r
            n = np.sin(xs * 0.07 + ys * 0.11) * 0.25 + np.sin(xs * 0.031 - ys * 0.05) * 0.25
            k = np.clip(1 - d + n * 0.5, 0, 1) ** 2 * 0.55
            out = out * (1 - k[:, None]) + C(cor) * k[:, None]
        if sol:
            cx, cy, r, cor = sol
            d = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2)
            out[d < r] = C(cor)
            k = np.clip(1 - (d - r) / (r * 5), 0, 1) ** 2 * 0.6
            out = out * (1 - k[:, None]) + C(cor) * k[:, None]
        if lua:
            cx, cy, r = lua
            d = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2)
            dd = np.sqrt((xs - cx - r * 0.45) ** 2 + (ys - cy + r * 0.2) ** 2)
            disco = d < r
            out[disco] = C('#f4f0dc')
            out[disco & (dd < r * 0.92)] = C('#d8d4c4')
            k = np.clip(1 - (d - r) / (r * 4), 0, 1) ** 2 * 0.35
            out = out * (1 - k[:, None]) + C('#a8c8ff') * k[:, None]
        for (x, y) in est:
            m = (xs == x) & (ys == y)
            out[m] = C('#ffffff') * 0.9
        return out
    return fn


# ---------------------------------------------------------------- texturas
def tex_ladrilho(tam=8.0, rej=0.5, escuro=0.82):
    def fn(p, n):
        if abs(n[1]) > 0.6:
            a, b = p[0], p[2]
        elif abs(n[0]) > abs(n[2]):
            a, b = p[2], p[1]
        else:
            a, b = p[0], p[1]
        if (a % tam) < rej or (b % tam) < rej:
            return escuro
        h = (int(np.floor(a / tam)) * 31 + int(np.floor(b / tam)) * 17) % 5
        return 0.95 + h * 0.025
    return fn


def tex_tijolo(lx=6.0, ly=3.0, escuro=0.72):
    def fn(p, n):
        if abs(n[1]) > 0.7:
            return 1.0
        a = p[0] if abs(n[2]) > abs(n[0]) else p[2]
        row = int(np.floor(p[1] / ly))
        off = (row % 2) * lx / 2
        if (p[1] % ly) < 0.45 or ((a + off) % lx) < 0.45:
            return escuro
        h = (int(np.floor((a + off) / lx)) * 13 + row * 7) % 4
        return 0.94 + h * 0.03
    return fn


def tex_pedras(tam=4.0):
    def fn(p, n):
        a, b = p[0], p[2]
        i, j = np.floor(a / tam), np.floor(b / tam)
        fa, fb = a / tam - i, b / tam - j
        d = min(fa, fb, 1 - fa, 1 - fb)
        h = ((int(i) * 73 + int(j) * 37) % 7) / 7.0
        return 0.70 if d < 0.08 else 0.9 + h * 0.15
    return fn


def tex_estante(tam_x=4.0, tam_y=5.0):
    def fn(p, n):
        a = p[0] if abs(n[2]) > abs(n[0]) else p[2]
        fx, fy = (a % tam_x) / tam_x, (p[1] % tam_y) / tam_y
        if fx < 0.12 or fy < 0.12:
            return 0.62
        if (fx - 0.55) ** 2 + (fy - 0.55) ** 2 < 0.09:
            return 1.45
        return 0.55
    return fn


def tex_arcadas(rt, passo_ang=24, faixa=7.0):
    def fn(p, n):
        y = p[1] % faixa
        ang = np.degrees(np.arctan2(p[2] - rt[1], p[0] - rt[0])) % passo_ang
        if y < 0.7:
            return 0.75
        if y > faixa * 0.35 and (abs(ang - passo_ang / 2) < passo_ang * 0.28):
            return 0.62
        return 1.05
    return fn


# ---------------------------------------------------------------- pos-processo
def pos(img, glows=(), feixes=(), vinheta=0.55, niveis=48):
    a = img.astype(float)
    ys, xs = np.mgrid[0:H, 0:W]
    for (x, y, r, cor, f) in glows:
        d = np.sqrt((xs - x) ** 2 + (ys - y) ** 2) / r
        k = np.clip(1 - d, 0, 1) ** 2 * f
        k = np.floor(k * 6) / 6
        a += k[..., None] * C(cor) * 0.8
    for (x0, x1, incl, cor, f) in feixes:
        xx = xs - ys * incl
        dentro = (xx >= x0) & (xx <= x1)
        borda = np.clip(np.minimum(xx - x0, x1 - xx) / max(1, (x1 - x0) / 2), 0, 1)
        k = dentro * borda * (1 - ys / H) * f
        k = np.floor(k * 5) / 5
        a += k[..., None] * C(cor)
    d = np.sqrt(((xs - W / 2) / (W / 2)) ** 2 + ((ys - H / 2) / (H / 2)) ** 2)
    a *= (1 - np.clip((d - 0.6) / 0.7, 0, 1) * vinheta)[..., None]
    q = 255.0 / niveis
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5
    a = a + bayer[ys % 4, xs % 4][..., None] * q * 0.8
    a = np.round(a / q) * q
    return np.clip(a, 0, 255).astype(np.uint8)


def proj(cam, p):
    r = cam.project(p)
    return (r[0], r[1]) if r else (-999, -999)


# =====================================================================
#  CENAS
# =====================================================================
def braseiro(sc, x, z, luzes, emis):
    for ang in (0, 120, 240):
        a = np.radians(ang)
        sc.add(Group([(Capsule((x, 0, z), (x + np.sin(a) * 2.2, 7, z + np.cos(a) * 2.2), 0.35), 'bronze')]))
    sc.add(Group([(Shell(Sphere((x, 9, z), 3.0), 0.35), 'bronze')], cuts=[HalfSpace((0, 1, 0), 9.5)]))
    sc.add(Group([(Ellipsoid((x, 10.5, z), (2.0, 2.8, 2.0)), 'fogo'), (Ellipsoid((x + 0.6, 12.2, z), (1.0, 2.0, 1.0)), 'fogo2')], k=0.6))
    luzes.append(((x, 13, z), '#ff9a3a', 34, 1.6))
    emis.update({'fogo', 'fogo2'})


def oliveira(sc, x, z, s=1.0):
    sc.add(Group([(Capsule((x, 0, z), (x + 1 * s, 8 * s, z), 1.0 * s, 0.7 * s), 'tronco'),
                  (Capsule((x + 1 * s, 8 * s, z), (x - 2 * s, 12 * s, z), 0.7 * s, 0.4 * s), 'tronco'),
                  (Capsule((x + 1 * s, 8 * s, z), (x + 4 * s, 11 * s, z + 1), 0.6 * s, 0.4 * s), 'tronco')], k=0.8))
    blobs = [(-2, 13, 0, 4.2), (3, 13, 1, 4.0), (0, 16, 0, 4.4), (5, 11, -1, 3.0), (-4, 11, 1, 3.0)]
    sc.add(Group([(Sphere((x + bx * s, by * s, z + bz * s), r * s), 'oliva') for bx, by, bz, r in blobs], k=2.0 * s))


def grecia():
    sc = Scene()
    pal = dict(marmore='#e8e0d0', chao='#cfc2aa', bronze='#a8742e', fogo='#ffd36a', fogo2='#ffffff',
               tronco='#6b5038', oliva='#6f8a4c', morro='#5a3a4a', telhado='#b8644a', mar='#3a4a7a')
    luzes, emis = [], set()
    sc.add(Group([(Plane(0), 'chao')]))
    sc.add(Group([(Box((0, 1.0, 74), (70, 1.0, 14)), 'marmore'), (Box((0, 3.0, 78), (66, 1.0, 10)), 'marmore')]))
    sc.add(Group([(Repeat(Fluted((0, 19, 80), 2.3, 15), 0, 12, 10, -54), 'marmore')]))
    sc.add(Group([(Box((0, 35.5, 80), (60, 1.6, 3.6)), 'marmore'), (Box((0, 38.6, 80), (60, 1.5, 3.4)), 'marmore')]))
    sc.add(Group([(TriPrism((0, 40, 80), (-62, 0), (62, 0), (0, 11), 3.5), 'telhado')]))
    sc.add(Group([(Repeat(Box((0, 36, 76.2), (1.6, 1.0, 0.4)), 0, 8, 15, -56), 'marmore')]))
    # coluna quebrada e tambor caido
    sc.add(Group([(Fluted((-36, 5, 26), 2.4, 5), 'marmore')]))
    sc.add(Group([(Cyl((-27, 2.3, 22), 2.3, 3.0, frame_y((1, 0, 0.4))), 'marmore')]))
    sc.add(Group([(Fluted((38, 9, 34), 2.4, 9), 'marmore'), (Box((38, 18.6, 34), (3.4, 0.8, 3.4)), 'marmore')], k=0.5))
    braseiro(sc, -18, 30, luzes, emis)
    braseiro(sc, 20, 30, luzes, emis)
    oliveira(sc, -52, 58)
    oliveira(sc, 56, 50, 1.2)
    for (x, z, rx, ry) in ((-220, 520, 260, 90), (180, 600, 300, 120), (20, 700, 260, 70)):
        sc.add(Group([(Ellipsoid((x, -20, z), (rx, ry, 60)), 'morro')]))
    sc.add(Group([(Box((0, -0.2, 400), (900, 0.3, 200)), 'mar')]))
    cam = PCam(W, H, (0, 14, -34), (0, 15, 60), fov=52)
    ceu = ceu_degrade([(0, '#151432'), (0.35, '#4a2a5a'), (0.55, '#d86a48'), (0.62, '#f4a060')], estrelas=40,
                      sol=(372, 158, 12, '#ffe0a0'))
    tex = {'chao': tex_ladrilho(6, 0.35, 0.8), 'marmore': tex_ladrilho(9, 0.3, 0.9)}
    img, dep = render_cena(sc, cam, pal, sol_dir=(-0.45, 0.35, -0.82), sol_cor='#ffb070', amb_cor='#5a4a8a',
                           luzes=luzes, emissivo=emis, nevoa_cor='#e0806a', nevoa_ini=90, nevoa_fim=700,
                           nevoa_max=0.7, ceu=ceu, texturas=tex)
    gl = [(*proj(cam, (-18, 12, 30)), 34, '#ff8a2a', 1.0), (*proj(cam, (20, 12, 30)), 34, '#ff8a2a', 1.0)]
    return pos(img, gl)


def alexandria():
    sc = Scene()
    pal = dict(chao='#c9a66a', parede='#6a5a44', estante='#5a3a22', coluna='#d8c8a8', mesa='#6a4428',
               pergaminho='#ead9aa', janela='#bfe8ff', chama='#ffd36a', bronze='#a8742e', teto='#3a2c22')
    luzes, emis = [], {'janela', 'chama'}
    sc.add(Group([(Plane(0), 'chao')]))
    sc.add(Group([(Box((0, 40, 112), (120, 40, 4)), 'parede')]))
    sc.add(Group([(Box((0, 82, 60), (130, 2, 70)), 'teto')]))
    sc.add(Group([(Repeat(Box((0, 24, 104), (8.5, 24, 3.5)), 0, 22, 9, -88), 'estante')]))
    sc.add(Group([(Repeat(Fluted((0, 30, 100), 2.6, 30), 0, 22, 10, -99), 'coluna')]))
    sc.add(Group([(Repeat(Box((0, 66, 110.5), (5, 9, 2)), 0, 44, 5, -88), 'janela')]))
    for x in (-30, 30):
        sc.add(Group([(Box((x, 9, 50), (14, 0.8, 6)), 'mesa'), (Repeat(Box((0, 4.2, 50), (0.7, 4.2, 5)), 0, 26, 2, x - 13), 'mesa')]))
        sc.add(Group([(Capsule((x - 6, 10.6, 48), (x - 6, 10.6, 53), 1.0), 'pergaminho'), (Box((x + 4, 9.9, 50), (4, 0.2, 3), roty(0.3)), 'pergaminho')]))
        sc.add(Group([(Ellipsoid((x + 9, 11.2, 49), (1.4, 0.8, 1.0)), 'bronze')]))
        sc.add(Group([(Ellipsoid((x + 9, 12.6, 49), (0.5, 1.0, 0.5)), 'chama')]))
        luzes.append(((x + 9, 14, 49), '#ffae4a', 30, 1.5))
    cam = PCam(W, H, (0, 16, -30), (0, 26, 80), fov=56)
    tex = {'chao': tex_ladrilho(7, 0.35, 0.82), 'parede': tex_tijolo(7, 3.5, 0.78), 'estante': tex_estante(3.2, 5.0)}
    img, dep = render_cena(sc, cam, pal, sol_dir=(0.2, 0.6, -0.75), sol_cor='#9fd0ff', amb_cor='#2a4a5a',
                           luzes=luzes, emissivo=emis, nevoa_cor='#3a4a48', nevoa_ini=40, nevoa_fim=240,
                           nevoa_max=0.55, ceu=ceu_degrade([(0, '#0e1418'), (1, '#1a2226')]), texturas=tex)
    gl = [(*proj(cam, (-21, 12.6, 49)), 30, '#ffae4a', 0.9), (*proj(cam, (39, 12.6, 49)), 30, '#ffae4a', 0.9)]
    fx = []
    for k in range(5):
        p = proj(cam, (-88 + k * 44, 66, 110))
        fx.append((p[0] - 10, p[0] + 10, -0.25 if p[0] > W / 2 else 0.25, '#7fc8ff', 0.28))
    return pos(img, gl, fx)


def bagda():
    sc = Scene()
    pal = dict(chao='#2f6f86', parede='#e6dcc4', domo='#3f8aa0', ouro='#e2b84a', agua='#7fd8ff', pedra='#d9c9a6',
               lanterna='#ffd27a', corrente='#4a3a2a', tronco='#7a5a3a', palma='#3f7a4a', mosaico='#1f5a72')
    luzes, emis = [], {'lanterna', 'agua'}
    sc.add(Group([(Plane(0), 'chao')]))
    arco = Union(Box((0, 10, 70), (6.5, 10, 6)), Cyl((0, 20, 70), 6.5, 6, frame_y((0, 0, 1), (0, 1, 0))))
    sc.add(Group([(Box((0, 18, 70), (110, 18, 3)), 'parede')], cuts=[Repeat(arco, 0, 22, 10, -99)]))
    sc.add(Group([(Box((0, 37, 70), (112, 1.5, 3.6)), 'ouro')]))
    sc.add(Group([(Box((0, 2.5, 70), (110, 2.5, 3.4)), 'mosaico')]))
    for (x, z, r) in ((-60, 220, 26), (40, 260, 34), (130, 230, 20)):
        sc.add(Group([(Cyl((x, 30, z), r, 30), 'pedra'), (Ellipsoid((x, 60, z), (r, r * 1.1, r)), 'domo')], k=2))
    sc.add(Group([(Cyl((95, 60, 200), 5, 60), 'pedra'), (Torus((95, 100, 200), 6.5, 1.2, frame_y((0, 1, 0))), 'ouro'),
                  (Cone((95, 126, 200), 6, 5, 0.5), 'domo')], k=0.5))
    sc.add(Group([(Cyl((-22, 2.4, 34), 9, 2.4), 'pedra')], cuts=[Cyl((-22, 3.5, 34), 8, 2.4)]))
    sc.add(Group([(Cyl((-22, 3.0, 34), 8.2, 0.6), 'agua')]))
    for x in (-40, 0, 40):
        sc.add(Group([(Capsule((x, 60, 50), (x, 33, 50), 0.25), 'corrente')]))
        sc.add(Group([(Ellipsoid((x, 30, 50), (2.2, 3.2, 2.2)), 'lanterna')]))
        luzes.append(((x, 29, 48), '#ffb04a', 34, 1.6))
    for (x, z) in ((52, 36), (-62, 40)):
        sc.add(Group([(Capsule((x, 0, z), (x + 2, 14, z), 1.1, 0.8), 'tronco'), (Capsule((x + 2, 14, z), (x + 1, 26, z), 0.8, 0.6), 'tronco')], k=0.6))
        folhas = []
        top = np.array([x + 1, 26, z])
        for k in range(8):
            a = np.radians(k * 45)
            d = np.array([np.sin(a), 0, np.cos(a)])
            folhas += [(Capsule(top, top + d * 6 + np.array([0, 2, 0]), 0.9, 1.1), 'palma'),
                       (Capsule(top + d * 6 + np.array([0, 2, 0]), top + d * 11 + np.array([0, -3, 0]), 1.1, 0.2), 'palma')]
        sc.add(Group(folhas, k=0.6))
    cam = PCam(W, H, (0, 15, -30), (0, 24, 80), fov=54)
    tex = {'chao': tex_ladrilho(5, 0.3, 0.7), 'parede': tex_tijolo(8, 4, 0.86)}
    ceu = ceu_degrade([(0, '#070c24'), (0.5, '#16285a'), (0.7, '#2a4a7a')], estrelas=120, seed=5, lua=(410, 40, 13))
    img, dep = render_cena(sc, cam, pal, sol_dir=(-0.3, 0.6, -0.7), sol_cor='#9fc0ff', amb_cor='#1a2a5a',
                           luzes=luzes, emissivo=emis, nevoa_cor='#1f3a6a', nevoa_ini=80, nevoa_fim=420,
                           nevoa_max=0.7, ceu=ceu, texturas=tex)
    gl = [(*proj(cam, (x, 30, 50)), 30, '#ffb04a', 0.9) for x in (-40, 0, 40)]
    return pos(img, gl)


def pisa():
    sc = Scene()
    pal = dict(chao='#6a6058', torre='#ece4d2', casa='#c9a27a', telhado='#8a3a2a', janela='#ffc860', duomo='#e2d8c4',
               domo='#a88a6a', poco='#8a7a6a', lampiao='#ffd27a', poste='#2a2626')
    luzes, emis = [], {'janela', 'lampiao'}
    sc.add(Group([(Plane(0), 'chao')]))
    tilt = rotz(np.radians(-4.5))
    base = np.array([46, 0, 150])
    tiers = []
    for k in range(7):
        c = base + tilt.T @ np.array([0, 6 + k * 11, 0])
        tiers.append((Cyl(c, 13 if k < 6 else 10, 5.4, frame_y(tilt.T @ np.array([0, 1, 0])), rr=0.6), 'torre'))
        tiers.append((Torus(c + tilt.T @ np.array([0, 5.5, 0]), 13.4, 0.8, frame_y(tilt.T @ np.array([0, 1, 0]))), 'torre'))
    sc.add(Group(tiers, k=0.4))
    sc.add(Group([(Box((-70, 22, 200), (40, 22, 10)), 'duomo'), (TriPrism((-70, 44, 200), (-42, 0), (42, 0), (0, 14), 9), 'duomo'),
                  (Ellipsoid((-70, 52, 240), (22, 22, 22)), 'domo')], k=0.5))
    for (x, z, w, h) in ((-120, 90, 18, 26), (-92, 80, 14, 20), (110, 80, 16, 24), (138, 96, 18, 30)):
        sc.add(Group([(Box((x, h / 2, z), (w, h / 2, 8)), 'casa')]))
        sc.add(Group([(TriPrism((x, h, z), (-w - 1, 0), (w + 1, 0), (0, 7), 8.5), 'telhado')]))
        for j in (-1, 1):
            sc.add(Group([(Box((x + j * w * 0.45, h * 0.55, z - 8.2), (2.0, 2.6, 0.4)), 'janela')]))
    sc.add(Group([(Cyl((-30, 3, 40), 5.5, 3), 'poco')], cuts=[Cyl((-30, 4, 40), 4.4, 3)]))
    sc.add(Group([(Capsule((-35, 0, 40), (-35, 12, 40), 0.4), 'poste'), (Capsule((-25, 0, 40), (-25, 12, 40), 0.4), 'poste'),
                  (TriPrism((-30, 12, 40), (-7, 0), (7, 0), (0, 4), 3.5), 'telhado')]))
    for x in (-10, 26):
        sc.add(Group([(Capsule((x, 0, 30), (x, 16, 30), 0.45), 'poste')]))
        sc.add(Group([(Ellipsoid((x, 17.5, 30), (1.4, 1.8, 1.4)), 'lampiao')]))
        luzes.append(((x, 17, 28), '#ffb04a', 30, 1.5))
    cam = PCam(W, H, (0, 14, -40), (10, 30, 100), fov=56)
    ceu = ceu_degrade([(0, '#060a1e'), (0.55, '#1a2a52'), (0.7, '#3a4a72')], estrelas=110, seed=9, lua=(380, 44, 14))
    tex = {'chao': tex_pedras(3.0), 'casa': tex_tijolo(5, 2.5, 0.85), 'torre': tex_arcadas((46, 150))}
    img, dep = render_cena(sc, cam, pal, sol_dir=(0.55, 0.5, -0.6), sol_cor='#a8c8ff', amb_cor='#1a2550',
                           luzes=luzes, emissivo=emis, nevoa_cor='#2a3a62', nevoa_ini=80, nevoa_fim=380,
                           nevoa_max=0.65, ceu=ceu, texturas=tex)
    gl = [(*proj(cam, (x, 17.5, 30)), 26, '#ffb04a', 0.9) for x in (-10, 26)]
    return pos(img, gl)


def londres():
    sc = Scene()
    pal = dict(chao='#4a4a50', tijolo='#7a4a3a', janela='#ffc860', latao='#c99a3a', ferro='#3a3840', lampiao='#ffe08a',
               poste='#1e1e24', telhado='#2a2a34', base='#5a4a3a')
    luzes, emis = [], {'janela', 'lampiao'}
    sc.add(Group([(Plane(0), 'chao')]))
    for (x, z, w, h) in ((-95, 70, 30, 50), (-50, 110, 22, 60), (70, 100, 24, 66), (115, 70, 32, 48)):
        sc.add(Group([(Box((x, h / 2, z), (w, h / 2, 10)), 'tijolo')]))
        sc.add(Group([(Box((x, h + 1, z), (w + 1, 1.2, 11)), 'telhado'), (Box((x + w * 0.5, h + 6, z), (2.4, 6, 2.4)), 'tijolo')]))
        for j in range(3):
            for i in (-1, 0, 1):
                if (j + i + int(x)) % 3:
                    sc.add(Group([(Box((x + i * w * 0.55, 10 + j * 14, z - 10.2), (2.6, 3.6, 0.4)), 'janela')]))
    # maquina das diferencas
    eng = []
    for i in range(4):
        for k in range(7):
            eng.append((Cyl((-9 + i * 6, 8 + k * 3.4, 90), 2.8, 0.9, rr=0.3), 'latao'))
        eng.append((Capsule((-9 + i * 6, 5, 90), (-9 + i * 6, 32, 90), 0.4), 'ferro'))
    sc.add(Group(eng))
    sc.add(Group([(Box((0, 2.5, 90), (16, 2.5, 6)), 'base'), (Box((0, 33.5, 90), (16, 1, 5)), 'ferro')]))
    for x in (-34, 30):
        sc.add(Group([(Capsule((x, 0, 40), (x, 20, 40), 0.5), 'poste'), (Box((x, 21.5, 40), (1.8, 2, 1.8)), 'lampiao')]))
        luzes.append(((x, 21, 38), '#ffb050', 40, 1.7))
    cam = PCam(W, H, (0, 14, -30), (0, 26, 90), fov=56)
    ceu = ceu_degrade([(0, '#10141e'), (0.6, '#2c3440'), (0.75, '#4a5260')])
    tex = {'chao': tex_pedras(2.6), 'tijolo': tex_tijolo(4, 2, 0.75)}
    img, dep = render_cena(sc, cam, pal, sol_dir=(-0.3, 0.7, -0.6), sol_cor='#9fb0c8', amb_cor='#2a3240',
                           luzes=luzes, emissivo=emis, nevoa_cor='#5a6474', nevoa_ini=40, nevoa_fim=260,
                           nevoa_max=0.75, ceu=ceu, texturas=tex)
    gl = [(*proj(cam, (x, 21.5, 40)), 40, '#ffb050', 1.0) for x in (-34, 30)]
    return pos(img, gl)


def observatorio():
    sc = Scene()
    pal = dict(grama='#2a3a3a', pedra='#8a8aa0', domo='#b8bcc8', fenda='#0a0a14', latao='#c99a3a', janela='#ffc860',
               pinheiro='#1f3a34', tronco='#3a2a20', caminho='#6a6458')
    luzes, emis = [], {'janela'}
    sc.add(Group([(Plane(0), 'grama')]))
    sc.add(Group([(Ellipsoid((40, -40, 200), (140, 60, 120)), 'grama')]))
    obs_c = np.array([40, 20, 190])
    sc.add(Group([(Cyl(obs_c, 26, 20), 'pedra')]))
    sc.add(Group([(Ellipsoid(obs_c + np.array([0, 20, 0]), (27, 25, 27)), 'domo')],
                 cuts=[HalfSpace((0, -1, 0), -(obs_c[1] + 20)), Box(obs_c + np.array([0, 38, -16]), (3.2, 20, 14))]))
    sc.add(Group([(Capsule(obs_c + np.array([0, 30, -6]), obs_c + np.array([-8, 52, -26]), 3.2, 3.8), 'latao')]))
    sc.add(Group([(Box(obs_c + np.array([0, 9, -25.5]), (5, 9, 0.6)), 'janela'), (Box(obs_c + np.array([-16, 24, -20.5]), (2.4, 3, 0.4)), 'janela')]))
    luzes.append((tuple(obs_c + np.array([0, 10, -30])), '#ffb050', 50, 1.6))
    for (x, z, s) in ((-60, 90, 1.0), (-90, 140, 1.3), (110, 120, 1.1), (-30, 160, 0.9)):
        sc.add(Group([(Capsule((x, 0, z), (x, 6 * s, z), 1.2 * s), 'tronco')]))
        sc.add(Group([(Cone((x, 10 * s + k * 7 * s, z), 5 * s, 10 * s - k * 2.5 * s, 1.0 * s), 'pinheiro') for k in range(3)], k=1.0))
    sc.add(Group([(Box((14, 0.05, 90), (5, 0.3, 80), roty(0.25)), 'caminho')]))
    cam = PCam(W, H, (0, 16, -40), (20, 40, 120), fov=58)
    ceu = ceu_degrade([(0, '#03051a'), (0.6, '#141e4a'), (0.75, '#24306a')], estrelas=220, seed=13, lua=(70, 36, 12),
                      nebulosa=(250, 60, 120, '#7a4ad0'))
    tex = {'pedra': tex_tijolo(6, 3, 0.82)}
    img, dep = render_cena(sc, cam, pal, sol_dir=(0.6, 0.5, -0.6), sol_cor='#a8c8ff', amb_cor='#141e40',
                           luzes=luzes, emissivo=emis, nevoa_cor='#1a2450', nevoa_ini=80, nevoa_fim=420,
                           nevoa_max=0.6, ceu=ceu, texturas=tex)
    jan = proj(cam, tuple(obs_c + np.array([0, 9, -26])))
    return pos(img, [(jan[0], jan[1], 46, '#ffb050', 0.9)])


CENAS = {'grecia': grecia, 'alexandria': alexandria, 'bagda': bagda, 'pisa': pisa, 'londres': londres,
         'observatorio': observatorio}


def salvar(nome, path):
    img = CENAS[nome]()
    Image.fromarray(img, 'RGB').save(path)
