"""Bosque, madera, piedras y elementos del camino. El color va en los vértices y todo usa un
solo material. Árboles, rocas y piedras están en «tamaño 1»: el juego los escala."""
import math
import random

from mathutils import Matrix, Vector

from meshkit import X, Y, Z, MeshKit, empty

TRUNK_R = 0.15     # ForestGenerator.TRUNK_RADIUS_M
SIDES = 7          # ForestMeshes.SIDES: la ranura del corte encaja con estas caras
BURIED = 0.8       # Forest.BURIED_M
ROCK_R, BELOW, ABOVE = 0.55, 0.35, 0.62


def _heptagon(radius, z, turn=0.0):
    # En Godot el ángulo va de X a Z, y Z es -Y aquí.
    return [Vector((math.cos(math.tau * i / SIDES + turn) * radius, -math.sin(math.tau * i / SIDES + turn) * radius, z)) for i in range(SIDES)]


def _bark(kit, z0, z1, radius=TRUNK_R, top_radius=None):
    """Tronco de siete caras, alternando dos tonos para que se note la corteza."""
    low, high = _heptagon(radius, z0), _heptagon(top_radius or radius, z1)
    for i in range(SIDES):
        j = (i + 1) % SIDES
        kit.solid([low[i], low[j], high[j], high[i], (0, 0, (z0 + z1) / 2)],
                  [(0, 1, 2, 3)], "BarkDark" if i % 3 == 1 else "Bark")
        _face_out(kit)


def _face_out(kit):
    """Una cara suelta no tiene dentro ni fuera: se orienta alejándose del eje."""
    face = kit.faces[-1]
    a, b, c = (kit.verts[i] for i in face[:3])
    middle = sum((kit.verts[i] for i in face), Vector()) / len(face)
    if (b - a).cross(c - a).dot(Vector((middle.x, middle.y, 0))) < 0:
        face.reverse()


def _disc(kit, z, up, radius=TRUNK_R):
    """Corte del tronco, con un anillo más oscuro."""
    rings = [_heptagon(radius, z), _heptagon(radius * 0.80, z), _heptagon(radius * 0.45, z)]
    for ring, mat in ((0, "BarkDark"), (1, "CutWood")):
        for i in range(SIDES):
            j = (i + 1) % SIDES
            _flat(kit, [rings[ring][i], rings[ring][j], rings[ring + 1][j], rings[ring + 1][i]], up, mat)
    _flat(kit, rings[2], up, "CutRing")


def _flat(kit, points, up, mat):
    a, b, c = points[:3]
    if (b - a).cross(c - a).z * up < 0:
        points = list(reversed(points))
    start = len(kit.verts)
    kit.verts += [Vector(p) for p in points]
    kit.weights += [{}] * len(points)
    kit.faces.append(list(range(start, start + len(points))))
    kit.mats.append(mat)


def _roots(kit, rng):
    """Raíces que asoman. Acaban por debajo del corte más bajo (0,15 m)."""
    for i in range(5):
        a = math.tau * (i + rng.uniform(-0.2, 0.2)) / 5
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0)) * 0.085
        reach = rng.uniform(0.24, 0.31)
        kit.solid([out * 0.10 + side - Z * 0.12, out * 0.10 - side - Z * 0.12, out * reach - Z * 0.12, out * 0.125 + Z * 0.13],
                  [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)], "BarkDark" if i % 2 else "Bark")


def _tier(kit, z, radius, height, points, turn, top, rng):
    """Piso de ramas: un cono con el borde en picos caídos."""
    rim = []
    for i in range(points * 2):
        a = turn + math.pi * i / points
        long = i % 2 == 0
        r = radius * (rng.uniform(0.92, 1.0) if long else 0.70)
        rim.append((math.cos(a) * r, math.sin(a) * r, z if long else z + 0.13 * height))
    n = len(rim)
    kit.solid([(0, 0, z + height), (0, 0, z + height * 0.24), *rim],
              [(0, 2 + i, 2 + (i + 1) % n) for i in range(n)] + [(1, 2 + i, 2 + (i + 1) % n) for i in range(n)], top)
    kit.mats[-n:] = ["FirUnder"] * n


