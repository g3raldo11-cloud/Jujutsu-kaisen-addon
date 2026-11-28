"""Salas isometricas (estilo hotel em pixel) de cada epoca + dados para o Godot.

Gera a "casca" de cada sala (piso, paredes com papel de parede da epoca,
itens de parede e tapetes) como uma imagem unica. Moveis e personagens sao
colocados por cima no Godot (com ordenacao por profundidade).
"""
import json
import numpy as np
from pixel import Canvas, hexc, mix, shift, tons, m_poly, m_ellipse
import fonte as F

TW, TH = 64, 32
WALL_H = 118
CAP = 6
FLOOR_T = 9
MARGEM = 8

# =====================================================================
#  DADOS DAS SALAS (compartilhados com o Godot via JSON)
# =====================================================================
SALAS = {
    'laboratorio': dict(
        nome='Laboratório do Aluno', epoca='Hoje', lugar='Porão da escola',
        descricao='Aqui fica a sua Máquina do Tempo. Clique nela para viajar!',
        tam=[9, 8], piso='madeira', parede='lab', requisito=0,
        moveis=[('maquina_tempo', 3, 1), ('computador', 6, 0), ('estante_livros_v', 1, 0), ('estante_livros_u', 0, 2),
                ('cama', 0, 5), ('planta', 8, 0), ('poltrona', 7, 2), ('bau', 8, 7), ('luminaria', 0, 4)],
        parede_itens=[('janela', 'esq', 1.0, 34), ('poster_pi', 'esq', 5.5, 40), ('lousa_lab', 'dir', 3.0, 30),
                      ('relogio_parede', 'dir', 8.0, 66)],
        tapetes=[('tapete_lab', 2, 3, 4, 3)],
        npcs=[], inicio=[4, 5], volta=None, fundo=None),
    'grecia': dict(
        nome='Grécia Antiga', epoca='séc. VI – III a.C.', lugar='Mileto, Samos, Alexandria e Siracusa',
        descricao='Filósofos discutem geometria entre colunas de mármore.',
        tam=[12, 10], piso='marmore', parede='grego', requisito=0,
        moveis=[('coluna', 0, 0), ('coluna', 11, 0), ('coluna', 0, 9), ('anfora', 2, 0), ('anfora', 0, 4),
                ('oliveira', 11, 9), ('banco_marmore', 6, 0), ('banheira', 9, 4), ('piramide', 1, 6),
                ('mesa_areia', 8, 8), ('plataforma_tempo', 5, 8)],
        parede_itens=[('mosaico_pitagoras', 'dir', 3.0, 38), ('janela_grega', 'esq', 2.0, 30),
                      ('janela_grega', 'esq', 6.5, 30), ('mosaico_pi', 'dir', 8.6, 38)],
        tapetes=[('mosaico_chao', 4, 3, 4, 4)],
        npcs=[('tales', 3, 6, 'SE'), ('pitagoras', 4, 2, 'SE'), ('euclides', 8, 2, 'SW'), ('arquimedes', 9, 7, 'SW')],
        inicio=[5, 7], volta=[5, 8], fundo='grecia'),
    'alexandria': dict(
        nome='Biblioteca de Alexandria', epoca='ano 400', lugar='Alexandria, Egito Romano',
        descricao='Milhares de pergaminhos e a maior professora do seu tempo.',
        tam=[10, 9], piso='arenito', parede='egipcio', requisito=3,
        moveis=[('estante_pergaminhos_u', 0, 1), ('estante_pergaminhos_u', 0, 2), ('estante_pergaminhos_u', 0, 3),
                ('estante_pergaminhos_v', 2, 0), ('estante_pergaminhos_v', 3, 0), ('estante_pergaminhos_v', 4, 0),
                ('mesa_leitura', 5, 3), ('esfera_armilar', 8, 1), ('lamparina', 9, 0), ('lamparina', 0, 8),
                ('planta', 9, 8), ('plataforma_tempo', 2, 7)],
        parede_itens=[('farol', 'dir', 7.0, 36), ('janela_egipcia', 'esq', 6.0, 32)],
        tapetes=[('tapete_egipcio', 3, 5, 3, 2)],
        npcs=[('hipatia', 6, 6, 'SW')], inicio=[3, 7], volta=[2, 7], fundo='alexandria'),
    'bagda': dict(
        nome='Casa da Sabedoria', epoca='séc. VII – IX', lugar='Índia e Bagdá',
        descricao='Os números indianos (com o zero!) chegam a Bagdá e nasce a álgebra.',
        tam=[10, 10], piso='mosaico', parede='islamico', requisito=5,
        moveis=[('estante_livros_v', 4, 0), ('estante_livros_v', 5, 0), ('lanterna', 0, 0), ('lanterna', 9, 0),
                ('almofada', 2, 5), ('almofada', 6, 6), ('almofada', 1, 2), ('mesa_abaco', 4, 4), ('vaso', 0, 9),
                ('planta', 9, 9), ('plataforma_tempo', 5, 8)],
        parede_itens=[('janela_arco', 'esq', 4.0, 26), ('numerais', 'dir', 2.0, 46), ('janela_arco', 'dir', 7.6, 26)],
        tapetes=[('tapete_persa', 2, 3, 6, 4)],
        npcs=[('brahmagupta', 3, 6, 'SE'), ('alkhwarizmi', 7, 3, 'SW')], inicio=[5, 7], volta=[5, 8],
        fundo='bagda'),
    'pisa': dict(
        nome='Pisa Medieval', epoca='1202', lugar='Pisa, Itália',
        descricao='Fibonacci escreve o Liber Abaci e conta coelhos.',
        tam=[9, 9], piso='terracota', parede='pedra', requisito=7,
        moveis=[('coelheira', 1, 0), ('girassol', 0, 3), ('girassol', 7, 0), ('mesa_leitura', 4, 1), ('bau', 0, 7),
                ('vaso', 8, 0), ('planta', 8, 8), ('plataforma_tempo', 2, 7)],
        parede_itens=[('estandarte', 'esq', 5.5, 40), ('lousa_fibo', 'dir', 4.8, 30), ('janela_arco', 'esq', 2.6, 26)],
        tapetes=[('espiral_chao', 3, 4, 3, 3)],
        npcs=[('fibonacci', 5, 5, 'SW')], inicio=[3, 7], volta=[2, 7], fundo='pisa'),
    'seculo19': dict(
        nome='Europa do Século XIX', epoca='1843 – 1855', lugar='Londres e Göttingen',
        descricao='A Máquina Analítica e o Príncipe da Matemática.',
        tam=[11, 10], piso='parque', parede='vitoriano', requisito=8,
        moveis=[('maquina_analitica', 2, 0), ('relogio', 0, 3), ('mesa_cha', 3, 4), ('poltrona', 4, 2),
                ('telescopio', 9, 2), ('mesa_globo', 10, 4), ('estante_livros_u', 0, 6), ('estante_livros_u', 0, 7),
                ('estante_livros_v', 6, 0), ('estante_livros_v', 7, 0), ('planta', 10, 9), ('plataforma_tempo', 5, 8)],
        parede_itens=[('cartoes', 'dir', 2.2, 52), ('curva_gauss', 'dir', 8.6, 40), ('janela', 'esq', 2.0, 34),
                      ('retrato', 'esq', 4.8, 46)],
        tapetes=[('heptadecagono', 6, 4, 4, 4)],
        npcs=[('ada', 3, 6, 'SE'), ('gauss', 8, 6, 'SW')], inicio=[5, 7], volta=[5, 8], fundo='seculo19'),
}


