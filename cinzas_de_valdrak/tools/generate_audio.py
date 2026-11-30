#!/usr/bin/env python3
"""Gera os efeitos sonoros e a música do protótipo Cinzas de Valdrak por síntese
procedural (numpy) e codifica em OGG Vorbis com o ffmpeg.

Uso:
    python3 tools/generate_audio.py              # gera em assets/audio/
    python3 tools/generate_audio.py --so-sfx     # só os efeitos
    python3 tools/generate_audio.py --so-retro   # só as músicas em chip (estilo retrô)

Direção sonora (seção 18): sons secos, pesados e curtos; mundo frio e vazio;
música em camadas (exploração, tensão, combate) com violoncelo, flauta de madeira,
alaúde, tambores de pele e sinos. Tema principal de 5 notas: Ré, Fá, Mi, Dó, Ré.
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 32000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "audio", "music")
rng = np.random.default_rng(20261129)


# ----------------------------------------------------------------- utilidades
def n_(dur):
    return max(1, int(SR * dur))


def t_(dur):
    return np.arange(n_(dur)) / SR


def noise(dur):
    return rng.uniform(-1.0, 1.0, n_(dur))


def note_hz(name):
    """'D4' -> Hz. Bemóis com 'b' (Bb3)."""
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    base = names[name[0]]
    i = 1
    if name[i] == "b":
        base -= 1
        i += 1
    elif name[i] == "#":
        base += 1
        i += 1
    octave = int(name[i:])
    return 440.0 * 2 ** ((base + (octave - 4) * 12) / 12.0)


def spectral(x, gain_fn):
    """Filtro estático no domínio da frequência."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(X * gain_fn(f), len(x))


def lowpass(x, fc, order=2):
    return spectral(x, lambda f: 1.0 / np.sqrt(1.0 + (f / max(fc, 1.0)) ** (2 * order)))


def highpass(x, fc, order=2):
    return spectral(x, lambda f: 1.0 / np.sqrt(1.0 + (max(fc, 1.0) / np.maximum(f, 1e-3)) ** (2 * order)))


def bandpass(x, fc, width):
    return spectral(x, lambda f: np.exp(-0.5 * ((f - fc) / max(width, 1.0)) ** 2))


def formants(x, peaks):
    """peaks: [(freq, largura, ganho)]"""
    def g(f):
        out = np.zeros_like(f)
        for fc, w, a in peaks:
            out += a * np.exp(-0.5 * ((f - fc) / w) ** 2)
        return out
    return spectral(x, g)


def sweep_noise(dur, f0, f1, width_frac=0.35, chunks=24):
    """Ruído filtrado com centro que varia (whoosh), por blocos com crossfade."""
    x = noise(dur)
    out = np.zeros_like(x)
    n = len(x)
    size = max(64, n // chunks)
    hop = size // 2
    win = np.hanning(size)
    for start in range(0, n - size + hop, hop):
        seg = np.zeros(size)
        part = x[start:start + size]
        seg[:len(part)] = part
        k = min(1.0, start / max(n - size, 1))
        fc = f0 * (f1 / f0) ** k
        y = bandpass(seg, fc, fc * width_frac) * win
        end = min(n, start + size)
        out[start:end] += y[:end - start]
    return out


def tone(freq, dur, kind="sine", vib=0.0, vib_rate=5.0, phase=0.0):
    t = t_(dur)
    f = np.full_like(t, freq) if np.isscalar(freq) else freq
    if vib:
        f = f * (1.0 + vib * np.sin(2 * np.pi * vib_rate * t))
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    if kind == "sine":
        return np.sin(ph)
    if kind == "saw":
        return 2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0
    if kind == "square":
        return np.sign(np.sin(ph))
    if kind == "tri":
        return 2.0 * np.abs(2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0) - 1.0
    raise ValueError(kind)


def glide(f0, f1, dur, curve=1.0):
    k = np.linspace(0.0, 1.0, n_(dur)) ** curve
    return f0 * (f1 / f0) ** k


def env(dur, attack=0.005, decay=0.2, sustain=0.0, release=0.05, hold=0.0):
    n = n_(dur)
    e = np.zeros(n)
    a = n_(attack)
    h = n_(hold)
    d = n_(decay)
    r = n_(release)
    i = 0
    e[i:i + a] = np.linspace(0, 1, a)[:max(0, min(a, n - i))]
    i += a
    if i < n:
        e[i:i + h] = 1.0
        i += h
    if i < n:
        seg = min(d, n - i)
        e[i:i + seg] = sustain + (1 - sustain) * np.exp(-5.0 * np.arange(seg) / max(d, 1))
        i += seg
    if i < n:
        e[i:] = sustain
    if r > 0:
        r = min(r, n)
        e[-r:] *= np.linspace(1, 0, r)
    return e


def exp_env(dur, tau, attack=0.002):
    t = t_(dur)
    e = np.exp(-t / tau)
    a = n_(attack)
    e[:a] *= np.linspace(0, 1, a)
    return e


def pad(x, dur):
    out = np.zeros(n_(dur))
    out[:min(len(x), len(out))] = x[:len(out)]
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def place(base, x, at):
    i = n_(at) if at > 0 else 0
    if i >= len(base):
        return base
    end = min(len(base), i + len(x))
    base[i:end] += x[:end - i]
    return base


def reverb(x, size=1.2, decay=0.6, wet=0.25, circular=False, pre=0.012):
    ir_len = n_(size)
    t = np.arange(ir_len) / SR
    ir = rng.normal(0, 1, ir_len) * np.exp(-t / max(decay * 0.25, 0.01))
    ir = lowpass(ir, 3500)
    ir[: n_(pre)] = 0.0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    if circular:
        n = len(x)
        irp = np.zeros(n)
        irp[: min(n, ir_len)] = ir[: min(n, ir_len)]
        y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(irp), n)
    else:
        n = len(x) + ir_len
        y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
        x = pad(x, n / SR)
    return x * (1 - wet * 0.5) + y * wet


def echo(x, delay, feedback=0.35, taps=3):
    out = pad(x, len(x) / SR + delay * taps)
    for k in range(1, taps + 1):
        place(out, x * feedback ** k, delay * k)
    return out


