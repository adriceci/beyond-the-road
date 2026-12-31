"""Construcciones y tablones, con las medidas de scenes/places. La fachada mira a +Y, que en
Godot es -Z, y el origen está a ras de suelo en el centro de la planta."""
import math
import random

from mathutils import Matrix, Vector

from meshkit import X, Y, Z, MeshKit, empty

ROWS, ROW = 8, 0.30          # troncos por pared y alto de cada uno
WALL_X, WALL_Y, FLOOR = 2.36, 1.86, 0.25


def _masonry(kit, half_x, half_y, bottom, top, rng, size=0.62):
    """Zócalo de piedra: un bloque liso y, por fuera, sillares que asoman un poco."""
    kit.box((0, 0, (bottom + top) / 2), (half_x * 2 - 0.08, half_y * 2 - 0.08, top - bottom), "Masonry")
    for axis, along, out in ((X, half_x, half_y), (Y, half_y, half_x)):
        for side in (-1, 1):
            at = -along
            while at < along - 0.05:
                width = min(rng.uniform(0.7, 1.3) * size, along - at)
                if along - at - width < 0.2:
                    width = along - at
                high = top - rng.uniform(0, 0.03)
                center = axis * (at + width / 2) + (Y if axis is X else X) * side * (out - 0.06) + Z * ((high - 0.12) / 2)
                dims = (width - 0.03, 0.12) if axis is X else (0.12, width - 0.03)
                kit.box(center, (*dims, high + 0.12), rng.choice(("Masonry", "MasonryLight")), bevel=0.02)
                at += width


def _window(kit, center, width, height, out, shutters=False):
    """Ventana en una pared que mira hacia out (X o Y, con signo)."""
    out = Vector(out)
    side = Vector((abs(out.y), abs(out.x), 0))
    size = lambda w, d, h: tuple(side * w + Vector((abs(out.x), abs(out.y), 0)) * d + Z * h)
    at = lambda s, d, z: Vector(center) + side * s + out * d + Z * z
    kit.box(at(0, 0.03, 0), size(width, 0.04, height), "Window")
    for s in (-1, 1):
        kit.box(at(s * (width / 2 + 0.04), 0.05, 0), size(0.09, 0.12, height + 0.18), "Beam")
        kit.box(at(0, 0.05, s * (height / 2 + 0.04)), size(width, 0.12, 0.09), "Beam")
        if shutters:
            for i in range(2):
                kit.box(at(s * (width / 2 + 0.17 + i * 0.15), 0.05, 0), size(0.14, 0.04, height + 0.1), "RoofRedDark" if i else "RoofRed")
            for z in (-0.25, 0.25):
                kit.box(at(s * (width / 2 + 0.245), 0.08, z), size(0.28, 0.03, 0.07), "Beam")
    kit.box(at(0, 0.06, 0), size(0.045, 0.05, height), "Beam")
    kit.box(at(0, 0.06, 0), size(width, 0.05, 0.045), "Beam")
    kit.box(at(0, 0.10, -height / 2 - 0.10), size(width + 0.28, 0.18, 0.05), "Beam")


def _door(kit, x, y, floor, width, height, mat):
    for s in (-1, 1):
        kit.box((x + s * (width / 2 + 0.06), y + 0.03, floor + height / 2), (0.12, 0.16, height), "Beam")
    kit.box((x, y + 0.03, floor + height + 0.06), (width + 0.30, 0.18, 0.14), "Beam")
    for i in range(5):
        kit.box((x + (i - 2) * width / 5, y + 0.03, floor + height / 2), (width / 5 - 0.012, 0.07, height - 0.02), mat)
    for z in (0.35, height - 0.35):
        kit.box((x, y + 0.08, floor + z), (width - 0.10, 0.04, 0.12), "Beam")
    kit.rod((x + width * 0.36, y + 0.12, floor + 0.88), (x + width * 0.36, y + 0.12, floor + 1.10), 0.018, "SteelDark", sides=6)


def _lantern(kit, point):
    x, y, z = point
    kit.box((x, y - 0.06, z + 0.17), (0.04, 0.22, 0.04), "Beam")
    kit.box((x, y, z + 0.11), (0.15, 0.15, 0.05), "SteelDark", taper=(0.4, 0.4))
    kit.box((x, y, z), (0.10, 0.10, 0.17), "Window")
    kit.box((x, y, z - 0.10), (0.14, 0.14, 0.03), "SteelDark")