def _tree(name, tiers, seed):
    rng = random.Random(seed)
    root = empty(name)
    trunk = MeshKit()
    _bark(trunk, -BURIED, 2.3)
    _roots(trunk, rng)
    trunk.build("Trunk", parent=root, colors=True)
    crown = MeshKit()
    for i, (z, radius, height, mat) in enumerate(tiers):
        _tier(crown, z, radius, height, 7, 0.45 * i, mat, rng)
    crown.build("Crown", (0, 0, tiers[0][0]), root, colors=True)
    return root


def fir_slim():
    return _tree("FirSlim", [(1.50, 1.00, 1.45, "Fir1"), (2.25, 0.84, 1.35, "Fir2"), (3.00, 0.64, 1.25, "Fir3"), (3.75, 0.43, 1.35, "Fir4")], 1)


def fir_wide():
    return _tree("FirWide", [(1.40, 1.25, 1.35, "Olive1"), (2.05, 0.98, 1.20, "Olive2"), (2.70, 0.66, 1.20, "Olive3")], 2)


def _stem(kit, z0, z1, radius=TRUNK_R):
    """Tronco que se afina, para las copas con claros."""
    low = _heptagon(radius * 0.98, z0)
    kit.solid([*low, (0, 0, z1)], [(i, (i + 1) % SIDES, SIDES) for i in range(SIDES)], "Bark")


def _twigs(kit, rng, z0, z1, count, reach):
    """Ramas desnudas alrededor del tronco, más cortas hacia arriba."""
    for i in range(count):
        share = i / max(count - 1, 1)
        z = z0 + (z1 - z0) * share
        a = i * 2.4 + rng.uniform(-0.3, 0.3)
        r = reach * (1 - 0.65 * share)
        kit.rod((0, 0, z), (math.cos(a) * r, math.sin(a) * r, z + r * rng.uniform(-0.15, 0.25)), 0.022, "BarkDark", 0.006, sides=3)


def _thin_tree(name, tiers, top, seed, twigs):
    """Abeto de montaña: pisos estrechos y separados, con el tronco a la vista entre ellos."""
    rng = random.Random(seed)
    root = empty(name)
    trunk = MeshKit()
    _bark(trunk, -BURIED, 1.5)
    _roots(trunk, rng)
    trunk.build("Trunk", parent=root, colors=True)
    crown = MeshKit()
    _stem(crown, 1.5, top)
    _twigs(crown, rng, 1.6, top - 0.9, *twigs)
    for i, (z, radius, height, mat) in enumerate(tiers):
        _tier(crown, z, radius, height, 6, 0.7 * i, mat, rng)
    crown.build("Crown", (0, 0, 1.5), root, colors=True)
    return root


def fir_slim_thin():
    return _thin_tree("FirSlimThin", [(2.05, 0.62, 0.62, "Fir1"), (2.95, 0.50, 0.60, "Fir2"), (3.80, 0.34, 0.95, "Fir3")], 4.6, 6, (7, 0.62))


def fir_wide_thin():
    return _thin_tree("FirWideThin", [(1.85, 0.80, 0.55, "Olive1"), (2.65, 0.55, 0.85, "Olive2")], 3.4, 7, (6, 0.75))


def _blob(kit, rng, center, radius, height, mats):
    points = []
    for z, wide, n in ((-0.42, 0.62, 5), (0.0, 1.0, 6), (0.36, 0.66, 5)):
        turn = rng.uniform(0, 1)
        for i in range(n):
            a = math.tau * (i + turn + rng.random() * 0.3) / n
            points.append((center[0] + math.cos(a) * radius * wide, center[1] + math.sin(a) * radius * wide, center[2] + z * height))
    points.append((center[0], center[1], center[2] + height * 0.52))
    kit.hull(points, lambda n, c, m=mats: m[1] if n.z > 0.4 else "LeafUnder" if n.z < -0.35 else m[0])


