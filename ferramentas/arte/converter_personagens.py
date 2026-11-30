#!/usr/bin/env python3
"""Converte a arte original dos personagens (feita pelo dono do projeto) nos sprites do jogo.

Uso (na raiz do projeto):
    python3 ferramentas/arte/converter_personagens.py [--previa PASTA] [id ...]

Entrada: arte_fonte/personagens/<id>.webp  (corpo inteiro, 1024x1536, fundo preto ou transparente)
Saída:   assets/personagens/<id>/<id>_<emocao>.png  (240x360 = altura inteira da tela base 640x360)

Passos: tira o fundo (e os vãos fechados entre cachos e braços), come a franja roxa do recorte,
reduz por média de área até a altura do personagem, reduz a paleta (pixel art limpa, sem
anti-serrilhado), escurece o contorno e encaixa numa tela de 240x360 com os pés num "chão"
abaixo da tela (enquadramento de VN: da cabeça até a coxa; a caixa de texto cobre o resto).
As expressões são pintadas por cima do rosto original (ver expressoes.py).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FONTE = os.path.join(RAIZ, "arte_fonte", "personagens")
DESTINO = os.path.join(RAIZ, "assets", "personagens")

TELA_W, TELA_H = 240, 360
CHAO = 463  # y dos pés (abaixo da tela): quem é mais baixo aparece mais baixo

# altura do corpo inteiro em px do jogo, franja comida (px da fonte), buracos, cores da paleta
CONFIG = {
    "geraldo": {"altura": 455, "franja": 3, "buracos": False, "cores": 44},
    "edilaine": {"altura": 437, "franja": 4, "buracos": False, "cores": 44},
    "stef": {"altura": 424, "franja": 4, "buracos": True, "cores": 44},
    "mel": {"altura": 413, "franja": 3, "buracos": True, "cores": 44},
    "cida": {"altura": 390, "franja": 3, "buracos": True, "cores": 44},
}


def _filtro(mascara, filtro):
    return np.array(Image.fromarray((mascara * 255).astype(np.uint8)).filter(filtro)) > 127


def _encher_pela_borda(img_l, alvo, valor):
    """Pinta com `valor` tudo que tem a cor `alvo` e encosta na borda da imagem."""
    w, h = img_l.size
    for x in range(0, w, 3):
        for y in (0, h - 1):
            if img_l.getpixel((x, y)) == alvo:
                ImageDraw.floodfill(img_l, (x, y), valor)
    for y in range(0, h, 3):
        for x in (0, w - 1):
            if img_l.getpixel((x, y)) == alvo:
                ImageDraw.floodfill(img_l, (x, y), valor)


def _buracos(rgb, limiar=20, raio=4):
    """Vãos pretos fechados (entre cachos, entre braço e corpo). Linhas finas ficam."""
    escuro = rgb.max(axis=2) < limiar
    im = Image.fromarray((escuro * 255).astype(np.uint8)).convert("L")
    _encher_pela_borda(im, 255, 100)
    fechado = np.array(im) == 255
    k = 2 * raio + 1
    return _filtro(_filtro(fechado, ImageFilter.MinFilter(k)), ImageFilter.MaxFilter(k))


def mascara(nome):
    """Devolve (rgb, máscara do personagem) na resolução da fonte."""
    cfg = CONFIG[nome]
    a = np.array(Image.open(os.path.join(FONTE, nome + ".webp")).convert("RGBA")).astype(int)
    rgb = a[:, :, :3]
    if (a[:, :, 3] < 128).mean() > 0.2:  # fundo transparente
        fundo = a[:, :, 3] < 128
    else:  # fundo preto: enche a partir da borda, com a parede engrossada pra não vazar
        parede = _filtro(rgb.max(axis=2) > 28, ImageFilter.MaxFilter(5))
        im = Image.fromarray(((parede) * 255).astype(np.uint8)).convert("L")
        _encher_pela_borda(im, 0, 128)
        fundo = _filtro(np.array(im) == 128, ImageFilter.MaxFilter(5))
        if cfg["buracos"]:
            fundo |= _buracos(rgb)
    fundo = _filtro(fundo, ImageFilter.MaxFilter(2 * cfg["franja"] + 1))
    return rgb, ~fundo


def reduzir(nome):
    """Corpo inteiro reduzido à altura do jogo, já em pixel art (RGBA, alfa 0 ou 255)."""
    cfg = CONFIG[nome]
    rgb, m = mascara(nome)
    ys, xs = np.where(m)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    escala = cfg["altura"] / (y1 - y0 + 1)
    rgb = rgb[y0:y1 + 1, x0:x1 + 1].astype(np.float32)
    m = m[y0:y1 + 1, x0:x1 + 1].astype(np.float32)
    tw, th = max(1, round(m.shape[1] * escala)), cfg["altura"]

    def media(canal):
        return np.array(Image.fromarray(canal, mode="F").resize((tw, th), Image.BOX))

    peso = media(m)
    out = np.zeros((th, tw, 4), np.uint8)
    for c in range(3):
        out[:, :, c] = np.clip(media(rgb[:, :, c] * m) / np.maximum(peso, 1e-6), 0, 255)
    alfa = peso >= 0.5
    out[:, :, 3] = np.where(alfa, 255, 0)
    q = Image.fromarray(out[:, :, :3]).quantize(colors=cfg["cores"], method=Image.Quantize.MEDIANCUT,
                                                kmeans=4, dither=Image.Dither.NONE)
    cores = np.array(q.convert("RGB"))
    # contorno: o anel de fora fica escuro na cor do próprio pixel (sem franja roxa nem halo)
    vizinho_vazio = np.zeros_like(alfa)
    vizinho_vazio[1:, :] |= ~alfa[:-1, :]
    vizinho_vazio[:-1, :] |= ~alfa[1:, :]
    vizinho_vazio[:, 1:] |= ~alfa[:, :-1]
    vizinho_vazio[:, :-1] |= ~alfa[:, 1:]
    borda = alfa & vizinho_vazio
    escuro = (cores.astype(np.float32) * 0.42 + np.array([18, 8, 16]) * 0.58).astype(np.uint8)
    cores[borda] = escuro[borda]
    final = np.dstack([cores, np.where(alfa, 255, 0).astype(np.uint8)])
    return Image.fromarray(final, "RGBA")


def enquadrar(corpo):
    """Põe o corpo na tela 240x360 com os pés no CHAO (fora da tela) e centralizado."""
    tela = Image.new("RGBA", (TELA_W, TELA_H), (0, 0, 0, 0))
    topo = CHAO - corpo.height
    a = np.array(corpo)[:, :, 3] > 0
    # centro pela parte que aparece acima da caixa de texto (cabeça e tronco)
    vis = a[: max(1, 262 - topo)]
    xs = np.where(vis.any(axis=0))[0]
    cx = (xs.min() + xs.max()) // 2 if len(xs) else corpo.width // 2
    tela.alpha_composite(corpo.crop((0, 0, corpo.width, TELA_H - topo)), (TELA_W // 2 - cx, topo))
    return tela, (TELA_W // 2 - cx, topo)


# medalhinha 32x32 (minigame do bilhete e mapa): recorte quadrado da cabeça, na emoção abaixo
CABECA = {"geraldo": (90, 6, 156, 72), "cida": (98, 76, 176, 154), "mel": (56, 74, 130, 148),
          "stef": (88, 44, 154, 110), "edilaine": (94, 30, 164, 100)}
EMOCAO_CHIBI = {"geraldo": "animado", "cida": "desconfiada", "mel": "feliz", "stef": "neutra",
                "edilaine": "neutra"}
COR = {"mel": "f06c8f", "cida": "9b6bc2", "geraldo": "f0973c", "stef": "2fc0d8", "edilaine": "6dbf5a"}


def medalhinha(nome, img):
    """Retratinho redondo 32x32 com a cor do personagem em volta."""
    rec = np.array(img.crop(CABECA[nome])).astype(np.float32)
    al = rec[:, :, 3] / 255.0

    def red(canal):
        return np.array(Image.fromarray(canal, mode="F").resize((30, 30), Image.BOX))

    cor = tuple(int(COR[nome][i:i + 2], 16) for i in (0, 2, 4))
    fundo = np.array(cor, np.float32) * 0.35 + 255 * 0.65
    peso = red(al.copy())
    rgb = np.dstack([red((rec[:, :, c] * al).copy()) for c in range(3)])
    rgb = rgb + fundo * (1 - peso[:, :, None])  # o que for vazio vira o fundo clarinho
    q = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).quantize(
        colors=20, method=Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert("RGB")
    retrato = np.array(q)
    out = np.zeros((32, 32, 4), np.uint8)
    for y in range(32):
        for x in range(32):
            r = ((x - 15.5) ** 2 + (y - 15.5) ** 2) ** 0.5
            if r <= 13.7:
                out[y, x, :3] = retrato[min(29, max(0, y - 1)), min(29, max(0, x - 1))]
                out[y, x, 3] = 255
            elif r <= 15.0:
                out[y, x] = (*cor, 255)
            elif r <= 16.0:
                out[y, x] = (40, 18, 30, 255)
    return Image.fromarray(out, "RGBA")


def bases(ids=None):
    """{id: (tela 240x360, deslocamento (dx, dy) do corpo na tela)}"""
    saida = {}
    for nome in ids or CONFIG:
        saida[nome] = enquadrar(reduzir(nome))
    return saida


def main():
    args = sys.argv[1:]
    previa = None
    if "--previa" in args:
        i = args.index("--previa")
        previa = args[i + 1]
        del args[i:i + 2]
    ids = args or list(CONFIG)
    import expressoes  # noqa: E402  (ficam do lado deste arquivo)
    import converter_poses  # noqa: E402
    for nome, (tela, desloc) in bases(ids).items():
        pasta = os.path.join(DESTINO, nome)
        os.makedirs(pasta, exist_ok=True)
        imagens = expressoes.gerar(nome, tela, desloc)
        if nome in converter_poses.CONFIG:  # folha de 8 poses: mesma cabeça, mesmo lugar
            topo, cx, _, _ = converter_poses.ancora(np.array(tela), converter_poses.CONFIG[nome]["cabelo"])
            poses = converter_poses.poses(nome, topo, cx)
            imagens.update(poses)
            imagens.update(expressoes.derivadas(nome, poses))
        imagens["chibi"] = medalhinha(nome, imagens[EMOCAO_CHIBI[nome]])
        for arquivo in os.listdir(pasta):  # some com emoção que não existe mais
            base_nome = arquivo.split(".")[0]
            if arquivo.endswith((".png", ".png.import")) and base_nome[len(nome) + 1:] not in imagens:
                os.remove(os.path.join(pasta, arquivo))
        for emocao, img in imagens.items():
            img.save(os.path.join(pasta, "%s_%s.png" % (nome, emocao)))
            if previa:
                os.makedirs(previa, exist_ok=True)
                img.save(os.path.join(previa, "%s_%s.png" % (nome, emocao)))
        print(nome, "ok")


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
