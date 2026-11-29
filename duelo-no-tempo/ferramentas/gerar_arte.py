"""Gera TODOS os assets do jogo "Duelo no Tempo" dentro do projeto Godot.

Uso (na pasta ferramentas/):
    python3 gerar_arte.py            # tudo
    python3 gerar_arte.py personagens moveis salas fundos ui fontes sons

Requer: Python 3, numpy, Pillow.
"""
import json
import os
import sys
import time

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
sys.path.insert(0, AQUI)

import bonecos as B          # noqa: E402
import moveis as Mv          # noqa: E402
import salas as S            # noqa: E402
import ui as U               # noqa: E402
import fonte as F            # noqa: E402
import sons as So            # noqa: E402
from render3d import Camera  # noqa: E402


def caminho(*p):
    full = os.path.join(RAIZ, *p)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    return full


def salvar_json(nome, dados):
    with open(caminho('dados', nome), 'w', encoding='utf-8') as f:
        json.dump(dados, f, ensure_ascii=False, indent=1)


def olhos(spec, direcao, pose=None):
    """Posicao dos olhos na tela (para o brilho aditivo no Godot)."""
    seg = spec.get('segura')
    pr, pl = B.ITEM_POSE.get(seg, ('solto', 'solto'))
    if pose == 'ataque':
        pr, pl = 'ataque', 'apoio'
    rig = B.Rig(spec.get('feminino', False), 0, pr, pl)
    cam = Camera(B.W, B.H, B.CX, B.CY, B.PITCH, B.DIRS[direcao])
    out = []
    for side in (-1, 1):
        x, y, _ = cam.project(rig.hl((side * 3.3, 0.6, 7.6)))
        out.append([round(float(x), 1), round(float(y), 1)])
    return out


def gerar_personagens():
    meta = {}
    for nome, spec in B.ELENCO.items():
        t0 = time.time()
        frames = B.aluno_frames() if nome == 'aluno' else B.npc_frames(nome)
        B.sheet(frames).save(caminho('assets', 'personagens', nome + '.png'))
        m = dict(quadro=[B.W, B.H], pes=[B.CX, B.CY], quadros=len(frames))
        if nome != 'aluno':
            m['tipo'] = spec['tipo']
            m['cor_brilho'] = B.GLOW[spec['tipo']]
            m['olhos'] = {'SE': olhos(spec, 'SE'), 'SW': olhos(spec, 'SW'), 'ataque': olhos(spec, 'SW', 'ataque')}
        meta[nome] = m
        print('  personagem', nome, round(time.time() - t0, 1), 's')
    salvar_json('personagens.json', meta)


def gerar_moveis():
    meta = {}
    for nome in Mv.CATALOGO:
        cv, m = Mv.gerar(nome)
        cv.save(caminho('assets', 'moveis', nome + '.png'))
        meta[nome] = m
    salvar_json('moveis.json', meta)
    print('  moveis:', len(meta))


def gerar_salas():
    dados = S.dados_json()
    for sid in S.SALAS:
        cv, m = S.render_sala(sid)
        cv.save(caminho('assets', 'salas', sid + '.png'))
        dados[sid]['casca'] = m
    salvar_json('salas.json', dados)
    print('  salas:', len(dados))


def gerar_fundos():
    import fundos3d as F3
    for nome in F3.CENAS:
        t0 = time.time()
        img = F3.CENAS[nome]()
        Image.fromarray(img, 'RGB').save(caminho('assets', 'batalha', nome + '.png'))
        print('  cenario', nome, round(time.time() - t0, 1), 's')


def gerar_ui():
    U.logo().save(caminho('assets', 'ui', 'logo.png'))
    for ic in ('maquina', 'album', 'mochila', 'ajuda', 'som', 'sem_som', 'sair', 'moeda', 'trofeu', 'loja', 'roupa'):
        U.icone(ic).save(caminho('assets', 'ui', 'icone_' + ic + '.png'))
    U.brilho(32).save(caminho('assets', 'ui', 'brilho.png'))
    U.faisca().save(caminho('assets', 'ui', 'faisca.png'))
    U.cursor_tile().save(caminho('assets', 'ui', 'cursor.png'))
    U.plataforma(150, 46, '#6ff3ff').save(caminho('assets', 'ui', 'plataforma_inimigo.png'))
    U.plataforma(190, 58, '#ffd84a').save(caminho('assets', 'ui', 'plataforma_jogador.png'))
    for m in ('desafio', 'vencido', 'trancado'):
        U.marcador(m).save(caminho('assets', 'ui', 'marcador_' + m + '.png'))
    print('  ui ok')


def gerar_fontes():
    F.write_bmfont(caminho('assets', 'fontes', 'pixel.fnt'), caminho('assets', 'fontes', 'pixel.png'), 'Pixel', False, 1)
    F.write_bmfont(caminho('assets', 'fontes', 'pixel_negrito.fnt'), caminho('assets', 'fontes', 'pixel_negrito.png'), 'PixelNegrito', True, 1)
    F.write_bmfont(caminho('assets', 'fontes', 'pixel_2x.fnt'), caminho('assets', 'fontes', 'pixel_2x.png'), 'Pixel2x', False, 2)
    F.write_bmfont(caminho('assets', 'fontes', 'pixel_2x_negrito.fnt'), caminho('assets', 'fontes', 'pixel_2x_negrito.png'), 'Pixel2xNegrito', True, 2)
    print('  fontes ok')


def gerar_sons():
    for nome, x in So.efeitos().items():
        So.salvar(caminho('assets', 'sons', nome + '.wav'), x)
    So.salvar(caminho('assets', 'sons', 'musica_exploracao.wav'), So.musica_exploracao())
    So.salvar(caminho('assets', 'sons', 'musica_batalha.wav'), So.musica_batalha())
    print('  sons ok')


def gerar_roupas():
    for nome, spec in B.ROUPAS.items():
        t0 = time.time()
        B.sheet(B.aluno_frames_spec(spec)).save(caminho('assets', 'personagens', 'aluno_' + nome + '.png'))
        print('  roupa', nome, round(time.time() - t0, 1), 's')
    B.coelhinho().save(caminho('assets', 'ui', 'coelho.png'))


ETAPAS = {'personagens': gerar_personagens, 'roupas': gerar_roupas, 'moveis': gerar_moveis, 'salas': gerar_salas,
          'fundos': gerar_fundos, 'ui': gerar_ui, 'fontes': gerar_fontes, 'sons': gerar_sons}

if __name__ == '__main__':
    pedidas = sys.argv[1:] or list(ETAPAS)
    for e in pedidas:
        print('==>', e)
        ETAPAS[e]()
    print('pronto!')
