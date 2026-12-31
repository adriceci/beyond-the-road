"""Genera todos los sonidos del juego a partir de fórmulas. No usa grabaciones de nadie.

Uso, con el Python de Blender, que trae numpy:
    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" tools/audio/build_sounds.py

Escribe assets/audio/<grupo>/<nombre>.wav y la tabla de docs/audio-credits.md. El resultado es
siempre el mismo. Los bucles se construyen en círculo: lo que se sale por el final entra por
el principio, así que no tienen unión.
"""
import math
import struct
import zlib
from pathlib import Path

import numpy as np

RATE = 32000
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio"
LOOP_RMS_DB = -20.0
SHOT_PEAK_DB = -3.0
SOUNDS = {}


def sound(loop=False, variants=1, text=""):
    """Registra una función(rng) que devuelve la onda. El nombre del archivo es el suyo."""
    def register(function):
        SOUNDS[function.__name__] = (function, loop, variants, text)
        return function
    return register


# ---------- Piezas ----------

def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def band(rng, n, low, high, tilt=0.0, soft=0.35):
    """Ruido circular entre dos frecuencias. tilt es la caída en dB por octava."""
    freq = np.fft.rfftfreq(n, 1 / RATE)
    f = np.maximum(freq, 1.0)
    up = 1 / (1 + (low / f) ** (2 / soft))
    down = 1 / (1 + (f / high) ** (2 / soft))
    gain = up * down * (f / math.sqrt(low * high)) ** (tilt / 6.02)
    gain[0] = 0
    spectrum = gain * (rng.normal(size=len(f)) + 1j * rng.normal(size=len(f)))
    wave = np.fft.irfft(spectrum, n)
    return wave / (np.sqrt(np.mean(wave ** 2)) + 1e-12)


def drift(rng, n, rate, low, high):
    """Vaivén lento y circular entre low y high, a unos rate cambios por segundo."""
    wave = band(rng, n, max(rate * 0.2, 0.2), rate, 0.0, 0.8) if n > RATE // 2 else np.zeros(n)
    return low + (high - low) * (0.5 + 0.5 * np.tanh(wave))


def filtered(wave, low, high, soft=0.35):
    n = len(wave)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)
    gain = 1 / (1 + (low / f) ** (2 / soft)) / (1 + (f / high) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(wave) * gain, n)


def add(out, piece, at, gain=1.0, wrap=False):
    start = int(at * RATE)
    if wrap:
        index = (start + np.arange(len(piece))) % len(out)
        np.add.at(out, index, piece * gain)
    elif start < len(out):
        piece = piece[:len(out) - start]
        out[start:start + len(piece)] += piece * gain


def decay(n, seconds, attack=0.001):
    t = np.arange(n) / RATE
    return np.minimum(t / attack, 1.0) * np.exp(-t / seconds)


def grain(rng, low, high, seconds, attack=0.0008):
    n = int(seconds * 5 * RATE) + 64
    return band(rng, n, low, high) * decay(n, seconds, attack)


def modes(rng, partials, seconds, spread=0.02):
    """Cuerpo que resuena: lista de (frecuencia, duración, fuerza)."""
    t = times(seconds)
    out = np.zeros(len(t))
    for freq, length, gain in partials:
        freq *= 1 + rng.uniform(-spread, spread)
        out += gain * np.sin(math.tau * freq * t + rng.uniform(0, 0.6)) * np.exp(-t / length)
    return out * np.minimum(t / 0.0008, 1.0)


def bubble(rng, low, high, seconds):
    """Burbuja o succión: un tono corto que sube."""
    t = times(seconds)
    f0 = rng.uniform(low, high)
    f = f0 * (1 + 0.9 * (t / seconds) ** 2)
    return np.sin(math.tau * np.cumsum(f) / RATE) * np.sin(math.pi * t / seconds) ** 1.5


def scatter(rng, out, rate, make, power=2.0, wrap=True):
    """Reparte muchos sonidos pequeños al azar, unos pocos fuertes y la mayoría flojos."""
    for _ in range(int(rate * len(out) / RATE)):
        add(out, make(), rng.uniform(0, len(out) / RATE), rng.uniform(0.05, 1) ** power, wrap)
    return out


def norm(wave):
    return wave / (np.sqrt(np.mean(wave ** 2)) + 1e-12)


# ---------- Vehículo ----------

def firing(rng, seconds, hertz, sharp, resonances, rough, noise):
    """Motor de cuatro cilindros: una explosión por cada periodo, con cilindros desiguales."""
    n = int(seconds * RATE)
    count = int(round(seconds * hertz / 4)) * 4
    out = np.zeros(n)
    strength = 1 + rng.uniform(-rough, rough, 4)
    length = int(0.06 * RATE)
    t = np.arange(length) / RATE
    for i in range(count):
        pulse = np.exp(-t / sharp) * np.minimum(t / 0.0006, 1)
        body = sum(g * np.sin(math.tau * f * t) * np.exp(-t / d) for f, d, g in resonances)
        piece = pulse * 0.8 + body + noise * rng.normal(size=length) * np.exp(-t / 0.006)
        add(out, piece, i * seconds / count + rng.uniform(-1, 1) * 0.0004, strength[i % 4] * rng.uniform(0.93, 1.07), True)
    return out - out.mean()


@sound(True, text="Motor al ralentí")
def vehicle_engine_idle(rng):
    wave = firing(rng, 3.0, 28, 0.006, [(62, 0.030, 1.2), (118, 0.020, 0.9), (240, 0.010, 0.45), (610, 0.004, 0.2)], 0.16, 0.10)
    return filtered(np.tanh(norm(wave) * 0.9), 32, 1900) + 0.05 * band(rng, len(wave), 600, 3000, -4)


