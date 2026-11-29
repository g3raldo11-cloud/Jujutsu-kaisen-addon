"""Personagens 3D -> pixel art (estilo Dead Cells) do Hotel Infinito.

Cada personagem e um boneco 3D (formas arredondadas unidas suavemente), com
esqueleto simples (ombro-cotovelo-mao, quadril-joelho-tornozelo), poses
segurando o item de verdade e roupas/cabelos/chapeus em camadas.

Quadro: 64x104 px, pes em (32, 100). Unidades do modelo = pixels.
Modelo: y para cima, frente = +z, lado direito do personagem = -x.
"""
import numpy as np
from render3d import (Scene, Group, Sphere, Ellipsoid, Capsule, Box, Torus, Cyl, Cone,
                      Camera, render, visible, nv, roty, rotx, rotz, frame_y)
from pixel import Canvas, hexc, tons, mix, shift

W, H = 64, 104
CX, CY = 32, 100
PITCH = 26.0

DIRS = {'SE': 45.0, 'SW': -45.0, 'NE': 135.0, 'NW': -135.0}

PELES = {'clara': '#f2c6a2', 'media': '#d99f72', 'morena': '#ad7146', 'escura': '#7a4a2d'}
CABELOS = {'preto': '#302a2c', 'castanho': '#71462f', 'castanho_esc': '#4b2e22', 'grisalho': '#a6a39f',
           'branco': '#ebe8e0', 'ruivo': '#b8582c', 'loiro': '#e0b45c'}
GLOW = {'geometria': '#5fd2ff', 'algebra': '#c77dff', 'aritmetica': '#ffb43c', 'logica': '#6dff9e'}


class Shell:
    """Casca fina a partir de outra primitiva (capas, mantos)."""

    def __init__(self, prim, t):
        self.prim, self.t = prim, t

    def d(self, P):
        return np.abs(self.prim.d(P)) - self.t


class HalfSpace:
    """Regiao n.p > o (usada como corte)."""

    def __init__(self, n, o):
        self.n = nv(n)
        self.o = o

    def d(self, P):
        return -(P @ self.n - self.o)


class TriPrism:
    """Triangulo 2D (no plano local xy) extrudado em z (meia espessura h)."""

    def __init__(self, c, a, b, cpt, h, rot=None):
        self.c = np.asarray(c, float)
        self.p = [np.asarray(a, float), np.asarray(b, float), np.asarray(cpt, float)]
        self.h, self.rot = h, rot

    def d(self, P):
        q = P - self.c
        if self.rot is not None:
            q = q @ self.rot
        p = q[:, :2]
        p0, p1, p2 = self.p
        e0, e1, e2 = p1 - p0, p2 - p1, p0 - p2
        v0, v1, v2 = p - p0, p - p1, p - p2

        def seg(v, e):
            h = np.clip((v @ e) / (e @ e), 0, 1)
            return v - h[:, None] * e
        pq0, pq1, pq2 = seg(v0, e0), seg(v1, e1), seg(v2, e2)
        s = np.sign(e0[0] * e2[1] - e0[1] * e2[0])
        d0 = np.stack([(pq0 ** 2).sum(1), s * (v0[:, 0] * e0[1] - v0[:, 1] * e0[0])], 1)
        d1 = np.stack([(pq1 ** 2).sum(1), s * (v1[:, 0] * e1[1] - v1[:, 1] * e1[0])], 1)
        d2 = np.stack([(pq2 ** 2).sum(1), s * (v2[:, 0] * e2[1] - v2[:, 1] * e2[0])], 1)
        dmin = np.minimum(np.minimum(d0, d1), d2)
        d2d = -np.sqrt(dmin[:, 0]) * np.sign(dmin[:, 1])
        dz = np.abs(q[:, 2]) - self.h
        return np.minimum(np.maximum(d2d, dz), 0) + np.sqrt(np.maximum(d2d, 0) ** 2 + np.maximum(dz, 0) ** 2)


# =====================================================================
#  ESQUELETO E POSES
# =====================================================================
ARM_POSES = {
    # (direcao braco, direcao antebraco) para o braco DIREITO (x negativo); esquerdo espelha
    'solto': ((-0.24, -1, 0.04), (-0.12, -1, 0.16)),
    'segura': ((-0.16, -1, 0.34), (0.30, 0.12, 1.0)),
    'segura_alto': ((-0.18, -1, 0.42), (0.26, 0.55, 1.0)),
    'duas_maos': ((-0.10, -1, 0.42), (0.52, 0.22, 0.86)),
    'cajado': ((-0.40, -1, 0.12), (-0.08, 0.10, 1.0)),
    'ninar': ((-0.10, -1, 0.30), (0.62, 0.30, 0.74)),
    'ataque': ((-0.30, 0.60, 0.74), (-0.08, 0.90, 0.44)),
    'apoio': ((0.40, -0.92, -0.10), (0.22, -0.80, 0.50)),
}

LEG_WALK = {
    # frame: (quadril->coxa angulo R, joelho R, coxa L, joelho L) em graus (+ = para frente)
    0: (2, 2, -2, 2),
    1: (24, 6, -22, 14),
    2: (2, 4, 8, 46),
    3: (-22, 14, 24, 6),
    4: (8, 46, 2, 4),
}
ARM_SWING = {0: 0, 1: -24, 2: 0, 3: 24, 4: 0}


class Rig:
    def __init__(self, fem=False, frame=0, pose_r='solto', pose_l='solto'):
        self.fem = fem
        a_r, k_r, a_l, k_l = [np.radians(v) for v in LEG_WALK[frame]]
        self.hipR = np.array([-5.6, 45.0, 0.0])
        self.hipL = np.array([5.6, 45.0, 0.0])

        def leg(hip, a, k):
            knee = hip + 20.5 * np.array([0, -np.cos(a), np.sin(a)])
            sa = a - k
            ankle = knee + 20.0 * np.array([0, -np.cos(sa), np.sin(sa)])
            return knee, ankle
        self.kneeR, self.ankleR = leg(self.hipR, a_r, k_r)
        self.kneeL, self.ankleL = leg(self.hipL, a_l, k_l)
        # apoia o pe mais baixo no chao (tornozelo em y=4)
        low = min(self.ankleR[1], self.ankleL[1])
        self.off = 4.0 - low
        for nm in ('hipR', 'hipL', 'kneeR', 'kneeL', 'ankleR', 'ankleL'):
            setattr(self, nm, getattr(self, nm) + np.array([0, self.off, 0]))
        self.footR_lift = self.ankleR[1] - 4.0
        self.footL_lift = self.ankleL[1] - 4.0
        o = self.off
        self.pelvis = np.array([0, 46.5 + o, 0])
        self.waist = np.array([0, 52.5 + o, 0.2])
        self.chest = np.array([0, 60.5 + o, 0.4])
        self.shR = np.array([-12.0, 66.0 + o, 0.0])
        self.shL = np.array([12.0, 66.0 + o, 0.0])
        if fem:
            self.shR[0], self.shL[0] = -10.8, 10.8
        self.neck0 = np.array([0, 67.0 + o, 0])
        self.neck1 = np.array([0, 73.0 + o, 0.6])
        self.head = np.array([0, 80.5 + o, 0.9])
        sw = np.radians(ARM_SWING[frame])

        def arm(sh, pose, side, swing):
            d1, d2 = ARM_POSES[pose]
            d1 = np.array(d1, float)
            d2 = np.array(d2, float)
            if side > 0:
                d1[0] *= -1
                d2[0] *= -1
            if pose == 'solto' and swing:
                d1 = rotx(-swing) @ d1
                d2 = rotx(-swing * 1.3) @ d2
            elbow = sh + 13.0 * nv(d1)
            hand = elbow + 12.0 * nv(d2)
            return elbow, hand
        self.elR, self.handR = arm(self.shR, pose_r, -1, sw)
        self.elL, self.handL = arm(self.shL, pose_l, +1, -sw)

    def hl(self, v):
        """Ponto em coordenadas locais da cabeca."""
        return self.head + np.asarray(v, float)


