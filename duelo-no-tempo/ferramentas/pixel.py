"""Mini biblioteca de pixel art usada pelos geradores do Hotel Infinito.

Tudo e desenhado em 1x (sem anti-aliasing) sobre arrays RGBA do numpy.
Convencao de luz: vem de cima/esquerda (estilo hotel isometrico):
topo = mais claro, lado esquerdo = medio, lado direito = mais escuro.
"""
import colorsys
import numpy as np
from PIL import Image, ImageDraw

TRANSP = (0, 0, 0, 0)


# ---------------------------------------------------------------- cores
def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3)) + (255,)


def shift(c, dl=0.0, ds=0.0, dh=0.0):
    """Ajusta luminosidade/saturacao/matiz (HLS) de uma cor RGBA."""
    r, g, b = [v / 255.0 for v in c[:3]]
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    h = (h + dh) % 1.0
    l = max(0.0, min(1.0, l + dl))
    s = max(0.0, min(1.0, s + ds))
    r, g, b = colorsys.hls_to_rgb(h, l, s)
    return (int(round(r * 255)), int(round(g * 255)), int(round(b * 255)), 255)


QUENTE = (255, 214, 140, 255)   # tom da luz principal
FRIO = (58, 52, 128, 255)       # tom das sombras
CONTORNO_BASE = (26, 16, 38, 255)


def ramp(base, hi=0.10, sh=-0.13, dk=-0.42, hue_sh=0.0):
    """Rampa de 4 tons: (luz, base, sombra, contorno).

    Luz puxada para o quente e sombra para o frio (como no Dead Cells)."""
    b = hexc(base) if isinstance(base, str) else base
    luz = mix(shift(b, hi, -0.02), QUENTE, 0.14)
    sombra = mix(shift(b, sh, 0.04), FRIO, 0.16)
    contorno = mix(shift(b, dk, 0.0), CONTORNO_BASE, 0.45)
    return (luz, b, sombra, contorno)


def tons(base):
    """5 tons para sombreamento com volume: brilho, luz, base, sombra, sombra funda."""
    b = hexc(base) if isinstance(base, str) else base
    import colorsys
    l = colorsys.rgb_to_hls(*[v / 255.0 for v in b[:3]])[1]
    k = 0.45 + 0.75 * l          # cores escuras clareiam menos (cabelo preto nao vira cinza)
    return (mix(shift(b, 0.17 * k, -0.04), QUENTE, 0.20 * k),
            mix(shift(b, 0.08 * k, -0.01), QUENTE, 0.10 * k),
            b,
            mix(shift(b, -0.11, 0.03), FRIO, 0.17),
            mix(shift(b, -0.21, 0.04), FRIO, 0.30))


# ---------------------------------------------------------------- mascaras
def m_poly(w, h, pts):
    img = Image.new('L', (w, h), 0)
    ImageDraw.Draw(img).polygon([tuple(p) for p in pts], fill=255, outline=255)
    return np.array(img) > 0


def m_ellipse(w, h, x0, y0, x1, y1):
    img = Image.new('L', (w, h), 0)
    ImageDraw.Draw(img).ellipse([x0, y0, x1, y1], fill=255, outline=255)
    return np.array(img) > 0


def m_rect(w, h, x0, y0, x1, y1):
    m = np.zeros((h, w), dtype=bool)
    x0, x1 = max(0, x0), min(w, x1 + 1)
    y0, y1 = max(0, y0), min(h, y1 + 1)
    if x1 > x0 and y1 > y0:
        m[y0:y1, x0:x1] = True
    return m


def m_line(w, h, pts, width=1):
    img = Image.new('L', (w, h), 0)
    ImageDraw.Draw(img).line([tuple(p) for p in pts], fill=255, width=width)
    return np.array(img) > 0


def m_from_rows(w, h, x, y, rows, ch='#'):
    m = np.zeros((h, w), dtype=bool)
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            if c in ch:
                xx, yy = x + i, y + j
                if 0 <= xx < w and 0 <= yy < h:
                    m[yy, xx] = True
    return m


def shifted(m, dx, dy):
    """Mascara deslocada (sem wrap)."""
    h, w = m.shape
    out = np.zeros_like(m)
    xs0, xs1 = max(0, -dx), min(w, w - dx)
    ys0, ys1 = max(0, -dy), min(h, h - dy)
    if xs1 > xs0 and ys1 > ys0:
        out[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx] = m[ys0:ys1, xs0:xs1]
    return out


def dilate4(m):
    return m | shifted(m, 1, 0) | shifted(m, -1, 0) | shifted(m, 0, 1) | shifted(m, 0, -1)


def dilate8(m):
    d = dilate4(m)
    return d | shifted(m, 1, 1) | shifted(m, -1, -1) | shifted(m, 1, -1) | shifted(m, -1, 1)


