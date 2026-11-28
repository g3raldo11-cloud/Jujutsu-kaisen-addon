"""Moveis do hotel em 3D -> pixel art isometrica 2:1 (tile 64x32).

Camera: pitch 30 graus e yaw -45 (projecao 2:1 exata). 1 tile = 45.25 unidades.
Eixo u (tx) = +x do modelo, eixo v (ty) = +z do modelo, altura = y.
Ancora de cada sprite = vertice de cima do tile (u=0, v=0) no chao.
"""
import numpy as np
from render3d import (Scene, Group, Sphere, Ellipsoid, Capsule, Box, Torus, Cyl, Cone,
                      Camera, render, nv, rotx, roty, rotz, frame_y)
from bonecos import Shell, HalfSpace, TriPrism

S = 45.25
PITCH = 30.0
YAW = -45.0


def M(u, y, v):
    return np.array([u * S, y, v * S])


class Pyramid:
    """Piramide de base quadrada (lado 2a) e altura h, base em c."""

    def __init__(self, c, a, h):
        self.c, self.a, self.h = np.asarray(c, float), a, h

    def d(self, P):
        q = P - self.c
        y = q[:, 1]
        k = 1 - np.clip(y / self.h, 0, 1)
        r = self.a * k
        dx = np.maximum(np.abs(q[:, 0]), np.abs(q[:, 2])) - r
        dx *= 0.7
        dy = np.maximum(-y, y - self.h)
        return np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2)


def G(items, k=0.0, cuts=(), name=''):
    return Group(items, k=k, cuts=cuts, name=name)


Y = frame_y((0, 1, 0))
ZUP = frame_y((0, 0, 1), (0, 1, 0))
XUP = frame_y((1, 0, 0), (0, 1, 0))


# =====================================================================
#  CATALOGO  (cada funcao recebe Scene e paleta; retorna (w, d, altura_max))
# =====================================================================
def balcao(sc, p):
    p.update(madeira='#7a4a2e', marmore='#ece6dc', ouro='#e2b84a', livro='#2c5f8a', painel='#5e3620')
    sc.add(G([(Box(M(1.0, 21, 0.5), (0.9 * S, 21, 0.34 * S), rr=1.5), 'madeira')], name='corpo'))
    for uu in (0.45, 1.0, 1.55):
        sc.add(G([(Box(M(uu, 20, 0.84), (0.22 * S, 13, 1.2), rr=0.8), 'painel')], name='painel'))
    sc.add(G([(Box(M(1.0, 43.5, 0.5), (0.96 * S, 2.4, 0.40 * S), rr=1.0), 'marmore')], name='tampo'))
    sc.add(G([(Sphere(M(1.55, 47.5, 0.55), 3.4), 'ouro'), (Cyl(M(1.55, 46.4, 0.55), 4.2, 0.6, Y), 'ouro')], k=0.6, name='sino'))
    sc.add(G([(Box(M(0.55, 47.0, 0.5), (6.5, 1.2, 8.5), roty(0.3), rr=0.4), 'livro')], name='livro'))
    return 2, 1, 52


def sofa(sc, p):
    p.update(veludo='#b23a48', madeira='#5e3620', ouro='#d9b04a')
    sc.add(G([(Box(M(1.0, 11, 0.55), (0.88 * S, 8, 0.36 * S), rr=4), 'veludo')], name='assento'))
    sc.add(G([(Box(M(1.0, 25, 0.18), (0.88 * S, 15, 0.13 * S), rr=4), 'veludo')], name='encosto'))
    for uu in (0.13, 1.87):
        sc.add(G([(Box(M(uu, 17, 0.52), (0.11 * S, 11, 0.38 * S), rr=4), 'veludo')], name='braco'))
    for uu in (0.55, 1.45):
        sc.add(G([(Box(M(uu, 20, 0.52), (0.36 * S, 3, 0.30 * S), rr=3), 'veludo')], name='almofada'))
    for uu, vv in ((0.15, 0.85), (1.85, 0.85)):
        sc.add(G([(Cyl(M(uu, 2, vv), 2.2, 2.5, Y), 'madeira')], name='pe'))
    return 2, 1, 42


def poltrona(sc, p):
    p.update(veludo='#2f6f86', madeira='#5e3620')
    sc.add(G([(Box(M(0.5, 11, 0.55), (0.36 * S, 8, 0.34 * S), rr=4), 'veludo')], name='assento'))
    sc.add(G([(Box(M(0.5, 25, 0.18), (0.36 * S, 15, 0.12 * S), rr=4), 'veludo')], name='encosto'))
    for uu in (0.12, 0.88):
        sc.add(G([(Box(M(uu, 17, 0.52), (0.09 * S, 10, 0.36 * S), rr=3.5), 'veludo')], name='braco'))
    return 1, 1, 42


def planta(sc, p):
    p.update(vaso='#c0643a', terra='#4a3020', folha='#3f9a4a', tronco='#7a5a32')
    sc.add(G([(Cone(M(0.5, 10, 0.5), 10, 9.5, 12.5), 'vaso')], name='vaso'))
    sc.add(G([(Cyl(M(0.5, 19.6, 0.5), 11.0, 0.8, Y), 'terra')], name='terra'))
    sc.add(G([(Capsule(M(0.5, 19, 0.5), M(0.52, 46, 0.5), 2.6, 1.8), 'tronco')], name='tronco'))
    folhas = []
    top = M(0.52, 47, 0.5)
    for k in range(8):
        a = np.radians(k * 45 + 10)
        d = np.array([np.sin(a), 0, np.cos(a)])
        mid = top + d * 12 + np.array([0, 3, 0])
        end = top + d * 22 + np.array([0, -8, 0])
        folhas += [(Capsule(top, mid, 2.6, 3.2), 'folha'), (Capsule(mid, end, 3.2, 0.8), 'folha')]
    sc.add(G(folhas, k=1.5, name='folhas'))
    return 1, 1, 64


