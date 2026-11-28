"""Mini renderizador 3D -> pixel art (o mesmo caminho do Dead Cells:
modelo 3D, pose, render em baixa resolucao com tons limitados).

Usa campos de distancia (SDF) com "sphere tracing" vetorizado em numpy.
Camera ortografica inclinada. Saida: Canvas RGBA com sombreamento em 5 tons
(luz quente, sombra fria), contorno de luz fria, oclusao ambiente simples,
contorno escuro colorido (sel-out) e linhas internas entre partes.
"""
import numpy as np
from pixel import Canvas, hexc, tons, mix, shift

# ------------------------------------------------------------------ util
def nv(v):
    v = np.asarray(v, dtype=float)
    n = np.linalg.norm(v)
    return v / n if n > 0 else v


def roty(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rotx(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rotz(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def frame_y(up, fwd=(0, 0, 1)):
    """Matriz cujas colunas sao eixos locais (x, y=up, z) para orientar primitivas."""
    y = nv(up)
    f = np.asarray(fwd, float)
    x = np.cross(y, f)
    if np.linalg.norm(x) < 1e-6:
        x = np.cross(y, [1, 0, 0])
    x = nv(x)
    z = np.cross(x, y)
    return np.stack([x, y, z], axis=1)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


# ------------------------------------------------------------------ primitivas
class Sphere:
    def __init__(self, c, r):
        self.c = np.asarray(c, float)
        self.r = r

    def d(self, P):
        return np.sqrt(((P - self.c) ** 2).sum(1)) - self.r


class Ellipsoid:
    def __init__(self, c, rad, rot=None):
        self.c = np.asarray(c, float)
        self.rad = np.asarray(rad, float)
        self.rot = rot

    def d(self, P):
        q = P - self.c
        if self.rot is not None:
            q = q @ self.rot
        k0 = np.sqrt(((q / self.rad) ** 2).sum(1))
        k1 = np.sqrt(((q / (self.rad ** 2)) ** 2).sum(1))
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


class Capsule:
    """Segmento a-b com raio interpolado ra->rb (cone arredondado)."""

    def __init__(self, a, b, ra, rb=None):
        self.a = np.asarray(a, float)
        self.b = np.asarray(b, float)
        self.ra = ra
        self.rb = ra if rb is None else rb
        self.ba = self.b - self.a
        self.l2 = max(1e-9, float(self.ba @ self.ba))

    def d(self, P):
        pa = P - self.a
        h = np.clip((pa @ self.ba) / self.l2, 0.0, 1.0)
        r = self.ra + (self.rb - self.ra) * h
        return np.sqrt(((pa - h[:, None] * self.ba) ** 2).sum(1)) - r


class Box:
    def __init__(self, c, half, rot=None, rr=0.0):
        self.c = np.asarray(c, float)
        self.half = np.asarray(half, float)
        self.rot = rot
        self.rr = rr

    def d(self, P):
        q = P - self.c
        if self.rot is not None:
            q = q @ self.rot
        q = np.abs(q) - (self.half - self.rr)
        return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - self.rr


class Torus:
    """Toro no plano xz local (eixo y local = normal)."""

    def __init__(self, c, R, r, rot=None):
        self.c = np.asarray(c, float)
        self.R, self.r, self.rot = R, r, rot

    def d(self, P):
        q = P - self.c
        if self.rot is not None:
            q = q @ self.rot
        x = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - self.R
        return np.sqrt(x ** 2 + q[:, 1] ** 2) - self.r


class Cyl:
    """Cilindro tampado ao longo do y local, meia-altura h."""

    def __init__(self, c, r, h, rot=None, rr=0.0):
        self.c = np.asarray(c, float)
        self.r, self.h, self.rot, self.rr = r, h, rot, rr

    def d(self, P):
        q = P - self.c
        if self.rot is not None:
            q = q @ self.rot
        dx = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - (self.r - self.rr)
        dy = np.abs(q[:, 1]) - (self.h - self.rr)
        return np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) - self.rr


class Cone:
    """Tronco de cone vertical (y local) com raios rb (baixo) e rt (topo)."""

    def __init__(self, c, h, rb, rt, rot=None, squash=1.0):
        self.c = np.asarray(c, float)
        self.h, self.rb, self.rt, self.rot, self.sq = h, rb, rt, rot, squash

    def d(self, P):
        q = P - self.c
        if self.rot is not None:
            q = q @ self.rot
        y = q[:, 1]
        t = np.clip((y + self.h) / (2 * self.h), 0, 1)
        r = self.rb + (self.rt - self.rb) * t
        rad = np.sqrt(q[:, 0] ** 2 + (q[:, 2] / self.sq) ** 2)
        dx = (rad - r) * 0.92
        dy = np.abs(y) - self.h
        return np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2)


class Group:
    """Conjunto de primitivas com uniao suave (k) e cortes. Vira uma 'parte'
    (linhas internas aparecem entre partes diferentes)."""

    def __init__(self, items, k=0.0, cuts=(), name=''):
        self.items = items          # [(prim, material)]
        self.k = k
        self.cuts = list(cuts)
        self.name = name

    def eval(self, P):
        d = None
        m = None
        raw = None
        for prim, mat in self.items:
            di = prim.d(P)
            if d is None:
                d = di
                raw = di.copy()
                m = np.full(len(P), mat, dtype=object)
            else:
                d = smin(d, di, self.k) if self.k > 0 else np.minimum(d, di)
                closer = di < raw
                m[closer] = mat
                raw = np.minimum(raw, di)
        for c in self.cuts:
            d = np.maximum(d, -c.d(P))
        return d, m


class Scene:
    def __init__(self):
        self.groups = []
        self.marks = {}   # pontos nomeados (olhos etc.) em espaco do modelo

    def add(self, group):
        self.groups.append(group)
        return group

    def eval(self, P, want_mat=True):
        dbest = np.full(len(P), 1e9)
        mbest = np.full(len(P), None, dtype=object) if want_mat else None
        pbest = np.full(len(P), -1)
        for gi, g in enumerate(self.groups):
            d, m = g.eval(P)
            better = d < dbest
            dbest = np.where(better, d, dbest)
            if want_mat:
                mbest[better] = m[better]
            pbest[better] = gi
        return dbest, mbest, pbest


# ------------------------------------------------------------------ render
class Camera:
    def __init__(self, W, H, cx, cy, pitch_deg=26.0, yaw_deg=45.0):
        self.W, self.H, self.cx, self.cy = W, H, cx, cy
        p = np.radians(pitch_deg)
        self.R = np.array([1.0, 0, 0])
        self.U = np.array([0, np.cos(p), -np.sin(p)])
        self.F = np.array([0, -np.sin(p), -np.cos(p)])
        self.rot = roty(np.radians(yaw_deg))     # modelo -> mundo
        self.inv = self.rot.T                     # mundo -> modelo

    def project(self, pm):
        w = self.rot @ np.asarray(pm, float)
        sx = self.cx + w @ self.R
        sy = self.cy - w @ self.U
        t = w @ self.F + 400.0
        return sx, sy, t


def render(scene, cam, palette, rim_color='#8fe6ff', outline='#1a1026', ao=True,
           emissive=()):
    """Renderiza a cena. palette: {material: cor_hex}."""
    W, H = cam.W, cam.H
    xs, ys = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    O = (xs - cam.cx)[..., None] * cam.R + (cam.cy - ys)[..., None] * cam.U - cam.F * 400.0
    O = O.reshape(-1, 3) @ cam.inv.T
    D = cam.inv @ cam.F
    N = O.shape[0]
    t = np.zeros(N)
    alive = np.ones(N, bool)
    hit = np.zeros(N, bool)
    mat = np.full(N, None, dtype=object)
    part = np.full(N, -1)
    for _ in range(220):
        idx = np.nonzero(alive)[0]
        if len(idx) == 0:
            break
        P = O[idx] + t[idx, None] * D
        d, m, pg = scene.eval(P)
        h = d < 0.08
        hi = idx[h]
        hit[hi] = True
        mat[hi] = m[h]
        part[hi] = pg[h]
        alive[hi] = False
        mi = idx[~h]
        t[mi] += np.maximum(d[~h] * 0.8, 0.04)
        alive[mi[t[mi] > 800]] = False
    depth = np.where(hit, t, np.inf)
    # normais
    hidx = np.nonzero(hit)[0]
    Ph = O[hidx] + t[hidx, None] * D
    e = 0.35
    nrm = np.zeros((len(hidx), 3))
    for k in range(3):
        dv = np.zeros(3)
        dv[k] = e
        a, _, _ = scene.eval(Ph + dv, want_mat=False)
        b, _, _ = scene.eval(Ph - dv, want_mat=False)
        nrm[:, k] = a - b
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    # luzes (definidas na tela) -> espaco do modelo
    L1 = cam.inv @ nv(-0.55 * cam.R + 0.70 * cam.U - 0.55 * cam.F)
    V = cam.inv @ (-cam.F)
    Rr = cam.inv @ cam.R
    ndl = np.clip(nrm @ L1, 0, 1)
    ndv = np.clip(nrm @ V, 0, 1)
    val = 0.22 + 0.58 * ndl + 0.24 * ndv
    if ao:
        a, _, _ = scene.eval(Ph + nrm * 2.0, want_mat=False)
        occ = np.clip(a / 2.0, 0, 1)
        val *= 0.80 + 0.20 * occ
    rim = (1 - np.clip(nrm @ V, 0, 1)) ** 2.2 * np.clip(nrm @ Rr, 0, 1)
    tone = np.full(len(hidx), 2)
    tone[val > 0.86] = 0
    tone[(val > 0.68) & (val <= 0.86)] = 1
    tone[(val > 0.47) & (val <= 0.68)] = 2
    tone[(val > 0.30) & (val <= 0.47)] = 3
    tone[val <= 0.30] = 4
    cache = {}
    img = np.zeros((N, 4), dtype=np.uint8)
    rimc = hexc(rim_color)
    for j, gi in enumerate(hidx):
        mname = mat[gi]
        base = palette.get(mname, '#ff00ff')
        if mname in emissive:
            img[gi] = hexc(base)
            continue
        if base not in cache:
            cache[base] = tons(base)
        c = cache[base][tone[j]]
        if rim[j] > 0.30:
            c = mix(c, rimc, 0.30 + 0.35 * min(1.0, (rim[j] - 0.30) * 2.5))
        img[gi] = c
    img = img.reshape(H, W, 4)
    depth = depth.reshape(H, W)
    part2 = part.reshape(H, W)
    mat2 = mat.reshape(H, W)
    hit2 = hit.reshape(H, W)
    # linhas internas: pixel mais distante numa borda entre partes diferentes
    inner = np.zeros((H, W), bool)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nd = np.full((H, W), np.inf)
        npart = np.full((H, W), -1)
        ys0, ys1 = max(0, dy), H + min(0, dy)
        xs0, xs1 = max(0, dx), W + min(0, dx)
        nd[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx] = depth[ys0:ys1, xs0:xs1]
        npart[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx] = part2[ys0:ys1, xs0:xs1]
        inner |= hit2 & (npart != part2) & (npart >= 0) & (depth > nd + 2.6)
    cv = Canvas(W, H)
    cv.a = img
    oc = hexc(outline)
    for y, x in zip(*np.nonzero(inner)):
        base = palette.get(mat2[y, x], '#808080')
        cv.a[y, x] = mix(tons(base)[4], oc, 0.45)
    # contorno externo (sel-out: tom escuro da cor vizinha)
    op = hit2
    out = np.zeros((H, W), bool)
    src = np.full((H, W), None, dtype=object)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        sh = np.zeros((H, W), bool)
        ys0, ys1 = max(0, dy), H + min(0, dy)
        xs0, xs1 = max(0, dx), W + min(0, dx)
        sh[ys0:ys1, xs0:xs1] = op[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
        nm = np.full((H, W), None, dtype=object)
        nm[ys0:ys1, xs0:xs1] = mat2[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
        new = sh & ~op & ~out
        src[new] = nm[new]
        out |= new
    for y, x in zip(*np.nonzero(out)):
        base = palette.get(src[y, x], '#404040')
        cv.a[y, x] = mix(tons(base)[4], oc, 0.62)
    info = dict(depth=depth, part=part2, mat=mat2, hit=hit2)
    return cv, info


def visible(cam, info, pm, tol=2.0):
    sx, sy, t = cam.project(pm)
    x, y = int(np.floor(sx)), int(np.floor(sy))
    if not (0 <= x < cam.W and 0 <= y < cam.H):
        return None
    if not info['hit'][y, x]:
        return None
    if info['depth'][y, x] < t - tol:
        return None
    return x, y


# =====================================================================
#  CENARIOS (camera em perspectiva, luzes pontuais, nevoa, texturas)
# =====================================================================
class Repeat:
    """Repete uma primitiva n vezes ao longo de um eixo (sem custo extra)."""

    def __init__(self, prim, eixo, passo, n, inicio=0.0):
        self.prim, self.eixo, self.passo, self.n, self.inicio = prim, eixo, passo, n, inicio

    def d(self, P):
        q = P.copy()
        x = q[:, self.eixo] - self.inicio
        cel = np.clip(np.round(x / self.passo), 0, self.n - 1)
        q[:, self.eixo] = x - cel * self.passo
        return self.prim.d(q)


class Fluted:
    """Coluna canelada (cilindro com sulcos verticais)."""

    def __init__(self, c, r, h, sulcos=16, prof=0.06):
        self.c = np.asarray(c, float)
        self.r, self.h, self.n, self.prof = r, h, sulcos, prof

    def d(self, P):
        q = P - self.c
        ang = np.arctan2(q[:, 2], q[:, 0])
        rr = self.r * (1 - self.prof * (0.5 + 0.5 * np.cos(ang * self.n)))
        dx = (np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - rr) * 0.85
        dy = np.abs(q[:, 1]) - self.h
        return np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2)


class Plane:
    def __init__(self, h=0.0):
        self.h = h

    def d(self, P):
        return P[:, 1] - self.h


class PCam:
    """Camera em perspectiva."""

    def __init__(self, W, H, pos, alvo, fov=50.0):
        self.W, self.H = W, H
        self.pos = np.asarray(pos, float)
        f = nv(np.asarray(alvo, float) - self.pos)
        r = nv(np.cross([0, 1, 0], f))   # +x do mundo aparece a direita
        u = np.cross(f, r)
        self.F, self.R, self.U = f, r, u
        self.k = np.tan(np.radians(fov) / 2)

    def rays(self):
        xs, ys = np.meshgrid(np.arange(self.W) + 0.5, np.arange(self.H) + 0.5)
        nx = (xs - self.W / 2) / (self.H / 2) * self.k
        ny = (self.H / 2 - ys) / (self.H / 2) * self.k
        D = self.F[None, None, :] + nx[..., None] * self.R + ny[..., None] * self.U
        D /= np.linalg.norm(D, axis=2, keepdims=True)
        return D.reshape(-1, 3)

    def project(self, p):
        v = np.asarray(p, float) - self.pos
        z = v @ self.F
        if z <= 0.1:
            return None
        x = (v @ self.R) / (z * self.k) * (self.H / 2) + self.W / 2
        y = self.H / 2 - (v @ self.U) / (z * self.k) * (self.H / 2)
        return x, y, z


def render_cena(scene, cam, palette, sol_dir, sol_cor='#ffd9a0', amb_cor='#3a4a7a',
                luzes=(), emissivo=(), nevoa_cor='#2a3050', nevoa_ini=120, nevoa_fim=900,
                nevoa_max=0.85, ceu=None, texturas=None, far=1600, contorno=True):
    """Renderiza um cenario em perspectiva com toon shading (5 tons)."""
    W, H = cam.W, cam.H
    D = cam.rays()
    N = len(D)
    O = cam.pos
    t = np.full(N, 0.5)
    alive = np.ones(N, bool)
    hit = np.zeros(N, bool)
    mat = np.full(N, None, dtype=object)
    for _ in range(260):
        idx = np.nonzero(alive)[0]
        if len(idx) == 0:
            break
        P = O + t[idx, None] * D[idx]
        d, m, _ = scene.eval(P)
        eps = 0.02 + 0.0015 * t[idx]
        h = d < eps
        hi = idx[h]
        hit[hi] = True
        mat[hi] = m[h]
        alive[hi] = False
        mi = idx[~h]
        t[mi] += np.maximum(d[~h] * 0.85, 0.02)
        alive[mi[t[mi] > far]] = False
    hidx = np.nonzero(hit)[0]
    Ph = O + t[hidx, None] * D[hidx]
    e = (0.03 + 0.002 * t[hidx])[:, None]
    nrm = np.zeros((len(hidx), 3))
    for k in range(3):
        dv = np.zeros(3)
        dv[k] = 1
        a, _, _ = scene.eval(Ph + dv * e, want_mat=False)
        b, _, _ = scene.eval(Ph - dv * e, want_mat=False)
        nrm[:, k] = a - b
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    L = nv(sol_dir)
    ndl = np.clip(nrm @ L, 0, 1)
    V = -D[hidx]
    ndv = np.clip((nrm * V).sum(1), 0, 1)
    val = 0.20 + 0.62 * ndl + 0.18 * ndv
    a, _, _ = scene.eval(Ph + nrm * 1.5, want_mat=False)
    val *= 0.78 + 0.22 * np.clip(a / 1.5, 0, 1)
    # texturas procedurais (tijolos, ladrilhos...) escurecem rejuntes
    if texturas:
        for j, gi in enumerate(hidx):
            fn = texturas.get(mat[gi])
            if fn is not None:
                val[j] *= fn(Ph[j], nrm[j])
    tone = np.full(len(hidx), 2)
    tone[val > 0.84] = 0
    tone[(val > 0.66) & (val <= 0.84)] = 1
    tone[(val > 0.46) & (val <= 0.66)] = 2
    tone[(val > 0.28) & (val <= 0.46)] = 3
    tone[val <= 0.28] = 4
    # luzes pontuais (quantizadas)
    pl = np.zeros((len(hidx), 3))
    for (pos, cor, raio, forca) in luzes:
        Lv = np.asarray(pos, float) - Ph
        dist = np.linalg.norm(Lv, axis=1)
        ndl_p = np.clip((nrm * Lv).sum(1) / np.maximum(dist, 1e-6), 0, 1)
        att = np.clip(1 - dist / raio, 0, 1) ** 1.5 * forca
        q = np.floor(ndl_p * att * 4) / 4
        pl += q[:, None] * np.array(hexc(cor)[:3], float)
    solc = np.array(hexc(sol_cor)[:3], float) / 255.0
    ambc = np.array(hexc(amb_cor)[:3], float) / 255.0
    fogc = np.array(hexc(nevoa_cor)[:3], float)
    img = np.zeros((N, 3))
    if ceu is not None:
        ys = np.repeat(np.arange(H), W)
        xs = np.tile(np.arange(W), H)
        img[:] = ceu(xs, ys)
    cache = {}
    for j, gi in enumerate(hidx):
        mn = mat[gi]
        base = palette.get(mn, '#ff00ff')
        if mn in emissivo:
            img[gi] = hexc(base)[:3]
            continue
        if base not in cache:
            cache[base] = [np.array(c[:3], float) for c in tons(base)]
        c = cache[base][tone[j]].copy()
        # tinge com a cor do sol nas partes iluminadas e com o ambiente nas sombras
        lit = ndl[j]
        c = c * (ambc * (1 - lit) * 0.55 + 0.45 + solc * lit * 0.45)
        c = c + pl[j] * 0.55
        dist = t[gi]
        f = np.clip((dist - nevoa_ini) / max(1, nevoa_fim - nevoa_ini), 0, 1) ** 1.15 * nevoa_max
        c = c * (1 - f) + fogc * f
        img[gi] = c
    img = np.clip(img, 0, 255).reshape(H, W, 3)
    dep = np.where(hit, t, np.inf).reshape(H, W)
    if contorno:
        edge = np.zeros((H, W), bool)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            nd = np.full((H, W), np.inf)
            ys0, ys1 = max(0, dy), H + min(0, dy)
            xs0, xs1 = max(0, dx), W + min(0, dx)
            nd[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx] = dep[ys0:ys1, xs0:xs1]
            edge |= np.isfinite(dep) & (nd > dep * 1.10 + 3) & (dep < far * 0.55)
        img[edge] = img[edge] * 0.55
    return img, dep
