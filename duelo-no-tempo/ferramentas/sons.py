"""Efeitos sonoros e musicas chiptune sintetizados (WAV 22050 Hz, mono, 16 bits)."""
import wave
import numpy as np

SR = 22050

NOTAS = {'C': -9, 'C#': -8, 'D': -7, 'D#': -6, 'E': -5, 'F': -4, 'F#': -3, 'G': -2, 'G#': -1, 'A': 0, 'A#': 1, 'B': 2}


def freq(n):
    """'A4' -> 440 Hz."""
    if n is None:
        return 0
    nome, oit = n[:-1], int(n[-1])
    return 440.0 * 2 ** ((NOTAS[nome] + (oit - 4) * 12) / 12)


def osc(f, dur, forma='quadrada', duty=0.5):
    t = np.arange(int(SR * dur)) / SR
    if f <= 0:
        return np.zeros_like(t)
    fase = (t * f) % 1.0
    if forma == 'quadrada':
        return np.where(fase < duty, 1.0, -1.0)
    if forma == 'triangulo':
        return 4 * np.abs(fase - 0.5) - 1
    if forma == 'serra':
        return 2 * fase - 1
    return np.sin(2 * np.pi * f * t)


def env(x, a=0.005, d=0.05, s=0.7, r=0.05):
    n = len(x)
    e = np.ones(n) * s
    ia, idd, ir = int(a * SR), int(d * SR), int(r * SR)
    if ia:
        e[:ia] = np.linspace(0, 1, ia)
    if idd:
        e[ia:ia + idd] = np.linspace(1, s, len(e[ia:ia + idd]))
    if ir and ir < n:
        e[-ir:] *= np.linspace(1, 0, ir)
    return x * e


def ruido(dur, vol=1.0, seed=0):
    rng = np.random.RandomState(seed)
    return rng.uniform(-1, 1, int(SR * dur)) * vol


def seq(notas, dur_nota, forma='quadrada', vol=0.3, duty=0.5, legato=0.9):
    out = []
    for n in notas:
        x = osc(freq(n), dur_nota * legato, forma, duty) if n else np.zeros(int(SR * dur_nota * legato))
        x = env(x, 0.004, 0.04, 0.6, 0.03) * vol
        out.append(np.concatenate([x, np.zeros(int(SR * dur_nota) - len(x))]))
    return np.concatenate(out)


def salvar(path, x):
    x = np.clip(x, -1, 1)
    data = (x * 32000).astype(np.int16)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def mix(*partes):
    n = max(len(p) for p in partes)
    out = np.zeros(n)
    for p in partes:
        out[:len(p)] += p
    return out


def sweep(f0, f1, dur, forma='seno', vol=0.3):
    t = np.arange(int(SR * dur)) / SR
    f = f0 + (f1 - f0) * t / dur
    fase = np.cumsum(f) / SR
    if forma == 'seno':
        x = np.sin(2 * np.pi * fase)
    elif forma == 'quadrada':
        x = np.where((fase % 1) < 0.5, 1.0, -1.0)
    else:
        x = 2 * (fase % 1) - 1
    return env(x, 0.005, 0.05, 0.8, 0.05) * vol


def efeitos():
    s = {}
    s['blip'] = env(osc(880, 0.03), 0.001, 0.01, 0.5, 0.01) * 0.18
    s['clique'] = np.concatenate([env(osc(1200, 0.025), 0.001, 0.01, 0.6, 0.008), env(osc(1600, 0.03), 0.001, 0.01, 0.6, 0.01)]) * 0.22
    s['confirmar'] = seq(['C6', 'E6', 'G6'], 0.05, vol=0.25)
    s['cancelar'] = seq(['G5', 'C5'], 0.06, vol=0.25)
    s['acerto'] = mix(seq(['C5', 'E5', 'G5', 'C6', 'E6'], 0.06, vol=0.28, duty=0.25),
                      seq(['C4', None, 'G4', None, 'C5'], 0.06, 'triangulo', 0.3))
    s['erro'] = mix(sweep(220, 90, 0.35, 'serra', 0.28), ruido(0.12, 0.08))
    golpe = mix(env(ruido(0.18, 0.6, 2), 0.001, 0.05, 0.3, 0.1), sweep(160, 40, 0.2, 'seno', 0.6))
    s['golpe'] = golpe
    s['critico'] = mix(golpe, np.concatenate([np.zeros(int(SR * 0.05)), seq(['C7', 'G7'], 0.05, vol=0.2, duty=0.125)]))
    s['cura'] = mix(sweep(300, 900, 0.45, 'seno', 0.25), seq(['E5', 'G5', 'B5', 'E6'], 0.1, 'triangulo', 0.2))
    s['nivel'] = mix(seq(['C5', 'E5', 'G5', 'C6', None, 'G5', 'C6'], 0.09, vol=0.25, duty=0.25),
                     seq(['C3', None, 'G3', None, 'C4', None, 'C4'], 0.09, 'triangulo', 0.35))
    s['vitoria'] = mix(seq(['G4', 'C5', 'E5', 'G5', None, 'E5', 'G5', 'C6', 'C6', 'C6'], 0.11, vol=0.24, duty=0.25),
                       seq(['C3', 'C3', 'G3', 'G3', 'A3', 'A3', 'G3', 'C4', 'C4', 'C4'], 0.11, 'triangulo', 0.35))
    s['derrota'] = mix(seq(['G4', 'F#4', 'F4', 'E4', None, 'D#4'], 0.16, vol=0.22, duty=0.5),
                       seq(['C3', 'B2', 'A#2', 'A2', None, 'G#2'], 0.16, 'triangulo', 0.35))
    s['portal'] = mix(env(ruido(1.1, 0.25, 7), 0.3, 0.2, 0.8, 0.4) * np.linspace(0.2, 1, int(SR * 1.1)),
                      sweep(120, 1400, 1.1, 'seno', 0.22), sweep(180, 1800, 1.1, 'quadrada', 0.05))
    s['passo'] = env(ruido(0.03, 0.12, 9), 0.001, 0.01, 0.3, 0.01)
    s['desafio'] = mix(seq(['E5', 'E5', None, 'E5', None, 'C5', 'E5', None, 'G5'], 0.07, vol=0.22, duty=0.25),
                       seq(['E3', 'E3', None, 'E3', None, 'C3', 'E3', None, 'G2'], 0.07, 'triangulo', 0.35))
    s['texto'] = env(osc(660, 0.018, 'quadrada', 0.25), 0.001, 0.005, 0.5, 0.005) * 0.12
    s['item'] = seq(['A5', 'C#6', 'E6', 'A6'], 0.06, vol=0.22, duty=0.25)
    return s