def luminaria(sc, p):
    p.update(metal='#3a3440', luz='#ffe9a8', ouro='#d9b04a')
    sc.add(G([(Cyl(M(0.5, 1.5, 0.5), 8, 1.5, Y, rr=0.8), 'metal')], name='base'))
    sc.add(G([(Capsule(M(0.5, 2, 0.5), M(0.5, 62, 0.5), 1.4), 'ouro')], name='haste'))
    sc.add(G([(Shell(Cone(M(0.5, 66, 0.5), 7, 11, 6.5), 0.8), 'luz')], cuts=[HalfSpace((0, -1, 0), -73)], name='cupula'))
    return 1, 1, 76


def mesa_centro(sc, p):
    p.update(madeira='#6a3f26', tampo='#8a5a36', vaso='#e8e6f0', flor='#e0485a', folha='#3f9a4a')
    sc.add(G([(Cyl(M(0.5, 17, 0.5), 15, 1.6, Y, rr=0.8), 'tampo')], name='tampo'))
    sc.add(G([(Cyl(M(0.5, 8, 0.5), 2.2, 8, Y), 'madeira'), (Cyl(M(0.5, 1, 0.5), 7, 1, Y, rr=0.5), 'madeira')], k=1, name='pe'))
    sc.add(G([(Ellipsoid(M(0.5, 23, 0.5), (4.4, 5.6, 4.4)), 'vaso')], name='vaso'))
    fl = []
    for k in range(5):
        a = np.radians(k * 72)
        c = M(0.5, 31, 0.5) + np.array([np.sin(a) * 3.0, np.cos(a * 2) * 1.0, np.cos(a) * 3.0])
        fl.append((Sphere(c, 2.4), 'flor'))
    sc.add(G(fl, k=1.0, name='flores'))
    return 1, 1, 36


def estatua_infinito(sc, p):
    p.update(pedra='#d8d2c8', ouro='#f0c040')
    sc.add(G([(Box(M(0.5, 9, 0.5), (0.34 * S, 9, 0.34 * S), rr=1.2), 'pedra'),
              (Box(M(0.5, 19, 0.5), (0.30 * S, 1.6, 0.30 * S), rr=0.8), 'pedra')], name='pedestal'))
    rot = frame_y((0.0, 0, 1.0), (0, 1, 0)) @ roty(0)
    rot = frame_y((1, 0, 1), (0, 1, 0))
    c = M(0.5, 34, 0.5)
    off = nv(np.array([1, 0, -1])) * 6.5
    sc.add(G([(Torus(c + off, 6.0, 1.9, rot), 'ouro'), (Torus(c - off, 6.0, 1.9, rot), 'ouro')], k=1.2, name='infinito'))
    return 1, 1, 46


def coluna(sc, p):
    p.update(marmore='#ece8de')
    sc.add(G([(Box(M(0.5, 3, 0.5), (0.36 * S, 3, 0.36 * S), rr=1), 'marmore')], name='base'))
    sc.add(G([(Cyl(M(0.5, 8, 0.5), 12.5, 2.2, Y, rr=1.0), 'marmore')], name='toro'))
    sc.add(G([(Cone(M(0.5, 52, 0.5), 42, 10.5, 9.0), 'marmore')], name='fuste'))
    sc.add(G([(Cyl(M(0.5, 96, 0.5), 12, 2.4, Y, rr=1.0), 'marmore'), (Box(M(0.5, 100.5, 0.5), (0.34 * S, 2.6, 0.34 * S), rr=0.8), 'marmore')], k=1.2, name='capitel'))
    return 1, 1, 104


def anfora(sc, p):
    p.update(barro='#c4693a', preto='#2a2020')
    sc.add(G([(Ellipsoid(M(0.5, 18, 0.5), (11, 14, 11)), 'barro'), (Cone(M(0.5, 3, 0.5), 3, 5, 7), 'barro'),
              (Cyl(M(0.5, 36, 0.5), 4.2, 5, Y), 'barro'), (Torus(M(0.5, 41, 0.5), 5.2, 1.3, Y), 'barro')], k=3, name='corpo'))
    sc.add(G([(Torus(M(0.5, 22, 0.5), 10.6, 1.4, Y), 'preto'), (Torus(M(0.5, 14, 0.5), 10.4, 1.0, Y), 'preto')], name='faixas'))
    for s in (-1, 1):
        sc.add(G([(Torus(M(0.5, 32, 0.5) + np.array([s * 7.5, 0, 0]), 4.2, 1.0, ZUP), 'barro')], cuts=[Box(M(0.5, 32, 0.5), (6.0, 10, 10))], name='alca'))
    return 1, 1, 46


