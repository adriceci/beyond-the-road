"""Todas las animaciones, con la duración que tiene hoy cada acción en el juego."""
import math

from mathutils import Euler, Matrix, Quaternion, Vector

import vehicle_model as car
from meshkit import X, Y, Z
from rigging import BASE, merge, sample, solve
from tools_model import CHAIN_LINKS

FPS = 40  # 0,375 s, 0,4 s y 0,5 s caen en fotogramas enteros


class Clip:
    def __init__(self, name, length, pose, loop=False, tool=None, base=None, root=None, prop=None, marks=()):
        self.name, self.length, self.loop, self.tool = name, length, loop, tool
        self.root, self.prop, self.marks = root, prop, marks
        self.base = merge(BASE, base or {}, {"grip": 1} if tool else {})
        self.pose = pose if callable(pose) else lambda t: sample(pose, t, loop, self.base)
        self.frames = round(length * FPS)

    def at(self, time):
        return solve(merge(self.base, self.pose(time)), self.tool)

    def export_name(self):
        return self.name + ("-loop" if self.loop else "")


def smooth(a, b, x):
    u = min(max((x - a) / (b - a), 0), 1)
    return u * u * (3 - 2 * u)


# --- Desplazamiento ---------------------------------------------------------

def gait(length, step, stance, lift, width, extra, toe_off=38, heel=-16, shift=0.0):
    """Paso cíclico. En apoyo, el pie retrocede justo a la velocidad del personaje."""
    speed = 2 * step / length

    def foot(phase):
        f = phase % 1.0
        front = speed * stance * length / 2 + shift
        back = front - speed * stance * length
        if f < stance:
            s = f / stance
            pitch = heel * (1 - smooth(0, 0.18, s)) + toe_off * smooth(0.55, 1.0, s)
            return front - speed * f * length, 0.0, pitch
        u = (f - stance) / (1 - stance)
        y = back + (front - back) * (u * u * (3 - 2 * u))
        pitch = toe_off + (heel - toe_off) * smooth(0.15, 0.9, u) + 14 * math.sin(math.pi * min(u * 2, 1))
        return y, lift * math.sin(math.pi * u) ** 1.3, pitch

    def pose(t):
        p = t / length
        out = extra(p)
        for side, phase, s in (("R", p, 1), ("L", p + 0.5, -1)):
            y, z, pitch = foot(phase)
            out["foot_" + side] = (s * width, y, z, pitch, -s * 4)
        return out

    pose.speed = speed
    return pose


# Brazo en reposo: cuelga un poco separado, con el codo suelto.
HANG = (-3, 9, 14)


def _walk(p):
    c, s2 = math.cos(math.tau * p), math.cos(2 * math.tau * p)
    return {"hips": (0.018 * math.sin(math.tau * p), 0, -0.035 - 0.014 * s2), "hips_r": (2, 0, 7 * c),
            "torso": (3, 0, -13 * c), "look": (0, 0, 0),
            "arm_R": (-1 - 23 * c, 9, 20 - 11 * c), "arm_L": (-1 + 23 * c, 9, 20 + 11 * c)}


def _run(p):
    c = math.cos(math.tau * p)
    return {"hips": (0.012 * math.sin(math.tau * p), 0.02, -0.075 - 0.032 * math.cos(2 * math.tau * (p - 0.16))),
            "hips_r": (7, 0, 9 * c), "torso": (9, 0, -22 * c), "look": (3, 0, 0),
            "arm_R": (-8 - 36 * c, 12, 62 - 22 * c), "arm_L": (-8 + 36 * c, 12, 62 + 22 * c),
            "curl_L": 0.8, "curl_R": 0.8}


# El extremo del tronco queda 0,5 m delante y 0,35 m a la derecha (LogCarrier).
DRAG = {"hips": (0.10, -0.07, -0.30), "hips_r": (28, 0, -6), "torso": (30, 3, -10), "look": (14, 0, 0),
        "hand_L": (0.24, 0.50, 0.42), "hand_R": (0.46, 0.50, 0.42), "thumb_L": (0.2, 1, 0.1), "thumb_R": (-0.2, 1, 0.1),
        "curl_L": 0.75, "curl_R": 0.75, "elbow_L": (-0.8, -0.3, 0.2), "elbow_R": (0.8, -0.4, 0.2),
        "foot_L": (-0.14, 0.12, 0, 0, 8), "foot_R": (0.16, -0.20, 0, 12, -10)}


def _drag(p):
    c = math.cos(math.tau * p)
    out = dict(DRAG)
    out["hips"] = (0.10 + 0.015 * math.sin(math.tau * p), -0.08, -0.29 - 0.010 * math.cos(2 * math.tau * p))
    out["hips_r"] = (28, 0, -8 + 4 * c)
    out["torso"] = (30, 3, -10 - 4 * c)
    return out


# El centro del tronco queda a 0,3 m (el radio del personaje) más el suyo.
PUSH_SPEED = 1.5
PUSH_LOG = (Vector((0, 0.55, 0.25)), 0.25)