def norm(x, peak=0.85):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def fade(x, fin=0.003, fout=0.01):
    a = min(n_(fin), len(x))
    b = min(n_(fout), len(x))
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def karplus(freq, dur, damp=0.996, bright=0.5):
    n = n_(dur)
    period = max(2, int(SR / freq))
    buf = rng.uniform(-1, 1, period)
    buf = lowpass(np.tile(buf, 4), SR * 0.25 * bright)[:period]
    out = np.zeros(n)
    for i in range(n):
        v = buf[i % period]
        out[i] = v
        buf[i % period] = damp * 0.5 * (v + buf[(i + 1) % period])
    return out


def bell(freq, dur, partials=((1.0, 1.0), (2.0, 0.6), (2.76, 0.45), (5.4, 0.25), (8.93, 0.12)), tau=1.2):
    t = t_(dur)
    out = np.zeros_like(t)
    for ratio, amp in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * t + rng.uniform(0, 6)) * np.exp(-t / (tau / ratio ** 0.4))
    return out


def bowed(freq, dur, attack=0.6, release=0.8, bright=900.0, vib=0.004):
    x = tone(freq, dur, "saw", vib=vib, vib_rate=5.2) * 0.6 + tone(freq * 1.002, dur, "saw", vib=vib, vib_rate=4.7) * 0.4
    x = lowpass(x, bright, 2)
    n = n_(dur)
    e = np.ones(n)
    a = min(n_(attack), n)
    r = min(n_(release), n)
    e[:a] = np.linspace(0, 1, a) ** 1.5
    e[n - r:] *= np.linspace(1, 0, r)
    return x * e


def voice(f_curve, dur, vowel=(700, 1150, 2500), rough=0.0, breath=0.1):
    """Voz sintetizada: dente-de-serra com formantes (gritos, grunhidos)."""
    src = tone(f_curve, dur, "saw")
    if rough:
        am = 1.0 + rough * lowpass(noise(dur), 60)
        src = src * am
    src = src + breath * noise(dur)
    f1, f2, f3 = vowel
    return formants(src, [(f1, f1 * 0.12, 1.0), (f2, f2 * 0.08, 0.7), (f3, f3 * 0.06, 0.35)])