def oliveira(sc, p):
    p.update(vaso='#b85c34', tronco='#6b5038', folha='#7f9a5c', fruto='#3a3a5a')
    sc.add(G([(Cone(M(0.5, 8, 0.5), 8, 9.5, 12), 'vaso')], name='vaso'))
    sc.add(G([(Capsule(M(0.5, 15, 0.5), M(0.45, 32, 0.52), 3.2, 2.4), 'tronco'),
              (Capsule(M(0.45, 32, 0.52), M(0.35, 46, 0.5), 2.4, 1.6), 'tronco'),
              (Capsule(M(0.45, 32, 0.52), M(0.62, 44, 0.45), 2.2, 1.4), 'tronco')], k=1.5, name='tronco'))
    blobs = [((0.3, 50, 0.5), 9), ((0.62, 50, 0.45), 9), ((0.48, 58, 0.5), 9.5), ((0.45, 46, 0.7), 7), ((0.55, 47, 0.25), 7)]
    sc.add(G([(Sphere(M(*c), r), 'folha') for c, r in blobs], k=4, name='copa'))
    return 1, 1, 70


def banco_marmore(sc, p):
    p.update(marmore='#e6e1d6')
    sc.add(G([(Box(M(1.0, 16, 0.5), (0.86 * S, 3, 0.28 * S), rr=1.2), 'marmore')], name='tampo'))
    for uu in (0.3, 1.7):
        sc.add(G([(Box(M(uu, 7, 0.5), (0.1 * S, 7, 0.24 * S), rr=1), 'marmore')], name='pe'))
    return 2, 1, 22


def banheira(sc, p):
    p.update(marmore='#e8e2d6', agua='#4fb8e8', ouro='#e2b84a', espuma='#f4fbff')
    tub = Box(M(1.0, 13, 0.5), (0.86 * S, 13, 0.36 * S), rr=6)
    inner = Box(M(1.0, 18, 0.5), (0.76 * S, 12, 0.27 * S), rr=5)
    sc.add(G([(tub, 'marmore')], cuts=[inner], name='banheira'))
    sc.add(G([(Box(M(1.0, 20, 0.5), (0.77 * S, 0.6, 0.28 * S), rr=0.3), 'agua')], name='agua'))
    sc.add(G([(Sphere(M(0.6, 21, 0.45), 3.2), 'espuma'), (Sphere(M(0.75, 21, 0.6), 2.4), 'espuma'),
              (Sphere(M(1.3, 21, 0.4), 2.8), 'espuma')], k=1.2, name='espuma'))
    for uu, vv in ((0.2, 0.2), (1.8, 0.2), (0.2, 0.8), (1.8, 0.8)):
        sc.add(G([(Sphere(M(uu, 2.5, vv), 3), 'ouro')], name='pe'))
    return 2, 1, 30


def piramide(sc, p):
    p.update(areia='#e0bf78', madeira='#7a5232', pedra='#c9a35e', sombra='#5a4a3a')
    sc.add(G([(Box(M(0.5, 4, 0.5), (0.4 * S, 4, 0.4 * S), rr=1), 'madeira')], name='base'))
    sc.add(G([(Pyramid(M(0.42, 8, 0.42), 12, 22), 'areia')], name='piramide'))
    sc.add(G([(Capsule(M(0.8, 8, 0.8), M(0.8, 22, 0.8), 0.9), 'pedra')], name='gnomon'))
    return 1, 1, 32


def mesa_areia(sc, p):
    p.update(madeira='#7a5232', areia='#ecd08e', risco='#9a7a48')
    sc.add(G([(Box(M(0.5, 16, 0.5), (0.4 * S, 4, 0.4 * S), rr=1), 'madeira')], cuts=[Box(M(0.5, 20, 0.5), (0.34 * S, 2.5, 0.34 * S))], name='moldura'))
    sc.add(G([(Box(M(0.5, 18.6, 0.5), (0.35 * S, 0.5, 0.35 * S)), 'areia')], name='areia'))
    sc.add(G([(Torus(M(0.45, 19.3, 0.5), 7, 0.55, Y), 'risco'), (Torus(M(0.6, 19.3, 0.45), 4, 0.55, Y), 'risco'),
              (Capsule(M(0.25, 19.3, 0.75), M(0.75, 19.3, 0.75), 0.55), 'risco')], name='riscos'))
    for uu, vv in ((0.15, 0.15), (0.85, 0.15), (0.15, 0.85), (0.85, 0.85)):
        sc.add(G([(Box(M(uu, 6, vv), (1.8, 6, 1.8)), 'madeira')], name='perna'))
    return 1, 1, 24


def _estante(sc, p, front, kind='livros'):
    """front='u' (encostada na parede esquerda, frente para +u) ou 'v' (parede direita)."""
    p.update(madeira='#6a4026', fundo='#3e2416', l1='#a33a3a', l2='#2f6a9a', l3='#3f8a4a', l4='#d9a441',
             l5='#7a4aa0', pergaminho='#ead9aa', ponta='#b08a50')
    if front == 'u':
        c = M(0.24, 46, 0.5)
        half = (0.22 * S, 46, 0.46 * S)
    else:
        c = M(0.5, 46, 0.24)
        half = (0.46 * S, 46, 0.22 * S)
    corpo = Box(c, half, rr=1.2)
    cuts = []
    shelf_ys = (14, 36, 58, 80)
    for yy in shelf_ys:
        if front == 'u':
            cuts.append(Box(M(0.30, yy + 1, 0.5), (0.22 * S, 9.5, 0.41 * S)))
        else:
            cuts.append(Box(M(0.5, yy + 1, 0.30), (0.41 * S, 9.5, 0.22 * S)))
    sc.add(G([(corpo, 'madeira')], cuts=cuts, name='estante'))
    cores = ['l1', 'l2', 'l3', 'l4', 'l5']
    rng = np.random.RandomState(7 if front == 'u' else 11)
    for si, yy in enumerate(shelf_ys):
        if kind == 'pergaminhos':
            for k in range(5):
                t = -0.32 + k * 0.16
                for row in range(2):
                    if front == 'u':
                        a = M(0.08, yy - 4 + row * 5.6, 0.5 + t)
                        b = a + np.array([0.34 * S, 0, 0])
                    else:
                        a = M(0.5 + t, yy - 4 + row * 5.6, 0.08)
                        b = a + np.array([0, 0, 0.34 * S])
                    sc.add(G([(Capsule(a, b, 2.6), 'pergaminho')], name='rolo'))
        else:
            t = -0.38
            while t < 0.36:
                w = rng.uniform(0.045, 0.07)
                hgt = rng.uniform(7, 9.5)
                cor = cores[rng.randint(0, 5)]
                if front == 'u':
                    bc = M(0.26, yy - 8.5 + hgt, 0.5 + t + w / 2)
                    half_b = (0.17 * S, hgt, w * S / 2 - 0.2)
                else:
                    bc = M(0.5 + t + w / 2, yy - 8.5 + hgt, 0.26)
                    half_b = (w * S / 2 - 0.2, hgt, 0.17 * S)
                sc.add(G([(Box(bc, half_b, rr=0.3), cor)], name='livro'))
                t += w + 0.006
    return 1, 1, 94