def _leafy(name, blobs, seed, twigs):
    """Árbol de hoja ancha. El tronco es como el de los demás: se corta igual."""
    rng = random.Random(seed)
    root = empty(name)
    trunk = MeshKit()
    _bark(trunk, -BURIED, 1.5)
    _roots(trunk, rng)
    trunk.build("Trunk", parent=root, colors=True)
    crown = MeshKit()
    _stem(crown, 1.5, 3.7)
    for x, y, z, radius, height, mats in blobs:
        crown.rod((0, 0, 1.45 + 0.3 * (z - 1.9)), (x * 0.9, y * 0.9, z), 0.05, "Bark", 0.02, sides=4)
        _blob(crown, rng, (x, y, z), radius, height, mats)
    _twigs(crown, rng, 1.7, 3.3, *twigs)
    crown.build("Crown", (0, 0, 1.5), root, colors=True)
    return root


def leafy():
    return _leafy("Leafy", [(0.05, 0.0, 3.35, 0.78, 1.45, ("Leaf2", "Leaf3")), (0.52, 0.22, 2.55, 0.62, 1.05, ("Leaf1", "Leaf2")),
                            (-0.45, 0.35, 2.70, 0.60, 1.05, ("Leaf1", "Leaf3")), (-0.10, -0.55, 2.45, 0.62, 1.0, ("Leaf1", "Leaf2"))], 8, (3, 0.6))


def leafy_thin():
    return _leafy("LeafyThin", [(0.10, 0.05, 3.45, 0.42, 0.65, ("Leaf2", "Leaf3")), (0.62, 0.20, 2.70, 0.33, 0.48, ("Leaf1", "Leaf2")),
                                (-0.42, -0.45, 2.45, 0.32, 0.45, ("Leaf1", "Leaf3"))], 9, (9, 0.85))


def fir_dead():
    """Árbol seco, para zonas quemadas o anegadas."""
    rng = random.Random(5)
    root = empty("FirDead")
    kit = MeshKit()
    kit.loft([((0, 0, -BURIED), X, Y, 0.15, 0.15), ((0, 0, 1.6), X, Y, 0.145, 0.145), ((0.04, 0.02, 2.7), X, Y, 0.09, 0.09), ((0.02, 0.06, 3.7), X, Y, 0.012, 0.012)], "DeadWood", 7)
    for i in range(9):
        z = 1.35 + i * 0.22
        a = i * 2.4
        reach = 0.62 - i * 0.045
        out = Vector((math.cos(a), math.sin(a), 0))
        elbow = out * reach * 0.6 + Z * (z + 0.02)
        kit.rod(Z * z, elbow, 0.026, "DeadWood", 0.016, sides=4)
        kit.rod(elbow, out * reach + Z * (z - 0.10 + rng.uniform(-0.05, 0.1)), 0.016, "DeadWood", 0.004, sides=4)
    _roots(kit, rng)
    kit.mats = ["DeadWood"] * len(kit.mats)
    kit.build("Trunk", parent=root, colors=True)
    return root


def stump():
    """Tocón de 0,3 m. Para otra altura se estira Bark en vertical y se sube Top."""
    root = empty("Stump")
    kit = MeshKit()
    _roots(kit, random.Random(1))
    _bark(kit, -BURIED, 0.0)
    kit.build("Roots", parent=root, colors=True)
    kit = MeshKit()
    _bark(kit, 0.0, 0.3)
    kit.build("Bark", parent=root, colors=True)
    kit = MeshKit()
    _disc(kit, 0.3, 1)
    # Astilla que queda al romperse el último trozo de madera.
    kit.solid([(0.08, -0.05, 0.295), (0.115, 0.03, 0.295), (0.075, 0.03, 0.295), (0.10, 0.0, 0.37)], [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)], "CutWood")
    kit.build("Top", (0, 0, 0.3), root, colors=True)
    return root


def log():
    """Trozo de 1 m, de pie como WoodLog. Bark se estira al largo real; las tapas se mueven."""
    root = empty("Log")
    kit = MeshKit()
    _bark(kit, -0.5, 0.5)
    kit.build("Bark", parent=root, colors=True)
    for name, z, up in (("EndBase", -0.5, -1), ("EndTop", 0.5, 1)):
        kit = MeshKit()
        _disc(kit, z, up)
        kit.build(name, (0, 0, z), root, colors=True)
    return root


