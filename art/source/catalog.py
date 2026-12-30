"""Fichas de los modelos, por grupos, y una escena con todo a escala.

  blender --background --factory-startup --python art/source/catalog.py -- DESTINO [ficha ...]
"""
import math
import random
import pathlib
import sys

import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy  # noqa: E402
import clips  # noqa: E402
import places_model  # noqa: E402
import scenery_model  # noqa: E402
import studio  # noqa: E402
import vehicle_model as car  # noqa: E402
from references import Stage, pose_rig, read, write  # noqa: E402


def shots(stage, path, size, views):
    tiles = []
    for i, (target, direction, ortho) in enumerate(views):
        studio.aim(stage.camera, target, direction, ortho=ortho)
        tile = path.with_name(f"_{path.stem}_{i}.png")
        studio.shoot(tile)
        tiles.append(read(tile, size))
        tile.unlink()
    write(path, np.concatenate(tiles, axis=1))


def character(stage, path):
    stage.put(clips.BY_NAME["idle"], 0.0)
    shots(stage, path, (420, 640), [((0, 0, 0.90), d, 2.05) for d in ((0, 1, 0.12), (0.8, 1, 0.25), (1, 0, 0.12), (-0.7, -1, 0.25))])


def tools(stage, path):
    stage.floor.location.z = -0.35
    stage.show({o for t in stage.tools.values() for o in stage.tree(t)})
    views = []
    for i, name in enumerate(stage.tools):
        stage.tools[name].matrix_world = Matrix.Translation((i * 3, 0, 0))
        middle = {"rake": 0.03, "chainsaw": 0.17, "shovel": 0.17}.get(name, 0.0)
        views.append(((i * 3, middle, 0), (0.9, 0.25, 0.75), 1.2 if name == "chainsaw" else 1.95))
    shots(stage, path, (380, 420), views)


def vehicle(stage, path):
    stage.floor.location.z = car.GROUND
    stage.show(stage.chassis)
    shots(stage, path, (560, 480), [((0, 0, 0.45), d, 4.1) for d in ((-0.8, 1, 0.45), (-1, 0, 0.16), (-0.8, -1, 0.55))])


def scale(stage, path):
    stage.put(clips.BY_NAME["hold_shovel"], 0.0)
    everything = {o for t in stage.tools.values() for o in stage.tree(t)} | set(stage.tree(stage.rig)) | stage.chassis
    stage.show(everything)
    stage.vehicle.matrix_world = Matrix.Translation((1.75, -0.3, -car.GROUND)) @ Matrix.Rotation(math.radians(25), 4, "Z")
    for i, name in enumerate(("tamper", "rake", "chainsaw", "pickaxe")):
        stage.tools[name].matrix_world = Matrix.Translation((-0.75 - i * 0.55, 0.35, 0.12)) @ Matrix.Rotation(math.radians(8), 4, "Z")
    shots(stage, path, (1400, 640), [((0.35, 0, 0.95), (-0.12, 1, 0.36), 6.4)])


def lay_out(stage, path, size, models, floor=0.0):
    """Una casilla por modelo: (nombre, altura a la que se mira, dirección, encuadre, escala)."""
    stage.floor.location.z = floor
    everything, views = set(), []
    for i, (name, middle, direction, ortho, grow) in enumerate(models):
        root = BUILDERS[name]()
        root.location, root.scale = (i * 30, 0, 0), (grow,) * 3
        everything |= set(stage.tree(root))
        views.append(((i * 30, 0, middle), direction, ortho))
    stage.show(everything)
    shots(stage, path, size, views)


def places(stage, path):
    lay_out(stage, path, (560, 520), [("cabin", 1.9, (0.7, 1, 0.42), 9.0, 1), ("cabin", 1.9, (-0.9, -0.9, 0.42), 9.0, 1),
                                      ("refuge", 2.7, (0.6, 1, 0.38), 10.4, 1), ("refuge", 2.7, (-1, -0.7, 0.38), 10.4, 1)])


def boards(stage, path):
    stage.put(clips.BY_NAME["board_read"], 0.4)
    stage.rig.matrix_world = Matrix.Translation((60, 0.62, 0)) @ Matrix.Rotation(math.pi, 4, "Z")
    hero = set(stage.tree(stage.rig))
    roots = []
    for i, name in enumerate(("notice_board", "notice_board_refuge", "notice_board")):
        root = BUILDERS[name]()
        root.location.x = i * 30
        roots += stage.tree(root)
    stage.show(hero | set(roots))
    shots(stage, path, (560, 560), [((0, 0, 1.2), (0.45, 1, 0.12), 2.9), ((30, 0, 1.2), (0.45, 1, 0.12), 2.9), ((60, 0.2, 1.15), (1, 0.55, 0.25), 3.0)])


def forest(stage, path):
    side = (0.3, 1, 0.25)
    lay_out(stage, path, (400, 640), [("fir_slim", 2.6, side, 6.4, 1), ("fir_wide", 2.6, side, 6.4, 1), ("fir_dead", 2.6, side, 6.4, 1),
                                      ("bush", 0.3, side, 2.6, 1), ("grass_tuft", 0.42, side, 1.5, 1)])