def estante_livros_u(sc, p):
    return _estante(sc, p, 'u')


def estante_livros_v(sc, p):
    return _estante(sc, p, 'v')


def estante_pergaminhos_u(sc, p):
    return _estante(sc, p, 'u', 'pergaminhos')


def estante_pergaminhos_v(sc, p):
    return _estante(sc, p, 'v', 'pergaminhos')


def mesa_leitura(sc, p):
    p.update(madeira='#6e4428', pergaminho='#ead9aa', vela='#f2ecd8', chama='#ffcf5a', tinta='#2a2a3a')
    sc.add(G([(Box(M(1.0, 25, 0.5), (0.86 * S, 2.2, 0.36 * S), rr=1), 'madeira')], name='tampo'))
    for uu, vv in ((0.25, 0.25), (1.75, 0.25), (0.25, 0.75), (1.75, 0.75)):
        sc.add(G([(Box(M(uu, 11, vv), (2.0, 12, 2.0)), 'madeira')], name='perna'))
    sc.add(G([(Capsule(M(0.5, 29, 0.35), M(0.5, 29, 0.7), 3.0), 'pergaminho'),
              (Box(M(1.1, 27.6, 0.5), (12, 0.6, 9), roty(0.2)), 'pergaminho')], name='papeis'))
    sc.add(G([(Cyl(M(1.65, 31, 0.4), 1.8, 4, Y), 'vela')], name='vela'))
    sc.add(G([(Ellipsoid(M(1.65, 37, 0.4), (1.2, 2.2, 1.2)), 'chama')], name='chama'))
    sc.add(G([(Cyl(M(1.45, 28.5, 0.7), 2.0, 1.5, Y), 'tinta')], name='tinteiro'))
    return 2, 1, 42


def esfera_armilar(sc, p):
    p.update(latao='#cfa64a', madeira='#6a4026', terra='#4f86c6')
    sc.add(G([(Cyl(M(0.5, 2, 0.5), 9, 2, Y, rr=1), 'madeira'), (Capsule(M(0.5, 2, 0.5), M(0.5, 26, 0.5), 1.6), 'latao')], k=1, name='base'))
    c = M(0.5, 38, 0.5)
    sc.add(G([(Torus(c, 11, 0.9, Y), 'latao'), (Torus(c, 11, 0.9, XUP), 'latao'), (Torus(c, 11, 0.9, ZUP), 'latao'),
              (Torus(c, 11, 0.9, frame_y((1, 1, 0))), 'latao')], name='aneis'))
    sc.add(G([(Sphere(c, 4.0), 'terra')], name='terra'))
    return 1, 1, 52


def lamparina(sc, p):
    p.update(bronze='#b9853a', chama='#ffcf5a', oleo='#7a5020')
    sc.add(G([(Cyl(M(0.5, 2, 0.5), 7, 2, Y, rr=1), 'bronze'), (Capsule(M(0.5, 2, 0.5), M(0.5, 48, 0.5), 1.5), 'bronze'),
              (Ellipsoid(M(0.5, 50, 0.5), (8, 3, 5)), 'bronze')], k=1.2, name='suporte'))
    sc.add(G([(Ellipsoid(M(0.5, 56, 0.62), (1.8, 4, 1.8)), 'chama')], name='chama'))
    return 1, 1, 62


def almofada(sc, p):
    p.update(tecido='#b8383f', borda='#e2b84a')
    sc.add(G([(Box(M(0.5, 6, 0.5), (0.36 * S, 5.5, 0.36 * S), rr=5), 'tecido')], name='almofada'))
    for uu, vv in ((0.17, 0.17), (0.83, 0.17), (0.17, 0.83), (0.83, 0.83)):
        sc.add(G([(Sphere(M(uu, 6, vv), 1.8), 'borda')], name='borla'))
    return 1, 1, 14