def _rock(name, seed, sides, moss, flat=0.0):
    """Casco convexo dentro de las medidas de la roca actual, para que choque y se pique igual."""
    rng = random.Random(seed)
    root = empty(name)
    points = []
    for z, wide, n, turn in ((-BELOW, 0.98, sides, 0.0), (0.10, 1.04, sides, 0.5), (0.42 - flat, 0.76, sides - 1, 0.2)):
        for i in range(n):
            a = math.tau * (i + turn + rng.uniform(-0.18, 0.18)) / n
            r = ROCK_R * wide * rng.uniform(0.86, 1.0)
            points.append((math.cos(a) * r, math.sin(a) * r, z + (rng.uniform(-0.05, 0.05) if z > -BELOW else 0)))
    lean = Vector((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0))
    for i in range(3):
        a = math.tau * i / 3 + rng.uniform(0, 1)
        points.append(lean + Vector((math.cos(a) * 0.17, math.sin(a) * 0.17, ABOVE - 0.04 * i)))

    def paint(normal, center):
        if moss and normal.z > 0.80:
            return "Moss"
        if normal.z > 0.55:
            return "RockLight"
        return "RockDark" if normal.z < 0.05 and (normal.x * 3 + normal.y * 2) % 1 < 0.5 else "Rock"

    kit = MeshKit()
    kit.hull(points, paint)
    kit.build("Rock", parent=root, colors=True)
    return root


def _chip(name, mat, sides, seed, top):
    """Piedra o terrón de 1 m, sin cara inferior y, si top es 0, acabado en punta. En el juego hay
    cientos de miles: cada triángulo se nota en el rendimiento."""
    rng = random.Random(seed)
    root = empty(name)
    kit = MeshKit()
    low = [Vector((math.cos(a) * 0.5 * s, math.sin(a) * 0.5 * s, rng.uniform(-0.06, 0.06)))
           for a, s in ((math.tau * (i + rng.uniform(-0.2, 0.2)) / sides, rng.uniform(0.84, 1)) for i in range(sides))]
    if not top:
        for i in range(sides):
            _flat(kit, [low[i], low[(i + 1) % sides], Vector((0.06, -0.05, 0.48))], 1, mat)
        kit.build("Chip", parent=root, colors=True)
        return root
    high = [Vector((p.x * top + 0.04, p.y * top - 0.03, 0.42 + rng.uniform(-0.05, 0.06))) for p in low]
    for i in range(sides):
        j = (i + 1) % sides
        _flat(kit, [low[i], low[j], high[j], high[i]], 1, mat)
    _flat(kit, high, 1, mat)
    kit.build("Chip", parent=root, colors=True)
    return root


def grass_tuft():
    """Mata de 1 m: cuatro hojas dobladas de dos triángulos y cuatro vértices. Se ve por ambas caras.
    En el juego hay cientos de miles: cada vértice se nota en el rendimiento."""
    rng = random.Random(4)
    root = empty("GrassTuft")
    kit = MeshKit()
    for i in range(4):
        a = math.tau * i / 4 + rng.uniform(-0.3, 0.3)
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-out.y, out.x, 0)) * 0.085
        high = rng.uniform(0.72, 1.0)
        base, bend, tip = out * 0.12, out * 0.20 + Z * high * 0.42, out * 0.42 + Z * high
        start = len(kit.verts)
        kit.verts += [base, bend + side, bend - side, tip]
        kit.weights += [{}] * 4
        kit.faces += [[start, start + 1, start + 2], [start + 2, start + 1, start + 3]]
        kit.mats += ["GrassDark", "Grass"]
    kit.build("Tuft", parent=root, colors=True, both_sides=True)
    return root