def _shingles(kit, half_len, run, base_z, ridge_z, mats, rng, courses=8, width=0.75):
    """Dos faldones de tablillas solapadas. run es lo que sale cada faldón desde la cumbrera."""
    slope = math.atan2(ridge_z - base_z, run)
    length = math.hypot(run, ridge_z - base_z)
    step = length / courses
    for s in (-1, 1):
        down = Vector((0, s * math.cos(slope), -math.sin(slope)))
        up = Vector((0, s * math.sin(slope), math.cos(slope)))
        rot = Matrix.Rotation(-s * slope, 3, "X")
        middle = Vector((0, 0, ridge_z)) + down * length / 2 - up * 0.10
        kit.box(middle, (half_len * 2 - 0.08, length, 0.10), "Beam", rot=rot)
        tilt = Matrix.Rotation(-s * (slope - 0.10), 3, "X")
        for c in range(courses):
            at = -half_len
            while at < half_len - 0.01:
                w = min(width * rng.uniform(0.75, 1.25), half_len - at)
                if half_len - at - w < 0.3:
                    w = half_len - at
                extra = rng.uniform(0, 0.05)
                center = Vector((at + w / 2, 0, ridge_z)) + down * (step * (c + 0.5) + extra / 2) - up * 0.012
                kit.box(center, (w - 0.015, step * 1.15 + extra, 0.045), rng.choice(mats), rot=tilt)
                at += w


def cabin():
    """5,4 x 4,4 m de planta. Troncos apilados con las puntas cruzadas en las esquinas."""
    rng = random.Random(3)
    root = empty("Cabin")
    base = MeshKit()
    _masonry(base, 2.7, 2.2, -1.25, FLOOR, rng)
    base.box((-0.9, 2.36, 0.02), (1.5, 0.42, 0.24), "MasonryLight", bevel=0.03)
    base.build("Base", parent=root)

    walls = MeshKit()
    r = ROW / 2 * 1.06
    for i in range(ROWS):
        z = FLOOR + ROW * (i + 0.5)
        mat = "LogA" if i % 2 else "LogB"
        for s in (-1, 1):
            tip = rng.uniform(0.24, 0.31)
            walls.rod((-WALL_X - tip, s * WALL_Y, z), (WALL_X + tip, s * WALL_Y, z), r, mat, sides=8)
        # Los de los costados van medio tronco más arriba, así se cruzan.
        for s in (-1, 1):
            tip = rng.uniform(0.24, 0.31)
            up = z + ROW / 2 if i < ROWS - 1 else z + 0.06
            walls.rod((s * WALL_X, -WALL_Y - tip, up), (s * WALL_X, WALL_Y + tip, up), r, "LogB" if i % 2 else "LogA", sides=8)
    for s in (-1, 1):
        walls.box((s * WALL_X, 0, FLOOR + 0.06), (0.28, WALL_Y * 2, 0.14), "Beam")
    walls.prism([(-2.30, 2.66), (2.30, 2.66), (0, 4.05)], -2.42, 2.42, "LogA")
    for s in (-1, 1):
        for i in range(-6, 7):
            y = i * 0.34
            top = 4.05 - abs(y) * 1.39 / 2.30
            if top - 2.68 > 0.12:
                walls.box((s * 2.44, y, (2.68 + top) / 2), (0.07, 0.30, top - 2.68 - 0.02), "LogB" if i % 2 else "LogA")
    walls.build("Walls", parent=root)

    roof = MeshKit()
    _shingles(roof, 3.0, 2.8, 2.6, 4.3, ("RoofRed", "RoofRed", "RoofRedDark"), rng)
    roof.box((0, 0, 4.32), (6.06, 0.26, 0.10), "RoofRedDark", taper=(1, 0.5))
    for s in (-1, 1):
        for side in (-1, 1):
            a = math.atan2(1.7, 2.8)
            roof.box((side * 2.99, s * 1.42, 3.36), (0.07, 3.30, 0.18), "Beam", rot=Matrix.Rotation(-s * a, 3, "X"))
    # Chimenea de piedra.
    for i in range(7):
        w = 0.72 - 0.02 * (i % 2)
        roof.box((1.5, -0.9, 3.0 + i * 0.30), (w, w, 0.29), "MasonryLight" if i % 2 else "Masonry", bevel=0.03, rot=Matrix.Rotation(0.03 * (-1) ** i, 3, "Z"))
    roof.box((1.5, -0.9, 5.03), (0.86, 0.86, 0.12), "Beam", bevel=0.02)
    roof.rod((1.5, -0.9, 5.05), (1.5, -0.9, 5.20), 0.15, "SteelDark", sides=8)
    roof.build("Roof", parent=root)

    parts = MeshKit()
    _door(parts, -0.9, 2.02, FLOOR, 0.92, 1.92, "Panel")
    _window(parts, (1.1, 2.02, 1.6), 1.0, 0.76, Y, shutters=True)
    _window(parts, (2.52, 0, 1.6), 1.0, 0.76, X)
    _lantern(parts, (-0.12, 2.18, 1.78))
    # Leña contra la pared izquierda: solo asoman las puntas.
    for row in range(5):
        for i in range(9 - row % 2):
            y = -1.15 + i * 0.24 + (row % 2) * 0.12
            size = rng.uniform(0.095, 0.115)
            tip = -2.62 - rng.uniform(0, 0.06)
            z = FLOOR + 0.11 + row * 0.205
            parts.rod((-2.45, y, z), (tip, y, z), size, "Bark", sides=7)
            parts.rod((tip - 0.004, y, z), (tip + 0.01, y, z), size * 0.82, "CutWood", sides=7)
    for y in (-1.32, 0.94):
        parts.box((-2.60, y, FLOOR + 0.6), (0.08, 0.08, 1.2), "Beam")
    parts.build("Details", parent=root)
    empty("Smoke", (1.5, -0.9, 5.22), root)
    empty("Lantern", (-0.12, 2.18, 1.78), root)
    empty("DoorMark", (-0.9, 2.75, 0), root)
    return root