def mesa_abaco(sc, p):
    p.update(madeira='#6e4428', aro='#4a2c18', conta1='#d23b3b', conta2='#f2c43c', conta3='#3a7fd2', vareta='#d9c9a0')
    sc.add(G([(Box(M(0.5, 10, 0.5), (0.4 * S, 1.8, 0.4 * S), rr=1), 'madeira')], name='tampo'))
    for uu, vv in ((0.18, 0.18), (0.82, 0.18), (0.18, 0.82), (0.82, 0.82)):
        sc.add(G([(Box(M(uu, 4, vv), (1.8, 4.5, 1.8)), 'madeira')], name='perna'))
    # abaco em pe
    fr = []
    a0, a1 = M(0.22, 12, 0.5), M(0.78, 12, 0.5)
    fr += [(Box(M(0.5, 13, 0.5), (0.3 * S, 1.0, 1.2)), 'aro'), (Box(M(0.5, 31, 0.5), (0.3 * S, 1.0, 1.2)), 'aro'),
           (Box(M(0.2, 22, 0.5), (1.0, 10, 1.2)), 'aro'), (Box(M(0.8, 22, 0.5), (1.0, 10, 1.2)), 'aro')]
    sc.add(G(fr, name='aro'))
    for r, yy in enumerate((16, 20, 24, 28)):
        sc.add(G([(Capsule(M(0.22, yy, 0.5), M(0.78, yy, 0.5), 0.45), 'vareta')], name='vareta'))
        for k in range(3):
            uu = 0.3 + 0.07 * k + (0.18 if r % 2 else 0)
            sc.add(G([(Ellipsoid(M(uu, yy, 0.5), (1.6, 1.6, 1.9)), ('conta1', 'conta2', 'conta3', 'conta2')[r])], name='conta'))
    return 1, 1, 36


def lanterna(sc, p):
    p.update(bronze='#c08a3a', luz='#ffd77a', vidro='#ffb84a')
    sc.add(G([(Cyl(M(0.5, 2, 0.5), 7, 2, Y, rr=1), 'bronze'), (Capsule(M(0.5, 2, 0.5), M(0.5, 40, 0.5), 1.4), 'bronze')], k=1, name='haste'))
    body = Cyl(M(0.5, 50, 0.5), 7, 9, Y, rr=1)
    sc.add(G([(body, 'vidro')], name='corpo'))
    for ang in range(0, 360, 60):
        a = np.radians(ang)
        c = M(0.5, 50, 0.5) + np.array([np.sin(a) * 7, 0, np.cos(a) * 7])
        sc.add(G([(Capsule(c + np.array([0, -9, 0]), c + np.array([0, 9, 0]), 0.9), 'bronze')], name='grade'))
    sc.add(G([(Cone(M(0.5, 63, 0.5), 4.5, 9, 1.5), 'bronze'), (Sphere(M(0.5, 69, 0.5), 2), 'bronze')], k=1, name='topo'))
    return 1, 1, 72


def vaso(sc, p):
    p.update(porcelana='#eef2f8', azul='#2f5fae')
    sc.add(G([(Ellipsoid(M(0.5, 16, 0.5), (10, 15, 10)), 'porcelana'), (Cyl(M(0.5, 33, 0.5), 4.5, 4, Y), 'porcelana'),
              (Torus(M(0.5, 37, 0.5), 5.4, 1.2, Y), 'porcelana')], k=3, name='vaso'))
    sc.add(G([(Torus(M(0.5, 18, 0.5), 9.8, 1.2, Y), 'azul'), (Torus(M(0.5, 10, 0.5), 8.6, 0.9, Y), 'azul'),
              (Torus(M(0.5, 26, 0.5), 7.6, 0.9, Y), 'azul')], name='faixas'))
    return 1, 1, 42


def maquina_analitica(sc, p):
    p.update(latao='#c99a3a', ferro='#4a4550', madeira='#5e3620', vermelho='#a33a3a')
    sc.add(G([(Box(M(1.0, 6, 0.5), (0.9 * S, 6, 0.38 * S), rr=1.5), 'madeira')], name='base'))
    for uu in (0.4, 0.8, 1.2, 1.6):
        col = []
        for k in range(6):
            col.append((Cyl(M(uu, 15 + k * 7, 0.5), 7.2, 1.6, Y, rr=0.6), 'latao'))
        col.append((Capsule(M(uu, 12, 0.5), M(uu, 56, 0.5), 1.4), 'ferro'))
        sc.add(G(col, name='engrenagens'))
    sc.add(G([(Box(M(1.0, 60, 0.5), (0.86 * S, 2.2, 0.3 * S), rr=1), 'ferro')], name='topo'))
    sc.add(G([(Capsule(M(1.95, 30, 0.5), M(2.1, 30, 0.5), 1.6), 'ferro'), (Capsule(M(2.1, 30, 0.5), M(2.1, 40, 0.5), 1.2), 'ferro'),
              (Sphere(M(2.1, 41, 0.5), 2.4), 'vermelho')], k=1, name='manivela'))
    return 2, 1, 66


def coelheira(sc, p):
    p.update(madeira='#8a5a32', telhado='#a33a3a', palha='#e8cf7a', pelo='#f4f2ee', rosa='#f0a0b0')
    sc.add(G([(Box(M(0.5, 13, 0.5), (0.4 * S, 10, 0.36 * S), rr=1), 'madeira')],
             cuts=[Box(M(0.5, 13, 0.85), (0.32 * S, 7, 3))], name='casinha'))
    sc.add(G([(Box(M(0.5, 13, 0.5), (0.38 * S, 9, 0.30 * S)), 'palha')], name='palha'))
    sc.add(G([(Box(M(0.5, 27, 0.5), (0.46 * S, 2.6, 0.42 * S), rr=1.2), 'telhado')], name='telhado'))
    for (uu, vv) in ((0.25, 1.0), (0.72, 1.05)):
        c = M(uu, 4, vv)
        sc.add(G([(Ellipsoid(c, (4, 3.6, 5)), 'pelo'), (Sphere(c + np.array([0, 3.5, 3.5]), 2.8), 'pelo'),
                  (Capsule(c + np.array([-1, 5.5, 2.5]), c + np.array([-1.5, 11, 1]), 0.9, 0.6), 'pelo'),
                  (Capsule(c + np.array([1, 5.5, 2.5]), c + np.array([1.8, 11, 1]), 0.9, 0.6), 'pelo')], k=1.2, name='coelho'))
    return 1, 1, 34