@sound(True, text="Motor a medio régimen con carga")
def vehicle_engine_low(rng):
    wave = firing(rng, 2.0, 60, 0.004, [(95, 0.022, 1.2), (190, 0.014, 1.0), (420, 0.007, 0.6), (980, 0.003, 0.25)], 0.12, 0.14)
    return filtered(np.tanh(norm(wave) * 1.3), 40, 3200) + 0.07 * band(rng, len(wave), 500, 4000, -3)


@sound(True, text="Motor a alto régimen con carga")
def vehicle_engine_high(rng):
    wave = firing(rng, 2.0, 120, 0.0025, [(140, 0.012, 1.0), (300, 0.009, 1.0), (640, 0.005, 0.8), (1500, 0.002, 0.35)], 0.10, 0.18)
    return filtered(np.tanh(norm(wave) * 1.5), 55, 4500) + 0.10 * band(rng, len(wave), 700, 5000, -3)


@sound(True, text="Motor reteniendo, sin acelerar")
def vehicle_engine_coast(rng):
    wave = firing(rng, 2.0, 60, 0.005, [(80, 0.025, 1.2), (150, 0.016, 0.7), (310, 0.008, 0.25)], 0.22, 0.05)
    return filtered(norm(wave), 35, 1100) + 0.05 * band(rng, len(wave), 300, 1800, -4)


@sound(text="Arranque del motor")
def vehicle_engine_start(rng):
    out = np.zeros(int(1.5 * RATE))
    for i in range(7):
        add(out, grain(rng, 120, 1400, 0.035), 0.05 + i * 0.095, 0.55)
        add(out, modes(rng, [(210, 0.05, 1.5), (420, 0.03, 0.8)], 0.2), 0.05 + i * 0.095, 0.55)
    for i in range(26):
        add(out, modes(rng, [(66, 0.04, 1.6), (125, 0.025, 1), (250, 0.012, 0.5)], 0.2), 0.72 + i * 0.03, 1.4 * math.exp(-i / 14) + 0.35)
    return out * np.minimum((len(out) - np.arange(len(out))) / (0.25 * RATE), 1)


@sound(text="El motor se apaga")
def vehicle_engine_stop(rng):
    out = np.zeros(int(0.9 * RATE))
    at = 0.0
    for i in range(12):
        add(out, modes(rng, [(60, 0.045, 1.6), (112, 0.03, 1), (230, 0.012, 0.3)], 0.25), at, 1 - i / 15)
        at += 0.034 + i * 0.006
    return out


@sound(variants=2, text="Puerta del vehículo")
def vehicle_door(rng):
    out = modes(rng, [(88, 0.07, 2), (172, 0.05, 1.2), (390, 0.025, 0.6), (820, 0.012, 0.3)], 0.5)
    add(out, grain(rng, 900, 5000, 0.006), 0.0, 0.35)
    add(out, grain(rng, 1500, 6000, 0.005), 0.045, 0.3)
    return out


@sound(variants=3, text="Suspensión que llega al tope")
def vehicle_bump(rng):
    out = modes(rng, [(54, 0.07, 2.2), (97, 0.05, 1.6), (230, 0.02, 0.6), (520, 0.012, 0.35)], 0.45)
    add(out, grain(rng, 200, 2200, 0.018), 0, 0.5)
    return out


@sound(variants=4, text="Muelle de la suspensión")
def vehicle_spring(rng):
    t = times(0.35)
    f = rng.uniform(300, 430) * (1 + 0.12 * np.sin(math.tau * rng.uniform(5, 8) * t))
    squeak = np.sign(np.sin(math.tau * np.cumsum(f) / RATE)) * np.exp(-t / 0.08) * np.minimum(t / 0.02, 1)
    return filtered(squeak, 300, 1600) * 0.5 + 0.8 * modes(rng, [(80, 0.05, 1)], 0.35)


@sound(variants=3, text="Carrocería contra tierra")
def vehicle_hit_earth(rng):
    out = modes(rng, [(48, 0.09, 2.2), (90, 0.06, 1.4), (300, 0.03, 0.4)], 0.6)
    add(out, grain(rng, 120, 1600, 0.05), 0, 0.9)
    return out


@sound(variants=3, text="Carrocería contra madera")
def vehicle_hit_wood(rng):
    out = modes(rng, [(70, 0.08, 2), (185, 0.05, 1.5), (410, 0.035, 1), (900, 0.015, 0.4)], 0.7)
    add(out, grain(rng, 500, 4000, 0.014), 0, 0.9)
    for _ in range(6):
        add(out, grain(rng, 1500, 6000, 0.004), rng.uniform(0.02, 0.22), rng.uniform(0.1, 0.4))
    return out


@sound(variants=3, text="Carrocería contra roca")
def vehicle_hit_rock(rng):
    out = modes(rng, [(75, 0.08, 2), (333, 0.09, 0.9), (741, 0.07, 0.7), (1390, 0.05, 0.5), (2350, 0.03, 0.3)], 0.8)
    add(out, grain(rng, 900, 8000, 0.02), 0, 1.0)
    return out


@sound(variants=4, text="La carga se mueve")
def vehicle_cargo(rng):
    out = np.zeros(int(0.5 * RATE))
    for i in range(3):
        add(out, modes(rng, [(150, 0.03, 1.2), (330, 0.02, 0.7)], 0.2), 0.02 + i * rng.uniform(0.06, 0.12), 0.9 ** i)
        add(out, grain(rng, 400, 2600, 0.012), 0.02 + i * 0.09, 0.35)
    return out


