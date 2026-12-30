"""Herramientas de mano. El mango va a lo largo de Y y el origen queda en su centro, igual que
en scenes/player/test_player.tscn, para que cada modelo encaje donde hoy hay cajas."""
import math

from mathutils import Matrix

from meshkit import X, Y, Z, MeshKit, empty

# Agarres: (punto, eje hacia el que apunta el pulgar). TIP es el punto que toca el mundo.
GRIPS = {
    "shovel": {"R": ((0, -0.53, 0), (-1, 0, 0)), "L": ((0, 0.05, 0), (0, 1, 0)), "TIP": (0, 0.90, 0)},
    "tamper": {"R": ((0.12, -0.55, 0), (-1, 0, 0)), "L": ((-0.12, -0.55, 0), (1, 0, 0)), "TIP": (0, 0.60, 0)},
    "rake": {"R": ((0, -0.62, 0), (0, 1, 0)), "L": ((0, -0.10, 0), (0, 1, 0)), "TIP": (0, 0.80, -0.11)},
    "chainsaw": {"R": ((0, -0.25, 0.03), (0, 1, 0)), "L": ((-0.02, 0.07, 0.165), (1, 0, 0)), "TIP": (0, 0.68, 0)},
    "pickaxe": {"R": ((0, 0.02, 0), (0, 1, 0)), "L": ((0, -0.36, 0), (0, 1, 0)), "TIP": (0, 0.475, -0.335)},
}


def _handle(kit, y0, y1, r=0.02):
    kit.loft([((0, y0, 0), X, Z, r * 1.15, r * 1.15), ((0, y0 + 0.12, 0), X, Z, r, r),
              ((0, y1, 0), X, Z, r * 1.1, r * 1.1)], "Wood", 8)


def _markers(root, tool):
    for key, label in (("R", "GripRight"), ("L", "GripLeft")):
        empty(label, GRIPS[tool][key][0], root)
    empty("Tip", GRIPS[tool]["TIP"], root)


def shovel():
    root = empty("Shovel")
    kit = MeshKit()
    _handle(kit, -0.44, 0.55)
    # Empuñadura en D.
    for s in (-1, 1):
        kit.rod((0, -0.43, 0), (s * 0.06, -0.53, 0), 0.012, "SteelDark", sides=6)
    kit.rod((-0.07, -0.53, 0), (0.07, -0.53, 0), 0.016, "Wood", sides=8)
    # Cuello y hoja cóncava, acabada en punta.
    kit.rod((0, 0.44, 0), (0, 0.60, -0.005), 0.027, "SteelDark", 0.022)
    rows = [(0.56, 0.115, 0.022), (0.66, 0.135, 0.030), (0.76, 0.130, 0.026), (0.84, 0.090, 0.014), (0.90, 0.012, 0.0)]
    top, thick = [], 0.008
    for y, half, dish in rows:
        top += [(-half, y, dish), (-half * 0.5, y, dish * 0.2), (0, y, -0.004),
                (half * 0.5, y, dish * 0.2), (half, y, dish)]
    low = [(x, y, z - thick) for x, y, z in top]
    n, w = len(top), 5
    faces = []
    for r in range(len(rows) - 1):
        for c in range(w - 1):
            a = r * w + c
            faces += [(a, a + 1, a + w + 1, a + w), (n + a, n + a + w, n + a + w + 1, n + a + 1)]
        for c in (0, w - 1):
            a = r * w + c
            faces.append((a, a + w, n + a + w, n + a))
    last = (len(rows) - 1) * w
    for c in range(w - 1):
        faces += [(c, c + 1, n + c + 1, n + c), (last + c, last + c + 1, n + last + c + 1, n + last + c)]
    kit.solid(top + low, faces, "Steel")
    # Resalte para apoyar el pie.
    for s in (-1, 1):
        kit.box((s * 0.075, 0.557, 0.014), (0.085, 0.018, 0.018), "SteelDark")
    kit.build("ShovelMesh", parent=root)
    # Montón que lleva la hoja: el juego ya escala este nodo según la carga.
    load = MeshKit()
    load.loft([((0, 0.70, 0.000), X, Y, 0.105, 0.125), ((0.005, 0.70, 0.045), X, Y, 0.095, 0.110),
               ((-0.01, 0.69, 0.095), X, Y, 0.055, 0.060), ((0, 0.69, 0.115), X, Y, 0.015, 0.020)], "Load", 7)
    load.build("Load", (0, 0.70, 0.0), root)
    _markers(root, "shovel")
    return root


def tamper():
    root = empty("Tamper")
    kit = MeshKit()
    _handle(kit, -0.55, 0.46, 0.022)
    kit.rod((-0.20, -0.55, 0), (0.20, -0.55, 0), 0.02, "Wood")
    kit.box((0, -0.55, 0), (0.07, 0.06, 0.06), "SteelDark", bevel=0.008)
    kit.rod((0, 0.38, 0), (0, 0.55, 0), 0.032, "SteelDark", 0.05)
    for turn in (0, math.pi / 2):
        kit.box((0, 0.525, 0), (0.18, 0.04, 0.014), "SteelDark", rot=Matrix.Rotation(turn, 3, "Y"))
    kit.box((0, 0.572, 0), (0.25, 0.055, 0.25), "Steel", bevel=0.01)
    kit.build("TamperMesh", parent=root)
    _markers(root, "tamper")
    return root