def girassol(sc, p):
    p.update(vaso='#c0643a', caule='#4f8a3a', petala='#f5c431', miolo='#6a3f1a')
    sc.add(G([(Cone(M(0.5, 8, 0.5), 8, 8.5, 10.5), 'vaso')], name='vaso'))
    sc.add(G([(Capsule(M(0.5, 15, 0.5), M(0.5, 52, 0.55), 1.4), 'caule'),
              (Ellipsoid(M(0.42, 30, 0.6), (5, 1.4, 3), rotz(0.5)), 'caule'), (Ellipsoid(M(0.6, 38, 0.45), (5, 1.4, 3), rotz(-0.5)), 'caule')], k=1, name='caule'))
    c = M(0.5, 58, 0.62)
    rot = frame_y((0, 0.35, 1), (0, 1, 0))
    pet = []
    for k in range(12):
        a = np.radians(k * 30)
        d = rot @ np.array([np.cos(a), 0, np.sin(a)])
        pet.append((Ellipsoid(c + d * 7.5, (3.6, 1.4, 2.4), frame_y(rot[:, 1], d)), 'petala'))
    sc.add(G(pet, k=0.8, name='petalas'))
    sc.add(G([(Cyl(c + rot[:, 1] * 0.8, 5.2, 1.0, rot, rr=0.5), 'miolo')], name='miolo'))
    return 1, 1, 72


def relogio(sc, p):
    p.update(madeira='#5e3620', mostrador='#f2ead6', ouro='#e2b84a', ponteiro='#2a2a2a')
    sc.add(G([(Box(M(0.5, 44, 0.3), (0.32 * S, 44, 0.2 * S), rr=1.5), 'madeira'),
              (Box(M(0.5, 91, 0.3), (0.36 * S, 3, 0.24 * S), rr=1.2), 'madeira')], name='caixa'))
    rot = frame_y((0, 0, 1), (0, 1, 0))
    sc.add(G([(Cyl(M(0.5, 74, 0.3) + np.array([0, 0, 0.2 * S]), 9, 0.8, rot, rr=0.4), 'mostrador')], name='mostrador'))
    sc.add(G([(Torus(M(0.5, 74, 0.3) + np.array([0, 0, 0.2 * S + 0.6]), 9, 0.9, rot), 'ouro')], name='aro'))
    sc.add(G([(Capsule(M(0.5, 74, 0.3) + np.array([0, 0, 0.2 * S + 1]), M(0.5, 80, 0.3) + np.array([0, 0, 0.2 * S + 1]), 0.6), 'ponteiro'),
              (Capsule(M(0.5, 74, 0.3) + np.array([0, 0, 0.2 * S + 1]), M(0.5, 74, 0.3) + np.array([4, 0, 0.2 * S + 1]), 0.6), 'ponteiro')], name='ponteiros'))
    sc.add(G([(Sphere(M(0.5, 30, 0.3) + np.array([0, 0, 0.2 * S]), 4.0), 'ouro'),
              (Capsule(M(0.5, 30, 0.3) + np.array([0, 0, 0.2 * S]), M(0.5, 60, 0.3) + np.array([0, 0, 0.2 * S]), 0.8), 'ouro')], name='pendulo'))
    return 1, 1, 96


def mesa_cha(sc, p):
    p.update(madeira='#6a3f26', toalha='#f2ecf6', bule='#f4f4f8', azul='#3a64b0', cha='#a0522d')
    sc.add(G([(Cyl(M(0.5, 19, 0.5), 13, 1.4, Y, rr=0.6), 'toalha'), (Cone(M(0.5, 16, 0.5), 3, 14, 13), 'toalha')], k=1, name='toalha'))
    sc.add(G([(Cyl(M(0.5, 8, 0.5), 2, 8, Y), 'madeira')], name='pe'))
    sc.add(G([(Sphere(M(0.45, 25, 0.5), 5), 'bule'), (Capsule(M(0.45, 25, 0.5) + np.array([4, 0, 3]), M(0.45, 29, 0.5) + np.array([8, 0, 6]), 1.2, 0.8), 'bule'),
              (Sphere(M(0.45, 30.5, 0.5), 1.6), 'azul')], k=1, name='bule'))
    sc.add(G([(Cyl(M(0.75, 22.5, 0.35), 2.4, 2, Y), 'bule')], name='xicara'))
    return 1, 1, 34


def telescopio(sc, p):
    p.update(latao='#d0a24a', madeira='#5e3620', lente='#8fd6ff')
    top = M(0.5, 32, 0.5)
    for ang in (0, 120, 240):
        a = np.radians(ang)
        foot = top + np.array([np.sin(a) * 15, -32, np.cos(a) * 15])
        sc.add(G([(Capsule(top, foot, 1.3, 1.6), 'madeira')], name='perna'))
    d = nv(np.array([-0.55, 0.75, -0.35]))
    sc.add(G([(Capsule(top - d * 16, top + d * 26, 3.2, 4.2), 'latao')], name='tubo'))
    sc.add(G([(Cyl(top + d * 28, 4.6, 1.0, frame_y(d)), 'lente')], name='lente'))
    sc.add(G([(Torus(top + d * 8, 4.0, 0.9, frame_y(d)), 'madeira'), (Torus(top - d * 6, 3.6, 0.9, frame_y(d)), 'madeira')], name='aneis'))
    return 1, 1, 64