@sound(text="Pinchazo")
def vehicle_puncture(rng):
    t = times(1.6)
    hiss = band(rng, len(t), 1800, 9000) * np.exp(-t / 0.5) * (0.75 + 0.25 * np.sin(math.tau * 11 * t)) * 0.35
    add(hiss, grain(rng, 200, 4000, 0.02), 0, 1.2)
    return hiss


@sound(True, text="Rueda pinchada al rodar")
def vehicle_flat(rng):
    out = np.zeros(RATE)
    for i in range(4):
        add(out, modes(rng, [(72, 0.035, 2), (150, 0.02, 0.8)], 0.22) , i * 0.25, 1, True)
        add(out, grain(rng, 250, 1800, 0.02), i * 0.25 + 0.02, 0.5, True)
    return out


@sound(True, text="Motor del cabrestante")
def vehicle_winch(rng):
    t = times(2.0)
    out = sum(g * np.sin(math.tau * f * t + rng.uniform(0, 6)) for f, g in
              [(96, 1), (192, 0.8), (288, 0.5), (480, 0.35), (768, 0.5), (1536, 0.25), (2304, 0.12)])
    return out * (1 + 0.18 * np.sin(math.tau * 12 * t)) + 0.35 * band(rng, len(t), 700, 4500, -2)


@sound(variants=2, text="Gancho del cable")
def vehicle_hook(rng):
    out = modes(rng, [(640, 0.09, 1), (1480, 0.07, 0.8), (2710, 0.05, 0.6), (4300, 0.03, 0.35)], 0.6, 0.05)
    add(out, grain(rng, 1500, 8000, 0.006), 0, 0.8)
    add(out, modes(rng, [(980, 0.05, 1), (2210, 0.04, 0.6)], 0.3), 0.09, 0.5)
    return out


# ---------- Suelo ----------

@sound(True, text="Rodar por tierra seca")
def ground_roll_earth(rng):
    n = int(4 * RATE)
    out = band(rng, n, 60, 420, -3) * drift(rng, n, 5, 0.75, 1.2)
    out += 0.28 * band(rng, n, 900, 3800, -3) * drift(rng, n, 9, 0.5, 1.2)
    return out + 0.35 * norm(scatter(rng, np.zeros(n), 40, lambda: grain(rng, 700, 3500, 0.006)))


@sound(True, text="Rodar por barro")
def ground_roll_mud(rng):
    n = int(4 * RATE)
    out = band(rng, n, 45, 260, -3) * drift(rng, n, 6, 0.6, 1.3)
    out += 0.30 * band(rng, n, 250, 1300, -4) * drift(rng, n, 11, 0.15, 1.4)
    out += 0.75 * norm(scatter(rng, np.zeros(n), 34, lambda: bubble(rng, 180, 620, rng.uniform(0.02, 0.06))))
    return out + 0.30 * norm(scatter(rng, np.zeros(n), 22, lambda: grain(rng, 300, 1800, 0.014, 0.004)))


@sound(True, text="Rodar por grava")
def ground_roll_gravel(rng):
    n = int(4 * RATE)
    out = 0.55 * band(rng, n, 70, 380, -3) * drift(rng, n, 6, 0.7, 1.2)
    out += 1.0 * norm(scatter(rng, np.zeros(n), 420, lambda: grain(rng, 1400, 7000, rng.uniform(0.002, 0.006)), 2.6))
    return out + 0.35 * norm(scatter(rng, np.zeros(n), 60, lambda: modes(rng, [(rng.uniform(900, 2600), 0.006, 1)], 0.03), 1.6))


@sound(True, text="Rodar por roca")
def ground_roll_rock(rng):
    n = int(4 * RATE)
    out = band(rng, n, 110, 900, -4) * drift(rng, n, 7, 0.8, 1.15)
    return out + 0.35 * band(rng, n, 1800, 6000, -3) * drift(rng, n, 14, 0.6, 1.2)


def tread(n, hertz, depth):
    """Los tacos del neumático pasan a ritmo constante."""
    t = np.arange(n) / RATE
    return 1 - depth + depth * (0.5 + 0.5 * np.sin(math.tau * hertz * t)) ** 2 * 2


@sound(True, text="Patinar en tierra")
def ground_slip_earth(rng):
    n = int(3 * RATE)
    out = band(rng, n, 160, 1500, -3) * tread(n, 23, 0.55) * drift(rng, n, 6, 0.8, 1.2)
    out += 0.4 * band(rng, n, 1500, 5500, -2) * tread(n, 23, 0.7)
    return out + 0.35 * norm(scatter(rng, np.zeros(n), 70, lambda: grain(rng, 500, 3000, 0.008)))


@sound(True, text="Patinar en barro")
def ground_slip_mud(rng):
    n = int(3 * RATE)
    out = band(rng, n, 80, 700, -3) * tread(n, 17, 0.75) * drift(rng, n, 5, 0.7, 1.25)
    out += 0.35 * band(rng, n, 700, 3000, -3) * tread(n, 17, 0.8)
    out += 0.7 * norm(scatter(rng, np.zeros(n), 80, lambda: bubble(rng, 150, 800, rng.uniform(0.015, 0.045))))
    return out + 0.45 * norm(scatter(rng, np.zeros(n), 40, lambda: grain(rng, 250, 2200, 0.015, 0.003)))