# =====================================================================
#  CONSTRUCAO DO MODELO
# =====================================================================
def build(spec, rig, mouth='closed'):
    sc = Scene()
    pal = {}
    fem = spec.get('feminino', False)
    roupa = spec['roupa']
    tipo = roupa['tipo']
    pal['pele'] = PELES[spec['pele']]
    pal['cabelo'] = CABELOS.get(spec.get('cor_cabelo', 'preto'), '#302a2c')
    pal['barba'] = CABELOS.get(spec.get('cor_barba', spec.get('cor_cabelo', 'preto')), '#302a2c')
    pal['roupa'] = roupa['cor']
    pal['manga'] = roupa.get('manga', roupa['cor'])
    pal['calca'] = spec.get('calca', '#36466e')
    pal['sapato'] = spec.get('sapato', '#2a2a2a')
    pal['faixa'] = roupa.get('faixa', roupa['cor'])
    pal['barra'] = roupa.get('barra', roupa.get('faixa', roupa['cor']))
    pal['cinto'] = roupa.get('cinto', '#6a4024')
    pal['capa'] = spec.get('capa', {}).get('cor', '#444444')
    pal['ouro'] = '#e2b84a'
    pal['madeira'] = '#8a5a32'
    pal['branco'] = '#f1efe8'
    pal['escuro'] = '#26232b'
    pal['camisa'] = roupa.get('camisa', '#f2f0ea')
    pal['gola'] = roupa.get('gola', '#d9c38a')
    pal['xale'] = roupa.get('xale', '#f3efe2')
    pal['mochila'] = spec.get('mochila', '#e0832f')
    pal['sola'] = '#f2f2f2'
    o = rig.off

    # ---------------------------------------------------------------- pernas + quadril
    perna = 'pele' if spec.get('pernas_nuas') else 'calca'
    legs = [(Ellipsoid(rig.pelvis, (9.8 if fem else 9.2, 5.8, 6.0)), 'calca' if tipo not in ('vestido', 'vestido_grego', 'toga') else 'roupa')]
    for hip, knee, ankle in ((rig.hipR, rig.kneeR, rig.ankleR), (rig.hipL, rig.kneeL, rig.ankleL)):
        legs.append((Capsule(hip, knee, 5.4, 4.5), perna))
        legs.append((Capsule(knee, ankle, 4.5, 3.4), perna))
    sc.add(Group(legs, k=3.0, name='pernas'))
    for ankle in (rig.ankleR, rig.ankleL):
        foot_c = ankle + np.array([0, -1.6, 2.6])
        shoe = [(Ellipsoid(foot_c, (3.9, 2.9, 6.4)), 'sapato')]
        if spec.get('tenis'):
            shoe.append((Ellipsoid(foot_c + np.array([0, -1.7, 0.2]), (4.1, 1.3, 6.7)), 'sola'))
        if spec.get('calcado') == 'sandalia':
            shoe = [(Ellipsoid(foot_c, (3.6, 2.4, 6.0)), 'pele'),
                    (Ellipsoid(foot_c + np.array([0, -1.9, 0]), (3.9, 0.9, 6.4)), 'sapato')]
        sc.add(Group(shoe, k=0.8, name='pe'))

    # ---------------------------------------------------------------- tronco
    if fem:
        torso = [(Ellipsoid(rig.chest, (9.8, 8.4, 6.6)), 'roupa'),
                 (Ellipsoid(rig.waist, (7.6, 6.6, 5.4)), 'roupa'),
                 (Sphere(rig.shR + np.array([0.8, -0.6, 0]), 4.0), 'manga'),
                 (Sphere(rig.shL + np.array([-0.8, -0.6, 0]), 4.0), 'manga')]
    else:
        torso = [(Ellipsoid(rig.chest, (11.6, 8.8, 7.0)), 'roupa'),
                 (Ellipsoid(rig.waist, (9.2, 6.8, 6.0)), 'roupa'),
                 (Sphere(rig.shR + np.array([0.6, -0.6, 0]), 4.8), 'manga'),
                 (Sphere(rig.shL + np.array([-0.6, -0.6, 0]), 4.8), 'manga')]
    if roupa.get('braco_nu'):
        torso[2] = (torso[2][0], 'pele')
        torso[3] = (torso[3][0], 'pele')
    sc.add(Group(torso, k=5.0, name='tronco'))

    # ---------------------------------------------------------------- roupas longas
    if tipo in ('toga', 'vestido_grego'):
        c = Cone(np.array([0, 27 + o * 0.5, 0.3]), 24.5 + o * 0.5, 13.0, 9.4, squash=0.78)
        sc.add(Group([(c, 'roupa')], name='saia'))
        hem = Cone(np.array([0, 3.6, 0.3]), 1.4, 13.2, 13.0, squash=0.78)
        sc.add(Group([(hem, 'barra')], name='barra'))
    elif tipo == 'vestido':
        c = Cone(np.array([0, 25 + o * 0.5, 0.0]), 23.5 + o * 0.5, 18.5, 8.6, squash=0.82)
        sc.add(Group([(c, 'roupa')], name='saia'))
        for yy in (12, 24):
            sc.add(Group([(Torus(np.array([0, yy, 0]), 16.2 - yy * 0.25, 0.9, frame_y((0, 1, 0))), 'manga')], name='babado'))
    elif tipo in ('tunica', 'dhoti'):
        c = Cone(np.array([0, 38 + o * 0.6, 0.3]), 13 + o * 0.4, 12.2, 9.6, squash=0.8)
        sc.add(Group([(c, 'roupa')], name='saia'))
    elif tipo == 'casaco':
        c = Cone(np.array([0, 38 + o * 0.6, -0.6]), 13 + o * 0.4, 11.6, 9.6, squash=0.82)
        sc.add(Group([(c, 'roupa')], cuts=[Box(np.array([0, 38, 9]), (2.2, 16, 6))], name='abas'))

    # faixas/detalhes do tronco
    if tipo == 'toga':
        band = Capsule(rig.shL + np.array([-1.0, 1.0, 2.5]), rig.waist + np.array([-8.2, -3.0, 4.2]), 2.6, 2.4)
        sc.add(Group([(band, 'faixa')], name='faixa'))
    elif tipo == 'vestido_grego':
        sc.add(Group([(Torus(rig.chest + np.array([0, -4.5, 0.2]), 8.2, 1.0, frame_y((0, 1, 0))), 'cinto')], name='cinto'))
        band = Capsule(rig.shL + np.array([-1.0, 1.0, 2.2]), rig.waist + np.array([-6.5, -2.0, 3.8]), 2.0, 1.8)
        sc.add(Group([(band, 'faixa')], name='faixa'))
    elif tipo == 'dhoti':
        band = Capsule(rig.shR + np.array([1.0, 1.0, 2.5]), rig.waist + np.array([8.0, -3.0, 4.2]), 3.0, 2.8)
        sc.add(Group([(band, 'xale')], name='xale'))
    elif tipo == 'tunica':
        sc.add(Group([(Torus(rig.waist + np.array([0, -3.0, 0.2]), 8.8, 1.3, frame_y((0, 1, 0))), 'cinto')], name='cinto'))
        if roupa.get('gola'):
            sc.add(Group([(Torus(rig.neck0 + np.array([0, -0.5, 0.6]), 5.4, 1.4, frame_y((0, 1, 0.25))), 'gola')], name='gola'))
    elif tipo == 'casaco':
        sc.add(Group([(Ellipsoid(rig.chest + np.array([0, 1.5, 4.6]), (3.6, 6.4, 2.6)), 'camisa')], name='camisa'))
        sc.add(Group([(Ellipsoid(rig.neck0 + np.array([0, 0.5, 3.6]), (2.8, 2.0, 1.8)), 'branco')], name='gravata'))
    elif tipo == 'uniforme':
        sc.add(Group([(Ellipsoid(rig.neck0 + np.array([0, -1.0, 4.2]), (2.6, 2.4, 1.6)), 'branco')], name='colarinho'))
    elif tipo == 'camiseta':
        sc.add(Group([(Torus(rig.neck0 + np.array([0, -0.8, 0.4]), 4.6, 1.0, frame_y((0, 1, 0.3))), 'manga')], name='gola'))

    # ---------------------------------------------------------------- capa / cachecol / mochila
    capa = spec.get('capa')
    if capa and capa['tipo'] == 'manto':
        cone = Cone(np.array([0, 38 + o * 0.5, -1.0]), 28.0, 14.5, 10.2, squash=0.85)
        cuts = [HalfSpace((0, 0, 1), 1.5)]
        sc.add(Group([(Shell(cone, 0.9), 'capa')], cuts=cuts, name='capa'))
        sc.add(Group([(Torus(rig.neck0 + np.array([0, -1.0, -0.4]), 6.2, 1.6, frame_y((0, 1, -0.1))), 'capa')], name='gola_capa'))
    if capa and capa['tipo'] == 'cachecol':
        pal['cachecol'] = capa['cor']
        n0 = rig.neck0 + np.array([0, 0.6, 0.2])
        sc.add(Group([(Torus(n0, 5.0, 2.3, frame_y((0, 1, 0.15))), 'cachecol')], name='cachecol'))
        tail = [(Capsule(n0 + np.array([-3.0, -0.5, -4.0]), n0 + np.array([-8.0, -9.0, -10.0]), 2.2, 1.9), 'cachecol'),
                (Capsule(n0 + np.array([-8.0, -9.0, -10.0]), n0 + np.array([-15.0, -16.0, -13.0]), 1.9, 1.4), 'cachecol')]
        sc.add(Group(tail, k=1.5, name='cachecol_ponta'))
    if spec.get('mochila'):
        bag = [(Box(rig.chest + np.array([0, -3.0, -9.6]), (8.4, 9.6, 4.0), rr=2.6), 'mochila'),
               (Box(rig.chest + np.array([0, -7.5, -13.4]), (6.0, 4.8, 1.6), rr=1.4), 'mochila')]
        sc.add(Group(bag, k=1.0, name='mochila'))
        for s in (-1, 1):
            strap = [(Capsule(rig.chest + np.array([s * 6.5, 6.0, -5.5]), rig.chest + np.array([s * 7.2, 7.6, 1.5]), 1.3), 'mochila'),
                     (Capsule(rig.chest + np.array([s * 7.2, 7.6, 1.5]), rig.chest + np.array([s * 6.6, -5.0, 7.0]), 1.3), 'mochila')]
            sc.add(Group(strap, k=1.0, name='alca'))

    # ---------------------------------------------------------------- bracos
    for sh, el, hand, side in ((rig.shR, rig.elR, rig.handR, -1), (rig.shL, rig.elL, rig.handL, 1)):
        if roupa.get('braco_nu'):
            up, fo = 'pele', 'pele'
        elif roupa.get('manga_curta'):
            up, fo = 'manga', 'pele'
        else:
            up, fo = 'manga', 'manga'
        mid = sh + (el - sh) * 0.55
        items = [(Capsule(sh, el, 4.2, 3.6), up if not roupa.get('manga_curta') else 'pele'),
                 (Capsule(el, hand, 3.6, 3.0), fo),
                 (Sphere(hand, 3.5), 'pele')]
        if roupa.get('manga_curta'):
            items.insert(0, (Capsule(sh, mid, 4.8, 4.5), 'manga'))
        if roupa.get('punho'):
            pal['punho'] = roupa['punho']
            items.append((Torus(el + (hand - el) * 0.78, 3.2, 0.9, frame_y(hand - el)), 'punho'))
        sc.add(Group(items, k=1.6, name='braco'))

    # ---------------------------------------------------------------- cabeca
    hc = rig.head
    head = [(Ellipsoid(hc, (8.2, 9.0, 8.2)), 'pele'),
            (Ellipsoid(rig.hl((0, -5.6, 2.4)), (6.4, 4.6, 5.8)), 'pele'),
            (Sphere(rig.hl((0, -1.6, 8.3)), 1.7), 'pele'),
            (Sphere(rig.hl((-7.9, -1.0, 0.0)), 2.3), 'pele'),
            (Sphere(rig.hl((7.9, -1.0, 0.0)), 2.3), 'pele')]
    sc.add(Group([(Capsule(rig.neck0, rig.neck1, 3.6, 3.4), 'pele')], name='pescoco'))
    sc.add(Group(head, k=2.4, name='cabeca'))

    # ---------------------------------------------------------------- cabelo
    face_cut = [Box(rig.hl((0, -7.0, 9.5)), (11.0, 9.6, 8.6))]
    style = spec.get('cabelo')
    hair = []
    if style == 'espetado':
        hair = [(Ellipsoid(rig.hl((0, 2.6, -0.8)), (9.2, 8.6, 9.1)), 'cabelo')]
        for a, b, r in [((0, 6, 1), (1.5, 13.5, 2.5), 2.8), ((-4.5, 6, 0), (-8.5, 11.5, 1), 2.4),
                        ((4.5, 6, 0), (8.5, 11.5, 0), 2.4), ((-1, 6, -4), (-2, 12, -7), 2.5), ((3, 5, -5), (4, 9, -10), 2.2)]:
            hair.append((Capsule(rig.hl(a), rig.hl(b), r, 0.6), 'cabelo'))
        for a, b in [((-3.5, 6, 5.5), (-3.0, 3.4, 8.6)), ((0.5, 6.5, 6.5), (1.5, 3.6, 9.0)), ((4, 6, 5.5), (5.2, 3.6, 8.0))]:
            hair.append((Capsule(rig.hl(a), rig.hl(b), 2.0, 0.8), 'cabelo'))
        cuts = [Box(rig.hl((0, -7.0, 9.5)), (11.0, 9.4, 8.0))]
    elif style == 'curto':
        hair = [(Ellipsoid(rig.hl((0, 2.0, -1.0)), (8.9, 8.2, 8.8)), 'cabelo')]
        cuts = face_cut + [Box(rig.hl((0, 6.0, 11.0)), (6.0, 4.0, 6.0))]
    elif style == 'cacheado':
        pts = [(0, 8, 0), (-4, 7.5, 3), (4, 7.5, 3), (-6.5, 5, -2), (6.5, 5, -2), (0, 6, -6), (-4, 3, -7), (4, 3, -7),
               (-7.5, 1, 1), (7.5, 1, 1), (-6, -2, -5), (6, -2, -5), (0, -1, -8.5), (-3, 8, -3), (3, 8, -3), (0, 7, 5)]
        hair = [(Sphere(rig.hl(p), 3.2), 'cabelo') for p in pts]
        cuts = face_cut
    elif style == 'careca':
        pts = [(-7.5, 1, -1), (7.5, 1, -1), (-6.5, -2, -4.5), (6.5, -2, -4.5), (-3, -1, -7.5), (3, -1, -7.5), (0, 0, -8.3)]
        hair = [(Sphere(rig.hl(p), 2.6), 'cabelo') for p in pts]
        cuts = face_cut
    elif style == 'longo':
        hair = [(Ellipsoid(rig.hl((0, 2.2, -0.8)), (9.0, 8.6, 9.0)), 'cabelo'),
                (Capsule(rig.hl((0, 0, -5.5)), rig.hl((0, -28, -7.5)), 7.6, 5.2), 'cabelo'),
                (Sphere(rig.hl((0, 6.5, -7.0)), 3.8), 'cabelo')]
        cuts = face_cut
    elif style == 'coque_alto':
        hair = [(Ellipsoid(rig.hl((0, 2.0, -1.0)), (8.8, 8.2, 8.8)), 'cabelo'), (Sphere(rig.hl((0, 9.6, -1.0)), 3.7), 'cabelo')]
        cuts = face_cut
    elif style == 'medieval':
        hair = [(Ellipsoid(rig.hl((0, 0.5, -1.0)), (9.8, 9.6, 9.6)), 'cabelo')]
        cuts = [Box(rig.hl((0, -7.0, 9.5)), (11.0, 9.0, 8.4)), HalfSpace((0, -1, 0), 7.0)]
    elif style == 'vitoriano':
        hair = [(Ellipsoid(rig.hl((0, 2.0, -0.8)), (8.9, 8.4, 8.9)), 'cabelo'),
                (Sphere(rig.hl((-7.2, -3.0, 1.0)), 2.6), 'cabelo'), (Sphere(rig.hl((7.2, -3.0, 1.0)), 2.6), 'cabelo'),
                (Sphere(rig.hl((-6.8, -6.5, 0.5)), 2.3), 'cabelo'), (Sphere(rig.hl((6.8, -6.5, 0.5)), 2.3), 'cabelo'),
                (Sphere(rig.hl((0, 1.0, -9.0)), 4.2), 'cabelo')]
        cuts = [Box(rig.hl((0, -7.5, 9.5)), (6.2, 9.0, 8.4))]
    elif style == 'gauss':
        pts = [(-7.8, 0, -1), (7.8, 0, -1), (-6.8, -3, -4), (6.8, -3, -4), (-2.5, -2, -8), (2.5, -2, -8)]
        hair = [(Sphere(rig.hl(p), 2.8), 'cabelo') for p in pts]
        cuts = face_cut
    elif style == 'black_power':
        hair = [(Ellipsoid(rig.hl((0, 3.8, -1.8)), (12.4, 11.4, 11.6)), 'cabelo')]
        cuts = [Box(rig.hl((0, -6.0, 10.0)), (8.4, 9.0, 8.0))]
    if hair:
        sc.add(Group(hair, k=1.6, cuts=cuts, name='cabelo'))

    # ---------------------------------------------------------------- barba
    barba = spec.get('barba')
    if barba:
        if barba == 'longa':
            b = [(Ellipsoid(rig.hl((0, -5.0, 4.2)), (7.9, 6.0, 5.3)), 'barba'),
                 (Capsule(rig.hl((0, -7.0, 5.4)), rig.hl((0, -19.0, 6.8)), 5.4, 1.8), 'barba')]
        elif barba == 'cheia':
            b = [(Ellipsoid(rig.hl((0, -4.8, 3.8)), (8.2, 6.0, 5.6)), 'barba')]
        elif barba == 'curta':
            b = [(Ellipsoid(rig.hl((0, -4.6, 3.4)), (7.9, 5.0, 5.2)), 'barba')]
        elif barba == 'pontuda':
            b = [(Ellipsoid(rig.hl((0, -4.8, 3.8)), (7.9, 5.4, 5.4)), 'barba'),
                 (Capsule(rig.hl((0, -7.0, 5.4)), rig.hl((0.3, -14.0, 6.8)), 4.0, 0.6), 'barba')]
        # costeletas
        b += [(Capsule(rig.hl((-7.6, 2.0, -0.5)), rig.hl((-6.8, -4.0, 2.0)), 1.6), 'barba'),
              (Capsule(rig.hl((7.6, 2.0, -0.5)), rig.hl((6.8, -4.0, 2.0)), 1.6), 'barba')]
        cut = [Box(rig.hl((0, 0.4, 8.0)), (6.2, 2.8, 4.0))]  # deixa bochechas/olhos livres
        sc.add(Group(b, k=2.0, cuts=cut, name='barba'))
        sc.add(Group([(Capsule(rig.hl((-3.6, -3.4, 7.6)), rig.hl((3.6, -3.4, 7.6)), 1.25), 'barba')], name='bigode'))

    # ---------------------------------------------------------------- chapeus
    for chapeu in spec.get('chapeus', []):
        if chapeu == 'louros':
            pal['folha'] = '#5c9e3c'
            ring = [(Torus(rig.hl((0, 3.8, -0.4)), 8.9, 1.0, frame_y((0, 1, 0.12))), 'folha')]
            for ang in range(-150, 181, 30):
                a = np.radians(ang)
                p = rig.hl((8.9 * np.sin(a), 3.8 + 0.12 * 8.9 * np.cos(a) * 0.0, 8.9 * np.cos(a) - 0.4))
                ring.append((Ellipsoid(p, (1.6, 1.0, 1.6)), 'folha'))
            sc.add(Group(ring, k=0.8, name='louros'))
        elif chapeu == 'turbante':
            pal['turbante'] = spec.get('cor_turbante', '#f1ede0')
            pal['joia'] = '#2fb3a0'
            t = [(Ellipsoid(rig.hl((0, 5.2, -0.4)), (10.6, 6.8, 10.4)), 'turbante'),
                 (Ellipsoid(rig.hl((0, 9.2, -0.4)), (8.0, 4.8, 8.0)), 'turbante'),
                 (Torus(rig.hl((0, 2.6, -0.4)), 9.4, 2.0, frame_y((0.1, 1, 0.15))), 'turbante')]
            sc.add(Group(t, k=1.4, name='turbante'))
            sc.add(Group([(Sphere(rig.hl((0, 4.2, 10.6)), 1.6), 'joia')], name='joia'))
        elif chapeu == 'gorro_medieval':
            pal['gorro'] = spec.get('cor_gorro', '#a8322d')
            g = [(Ellipsoid(rig.hl((1.2, 8.0, -0.4)), (11.6, 3.8, 11.0), rotz(np.radians(-8))), 'gorro'),
                 (Torus(rig.hl((0, 4.8, -0.4)), 8.6, 1.3, frame_y((0, 1, 0))), 'gorro')]
            sc.add(Group(g, k=1.2, name='gorro'))
        elif chapeu == 'solideu':
            s = Ellipsoid(rig.hl((0, 4.6, -0.5)), (9.2, 6.6, 9.2))
            sc.add(Group([(s, 'escuro')], cuts=[HalfSpace((0, -1, 0), -(rig.head[1] + 2.6))], name='solideu'))
        elif chapeu == 'diadema':
            sc.add(Group([(Torus(rig.hl((0, 4.6, -0.6)), 8.9, 0.65, frame_y((0, 1, -0.28))), 'ouro')], name='diadema'))
        elif chapeu == 'quepe':
            pal['quepe'] = '#c8332f'
            q = [(Cyl(rig.hl((1.0, 14.6, -1.0)), 5.4, 2.6, frame_y((0.15, 1, 0)), rr=0.8), 'quepe'),
                 (Torus(rig.hl((1.0, 12.8, -1.0)), 5.0, 0.8, frame_y((0.15, 1, 0))), 'ouro')]
            sc.add(Group(q, k=0.5, name='quepe'))
        elif chapeu == 'oculos':
            # óculos de aviador apoiados na testa (viajante do tempo)
            pal['tira'] = '#3a2a22'
            pal['lente'] = '#7fe0ff'
            pal['aro'] = '#c99a3a'
            sc.add(Group([(Torus(rig.hl((0, 4.4, -0.4)), 9.0, 0.9, frame_y((0, 1, -0.15))), 'tira')], name='tira'))
            for s in (-1, 1):
                c = rig.hl((s * 3.4, 5.4, 7.9))
                rot = frame_y((s * 0.25, 0.35, 1.0), (0, 1, 0))
                sc.add(Group([(Cyl(c, 2.5, 1.1, rot, rr=0.4), 'aro')], name='aro'))
                sc.add(Group([(Cyl(c + rot @ np.array([0, 1.0, 0]), 1.8, 0.4, rot), 'lente')], name='lente'))
        elif chapeu == 'coroa_rei':
            pal['coroa'] = '#f2c43c'
            pal['gema'] = '#d0344a'
            pal['gema2'] = '#3d7fd6'
            c = rig.hl((0, 9.5, -0.5))
            partes = [(Cyl(c, 7.2, 2.0, frame_y((0, 1, 0)), rr=0.5), 'coroa')]
            for ang in range(0, 360, 45):
                a = np.radians(ang)
                p = c + np.array([6.6 * np.sin(a), 2.0, 6.6 * np.cos(a)])
                partes.append((Capsule(p, p + np.array([0, 3.8, 0]), 1.2, 0.3), 'coroa'))
            sc.add(Group(partes, k=0.6, cuts=[Cyl(c + np.array([0, 2.6, 0]), 5.6, 3.0, frame_y((0, 1, 0)))], name='coroa'))
            sc.add(Group([(Sphere(c + np.array([0, 0.3, 7.2]), 1.3), 'gema')], name='gema'))
            sc.add(Group([(Sphere(c + np.array([5.1, 0.3, 5.1]), 1.0), 'gema2'), (Sphere(c + np.array([-5.1, 0.3, 5.1]), 1.0), 'gema2')], name='gema2'))

    # ---------------------------------------------------------------- objeto nas maos
    add_item(sc, pal, spec.get('segura_agora'), rig)
    return sc, pal