def refuge():
    """Refugio de montaña en A: 5,6 x 6 m, con el tejado hasta el zócalo."""
    rng = random.Random(8)
    root = empty("Refuge")
    base = MeshKit()
    _masonry(base, 2.8, 2.8, -1.30, 0.6, rng, 0.75)
    base.box((0, 3.20, 0.19), (1.7, 0.86, 0.50), "MasonryLight", bevel=0.03)
    base.box((0, 3.76, 0.03), (1.7, 0.42, 0.26), "MasonryLight", bevel=0.03)
    base.build("Base", parent=root)

    walls = MeshKit()
    inside = lambda z: 2.72 * (5.72 - z) / (5.72 - 0.6)
    walls.solid([(-2.72, -2.70, 0.6), (2.72, -2.70, 0.6), (0, -2.70, 5.72), (-2.72, 2.70, 0.6), (2.72, 2.70, 0.6), (0, 2.70, 5.72)],
                [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], "LogA")
    for s in (-1, 1):
        for i in range(-9, 10):
            x = i * 0.28
            top = 5.72 - (abs(x) + 0.13) * (5.72 - 0.6) / 2.72
            if top > 0.9:
                walls.box((x, s * 2.72, (0.6 + top) / 2), (0.262, 0.07, top - 0.6), ("LogB", "Panel", "LogA")[(i * 7) % 3 if i % 2 else 0])
        walls.box((0, s * 2.77, 2.82), (inside(2.82) * 2 - 0.1, 0.09, 0.16), "Beam")
    walls.build("Walls", parent=root)

    # Tejado de chapa con juntas, que aguanta la nieve.
    roof = MeshKit()
    run, rise = 2.95, 5.4
    slope, length = math.atan2(rise, run), math.hypot(run, rise)
    for s in (-1, 1):
        down = Vector((s * math.cos(slope), 0, -math.sin(slope)))
        up = Vector((s * math.sin(slope), 0, math.cos(slope)))
        rot = Matrix((down, Y * s, up)).transposed()
        middle = Vector((0, 0, 6.0)) + down * length / 2 - up * 0.07
        roof.box(middle, (length, 6.0, 0.12), "RoofBlueDark", rot=rot)
        for i in range(10):
            y = -2.7 + i * 0.6
            roof.box(Vector((0, y, 6.0)) + down * (length / 2 + 0.01) + up * 0.0, (length - 0.06, 0.55, 0.035), "RoofBlue", rot=rot)
        for y in (-2.96, 2.96):
            roof.box(Vector((0, y, 6.0)) + down * (length / 2 + 0.02) - up * 0.08, (length, 0.09, 0.24), "Beam", rot=rot)
        # Barras para que la nieve no caiga de golpe.
        for t in (0.72, 0.80):
            roof.box(Vector((0, 0, 6.0)) + down * length * t + up * 0.07, (0.05, 5.4, 0.05), "SteelDark", rot=rot)
    roof.box((0, 0, 6.0), (0.34, 6.14, 0.12), "Beam", taper=(0.4, 1))
    roof.rod((1.25, -1.5, 3.3), (1.25, -1.5, 5.35), 0.11, "SteelDark", sides=8)
    roof.rod((1.25, -1.5, 5.42), (1.25, -1.5, 5.52), 0.19, "SteelDark", 0.04, sides=8)
    roof.rod((1.25, -1.5, 5.33), (1.25, -1.5, 5.44), 0.05, "SteelDark", sides=6)
    roof.build("Roof", parent=root)

    parts = MeshKit()
    _door(parts, 0, 2.76, 0.6, 0.96, 1.94, "DoorOrange")
    _window(parts, (0, 2.74, 3.6), 0.80, 0.70, Y)
    for s in (-1, 1):
        _window(parts, (s * 1.35, 2.74, 1.75), 0.50, 0.60, Y)
    _window(parts, (0, -2.74, 1.9), 1.2, 0.70, -Y)
    _lantern(parts, (0.78, 2.94, 2.42))
    parts.build("Details", parent=root)

    pole = MeshKit()
    pole.box((-3.4, 2.6, 0.0), (0.34, 0.34, 0.30), "Masonry", bevel=0.03)
    pole.rod((-3.4, 2.6, -0.9), (-3.4, 2.6, 6.5), 0.05, "Beam", 0.035, sides=6)
    pole.rod((-3.4, 2.6, 6.5), (-3.4, 2.6, 6.58), 0.06, "SteelDark", sides=6)
    pole.build("Pole", parent=root)
    # Bandera con el origen en el mástil, para moverla con un sombreador.
    flag = MeshKit()
    n, front, back = 6, [], []
    for i in range(n + 1):
        u = i / n
        wave = 0.09 * u * math.sin(u * 5.0)
        half = 0.30 - 0.04 * u
        for z in (-half, half):
            front.append((-3.36 + u, 2.6 + wave + 0.008, 6.1 + z - 0.06 * u))
            back.append((-3.36 + u, 2.6 + wave - 0.008, 6.1 + z - 0.06 * u))
    m = len(front)
    faces = []
    for i in range(n):
        a = 2 * i
        faces += [(a, a + 2, a + 3, a + 1), (m + a, m + a + 1, m + a + 3, m + a + 2), (a, m + a, m + a + 2, a + 2), (a + 1, a + 3, m + a + 3, m + a + 1)]
    faces += [(0, 1, m + 1, m), (m - 2, 2 * m - 2, 2 * m - 1, m - 1)]
    flag.solid(front + back, faces, "Flag")
    flag.build("Flag", (-3.4, 2.6, 6.1), root)
    empty("Smoke", (1.25, -1.5, 5.54), root)
    empty("Lantern", (0.78, 2.94, 2.42), root)
    empty("DoorMark", (0, 4.3, 0), root)
    return root