@sound(True, text="Patinar en grava")
def ground_slip_gravel(rng):
    n = int(3 * RATE)
    out = 0.5 * band(rng, n, 120, 900, -3) * tread(n, 21, 0.5)
    out += 1.1 * norm(scatter(rng, np.zeros(n), 900, lambda: grain(rng, 1300, 7500, rng.uniform(0.002, 0.006)), 2.2)) * tread(n, 21, 0.4)
    return out + 0.5 * norm(scatter(rng, np.zeros(n), 26, lambda: modes(rng, [(rng.uniform(300, 900), 0.012, 1), (1900, 0.006, 0.5)], 0.06)))


@sound(True, text="Rodar por un charco")
def ground_water(rng):
    n = int(3 * RATE)
    out = band(rng, n, 350, 5200, -3) * drift(rng, n, 8, 0.5, 1.3)
    return out + 0.7 * norm(scatter(rng, np.zeros(n), 130, lambda: bubble(rng, 380, 1500, rng.uniform(0.008, 0.03))))


@sound(variants=3, text="La rueda se hunde")
def ground_sink(rng):
    out = np.zeros(int(0.6 * RATE))
    for _ in range(9):
        add(out, bubble(rng, 110, 420, rng.uniform(0.05, 0.12)), rng.uniform(0, 0.3), rng.uniform(0.4, 1))
    add(out, grain(rng, 150, 1200, 0.07, 0.03), 0.02, 0.5)
    return out


@sound(variants=4, text="Piedra contra los bajos")
def ground_pebble(rng):
    f = rng.uniform(700, 1500)
    out = modes(rng, [(f, 0.04, 1), (f * 2.3, 0.025, 0.7), (f * 3.9, 0.015, 0.4)], 0.25)
    add(out, grain(rng, 2000, 9000, 0.003), 0, 0.8)
    return out


@sound(variants=3, text="La rueda pasa sobre un tronco")
def ground_over_wood(rng):
    out = modes(rng, [(92, 0.05, 2), (215, 0.04, 1.4), (470, 0.02, 0.7)], 0.4)
    add(out, grain(rng, 400, 3000, 0.012), 0, 0.5)
    return out


# ---------- Personaje ----------

def step(rng, thump, low, high, length, gain):
    out = modes(rng, [(thump, 0.025, 1.5), (thump * 1.9, 0.015, 0.6)], 0.32)
    add(out, grain(rng, low, high, length, 0.003), 0.004, gain)
    add(out, grain(rng, low, high, length * 0.8, 0.004), rng.uniform(0.07, 0.10), gain * 0.55)
    return out


@sound(variants=5, text="Paso en tierra")
def player_step_earth(rng):
    return step(rng, rng.uniform(78, 96), 300, 2200, 0.022, 0.8)


@sound(variants=5, text="Paso en barro")
def player_step_mud(rng):
    out = step(rng, rng.uniform(65, 80), 180, 1000, 0.035, 0.7)
    for _ in range(4):
        add(out, bubble(rng, 200, 700, rng.uniform(0.02, 0.05)), rng.uniform(0.06, 0.2), rng.uniform(0.3, 0.9))
    return out


@sound(variants=5, text="Paso en grava")
def player_step_gravel(rng):
    out = step(rng, rng.uniform(80, 100), 900, 4000, 0.02, 0.4)
    for _ in range(26):
        add(out, grain(rng, 1500, 8000, 0.003), abs(rng.normal(0.05, 0.045)), rng.uniform(0.15, 0.9))
    return out


@sound(variants=5, text="Paso en roca")
def player_step_rock(rng):
    return step(rng, rng.uniform(110, 135), 1100, 5000, 0.009, 1.0)


@sound(variants=3, text="Paso en un charco")
def player_step_water(rng):
    out = step(rng, 90, 700, 5500, 0.05, 1.0)
    for _ in range(8):
        add(out, bubble(rng, 500, 1700, rng.uniform(0.01, 0.03)), rng.uniform(0.02, 0.24), rng.uniform(0.3, 0.8))
    return out


@sound(True, text="Arrastrar un tronco")
def player_drag(rng):
    n = int(3 * RATE)
    out = band(rng, n, 140, 1300, -3) * drift(rng, n, 7, 0.35, 1.35)
    return out + 0.4 * norm(scatter(rng, np.zeros(n), 45, lambda: grain(rng, 700, 3500, 0.007)))


@sound(True, text="Reparar con llave de carraca")
def player_repair(rng):
    out = np.zeros(int(1.6 * RATE))
    for i in range(9):
        add(out, modes(rng, [(2300, 0.008, 1), (3900, 0.006, 0.7), (760, 0.01, 0.6)], 0.06), 0.05 + i * 0.05, 0.6 + 0.4 * (i % 2), True)
    add(out, modes(rng, [(520, 0.05, 1), (1240, 0.04, 0.7)], 0.3), 0.75, 0.8, True)
    for i in range(5):
        add(out, modes(rng, [(2100, 0.008, 1), (3700, 0.006, 0.7)], 0.06), 1.1 + i * 0.07, 0.6, True)
    return out


# ---------- Herramientas ----------

@sound(variants=4, text="Clavar la pala en tierra")
def tool_dig_earth(rng):
    out = np.zeros(int(0.42 * RATE))
    add(out, grain(rng, 600, 4000, 0.03, 0.006), 0, 0.9)
    add(out, modes(rng, [(120, 0.03, 1.4), (1750, 0.03, 0.18)], 0.25), 0.02)
    add(out, grain(rng, 250, 1800, 0.045, 0.02), 0.14, 0.7)
    return out


@sound(variants=4, text="Clavar la pala en barro")
def tool_dig_mud(rng):
    out = np.zeros(int(0.45 * RATE))
    add(out, grain(rng, 200, 1500, 0.04, 0.008), 0, 0.9)
    for _ in range(7):
        add(out, bubble(rng, 160, 560, rng.uniform(0.03, 0.08)), rng.uniform(0.08, 0.3), rng.uniform(0.4, 1))
    return out