def rocks(stage, path):
    side = (0.3, 1, 0.5)
    lay_out(stage, path, (300, 340), [("rock_a", 0.2, side, 1.6, 1), ("rock_b", 0.2, side, 1.6, 1), ("rock_c", 0.2, side, 1.6, 1),
                                      ("stone_a", 0.08, side, 0.75, 0.4), ("stone_b", 0.08, side, 0.75, 0.4), ("gravel_chip", 0.02, side, 0.13, 0.08), ("earth_clod", 0.02, side, 0.13, 0.08)])


def wood(stage, path):
    side = (0.35, 1, 0.42)
    lay_out(stage, path, (340, 440), [("stump", 0.12, (0.3, 1, 0.8), 1.0, 1), ("log", 0.4, (0.3, 1, 0.7), 1.7, 1), ("supply_crate", 0.12, (0.5, 1, 0.6), 0.6, 1),
                                      ("signpost", 1.15, side, 3.1, 1), ("fence", 0.5, side, 3.1, 1), ("fence_broken", 0.5, side, 3.1, 1)], 0.0)


def scene(stage, path):
    """Todo junto a su escala real, como podría verse la salida de la cabaña."""
    stage.put(clips.BY_NAME["board_read"], 0.4)
    everything = set(stage.tree(stage.rig)) | stage.chassis
    rng = random.Random(12)

    def add(name, x, y, turn=0.0, grow=1.0, z=0.0):
        root = BUILDERS[name]()
        root.location, root.scale, root.rotation_euler.z = (x, y, z), (grow,) * 3, math.radians(turn)
        everything.update(stage.tree(root))
        return root

    add("cabin", -3.6, 0, -8)
    add("notice_board", 0.9, 1.6, -14)
    stage.rig.matrix_world = Matrix.Translation((1.05, 2.2, 0)) @ Matrix.Rotation(math.radians(166), 4, "Z")
    stage.vehicle.matrix_world = Matrix.Translation((4.3, 2.0, -car.GROUND)) @ Matrix.Rotation(math.radians(18), 4, "Z")
    for i in range(3):
        add("supply_crate", 2.35 + i * 0.34, 2.9, rng.uniform(-6, 6))
    add("supply_crate", 2.52, 2.9, 8, z=0.235)
    for x, y in ((-9, -4), (-7, -6.5), (-4.5, -5.2), (-2, -6.6), (0.6, -4.8), (3, -6.4), (5.6, -4.6), (8, -6.2), (9.6, -3.2), (-10.5, -1), (7.6, -2.2), (-11, -6), (11.5, -5.4), (1.8, -8), (-6, -8.6), (6.6, -8.4)):
        add(rng.choice(("fir_slim", "fir_slim", "fir_wide")), x, y, rng.uniform(0, 360), rng.uniform(0.95, 1.35))
    add("fir_dead", 9.4, 0.2, 40, 1.1)
    for i, (x, y) in enumerate(((7.7, 1.2), (8.5, 2.4), (-8.4, 2.6))):
        add(("rock_a", "rock_b", "rock_c")[i], x, y, i * 70, 1.0 + 0.1 * i)
    for x, y in ((7.0, 3.3), (5.9, 4.3), (0.0, 4.4), (-2.2, 4.9), (7.9, 4.0), (3.2, 5.0)):
        add(rng.choice(("stone_a", "stone_b")), x, y, rng.uniform(0, 360), rng.uniform(0.2, 0.4))
    add("stump", -7.4, 3.4, 20, 1.2)
    fallen = add("log", -6.3, 4.4, 0, 1.2, 0.18)
    fallen.rotation_euler = (math.radians(90), 0, math.radians(70))
    add("signpost", 2.0, -0.6, 0)
    for i in range(3):
        add("fence", -8.2 + i * 2, 5.9 + i * 0.1, 3)
    add("fence_broken", -2.2, 6.15, 3)
    for i in range(9):
        add("bush", rng.uniform(-10, 10), rng.uniform(-3.6, -2.6), rng.uniform(0, 360), rng.uniform(0.7, 1.2))
    for i in range(130):
        x, y = rng.uniform(-10, 10), rng.uniform(-3, 7)
        if abs(x + 3.6) < 3.2 and abs(y) < 3 or 0 < x < 6.5 and 0 < y < 5:
            continue
        add("grass_tuft", x, y, rng.uniform(0, 360), rng.uniform(0.18, 0.34))
    stage.show(everything)
    shots(stage, path, (1600, 820), [((-0.4, 0, 1.7), (0.16, 1, 0.38), 17.5)])


BUILDERS = {**places_model.BUILDERS, **scenery_model.BUILDERS}
PAGES = {"character": (420, 640), "tools": (380, 420), "vehicle": (560, 480), "scale": (1400, 640), "places": (560, 520), "boards": (560, 560),
         "forest": (400, 640), "rocks": (300, 340), "wood": (340, 440), "scene": (1600, 820)}

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    out = pathlib.Path(args[0]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    for name, size in PAGES.items():
        if args[1:] and name not in args[1:]:
            continue
        stage = Stage(size)
        if name in ("places", "boards", "forest", "rocks", "wood", "scene"):
            # El sol, de cara a las fachadas, y suelo para toda la fila de casillas.
            bpy.data.objects["Sun"].rotation_euler.z += math.pi
            stage.floor.scale = (10, 10, 1)
        bpy.context.scene.eevee.taa_render_samples = 48
        globals()[name](stage, out / f"{name}.png")