# =====================================================================
#  PISOS
# =====================================================================
def _hash(a, b, s=0):
    h = (a * 73856093) ^ (b * 19349663) ^ (s * 83492791)
    return (h % 1000) / 1000.0


def floor_colors(style, tx, ty, fu, fv):
    """Vetorizado: retorna array (N, 3) de cores."""
    n = len(tx)
    out = np.zeros((n, 3))

    def C(h):
        return np.array(hexc(h)[:3], float)

    edge_tl = (fu < 0.035) | (fv < 0.035)
    edge_br = (fu > 0.965) | (fv > 0.965)
    hv = np.array([_hash(int(a), int(b)) for a, b in zip(tx, ty)])
    if style == 'madeira':
        plank = np.floor(fv * 4).astype(int)
        seed = np.array([_hash(int(a), int(b) * 7 + int(p)) for a, b, p in zip(tx, ty, plank)])
        base = C('#b07a48') * (0.92 + 0.12 * seed[:, None])
        out[:] = base
        seam = (fv * 4) % 1 < 0.08
        out[seam] = C('#7a4f2c')
        end = (np.abs(fu - (0.3 + 0.4 * seed)) < 0.018)
        out[end] = C('#7a4f2c')
        grain = (np.sin((fu * 40 + seed * 10)) > 0.92)
        out[grain & ~seam] *= 0.93
    elif style == 'marmore':
        base = C('#ebe6dc') * (0.96 + 0.05 * hv[:, None])
        out[:] = base
        veia = np.abs(np.sin(fu * 9 + fv * 5 + hv * 6) + 0.6 * np.sin(fu * 17 - fv * 11)) < 0.09
        out[veia] = C('#c9c1b4')
        out[edge_tl] = C('#f6f3ec')
        out[edge_br] = C('#b8b0a2')
    elif style == 'arenito':
        base = C('#dcb878') * (0.94 + 0.08 * hv[:, None])
        out[:] = base
        spk = np.array([_hash(int(a * 997), int(b * 991), 3) for a, b in zip(fu * 64, fv * 32)]) > 0.93
        out[spk] = C('#c49a5a')
        out[edge_tl] = C('#ead0a0')
        out[edge_br] = C('#a98348')
    elif style == 'mosaico':
        out[:] = C('#2f7f9a')
        du, dv = np.abs(fu - 0.5), np.abs(fv - 0.5)
        star = (du + dv < 0.34) | (np.maximum(du, dv) < 0.22)
        out[star] = C('#f1ead8')
        inner = (du + dv < 0.18)
        out[inner] = C('#d9a441')
        ring = (np.abs(np.maximum(du, dv) - 0.44) < 0.04)
        out[ring] = C('#1f5a72')
        out[edge_tl | edge_br] = C('#e8e2d0')
    elif style == 'terracota':
        par = ((tx + ty) % 2 == 0)
        out[:] = np.where(par[:, None], C('#b5643c'), C('#c97a4a'))
        out *= (0.95 + 0.06 * hv[:, None])
        out[edge_tl] = C('#d99a6a')
        out[edge_br] = C('#7f3f22')
    elif style == 'parque':
        k = (np.floor(fu * 4) + np.floor(fv * 4)).astype(int) % 2
        a = np.where(k[:, None] == 0, C('#8a5530'), C('#a66a3c'))
        out[:] = a * (0.94 + 0.08 * hv[:, None])
        seam = ((fu * 4) % 1 < 0.06) | ((fv * 4) % 1 < 0.06)
        out[seam] = C('#5e3620')
    else:
        out[:] = C('#999999')
    return out