@sound(variants=4, text="Clavar la pala en grava")
def tool_dig_gravel(rng):
    out = np.zeros(int(0.45 * RATE))
    add(out, modes(rng, [(1900, 0.03, 0.4), (3300, 0.02, 0.3)], 0.2), 0)
    for _ in range(90):
        add(out, grain(rng, 1300, 8000, 0.003), abs(rng.normal(0.08, 0.08)), rng.uniform(0.1, 0.9))
    return out


@sound(variants=3, text="Echar tierra")
def tool_drop_earth(rng):
    out = np.zeros(int(0.5 * RATE))
    for _ in range(45):
        add(out, grain(rng, 250, 2200, 0.010, 0.002), abs(rng.normal(0.13, 0.08)), rng.uniform(0.1, 0.8))
    add(out, modes(rng, [(85, 0.04, 1.6)], 0.3), 0.08)
    return out


@sound(variants=3, text="Echar barro")
def tool_drop_mud(rng):
    out = np.zeros(int(0.45 * RATE))
    add(out, grain(rng, 120, 1100, 0.05, 0.004), 0.06, 1.0)
    add(out, modes(rng, [(70, 0.05, 2)], 0.3), 0.06)
    for _ in range(5):
        add(out, bubble(rng, 200, 600, 0.04), rng.uniform(0.08, 0.28), 0.6)
    return out


@sound(variants=3, text="Echar grava")
def tool_drop_gravel(rng):
    out = np.zeros(int(0.6 * RATE))
    for _ in range(140):
        add(out, grain(rng, 1200, 7500, rng.uniform(0.002, 0.006)), abs(rng.normal(0.16, 0.11)), rng.uniform(0.1, 0.8))
    add(out, modes(rng, [(100, 0.03, 1)], 0.2), 0.1)
    return out


@sound(variants=3, text="Compactar suelo suelto")
def tool_tamp_soft(rng):
    out = modes(rng, [(62, 0.06, 2), (105, 0.04, 1)], 0.4)
    add(out, grain(rng, 150, 1200, 0.03, 0.004), 0, 0.6)
    return out


@sound(variants=3, text="Compactar suelo firme")
def tool_tamp_firm(rng):
    out = modes(rng, [(108, 0.045, 2), (236, 0.03, 1.2), (610, 0.012, 0.6)], 0.35)
    add(out, grain(rng, 700, 4500, 0.006), 0, 0.8)
    return out


@sound(variants=3, text="Rastrillar tierra")
def tool_rake_earth(rng):
    t = times(0.42)
    shape = np.sin(math.pi * np.minimum(t / 0.4, 1)) ** 1.2
    return band(rng, len(t), 700, 4200, -2) * shape * (0.7 + 0.3 * np.sin(math.tau * 37 * t))


@sound(variants=3, text="Rastrillar grava")
def tool_rake_gravel(rng):
    out = np.zeros(int(0.45 * RATE))
    for _ in range(130):
        add(out, grain(rng, 1500, 8000, 0.003), rng.beta(2, 2) * 0.4, rng.uniform(0.1, 0.8))
    return out


@sound(True, text="Motosierra al ralentí")
def tool_saw_idle(rng):
    wave = firing(rng, 2.0, 44, 0.003, [(180, 0.010, 1), (520, 0.005, 0.8), (1300, 0.002, 0.5)], 0.35, 0.25)
    return filtered(np.tanh(norm(wave) * 1.2), 70, 5000)


@sound(True, text="Motosierra cortando")
def tool_saw_cut(rng):
    wave = firing(rng, 2.0, 148, 0.0018, [(300, 0.006, 1), (760, 0.004, 1), (1900, 0.0015, 0.8)], 0.12, 0.30)
    n = len(wave)
    out = filtered(np.tanh(norm(wave) * 1.6), 90, 6500)
    return norm(out) + 0.55 * band(rng, n, 1200, 7000, -1) * drift(rng, n, 12, 0.6, 1.25)


@sound(variants=5, text="Pico contra la roca")
def tool_pick(rng):
    f = rng.uniform(1650, 2100)
    out = modes(rng, [(f, 0.06, 1), (f * 1.52, 0.05, 0.7), (f * 2.41, 0.03, 0.5), (150, 0.03, 1.2)], 0.5)
    add(out, grain(rng, 1500, 9000, 0.008), 0, 1.3)
    for _ in range(7):
        add(out, grain(rng, 2000, 8000, 0.003), rng.uniform(0.05, 0.35), rng.uniform(0.05, 0.3))
    return out


@sound(variants=2, text="La roca se rompe")
def tool_rock_break(rng):
    out = np.zeros(int(1.1 * RATE))
    add(out, modes(rng, [(68, 0.1, 2.2), (190, 0.06, 1.2)], 0.6), 0)
    add(out, grain(rng, 500, 7000, 0.03), 0, 1.5)
    for _ in range(45):
        at = abs(rng.normal(0.12, 0.22))
        add(out, modes(rng, [(rng.uniform(400, 1900), 0.012, 1)], 0.08), at, rng.uniform(0.1, 0.6))
        add(out, grain(rng, 1200, 7000, 0.005), at, rng.uniform(0.1, 0.6))
    return out


@sound(variants=2, text="Volcar tierra del vehículo")
def tool_dump_earth(rng):
    out = np.zeros(int(1.3 * RATE))
    for _ in range(170):
        add(out, grain(rng, 180, 2000, 0.013, 0.002), rng.beta(2, 3) * 1.1, rng.uniform(0.1, 0.8))
    add(out, modes(rng, [(60, 0.12, 2)], 0.6), 0.2)
    return out