def musica_exploracao():
    bpm = 112
    b = 60 / bpm / 2  # colcheia
    acordes = [('C3', ['C4', 'E4', 'G4']), ('A2', ['A3', 'C4', 'E4']), ('F2', ['F3', 'A3', 'C4']), ('G2', ['G3', 'B3', 'D4'])]
    melodia = ['E5', 'G5', 'A5', 'G5', 'E5', 'D5', 'C5', 'D5',
               'E5', None, 'C5', 'E5', 'A4', None, 'C5', 'E5',
               'F5', 'E5', 'D5', 'C5', 'A4', 'C5', 'F5', 'A5',
               'G5', None, 'D5', 'G5', 'B4', 'D5', 'G5', None]
    baixo, arp = [], []
    for _ in range(2):
        for raiz, notas in acordes:
            baixo += [raiz, None, raiz, None, raiz, None, raiz, raiz]
            arp += [notas[0], notas[1], notas[2], notas[1]] * 2
    mel = melodia * 2
    x = mix(seq(mel, b, 'quadrada', 0.12, 0.25, 0.8), seq(baixo, b, 'triangulo', 0.28, legato=0.7),
            seq(arp, b, 'quadrada', 0.05, 0.125, 0.5))
    hat = np.concatenate([np.concatenate([env(ruido(0.02, 0.06, k), 0.001, 0.005, 0.2, 0.01), np.zeros(int(SR * b) - int(SR * 0.02))]) for k in range(len(mel))])
    return mix(x, hat)


def musica_batalha():
    bpm = 150
    b = 60 / bpm / 2
    prog = [('A2', ['A3', 'C4', 'E4']), ('F2', ['F3', 'A3', 'C4']), ('G2', ['G3', 'B3', 'D4']), ('E2', ['E3', 'G#3', 'B3'])]
    mel = ['A4', 'C5', 'E5', 'A5', 'G5', 'E5', 'C5', 'E5', 'F5', 'E5', 'C5', 'A4', 'C5', 'D5', 'E5', None,
           'G5', 'F5', 'D5', 'B4', 'D5', 'G5', 'B5', 'A5', 'G#5', 'E5', 'B4', 'E5', 'G#5', 'B5', 'E5', None]
    baixo, arp = [], []
    for raiz, notas in prog:
        baixo += [raiz, raiz, None, raiz, raiz, None, raiz, raiz]
        arp += [notas[0], notas[1], notas[2], notas[1], notas[0], notas[2], notas[1], notas[2]]
    mel2 = mel * 2
    baixo2 = baixo * 2
    arp2 = arp * 2
    x = mix(seq(mel2, b, 'quadrada', 0.12, 0.25, 0.85), seq(baixo2, b, 'serra', 0.16, legato=0.6),
            seq(arp2, b, 'quadrada', 0.05, 0.125, 0.4))
    bumbo = []
    for k in range(len(mel2)):
        if k % 4 == 0:
            hit = sweep(150, 45, 0.08, 'seno', 0.45)
        elif k % 4 == 2:
            hit = env(ruido(0.06, 0.18, k), 0.001, 0.02, 0.3, 0.03)
        else:
            hit = env(ruido(0.015, 0.05, k), 0.001, 0.005, 0.2, 0.005)
        bumbo.append(np.concatenate([hit, np.zeros(max(0, int(SR * b) - len(hit)))])[:int(SR * b)])
    return mix(x, np.concatenate(bumbo))