def _push(p):
    """Las manos se alternan: suben con la corteza y vuelven por el aire."""
    c = math.cos(math.tau * p)
    out = {"hips": (0.012 * math.sin(math.tau * p), -0.20, -0.29 - 0.010 * math.cos(2 * math.tau * p)), "hips_r": (30, 0, 4 * c),
           "torso": (32, 0, -5 * c), "look": (-8, 0, 0), "curl_L": 0.12, "curl_R": 0.12,
           "thumb_L": (1, 0.1, 0.2), "thumb_R": (-1, 0.1, 0.2), "elbow_L": (-0.9, -0.4, 0.2), "elbow_R": (0.9, -0.4, 0.2)}
    centre, radius = PUSH_LOG
    for side, s, phase in (("R", 1, 0.0), ("L", -1, 0.5)):
        f = (2 * p + phase) % 1.0
        touching = 0.45
        if f < touching:
            angle, off = 32 + 56 * f / touching, 0.02
        else:
            u = (f - touching) / (1 - touching)
            angle, off = 88 - 56 * (u * u * (3 - 2 * u)), 0.02 + 0.09 * math.sin(math.pi * u)
        a = math.radians(angle)
        out["hand_" + side] = (0.19 * s, centre.y - (radius + off) * math.cos(a), centre.z + (radius + off) * math.sin(a))
    return out


# Salto: la altura la pone el juego. Aquí solo cambia la postura, con los pies en el origen
# del personaje cuando está de pie.
JUMP_UP = [
    (0.0, {"hips": (0, 0.02, -0.10), "torso": (12, 0, 0), "arm_L": (-32, 12, 18), "arm_R": (-32, 12, 18),
           "foot_L": (-0.12, 0.02, 0, 20, 5), "foot_R": (0.12, -0.04, 0, 20, -5)}),
    (0.10, {"hips": (0, 0.03, 0.04), "torso": (4, 0, 0), "look": (-6, 0, 0), "arm_L": (30, 16, 34), "arm_R": (30, 16, 34),
            "foot_L": (-0.11, -0.05, 0.04, 48, 5), "foot_R": (0.11, -0.12, 0.05, 52, -5)}),
    (0.475, {"hips": (0, 0, 0.0), "torso": (10, 0, 0), "look": (6, 0, 0), "arm_L": (34, 34, 28), "arm_R": (34, 34, 28),
             "foot_L": (-0.13, 0.16, 0.26, 8, 6), "foot_R": (0.13, -0.10, 0.20, 30, -6)}),
]


def jump_fall(t):
    s = math.sin(math.tau * t / 0.5)
    return {"hips": (0, 0, 0.0), "torso": (10, 0, 0), "look": (12, 0, 0), "arm_L": (14 + 4 * s, 48, 24), "arm_R": (14 - 4 * s, 48, 24),
            "foot_L": (-0.14, 0.08, 0.06, 12, 6), "foot_R": (0.14, -0.04, 0.05, 14, -6)}


JUMP_LAND = [
    (0.0, jump_fall(0)),
    (0.10, {"hips": (0, -0.05, -0.22), "torso": (22, 0, 0), "look": (0, 0, 0), "arm_L": (12, 24, 30), "arm_R": (12, 24, 30),
            "foot_L": (-0.13, 0.05, 0, 0, 6), "foot_R": (0.13, -0.04, 0, 0, -6)}),
    (0.35, {**{k: BASE[k] for k in ("hips", "torso", "look", "foot_L", "foot_R")}, "arm_L": HANG, "arm_R": HANG}),
]


def _idle(t):
    s = math.sin(math.tau * t / 4)
    return {"hips": (0.012 * math.sin(math.tau * t / 4 + 1), 0, -0.006 - 0.003 * s), "torso": (1.5 - 1.2 * s, 0, 0),
            "look": (1, 0, 9 * math.sin(math.tau * t / 4)), "arm_L": (HANG[0], HANG[1], HANG[2] - 1.5 * s),
            "arm_R": (HANG[0], HANG[1], HANG[2] - 1.5 * s)}


# --- Herramientas -------------------------------------------------------------

def along(point, direction):
    return {"tool": point, "aim": tuple(Vector(point) + Vector(direction))}


HOLD = {
    "shovel": along((0.30, -0.05, 0.92), (-0.46, 0.78, 0.16)),
    "tamper": along((0, 0.33, 1.20), (0, 0.45, -0.9)),
    "rake": along((0.28, 0.02, 0.86), (-0.30, 0.66, 0.60)),
    "chainsaw": along((0.27, 0.02, 0.95), (-0.32, 0.9, -0.10)),
    "pickaxe": along((0.17, 0.34, 1.08), (0.58, 0.34, 0.52)),
}
WORK = {"foot_L": (-0.15, 0.24, 0, 0, 8), "foot_R": (0.18, -0.20, 0, 0, -22), "hips": (0.01, 0, -0.07),
        "elbow_L": (-0.8, -0.3, -0.7), "elbow_R": (0.7, -0.9, -0.2)}
CUT_DIR = Vector((-0.86, 0.51, 0)).normalized()


def hold(tool):
    def pose(t):
        s = math.sin(math.tau * t / 3)
        out = dict(HOLD[tool])
        out["torso"] = (2 - 1.0 * s, 0, 0)
        for key in ("tool", "aim"):
            x, y, z = out[key]
            out[key] = (x, y, z + 0.004 * s)
        return out
    return pose