def edge_right(m, k=1):
    """Pixels da mascara a ate k pixels da borda direita."""
    e = np.zeros_like(m)
    for i in range(1, k + 1):
        e |= m & ~shifted(m, -i, 0)
    return e


def edge_left(m, k=1):
    e = np.zeros_like(m)
    for i in range(1, k + 1):
        e |= m & ~shifted(m, i, 0)
    return e


def edge_top(m, k=1):
    e = np.zeros_like(m)
    for i in range(1, k + 1):
        e |= m & ~shifted(m, 0, i)
    return e


def edge_bottom(m, k=1):
    e = np.zeros_like(m)
    for i in range(1, k + 1):
        e |= m & ~shifted(m, 0, -i)
    return e


# ---------------------------------------------------------------- canvas
class Canvas:
    def __init__(self, w, h, fill=TRANSP):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), dtype=np.uint8)
        if fill != TRANSP:
            self.a[:, :] = fill

    # -- basico
    def put(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return tuple(int(v) for v in self.a[y, x])
        return TRANSP

    def opaque(self):
        return self.a[:, :, 3] > 0

    def paint(self, mask, c):
        self.a[mask] = c

    def paint_if(self, mask, c):
        """Pinta so onde ja existe pixel opaco."""
        self.a[mask & self.opaque()] = c

    def rect(self, x0, y0, x1, y1, c):
        self.paint(m_rect(self.w, self.h, x0, y0, x1, y1), c)

    def hline(self, x0, x1, y, c):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.put(x, y, c)

    def vline(self, x, y0, y1, c):
        for y in range(min(y0, y1), max(y0, y1) + 1):
            self.put(x, y, c)

    def line(self, pts, c, width=1):
        self.paint(m_line(self.w, self.h, pts, width), c)

    def poly(self, pts, c):
        self.paint(m_poly(self.w, self.h, pts), c)

    def ellipse(self, x0, y0, x1, y1, c):
        self.paint(m_ellipse(self.w, self.h, x0, y0, x1, y1), c)

    def stamp(self, x, y, rows, cmap):
        """Carimba arte ASCII. cmap: {char: cor}; '.' e ' ' sao transparentes."""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in cmap:
                    self.put(x + i, y + j, cmap[ch])

    def blit(self, other, x, y, flip=False):
        src = other.a[:, ::-1] if flip else other.a
        h, w = src.shape[:2]
        for j in range(h):
            yy = y + j
            if not (0 <= yy < self.h):
                continue
            row = src[j]
            for i in range(w):
                if row[i][3] > 0:
                    xx = x + i
                    if 0 <= xx < self.w:
                        if row[i][3] == 255:
                            self.a[yy, xx] = row[i]
                        else:
                            self.a[yy, xx] = _blend(self.a[yy, xx], row[i])

    def blit_fast(self, other, x, y):
        """Composicao com alfa binario usando numpy (bem mais rapido)."""
        h, w = other.h, other.w
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + w), min(self.h, y + h)
        if x1 <= x0 or y1 <= y0:
            return
        src = other.a[y0 - y:y1 - y, x0 - x:x1 - x]
        dst = self.a[y0:y1, x0:x1]
        full = src[:, :, 3] == 255
        dst[full] = src[full]
        part = (src[:, :, 3] > 0) & ~full
        if part.any():
            sa = src[part][:, 3:4].astype(np.float32) / 255.0
            da = dst[part][:, 3:4].astype(np.float32) / 255.0
            oa = sa + da * (1 - sa)
            rgb = (src[part][:, :3] * sa + dst[part][:, :3] * da * (1 - sa)) / np.maximum(oa, 1e-6)
            dst[part] = np.concatenate([rgb, oa * 255], axis=1).astype(np.uint8)

    def copy(self):
        c = Canvas(self.w, self.h)
        c.a = self.a.copy()
        return c

    def flipped(self):
        c = Canvas(self.w, self.h)
        c.a = self.a[:, ::-1].copy()
        return c

    def crop(self, x0, y0, x1, y1):
        c = Canvas(x1 - x0, y1 - y0)
        c.a = self.a[y0:y1, x0:x1].copy()
        return c

    def outline(self, c, mode=4, only_outside=True):
        """Contorno externo de 1px ao redor de tudo que e opaco."""
        m = self.opaque()
        d = dilate4(m) if mode == 4 else dilate8(m)
        self.a[d & ~m] = c

    def image(self, scale=1):
        img = Image.fromarray(self.a, 'RGBA')
        if scale != 1:
            img = img.resize((self.w * scale, self.h * scale), Image.NEAREST)
        return img

    def save(self, path, scale=1):
        self.image(scale).save(path)