def lookout():
    """Mirador de 4,2 x 3,2 m: tejado sobre postes, barandilla, mesa y un catalejo."""
    rng = random.Random(21)
    root = empty("Lookout")
    base = MeshKit()
    _masonry(base, 2.1, 1.6, -1.2, 0.16, rng, 0.7)
    for i in range(11):
        base.box((-1.9 + i * 0.38, 0, 0.20), (0.36, 3.1, 0.07), "Panel" if i % 2 else "LogB")
    base.build("Base", parent=root)
    frame = MeshKit()
    for x in (-1.9, 1.9):
        for y in (-1.4, 1.4):
            frame.box((x, y, 1.45), (0.16, 0.16, 2.5), "Beam", bevel=0.012)
            frame.rod((x, y, 2.1), (x * 0.68, y, 2.6), 0.045, "Beam", sides=6)
    for y in (-1.4, 1.4):
        frame.box((0, y, 2.68), (4.2, 0.16, 0.16), "Beam")
    for x in (-1.9, 0, 1.9):
        frame.box((x, 0, 2.68), (0.14, 3.0, 0.14), "Beam")
    # Barandilla por detrás y a los lados. Delante se entra.
    for z in (0.62, 1.05):
        frame.box((0, -1.4, z), (3.7, 0.07, 0.10), "LogA")
        for x in (-1.9, 1.9):
            frame.box((x, 0, z), (0.07, 2.7, 0.10), "LogA")
    frame.build("Frame", parent=root)
    roof = MeshKit()
    _shingles(roof, 2.45, 2.0, 2.66, 3.7, ("RoofRed", "RoofRedDark", "RoofRed"), rng, courses=6)
    roof.box((0, 0, 3.72), (4.95, 0.2, 0.09), "RoofRedDark", taper=(1, 0.5))
    roof.build("Roof", parent=root)
    parts = MeshKit()
    parts.box((-1.0, -0.6, 0.92), (1.3, 0.7, 0.07), "LogB", bevel=0.01)
    for x in (-1.5, -0.5):
        parts.box((x, -0.6, 0.56), (0.09, 0.55, 0.66), "Beam")
    parts.box((-1.0, 0.15, 0.60), (1.3, 0.30, 0.07), "Panel", bevel=0.01)
    for x in (-1.5, -0.5):
        parts.box((x, 0.15, 0.40), (0.08, 0.24, 0.34), "Beam")
    for a in range(3):
        t = a * math.tau / 3
        parts.rod((1.0, -0.8, 1.32), (1.0 + 0.32 * math.cos(t), -0.8 + 0.32 * math.sin(t), 0.24), 0.022, "Beam", sides=6)
    parts.rod((1.0, -0.52, 1.36), (1.0, -1.12, 1.46), 0.045, "ToolOrange", 0.06, sides=10)
    _lantern(parts, (-1.62, 1.44, 2.12))
    parts.build("Details", parent=root)
    empty("Lantern", (-1.62, 1.44, 2.12), root)
    return root