def hold_stone(t):
    """Una piedra pequeña contra el pecho (Player.STONE_PLACE)."""
    s = 0.004 * math.sin(math.tau * t / 3)
    return {"hand_L": (-0.17, 0.45, 0.93 + s), "hand_R": (0.17, 0.45, 0.93 + s), "thumb_L": (0.1, 0.5, 0.9), "thumb_R": (-0.1, 0.5, 0.9),
            "curl_L": 0.3, "curl_R": 0.3, "elbow_L": (-0.7, -0.6, -0.6), "elbow_R": (0.7, -0.6, -0.6), "torso": (-5, 0, 0), "look": (8, 0, 0)}


def _load(t=0.0):
    return merge(along((0.27, 0.04, 0.84), (-0.24, 1.18, -0.06)), {"torso": (14, 0, -8), "hips": (0, 0.02, -0.08), "look": (16, 0, 0)})


SHOVEL_DIG = [
    (0.0, _load()),
    (0.10, merge(along((0.29, -0.14, 0.98), (-0.27, 0.98, -0.66)), {"torso": (10, 0, -14), "hips": (0, -0.05, -0.06), "look": (22, 0, 0)})),
    (0.24, merge(along((0.21, 0.24, 0.83), (-0.20, 0.92, -0.88)), {"torso": (28, 0, 4), "hips": (0, 0.08, -0.13), "look": (32, 0, 0)})),
    (0.36, merge(along((0.24, 0.14, 0.68), (-0.22, 1.05, -0.62)), {"torso": (34, 0, 2), "hips": (0, 0.04, -0.19), "look": (30, 0, 0)})),
    (0.50, _load()),
]
SHOVEL_DEPOSIT = [
    (0.0, merge(_load(), {"roll": 0})),
    (0.10, merge(along((0.30, -0.08, 0.92), (-0.24, 1.18, -0.02)), {"roll": 0, "torso": (8, 0, -16), "hips": (0, -0.04, -0.06), "look": (18, 0, 0)})),
    (0.23, merge(along((0.17, 0.30, 0.90), (-0.18, 1.2, -0.12)), {"roll": -115, "torso": (22, 0, 8), "hips": (0, 0.09, -0.09), "look": (24, 0, 0)})),
    (0.29, merge(along((0.17, 0.27, 0.93), (-0.18, 1.2, -0.16)), {"roll": -125, "torso": (20, 0, 6), "hips": (0, 0.08, -0.09), "look": (24, 0, 0)})),
    (0.40, merge(_load(), {"roll": 0})),
]
_steep = along((0.11, 0.42, 1.10), (-0.11, 0.42, -1.26))
_pried = along((0.12, 0.14, 0.86), (-0.12, 0.72, -1.10))
SHOVEL_STUMP = [
    (0.0, merge(_steep, {"torso": (14, 0, 0), "hips": (-0.05, 0.10, -0.05), "look": (30, 0, 0), "foot_R": (0.12, 0.58, 0.20, 0, -4)})),
    (0.18, merge(along((0.11, 0.44, 1.02), (-0.11, 0.42, -1.26)), {"torso": (20, 0, 0), "hips": (-0.03, 0.18, -0.08), "look": (32, 0, 0), "foot_R": (0.12, 0.59, 0.12, 0, -4)})),
    (0.42, merge(_pried, {"torso": (16, 0, -6), "hips": (0.02, -0.06, -0.16), "look": (30, 0, 0), "foot_R": (0.18, -0.16, 0, 0, -20)})),
    (0.58, merge(along((0.11, 0.26, 0.96), (-0.11, 0.62, -1.15)), {"torso": (18, 0, 0), "hips": (0.02, 0.0, -0.13), "look": (30, 0, 0), "foot_R": (0.18, -0.16, 0, 0, -20)})),
    (0.76, merge(_pried, {"torso": (18, 0, -6), "hips": (0.02, -0.08, -0.18), "look": (30, 0, 0), "foot_R": (0.18, -0.16, 0, 0, -20)})),
    (1.0, merge(_steep, {"torso": (14, 0, 0), "hips": (-0.05, 0.10, -0.05), "look": (30, 0, 0), "foot_R": (0.12, 0.58, 0.20, 0, -4)})),
]
_tamp_down = merge(along((0, 0.50, 1.055), (0, 0.42, -1.07)), {"torso": (20, 0, 0), "hips": (0, 0.0, -0.13), "look": (34, 0, 0)})
_tamp_up = merge(along((0, 0.44, 1.33), (0, 0.42, -1.07)), {"torso": (6, 0, 0), "hips": (0, 0.02, -0.04), "look": (26, 0, 0)})
TAMPER = [(0.0, _tamp_down), (0.05, _tamp_down), (0.30, _tamp_up), (0.38, _tamp_up), (0.50, _tamp_down)]
RAKE = [
    (0.0, merge(along((0.22, 0.24, 0.80), (-0.20, 1.24, -0.64)), {"torso": (26, 0, 8), "hips": (0, 0.06, -0.12), "look": (28, 0, 0)})),
    (0.28, merge(along((0.29, -0.24, 0.90), (-0.27, 1.17, -0.76)), {"torso": (8, 0, -18), "hips": (0, -0.08, -0.08), "look": (30, 0, 0)})),
    (0.38, merge(along((0.27, -0.06, 0.94), (-0.24, 1.22, -0.56)), {"torso": (14, 0, -8), "hips": (0, -0.02, -0.08), "look": (28, 0, 0)})),
    (0.50, merge(along((0.22, 0.24, 0.80), (-0.20, 1.24, -0.64)), {"torso": (26, 0, 8), "hips": (0, 0.06, -0.12), "look": (28, 0, 0)})),
]