def _blend(dst, src):
    sa = src[3] / 255.0
    da = dst[3] / 255.0
    oa = sa + da * (1 - sa)
    if oa <= 0:
        return np.array([0, 0, 0, 0], dtype=np.uint8)
    rgb = [(src[i] * sa + dst[i] * da * (1 - sa)) / oa for i in range(3)]
    return np.array([int(rgb[0]), int(rgb[1]), int(rgb[2]), int(oa * 255)], dtype=np.uint8)


# ---------------------------------------------------------------- partes
LUZ_DIR = np.array([-0.52, -0.56, 0.64])
LUZ_DIR = LUZ_DIR / np.linalg.norm(LUZ_DIR)


def _normals(mask, shape):
    """Normais aproximadas a partir da forma da mascara (cilindro ou esfera)."""
    h, w = mask.shape
    nx = np.zeros((h, w))
    ny = np.zeros((h, w))
    rows = np.nonzero(mask.any(axis=1))[0]
    for y in rows:
        xs = np.nonzero(mask[y])[0]
        # trata segmentos separados na mesma linha
        splits = np.nonzero(np.diff(xs) > 1)[0]
        segs = np.split(xs, splits + 1)
        for s in segs:
            x0, x1 = s[0], s[-1]
            cx = (x0 + x1) / 2.0
            hw = (x1 - x0) / 2.0 + 0.75
            nx[y, s] = (s - cx) / hw
    if shape == 'sphere':
        cols = np.nonzero(mask.any(axis=0))[0]
        for x in cols:
            ys = np.nonzero(mask[:, x])[0]
            splits = np.nonzero(np.diff(ys) > 1)[0]
            for s in np.split(ys, splits + 1):
                y0, y1 = s[0], s[-1]
                cy = (y0 + y1) / 2.0
                hh = (y1 - y0) / 2.0 + 0.75
                ny[s, x] = (s - cy) / hh
    else:
        # leve gradiente vertical: topo mais iluminado
        ys_all = np.nonzero(mask.any(axis=1))[0]
        if len(ys_all):
            y0, y1 = ys_all.min(), ys_all.max()
            span = max(1, y1 - y0)
            ny = np.tile(((np.arange(h) - y0) / span * 0.55 - 0.15)[:, None], (1, w))
    nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0.0, 1.0))
    return nx, ny, nz


def render_part(cv, mask, rp, shade='right', shade_w=2, hi='left', hi_w=1,
                outline=True, outline_mode=4, extra_shade=None, shape='cyl',
                vol=True):
    """Desenha uma 'parte' (mascara) com volume, contorno e sombra.

    rp = (luz, base, sombra, contorno) ou cor base. Com vol=True a parte e
    sombreada como um objeto 3D (cilindro ou esfera) iluminado de cima/esquerda,
    com luz quente e sombra fria. O contorno e desenhado por fora da mascara."""
    if isinstance(rp, str) or (isinstance(rp, tuple) and len(rp) == 4 and isinstance(rp[0], int)):
        rp = ramp(rp)
    luz, base, sombra, cont = rp
    if not mask.any():
        return
    if outline:
        d = dilate4(mask) if outline_mode == 4 else dilate8(mask)
        cv.paint(d & ~mask, cont)
    if not vol or shape == 'flat':
        cv.paint(mask, base)
        if shade:
            s = np.zeros_like(mask)
            if 'right' in shade:
                s |= edge_right(mask, shade_w)
            if 'bottom' in shade:
                s |= edge_bottom(mask, shade_w)
            if 'left' in shade:
                s |= edge_left(mask, shade_w)
            cv.paint(s, sombra)
        if hi:
            l = np.zeros_like(mask)
            if 'left' in hi:
                l |= edge_left(mask, hi_w) & ~edge_bottom(mask, 1)
            if 'top' in hi:
                l |= edge_top(mask, hi_w)
            if shade and 'right' in shade:
                l &= ~edge_right(mask, shade_w)
            cv.paint(l, luz)
    else:
        t = tons(base)
        nx, ny, nz = _normals(mask, shape)
        inten = nx * LUZ_DIR[0] + ny * LUZ_DIR[1] + nz * LUZ_DIR[2]
        if shade and 'bottom' in shade:
            inten = inten - 0.10 * edge_bottom(mask, shade_w)
        idx = np.full(mask.shape, 2)
        idx[inten >= 0.86] = 0
        idx[(inten >= 0.66) & (inten < 0.86)] = 1
        idx[(inten >= 0.36) & (inten < 0.66)] = 2
        idx[(inten >= 0.12) & (inten < 0.36)] = 3
        idx[inten < 0.12] = 4
        for k in range(5):
            cv.paint(mask & (idx == k), t[k])
    if extra_shade is not None:
        cv.paint(extra_shade & mask, sombra)