def add_item(sc, pal, item, rig):
    if not item:
        return
    hR, hL = rig.handR, rig.handL
    mid = (hR + hL) / 2
    if item == 'cajado':
        base = np.array([hR[0] - 0.5, 1.0, hR[2] + 0.5])
        top = np.array([hR[0] - 0.5, 98.0, hR[2] + 0.5])
        sc.add(Group([(Capsule(base, top, 1.3, 1.1), 'madeira'), (Sphere(top + np.array([0, 1.6, 0]), 2.6), 'ouro')], k=1.0, name='cajado'))
    elif item == 'esquadro':
        pal['esquadro'] = '#e8c25a'
        c = hR + np.array([4.0, 4.0, 2.5])
        rot = frame_y((0, 1, 0), (0.25, 0, 1))
        outer = TriPrism(c, (-4, -6), (-4, 9), (10, -6), 0.7, rot)
        inner = TriPrism(c, (-1.8, -3.6), (-1.8, 3.6), (4.0, -3.6), 2.0, rot)
        sc.add(Group([(outer, 'esquadro')], cuts=[inner], name='esquadro'))
    elif item == 'compasso':
        pal['latao'] = '#d9b24a'
        top = hR + np.array([0.5, 6.0, 1.0])
        sc.add(Group([(Capsule(top, top + np.array([-4.5, -16, 3]), 0.9, 0.5), 'latao'),
                      (Capsule(top, top + np.array([4.5, -16, 3]), 0.9, 0.5), 'latao'),
                      (Sphere(top + np.array([0, 1.4, 0]), 1.8), 'latao')], k=0.5, name='compasso'))
    elif item == 'coroa':
        pal['coroa'] = '#f2c43c'
        pal['gema'] = '#d0344a'
        c = mid + np.array([0, 4.5, 2.5])
        parts = [(Cyl(c, 5.6, 1.8, frame_y((0, 1, 0)), rr=0.6), 'coroa')]
        for ang in range(0, 360, 60):
            a = np.radians(ang)
            p = c + np.array([5.0 * np.sin(a), 2.0, 5.0 * np.cos(a)])
            parts.append((Capsule(p, p + np.array([0, 3.6, 0]), 1.1, 0.4), 'coroa'))
        sc.add(Group(parts, k=0.6, cuts=[Cyl(c + np.array([0, 2.0, 0]), 4.2, 3.0, frame_y((0, 1, 0)))], name='coroa'))
        sc.add(Group([(Sphere(c + np.array([0, 0.2, 5.6]), 1.1), 'gema')], name='gema'))
    elif item == 'astrolabio':
        pal['latao'] = '#cfa64a'
        c = hR + np.array([1.5, 6.5, 3.0])
        rot = frame_y((0, 0, 1), (0, 1, 0))
        sc.add(Group([(Cyl(c, 6.0, 0.7, rot, rr=0.3), 'latao'),
                      (Torus(c, 6.2, 0.8, rot), 'latao'),
                      (Sphere(c + np.array([0, 7.4, 0]), 1.3), 'latao')], k=0.4, name='astrolabio'))
        sc.marks['astrolabio'] = c
    elif item == 'lousa':
        pal['lousa'] = '#27463a'
        c = mid + np.array([0, 5.5, 2.6])
        rot = frame_y((0, 1, 0), (0, 0.15, 1))
        sc.add(Group([(Box(c, (8.2, 6.6, 1.0), rot, rr=0.4), 'madeira')], name='moldura'))
        sc.add(Group([(Box(c + rot @ np.array([0, 0, 0.7]), (7.0, 5.4, 0.5), rot), 'lousa')], name='lousa'))
        sc.marks['lousa'] = c + rot @ np.array([0, 0, 1.3])
    elif item in ('livro', 'livro_azul'):
        pal['capa_livro'] = '#9a2f2f' if item == 'livro' else '#2c4f8a'
        pal['papel'] = '#f2ead6'
        c = mid + np.array([0, 5.0, 2.6])
        rot = frame_y((0, 1, 0), (0, 0.2, 1))
        sc.add(Group([(Box(c, (5.8, 7.2, 1.9), rot, rr=0.6), 'capa_livro'),
                      (Box(c + rot @ np.array([0.6, 0, 0]), (5.4, 6.6, 1.5), rot), 'papel')], name='livro'))
        sc.marks['livro'] = c + rot @ np.array([0, 0, 2.0])
    elif item == 'coelho':
        pal['pelo'] = '#f4f2ee'
        c = mid + np.array([0, 6.0, 2.0])
        rab = [(Ellipsoid(c, (4.2, 3.8, 5.2)), 'pelo'),
               (Sphere(c + np.array([1.5, 3.8, 3.6]), 3.0), 'pelo'),
               (Capsule(c + np.array([0.2, 6.0, 2.6]), c + np.array([-0.6, 12.5, 1.0]), 1.0, 0.7), 'pelo'),
               (Capsule(c + np.array([2.8, 6.0, 2.6]), c + np.array([3.8, 12.0, 1.2]), 1.0, 0.7), 'pelo'),
               (Sphere(c + np.array([0, -1.0, -4.8]), 1.5), 'pelo')]
        sc.add(Group(rab, k=1.4, name='coelho'))
        sc.marks['coelho_olho'] = c + np.array([2.6, 4.4, 6.2])
    elif item == 'cartao':
        pal['cartao'] = '#ecdcb0'
        c = hR + np.array([1.5, 6.0, 2.0])
        rot = frame_y((0, 1, 0), (0.3, 0.1, 1))
        sc.add(Group([(Box(c, (5.4, 3.6, 0.4), rot, rr=0.2), 'cartao')], name='cartao'))
        sc.marks['cartao'] = c + rot @ np.array([0, 0, 0.6])
        sc.marks['cartao_rot'] = rot
    elif item == 'lapis':
        pal['lapis'] = '#f2c230'
        pal['grafite'] = '#2a2a2a'
        pal['madeira_clara'] = '#f1d2a8'
        pal['borracha'] = '#e07a8a'
        base = hR + np.array([0, -5.0, 0])
        top = hR + np.array([0.5, 12.0, 1.5])
        sc.add(Group([(Capsule(base, top, 1.7, 1.7), 'lapis')], name='lapis'))
        sc.add(Group([(Capsule(top, top + nv(top - base) * 4.0, 1.7, 0.2), 'madeira_clara')], name='ponta'))
        sc.add(Group([(Capsule(base - nv(top - base) * 2.0, base, 1.8), 'borracha')], name='borracha'))