def saw_tree(height, body):
    """El avance del corte, de 0 a 1, es la posición en la animación."""
    def key(y):
        middle = Vector((-0.14, y, height))
        x, back, z = body["hips"]
        return merge(along(tuple(middle - CUT_DIR * 0.62), CUT_DIR), {"roll": -90}, body, {"hips": (x, back + (y - 0.62) * 0.8, z)})
    return [(0.0, key(0.62)), (3.0, key(0.92))]


_low = {"hips": (0.18, 0.0, -0.46), "hips_r": (30, 0, -8), "torso": (42, 0, 0), "look": (18, 0, 6), "foot_L": (0.02, 0.34, 0, 0, 8),
        "foot_R": (0.32, -0.28, 0, 42, -14), "knee_L": (-0.4, 1, 0), "knee_R": (0.3, 1, -0.3), "elbow_L": (-0.8, -0.1, 0.4), "elbow_R": (0.9, -0.5, 0.4)}
_high = {"hips": (0.12, 0.03, -0.05), "foot_L": (-0.02, 0.24, 0, 0, 8), "foot_R": (0.30, -0.20, 0, 0, -22), "torso": (10, 0, 4), "look": (4, 0, 8), "elbow_L": (-0.7, -0.2, -0.9), "elbow_R": (0.8, -0.6, -0.5)}


def _saw_log(z):
    return merge(along((0.17, 0.26, z + 0.22), (-0.15, 0.80, -0.24)),
                 {"hips": (0.03, -0.06, -0.28 - (0.40 - z) * 0.45), "hips_r": (26, 0, 0), "torso": (36, 0, -4), "look": (30, 0, 0)})


_hit = merge(along((0.07, 0.60, 0.88), (-0.03, 0.95, -0.28)), {"torso": (30, 0, 6), "hips": (0, 0.05, -0.14), "look": (26, 0, 0)})
# Pesa: se queda clavado un momento, sube despacio, se para arriba y cae de golpe.
PICKAXE = [
    (0.0, _hit),
    (0.10, merge(_hit, {"torso": (33, 0, 6), "hips": (0, 0.05, -0.17)})),
    (0.30, merge(along((0.12, 0.42, 1.00), (0.02, 0.80, 0.30)), {"torso": (20, 0, -2), "hips": (0, -0.02, -0.14), "look": (24, 0, 0)})),
    (0.55, merge(along((0.13, 0.32, 1.40), (0.01, 0.28, 1.0)), {"torso": (2, 0, -8), "hips": (0, -0.03, -0.06), "look": (16, 0, 0)})),
    (0.775, merge(along((0.08, 0.19, 1.74), (-0.02, -0.55, 0.85)), {"torso": (-13, 0, -4), "hips": (0, 0.03, -0.02), "look": (8, 0, 0)})),
    (0.85, merge(along((0.08, 0.17, 1.75), (-0.02, -0.66, 0.75)), {"torso": (-15, 0, -4), "hips": (0, 0.04, -0.02), "look": (8, 0, 0)})),
    (0.925, merge(along((0.08, 0.42, 1.56), (-0.02, 0.62, 0.78)), {"torso": (4, 0, 2), "hips": (0, 0.05, -0.06), "look": (16, 0, 0)})),
    (1.0, _hit),
]
SWAP = [
    (0.0, {"hand_R": (0.30, 0.10, 0.95), "elbow_R": (0.6, -0.9, -0.3), "thumb_R": (-0.25, 1, 0.1), "torso": (2, 0, 0), "carry": 1, **along((0.3, 0.1, 0.95), (-0.4, 0.8, 0.3))}),
    (0.20, {"hand_R": (0.40, 0.02, 1.36), "elbow_R": (0.6, -0.9, -0.5), "thumb_R": (-0.6, 0.7, 0.5), "torso": (4, 0, 14), "look": (6, 0, -16),
            "curl_R": 1, "carry": 1, **along((0.40, 0.02, 1.36), (-0.25, 0.25, 1.0))}),
    (0.40, {"hand_R": (0.30, 0.02, 0.94), "elbow_R": (0.6, -0.9, -0.3), "thumb_R": (-0.25, 1, 0.1), "torso": (2, 0, 0), "curl_R": 1, "carry": 1, **along((0.3, 0.02, 0.94), (-0.46, 0.78, 0.16))}),
]

# --- Carga y tablón -----------------------------------------------------------

def _both(y, z, half=0.17):
    return {"hand_L": (-half, y, z), "hand_R": (half, y, z)}


_belly = merge(_both(0.33, 0.98), {"torso": (-2, 0, 0), "hips": (0, 0, -0.05), "curl_L": 0.6, "curl_R": 0.6, "thumb_L": (0.3, 0.6, 0.9), "thumb_R": (-0.3, 0.6, 0.9)})
_over = merge(_both(0.74, 1.27), {"torso": (24, 0, 0), "hips": (0, 0.06, -0.03), "look": (24, 0, 0), "curl_L": 0.6, "curl_R": 0.6, "thumb_L": (0.3, 0.6, 0.9), "thumb_R": (-0.3, 0.6, 0.9)})
_open = merge(_over, _both(0.68, 1.33, 0.24), {"curl_L": 0.1, "curl_R": 0.1})
_rest = {k: BASE[k] for k in ("hand_L", "hand_R", "thumb_L", "thumb_R", "curl_L", "curl_R", "elbow_L", "elbow_R", "foot_L", "foot_R", "torso", "hips", "hips_r", "look")}
CARGO_LOAD = [(0.0, _belly), (0.20, merge(_belly, _both(0.40, 1.28), {"torso": (2, 0, 0)})), (0.42, _over), (0.54, _open), (0.80, _rest)]
CARGO_UNLOAD = [(0.0, _rest), (0.24, _open), (0.36, _over), (0.58, merge(_belly, _both(0.40, 1.28))), (0.80, _belly)]
GATE_OPEN = 95.0