def save(path, x, loop=False):
    x = np.clip(x, -1.0, 1.0)
    data = (x * 32767.0).astype("<i2").tobytes()
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False)
    tmp.close()
    with wave.open(tmp.name, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp.name, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    os.unlink(tmp.name)


SOUNDS = {}


def sfx(name):
    def deco(fn):
        SOUNDS[name] = fn
        return fn
    return deco


# ----------------------------------------------------------------- armas e golpes
def whoosh(dur, f0, f1, amp=1.0):
    x = sweep_noise(dur, f0, f1, 0.45)
    return x * env(dur, attack=dur * 0.35, decay=dur * 0.5, release=dur * 0.2) * amp


for i in range(1, 4):
    sfx("swing_light_%d" % i)(lambda i=i: norm(whoosh(0.26 + 0.02 * i, 500 + 120 * i, 2600 - 200 * i), 0.7))
sfx("swing_heavy")(lambda: norm(whoosh(0.45, 260, 1400) + 0.3 * whoosh(0.45, 120, 500), 0.8))
sfx("goblin_swing")(lambda: norm(whoosh(0.2, 900, 3200), 0.6))
sfx("ogre_swing")(lambda: norm(whoosh(0.7, 110, 700) + 0.5 * lowpass(noise(0.7), 200) * env(0.7, 0.3, 0.3), 0.85))
sfx("throw")(lambda: norm(whoosh(0.22, 700, 2200), 0.5))


def thud(freq=90.0, dur=0.3, drop=0.5, body=1.0, crunch=0.5, cf=1600):
    f = glide(freq, freq * drop, dur, 0.5)
    low = tone(f, dur) * exp_env(dur, 0.06) * body
    n = lowpass(noise(dur), cf) * exp_env(dur, 0.025) * crunch
    return low + n


for i in range(1, 4):
    sfx("hit_flesh_%d" % i)(lambda i=i: norm(thud(85 + 15 * i, 0.28, 0.55, 1.0, 0.7) + 0.35 * bandpass(noise(0.28), 650 + 80 * i, 200) * exp_env(0.28, 0.05), 0.85))
sfx("hit_flesh_heavy")(lambda: norm(thud(62, 0.45, 0.45, 1.2, 0.9, 1200) + 0.4 * bandpass(noise(0.45), 500, 180) * exp_env(0.45, 0.08), 0.95))
sfx("weakpoint")(lambda: norm(thud(55, 0.45, 0.6, 1.3, 0.3, 900) + 0.15 * tone(220, 0.45) * exp_env(0.45, 0.05), 0.9))
sfx("crit")(lambda: norm(mix(bell(2400, 0.3, tau=0.12) * 0.5, thud(120, 0.2, 0.6, 0.5, 0.4)), 0.7))


def wood_knock(dur=0.3, f1=280, f2=720, amt=1.0):
    n = noise(dur) * exp_env(dur, 0.012)
    return (bandpass(n, f1, 60) * 2.5 + bandpass(n, f2, 120) * 1.5 + lowpass(n, 2500) * 0.4) * amt


def metal_ping(freq, dur, tau=0.4):
    return bell(freq, dur, ((1.0, 1.0), (2.76, 0.6), (5.4, 0.35), (8.93, 0.2), (13.3, 0.1)), tau)


sfx("block_wood")(lambda: norm(mix(wood_knock(0.32), thud(110, 0.3, 0.6, 0.5, 0.2)), 0.85))
sfx("block_heavy")(lambda: norm(wood_knock(0.5, 220, 600) * 1.3 + thud(70, 0.5, 0.5, 1.0, 0.6) + 0.4 * highpass(noise(0.5), 2500) * exp_env(0.5, 0.02), 0.95))
sfx("parry")(lambda: norm(metal_ping(1850, 0.9, 0.35) + 0.4 * highpass(noise(0.9), 3000) * exp_env(0.9, 0.01), 0.9))
sfx("ricochet")(lambda: norm(metal_ping(1400, 0.6, 0.18) + 0.5 * tone(glide(2600, 1700, 0.6), 0.6) * exp_env(0.6, 0.15) + 0.5 * highpass(noise(0.6), 2000) * exp_env(0.6, 0.015), 0.85))
sfx("guard_break")(lambda: norm(mix(wood_knock(0.6, 200, 900) * 1.5, place(np.zeros(n_(0.6)), highpass(noise(0.15), 1500) * exp_env(0.15, 0.03), 0.04), thud(60, 0.6, 0.5, 1.0, 0.5)), 0.95))
sfx("shield_raise")(lambda: norm(bandpass(noise(0.18), 900, 500) * env(0.18, 0.03, 0.1), 0.4))
sfx("posture_break")(lambda: norm(mix(thud(48, 0.7, 0.5, 1.2, 0.6, 700), 0.6 * highpass(noise(0.2), 1800) * exp_env(0.2, 0.03)), 0.95))
sfx("finisher_impact")(lambda: norm(thud(50, 0.8, 0.45, 1.4, 1.0, 1100) + 0.5 * bandpass(noise(0.8), 450, 160) * exp_env(0.8, 0.1) + 0.3 * metal_ping(900, 0.8, 0.2), 0.95))
sfx("heavy_charge")(lambda: norm(sweep_noise(0.7, 200, 900, 0.3) * np.linspace(0.2, 1.0, n_(0.7)) * 0.6 + 0.2 * tone(glide(60, 90, 0.7), 0.7) * env(0.7, 0.4, 0.3), 0.5))


# ----------------------------------------------------------------- jogador
def step(dur=0.12, fc=1400, amp=1.0):
    n = lowpass(noise(dur), fc) * exp_env(dur, 0.025)
    n += 0.4 * highpass(noise(dur), 3000) * exp_env(dur, 0.01)
    return n * amp + thud(70, dur, 0.7, 0.3, 0.0)


for i in range(1, 5):
    sfx("footstep_dirt_%d" % i)(lambda i=i: norm(step(0.14, 900 + 250 * i), 0.55))
sfx("land")(lambda: norm(step(0.3, 800, 1.2) + thud(60, 0.3, 0.6, 0.8, 0.3), 0.8))
sfx("jump")(lambda: norm(mix(step(0.15, 1600), 0.3 * formants(noise(0.2), [(800, 200, 1.0), (1400, 250, 0.5)]) * env(0.2, 0.02, 0.15)), 0.5))
sfx("dodge")(lambda: norm(whoosh(0.35, 300, 1800) + step(0.35, 1200, 0.6), 0.7))
sfx("climb")(lambda: norm(mix(step(0.2, 1500), place(np.zeros(n_(0.6)), step(0.2, 1100), 0.25), 0.25 * voice(glide(140, 120, 0.4), 0.4, (650, 1100, 2400), 0.2, 0.4) * env(0.4, 0.05, 0.3)), 0.6))
sfx("body_fall")(lambda: norm(thud(60, 0.5, 0.5, 1.0, 0.8, 1000) + 0.3 * sweep_noise(0.5, 800, 300) * env(0.5, 0.05, 0.4), 0.85))


def grunt(f0=120.0, f1=95.0, dur=0.3, vowel=(650, 1100, 2500), rough=0.3):
    v = voice(glide(f0, f1, dur), dur, vowel, rough, 0.25)
    return v * env(dur, 0.02, dur * 0.6, 0.0, dur * 0.2)


sfx("player_hurt_1")(lambda: norm(grunt(125, 95, 0.3), 0.7))
sfx("player_hurt_2")(lambda: norm(grunt(115, 88, 0.33, (560, 980, 2400)), 0.7))
sfx("player_hurt_heavy")(lambda: norm(grunt(135, 80, 0.55, (700, 1150, 2500), 0.6), 0.85))
sfx("player_death")(lambda: norm(reverb(grunt(120, 60, 1.8, (600, 1000, 2400), 0.5), 1.5, 1.2, 0.35), 0.8))
sfx("effort")(lambda: norm(grunt(140, 120, 0.22, (800, 1300, 2600), 0.2) * 0.8 + 0.3 * formants(noise(0.22), [(900, 250, 1.0)]) * env(0.22, 0.01, 0.15), 0.6))


def breath(dur, fc=900, amp=1.0):
    return formants(noise(dur), [(fc, fc * 0.35, 1.0), (fc * 2.2, fc * 0.5, 0.4)]) * env(dur, dur * 0.35, dur * 0.5, 0, dur * 0.15) * amp


sfx("breath_exhausted")(lambda: norm(mix(breath(0.45, 700), place(np.zeros(n_(1.3)), breath(0.5, 1000), 0.6)), 0.5))


def heartbeat(t0, base):
    place(base, thud(48, 0.25, 0.7, 1.0, 0.1, 300), t0)
    place(base, thud(42, 0.25, 0.7, 0.7, 0.1, 300), t0 + 0.24)
    return base


sfx("heartbeat_strong")(lambda: norm(heartbeat(0.0, np.zeros(n_(0.9))), 0.95))
sfx("heartbeat_loop")(lambda: norm(heartbeat(0.05, np.zeros(n_(0.75))), 0.8))
sfx("drink")(lambda: norm(sum(place(np.zeros(n_(1.0)), tone(glide(280 + 40 * k, 180, 0.12), 0.12) * exp_env(0.12, 0.04) + 0.2 * lowpass(noise(0.12), 900) * exp_env(0.12, 0.03), 0.2 + 0.22 * k) for k in range(3)), 0.5))
sfx("eat")(lambda: norm(sum(place(np.zeros(n_(1.2)), bandpass(noise(0.1), 1800, 900) * exp_env(0.1, 0.03), 0.1 + 0.28 * k) for k in range(4)), 0.45))
sfx("heal")(lambda: norm(sum(place(np.zeros(n_(1.0)), tone(note_hz(n), 0.5) * exp_env(0.5, 0.25) * 0.4, 0.08 * k) for k, n in enumerate(["A5", "C#6", "E6", "A6"])), 0.35))
sfx("fury_full")(lambda: norm(lowpass(tone(glide(55, 48, 0.7), 0.7, "saw") * (1 + 0.5 * lowpass(noise(0.7), 30)), 500) * env(0.7, 0.1, 0.5), 0.6))
sfx("burn_ignite")(lambda: norm(lowpass(noise(0.7), 1400) * env(0.7, 0.08, 0.5) + 0.3 * highpass(noise(0.7), 4000) * (rng.uniform(0, 1, n_(0.7)) > 0.995), 0.6))


# ----------------------------------------------------------------- habilidades
def ab_charge():
    out = np.zeros(n_(1.0))
    for k, at in enumerate([0.0, 0.18, 0.31, 0.41]):
        place(out, thud(70, 0.25, 0.6, 0.8, 0.6) * (0.6 + 0.12 * k), at)
    place(out, grunt(150, 110, 0.35, (750, 1250, 2600), 0.4), 0.3)
    return norm(out, 0.85)


sfx("ability_charge")(ab_charge)
sfx("charge_impact")(lambda: norm(mix(thud(45, 0.7, 0.45, 1.4, 1.0, 900), 0.4 * highpass(noise(0.3), 1500) * exp_env(0.3, 0.03)), 0.95))
sfx("ability_war_cry")(lambda: norm(reverb(echo(voice(glide(105, 92, 1.0), 1.0, (720, 1120, 2500), 0.35, 0.2) * env(1.0, 0.06, 0.8, 0.0, 0.2), 0.18, 0.35, 3), 1.4, 1.0, 0.3), 0.9))


def ab_seismic():
    dur = 2.0
    out = thud(38, dur, 0.5, 1.6, 0.8, 700)
    out += 0.5 * lowpass(noise(dur), 160) * exp_env(dur, 0.6)
    for k in range(14):
        place(out, highpass(noise(0.05), 1200) * exp_env(0.05, 0.01) * rng.uniform(0.2, 0.6), rng.uniform(0.15, 1.4))
    return norm(reverb(out, 1.5, 1.2, 0.25), 0.98)


sfx("ability_seismic")(ab_seismic)


def whirl_loop():
    dur = 1.0
    x = sweep_noise(dur, 400, 1200, 0.5)
    am = 0.35 + 0.65 * (0.5 + 0.5 * np.sin(2 * np.pi * 4.0 * t_(dur) - np.pi / 2)) ** 2
    return norm(x * am, 0.7)


sfx("whirlwind_loop")(whirl_loop)
sfx("ability_blood_fury")(lambda: norm(mix(lowpass(voice(glide(85, 70, 1.2), 1.2, (600, 950, 2300), 0.8, 0.4), 2200) * env(1.2, 0.1, 0.9), heartbeat(0.2, np.zeros(n_(1.2)))), 0.95))


# ----------------------------------------------------------------- goblins
VOWELS = [(800, 1200, 2600), (400, 2000, 2800), (350, 800, 2400), (600, 1700, 2600), (300, 2300, 3000)]


def goblin_syll(f0, dur, vowel, rough=0.2):
    f = glide(f0, f0 * rng.uniform(0.8, 1.3), dur, 0.7)
    v = voice(f, dur, vowel, rough, 0.15)
    return v * env(dur, 0.01, dur * 0.7, 0.0, dur * 0.2)


def goblin_babble(n=4, base=380.0, dur=0.11):
    total = n * (dur + 0.05) + 0.2
    out = np.zeros(n_(total))
    at = 0.0
    for k in range(n):
        d = dur * rng.uniform(0.7, 1.4)
        place(out, goblin_syll(base * rng.uniform(0.85, 1.25), d, VOWELS[rng.integers(len(VOWELS))]), at)
        at += d + rng.uniform(0.02, 0.07)
    return out


for i in range(1, 4):
    sfx("goblin_chatter_%d" % i)(lambda i=i: norm(goblin_babble(3 + i, 360 + 30 * i), 0.6))
sfx("goblin_hiss")(lambda: norm(mix(highpass(noise(0.4), 3200) * env(0.4, 0.05, 0.3), 0.4 * goblin_syll(520, 0.2, (350, 2200, 3000), 0.5)), 0.75))
sfx("goblin_growl")(lambda: norm(voice(glide(190, 160, 0.55), 0.55, (500, 1200, 2500), 1.0, 0.3) * env(0.55, 0.05, 0.4), 0.75))
sfx("goblin_alert")(lambda: norm(mix(goblin_syll(600, 0.18, (800, 1300, 2700), 0.3), place(np.zeros(n_(0.55)), goblin_syll(820, 0.3, (750, 1250, 2800), 0.4), 0.2)), 0.9))
sfx("goblin_laugh")(lambda: norm(sum(place(np.zeros(n_(0.9)), goblin_syll(470 + 15 * k, 0.1, (500, 1900, 2800), 0.2), 0.17 * k) for k in range(5)), 0.6))
sfx("goblin_hurt")(lambda: norm(goblin_syll(700, 0.22, (750, 1400, 2800), 0.5), 0.75))
sfx("goblin_death")(lambda: norm(voice(glide(720, 260, 0.75), 0.75, (700, 1300, 2700), 0.5, 0.2) * env(0.75, 0.01, 0.6), 0.8))
sfx("goblin_fear")(lambda: norm(sum(place(np.zeros(n_(0.8)), goblin_syll(620 - 40 * k, 0.15, (350, 900, 2500), 0.3), 0.2 * k) for k in range(3)), 0.6))
sfx("archer_whistle")(lambda: norm(tone(glide(1700, 2500, 0.6, 0.6), 0.6, vib=0.01, vib_rate=7) * env(0.6, 0.05, 0.4, 0.3, 0.1) + 0.05 * highpass(noise(0.6), 3000), 0.6))
sfx("bow_draw")(lambda: norm(bandpass(noise(0.8), 1100, 300) * (0.5 + 0.5 * (np.sin(2 * np.pi * 23 * t_(0.8)) > 0.6)) * np.linspace(0.3, 1.0, n_(0.8)), 0.45))
sfx("bow_release")(lambda: norm(mix(karplus(185, 0.4, 0.99, 0.6) * 0.8, whoosh(0.2, 1500, 3500, 0.6)), 0.7))
sfx("arrow_wood")(lambda: norm(wood_knock(0.22, 600, 1500), 0.7))
sfx("arrow_flesh")(lambda: norm(thud(140, 0.2, 0.6, 0.6, 0.6), 0.7))
sfx("arrow_block")(lambda: norm(wood_knock(0.25, 450, 1100), 0.75))
sfx("junk_hit")(lambda: norm(sum(place(np.zeros(n_(0.4)), bandpass(noise(0.06), rng.uniform(900, 2500), 400) * exp_env(0.06, 0.015), rng.uniform(0, 0.2)) for _ in range(5)), 0.6))
sfx("stone_impact")(lambda: norm(mix(bandpass(noise(0.1), 1600, 500) * exp_env(0.1, 0.02), place(np.zeros(n_(0.4)), bandpass(noise(0.08), 2000, 600) * exp_env(0.08, 0.015) * 0.5, 0.18)), 0.7))


# ----------------------------------------------------------------- ogro
def ogre_voice(f0, f1, dur, vowel=(420, 820, 2200), rough=0.9):
    v = voice(glide(f0, f1, dur), dur, vowel, rough, 0.35)
    v = lowpass(v, 2000)
    return v * env(dur, 0.08, dur * 0.7, 0.0, dur * 0.25)


sfx("ogre_grunt")(lambda: norm(ogre_voice(78, 68, 0.6), 0.85))
sfx("ogre_roar")(lambda: norm(reverb(ogre_voice(62, 82, 1.7, (560, 980, 2300), 1.2), 1.2, 1.0, 0.3), 0.95))
sfx("ogre_roar_short")(lambda: norm(ogre_voice(70, 85, 0.75, (560, 980, 2300), 1.1), 0.9))
sfx("ogre_hurt")(lambda: norm(ogre_voice(90, 70, 0.5), 0.85))
sfx("ogre_death")(lambda: norm(reverb(ogre_voice(80, 40, 2.6, (450, 850, 2200), 1.0), 1.5, 1.4, 0.3), 0.9))
sfx("ogre_breath")(lambda: norm(mix(breath(0.6, 380, 1.0), place(np.zeros(n_(1.3)), breath(0.6, 300, 0.8), 0.65)), 0.55))


def ogre_breath_loop():
    dur = 3.2
    out = np.zeros(n_(dur))
    place(out, breath(1.3, 360, 1.0), 0.05)
    place(out, breath(1.5, 290, 0.8), 1.55)
    return norm(out, 0.5)


sfx("ogre_breath_loop")(ogre_breath_loop)
sfx("ogre_pant")(lambda: norm(sum(place(np.zeros(n_(2.0)), breath(0.3, 420 if k % 2 == 0 else 330, 1.0), 0.32 * k) for k in range(6)), 0.6))
sfx("ogre_step")(lambda: norm(thud(40, 0.55, 0.6, 1.3, 0.6, 600) + 0.3 * lowpass(noise(0.55), 300) * exp_env(0.55, 0.15), 0.9))
sfx("ogre_stomp")(lambda: norm(reverb(thud(34, 1.0, 0.5, 1.6, 1.0, 500) + 0.5 * lowpass(noise(1.0), 180) * exp_env(1.0, 0.35), 1.0, 0.8, 0.2), 0.98))
sfx("ground_rumble")(lambda: norm(lowpass(noise(0.9), 120) * np.linspace(0.2, 1.0, n_(0.9)) + 0.3 * tone(glide(32, 45, 0.9), 0.9) * np.linspace(0, 1, n_(0.9)), 0.8))


def scrape(dur=0.4):
    return sweep_noise(dur, 1800, 500, 0.6) * env(dur, 0.05, dur * 0.7)


sfx("foot_scrape")(lambda: norm(sum(place(np.zeros(n_(1.5)), scrape(0.4) * (0.7 + 0.15 * k), 0.45 * k) for k in range(3)), 0.6))
sfx("chain_break")(lambda: norm(mix(metal_ping(1300, 0.4, 0.08) * 1.5, *[place(np.zeros(n_(1.3)), metal_ping(rng.uniform(2200, 4200), 0.15, 0.04) * rng.uniform(0.2, 0.5), rng.uniform(0.05, 1.0)) for _ in range(14)]), 0.85))
sfx("alarm_gong")(lambda: norm(mix(bell(110, 4.5, ((1.0, 1.0), (1.002, 0.8), (2.0, 0.5), (2.49, 0.45), (3.95, 0.3), (5.41, 0.2)), 2.4), 0.3 * lowpass(noise(0.05), 800)), 0.95))


# ----------------------------------------------------------------- mundo e interface
def crow():
    out = np.zeros(n_(1.3))
    for k in range(2):
        c = voice(glide(720, 560, 0.28), 0.28, (900, 1600, 2900), 1.2, 0.4) * env(0.28, 0.01, 0.22)
        place(out, c, 0.05 + 0.45 * k)
    return norm(reverb(out, 1.0, 0.8, 0.35), 0.6)


sfx("crow")(crow)


def wind_loop():
    dur = 12.0
    t = t_(dur)
    gust = 0.55 + 0.25 * np.sin(2 * np.pi * t / dur * 2) + 0.2 * np.sin(2 * np.pi * t / dur * 5 + 1.3)
    x = lowpass(noise(dur), 700) * gust
    x += 0.25 * bandpass(noise(dur), 1100, 250) * (0.5 + 0.5 * np.sin(2 * np.pi * t / dur * 3))
    return norm(x, 0.55)


sfx("wind_loop")(wind_loop)


def fire_loop():
    dur = 4.0
    x = lowpass(noise(dur), 600) * 0.4
    for _ in range(70):
        c = highpass(noise(0.03), 1500) * exp_env(0.03, 0.006) * rng.uniform(0.2, 1.0)
        place(x, c, rng.uniform(0, dur - 0.04))
    return norm(x, 0.6)


sfx("fire_loop")(fire_loop)
sfx("lantern_ignite")(lambda: norm(mix(lowpass(noise(1.8), 1200) * env(1.8, 0.3, 0.8), place(np.zeros(n_(1.8)), (metal_ping(note_hz("E5"), 1.4, 0.7) + 0.7 * metal_ping(note_hz("B5"), 1.4, 0.6)) * 0.4, 0.4)), 0.7))
sfx("echo_recover")(lambda: norm(sum(place(np.zeros(n_(1.4)), tone(note_hz(n), 0.8) * exp_env(0.8, 0.35) * 0.4, 0.09 * k) for k, n in enumerate(["D5", "F5", "A5", "D6", "F6"])), 0.6))
sfx("loot")(lambda: norm(sum(place(np.zeros(n_(0.6)), metal_ping(rng.uniform(2500, 4000), 0.2, 0.05) * rng.uniform(0.3, 0.7), rng.uniform(0, 0.35)) for _ in range(7)), 0.55))
sfx("paper")(lambda: norm(sweep_noise(0.4, 3000, 1500, 0.8) * env(0.4, 0.05, 0.3), 0.45))
sfx("weapon_pickup")(lambda: norm(mix(sweep_noise(0.6, 1500, 4000, 0.4) * env(0.6, 0.1, 0.4) * 0.5, place(np.zeros(n_(0.9)), metal_ping(1600, 0.4, 0.12) * 0.5, 0.5)), 0.6))
sfx("torch_on")(lambda: norm(lowpass(noise(0.7), 1500) * env(0.7, 0.1, 0.5), 0.55))
sfx("torch_off")(lambda: norm(highpass(noise(0.5), 2500) * env(0.5, 0.02, 0.4), 0.4))
sfx("level_up")(lambda: norm(mix(bell(110, 3.0, tau=1.8) * 0.8, place(np.zeros(n_(3.0)), sum(bowed(note_hz(n), 2.2, 0.15, 1.2, 1600) for n in ["A3", "C#4", "E4", "A4"]) * 0.25, 0.15)), 0.8))
sfx("ui_open")(lambda: norm(sweep_noise(0.22, 2500, 1200, 0.7) * env(0.22, 0.03, 0.15), 0.4))
sfx("ui_close")(lambda: norm(sweep_noise(0.16, 1200, 2400, 0.7) * env(0.16, 0.02, 0.12), 0.35))
sfx("ui_confirm")(lambda: norm(metal_ping(1250, 0.2, 0.06) + 0.4 * metal_ping(2500, 0.2, 0.04), 0.4))
sfx("ui_error")(lambda: norm(wood_knock(0.12, 220, 500), 0.45))
sfx("ui_hover")(lambda: norm(bandpass(noise(0.04), 3000, 800) * exp_env(0.04, 0.008), 0.25))
sfx("ui_hint")(lambda: norm(bell(note_hz("D5"), 0.8, tau=0.4) * 0.6, 0.3))


# ----------------------------------------------------------------- música
BPM = 72.0
BEAT = 60.0 / BPM
BAR = BEAT * 4
LOOP = BAR * 8
THEME = ["D5", "F5", "E5", "C5", "D5"]


def flute(freq, dur):
    x = tone(freq, dur, "sine", vib=0.006, vib_rate=5.5) + 0.15 * tone(freq * 2, dur) + 0.08 * bandpass(noise(dur), freq * 1.5, freq * 0.6)
    return x * env(dur, 0.12, dur * 0.4, 0.75, 0.25)


def drum(freq=55.0, dur=0.9, amp=1.0, skin=0.4):
    f = glide(freq * 1.6, freq, 0.08) if dur > 0.08 else glide(freq * 1.6, freq, dur)
    f = np.concatenate([f, np.full(max(0, n_(dur) - len(f)), freq)])[: n_(dur)]
    body = tone(f, dur) * exp_env(dur, dur * 0.25)
    hit = lowpass(noise(dur), 1200) * exp_env(dur, 0.02) * skin
    return (body + hit) * amp


def music_explore():
    out = np.zeros(n_(LOOP))
    chords = [("D2", "A2"), ("Bb1", "F2"), ("G1", "D2"), ("A1", "E2")]
    for i, (lo, hi) in enumerate(chords):
        at = i * 2 * BAR
        place(out, bowed(note_hz(lo), 2 * BAR + 0.6, 1.4, 1.2, 700) * 0.5, at)
        place(out, bowed(note_hz(hi), 2 * BAR + 0.6, 1.8, 1.2, 900) * 0.32, at + 0.2)
    at = 4 * BAR + BEAT * 0.5
    for k, n in enumerate(THEME):
        d = BEAT * (1.5 if k == len(THEME) - 1 else 0.9)
        place(out, flute(note_hz(n), d) * 0.22, at)
        at += BEAT
    out += lowpass(noise(LOOP), 500) * 0.03
    return norm(reverb(out, 3.0, 2.2, 0.45, circular=True), 0.6)


def music_tension():
    out = np.zeros(n_(LOOP))
    t = t_(LOOP)
    trem = 0.55 + 0.45 * np.sin(2 * np.pi * 7.5 * t)
    for n, amp in [("D4", 0.25), ("A4", 0.18), ("Bb4", 0.12)]:
        x = bowed(note_hz(n), LOOP, 2.0, 2.0, 2200, 0.003)
        out += x * trem * amp
    for b in range(8):
        for beat in (0, 2):
            place(out, drum(45, 0.7, 0.35, 0.15), b * BAR + beat * BEAT)
    return norm(reverb(out, 2.5, 1.8, 0.35, circular=True), 0.55)


def music_combat():
    out = np.zeros(n_(LOOP))
    pattern = [1.0, 0, 0.5, 0.6, 1.0, 0, 0.7, 0.4]
    for b in range(8):
        for e in range(8):
            a = pattern[e]
            if a > 0:
                place(out, drum(52 if a >= 0.9 else 85, 0.6, a, 0.5), b * BAR + e * BEAT * 0.5)
        place(out, drum(140, 0.18, 0.25, 0.9), b * BAR + BEAT * 3.5)
    seq = ["D2", "D2", "D3", "D2", "F2", "D2", "C3", "A1"]
    for b in range(8):
        for e in range(8):
            n = seq[e]
            if b % 4 == 3 and e >= 4:
                n = ["E2", "E2", "G2", "A2"][e - 4]
            x = bowed(note_hz(n), BEAT * 0.45, 0.02, 0.12, 1400, 0.0)
            place(out, x * 0.35, b * BAR + e * BEAT * 0.5)
    return norm(reverb(out, 1.6, 1.0, 0.25, circular=True), 0.7)


def lute_arp(chord, at, out, step_t, amp=0.35):
    for k, n in enumerate(chord):
        place(out, karplus(note_hz(n), 2.2, 0.996, 0.55) * amp, at + k * step_t)


def music_menu():
    length = BAR * 12
    out = np.zeros(n_(length))
    chords = [["D3", "A3", "D4", "F4"], ["Bb2", "F3", "Bb3", "D4"], ["G2", "D3", "G3", "Bb3"], ["A2", "E3", "A3", "C#4"]]
    for b in range(12):
        ch = chords[b % 4]
        lute_arp(ch, b * BAR, out, BEAT * 0.5)
        lute_arp(ch[::-1], b * BAR + BEAT * 2, out, BEAT * 0.5, 0.25)
    mel = [(THEME, 4), (["D4", "F4", "E4", "C4", "D4"], 8)]
    for notes, bar in mel:
        at = bar * BAR
        for k, n in enumerate(notes):
            d = BEAT * (2.5 if k == len(notes) - 1 else 1.0)
            place(out, bowed(note_hz(n) / 2, d + 0.2, 0.25, 0.4, 1400) * 0.4, at)
            at += BEAT
    return norm(reverb(out, 2.5, 1.8, 0.4, circular=True), 0.6)


def music_lantern():
    length = BAR * 4
    out = np.zeros(n_(length))
    for b, ch in enumerate([["F3", "A3", "C4", "F4"], ["C3", "G3", "C4", "E4"], ["D3", "A3", "D4", "F4"], ["Bb2", "F3", "Bb3", "D4"]]):
        lute_arp(ch, b * BAR, out, BEAT * 0.5, 0.3)
    place(out, bell(note_hz("F5"), 3.0, tau=1.2) * 0.15, 0.0)
    return norm(reverb(out, 2.5, 1.6, 0.45, circular=True), 0.5)


def music_death():
    dur = 5.0
    out = sum(bowed(note_hz(n), dur, 0.1, 2.5, 600) * 0.3 for n in ["D2", "F2", "A2"])
    out = out + bell(73.4, dur, tau=2.0) * 0.4
    return norm(reverb(out, 2.0, 1.5, 0.35), 0.7)


# ----------------------------------------------------------------- música retrô (chip)
# Versões "8 bits" das mesmas músicas, para o estilo visual retrô: ondas
# quadradas com largura de pulso variável (melodia e acordes), triângulo de
# 4 bits (baixo), ruído de registrador (bateria), volume em 16 degraus, arpejos
# rápidos e eco por repetição — sem reverb, como nos consoles antigos.
# Mesmo andamento e mesmo comprimento de loop: as camadas continuam sincronizadas.
def pulse(freq, dur, duty=0.5, vib=0.0, vib_rate=5.5, vib_delay=0.0):
    t = t_(dur)
    f = np.full_like(t, freq) if np.isscalar(freq) else freq[: len(t)]
    if vib:
        ramp = np.clip((t - vib_delay) / 0.25, 0.0, 1.0)
        f = f * (1.0 + vib * ramp * np.sin(2 * np.pi * vib_rate * t))
    ph = (np.cumsum(f) / SR) % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def tri4(freq, dur):
    ph = (np.cumsum(np.full(n_(dur), freq)) / SR) % 1.0
    tri = 2.0 * np.abs(2.0 * ph - 1.0) - 1.0
    return np.round(tri * 7.5) / 7.5


def chip_env(dur, attack=0.004, decay=0.15, sustain=0.6, release=0.04):
    return np.round(env(dur, attack, decay, sustain, release) * 15.0) / 15.0


def lfsr_noise(dur, period=1):
    n = n_(dur)
    vals = rng.choice([-1.0, 1.0], size=n // max(1, period) + 2)
    return np.repeat(vals, max(1, period))[:n]


def chip_kick(amp=1.0, dur=0.16):
    return pulse(glide(190.0, 42.0, dur, 0.6), dur, 0.5) * chip_env(dur, 0.001, dur * 0.55, 0.0, 0.02) * amp


def chip_snare(amp=1.0, dur=0.15):
    return lfsr_noise(dur, 3) * chip_env(dur, 0.001, dur * 0.45, 0.0, 0.02) * amp


def chip_hat(amp=1.0, dur=0.045):
    return lfsr_noise(dur, 1) * chip_env(dur, 0.001, dur * 0.4, 0.0, 0.01) * amp


def chip_note(out, name, at, dur, duty=0.5, amp=0.3, vib=0.0, decay=0.15, sustain=0.6, kind="pulse"):
    f = note_hz(name)
    x = tri4(f, dur) if kind == "tri" else pulse(f, dur, duty, vib, 5.5, 0.18)
    place(out, x * chip_env(dur, 0.004, decay, sustain, 0.03) * amp, at)


def chip_arp(out, chord, at, dur, step_t=None, duty=0.125, amp=0.12):
    """Acorde tocado como arpejo rápido (um canal só), o truque clássico do chip."""
    step_t = step_t or (BEAT / 8.0)
    k = 0
    t = 0.0
    while t < dur - 1e-6:
        d = min(step_t, dur - t)
        x = pulse(note_hz(chord[k % len(chord)]), d, duty) * amp
        place(out, x * np.round(np.linspace(1.0, 0.7, n_(d)) * 15) / 15, at + t)
        t += step_t
        k += 1


def circ_echo(x, delay, feedback=0.35, taps=2):
    """Eco circular (o fim do loop volta no começo, sem emenda)."""
    out = x.copy()
    for k in range(1, taps + 1):
        out += np.roll(x, n_(delay * k)) * feedback ** k
    return out


def chip_master(x, peak=0.6):
    x = lowpass(x, 9000)
    return norm(x, peak)


def music_explore_retro():
    out = np.zeros(n_(LOOP))
    chords = [(["D4", "F4", "A4"], "D3", "A2"), (["Bb3", "D4", "F4"], "Bb2", "F2"), (["G3", "Bb3", "D4"], "G2", "D3"), (["A3", "C#4", "E4"], "A2", "E2")]
    for i, (ch, lo, hi) in enumerate(chords):
        at = i * 2 * BAR
        for q in range(8):
            chip_note(out, lo if q % 2 == 0 else hi, at + q * BEAT, BEAT * 0.9, amp=0.42, decay=0.3, sustain=0.5, kind="tri")
        for half in range(4):
            chip_arp(out, ch, at + half * BAR * 0.5, BEAT * 1.8, duty=0.125, amp=0.07)
    lead = np.zeros(n_(LOOP))
    at = 4 * BAR + BEAT * 0.5
    for k, n in enumerate(THEME):
        d = BEAT * (1.5 if k == len(THEME) - 1 else 0.9)
        chip_note(lead, n, at, d, 0.5, 0.2, vib=0.006, decay=0.4, sustain=0.55)
        at += BEAT
    out += circ_echo(lead, BEAT * 0.75, 0.35, 2)
    for b in range(8):
        for q in range(4):
            place(out, chip_hat(0.035), b * BAR + q * BEAT + BEAT * 0.5)
    return chip_master(out, 0.5)


def music_tension_retro():
    out = np.zeros(n_(LOOP))
    seq = ["D4", "A4", "Bb4", "A4"]
    for b in range(8):
        for e in range(16):
            n = seq[e % 4] if b % 4 != 3 else ["D4", "A4", "C5", "A4"][e % 4]
            chip_note(out, n, b * BAR + e * BEAT * 0.25, BEAT * 0.2, 0.125, 0.1, decay=0.08, sustain=0.3)
        chip_note(out, "D2", b * BAR, BAR, amp=0.35, decay=1.0, sustain=0.7, kind="tri")
        for beat in (0, 2):
            place(out, chip_kick(0.4, 0.2), b * BAR + beat * BEAT)
    return chip_master(out, 0.42)


def music_combat_retro():
    out = np.zeros(n_(LOOP))
    pattern = [1.0, 0, 0.5, 0.6, 1.0, 0, 0.7, 0.4]
    seq = ["D3", "D3", "D4", "D3", "F3", "D3", "C4", "A2"]
    for b in range(8):
        for e in range(8):
            a = pattern[e]
            at = b * BAR + e * BEAT * 0.5
            if a >= 0.9:
                place(out, chip_kick(0.6 * a), at)
            elif a > 0:
                place(out, chip_snare(0.4 * a), at)
            n = seq[e]
            if b % 4 == 3 and e >= 4:
                n = ["E3", "E3", "G3", "A3"][e - 4]
            chip_note(out, n, at, BEAT * 0.45, amp=0.45, decay=0.12, sustain=0.6, kind="tri")
            if e % 2 == 1:
                stab = ["D4", "F4", "A4"] if b % 4 != 3 else ["E4", "G4", "A4"]
                chip_arp(out, stab, at, BEAT * 0.4, BEAT / 12.0, 0.25, 0.08)
        for s16 in range(16):
            place(out, chip_hat(0.05 if s16 % 2 == 0 else 0.03), b * BAR + s16 * BEAT * 0.25)
        place(out, chip_snare(0.25, 0.1), b * BAR + BEAT * 3.5)
    return chip_master(out, 0.62)


def music_menu_retro():
    length = BAR * 12
    out = np.zeros(n_(length))
    chords = [["D3", "A3", "D4", "F4"], ["Bb2", "F3", "Bb3", "D4"], ["G2", "D3", "G3", "Bb3"], ["A2", "E3", "A3", "C#4"]]
    for b in range(12):
        ch = chords[b % 4]
        for k in range(8):
            n = (ch + ch[::-1])[k]
            chip_note(out, n, b * BAR + k * BEAT * 0.5, BEAT * 0.48, 0.125, 0.14, decay=0.25, sustain=0.2)
        chip_note(out, ch[0], b * BAR, BAR * 0.95, amp=0.35, decay=0.8, sustain=0.6, kind="tri")
    lead = np.zeros(n_(length))
    mel = [(THEME, 4), (["D4", "F4", "E4", "C4", "D4"], 8)]
    for notes, bar in mel:
        at = bar * BAR
        for k, n in enumerate(notes):
            d = BEAT * (2.5 if k == len(notes) - 1 else 1.0)
            chip_note(lead, n, at, d, 0.25, 0.2, vib=0.007, decay=0.5, sustain=0.6)
            at += BEAT
    out += circ_echo(lead, BEAT * 0.75, 0.3, 2)
    return chip_master(out, 0.42)


def music_lantern_retro():
    length = BAR * 4
    out = np.zeros(n_(length))
    for b, ch in enumerate([["F3", "A3", "C4", "F4"], ["C3", "G3", "C4", "E4"], ["D3", "A3", "D4", "F4"], ["Bb2", "F3", "Bb3", "D4"]]):
        for k, n in enumerate(ch):
            chip_note(out, n, b * BAR + k * BEAT * 0.5, BEAT * 1.6, 0.125, 0.1, decay=0.5, sustain=0.15)
        chip_note(out, ch[0], b * BAR, BAR * 0.9, amp=0.28, decay=1.2, sustain=0.5, kind="tri")
    bellx = pulse(note_hz("F5"), 3.0, 0.5) * np.round(exp_env(3.0, 0.9) * 15) / 15 * 0.12
    place(out, bellx, 0.0)
    return chip_master(circ_echo(out, BEAT * 0.75, 0.25, 1), 0.3)


def music_death_retro():
    """Jingle de "fim de jogo": arpejo descendente e uma nota grave que treme."""
    dur = 5.0
    out = np.zeros(n_(dur))
    for k, n in enumerate(["D5", "A4", "F4", "D4", "A3", "F3"]):
        chip_note(out, n, k * 0.32, 0.5, 0.5, 0.25, decay=0.3, sustain=0.3)
    low = tri4(note_hz("D2"), 3.0) * chip_env(3.0, 0.01, 2.5, 0.2, 0.6) * 0.5
    place(out, low, 1.9)
    place(out, pulse(note_hz("D3"), 3.0, 0.5, vib=0.02, vib_rate=6.0) * chip_env(3.0, 0.01, 2.0, 0.2, 0.6) * 0.12, 1.9)
    return chip_master(out, 0.6)


MUSIC_RETRO = {
    "music_forest_explore_retro": music_explore_retro,
    "music_forest_tension_retro": music_tension_retro,
    "music_forest_combat_retro": music_combat_retro,
    "music_menu_retro": music_menu_retro,
    "music_lantern_retro": music_lantern_retro,
    "music_death_retro": music_death_retro,
}


MUSIC = {
    "music_forest_explore": music_explore,
    "music_forest_tension": music_tension,
    "music_forest_combat": music_combat,
    "music_menu": music_menu,
    "music_lantern": music_lantern,
    "music_death": music_death,
}


def main():
    only_sfx = "--so-sfx" in sys.argv
    if "--so-retro" in sys.argv:
        for name, fn in MUSIC_RETRO.items():
            x = fn()
            save(os.path.join(MUSIC_DIR, name + ".ogg"), x)
            print("music", name, "%.1fs" % (len(x) / SR))
        return
    for name, fn in sorted(SOUNDS.items()):
        x = fn()
        if not name.endswith("_loop"):
            x = fade(x, 0.002, 0.02)
        save(os.path.join(SFX_DIR, name + ".ogg"), x)
        print("sfx  ", name, "%.2fs" % (len(x) / SR))
    if only_sfx:
        return
    for name, fn in list(MUSIC.items()) + list(MUSIC_RETRO.items()):
        x = fn()
        save(os.path.join(MUSIC_DIR, name + ".ogg"), x)
        print("music", name, "%.1fs" % (len(x) / SR))


if __name__ == "__main__":
    main()