@sound(variants=2, text="Volcar grava del vehículo")
def tool_dump_gravel(rng):
    out = np.zeros(int(1.4 * RATE))
    for _ in range(520):
        add(out, grain(rng, 1100, 7500, rng.uniform(0.002, 0.007)), rng.beta(2, 3) * 1.2, rng.uniform(0.1, 0.8))
    add(out, modes(rng, [(75, 0.1, 1.4)], 0.5), 0.2)
    return out


@sound(variants=3, text="Pasar material al vehículo o a la mochila")
def tool_transfer(rng):
    out = np.zeros(int(0.45 * RATE))
    add(out, modes(rng, [(140, 0.03, 1.4), (310, 0.02, 0.7)], 0.2), 0.03)
    for _ in range(35):
        add(out, grain(rng, 500, 3500, 0.007, 0.002), abs(rng.normal(0.11, 0.08)), rng.uniform(0.1, 0.6))
    return out


@sound(variants=2, text="Plancha de tracción en el suelo")
def tool_plank(rng):
    out = modes(rng, [(140, 0.05, 1.5), (365, 0.05, 1), (820, 0.03, 0.6), (1490, 0.02, 0.3)], 0.5)
    add(out, grain(rng, 400, 3500, 0.014), 0, 0.7)
    add(out, modes(rng, [(170, 0.03, 1)], 0.2), 0.11, 0.6)
    return out


@sound(variants=2, text="Coger o dejar una piedra")
def tool_stone(rng):
    out = modes(rng, [(240, 0.02, 1.2), (690, 0.015, 0.7), (1450, 0.01, 0.5)], 0.25)
    add(out, grain(rng, 500, 4000, 0.012), 0, 0.7)
    return out


# ---------- Madera ----------

@sound(variants=3, text="El árbol cruje y cede")
def wood_crack(rng):
    out = np.zeros(int(1.5 * RATE))
    at = 0.0
    while at < 1.1:
        add(out, modes(rng, [(rng.uniform(250, 700), 0.02, 1), (rng.uniform(900, 1900), 0.01, 0.8)], 0.12), at, 0.3 + 0.7 * at)
        add(out, grain(rng, 900, 6000, 0.004), at, 0.4 + 0.6 * at)
        at += rng.exponential(0.09) * (1.3 - at)  + 0.012
    add(out, grain(rng, 300, 5000, 0.03), 1.12, 1.6)
    add(out, modes(rng, [(110, 0.07, 2), (260, 0.05, 1.3)], 0.35), 1.12, 1.2)
    return out


@sound(variants=2, text="Ramas cortando el aire")
def wood_branches(rng):
    t = times(1.3)
    shape = np.sin(math.pi * np.minimum(t / 1.3, 1)) ** 2 * (0.4 + 0.6 * t / 1.3)
    return band(rng, len(t), 700, 6000, -3) * shape * (0.8 + 0.2 * np.sin(math.tau * 9 * t))


@sound(variants=4, text="Un tronco golpea el suelo")
def wood_fall(rng):
    out = modes(rng, [(44, 0.13, 2.6), (83, 0.08, 1.8), (170, 0.05, 1), (390, 0.02, 0.4)], 1.0)
    add(out, grain(rng, 120, 1800, 0.06), 0, 1.0)
    for _ in range(14):
        add(out, grain(rng, 900, 5000, 0.006), abs(rng.normal(0.08, 0.14)), rng.uniform(0.1, 0.5))
    return out


@sound(variants=3, text="Un trozo se separa")
def wood_split(rng):
    out = modes(rng, [(190, 0.04, 1.5), (430, 0.03, 1.2), (980, 0.015, 0.6)], 0.4)
    add(out, grain(rng, 800, 6000, 0.012), 0, 1.1)
    return out


@sound(variants=3, text="Troncos que chocan")
def wood_knock(rng):
    f = rng.uniform(170, 260)
    return modes(rng, [(f, 0.045, 1.6), (f * 2.2, 0.03, 1), (f * 3.7, 0.015, 0.5)], 0.35)


@sound(variants=3, text="Una valla o una señal se rompe")
def wood_fence(rng):
    out = np.zeros(int(0.9 * RATE))
    for i in range(4):
        at = i * rng.uniform(0.04, 0.09)
        f = rng.uniform(260, 420)
        add(out, modes(rng, [(f, 0.035, 1.4), (f * 2.3, 0.02, 1), (f * 4.1, 0.01, 0.5)], 0.2), at, 1 - i * 0.18)
        add(out, grain(rng, 900, 7000, 0.010), at, 1.2 - i * 0.2)
    for _ in range(12):
        add(out, grain(rng, 1200, 6000, 0.004), rng.uniform(0.1, 0.6), rng.uniform(0.05, 0.4))
    add(out, modes(rng, [(150, 0.03, 1)], 0.2), rng.uniform(0.35, 0.5), 0.6)
    return out


@sound(variants=2, text="Agarrar un tronco")
def wood_grab(rng):
    out = modes(rng, [(210, 0.025, 1)], 0.3)
    add(out, grain(rng, 500, 3500, 0.03, 0.01), 0.01, 0.8)
    return out


# ---------- Ambiente ----------