def gate_angle(t):
    return GATE_OPEN * (smooth(0.25, 0.48, t) - smooth(1.0, 1.25, t))


def _gate_edge(t):
    """Borde del portón visto desde TailgateMark."""
    a = math.radians(gate_angle(t))
    hinge = Vector(car.TAILGATE_HINGE) - Vector((0, -2.12, car.GROUND))
    return (0.10, hinge.y - 0.02 - 0.32 * math.sin(a), hinge.z + 0.02 + 0.32 * math.cos(a))


def cargo_dump(t):
    away = {"hand_R": (0.32, 0.20, 1.0), "torso": (4, 0, -8), "hips": (0, -0.05, -0.04), "look": (30, 0, 0)}
    keys = [(0.0, _rest), (0.22, {"torso": (16, 0, 0), "look": (28, 0, 0)}), (0.45, {"torso": (18, 0, 0), "hips": (0, -0.03, -0.08), "look": (34, 0, 0)}),
            (0.62, away), (0.85, away), (1.0, {"torso": (24, 0, 0), "hips": (0, 0.0, -0.10), "look": (32, 0, 0)}), (1.2, {"torso": (14, 0, 0), "look": (20, 0, 0)}), (1.4, _rest)]
    pose = sample(keys, t, base=BASE)
    touch = smooth(0.0, 0.2, t) - smooth(0.42, 0.6, t) + smooth(0.8, 0.98, t) - smooth(1.22, 1.4, t)
    free = Vector(away["hand_R"]) if 0.42 < t < 1.0 else Vector(BASE["hand_R"])
    pose["hand_R"] = tuple(free.lerp(Vector(_gate_edge(t)), touch))
    pose["thumb_R"] = (-1, 0.15, 0.1)
    pose["curl_R"] = (0.35 + 0.4 * touch,)
    return pose


def board_read(t):
    line = (t % 1.0)
    return {"hand_R": (0.12 + 0.12 * math.sin(math.tau * t / 2), 0.50, 1.36 - 0.05 * math.sin(math.pi * t)), "thumb_R": (-0.6, 0.1, 1), "curl_R": 0.15,
            "elbow_R": (0.7, -0.4, -0.8), "torso": (7, 0, 5), "look": (6 + 3 * math.sin(math.pi * t), 0, -7 * math.sin(math.tau * t / 2)), "hips": (0, 0.02, -0.03)}


FOLDER = Vector((-0.03, 0.40, 1.14))


def portfolio_read(t):
    """El portafolios abierto sobre la mano izquierda; la derecha pasa una hoja."""
    turn = smooth(1.2, 1.5, t) - smooth(2.1, 2.5, t)
    sweep = smooth(1.5, 2.1, t)
    page = FOLDER + Vector((0.17 - 0.24 * sweep, -0.04, 0.03 + 0.10 * math.sin(math.pi * sweep)))
    rest = FOLDER + Vector((0.21, -0.07, -0.01))
    return {"hand_L": tuple(FOLDER + Vector((-0.17, -0.06, -0.03))), "hand_R": tuple(rest.lerp(page, turn)),
            "thumb_L": (-0.5, 0.5, 0.8), "thumb_R": (0.3 - 0.8 * turn, 0.5, 0.8), "curl_L": 0.5, "curl_R": 0.5 - 0.2 * turn,
            "elbow_L": (-0.6, -0.5, -0.8), "elbow_R": (0.6, -0.5, -0.8), "torso": (3, 0, 0),
            "look": (24 + 2 * math.sin(math.tau * t / 3), 0, 5 * math.sin(math.tau * t / 3)), "hips": (0, 0, -0.01)}


# --- Dentro del vehículo --------------------------------------------------------

_rim_up = car.WHEEL_AXIS.cross(X)


def on_rim(degrees):
    a = math.radians(degrees)
    out = X * math.cos(a) + _rim_up * math.sin(a)
    return tuple(car.WHEEL_CENTER + out * car.WHEEL_RIM), _rim_up * math.cos(a) - X * math.sin(a)


def driving(steer=0.0, breath=0.0):
    """Postura al volante, en ejes del vehículo. steer: grados del volante, positivo a la izquierda."""
    right, up_r = on_rim(steer)
    left, down_l = on_rim(180 + steer)
    return merge({
        "hips": (car.SEAT.x, car.SEAT.y, 0.255 - 0.95), "hips_r": (-20, 0, 0), "torso": (14 + breath, 0, 0), "look": (3, 0, steer * 0.12),
        "foot_L": (car.SEAT.x - 0.11, 0.42, 0.02, -28, 4), "foot_R": (car.SEAT.x + 0.05, 0.42, 0.02, -32, -4),
        "knee_L": (-0.25, 0.3, 1), "knee_R": (0.1, 0.3, 1),
        "hand_L": left, "thumb_L": -down_l, "hand_R": right, "thumb_R": up_r, "curl_L": 1, "curl_R": 1,
        "elbow_L": (-0.5, -0.1, -1), "elbow_R": (0.5, -0.1, -1)})