ITEM_POSE = {
    'cajado': ('cajado', 'solto'),
    'esquadro': ('segura_alto', 'solto'),
    'compasso': ('segura_alto', 'solto'),
    'coroa': ('duas_maos', 'duas_maos'),
    'astrolabio': ('segura_alto', 'solto'),
    'lousa': ('duas_maos', 'duas_maos'),
    'livro': ('duas_maos', 'duas_maos'),
    'livro_azul': ('duas_maos', 'duas_maos'),
    'coelho': ('ninar', 'ninar'),
    'cartao': ('segura_alto', 'solto'),
    None: ('solto', 'solto'),
}


# =====================================================================
#  DETALHES 2D (olhos, boca, simbolos)
# =====================================================================
CILIO = hexc('#1d1311')
PUPILA = hexc('#150d0b')
ESCLERA = hexc('#f7f7f2')
BRILHO = hexc('#ffffff')


def face_details(cv, cam, info, rig, spec, eyes='open', mouth='closed', brows='normal', glow=None):
    pele = PELES[spec['pele']]
    t = tons(pele)
    fem = spec.get('feminino', False)
    cab = CABELOS.get(spec.get('cor_cabelo', 'preto'), '#302a2c')
    sb = tons(cab)[4] if spec.get('cor_cabelo') not in ('branco', 'grisalho') else tons(cab)[3]
    if spec.get('sobrancelha'):
        sb = hexc(spec['sobrancelha'])
    iris = hexc(spec.get('iris', '#5a3520'))
    for side in (-1, 1):
        p = rig.hl((side * 3.3, 0.6, 7.6))
        v = visible(cam, info, p, tol=3.0)
        if not v:
            continue
        x, y = v
        # olho 2x3 (palpebra + 2 linhas)
        x0 = x - 1 if side < 0 else x - 1
        y0 = y - 1
        if glow:
            g = hexc(glow)
            core = mix(g, hexc('#ffffff'), 0.7)
            halo = mix(t[2], g, 0.4)
            for (dx, dy) in [(-1, 1), (-1, 2), (2, 1), (2, 2), (0, 3), (1, 3)]:
                if info['hit'][min(cv.h - 1, y0 + dy), min(cv.w - 1, max(0, x0 + dx))]:
                    cv.put(x0 + dx, y0 + dy, halo)
            cv.put(x0, y0, CILIO)
            cv.put(x0 + 1, y0, CILIO)
            cv.put(x0, y0 + 1, g)
            cv.put(x0 + 1, y0 + 1, core)
            cv.put(x0, y0 + 2, shift(g, -0.12))
            cv.put(x0 + 1, y0 + 2, g)
        elif eyes == 'open':
            cv.put(x0, y0, CILIO)
            cv.put(x0 + 1, y0, CILIO)
            if fem:
                cv.put(x0 - 1 if side < 0 else x0 + 2, y0 - 1, CILIO)
            cv.put(x0, y0 + 1, ESCLERA)
            cv.put(x0 + 1, y0 + 1, iris)
            cv.put(x0, y0 + 2, shift(ESCLERA, -0.1))
            cv.put(x0 + 1, y0 + 2, PUPILA)
            cv.put(x0 + 1, y0 + 1, BRILHO if side > 0 else iris)
        elif eyes == 'happy':
            cv.put(x0, y0 + 2, CILIO)
            cv.put(x0 + 1, y0 + 1, CILIO)
        else:
            cv.put(x0, y0 + 2, CILIO)
            cv.put(x0 + 1, y0 + 2, CILIO)
        # sobrancelha
        if brows == 'brava' or glow:
            pts = [(0, -2), (1, -2), (2 if side < 0 else -1, -1)]
        else:
            pts = [(-1 if side < 0 else 2, -1), (0, -2), (1, -2)]
        for dx, dy in pts:
            cv.put(x0 + dx, y0 + dy, sb)
        if spec.get('idoso') or spec.get('sobrancelha_grossa'):
            cv.put(x0, y0 - 3, sb)
            cv.put(x0 + 1, y0 - 3, sb)
    # boca
    pm = rig.hl((0, -4.4, 7.5))
    v = visible(cam, info, pm, tol=3.0)
    if v and not spec.get('barba_cobre_boca'):
        x, y = v
        lab = mix(t[4], hexc('#b8403f'), 0.5) if fem else t[4]
        if mouth == 'open' or glow == 'grito':
            cv.put(x - 1, y - 1, t[4])
            cv.put(x, y - 1, t[4])
            cv.put(x + 1, y - 1, t[4])
            cv.put(x - 1, y, hexc('#5a1a1a'))
            cv.put(x, y, hexc('#c8504f'))
            cv.put(x + 1, y, hexc('#5a1a1a'))
        elif mouth == 'smile':
            cv.put(x - 2, y - 1, lab)
            cv.put(x - 1, y, lab)
            cv.put(x, y, lab)
            cv.put(x + 1, y, lab)
            cv.put(x + 2, y - 1, lab)
        else:
            cv.put(x - 1, y, lab)
            cv.put(x, y, lab)
            cv.put(x + 1, y, lab)
    if fem or spec.get('bochecha'):
        for side in (-1, 1):
            v = visible(cam, info, rig.hl((side * 5.0, -2.4, 6.4)), tol=3.0)
            if v:
                cv.put(v[0], v[1], mix(t[2], hexc('#ff6b6b'), 0.35))