def mesa_globo(sc, p):
    p.update(madeira='#6e4428', mar='#3f7fc6', terra='#5aa05a', latao='#cfa64a')
    sc.add(G([(Cyl(M(0.5, 2, 0.5), 9, 2, Y, rr=1), 'madeira'), (Capsule(M(0.5, 2, 0.5), M(0.5, 24, 0.5), 2.2), 'madeira')], k=1, name='pe'))
    c = M(0.5, 36, 0.5)
    sc.add(G([(Torus(c, 12, 0.9, frame_y((0.4, 0, 1))), 'latao')], name='meridiano'))
    sc.add(G([(Sphere(c, 10.5), 'mar')], name='globo'))
    terras = [((-4, 4, 8), 4.5), ((5, -2, 7), 4), ((0, 7, -6), 4), ((-7, -4, -3), 3.5), ((6, 5, -4), 3)]
    sc.add(G([(Sphere(c + np.array(o), r), 'terra') for o, r in terras], k=1.0, cuts=[], name='continentes'))
    return 1, 1, 50



def maquina_tempo(sc, p):
    """Maquina do tempo do aluno (2x2): plataforma, anel-portal e painel."""
    p.update(metal='#3c4150', latao='#d3a24a', portal='#6ff3ff', painel='#262a33', tela='#6dff9e',
             botao1='#ff5a5a', botao2='#ffd84a', botao3='#5ab0ff', cabo='#20232b', vidro='#bff8ff')
    c = M(1.0, 0, 1.0)
    sc.add(G([(Cyl(c + np.array([0, 4, 0]), 0.92 * S, 4, Y, rr=1.5), 'metal')], name='base'))
    sc.add(G([(Torus(c + np.array([0, 8.2, 0]), 0.86 * S, 2.0, Y), 'latao')], name='aro_base'))
    # anel vertical virado para a camera
    rot = frame_y(nv(np.array([1, 0, 1])), (0, 1, 0))
    rot = frame_y((1, 0, 1), (0, 1, 0))
    ring_c = c + np.array([0, 46, 0])
    plano = frame_y(nv(np.array([1.0, 0, 1.0])), (0, 1, 0))
    sc.add(G([(Torus(ring_c, 31, 4.2, plano), 'latao')], name='anel'))
    sc.add(G([(Cyl(ring_c, 28, 0.8, plano), 'portal')], name='portal'))
    for ang in (-60, 60, 180):
        a = np.radians(ang)
        off = plano @ np.array([np.sin(a) * 31, 0, np.cos(a) * 31])
        sc.add(G([(Sphere(ring_c + off, 5.0), 'metal')], name='junta'))
    sc.add(G([(Capsule(c + np.array([-14, 8, -14]), ring_c + np.array([-16, -26, -16]), 3.0), 'metal'),
              (Capsule(c + np.array([14, 8, 14]), ring_c + np.array([16, -26, 16]), 3.0), 'metal')], name='suportes'))
    # painel de controle
    pc = M(1.75, 0, 0.25)
    sc.add(G([(Box(pc + np.array([0, 14, 0]), (8, 14, 8), rr=1.5), 'painel')], name='painel'))
    tilt = frame_y((0.5, 1, 0.5), (0, 1, 0))
    sc.add(G([(Box(pc + np.array([0, 29, 0]), (9, 1.6, 9), tilt, rr=0.8), 'metal')], name='tampo'))
    sc.add(G([(Box(pc + np.array([2.5, 31, 2.5]), (5, 0.6, 4), tilt), 'tela')], name='tela'))
    for k, b in enumerate(('botao1', 'botao2', 'botao3')):
        sc.add(G([(Sphere(pc + np.array([-4 + k * 2.5, 31.5, -3 + k * 1.5]), 1.3), b)], name='botao'))
    sc.add(G([(Capsule(pc + np.array([0, 4, 0]), c + np.array([10, 4, -6]), 1.6), 'cabo')], name='cabo'))
    return 2, 2, 86


def plataforma_tempo(sc, p):
    """Plataforma de chegada/volta nas epocas (1x1)."""
    p.update(metal='#3c4150', latao='#d3a24a', portal='#6ff3ff')
    c = M(0.5, 0, 0.5)
    sc.add(G([(Cyl(c + np.array([0, 2.5, 0]), 0.42 * S, 2.5, Y, rr=1), 'metal')], name='base'))
    sc.add(G([(Torus(c + np.array([0, 5.2, 0]), 0.36 * S, 1.6, Y), 'latao')], name='aro'))
    sc.add(G([(Cyl(c + np.array([0, 5.4, 0]), 0.30 * S, 0.5, Y), 'portal')], name='luz'))
    return 1, 1, 10