STEER_MAX = 90.0
SEAT_ROOT = Matrix.Translation(car.SEAT)
DOOR_ROOT = Matrix.Translation(car.DOOR_MARK) @ Matrix.Rotation(math.radians(-90), 4, "Z")
DOOR_OPEN = 70.0


def door_angle(t):
    return DOOR_OPEN * (smooth(0.22, 0.55, t) - smooth(1.02, 1.32, t))


def _on_door(t, point):
    hinge = Vector((-car.DOOR_HINGE[0], *car.DOOR_HINGE[1:]))
    return hinge + Matrix.Rotation(math.radians(-door_angle(t)), 3, "Z") @ (Vector(point) - hinge)


def enter(t):
    """En ejes del vehículo; el personaje empieza en DoorMarkLeft y acaba en DriverSeat."""
    m = car.DOOR_MARK
    place = lambda x, y, z: (x, y, z - 0.95)
    end = driving()
    floor = 0.02
    keys = [
        (0.0, {"hips": place(m.x, m.y, m.z + 0.93), "hips_r": (0, 0, -90), "torso": (0, 0, 0), "look": (0, 0, -90),
               "foot_L": (m.x + 0.03, m.y + 0.13, m.z, 0, -84), "foot_R": (m.x - 0.03, m.y - 0.13, m.z, 0, -96),
               "knee_L": (1, 0.12, 0), "knee_R": (1, -0.12, 0),
               "hand_L": (m.x + 0.06, m.y + 0.245, m.z + 0.70), "hand_R": (m.x + 0.06, m.y - 0.245, m.z + 0.70),
               "thumb_L": (1, -0.25, 0), "thumb_R": (1, 0.25, 0), "curl_L": 0.35, "curl_R": 0.35,
               "elbow_L": (-0.9, 0.3, 0), "elbow_R": (-0.9, -0.3, 0)}),
        (0.25, {"hips": place(m.x + 0.05, m.y + 0.03, m.z + 0.92), "hips_r": (0, 0, -82), "torso": (8, 0, 0), "look": (14, 0, -70),
                "foot_L": (m.x + 0.03, m.y + 0.13, m.z, 0, -84)}),
        (0.42, {"foot_L": (m.x + 0.22, m.y + 0.36, m.z, 0, -60), "foot_R": (m.x - 0.03, m.y - 0.13, m.z, 0, -90), "hand_R": (m.x + 0.1, m.y - 0.2, m.z + 0.95)}),
        (0.48, {"hand_R": (-0.74, -0.52, 0.52)}),
        (0.55, {"hips": place(-0.93, -0.26, 0.41), "hips_r": (6, 0, -62), "torso": (8, 0, 0), "look": (10, 0, -50),
                "hand_R": (-0.66, -0.20, 0.62), "elbow_L": (-0.88, -0.4, -0.2), "elbow_R": (-0.6, -0.8, -0.3), "foot_R": (-0.78, -0.02, -0.16, 10, -60)}),
        (0.72, {"hips": place(-0.80, -0.20, 0.42), "hips_r": (10, 6, -45), "torso": (22, 14, 0), "look": (14, 8, -30),
                "foot_R": (-0.32, 0.30, floor + 0.04, 0, -25), "foot_L": (m.x + 0.22, m.y + 0.36, m.z, 0, -55), "knee_R": (0.7, 1, 0.5), "knee_L": (0.6, 1, 0),
                "hand_R": on_rim(20)[0], "thumb_R": on_rim(20)[1], "curl_R": 1}),
        (0.92, {"hips": place(-0.46, -0.20, 0.31), "hips_r": (0, 6, -18), "torso": (26, 10, 0), "look": (12, 6, -8), "elbow_L": (-0.3, -0.9, 0.1), "elbow_R": (0.4, -0.7, -0.6),
                "foot_L": (-0.88, 0.10, -0.12, 20, -20), "foot_R": (car.SEAT.x + 0.05, 0.42, floor, -20, -6)}),
        (1.10, {"hips": place(car.SEAT.x, car.SEAT.y, 0.265), "hips_r": (-14, 0, 0), "torso": (16, -14, 6), "look": (6, 0, 28), "elbow_L": (-0.3, -0.7, -0.6),
                "foot_L": (-0.42, 0.40, floor + 0.05, -10, 2)}),
        (1.40, end),
    ]
    pose = sample(keys, t, base=end)
    # Mano izquierda: tirador, volante de la puerta por dentro y, al final, el volante.
    handle = _on_door(t, car.DOOR_HANDLE)
    inside = _on_door(t, (-0.56, 0.18, 0.50))
    first = Vector(keys[0][1]["hand_L"])
    lap = Vector((-0.55, 0.12, 0.45))
    if t < 0.5:
        hand = first.lerp(handle, smooth(0.0, 0.22, t)).lerp(Vector((-1.02, 0.0, 0.42)), smooth(0.36, 0.5, t))
    elif t < 1.0:
        hand = Vector((-1.02, 0.0, 0.42)).lerp(Vector((-0.80, 0.16, 0.50)), smooth(0.5, 1.0, t))
    else:
        follow = smooth(1.0, 1.16, t) * (1 - smooth(1.28, 1.40, t))
        rest = Vector((-0.80, 0.16, 0.50)).lerp(Vector(end["hand_L"]), smooth(1.16, 1.4, t))
        hand = rest.lerp(inside, follow)
    pose["hand_L"] = tuple(hand)
    pose["curl_L"] = (0.35 + 0.65 * max(smooth(0.1, 0.22, t) - smooth(0.36, 0.5, t), smooth(1.0, 1.4, t)),)
    return pose


