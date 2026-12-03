#!/usr/bin/env python3
"""Gera os efeitos sonoros e as amostras de instrumentos do jogo (seção 18) de forma procedural.

Uso: python3 tools/gen_audio.py   (requer numpy). Escreve em assets/sfx e assets/music.
Os arquivos são WAV mono 16 bits a 22050 Hz. Tudo é sintetizado: ruído filtrado, osciladores,
Karplus-Strong (cordas dedilhadas), FM (sinos) e envelopes.
"""
import os
import sys
import wave

import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
rng = np.random.default_rng(1234)


def t(d):
    return np.arange(int(SR * d)) / SR


def env(n, a=0.005, d=0.1, s=0.0, r=0.05, sus_t=0.0):
    """Envelope ADSR simples em amostras."""
    a_n, d_n, r_n, s_n = int(a * SR), int(d * SR), int(r * SR), int(sus_t * SR)
    e = np.concatenate([np.linspace(0, 1, max(a_n, 1)), np.linspace(1, s, max(d_n, 1)), np.full(s_n, s), np.linspace(s, 0, max(r_n, 1))])
    if len(e) < n:
        e = np.concatenate([e, np.zeros(n - len(e))])
    return e[:n]


def expdec(n, k):
    return np.exp(-np.arange(n) / SR * k)


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def lp(x, cutoff):
    """Passa-baixa de um polo (cutoff em Hz, pode ser array)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = np.exp(-2 * np.pi * c / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a[i]) * x[i] + a[i] * acc
        y[i] = acc
    return y


def hp(x, cutoff):
    return x - lp(x, cutoff)


def bp(x, lo, hi):
    return lp(hp(x, lo), hi)


def osc(freq, d, kind="sine"):
    n = int(SR * d)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    ph = np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(2 * np.pi * ph)
    if kind == "saw":
        return 2 * (ph % 1.0) - 1
    if kind == "square":
        return np.sign(np.sin(2 * np.pi * ph))
    if kind == "tri":
        return 2 * np.abs(2 * (ph % 1.0) - 1) - 1
    raise ValueError(kind)


def pluck(freq, d, damp=0.996, bright=0.5):
    n = int(SR * d)
    p = max(2, int(SR / freq))
    buf = lp(rng.uniform(-1, 1, p), 2000 + 6000 * bright)
    out = np.zeros(n)
    for i in range(n):
        v = buf[i % p]
        out[i] = v
        buf[i % p] = damp * 0.5 * (v + buf[(i + 1) % p])
    return out


def fm_bell(freq, d, ratio=1.4, index=3.0, decay=2.5):
    tt = t(d)
    mod = np.sin(2 * np.pi * freq * ratio * tt) * index * np.exp(-tt * decay * 0.7)
    return np.sin(2 * np.pi * freq * tt + mod) * np.exp(-tt * decay)


def norm(x, peak=0.85):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def fade(x, ms=4):
    n = int(SR * ms / 1000)
    if len(x) > 2 * n:
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def write(path, x, peak=0.85):
    x = fade(norm(np.asarray(x, dtype=float), peak))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def pad(x, d):
    n = int(SR * d)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])


def loopable(x, xf=0.25):
    """Cruza o fim com o começo para o laço não estalar."""
    n = int(SR * xf)
    head, body, tail = x[:n], x[n:-n], x[-n:]
    w = np.linspace(0, 1, n)
    return np.concatenate([body, tail * (1 - w) + head * w])


SFX = {}


def sfx(name):
    def deco(fn):
        SFX[name] = fn
        return fn
    return deco


# ---------------- interface
@sfx("ui_hover")
def _():
    return osc(1800, 0.03, "sine") * env(int(SR * 0.03), 0.001, 0.03)


@sfx("ui_open")
def _():
    n = noise(0.18)
    return bp(n, 600, 3000) * env(len(n), 0.01, 0.17) * 0.8


@sfx("ui_close")
def _():
    n = noise(0.12)
    return bp(n, 400, 2000) * env(len(n), 0.005, 0.11) * 0.7


@sfx("ui_page")
def _():
    n = noise(0.25)
    return bp(n, 900, 4000) * env(len(n), 0.03, 0.2) * np.abs(np.sin(np.linspace(0, 3, len(n))))


@sfx("ui_confirm")
def _():
    return mix(fm_bell(880, 0.25, 3.5, 2, 12), 0.5 * bp(noise(0.05), 2000, 6000) * env(int(SR * .05), .001, .05))


@sfx("ui_error")
def _():
    return lp(noise(0.12), 400) * env(int(SR * .12), .001, .11) + 0.4 * osc(90, .12, "square") * env(int(SR * .12), .001, .1)


@sfx("ui_legendary")
def _():
    return mix(*[pad(np.zeros(int(SR * i * 0.06)), 0) if False else np.concatenate([np.zeros(int(SR * i * 0.07)), fm_bell(f, 1.2, 2.0, 1.5, 3)]) for i, f in enumerate([523, 659, 784, 1046])])


@sfx("level_up")
def _():
    bell = fm_bell(196, 2.5, 1.41, 4, 1.4)
    chord = sum(osc(f, 1.6, "tri") * env(int(SR * 1.6), 0.05, 1.5) for f in [392, 494, 587]) * 0.3
    return mix(bell, np.concatenate([np.zeros(int(SR * .15)), chord]))


@sfx("death")
def _():
    tt = t(3.0)
    return (osc(55, 3.0, "saw") * 0.5 + osc(82.4, 3.0, "saw") * 0.4 + osc(65.4, 3.0, "saw") * 0.4) * np.exp(-tt * 1.2) * 0.6


# ---------------- jogador
def step(lo, hi, d=0.09, k=40):
    n = noise(d)
    return bp(n, lo, hi) * expdec(len(n), k)


for surf, (lo, hi) in {"dirt": (150, 900), "stone": (600, 4000), "wood": (200, 1400), "snow": (900, 5000), "metal": (1500, 7000)}.items():
    SFX["step_" + surf] = (lambda lo=lo, hi=hi: step(lo, hi))


@sfx("step_water")
def _():
    n = noise(0.18)
    return bp(n, 300, 2500) * env(len(n), 0.02, 0.15) * (0.6 + 0.4 * np.sin(np.linspace(0, 40, len(n))))


@sfx("jump")
def _():
    return bp(noise(.12), 200, 1200) * env(int(SR * .12), .01, .1) * 0.7


@sfx("land")
def _():
    return mix(lp(noise(.15), 300) * expdec(int(SR * .15), 25), osc(70, .1) * expdec(int(SR * .1), 30))


@sfx("dodge")
def _():
    n = noise(.28)
    return bp(n, np.linspace(400, 1800, len(n)), 4000) * env(len(n), 0.05, 0.22) * 0.8


@sfx("hurt_light")
def _():
    f = np.linspace(260, 180, int(SR * .22))
    return osc(f, .22, "saw") * env(len(f), .01, .2) * 0.5 + lp(noise(.22), 900) * env(int(SR * .22), .005, .2) * 0.5


@sfx("hurt_heavy")
def _():
    f = np.linspace(200, 110, int(SR * .4))
    return osc(f, .4, "saw") * env(len(f), .01, .38) * 0.6 + lp(noise(.4), 600) * env(int(SR * .4), .005, .35)


@sfx("heartbeat")
def _():
    beat = osc(55, .12) * expdec(int(SR * .12), 25)
    return pad(np.concatenate([beat, np.zeros(int(SR * .12)), beat * 0.7]), 0.8)


@sfx("drink")
def _():
    parts = [np.concatenate([np.zeros(int(SR * i * .16)), bp(noise(.1), 300, 1200) * env(int(SR * .1), .02, .08)]) for i in range(4)]
    return mix(*parts)


@sfx("eat")
def _():
    parts = [np.concatenate([np.zeros(int(SR * i * .2)), bp(noise(.08), 800, 3500) * expdec(int(SR * .08), 40)]) for i in range(3)]
    return mix(*parts)


@sfx("breath_exhausted")
def _():
    n = noise(1.0)
    return bp(n, 300, 1600) * (np.sin(np.linspace(0, np.pi * 3, len(n))) ** 2) * 0.6


# ---------------- armas
@sfx("swing_light")
def _():
    n = noise(.18)
    return bp(n, np.linspace(500, 2500, len(n)), 5000) * env(len(n), .03, .14)


@sfx("swing_heavy")
def _():
    n = noise(.32)
    return bp(n, np.linspace(200, 1200, len(n)), 2500) * env(len(n), .08, .22)


def hit(lo, hi, body_f, k=35, d=0.18):
    n = noise(d)
    return mix(bp(n, lo, hi) * expdec(len(n), k), osc(body_f, d) * expdec(int(SR * d), k * 0.8) * 0.8)


SFX["hit_flesh"] = lambda: hit(150, 1200, 90, 30)
SFX["hit_metal"] = lambda: mix(hit(1500, 7000, 400, 25), fm_bell(1200, .4, 2.76, 2, 9) * 0.5)
SFX["hit_wood"] = lambda: hit(300, 2000, 180, 40)
SFX["hit_stone"] = lambda: hit(500, 4000, 120, 45)
SFX["hit_bone"] = lambda: hit(900, 5000, 300, 60, .12)
SFX["hit_ice"] = lambda: mix(hit(2000, 8000, 900, 40), fm_bell(2400, .3, 3.1, 2, 12) * .4)
SFX["hit_shield"] = lambda: mix(hit(300, 2500, 140, 22, .3), fm_bell(500, .4, 1.3, 1, 8) * 0.3)
SFX["block"] = SFX["hit_shield"]


@sfx("parry")
def _():
    return mix(fm_bell(1320, .7, 2.0, 3, 6), hit(2000, 8000, 600, 30) * 0.6)


@sfx("bow_draw")
def _():
    n = noise(.8)
    return bp(n, 200, 900) * np.linspace(0.1, 1, len(n)) * (0.6 + 0.4 * np.sin(np.linspace(0, 60, len(n))))


@sfx("bow_release")
def _():
    tt = t(.25)
    return mix(osc(110 * np.exp(-tt * 3), .25, "tri") * np.exp(-tt * 20), bp(noise(.25), 800, 5000) * np.exp(-tt * 18) * 0.7)


@sfx("arrow_hit")
def _():
    return mix(hit(400, 3000, 160, 50, .12), osc(220, .15, "tri") * expdec(int(SR * .15), 30) * 0.4)


@sfx("crossbow_fire")
def _():
    return mix(hit(300, 3000, 100, 30, .25), bp(noise(.2), 1000, 6000) * expdec(int(SR * .2), 25))


@sfx("crossbow_reload")
def _():
    parts = [np.concatenate([np.zeros(int(SR * i * .25)), hit(800, 5000, 300, 60, .08)]) for i in range(3)]
    return mix(*parts)


@sfx("unsheath")
def _():
    n = noise(.45)
    return mix(bp(n, 2000, 8000) * env(len(n), .05, .35) * 0.5, fm_bell(2200, .5, 2.7, 1.2, 8) * 0.3)


# ---------------- magia
@sfx("fire_cast")
def _():
    n = noise(.6)
    return lp(n, np.linspace(300, 2500, len(n))) * env(len(n), .1, .45)


@sfx("fire_impact")
def _():
    n = noise(.7)
    return mix(lp(n, 900) * expdec(len(n), 6), osc(60, .5) * expdec(int(SR * .5), 10))


@sfx("explosion")
def _():
    n = noise(1.2)
    return mix(lp(n, np.linspace(2000, 200, len(n))) * expdec(len(n), 4), osc(np.linspace(80, 30, int(SR * .8)), .8) * expdec(int(SR * .8), 5))


@sfx("ice_cast")
def _():
    return mix(*[fm_bell(f, .7, 3.7, 2, 6) * 0.3 for f in [1600, 2100, 2700]]) + bp(noise(.7), 3000, 9000) * env(int(SR * .7), .05, .6) * .4


@sfx("ice_impact")
def _():
    return mix(hit(2500, 9000, 800, 25, .4), fm_bell(3000, .5, 2.2, 3, 7) * 0.4)


@sfx("lightning")
def _():
    n = noise(.5)
    crack = hp(n, 1500) * expdec(len(n), 12)
    buzz = osc(60, .5, "square") * expdec(int(SR * .5), 6) * 0.3
    return mix(crack, buzz)


@sfx("shadow_cast")
def _():
    tt = t(.8)
    return (osc(110 + 30 * np.sin(tt * 30), .8, "saw") * 0.4 + lp(noise(.8), 500)) * env(int(SR * .8), .2, .55)


@sfx("shadow_impact")
def _():
    tt = t(.6)
    return lp(noise(.6), 400) * np.exp(-tt * 6) + osc(np.linspace(90, 40, len(tt)), .6, "saw") * np.exp(-tt * 7) * 0.5


@sfx("light_cast")
def _():
    return mix(*[np.concatenate([np.zeros(int(SR * i * .05)), fm_bell(f, 1.0, 1.0, 0.6, 3)]) for i, f in enumerate([660, 880, 1320])])


@sfx("light_impact")
def _():
    return mix(fm_bell(990, 1.0, 1.5, 2, 4), bp(noise(.5), 2000, 8000) * expdec(int(SR * .5), 10) * 0.5)


@sfx("heal")
def _():
    return mix(*[np.concatenate([np.zeros(int(SR * i * .09)), fm_bell(f, .9, 1.0, .4, 4) * .6]) for i, f in enumerate([523, 659, 784, 988])])


@sfx("buff")
def _():
    f = np.linspace(200, 600, int(SR * .5))
    return osc(f, .5, "tri") * env(len(f), .05, .45) * 0.6 + bp(noise(.5), 1000, 5000) * env(int(SR * .5), .1, .4) * .3


@sfx("summon")
def _():
    tt = t(1.2)
    return mix(lp(noise(1.2), 600) * np.sin(np.linspace(0, np.pi, len(tt))), osc(np.linspace(50, 120, len(tt)), 1.2, "saw") * np.sin(np.linspace(0, np.pi, len(tt))) * 0.4)


@sfx("teleport")
def _():
    f = np.concatenate([np.linspace(1800, 300, int(SR * .2)), np.linspace(300, 1500, int(SR * .2))])
    return osc(f, .4, "sine") * env(len(f), .01, .38) * 0.6 + bp(noise(.4), 1000, 6000) * .3


@sfx("poison_cloud")
def _():
    n = noise(1.2)
    return lp(n, 700) * np.sin(np.linspace(0, np.pi, len(n))) * (0.6 + 0.4 * np.sin(np.linspace(0, 25, len(n))))


@sfx("freeze")
def _():
    return SFX["ice_impact"]()


@sfx("burn_tick")
def _():
    n = noise(.15)
    return lp(n, 1500) * expdec(len(n), 20)


@sfx("bleed")
def _():
    n = noise(.25)
    return bp(n, 200, 1500) * expdec(len(n), 15) * (0.5 + 0.5 * np.sin(np.linspace(0, 30, len(n))))


@sfx("stun")
def _():
    return mix(*[fm_bell(f, .6, 2.9, 1.5, 8) * .4 for f in [1400, 1760]])


# ---------------- inimigos (vozes inventadas: formantes simples)
def voice(f0, d, formants, jitter=0.0, kind="saw"):
    tt = t(d)
    f = f0 * (1 + jitter * np.sin(2 * np.pi * 7 * tt)) if np.isscalar(f0) else f0
    src = osc(f, d, kind)
    out = sum(bp(src, fl, fh) for fl, fh in formants)
    return out * env(len(tt), .02, d - .05)


@sfx("goblin_chatter")
def _():
    parts = []
    for i in range(4):
        f0 = rng.uniform(320, 520)
        parts.append(np.concatenate([np.zeros(int(SR * i * .12)), voice(f0, .1, [(700, 1300), (2000, 3000)], .05, "square")]))
    return mix(*parts)


@sfx("goblin_alert")
def _():
    f = np.linspace(400, 900, int(SR * .35))
    return voice(f, .35, [(800, 1600), (2200, 3200)], 0, "square")


@sfx("goblin_pain")
def _():
    f = np.linspace(700, 380, int(SR * .25))
    return voice(f, .25, [(600, 1400), (1800, 3000)], 0, "square")


@sfx("goblin_death")
def _():
    f = np.linspace(600, 200, int(SR * .5))
    return voice(f, .5, [(500, 1300), (1700, 2800)], 0, "square")


@sfx("goblin_laugh")
def _():
    parts = [np.concatenate([np.zeros(int(SR * i * .11)), voice(560 + 40 * i, .08, [(900, 1700), (2300, 3400)], 0, "square")]) for i in range(5)]
    return mix(*parts)


@sfx("ogre_roar")
def _():
    tt = t(1.4)
    f = 70 + 20 * np.sin(tt * 5)
    return mix(voice(f, 1.4, [(150, 500), (600, 1200)], 0.02), lp(noise(1.4), 500) * env(len(tt), .1, 1.2) * 0.6)


@sfx("ogre_breath")
def _():
    n = noise(1.6)
    return lp(n, 350) * (np.sin(np.linspace(0, np.pi * 2, len(n))) ** 2)


@sfx("ogre_step")
def _():
    return mix(osc(np.linspace(60, 30, int(SR * .4)), .4) * expdec(int(SR * .4), 9), lp(noise(.4), 300) * expdec(int(SR * .4), 12))


@sfx("wolf_growl")
def _():
    tt = t(.9)
    return voice(110 + 10 * np.sin(tt * 40), .9, [(200, 700), (900, 1600)], 0) * 0.8


@sfx("wolf_howl")
def _():
    tt = t(2.2)
    f = 380 + 180 * np.sin(np.linspace(0, np.pi, len(tt)))
    return voice(f, 2.2, [(300, 900), (1100, 1800)], 0.01, "tri")


@sfx("spider_click")
def _():
    parts = [np.concatenate([np.zeros(int(SR * i * .04)), hp(noise(.015), 3000) * expdec(int(SR * .015), 200)]) for i in range(8)]
    return mix(*parts)


@sfx("drowned_gurgle")
def _():
    tt = t(1.0)
    return voice(90 + 30 * np.sin(tt * 18), 1.0, [(200, 600), (700, 1300)], .05) * (0.5 + 0.5 * np.sin(tt * 22))


@sfx("knight_creak")
def _():
    n = noise(.6)
    return bp(n, 1500, 4000) * (0.4 + 0.6 * np.abs(np.sin(np.linspace(0, 18, len(n))))) * env(len(n), .05, .5)


@sfx("cultist_whisper")
def _():
    n = noise(1.5)
    return bp(n, 1200, 5000) * (0.5 + 0.5 * np.sin(np.linspace(0, 20, len(n)))) * env(len(n), .2, 1.2)


@sfx("warn_melee")
def _():
    return mix(fm_bell(1100, .25, 2.0, 1, 14) * 0.5, bp(noise(.15), 2000, 6000) * expdec(int(SR * .15), 20) * .3)


@sfx("warn_heavy")
def _():
    return osc(np.linspace(80, 140, int(SR * .5)), .5, "saw") * env(int(SR * .5), .1, .4) * 0.7


@sfx("warn_unblockable")
def _():
    return mix(fm_bell(700, .6, 1.0, 4, 5), fm_bell(740, .6, 1.0, 4, 5)) * 0.8


@sfx("warn_cast")
def _():
    tt = t(1.0)
    return osc(220 + 110 * np.sin(tt * 12), 1.0, "tri") * env(len(tt), .2, .7) * 0.5


@sfx("boss_roar")
def _():
    return mix(SFX["ogre_roar"](), SFX["shadow_cast"]() * 0.5)


# ---------------- mundo
@sfx("lantern_light")
def _():
    n = noise(1.6)
    whoosh = lp(n, np.linspace(200, 3000, len(n))) * env(len(n), .3, 1.2) * 0.6
    return mix(whoosh, np.concatenate([np.zeros(int(SR * .6)), fm_bell(392, 1.5, 1.0, .8, 2.2) * .7]))


@sfx("lantern_rest")
def _():
    return mix(fm_bell(294, 2.5, 1.0, .5, 1.3), np.concatenate([np.zeros(int(SR * .3)), fm_bell(440, 2.0, 1.0, .5, 1.6) * .6]))


@sfx("chest_open")
def _():
    f = np.linspace(300, 500, int(SR * .5))
    creak = osc(f + 30 * np.sin(np.linspace(0, 80, len(f))), .5, "saw") * env(len(f), .05, .45) * .3
    return mix(bp(creak, 300, 2000), hit(200, 1500, 120, 20, .3))


@sfx("door")
def _():
    return SFX["chest_open"]()


@sfx("lockpick_click")
def _():
    return hp(noise(.02), 4000) * expdec(int(SR * .02), 300)


@sfx("lockpick_break")
def _():
    return mix(fm_bell(2600, .3, 2.9, 2, 14), hp(noise(.06), 3000) * expdec(int(SR * .06), 80))


@sfx("pickup")
def _():
    return mix(bp(noise(.12), 500, 3000) * env(int(SR * .12), .01, .1), fm_bell(990, .2, 2, .5, 14) * .3)


@sfx("gold")
def _():
    return mix(*[np.concatenate([np.zeros(int(SR * i * .05)), fm_bell(2000 + 300 * i, .3, 2.4, 1.5, 12) * .5]) for i in range(3)])


@sfx("bell")
def _():
    return fm_bell(220, 4.0, 1.41, 5, 0.9)


@sfx("crow")
def _():
    parts = [np.concatenate([np.zeros(int(SR * i * .3)), voice(np.linspace(900, 700, int(SR * .22)), .22, [(800, 1800), (2200, 3500)], 0, "square")]) for i in range(2)]
    return mix(*parts)


@sfx("thunder")
def _():
    n = noise(3.0)
    return lp(n, np.linspace(1500, 80, len(n))) * env(len(n), .02, 2.9) * (0.6 + 0.4 * np.abs(np.sin(np.linspace(0, 9, len(n)))))


@sfx("rock_fall")
def _():
    parts = [np.concatenate([np.zeros(int(SR * rng.uniform(0, .6))), hit(300, 3000, 90, 30, .2)]) for _ in range(6)]
    return mix(*parts)


@sfx("craft_hammer")
def _():
    return mix(*[np.concatenate([np.zeros(int(SR * i * .35)), SFX["hit_metal"]()]) for i in range(3)])


@sfx("craft_brew")
def _():
    n = noise(1.2)
    return bp(n, 300, 1200) * (0.3 + 0.7 * (rng.uniform(0, 1, len(n)) > 0.997)) * env(len(n), .1, 1.0)


@sfx("craft_sew")
def _():
    return mix(*[np.concatenate([np.zeros(int(SR * i * .2)), bp(noise(.12), 2000, 7000) * env(int(SR * .12), .02, .1)]) for i in range(4)])


@sfx("stone_throw")
def _():
    return SFX["hit_stone"]()


# ---------------- laços de ambiente
LOOPS = {}


def loop(name):
    def deco(fn):
        LOOPS[name] = fn
        return fn
    return deco


@loop("amb_wind")
def _():
    n = noise(8.0)
    m = 0.6 + 0.4 * np.sin(np.linspace(0, 2 * np.pi * 3, len(n)))
    return loopable(bp(n, 120, 900) * m)


@loop("amb_wind_strong")
def _():
    n = noise(8.0)
    m = 0.5 + 0.5 * np.sin(np.linspace(0, 2 * np.pi * 5, len(n))) ** 2
    return loopable(bp(n, 200, 2200) * m)


@loop("amb_rain")
def _():
    n = noise(6.0)
    drops = (rng.uniform(0, 1, len(n)) > 0.9985) * rng.uniform(.3, 1, len(n))
    return loopable(bp(n, 800, 7000) * 0.5 + lp(drops, 3000) * 3)


@loop("amb_fire")
def _():
    n = noise(5.0)
    crackle = (rng.uniform(0, 1, len(n)) > 0.999) * 1.0
    return loopable(lp(n, 500) * 0.6 + hp(lp(crackle, 4000), 1000) * 4)


@loop("amb_river")
def _():
    n = noise(6.0)
    return loopable(bp(n, 300, 3000) * (0.8 + 0.2 * np.sin(np.linspace(0, 40, len(n)))))


@loop("amb_cave")
def _():
    tt = t(8.0)
    drone = (osc(55, 8.0) * .4 + osc(55.4, 8.0) * .4 + lp(noise(8.0), 200) * .5)
    drips = np.zeros(len(tt))
    for _ in range(5):
        p = int(rng.uniform(0, len(tt) - SR))
        d = fm_bell(rng.uniform(1200, 2400), .4, 1.0, 2, 14) * .6
        drips[p:p + len(d)] += d
    return loopable(drone + drips)


@loop("amb_marsh")
def _():
    tt = t(8.0)
    frogs = np.zeros(len(tt))
    for _ in range(14):
        p = int(rng.uniform(0, len(tt) - SR))
        d = voice(rng.uniform(140, 260), .18, [(300, 900)], .3, "square") * .4
        frogs[p:p + len(d)] += d
    return loopable(lp(noise(8.0), 600) * .5 + frogs)


@loop("amb_rift")
def _():
    tt = t(8.0)
    wh = bp(noise(8.0), 1200, 5000) * (0.4 + 0.6 * np.sin(np.linspace(0, 2 * np.pi * 4, len(tt))) ** 2)
    drone = osc(41.2, 8.0, "saw") * .2 + osc(43.6, 8.0, "saw") * .2
    return loopable(wh * .7 + lp(drone, 400))


@loop("amb_village")
def _():
    tt = t(8.0)
    out = lp(noise(8.0), 400) * .4
    for _ in range(3):
        p = int(rng.uniform(0, len(tt) - SR * 2))
        d = SFX["hit_metal"]() * .25
        out[p:p + len(d)] += d
    return loopable(out)


# ---------------- amostras de instrumentos (música generativa, seção 18.2) — afinadas em C3 (130,81 Hz)
C3 = 130.81
INSTR = {
    "cello": lambda: lp(osc(C3 * (1 + 0.004 * np.sin(2 * np.pi * 5 * t(3.0))), 3.0, "saw"), 1400) * env(int(SR * 3), .25, .4, .7, .8, 1.5),
    "bass": lambda: lp(osc(C3 / 2, 3.0, "saw"), 500) * env(int(SR * 3), .15, .5, .6, .8, 1.4),
    "lute": lambda: pluck(C3 * 2, 2.5, .997, .6),
    "harp": lambda: pluck(C3 * 2, 3.0, .998, .35),
    "bell": lambda: fm_bell(C3 * 2, 4.0, 1.41, 3, 1.0),
    "choir": lambda: sum(lp(osc(C3 * m * (1 + 0.006 * np.sin(2 * np.pi * (4.5 + i) * t(4.0))), 4.0, "saw"), 900) for i, m in enumerate([1, 1.003, 0.997])) * env(int(SR * 4), .8, .5, .8, 1.0, 1.8),
    "flute": lambda: (osc(C3 * 4, 2.5, "sine") + lp(noise(2.5), 3000) * .08) * env(int(SR * 2.5), .12, .3, .8, 1.0, .9),
    "organ": lambda: sum(osc(C3 * m, 3.0, "sine") / (j + 1) for j, m in enumerate([1, 2, 3, 4])) * env(int(SR * 3), .05, .2, .9, 1.8, .9),
    "hurdy": lambda: lp(osc(C3 * (1 + 0.01 * np.sin(2 * np.pi * 6 * t(3.0))), 3.0, "saw") * (0.8 + 0.2 * np.sin(2 * np.pi * 23 * t(3.0))), 2200) * env(int(SR * 3), .2, .3, .8, 1.5, 1.0),
    "drum": lambda: mix(osc(np.linspace(95, 50, int(SR * .6)), .6) * expdec(int(SR * .6), 7), lp(noise(.6), 400) * expdec(int(SR * .6), 14) * .6),
    "drum_hi": lambda: mix(osc(np.linspace(180, 120, int(SR * .3)), .3) * expdec(int(SR * .3), 14), bp(noise(.3), 300, 2000) * expdec(int(SR * .3), 22) * .6),
    "metal_perc": lambda: mix(fm_bell(C3 * 3, 1.0, 2.76, 4, 5), hp(noise(.2), 2000) * expdec(int(SR * .2), 30) * .3),
    "tremolo": lambda: lp(osc(C3 * 2, 2.5, "saw"), 1800) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 9 * t(2.5)))) * env(int(SR * 2.5), .1, .3, .7, 1.2, .8),
}


def main():
    sfx_dir = os.path.join(ROOT, "sfx")
    mus_dir = os.path.join(ROOT, "music")
    only = sys.argv[1:]
    for name, fn in SFX.items():
        if only and name not in only:
            continue
        write(os.path.join(sfx_dir, name + ".wav"), fn())
    for name, fn in LOOPS.items():
        if only and name not in only:
            continue
        write(os.path.join(sfx_dir, name + ".wav"), fn(), 0.6)
    for name, fn in INSTR.items():
        if only and name not in only:
            continue
        write(os.path.join(mus_dir, name + ".wav"), fn(), 0.8)
    print(f"{len(SFX)} efeitos, {len(LOOPS)} lacos, {len(INSTR)} instrumentos")


if __name__ == "__main__":
    main()