def rake():
    root = empty("Rake")
    kit = MeshKit()
    _handle(kit, -0.75, 0.72)
    kit.rod((0, 0.62, 0), (0, 0.79, 0), 0.026, "SteelDark", 0.02)
    for s in (-1, 1):
        kit.rod((0, 0.66, 0), (s * 0.20, 0.79, 0), 0.009, "SteelDark", sides=6)
    kit.box((0, 0.80, 0), (0.62, 0.03, 0.035), "Steel", bevel=0.005)
    for i in range(9):
        x = -0.29 + i * 0.0725
        kit.rod((x, 0.80, -0.01), (x, 0.795, -0.11), 0.011, "Steel", 0.004, sides=5)
    kit.build("RakeMesh", parent=root)
    _markers(root, "rake")
    return root


def chainsaw():
    root = empty("Chainsaw")
    kit = MeshKit()
    kit.prism([(-0.15, -0.08), (0.15, -0.08), (0.17, -0.02), (0.14, 0.08), (-0.02, 0.10), (-0.15, 0.06)],
              -0.075, 0.075, "ToolOrange", bevel=0.012)
    kit.box((0, 0.0, -0.085), (0.13, 0.26, 0.025), "SteelDark", bevel=0.005)
    kit.box((0.085, 0.06, -0.01), (0.03, 0.16, 0.12), "SteelDark", bevel=0.008)
    kit.rod((-0.075, -0.03, 0.0), (-0.10, -0.03, 0.0), 0.055, "SteelDark", 0.05, sides=10)
    kit.box((0.0, 0.155, -0.02), (0.07, 0.05, 0.07), "Rubber", bevel=0.01)
    # Asa trasera, cerrada por debajo.
    kit.tube([(0, -0.14, 0.05), (0, -0.20, 0.055), (0, -0.30, 0.0), (0, -0.30, -0.07), (0, -0.14, -0.08)],
             0.019, "Rubber", 7)
    # Asa delantera y protector de mano.
    kit.tube([(-0.095, 0.06, -0.05), (-0.105, 0.07, 0.12), (-0.075, 0.07, 0.165), (0.065, 0.07, 0.165),
              (0.09, 0.07, 0.11), (0.08, 0.06, 0.02)], 0.014, "Rubber", 7)
    kit.box((0, 0.125, 0.135), (0.15, 0.014, 0.10), "SteelDark", bevel=0.005, rot=Matrix.Rotation(-0.25, 3, "X"))
    # Espada.
    kit.prism([(0.14, -0.04), (0.60, -0.036), (0.655, -0.018), (0.665, 0.0), (0.655, 0.018), (0.60, 0.036), (0.14, 0.04)],
              -0.006, 0.006, "Steel")
    kit.build("ChainsawMesh", parent=root)
    # La cadena es otra pieza: se mueve un eslabón y vuelve a empezar.
    _chain(0.0).build("Chain", parent=root)
    _markers(root, "chainsaw")
    return root


def chain_point(distance):
    """Punto (y, z) y ángulo de la cadena a esa distancia de su inicio."""
    y0, y1, r = 0.15, 0.625, 0.044
    straight, arc = y1 - y0, math.pi * r
    total = 2 * (straight + arc)
    d = distance % total
    if d < straight:
        return y0 + d, r, 0.0
    d -= straight
    if d < arc:
        a = d / r
        return y1 + math.sin(a) * r, math.cos(a) * r, -a
    d -= arc
    if d < straight:
        return y1 - d, -r, -math.pi
    a = (d - straight) / r
    return y0 - math.sin(a) * r, -math.cos(a) * r, -math.pi - a


CHAIN_LENGTH = 2 * (0.475 + math.pi * 0.044)
CHAIN_LINKS = 24


def _chain(shift):
    kit = MeshKit()
    step = CHAIN_LENGTH / CHAIN_LINKS
    for i in range(CHAIN_LINKS):
        y, z, angle = chain_point(i * step + shift)
        rot = Matrix.Rotation(angle, 3, "X")
        tooth = i % 2 == 0
        kit.box((0, y, z), (0.016, step * (0.62 if tooth else 0.9), 0.016 if tooth else 0.009),
                "Steel" if tooth else "SteelDark", rot=rot)
    return kit


def chain_vertices(shift):
    return _chain(shift).verts


def pickaxe():
    root = empty("Pickaxe")
    kit = MeshKit()
    kit.loft([((0, -0.45, 0), X, Z, 0.020, 0.026), ((0, -0.38, 0), X, Z, 0.016, 0.021),
              ((0, 0.40, 0), X, Z, 0.017, 0.022), ((0, 0.57, 0), X, Z, 0.022, 0.030)], "Wood", 8)
    # Cabeza curva: punta hacia abajo (-Z) y pala estrecha hacia arriba.
    kit.box((0, 0.52, 0), (0.055, 0.075, 0.10), "SteelDark", bevel=0.008)
    kit.loft([((0, 0.525, -0.03), X, Y, 0.022, 0.028), ((0, 0.52, -0.17), X, Y, 0.018, 0.022),
              ((0, 0.495, -0.28), X, Y, 0.012, 0.014), ((0, 0.475, -0.335), X, Y, 0.003, 0.003)], "Steel", 6)
    kit.loft([((0, 0.525, 0.03), X, Y, 0.022, 0.028), ((0, 0.52, 0.15), X, Y, 0.026, 0.016),
              ((0, 0.495, 0.26), X, Y, 0.038, 0.007), ((0, 0.485, 0.285), X, Y, 0.040, 0.002)], "Steel", 6)
    kit.build("PickaxeMesh", parent=root)
    _markers(root, "pickaxe")
    return root


BUILDERS = {"shovel": shovel, "tamper": tamper, "rake": rake, "chainsaw": chainsaw, "pickaxe": pickaxe}