def _pedal(which):
    def pose(t):
        u = smooth(0, 0.3, t)
        out = driving()
        x = car.SEAT.x + (0.05 if which == "throttle" else -0.04)
        lift = 0.05 * math.sin(math.pi * u) if which == "brake" else 0.0
        out["foot_R"] = (car.SEAT.x + 0.05 + (x - car.SEAT.x - 0.05) * u, 0.42 + 0.03 * u, 0.02 + lift, -32 + (16 if which == "throttle" else 22) * u, -4)
        if which == "brake":
            out["torso"], out["look"] = (14 + 4 * u, 0, 0), (3 + 2 * u, 0, 0)
        return out
    return pose


def _reverse(t):
    u = smooth(0, 0.5, t)
    out = driving()
    out["torso"], out["look"] = (14, 4 * u, -38 * u), (3, 0, -128 * u)
    out["hand_R"] = tuple(Vector(out["hand_R"]).lerp(Vector((0.18, -0.24, 0.72)), u) + Z * 0.10 * math.sin(math.pi * u))
    out["thumb_R"] = tuple(Vector(out["thumb_R"]).lerp(Vector((-0.2, -0.3, 1)), u))
    left, down = on_rim(180 - 60 * u)
    out["hand_L"], out["thumb_L"], out["curl_R"] = left, tuple(-down), (1 - 0.6 * u,)
    return out


walk_pose = gait(0.825, 0.9075, 0.55, 0.085, 0.085, _walk, shift=-0.03)
run_pose = gait(0.675, 1.51875, 0.34, 0.20, 0.065, _run, toe_off=48, heel=-8, shift=-0.05)
drag_pose = gait(1.25, 0.75625, 0.62, 0.07, 0.12, _drag, toe_off=30, heel=-8, shift=-0.12)

push_pose = gait(0.8, PUSH_SPEED * 0.4, 0.60, 0.06, 0.11, _push, toe_off=34, heel=-4, shift=-0.24)

CHARACTER = [
    Clip("idle", 4.0, _idle, True),
    Clip("walk", 0.825, walk_pose, True, marks=((0.0, "paso derecho"), (0.4125, "paso izquierdo"))),
    Clip("run", 0.675, run_pose, True, marks=((0.0, "paso derecho"), (0.3375, "paso izquierdo"))),
    Clip("jump_rise", 0.475, JUMP_UP, prop="air", marks=((0.0, "despega"), (0.475, "punto más alto"))),
    Clip("jump_fall", 0.5, jump_fall, True, prop="air"),
    Clip("jump_land", 0.35, JUMP_LAND, marks=((0.0, "toca el suelo"),)),
    *[Clip("hold_" + tool, 3.0, hold(tool), True, tool) for tool in HOLD],
    Clip("hold_stone", 3.0, hold_stone, True, prop="stone"),
    Clip("tool_swap", 0.4, SWAP, marks=((0.2, "cambiar el modelo"),)),
    Clip("shovel_dig", 0.5, SHOVEL_DIG, True, "shovel", WORK, marks=((0.24, "clava"), (0.5, "el suelo cambia"))),
    Clip("shovel_deposit", 0.4, SHOVEL_DEPOSIT, True, "shovel", WORK, marks=((0.26, "cae el material"), (0.4, "el suelo cambia"))),
    Clip("shovel_stump", 1.0, SHOVEL_STUMP, True, "shovel", WORK, prop="stump", marks=((0.18, "clava"), (0.42, "palanca"), (0.76, "palanca"))),
    Clip("tamper_compact", 0.5, TAMPER, True, "tamper", merge(WORK, {"foot_L": (-0.17, 0.10, 0, 0, 10), "foot_R": (0.17, 0.02, 0, 0, -10)}), marks=((0.5, "golpe y el suelo cambia"),)),
    Clip("rake_level", 0.5, RAKE, True, "rake", WORK, marks=((0.0, "apoya"), (0.28, "levanta"), (0.5, "el suelo cambia"))),
    Clip("chainsaw_tree_low", 3.0, saw_tree(0.22, _low), False, "chainsaw", WORK, prop="tree"),
    Clip("chainsaw_tree_high", 3.0, saw_tree(1.30, _high), False, "chainsaw", WORK, prop="tree"),
    Clip("chainsaw_log", 1.5, [(0.0, _saw_log(0.36)), (1.5, _saw_log(0.10))], False, "chainsaw", WORK, prop="log"),
    Clip("pickaxe_break", 1.0, PICKAXE, True, "pickaxe", WORK, prop="rock", marks=((0.85, "arriba del todo"), (1.0, "golpe y la roca cambia"),)),
    Clip("drag_grab", 0.5, [(0.0, _rest), (0.32, merge(DRAG, {"hips": (0.10, -0.05, -0.37), "hand_L": (0.24, 0.52, 0.34), "hand_R": (0.46, 0.52, 0.34), "curl_L": 0.2, "curl_R": 0.2})), (0.5, DRAG)], prop="drag", marks=((0.32, "agarra"),)),
    Clip("drag_idle", 2.0, lambda t: merge(DRAG, {"torso": (30 + math.sin(math.pi * t), 3, -10)}), True, prop="drag"),
    Clip("drag_walk", 1.25, drag_pose, True, prop="drag", marks=((0.0, "paso derecho"), (0.625, "paso izquierdo"))),
    Clip("drag_release", 0.4, [(0.0, DRAG), (0.14, merge(DRAG, {"hips": (0.10, -0.05, -0.37), "hand_L": (0.22, 0.52, 0.34), "hand_R": (0.48, 0.52, 0.34), "curl_L": 0, "curl_R": 0})), (0.4, _rest)], prop="drag", marks=((0.1, "suelta"),)),
    Clip("log_push", 0.8, push_pose, True, prop="roll", marks=((0.0, "paso derecho"), (0.4, "paso izquierdo"))),
    Clip("cargo_load", 0.8, CARGO_LOAD, prop="bed_load", marks=((0.48, "el material pasa al vehículo"),)),
    Clip("cargo_unload", 0.8, CARGO_UNLOAD, prop="bed_unload", marks=((0.36, "el material pasa a la mochila"),)),
    Clip("cargo_dump", 1.4, cargo_dump, prop="gate", marks=((0.48, "cae el material"),)),
    Clip("board_read", 2.0, board_read, True, prop="board"),
    Clip("portfolio_read", 3.0, portfolio_read, True, prop="folder", marks=((1.5, "pasa la hoja"),)),
    Clip("vehicle_enter", 1.4, enter, root=DOOR_ROOT, prop="car", marks=((0.22, "abre la puerta"), (1.3, "cierra la puerta"), (1.4, "toma el control"))),
    Clip("vehicle_exit", 1.4, lambda t: enter(1.4 - t), root=DOOR_ROOT, prop="car", marks=((0.1, "abre la puerta"), (1.18, "cierra la puerta"), (1.4, "toma el control"))),
    Clip("drive_idle", 2.0, lambda t: driving(0, 0.8 * math.sin(math.pi * t)), True, root=SEAT_ROOT, prop="car"),
    Clip("drive_steer", 1.0, lambda t: driving(STEER_MAX * (1 - 2 * t)), root=SEAT_ROOT, prop="car"),
    Clip("drive_throttle", 0.3, _pedal("throttle"), root=SEAT_ROOT, prop="car"),
    Clip("drive_brake", 0.3, _pedal("brake"), root=SEAT_ROOT, prop="car"),
    Clip("drive_reverse", 0.5, _reverse, root=SEAT_ROOT, prop="car"),
]
BY_NAME = {clip.name: clip for clip in CHARACTER}