# =====================================================================
#  PAPEL DE PAREDE (plano)  fx: 0..L  fy: 0 (chao) .. WALL_H
# =====================================================================
def wall_strip(style, L):
    cv = Canvas(L, WALL_H)
    a = cv.a
    fx = np.arange(L)[None, :].repeat(WALL_H, 0)
    fy = (WALL_H - 1 - np.arange(WALL_H))[:, None].repeat(L, 1)

    def put(mask, h):
        a[mask] = hexc(h)

    if style == 'lab':
        put(fy >= 0, '#b9cdd6')
        put((fx % 32) == 0, '#adc2cc')
        put(fy < 14, '#f2f2f0')
        put(fy == 14, '#d0d6da')
        put((fy > 70) & (fy < 75), '#7fa0b0')
        put(fy > WALL_H - 6, '#e8eef0')
    elif style == 'grego':
        put(fy >= 0, '#efe3c6')
        noise = ((fx * 7 + fy * 13) % 29 == 0)
        put(noise, '#e4d6b4')
        put(fy < 16, '#c9b48a')
        put(fy == 16, '#a8915f')
        # friso grego (meandro) perto do topo
        band = (fy >= WALL_H - 26) & (fy < WALL_H - 10)
        put(band, '#2a1d16')
        mx = fx % 16
        my = (fy - (WALL_H - 26))
        meander = band & (((my == 2) & (mx < 12)) | ((mx == 11) & (my >= 2) & (my <= 12)) | ((my == 12) & (mx >= 3) & (mx <= 11)) |
                          ((mx == 3) & (my >= 6) & (my <= 12)) | ((my == 6) & (mx >= 3) & (mx <= 7)) | ((mx == 7) & (my >= 6) & (my <= 9)))
        put(meander, '#c8643a')
        put((fy == WALL_H - 27) | (fy == WALL_H - 9), '#c8643a')
        # pilastras
        pil = (fx % 128 >= 60) & (fx % 128 < 68) & (fy >= 16) & (fy < WALL_H - 27)
        put(pil, '#f7efd9')
        put(pil & ((fx % 128 == 60) | (fx % 128 == 67)), '#d9c9a2')
    elif style == 'egipcio':
        put(fy >= 0, '#d9b36a')
        put((fx % 32 == 0) & (fy > 18), '#c9a35a')
        put((fy % 24 == 0) & (fy > 18), '#c9a35a')
        put(fy < 18, '#3f6f7a')
        put(fy == 18, '#e8c25a')
        band = (fy >= WALL_H - 24) & (fy < WALL_H - 8)
        put(band, '#25425a')
        lx = fx % 20
        ly = fy - (WALL_H - 24)
        lotus = band & (((lx >= 8) & (lx <= 11) & (ly >= 3) & (ly <= 12)) | ((np.abs(lx - 9.5) + np.abs(ly - 11) < 5) & (ly > 7)))
        put(lotus, '#5fb0a0')
        put(band & (ly == 1), '#e8c25a')
        put(band & (ly == 14), '#e8c25a')
    elif style == 'islamico':
        put(fy >= 0, '#f3ecdc')
        low = fy < 44
        put(low, '#2f7f9a')
        tx_ = fx % 16
        ty_ = fy % 16
        du, dv = np.abs(tx_ - 7.5), np.abs(ty_ - 7.5)
        star = low & ((du + dv < 6) | (np.maximum(du, dv) < 4))
        put(star, '#f1ead8')
        put(low & (du + dv < 3), '#d9a441')
        put((fy == 44) | (fy == 45), '#d9a441')
        band = (fy >= WALL_H - 18) & (fy < WALL_H - 6)
        put(band, '#1f5a72')
        put(band & ((fx + fy) % 6 < 2), '#d9a441')
    elif style == 'pedra':
        put(fy >= 0, '#b9ac98')
        row = fy // 12
        off = (row % 2) * 12
        put(((fx + off) % 24 == 0) | (fy % 12 == 0), '#8f8372')
        hv = ((fx // 24) * 31 + row * 17) % 7
        put((hv == 0) & ((fx + off) % 24 > 1) & (fy % 12 > 1), '#c7bba7')
        put(fy < 10, '#7a6e5e')
        band = (fy >= WALL_H - 14) & (fy < WALL_H - 6)
        put(band, '#7a2a2a')
        put(band & (fx % 10 < 2), '#d9b04a')
    elif style == 'vitoriano':
        put(fy >= 0, '#3e5f48')
        dx = (fx % 24) - 12
        dy = ((fy + (fx // 24) % 2 * 16) % 32) - 16
        dam = (np.abs(dx) * 1.2 + np.abs(dy) * 0.7 < 7) & ~(np.abs(dx) * 1.2 + np.abs(dy) * 0.7 < 4)
        put(dam & (fy > 46), '#4f7558')
        put(fy <= 44, '#5e3620')
        put(((fx % 48 == 4) | (fx % 48 == 43)) & (fy > 8) & (fy < 38), '#4a2a18')
        put(((fy == 8) | (fy == 38)) & ((fx % 48 > 4) & (fx % 48 < 43)), '#4a2a18')
        put((fy == 44) | (fy == 45), '#c9a44a')
        put(fy > WALL_H - 8, '#d9c9a0')
    return cv


# =====================================================================
#  ITENS DE PAREDE (desenhados planos e depois inclinados com a parede)
# =====================================================================
def wall_item(nome):
    def frame(w, h, borda, fundo, esp=2):
        c = Canvas(w, h)
        c.rect(0, 0, w - 1, h - 1, hexc(borda))
        c.rect(esp, esp, w - 1 - esp, h - 1 - esp, hexc(fundo))
        c.hline(0, w - 1, 0, shift(hexc(borda), 0.12))
        c.vline(0, 0, h - 1, shift(hexc(borda), 0.08))
        return c

    if nome in ('janela', 'janela_grega', 'janela_egipcia'):
        c = frame(30, 40, '#f2f2f0' if nome == 'janela' else '#d9c9a2', '#8fd0f0')
        for y in range(3, 37):
            c.hline(3, 26, y, mix(hexc('#6fb8e8'), hexc('#cfeefa'), y / 40))
        c.ellipse(6, 8, 16, 13, hexc('#ffffff'))
        c.ellipse(12, 6, 22, 12, hexc('#ffffff'))
        c.vline(15, 2, 37, hexc('#f2f2f0' if nome == 'janela' else '#d9c9a2'))
        c.hline(2, 27, 20, hexc('#f2f2f0' if nome == 'janela' else '#d9c9a2'))
        return c
    if nome == 'janela_arco':
        c = Canvas(28, 44)
        c.ellipse(0, 0, 27, 27, hexc('#d9a441'))
        c.rect(0, 13, 27, 43, hexc('#d9a441'))
        c.ellipse(3, 3, 24, 24, hexc('#2a3a5a'))
        c.rect(3, 14, 24, 40, hexc('#2a3a5a'))
        for y in range(4, 41, 4):
            for x in range(4, 24, 4):
                c.put(x + (y // 4) % 2 * 2, y, hexc('#f2d27a'))
        return c
    if nome == 'lousa_lab':
        c = frame(96, 46, '#8a5a32', '#2a4a3a', 3)
        F.draw_text(c, 6, 3, 'a² + b² = c²', '#f4f4ec')
        F.draw_text(c, 6, 16, 'π ≈ 3,14159', '#f4f4ec')
        F.draw_text(c, 6, 29, '1, 1, 2, 3, 5, 8...', '#f2d27a')
        F.draw_text(c, 60, 16, 'x = ?', '#9fe8ff')
        return c
    if nome == 'lousa_fibo':
        c = frame(76, 40, '#6a4026', '#2a4a3a', 3)
        F.draw_text(c, 5, 3, '1 1 2 3 5', '#f4f4ec')
        F.draw_text(c, 5, 16, '8 13 21 ...', '#f2d27a')
        F.draw_text(c, 5, 27, 'Liber Abaci', '#9fe8ff')
        return c
    if nome == 'poster_pi':
        c = frame(30, 38, '#2a2a3a', '#f2f0ea', 1)
        F.draw_text(c, 6, 1, 'π', '#c8313b', scale=2)
        F.draw_text(c, 3, 24, '3,1415', '#2a2a3a')
        return c
    if nome == 'relogio_parede':
        c = Canvas(20, 20)
        c.ellipse(0, 0, 19, 19, hexc('#3a3440'))
        c.ellipse(2, 2, 17, 17, hexc('#f7f4ea'))
        c.vline(9, 4, 10, hexc('#2a2a2a'))
        c.hline(9, 14, 10, hexc('#c8313b'))
        return c
    if nome == 'mosaico_pitagoras':
        c = frame(64, 54, '#a8915f', '#f2e6c8', 3)
        # triangulo retangulo com quadrados nos lados (prova classica)
        ox, oy = 26, 36
        tri = m_poly(64, 54, [(ox, oy), (ox + 12, oy), (ox, oy - 9)])
        c.paint(tri, hexc('#c8643a'))
        c.paint(m_poly(64, 54, [(ox, oy), (ox + 12, oy), (ox + 12, oy + 12), (ox, oy + 12)]) & (np.arange(54)[:, None] < 51), hexc('#3a6fa8'))
        c.paint(m_poly(64, 54, [(ox, oy), (ox, oy - 9), (ox - 9, oy - 9), (ox - 9, oy)]), hexc('#5a9a4a'))
        c.paint(m_poly(64, 54, [(ox + 12, oy), (ox, oy - 9), (ox + 9, oy - 21), (ox + 21, oy - 12)]), hexc('#d9a441'))
        F.draw_text(c, 4, 3, 'a²+b²=c²', '#2a1d16')
        return c
    if nome == 'mosaico_pi':
        c = frame(34, 40, '#a8915f', '#2a1d16', 3)
        F.draw_text(c, 9, 6, 'π', '#d9a441', scale=2)
        F.draw_text(c, 5, 28, '22/7', '#c8643a')
        return c
    if nome == 'farol':
        c = frame(44, 52, '#d9b04a', '#25425a', 3)
        for y in range(3, 49):
            c.hline(3, 40, y, mix(hexc('#1e2c4a'), hexc('#d98a4a'), y / 50))
        c.rect(19, 18, 25, 44, hexc('#e8dcc0'))
        c.rect(17, 40, 27, 48, hexc('#c9b48a'))
        c.ellipse(18, 12, 26, 20, hexc('#ffe28a'))
        c.rect(3, 44, 40, 48, hexc('#2f6f8a'))
        return c
    if nome == 'numerais':
        c = frame(86, 30, '#d9a441', '#1f5a72', 3)
        F.draw_text(c, 6, 9, '0 1 2 3 4 5 6 7 8 9', '#f2ead6')
        return c
    if nome == 'estandarte':
        c = Canvas(26, 56)
        c.rect(0, 0, 25, 2, hexc('#6a4026'))
        c.poly([(2, 3), (23, 3), (23, 50), (12, 44), (2, 50)], hexc('#a8322d'))
        c.poly([(5, 8), (20, 8), (20, 40), (12, 36), (5, 40)], hexc('#c8423a'))
        F.draw_text(c, 9, 14, '∞', '#f2d27a')
        F.draw_text(c, 7, 24, 'φ', '#f2d27a') if 'φ' in F.G else F.draw_text(c, 9, 24, '1', '#f2d27a')
        return c
    if nome == 'cartoes':
        c = frame(70, 34, '#5e3620', '#ecdcb0', 2)
        for k in range(4):
            x0 = 4 + k * 16
            c.rect(x0, 4, x0 + 13, 29, hexc('#f4e8c4'))
            for j in range(6):
                for i in range(3):
                    if (i * 7 + j * 3 + k) % 4 != 0:
                        c.put(x0 + 2 + i * 4, 6 + j * 4, hexc('#5a4a30'))
        return c
    if nome == 'curva_gauss':
        c = frame(52, 40, '#c9a44a', '#f4f1e6', 3)
        for x in range(4, 48):
            t = (x - 26) / 7.0
            y = int(33 - 24 * np.exp(-t * t / 2))
            c.put(x, y, hexc('#2c4f8a'))
            c.put(x, y + 1, hexc('#2c4f8a'))
            for yy in range(y + 2, 34):
                if (x + yy) % 3 == 0:
                    c.put(x, yy, hexc('#9fc0ea'))
        c.hline(4, 47, 34, hexc('#2a2a2a'))
        return c
    if nome == 'retrato':
        c = frame(34, 42, '#c9a44a', '#3a2a3a', 3)
        c.ellipse(10, 8, 23, 23, hexc('#e8c4a0'))
        c.ellipse(9, 5, 24, 14, hexc('#4a2e22'))
        c.poly([(6, 38), (27, 38), (24, 24), (9, 24)], hexc('#5b3f8f'))
        return c
    return Canvas(4, 4)


# =====================================================================
#  TAPETES / DESENHOS NO CHAO   (funcao de (fu, fv) local do retangulo)
# =====================================================================
def rug_color(nome, a, b, A, B):
    """a, b em [0,A) x [0,B) (tiles). Retorna cor hex ou None."""
    if nome == 'tapete_lab':
        if a < 0.12 or b < 0.12 or a > A - 0.12 or b > B - 0.12:
            return '#2f4f8f'
        if abs(((a + b) * 2) % 1 - 0.5) < 0.08:
            return '#e0832f'
        return '#3f6fc0'
    if nome == 'mosaico_chao':
        cu, cv = a - A / 2, b - B / 2
        r = (cu * cu + cv * cv) ** 0.5
        if r > A / 2:
            return None
        if r > A / 2 - 0.18:
            return '#c8643a'
        if abs(r - 1.2) < 0.06:
            return '#2a1d16'
        ang = np.degrees(np.arctan2(cv, cu)) % 60
        if r < 1.15 and abs(ang - 30) < 4:
            return '#d9a441'
        return '#f2e6c8' if (int(a * 4) + int(b * 4)) % 2 else '#e8d8b4'
    if nome == 'tapete_egipcio':
        if a < 0.15 or b < 0.15 or a > A - 0.15 or b > B - 0.15:
            return '#25425a'
        if int(a * 3) % 2 == 0:
            return '#e8c25a'
        return '#5fb0a0'
    if nome == 'tapete_persa':
        e = min(a, b, A - a, B - b)
        if e < 0.12:
            return '#6a1f2a'
        if e < 0.3:
            return '#d9a441' if (int(a * 6) + int(b * 6)) % 2 else '#8a2a35'
        cu, cv = abs(a - A / 2), abs(b - B / 2)
        if cu / A + cv / B < 0.22:
            return '#1f5a72'
        if abs(cu / A + cv / B - 0.3) < 0.03:
            return '#d9a441'
        return '#a33040'
    if nome == 'espiral_chao':
        cu, cv = a - A / 2, b - B / 2
        r = (cu * cu + cv * cv) ** 0.5
        if r > A / 2:
            return None
        th = np.arctan2(cv, cu)
        phi = 1.618
        k = (np.log(max(r, 0.01) / 0.08) / np.log(phi) * (np.pi / 2) - th) % (2 * np.pi)
        if k < 0.35:
            return '#d9a441'
        return '#9a4a2a' if r > A / 2 - 0.15 else '#c97a4a'
    if nome == 'heptadecagono':
        cu, cv = a - A / 2, b - B / 2
        r = (cu * cu + cv * cv) ** 0.5
        th = np.arctan2(cv, cu)
        n = 17
        rp = (A / 2 - 0.1) * np.cos(np.pi / n) / np.cos((th % (2 * np.pi / n)) - np.pi / n)
        if r > rp:
            return None
        if r > rp - 0.12:
            return '#c9a44a'
        if r < 0.5:
            return '#c9a44a'
        return '#2c3a5a' if int(r * 4) % 2 else '#34466a'
    return None


# =====================================================================
#  CASCA DA SALA
# =====================================================================
def render_sala(sid):
    s = SALAS[sid]
    Wt, Ht = s['tam']
    w_img = (Wt + Ht) * 32 + 2 * MARGEM + 2 * CAP
    h_img = (Wt + Ht) * 16 + WALL_H + CAP + FLOOR_T + 2 * MARGEM
    ox = Ht * 32 + MARGEM + CAP
    oy = WALL_H + CAP + MARGEM
    cv = Canvas(w_img, h_img)
    ys, xs = np.mgrid[0:h_img, 0:w_img]
    X = xs + 0.5 - ox
    Yp = ys + 0.5 - oy
    u = (X / 32 + Yp / 16) / 2
    v = (Yp / 16 - X / 32) / 2
    floor = (u >= 0) & (u < Wt) & (v >= 0) & (v < Ht)
    # ---------------- paredes
    base = np.full(w_img, -1)
    for x in range(w_img):
        col = np.nonzero(floor[:, x])[0]
        if len(col):
            base[x] = col.min()
    strip_r = wall_strip(s['parede'], Wt * 32)
    strip_l = wall_strip(s['parede'], Ht * 32)
    for it, parede, pos, alt in s['parede_itens']:
        item = wall_item(it)
        if parede == 'dir':
            fx0 = int(pos * 32 - item.w / 2)
            strip_r.blit_fast(item, fx0, WALL_H - alt - item.h)
        else:
            fx0 = int((Ht - pos) * 32 - item.w / 2)
            strip_l.blit_fast(item, fx0, WALL_H - alt - item.h)
    sombra_dir = 0.86
    for x in range(w_img):
        if base[x] < 0:
            continue
        Xc = x - ox
        if 0 <= Xc < Wt * 32:   # parede direita
            # so colunas na borda de tras (v=0)
            fx = Xc
            strip = strip_r
            fator = sombra_dir
        elif -Ht * 32 <= Xc < 0:
            fx = Xc + Ht * 32
            strip = strip_l
            fator = 1.0
        else:
            continue
        top = base[x] - WALL_H
        for k in range(WALL_H):
            y = base[x] - 1 - k
            if y < 0:
                break
            c = strip.a[WALL_H - 1 - k, fx]
            if c[3] == 0:
                continue
            cv.a[y, x] = (int(c[0] * fator), int(c[1] * fator), int(c[2] * fator), 255)
        # tampa (espessura da parede vista de cima)
        cap_c = hexc('#f4f1ea') if s['parede'] != 'vitoriano' else hexc('#d9c9a0')
        for k in range(CAP):
            yy = top - 1 - k
            if yy >= 0:
                cv.a[yy, x] = cap_c if k < CAP - 1 else shift(cap_c, -0.25)
    # quina de tras: linha mais escura
    # pontas das paredes (espessura lateral)
    for xend, d in ((ox + Wt * 32, 1), (ox - Ht * 32 - 1, -1)):
        yb = oy + (Wt if d > 0 else Ht) * 16
        for k in range(CAP):
            x = xend + d * k
            if 0 <= x < w_img:
                for y in range(yb - WALL_H - CAP, yb + FLOOR_T - k // 2):
                    if 0 <= y < h_img:
                        cv.a[y, x] = hexc('#cfc8bc') if d < 0 else hexc('#a8a196')
    # ---------------- piso
    idx = np.nonzero(floor)
    uu, vv = u[idx], v[idx]
    tx, ty = np.floor(uu).astype(int), np.floor(vv).astype(int)
    cols = floor_colors(s['piso'], tx, ty, uu - tx, vv - ty)
    # leve sombra perto das paredes (oclusao)
    occ = np.clip(np.minimum(uu, vv) / 0.6, 0, 1)
    cols *= (0.84 + 0.16 * occ)[:, None]
    cv.a[idx[0], idx[1], :3] = np.clip(cols, 0, 255).astype(np.uint8)
    cv.a[idx[0], idx[1], 3] = 255
    # tapetes
    for nome, ru, rv, A, B in s['tapetes']:
        m = floor & (u >= ru) & (u < ru + A) & (v >= rv) & (v < rv + B)
        for y, x in zip(*np.nonzero(m)):
            c = rug_color(nome, u[y, x] - ru, v[y, x] - rv, A, B)
            if c:
                cv.a[y, x] = hexc(c)
    # ---------------- espessura do piso (bordas da frente)
    piso_lado = tons(s.get('cor_borda', '#8a7a66'))
    for x in range(w_img):
        col = np.nonzero(floor[:, x])[0]
        if not len(col):
            continue
        yb = col.max()
        Xc = x - ox
        lado = piso_lado[2] if Xc < (Wt - Ht) * 32 else piso_lado[3]
        for k in range(1, FLOOR_T + 1):
            if yb + k < h_img:
                cv.a[yb + k, x] = lado if k < FLOOR_T else piso_lado[4]
    meta = dict(origem=[ox, oy], tam=[Wt, Ht], img=[w_img, h_img])
    return cv, meta


def dados_json():
    out = {}
    for sid, s in SALAS.items():
        d = dict(s)
        d['moveis'] = [dict(id=m[0], t=[m[1], m[2]]) for m in s['moveis']]
        d['npcs'] = [dict(id=n[0], t=[n[1], n[2]], dir=n[3]) for n in s['npcs']]
        d['parede_itens'] = [list(p) for p in s['parede_itens']]
        d['tapetes'] = [list(t) for t in s['tapetes']]
        out[sid] = d
    return out
