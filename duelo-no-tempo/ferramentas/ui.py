"""Elementos de interface e efeitos: logo, icones, brilhos, cursor, plataformas."""
import numpy as np
from pixel import Canvas, hexc, mix, shift, tons, m_poly, m_ellipse, dilate4, dilate8
import fonte as F


def logo():
    """'DUELO NO TEMPO' em letras grandes com contorno, degrade e sombra."""
    linhas = ['DUELO', 'NO TEMPO']
    esc = 5
    larg = max(F.text_width(l, bold=True) for l in linhas) * esc + 40
    alt = len(linhas) * (F.CELL_H - 2) * esc + 40
    cv = Canvas(larg, alt)
    mask_cv = Canvas(larg, alt)
    y = 6
    for l in linhas:
        w = F.text_width(l, bold=True) * esc
        F.draw_text(mask_cv, (larg - w) // 2, y, l, '#ffffff', bold=True, scale=esc)
        y += (F.CELL_H - 2) * esc
    m = mask_cv.opaque()
    ys = np.nonzero(m.any(axis=1))[0]
    y0, y1 = ys.min(), ys.max()
    # sombra
    sh = np.zeros_like(m)
    sh[6:, 4:] = m[:-6, :-4]
    cv.paint(dilate4(dilate4(sh)), hexc('#0b0f1c'))
    # contorno grosso
    o2 = dilate8(dilate8(dilate8(m)))
    cv.paint(o2, hexc('#1a1026'))
    cv.paint(dilate8(dilate8(m)) & ~m, hexc('#6a2a8a'))
    # degrade por linha (ouro -> laranja) com faixa de brilho
    for yy in range(y0, y1 + 1):
        t = (yy - y0) / max(1, y1 - y0)
        row = m[yy]
        c = mix(hexc('#fff2a0'), hexc('#ff8a2a'), t ** 0.8)
        if (yy - y0) % (F.CELL_H - 2) * esc in (0,):
            c = hexc('#ffffff')
        cv.a[yy, row] = c
    # brilho ciano no topo de cada letra
    top = m & ~np.roll(m, 1, axis=0)
    cv.paint(top, hexc('#ffffff'))
    return cv


def icone(nome):
    c = Canvas(24, 24)
    o = hexc('#151022')
    if nome == 'maquina':
        c.ellipse(1, 1, 22, 22, o)
        c.ellipse(2, 2, 21, 21, hexc('#d3a24a'))
        c.ellipse(5, 5, 18, 18, hexc('#6ff3ff'))
        c.ellipse(7, 7, 16, 16, hexc('#bff8ff'))
        c.vline(11, 6, 12, o)
        c.hline(11, 15, 12, o)
    elif nome == 'album':
        c.rect(3, 2, 18, 21, o)
        c.rect(4, 3, 17, 20, hexc('#3a64b0'))
        c.rect(7, 5, 20, 22, o)
        c.rect(8, 6, 19, 21, hexc('#f2ead6'))
        c.rect(10, 8, 17, 14, hexc('#d9a441'))
        c.hline(10, 17, 17, hexc('#7a6a5a'))
        c.hline(10, 15, 19, hexc('#7a6a5a'))
    elif nome == 'mochila':
        c.rect(5, 4, 18, 22, o)
        c.rect(6, 5, 17, 21, hexc('#e0832f'))
        c.rect(8, 13, 15, 20, hexc('#c06a20'))
        c.rect(8, 1, 15, 5, o)
        c.rect(9, 2, 14, 4, hexc('#e0832f'))
        c.hline(8, 15, 15, hexc('#f2c27a'))
    elif nome == 'ajuda':
        c.ellipse(1, 1, 22, 22, o)
        c.ellipse(2, 2, 21, 21, hexc('#3aa55a'))
        F.draw_text(c, 7, 4, '?', '#ffffff', bold=True)
    elif nome == 'som':
        c.poly([(3, 9), (8, 9), (13, 4), (13, 19), (8, 14), (3, 14)], hexc('#e8e8f0'))
        for r in (4, 7):
            for a in range(-40, 41, 10):
                x = 13 + int(r * np.cos(np.radians(a)))
                y = 11 + int(r * np.sin(np.radians(a)))
                c.put(x, y, hexc('#9fe8ff'))
    elif nome == 'sem_som':
        c.poly([(3, 9), (8, 9), (13, 4), (13, 19), (8, 14), (3, 14)], hexc('#9a9aa8'))
        c.line([(15, 8), (21, 15)], hexc('#ff5a5a'), 2)
        c.line([(21, 8), (15, 15)], hexc('#ff5a5a'), 2)
    elif nome == 'sair':
        c.rect(3, 3, 14, 21, o)
        c.rect(4, 4, 13, 20, hexc('#7a5a3a'))
        c.put(11, 12, hexc('#f2d27a'))
        c.poly([(14, 10), (19, 10), (19, 7), (23, 12), (19, 17), (19, 14), (14, 14)], hexc('#6dff9e'))
    elif nome == 'moeda':
        c.ellipse(2, 2, 21, 21, hexc('#8a5a12'))
        c.ellipse(3, 3, 20, 20, hexc('#f2c43c'))
        c.ellipse(6, 6, 17, 17, hexc('#d9a12a'))
        F.draw_text(c, 9, 3, '∞'[:0] + 'π', '#fff2a0', bold=True)
        c.put(7, 5, hexc('#ffffff'))
        c.put(6, 6, hexc('#ffffff'))
    elif nome == 'trofeu':
        c.poly([(5, 3), (18, 3), (17, 11), (14, 14), (9, 14), (6, 11)], hexc('#f2c43c'))
        c.rect(10, 14, 13, 17, hexc('#d9a12a'))
        c.rect(7, 18, 16, 21, hexc('#8a5a12'))
        c.line([(5, 5), (2, 6), (3, 9), (6, 10)], hexc('#f2c43c'))
        c.line([(18, 5), (21, 6), (20, 9), (17, 10)], hexc('#f2c43c'))
        c.put(8, 5, hexc('#fff6c0'))
        c.put(8, 6, hexc('#fff6c0'))
    elif nome == 'loja':
        c.poly([(3, 7), (20, 7), (18, 20), (5, 20)], hexc('#e0483a'))
        c.rect(5, 10, 18, 11, hexc('#ffffff'))
        c.line([(8, 7), (8, 3), (15, 3), (15, 7)], hexc('#f2f2f2'), 2)
        F.draw_text(c, 9, 9, '$', '#ffd84a', bold=True)
    elif nome == 'roupa':
        c.poly([(7, 3), (16, 3), (21, 7), (18, 11), (16, 9), (16, 21), (7, 21), (7, 9), (5, 11), (2, 7)], hexc('#3f6fd8'))
        c.poly([(10, 3), (13, 3), (11, 6)], hexc('#ffd84a'))
        F.draw_text(c, 9, 10, '∞', '#ffd84a')
    c.outline(hexc('#151022'))
    return c


def brilho(r=32, passos=6):
    """Brilho circular em degraus (para modo aditivo)."""
    n = r * 2
    c = Canvas(n, n)
    ys, xs = np.mgrid[0:n, 0:n]
    d = np.sqrt((xs + 0.5 - r) ** 2 + (ys + 0.5 - r) ** 2) / r
    k = np.clip(1 - d, 0, 1) ** 1.6
    k = np.floor(k * passos) / passos
    c.a[..., 0:3] = 255
    c.a[..., 3] = (k * 255).astype(np.uint8)
    return c


def faisca():
    c = Canvas(7, 7)
    w = hexc('#ffffff')
    for i in range(7):
        c.put(3, i, w)
        c.put(i, 3, w)
    c.put(2, 2, hexc('#ffffff', 160))
    c.put(4, 4, hexc('#ffffff', 160))
    c.put(2, 4, hexc('#ffffff', 160))
    c.put(4, 2, hexc('#ffffff', 160))
    return c


def cursor_tile():
    c = Canvas(66, 34)
    pts = [(33, 1), (65, 17), (33, 33), (1, 17)]
    m = m_poly(66, 34, pts)
    inner = m_poly(66, 34, [(33, 3), (61, 17), (33, 31), (5, 17)])
    c.paint(m & ~inner, hexc('#ffffff', 230))
    c.paint(inner, hexc('#ffffff', 40))
    return c


def plataforma(larg, alt, cor_runa):
    c = Canvas(larg + 8, alt + 16)
    cx, cy = (larg + 8) // 2, alt // 2 + 4
    base = m_ellipse(c.w, c.h, 4, 4 + 6, larg + 3, alt + 3 + 6)
    topo = m_ellipse(c.w, c.h, 4, 4, larg + 3, alt + 3)
    c.paint(base, hexc('#14101c'))
    c.paint(topo, hexc('#2a2638'))
    inner = m_ellipse(c.w, c.h, 4 + larg // 8, 4 + alt // 8, larg + 3 - larg // 8, alt + 3 - alt // 8)
    c.paint(topo & ~inner, hexc('#363048'))
    ring = inner & ~m_ellipse(c.w, c.h, 6 + larg // 8, 6 + alt // 8, larg + 1 - larg // 8, alt + 1 - alt // 8)
    c.paint(ring, hexc(cor_runa))
    # runas (simbolos matematicos) em volta
    simb = ['π', '∞', '√', 'Σ', '+', '×', '÷', '=']
    rx, ry = larg / 2 - larg / 8 - 6, alt / 2 - alt / 8 - 3
    for k, s in enumerate(simb):
        a = k * 2 * np.pi / len(simb)
        x = int(cx + rx * 0.78 * np.cos(a)) - 2
        y = int(cy + ry * 0.70 * np.sin(a)) - 6
        F.draw_text(c, x, y, s, cor_runa)
    c.outline(hexc('#0b0812'))
    return c


def marcador(tipo):
    c = Canvas(14, 18)
    if tipo == 'desafio':
        c.ellipse(0, 0, 13, 13, hexc('#1a1026'))
        c.ellipse(1, 1, 12, 12, hexc('#ffd84a'))
        c.rect(6, 3, 7, 7, hexc('#1a1026'))
        c.rect(6, 9, 7, 10, hexc('#1a1026'))
        c.poly([(5, 12), (8, 12), (6, 16)], hexc('#ffd84a'))
    elif tipo == 'vencido':
        c.ellipse(0, 0, 13, 13, hexc('#1a1026'))
        c.ellipse(1, 1, 12, 12, hexc('#3aa55a'))
        c.line([(3, 7), (6, 10), (10, 3)], hexc('#ffffff'), 2)
    elif tipo == 'trancado':
        c.rect(2, 6, 11, 14, hexc('#1a1026'))
        c.rect(3, 7, 10, 13, hexc('#a8a4b8'))
        c.ellipse(3, 0, 10, 9, hexc('#1a1026'))
        c.ellipse(5, 2, 8, 9, hexc('#00000000'[:7]))
        c.put(6, 10, hexc('#1a1026'))
    return c
