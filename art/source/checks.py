"""Comprueba lo que no se ve bien en una imagen: manos en su agarre, pies que no patinan,
ruedas que no tocan la carrocería y puntos de contacto de cada herramienta.

  blender --background --factory-startup --python art/source/checks.py
"""
import math
import pathlib
import sys

from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import clips  # noqa: E402
import vehicle_model as car  # noqa: E402
from meshkit import X, Z  # noqa: E402
from tools_model import GRIPS  # noqa: E402

LIMIT_M = 0.03
bad = 0


def fail(text):
    global bad
    bad += 1
    print("FALLO", text)


for clip in clips.CHARACTER:
    worst, low, tips = {}, 0.0, []
    for i in range(clip.frames + 1):
        time = i / clips.FPS
        matrices, errors = clip.at(time)
        for limb, value in errors.items():
            if value > worst.get(limb, (0, 0))[0]:
                worst[limb] = (value, time)
        if clip.tool:
            tips.append((matrices["Tool"] @ Vector(GRIPS[clip.tool]["TIP"]), time))
    for limb, (value, time) in worst.items():
        if value > LIMIT_M:
            fail(f"{clip.name}: a {limb} le faltan {value * 1000:.0f} mm en {time:.3f} s")
    if clip.loop:
        first, last = clip.at(0)[0], clip.at(clip.length)[0]
        jump = max((first[b].translation - last[b].translation).length for b in first)
        if jump > 0.002:
            fail(f"{clip.name}: el bucle salta {jump * 1000:.0f} mm")
    if tips:
        point, time = min(tips, key=lambda item: item[0].z)
        print(f"{clip.name}: punto más bajo a {math.hypot(point.x, point.y):.2f} m, altura {point.z:.2f} m, en {time:.3f} s")

enter, idle = clips.BY_NAME["vehicle_enter"].at(1.4)[0], clips.BY_NAME["drive_idle"].at(0)[0]
gap = max((enter[b].translation - idle[b].translation).length for b in enter)
print(f"vehicle_enter acaba a {gap * 1000:.1f} mm de drive_idle")
if gap > 0.002:
    fail("subir no enlaza con conducir")


def tree(kit, matrix=None):
    matrix = matrix or Matrix()
    return BVHTree.FromPolygons([matrix @ v for v in kit.verts], kit.faces)


# La rueda, en todo su recorrido y con la dirección a tope, contra todo menos sus propios ejes.
body = car._body()
solid = [i for i, m in enumerate(body.mats) if m != "SteelDark"]
hull = BVHTree.FromPolygons(body.verts, [body.faces[i] for i in solid])
wheel = car._wheel()
for name, anchor in car.ANCHORS.items():
    angles = (-car.STEER_DEGREES, 0, car.STEER_DEGREES) if name.startswith("Front") else (0,)
    for degrees in angles:
        for travel in (0.0, 0.5, 1.0):
            place = Matrix.Translation(Vector(anchor) + Z * car.TRAVEL * (travel - 1)) @ Matrix.Rotation(math.radians(degrees), 4, "Z")
            hits = hull.overlap(tree(wheel, place))
            if hits:
                spots = {body.mats[solid[a]] for a, _ in hits}
                where = [tuple(round(c, 2) for c in body.verts[body.faces[solid[a]][0]]) for a, _ in hits[:3]]
                fail(f"rueda {name} toca {spots} con giro {degrees} y compresión {travel}: {where}")
print("Comprobaciones con fallos:", bad)
sys.exit(1 if bad else 0)