def item_details(cv, cam, info, sc, spec):
    if 'lousa' in sc.marks:
        v = visible(cam, info, sc.marks['lousa'], tol=3.0)
        if v:
            x, y = v
            giz = hexc('#f4f4ec')
            for (dx, dy) in [(-1, -3), (0, -3), (1, -3), (-2, -2), (2, -2), (-2, -1), (2, -1), (-2, 0), (2, 0), (-2, 1), (2, 1), (-1, 2), (0, 2), (1, 2)]:
                cv.put(x + dx, y + dy, giz)
    if 'cartao' in sc.marks:
        v = visible(cam, info, sc.marks['cartao'], tol=3.0)
        if v:
            x, y = v
            for (dx, dy) in [(-3, -1), (-1, -1), (2, -1), (-2, 1), (1, 1), (3, 1), (0, 0)]:
                cv.put(x + dx, y + dy, hexc('#5a4a30'))
    if 'livro' in sc.marks:
        v = visible(cam, info, sc.marks['livro'], tol=3.0)
        if v:
            x, y = v
            cv.hline(x - 2, x + 2, y - 2, hexc('#e8c25a'))
            cv.hline(x - 1, x + 1, y, hexc('#e8c25a'))
    if 'coelho_olho' in sc.marks:
        v = visible(cam, info, sc.marks['coelho_olho'], tol=3.0)
        if v:
            cv.put(v[0], v[1], hexc('#2a1d1a'))
    if 'astrolabio' in sc.marks:
        v = visible(cam, info, sc.marks['astrolabio'], tol=3.0)
        if v:
            x, y = v
            cv.put(x, y, hexc('#7a5a22'))
            cv.put(x + 1, y - 1, hexc('#7a5a22'))
            cv.put(x - 1, y + 1, hexc('#7a5a22'))