def _board(name, roof_mats, papers, seed):
    """Tablón: postes, panel de 1,4 x 0,95 m y tejadillo. Cada hoja es una pieza suelta."""
    rng = random.Random(seed)
    root = empty(name)
    kit = MeshKit()
    for s in (-1, 1):
        kit.box((s * 0.75, 0, 0.65), (0.13, 0.13, 2.9), "Beam", bevel=0.012)
        kit.box((s * 0.75, 0, 0.03), (0.30, 0.28, 0.16), "Masonry", bevel=0.03)
        kit.rod((s * 0.72, 0, 1.78), (s * 0.48, 0, 2.04), 0.03, "Beam", sides=6)
    kit.box((0, -0.01, 1.45), (1.36, 0.02, 0.93), "Beam")
    for i in range(5):
        kit.box((0, 0, 1.07 + i * 0.19), (1.38, 0.05, 0.18), "Panel" if i % 2 else "LogB")
    for z in (0.96, 1.94):
        kit.box((0, 0.005, z), (1.40, 0.09, 0.08), "Beam")
    _shingles(kit, 0.975, 0.36, 2.06, 2.34, roof_mats, rng, courses=2, width=0.33)
    kit.box((0, 0, 2.35), (1.98, 0.10, 0.05), "Beam")
    kit.build("Frame", parent=root)
    for i, (x, z, w, h, turn, mat) in enumerate(papers):
        sheet = MeshKit()
        rot = Matrix.Rotation(math.radians(turn), 3, "Y")
        sheet.box((x, 0.034, z), (w, 0.008, h), mat, rot=rot)
        for line in range(4 if mat == "Paper" else 0):
            wide = w * (0.45 if line == 0 else 0.72)
            sheet.box(Vector((x, 0.0385, z)) + rot @ Vector((-(w * 0.72 - wide) / 2, 0, h * (0.22 - 0.15 * line))), (wide, 0.003, 0.012), "Beam", rot=rot)
        pin = Vector((x, 0, z)) + rot @ Vector((0, 0, h / 2 - 0.03))
        sheet.rod(pin + Y * 0.034, pin + Y * 0.055, 0.014, "Flag", sides=6)
        sheet.build(f"Paper{i + 1}", (x, 0.034, z + h / 2), root)
    empty("SheetArea", (0, 0.04, 1.45), root)
    empty("ReadMark", (0, 0.62, 0), root)
    return root


def notice_board():
    return _board("NoticeBoard", ("RoofRed", "RoofRedDark"),
                  [(-0.42, 1.58, 0.32, 0.42, 3, "Paper"), (0.0, 1.42, 0.34, 0.46, -2, "Paper"), (0.42, 1.55, 0.30, 0.40, 4, "Paper")], 1)