def bird(rng, species):
    out = np.zeros(int(1.8 * RATE))
    base = [3100, 3900, 2500, 4600, 2100, 3500, 5000, 2900][species]
    notes = [6, 3, 2, 9, 2, 4, 12, 5][species]
    length = [0.09, 0.16, 0.3, 0.05, 0.42, 0.12, 0.04, 0.1][species]
    sweep = [0.35, -0.25, 0.12, 0.5, -0.1, 0.6, 0.3, -0.45][species]
    for i in range(notes):
        t = times(length)
        f = base * (1 + sweep * (t / length - 0.5) + 0.05 * np.sin(math.tau * 28 * t)) * (1 + 0.08 * math.sin(i * 1.7))
        note = np.sin(math.tau * np.cumsum(f) / RATE) * np.sin(math.pi * t / length) ** 1.3
        add(out, note, 0.05 + i * length * 1.55, 0.6 + 0.4 * math.sin(math.pi * (i + 0.5) / notes))
    return out


@sound(variants=8, text="Pájaro cercano")
def ambience_bird(rng):
    return bird(rng, int(rng.integers(0, 1 << 30)) % 8)


@sound(True, text="Fondo de bosque")
def ambience_forest(rng):
    n = int(14 * RATE)
    out = band(rng, n, 500, 5200, -4) * drift(rng, n, 0.5, 0.45, 1.3)
    out += 0.5 * band(rng, n, 1800, 7000, -2) * drift(rng, n, 1.1, 0.1, 1.2)
    out = norm(out)
    for i in range(9):
        add(out, filtered(bird(rng, i % 8), 1500, 3600), rng.uniform(0, 14), rng.uniform(0.15, 0.5), True)
    return out


@sound(True, text="Viento")
def ambience_wind(rng):
    n = int(14 * RATE)
    out = band(rng, n, 60, 330, -4) * drift(rng, n, 0.4, 0.35, 1.4)
    out += 0.45 * band(rng, n, 330, 620, 0, 0.12) * drift(rng, n, 0.5, 0.0, 1.5)
    return out + 0.25 * band(rng, n, 640, 980, 0, 0.12) * drift(rng, n, 0.6, 0.0, 1.5)


@sound(variants=3, text="Un árbol cruje con el viento")
def ambience_creak(rng):
    t = times(1.1)
    rate = rng.uniform(26, 48) * (1 + 0.5 * np.sin(math.pi * t / 1.1))
    clicks = (np.diff(np.floor(np.cumsum(rate) / RATE), prepend=0) > 0).astype(float)
    body = modes(rng, [(rng.uniform(260, 420), 0.012, 1), (rng.uniform(700, 1000), 0.006, 0.5)], 0.08)
    return np.convolve(clicks, body)[:len(t)] * np.sin(math.pi * t / 1.1) ** 1.5


# ---------- Interfaz ----------

@sound(variants=3, text="Cambiar de herramienta")
def ui_select(rng):
    out = np.zeros(int(0.16 * RATE))
    add(out, grain(rng, 700, 4500, 0.012, 0.004), 0, 0.7)
    add(out, modes(rng, [(420, 0.012, 1), (1150, 0.008, 0.6)], 0.1), 0.05)
    return out


@sound(text="No se puede")
def ui_denied(rng):
    out = np.zeros(int(0.28 * RATE))
    for at in (0.0, 0.1):
        add(out, modes(rng, [(165, 0.03, 1.5), (340, 0.018, 0.6)], 0.17), at)
    return out


@sound(text="Partida guardada")
def ui_saved(rng):
    out = np.zeros(int(0.5 * RATE))
    add(out, grain(rng, 1500, 7000, 0.04, 0.02), 0, 0.5)
    add(out, modes(rng, [(300, 0.03, 1.5), (720, 0.02, 0.8)], 0.2), 0.2)
    return out


@sound(variants=2, text="Moverse por un menú")
def ui_move(rng):
    out = np.zeros(int(0.1 * RATE))
    add(out, modes(rng, [(560, 0.009, 1), (1500, 0.005, 0.4)], 0.09), 0)
    return out


@sound(text="Elegir en un menú")
def ui_choose(rng):
    out = np.zeros(int(0.2 * RATE))
    add(out, modes(rng, [(260, 0.022, 1.4), (590, 0.015, 0.9), (1300, 0.007, 0.4)], 0.18), 0)
    return out


@sound(text="Contrato aceptado")
def ui_accepted(rng):
    out = np.zeros(int(0.7 * RATE))
    add(out, grain(rng, 1800, 8000, 0.05, 0.03), 0, 0.6)
    add(out, grain(rng, 1800, 8000, 0.04, 0.02), 0.2, 0.5)
    add(out, modes(rng, [(210, 0.035, 1.8), (480, 0.02, 0.8)], 0.25), 0.42)
    return out


@sound(text="Entrega hecha")
def ui_delivered(rng):
    out = np.zeros(int(0.7 * RATE))
    for i, at in enumerate((0.0, 0.16, 0.36)):
        add(out, modes(rng, [(130 - i * 8, 0.05, 1.8), (290, 0.03, 0.9)], 0.3), at, 0.8 + i * 0.1)
    return out


@sound(text="Dinero cobrado o gastado")
def ui_money(rng):
    out = np.zeros(int(0.8 * RATE))
    for i in range(6):
        f = rng.uniform(3300, 4700)
        add(out, modes(rng, [(f, 0.07, 1), (f * 1.47, 0.05, 0.6), (f * 2.1, 0.03, 0.3)], 0.35), 0.03 + i * rng.uniform(0.04, 0.085), rng.uniform(0.4, 1))
    return out


# ---------- Música ----------