def torso_details(cv, cam, info, rig, spec):
    roupa = spec['roupa']
    if roupa['tipo'] == 'camiseta':
        # simbolo de infinito na camiseta
        v = visible(cam, info, rig.chest + np.array([0, 1.0, 6.9]), tol=3.0)
        if v:
            x, y = v
            c = hexc(roupa.get('estampa', '#2f78c4'))
            for (dx, dy) in [(-2, -1), (-1, -1), (1, -1), (2, -1), (-3, 0), (0, 0), (3, 0), (-2, 1), (-1, 1), (1, 1), (2, 1)]:
                cv.put(x + dx, y + dy, c)
    if roupa['tipo'] in ('uniforme', 'casaco'):
        for yy in (-2, -6, -10):
            v = visible(cam, info, rig.chest + np.array([1.8, yy + 4, 6.6]), tol=3.0)
            if v:
                cv.put(v[0], v[1], hexc('#f0c44a'))


# =====================================================================
#  SPRITES
# =====================================================================
def sprite(spec, direcao='SE', frame=0, eyes='open', mouth='closed', brows='normal', glow=None,
           pose=None, item=True):
    seg = spec.get('segura') if item else None
    pr, pl = ITEM_POSE.get(seg, ('solto', 'solto'))
    if frame != 0:
        pr, pl = 'solto', 'solto'
        seg = None if seg not in ('cajado',) else seg
        if seg == 'cajado':
            pr = 'cajado'
    if pose == 'ataque':
        pr, pl = 'ataque', 'apoio'
        seg = spec.get('arma_ataque', seg)
    rig = Rig(spec.get('feminino', False), frame, pr, pl)
    spec2 = dict(spec)
    spec2['segura_agora'] = seg
    sc, pal = build(spec2, rig, mouth)
    cam = Camera(W, H, CX, CY, PITCH, DIRS[direcao])
    cv, info = render(sc, cam, pal)
    if direcao in ('SE', 'SW'):
        face_details(cv, cam, info, rig, spec, eyes, mouth, brows, glow)
        torso_details(cv, cam, info, rig, spec)
    item_details(cv, cam, info, sc, spec)
    return cv