def bush():
    rng = random.Random(9)
    root = empty("Bush")
    kit = MeshKit()
    for x, y, r, h, mats in ((0, 0, 0.42, 0.72, ("Olive2", "Olive3")), (0.38, 0.12, 0.30, 0.50, ("Olive1", "Olive2")), (-0.30, 0.22, 0.32, 0.46, ("Olive1", "Olive3")), (-0.12, -0.32, 0.28, 0.40, ("Olive2", "Olive3"))):
        points = []
        for z, wide, n in ((-0.05, 0.75, 6), (0.45, 1.0, 7), (0.82, 0.62, 5)):
            for i in range(n):
                a = math.tau * (i + rng.random() * 0.4) / n
                points.append((x + math.cos(a) * r * wide, y + math.sin(a) * r * wide, z * h + rng.uniform(-0.02, 0.02)))
        points.append((x, y, h))
        kit.hull(points, lambda n, c, m=mats: m[1] if n.z > 0.45 else "FirUnder" if n.z < -0.3 else m[0])
    kit.build("Leaves", parent=root, colors=True)
    return root


def supply_crate():
    """Caja de 25 kg. Cabe en CargoView.CRATE_SPACE con su holgura."""
    root = empty("SupplyCrate")
    kit = MeshKit()
    w, d, h = 0.295, 0.285, 0.235
    kit.box((0, 0, h / 2), (w - 0.012, d - 0.012, h - 0.012), "Goods")
    for sx in (-1, 1):
        for sy in (-1, 1):
            kit.box((sx * (w / 2 - 0.014), sy * (d / 2 - 0.014), h / 2), (0.028, 0.028, h), "Olive1")
    for z in (0.014, h - 0.014):
        for s in (-1, 1):
            kit.box((0, s * (d / 2 - 0.014), z), (w - 0.056, 0.028, 0.028), "Olive1")
            kit.box((s * (w / 2 - 0.014), 0, z), (0.028, d - 0.056, 0.028), "Olive1")
    kit.box((0, 0, h / 2), (0.045, d + 0.004, h + 0.004), "GoodsLight")
    kit.build("Crate", parent=root, colors=True)
    return root


def signpost():
    """Señal vieja de madera. Cada flecha es una pieza: se gira hacia su destino."""
    root = empty("Signpost")
    kit = MeshKit()
    kit.rod((0, 0, -0.6), (0.03, 0.02, 2.25), 0.065, "DeadWood", 0.055, 7)
    for i in range(4):
        a = math.tau * i / 4 + 0.4
        kit.hull([Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, 0)) + Vector(p) * 0.11 for p in
                  ((1, 0, -0.4), (-1, 0.2, -0.4), (0, 1, -0.4), (0.2, -1, -0.4), (0.3, 0.3, 0.9), (-0.4, -0.2, 0.7))], lambda n, c: "RockLight" if n.z > 0.5 else "Rock")
    kit.build("Post", parent=root, colors=True)
    for name, z, turn, tilt, mat in (("ArrowUpper", 1.95, 14, -3, "Bark"), ("ArrowLower", 1.62, 196, 4, "BarkDark")):
        arrow = MeshKit()
        rot = Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "Y")
        at = Matrix.Translation((0.02, 0.0, z)) @ rot
        outline = [(-0.18, -0.10), (0.62, -0.11), (0.78, 0.0), (0.62, 0.10), (-0.18, 0.11)]
        for y0, y1, grow, paint in ((0.055, 0.085, 1.0, mat), (0.085, 0.089, 0.80, "GoodsLight")):
            points = [(0.30 + (x - 0.30) * (grow if grow == 1 else 0.90), y, zz * grow) for y in (y0, y1) for x, zz in outline]
            arrow.solid(points, [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)], paint, matrix=at)
        for x in (0.10, 0.24, 0.38):
            arrow.box(at @ Vector((x + 0.05, 0.090, 0)), (0.10, 0.004, 0.045), "BarkDark", rot=rot.to_3x3())
        arrow.build(name, (0.02, 0, z), root, colors=True)
    return root