def computador(sc, p):
    """Mesa com computador antigo, caneca e livros (2x1)."""
    p.update(madeira='#a0703f', perna='#5a5a66', bege='#e2dccb', tela='#2fd18a', teclado='#cfc8b6',
             caneca='#e0483a', l1='#2f6a9a', l2='#d9a441')
    sc.add(G([(Box(M(1.0, 26, 0.5), (0.88 * S, 1.8, 0.36 * S), rr=0.8), 'madeira')], name='tampo'))
    for uu, vv in ((0.2, 0.25), (1.8, 0.25), (0.2, 0.75), (1.8, 0.75)):
        sc.add(G([(Box(M(uu, 12, vv), (1.6, 12.5, 1.6)), 'perna')], name='perna'))
    mon = M(0.9, 0, 0.35)
    sc.add(G([(Box(mon + np.array([0, 38, 0]), (10, 9, 8), rr=1.5), 'bege'), (Box(mon + np.array([0, 29.5, 0]), (4, 1.2, 4)), 'bege')], k=0.8, name='monitor'))
    sc.add(G([(Box(mon + np.array([5.6, 38.5, 5.6]), (6.5, 6.0, 0.6), frame_y((0, 1, 0), (1, 0, 1)), rr=0.4), 'tela')], name='tela'))
    sc.add(G([(Box(M(1.0, 28.2, 0.68), (9, 0.8, 3.2), roty(np.radians(-45)), rr=0.4), 'teclado')], name='teclado'))
    sc.add(G([(Cyl(M(1.65, 30, 0.6), 2.6, 3.2, Y), 'caneca')], name='caneca'))
    sc.add(G([(Box(M(1.55, 29, 0.25), (5, 1.2, 7), roty(0.3), rr=0.3), 'l1'), (Box(M(1.55, 31.4, 0.25), (4.5, 1.2, 6.5), roty(0.1), rr=0.3), 'l2')], name='livros'))
    return 2, 1, 52


def cama(sc, p):
    p.update(madeira='#8a5a32', lencol='#e9eef6', coberta='#3f6fc0', travesseiro='#ffffff')
    sc.add(G([(Box(M(0.5, 8, 1.0), (0.42 * S, 8, 0.9 * S), rr=2), 'madeira')], name='estrado'))
    sc.add(G([(Box(M(0.5, 17, 1.0), (0.40 * S, 2.6, 0.88 * S), rr=2.4), 'lencol')], name='colchao'))
    sc.add(G([(Box(M(0.5, 19.5, 1.25), (0.41 * S, 1.6, 0.64 * S), rr=1.6), 'coberta')], name='coberta'))
    sc.add(G([(Box(M(0.5, 21.5, 0.3), (0.30 * S, 2.4, 0.16 * S), rr=2.2), 'travesseiro')], name='travesseiro'))
    sc.add(G([(Box(M(0.5, 22, 0.06), (0.42 * S, 22, 0.06 * S), rr=1.5), 'madeira')], name='cabeceira'))
    return 1, 2, 46


def bau(sc, p):
    p.update(madeira='#7a4a2a', ferro='#4a4550', ouro='#e2b84a')
    sc.add(G([(Box(M(0.5, 10, 0.5), (0.36 * S, 10, 0.3 * S), rr=1.5), 'madeira')], name='bau'))
    sc.add(G([(Cyl(M(0.5, 20, 0.5), 0.3 * S, 0.36 * S, frame_y((1, 0, 0))), 'madeira')], cuts=[HalfSpace((0, -1, 0), -20)], name='tampa'))
    for uu in (0.25, 0.75):
        sc.add(G([(Box(M(uu, 13, 0.5), (1.4, 13.5, 0.31 * S)), 'ferro')], name='cinta'))
    sc.add(G([(Box(M(0.5, 17, 0.5) + np.array([0, 0, 0.3 * S]), (2.4, 2.8, 0.8)), 'ouro')], name='fecho'))
    return 1, 1, 34

CATALOGO = {
    'balcao': balcao, 'sofa': sofa, 'poltrona': poltrona, 'planta': planta, 'luminaria': luminaria,
    'mesa_centro': mesa_centro, 'estatua_infinito': estatua_infinito, 'coluna': coluna, 'anfora': anfora,
    'oliveira': oliveira, 'banco_marmore': banco_marmore, 'banheira': banheira, 'piramide': piramide,
    'mesa_areia': mesa_areia, 'estante_livros_u': estante_livros_u, 'estante_livros_v': estante_livros_v,
    'estante_pergaminhos_u': estante_pergaminhos_u, 'estante_pergaminhos_v': estante_pergaminhos_v,
    'mesa_leitura': mesa_leitura, 'esfera_armilar': esfera_armilar, 'lamparina': lamparina,
    'almofada': almofada, 'mesa_abaco': mesa_abaco, 'lanterna': lanterna, 'vaso': vaso,
    'maquina_analitica': maquina_analitica, 'coelheira': coelheira, 'girassol': girassol,
    'relogio': relogio, 'mesa_cha': mesa_cha, 'telescopio': telescopio, 'mesa_globo': mesa_globo,
    'maquina_tempo': maquina_tempo, 'plataforma_tempo': plataforma_tempo, 'computador': computador,
    'cama': cama, 'bau': bau,
}

EMISSIVOS = ('luz', 'chama', 'agua', 'vidro', 'lente', 'portal', 'tela')


def gerar(nome):
    sc = Scene()
    pal = {}
    w, d, hmax = CATALOGO[nome](sc, pal)
    # limites na tela
    cam0 = Camera(4, 4, 0, 0, PITCH, YAW)
    pts = [cam0.project(M(u, y, v))[:2] for u in (-0.15, w + 0.15) for v in (-0.15, d + 0.15) for y in (0, hmax + 8)]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, x1 = int(np.floor(min(xs))) - 3, int(np.ceil(max(xs))) + 3
    y0, y1 = int(np.floor(min(ys))) - 3, int(np.ceil(max(ys))) + 3
    Wc, Hc = x1 - x0, y1 - y0
    cam = Camera(Wc, Hc, -x0, -y0, PITCH, YAW)
    cv, info = render(sc, cam, pal, emissive=EMISSIVOS)
    return cv, dict(ancora=[-x0, -y0], w=w, d=d)