ELENCO = {
    'aluno': dict(pele='morena', iris='#4a2a18', cabelo='espetado', cor_cabelo='castanho_esc', bochecha=True,
                  roupa=dict(tipo='camiseta', cor='#eeeeea', manga_curta=True, estampa='#2f78c4', manga='#eeeeea'),
                  calca='#2f4f8f', sapato='#d8473f', tenis=True, mochila='#e0832f',
                  capa=dict(tipo='cachecol', cor='#c8313b'), arma_ataque='lapis'),
    'tales': dict(tipo='geometria', pele='media', idoso=True, cabelo='curto', cor_cabelo='grisalho',
                  barba='cheia', cor_barba='grisalho',
                  roupa=dict(tipo='toga', cor='#b9a46e', faixa='#6f5a30', braco_nu=True, barra='#6f5a30'),
                  calcado='sandalia', sapato='#7a5230', segura='cajado', capa=dict(tipo='manto', cor='#8a6a3a')),
    'pitagoras': dict(tipo='geometria', pele='media', idoso=True, cabelo='cacheado', cor_cabelo='branco',
                      barba='longa', cor_barba='branco',
                      roupa=dict(tipo='toga', cor='#efece2', faixa='#7b3fa0', braco_nu=True, barra='#7b3fa0'),
                      calcado='sandalia', sapato='#7a5230', chapeus=['louros'], segura='esquadro',
                      capa=dict(tipo='manto', cor='#6a3590')),
    'euclides': dict(tipo='logica', pele='media', idoso=True, cabelo='careca', cor_cabelo='grisalho',
                     barba='cheia', cor_barba='grisalho',
                     roupa=dict(tipo='toga', cor='#4f6fae', faixa='#e8e2cf', barra='#e8e2cf'),
                     calcado='sandalia', sapato='#7a5230', segura='compasso', capa=dict(tipo='manto', cor='#33497a')),
    'arquimedes': dict(tipo='geometria', pele='media', sobrancelha_grossa=True, cabelo='cacheado',
                       cor_cabelo='castanho', barba='curta', cor_barba='castanho',
                       roupa=dict(tipo='toga', cor='#c25a3a', faixa='#f0e6cc', braco_nu=True, barra='#f0e6cc'),
                       calcado='sandalia', sapato='#7a5230', segura='coroa'),
    'hipatia': dict(tipo='algebra', pele='media', iris='#5a3a20', cabelo='longo', cor_cabelo='castanho_esc',
                    feminino=True,
                    roupa=dict(tipo='vestido_grego', cor='#e6e1f2', faixa='#4a7cc2', cinto='#d9b04a', braco_nu=True,
                               barra='#4a7cc2'),
                    calcado='sandalia', sapato='#7a5230', chapeus=['diadema'], segura='astrolabio',
                    capa=dict(tipo='manto', cor='#3c66a8')),
    'brahmagupta': dict(tipo='aritmetica', pele='morena', idoso=True, cabelo='coque_alto', cor_cabelo='grisalho',
                        barba='pontuda', cor_barba='grisalho',
                        roupa=dict(tipo='dhoti', cor='#e08a2a', xale='#f6f0de', braco_nu=True),
                        calca='#f3ead2', calcado='sandalia', sapato='#6a4628', segura='lousa'),
    'alkhwarizmi': dict(tipo='algebra', pele='media', sobrancelha_grossa=True, cabelo=None, cor_cabelo='preto',
                        barba='cheia', cor_barba='castanho_esc',
                        roupa=dict(tipo='tunica', cor='#2f7f86', cinto='#d9b04a', punho='#d9b04a'),
                        calca='#efe8d6', sapato='#5a3a22', chapeus=['turbante'], cor_turbante='#f3eee0',
                        segura='livro', capa=dict(tipo='manto', cor='#1f5a60')),
    'fibonacci': dict(tipo='logica', pele='clara', iris='#4f6e3a', cabelo='medieval', cor_cabelo='castanho',
                      bochecha=True, roupa=dict(tipo='tunica', cor='#3f7d4a', cinto='#6a4024', gola='#d9c38a'),
                      calca='#7a2f2f', sapato='#4a2e1e', chapeus=['gorro_medieval'], cor_gorro='#a8322d',
                      segura='coelho'),
    'ada': dict(tipo='logica', pele='clara', iris='#46607e', cabelo='vitoriano', cor_cabelo='castanho_esc',
                feminino=True, roupa=dict(tipo='vestido', cor='#5b3f8f', manga='#5b3f8f'),
                calca='#5b3f8f', sapato='#2a2030', segura='cartao'),
    'gauss': dict(tipo='aritmetica', pele='clara', idoso=True, iris='#4f6f96', cabelo='gauss', cor_cabelo='branco',
                  sobrancelha='#b9b6ae',
                  roupa=dict(tipo='casaco', cor='#2f3446', camisa='#f4f2ea'),
                  calca='#2a2d3a', sapato='#1d1d22', chapeus=['solideu'], segura='livro_azul',
                  capa=dict(tipo='manto', cor='#1e2233')),
}