def _fence(name, broken):
    """Tramo de 2 m, de poste a poste. El siguiente empieza donde acaba este."""
    rng = random.Random(6)
    root = empty(name)
    kit = MeshKit()
    lean = 0.16 if broken else 0.0
    kit.rod((-1, 0, -0.49), (-1 + lean * 0.4, lean, 1.12), 0.06, "DeadWood", 0.052, 6)
    for i, z in enumerate((0.48, 0.90)):
        a, b = Vector((-1.10, 0.06, z + rng.uniform(-0.03, 0.03))), Vector((1.10, 0.06, z + rng.uniform(-0.03, 0.03)))
        if not broken:
            kit.rod(a, b, 0.045, "Bark" if i else "BarkDark", 0.036, 6)
        elif i:
            kit.rod(a + Y * 0.12, (-0.12, 0.10, 0.74), 0.045, "Bark", 0.034, 6)
            kit.rod((-0.13, 0.10, 0.74), (-0.02, 0.09, 0.71), 0.03, "CutWood", 0.004, 4)
        else:
            kit.rod(a + Y * 0.06, (0.95, 0.30, 0.05), 0.045, "BarkDark", 0.036, 6)
    kit.build("Fence", parent=root, colors=True)
    return root


def traction_plank():
    """Plancha de tracción de 1,5 x 0,38 m, tumbada a lo largo de Y y con tacos por arriba."""
    root = empty("TractionPlank")
    kit = MeshKit()
    kit.box((0, 0, 0.018), (0.38, 1.36, 0.022), "ToolOrange", bevel=0.005)
    for s in (-1, 1):
        kit.box((s * 0.175, 0, 0.028), (0.03, 1.40, 0.036), "ToolOrange", bevel=0.006)
        kit.box((0, s * 0.715, 0.026), (0.34, 0.07, 0.018), "ToolOrange", bevel=0.005, rot=Matrix.Rotation(-s * 0.16, 3, "X"))
        kit.box((0, s * 0.60, 0.031), (0.14, 0.05, 0.006), "SteelDark")
    for i in range(11):
        for x in ((-0.10, 0.0, 0.10) if i % 2 else (-0.05, 0.05)):
            kit.box((x, -0.50 + i * 0.10, 0.036), (0.055, 0.035, 0.020), "ToolOrange", taper=(0.6, 0.6))
    kit.build("Plank", parent=root)
    return root


def winch():
    """Cabrestante para el enganche delantero. El origen es el punto por donde sale el cable (-Y es hacia el vehículo)."""
    root = empty("Winch")
    kit = MeshKit()
    kit.box((0, -0.10, 0.0), (0.50, 0.03, 0.17), "SteelDark", bevel=0.006)
    kit.rod((-0.13, -0.05, 0), (0.13, -0.05, 0), 0.055, "Steel", sides=12)
    for s in (-1, 1):
        kit.rod((s * 0.13, -0.05, 0), (s * 0.15, -0.05, 0), 0.075, "SteelDark", sides=12)
        kit.box((s * 0.20, -0.05, 0), (0.10, 0.12, 0.13), "ToolOrange", bevel=0.012)
    kit.box((0, 0.015, 0), (0.24, 0.02, 0.07), "SteelDark", bevel=0.006)
    kit.build("WinchMesh", parent=root)
    return root


BUILDERS = {
    "traction_plank": traction_plank, "winch": winch,
    "fir_slim": fir_slim, "fir_wide": fir_wide, "leafy": leafy,
    "fir_slim_thin": fir_slim_thin, "fir_wide_thin": fir_wide_thin, "leafy_thin": leafy_thin, "fir_dead": fir_dead, "bush": bush, "grass_tuft": grass_tuft,
    "stump": stump, "log": log,
    "rock_a": lambda: _rock("RockA", 11, 7, False), "rock_b": lambda: _rock("RockB", 23, 6, True), "rock_c": lambda: _rock("RockC", 37, 8, False, 0.06),
    "stone_a": lambda: _rock("StoneA", 41, 5, False), "stone_b": lambda: _rock("StoneB", 52, 5, False, 0.10),
    "gravel_chip": lambda: _chip("GravelChip", "Gravel", 5, 3, 0), "earth_clod": lambda: _chip("EarthClod", "Earth", 6, 7, 0.62),
    "supply_crate": supply_crate, "signpost": signpost,
    "fence": lambda: _fence("Fence", False), "fence_broken": lambda: _fence("FenceBroken", True),
}