# --- Piezas del vehículo: {nodo: (canal, eje, función del tiempo)} ----------------

def _turn_door(function, side=-1):
    return lambda t: math.radians(function(t) * side)


VEHICLE = [
    ("door_left_open", 0.4, False, {"DoorLeft": ("z", lambda t: math.radians(-DOOR_OPEN * smooth(0, 0.4, t)))}),
    ("door_left_close", 0.35, False, {"DoorLeft": ("z", lambda t: math.radians(-DOOR_OPEN * (1 - smooth(0, 0.35, t))))}),
    ("door_right_open", 0.4, False, {"DoorRight": ("z", lambda t: math.radians(DOOR_OPEN * smooth(0, 0.4, t)))}),
    ("door_right_close", 0.35, False, {"DoorRight": ("z", lambda t: math.radians(DOOR_OPEN * (1 - smooth(0, 0.35, t))))}),
    ("vehicle_enter", 1.4, False, {"DoorLeft": ("z", lambda t: math.radians(-door_angle(t)))}),
    ("vehicle_exit", 1.4, False, {"DoorLeft": ("z", lambda t: math.radians(-door_angle(1.4 - t)))}),
    ("tailgate_dump", 1.4, False, {"Tailgate": ("x", lambda t: math.radians(gate_angle(t)))}),
    ("steer", 1.0, False, {"SteeringWheel": ("axis", lambda t: math.radians(STEER_MAX * (1 - 2 * t))),
                           "FrontLeft": ("z", lambda t: math.radians(car.STEER_DEGREES * (1 - 2 * t))),
                           "FrontRight": ("z", lambda t: math.radians(car.STEER_DEGREES * (1 - 2 * t)))}),
    ("wheels_roll", 1.0, True, {name + "Visual": ("x", lambda t: -math.tau * t) for name in car.ANCHORS}),
    ("suspension", 1.0, False, {name + "Visual": ("lift", lambda t: -car.TRAVEL * (1 - t)) for name in car.ANCHORS}),
]


PHYSICS_DRIVEN = {"steer", "wheels_roll", "suspension"}


def part_rotation(channel, value):
    if channel == "axis":
        return Quaternion(car.WHEEL_AXIS, value)
    return Quaternion(X if channel == "x" else Z, value)


# --- Motosierra ------------------------------------------------------------------
# En ambas vibra el cuerpo; al cortar, además, la cadena avanza dos eslabones y se repite.
CHAINSAW = [("engine_idle", 0.1, 0.0015, False), ("cutting", 0.1, 0.003, True)]