def rim_light(cv, cor_fria=(140, 230, 255, 255), cor_quente=(255, 226, 160, 255), forca=0.42):
    """Contorno de luz: luz fria no lado direito da silhueta e quente no topo/esquerda."""
    op = cv.opaque()
    # pixels de contorno (mais externos) nao recebem luz
    borda = op & ~(shifted(op, 1, 0) & shifted(op, -1, 0) & shifted(op, 0, 1) & shifted(op, 0, -1))
    dentro = op & ~borda
    # lado direito: pixel cujo vizinho 2 a direita ja e transparente/contorno
    dir_ = dentro & ~shifted(dentro, -1, 0)
    esq = dentro & ~shifted(dentro, 1, 0)
    topo = dentro & ~shifted(dentro, 0, 1)
    a = cv.a
    for m, cor, f in ((dir_, cor_fria, forca), (esq | topo, cor_quente, forca * 0.45)):
        if not m.any():
            continue
        rgb = a[m][:, :3].astype(np.float32)
        alvo = np.array(cor[:3], dtype=np.float32)
        rgb = rgb + (alvo - rgb) * f
        a[m, :3] = np.clip(rgb, 0, 255).astype(np.uint8)


# ---------------------------------------------------------------- isometria
TW, TH = 64, 32  # tamanho do piso isometrico (2:1)


def iso(u, v, h=0.0, ox=0, oy=0):
    """Ponto de tela para coordenadas de tile (u, v) e altura h (px)."""
    return (ox + (u - v) * (TW // 2), oy + (u + v) * (TH // 2) - h)


def ipt(p):
    return (int(round(p[0])), int(round(p[1])))


def iso_box(cv, ox, oy, u0, v0, u1, v1, h0, h1, top, left, right, outline=None,
            edges=True):
    """Caixa isometrica. top/left/right sao cores; ou rampas (usa base)."""
    W, H = cv.w, cv.h
    P = lambda u, v, h: ipt(iso(u, v, h, ox, oy))
    ftop = [P(u0, v0, h1), P(u1, v0, h1), P(u1, v1, h1), P(u0, v1, h1)]
    fleft = [P(u0, v1, h1), P(u1, v1, h1), P(u1, v1, h0), P(u0, v1, h0)]
    fright = [P(u1, v0, h1), P(u1, v1, h1), P(u1, v1, h0), P(u1, v0, h0)]
    ml = m_poly(W, H, fleft)
    mr = m_poly(W, H, fright)
    mt = m_poly(W, H, ftop)
    allm = ml | mr | mt
    if outline is not None:
        cv.paint(dilate4(allm) & ~allm, outline)
    cv.paint(ml, left)
    cv.paint(mr, right)
    cv.paint(mt, top)
    if edges:
        # arestas internas: luz na quina do topo, sombra entre as faces
        e1 = shift(top, 0.06)
        cv.line([P(u0, v1, h1), P(u1, v1, h1)], e1)
        cv.line([P(u1, v1, h1), P(u1, v0, h1)], e1)
        e2 = shift(right, -0.04)
        cv.line([P(u1, v1, h1), P(u1, v1, h0)], mix(left, right, 0.5))
    return allm


def iso_diamond_mask(W, H, ox, oy, u0, v0, u1, v1, h=0):
    P = lambda u, v: ipt(iso(u, v, h, ox, oy))
    return m_poly(W, H, [P(u0, v0), P(u1, v0), P(u1, v1), P(u0, v1)])


def iso_cyl(cv, cx, cy, rx, h, ramp_side, top_col, outline=None, top_ramp=None):
    """Cilindro vertical: centro da base (cx, cy), raio rx (ry = rx/2), altura h."""
    W, H = cv.w, cv.h
    ry = max(1, rx // 2)
    body = m_rect(W, H, cx - rx, cy - h, cx + rx, cy) | m_ellipse(W, H, cx - rx, cy - ry, cx + rx, cy + ry)
    body &= ~m_rect(W, H, 0, 0, W, cy - h - 1)
    topm = m_ellipse(W, H, cx - rx, cy - h - ry, cx + rx, cy - h + ry)
    allm = body | topm
    if outline is not None:
        cv.paint(dilate4(allm) & ~allm, outline)
    luz, base, sombra, cont = ramp_side
    cv.paint(body, base)
    # faixas verticais de luz/sombra
    xs = np.arange(W)
    rel = (xs - (cx - rx)) / max(1, 2 * rx)
    band_l = (rel >= 0.08) & (rel < 0.30)
    band_s = rel >= 0.68
    band_d = rel >= 0.88
    for x in range(W):
        if band_l[x]:
            cv.paint(body & (np.arange(W)[None, :] == x), luz)
        elif band_d[x]:
            cv.paint(body & (np.arange(W)[None, :] == x), shift(sombra, -0.05))
        elif band_s[x]:
            cv.paint(body & (np.arange(W)[None, :] == x), sombra)
    cv.paint(topm, top_col)
    return allm