def npc_frames(nome):
    """SE: [0] parado [1] piscar [2] falar [3] brilho | SW: [4] parado [5] piscar [6] falar [7] brilho [8] ataque."""
    s = ELENCO[nome]
    cor = GLOW.get(s.get('tipo', ''), '#ffd84a')
    fr = []
    for d in ('SE', 'SW'):
        fr += [sprite(s, d), sprite(s, d, eyes='closed'), sprite(s, d, mouth='open'),
               sprite(s, d, glow=cor, brows='brava')]
    fr.append(sprite(s, 'SW', glow=cor, brows='brava', mouth='open', pose='ataque'))
    return fr


def aluno_frames():
    """SE: 0 parado,1 piscar,2 falar,3-6 andar | NE: 7 parado, 8-11 andar | SW: 12, 13-16 | NW: 17, 18-21 | 22 ataque NE."""
    s = ELENCO['aluno']
    fr = [sprite(s, 'SE'), sprite(s, 'SE', eyes='closed'), sprite(s, 'SE', mouth='open')]
    fr += [sprite(s, 'SE', k) for k in (1, 2, 3, 4)]
    for d in ('NE', 'SW', 'NW'):
        fr += [sprite(s, d)] + [sprite(s, d, k) for k in (1, 2, 3, 4)]
    fr.append(sprite(s, 'NE', pose='ataque'))
    return fr


def sheet(frames):
    sh = Canvas(W * len(frames), H)
    for i, f in enumerate(frames):
        sh.blit_fast(f, i * W, 0)
    return sh


# =====================================================================
#  ROUPAS DO ALUNO (compradas na Loja do Tempo)
# =====================================================================
def _aluno_com(**mud):
    s = dict(ELENCO['aluno'])
    roupa = dict(s['roupa'])
    roupa.update(mud.pop('roupa', {}))
    s['roupa'] = roupa
    s.update(mud)
    return s


ROUPAS = {
    'genio_azul': _aluno_com(roupa=dict(cor='#3f6fd8', manga='#3f6fd8', estampa='#ffd84a'), calca='#262b3a',
                             sapato='#f2f2f2', mochila='#2f9c8e', capa=dict(tipo='cachecol', cor='#ffd84a')),
    'ninja': _aluno_com(roupa=dict(cor='#2a2830', manga='#2a2830', estampa='#e0484a'), calca='#1d1c22', sapato='#2a2a2e',
                        mochila='#3a3440', capa=dict(tipo='cachecol', cor='#d8313b')),
    'viajante': _aluno_com(roupa=dict(cor='#2f6f6a', manga='#2f6f6a', estampa='#e8c25a'), calca='#6a4a32',
                           sapato='#4a2e1e', tenis=False, mochila='#8a5a32', capa=dict(tipo='cachecol', cor='#d9a441'),
                           chapeus=['oculos']),
    'cientista': _aluno_com(roupa=dict(tipo='casaco', cor='#f0f0ec', camisa='#3a8fd8', manga='#f0f0ec', manga_curta=False),
                            calca='#3a4a6a', sapato='#2a2a2e', tenis=False, mochila=None,
                            capa=dict(tipo='cachecol', cor='#3aa55a'), chapeus=['oculos']),
    'realeza_pi': _aluno_com(roupa=dict(cor='#6a3fa0', manga='#6a3fa0', estampa='#ffd84a'), calca='#2f2448',
                             sapato='#ffd84a', mochila='#c9a44a', capa=dict(tipo='cachecol', cor='#ffd84a'),
                             chapeus=['coroa_rei']),
}


def aluno_frames_spec(s):
    """Mesmos quadros do aluno, para outra roupa."""
    fr = [sprite(s, 'SE'), sprite(s, 'SE', eyes='closed'), sprite(s, 'SE', mouth='open')]
    fr += [sprite(s, 'SE', k) for k in (1, 2, 3, 4)]
    for d in ('NE', 'SW', 'NW'):
        fr += [sprite(s, d)] + [sprite(s, d, k) for k in (1, 2, 3, 4)]
    fr.append(sprite(s, 'NE', pose='ataque'))
    return fr


def coelhinho():
    """Coelho pequeno (2 quadros: sentado e pulando) para a coelheira de Fibonacci."""
    from render3d import Scene, Group, Sphere, Ellipsoid, Capsule, Camera, render
    quadros = []
    for pulo in (0.0, 4.0):
        sc = Scene()
        c = np.array([0, 4.0 + pulo, 0])
        esticado = 1.25 if pulo else 1.0
        sc.add(Group([(Ellipsoid(c, (3.6, 3.2, 4.4 * esticado)), 'pelo'), (Sphere(c + np.array([0, 2.8, 3.4]), 2.6), 'pelo'),
                      (Capsule(c + np.array([-1.0, 4.6, 2.6]), c + np.array([-1.6, 10.0, 1.4]), 0.9, 0.6), 'pelo'),
                      (Capsule(c + np.array([1.0, 4.6, 2.6]), c + np.array([1.8, 10.0, 1.4]), 0.9, 0.6), 'pelo'),
                      (Sphere(c + np.array([0, 0.6, -4.4]), 1.4), 'rabo')], k=1.2))
        cam = Camera(24, 24, 12, 21, PITCH, 45.0)
        cv, info = render(sc, cam, {'pelo': '#f4f2ee', 'rabo': '#ffffff'})
        x, y, _ = cam.project(c + np.array([0.6, 3.3, 5.6]))
        cv.put(int(x), int(y), hexc('#2a1d1a'))
        quadros.append(cv)
    sh = Canvas(48, 24)
    sh.blit_fast(quadros[0], 0, 0)
    sh.blit_fast(quadros[1], 24, 0)
    return sh