def pluck(rng, hertz, seconds, bright=0.5):
    """Cuerda pulsada: un ruido corto que da vueltas y se va apagando."""
    period = RATE / hertz
    size = int(period)
    line = filtered(rng.uniform(-1, 1, size * 8), 60, 1500 + 5000 * bright)[:size]
    line -= line.mean()
    n = int(seconds * RATE)
    out = np.empty(n)
    loss = 0.5 ** (1 / (hertz * 1.6 * (220 / hertz) ** 0.35))
    done = 0
    while done < n:
        take = min(size, n - done)
        out[done:done + take] = line[:take]
        line = loss * (0.5 * line + 0.5 * np.roll(line, 1))
        done += take
    return out * np.minimum((n - np.arange(n)) / (0.1 * RATE), 1)


def song(rng, beat, bars, melody):
    total = beat * 4 * len(bars) + 3.5
    out = np.zeros(int(total * RATE))
    note = lambda n: 440 * 2 ** ((n - 69) / 12)
    for b, chord in enumerate(bars):
        for i, k in enumerate((0, 2, 1, 3, 2, 1, 3, 2)):
            add(out, pluck(rng, note(chord[k]), 2.4, 0.35), (b * 4 + i * 0.5) * beat + rng.uniform(0, 0.012), 0.55 - 0.05 * (i % 2))
        add(out, pluck(rng, note(chord[0] - 12), 3.2, 0.2), b * 4 * beat, 0.8)
    for at, pitch, gain in melody:
        add(out, pluck(rng, note(pitch), 2.8, 0.7), at * beat + rng.uniform(0, 0.01), gain)
    room = np.zeros(len(out))
    for wait, gain in ((0.043, 0.25), (0.071, 0.2), (0.113, 0.15), (0.167, 0.1)):
        add(room, out[:-int(wait * RATE)], wait, gain)
    return out + filtered(room, 100, 2500)


G, D, EM, C = (55, 59, 62, 67), (50, 57, 62, 66), (52, 59, 64, 67), (48, 55, 64, 67)


@sound(text="Llegada al refugio")
def music_arrival(rng):
    return song(rng, 0.62, [G, D, EM, C, G, D, C, G],
                [(0, 79, .7), (3, 78, .5), (4, 74, .7), (7, 76, .5), (8, 79, .7), (11, 78, .5), (12, 76, .8), (16, 74, .7),
                 (18, 76, .5), (19, 78, .5), (20, 81, .7), (23, 78, .5), (24, 79, .7), (26, 76, .6), (28, 79, .9)])


@sound(text="Contrato cobrado")
def music_paid(rng):
    return song(rng, 0.42, [C, D, G, G], [(0, 76, .7), (1, 79, .6), (2, 83, .7), (4, 81, .7), (5, 78, .6), (6, 74, .6), (8, 79, .9), (10, 83, .6), (12, 86, .7)])


# ---------- Escritura ----------

def write_wav(path, wave, loop):
    data = (np.clip(wave, -1, 1) * 32767).round().astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, RATE, RATE * 2, 2, 16)
    if loop:
        # Godot lee aquí dónde se repite.
        body = struct.pack("<9I", 0, 0, 1000000000 // RATE, 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, len(wave) - 1, 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(body)) + body
    chunks += b"data" + struct.pack("<I", len(data)) + data
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"RIFF" + struct.pack("<I", len(chunks) + 4) + b"WAVE" + chunks)


def finish(wave, loop):
    wave = np.asarray(wave, dtype=float)
    wave = wave - wave.mean()
    if loop:
        wave = norm(wave) * 10 ** (LOOP_RMS_DB / 20)
        # Los picos sueltos se redondean para que no saturen.
        return np.tanh(wave / 0.8) * 0.8
    fade = int(0.02 * RATE)
    wave[-fade:] *= np.linspace(1, 0, fade)
    # Sin silencio al principio: tiene que responder al instante.
    start = int(np.argmax(np.abs(wave) > np.abs(wave).max() * 0.02))
    wave = wave[start:]
    return wave / np.abs(wave).max() * 10 ** (SHOT_PEAK_DB / 20)


def main():
    rows = []
    for name, (function, loop, variants, text) in SOUNDS.items():
        for i in range(variants):
            rng = np.random.default_rng(zlib.crc32(f"{name}{i}".encode()))
            wave = finish(function(rng), loop)
            file = f"{name}_{i + 1:02d}" if variants > 1 else name
            path = OUT / name.split("_")[0] / f"{file}.wav"
            write_wav(path, wave, loop)
            spectrum = np.abs(np.fft.rfft(wave)) ** 2
            center = (spectrum * np.fft.rfftfreq(len(wave), 1 / RATE)).sum() / spectrum.sum()
            seam = abs(wave[0] - wave[-1]) / (np.abs(np.diff(wave)).max() + 1e-9) if loop else 0
            print(f"{file:28s} {len(wave) / RATE:6.2f} s  pico {np.abs(wave).max():.2f}  rms {20 * math.log10(np.sqrt(np.mean(wave ** 2))):6.1f} dB"
                  f"  centro {center:6.0f} Hz" + (f"  unión {seam:.2f}" if loop else ""))
        files = f"{name}_01 a {name}_{variants:02d}" if variants > 1 else name
        rows.append(f"| `{files}` | {text} |")
    (ROOT / "docs" / "audio-credits.md").write_text(
        "# Créditos de audio\n\n"
        "Todos los sonidos se generan con `tools/audio/build_sounds.py`, a partir de fórmulas escritas para este juego. "
        "No hay grabaciones ni material de otras personas, así que no hay licencias que citar.\n\n"
        "Esta tabla la escribe el mismo programa. **Si añades un sonido de otra procedencia, anota aquí** su nombre, autor, "
        "dirección, licencia y fecha en una sección aparte.\n\n"
        "| Archivo | Qué es |\n|---|---|\n" + "\n".join(rows) + "\n", encoding="utf8", newline="\n")


if __name__ == "__main__":
    main()