def notice_board_refuge():
    return _board("NoticeBoardRefuge", ("RoofBlue", "RoofBlueDark"),
                  [(-0.28, 1.45, 0.62, 0.68, -1, "Paper"), (0.38, 1.56, 0.30, 0.40, 3, "Paper")], 2)


def portfolio():
    """Portafolios abierto, colocado respecto al personaje como lo sujeta en portfolio_read."""
    root = empty("Portfolio")
    kit = MeshKit()
    for s in (-1, 1):
        kit.box((s * 0.115, 0, 0), (0.22, 0.30, 0.015), "Leather")
        kit.box((s * 0.110, 0, 0.012), (0.19, 0.26, 0.01), "Paper")
        for i in range(5):
            kit.box((s * 0.110 - (0.02 if i == 4 else 0), 0.085 - 0.04 * i, 0.0185), (0.10 if i == 4 else 0.14, 0.008, 0.003), "Beam")
    book = kit.build("Book", parent=root)
    book.location = (-0.03, 0.40, 1.14)      # clips.FOLDER
    book.rotation_euler.x = math.radians(28)
    return root


def workbench():
    """Banco de trabajo al aire libre: mesa, panel con herramientas, tornillo y una rueda de repuesto."""
    root = empty("Workbench")
    kit = MeshKit()
    for x in (-0.82, 0.82):
        for y in (-0.28, 0.28):
            kit.box((x, y, 0.36), (0.10, 0.10, 0.92), "Beam", bevel=0.01)
        kit.box((x, 0, 0.22), (0.07, 0.56, 0.08), "Beam")
        kit.box((x, -0.33, 1.05), (0.09, 0.06, 2.10), "Beam", bevel=0.01)
    for i in range(4):
        kit.box((0, -0.27 + i * 0.18, 0.86), (1.90, 0.17, 0.06), "Panel" if i % 2 else "LogB")
    kit.box((0, 0, 0.24), (1.64, 0.50, 0.04), "Panel")
    for i in range(4):
        kit.box((0, -0.30, 1.22 + i * 0.22), (1.72, 0.03, 0.21), "LogB" if i % 2 else "Panel")
    # Herramientas colgadas.
    kit.rod((-0.60, -0.26, 1.30), (-0.60, -0.26, 1.80), 0.018, "Wood", sides=6)
    kit.box((-0.60, -0.26, 1.82), (0.20, 0.05, 0.07), "Steel", bevel=0.008)
    kit.rod((-0.28, -0.27, 1.36), (-0.28, -0.27, 1.72), 0.016, "SteelDark", sides=6)
    kit.ring((-0.28, -0.27, 1.77), Y, 0.045, 0.014, "SteelDark", 10, 5)
    kit.ring((0.18, -0.25, 1.62), Y, 0.17, 0.022, "ToolOrange", 14, 5)
    kit.ring((0.18, -0.21, 1.62), Y, 0.13, 0.020, "ToolOrange", 14, 5)
    kit.box((0.62, -0.26, 1.60), (0.16, 0.03, 0.50), "ToolOrange", bevel=0.006)
    # Tornillo de banco, caja y rueda de repuesto.
    kit.box((-0.62, 0.20, 0.95), (0.14, 0.20, 0.12), "SteelDark", bevel=0.012)
    kit.box((-0.62, 0.36, 0.98), (0.14, 0.05, 0.10), "Steel", bevel=0.008)
    kit.rod((-0.62, 0.38, 0.95), (-0.62, 0.50, 0.95), 0.016, "Steel", sides=6)
    kit.box((0.35, 0.02, 0.98), (0.44, 0.22, 0.18), "RoofRed", bevel=0.015)
    kit.rod((0.20, 0.02, 1.11), (0.50, 0.02, 1.11), 0.014, "SteelDark", sides=6)
    kit.ring((0.30, 0.42, 0.33), Y, 0.25, 0.10, "Rubber", 14, 7)
    kit.rod((0.30, 0.37, 0.33), (0.30, 0.47, 0.33), 0.16, "Steel", sides=10)
    kit.build("Bench", parent=root)
    empty("WorkMark", (0, 1.0, 0), root)
    return root


BUILDERS = {"portfolio": portfolio, "workbench": workbench, "cabin": cabin, "refuge": refuge, "lookout": lookout, "notice_board": notice_board, "notice_board_refuge": notice_board_refuge}
