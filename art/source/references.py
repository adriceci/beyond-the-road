"""Tiras de fotogramas de cada animación, con la herramienta y el objeto con el que se usa.

  blender --background --factory-startup --python art/source/references.py -- DESTINO [clip ...]
"""
import math
import pathlib
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import character_model  # noqa: E402
import clips  # noqa: E402
import meshkit  # noqa: E402
import places_model  # noqa: E402
import rigging  # noqa: E402
import studio  # noqa: E402
import tools_model  # noqa: E402
import vehicle_model as car  # noqa: E402
from meshkit import X, Y, Z, MeshKit  # noqa: E402

TILE = (300, 330)
FRAMES = 6


def pose_rig(rig, matrices, root=None):
    inverse = (root or Matrix()).inverted()
    world = {}
    for name in character_model.BONES:
        rest = rig.data.bones[name].matrix_local
        delta = Matrix() if name == "Root" else inverse @ matrices[name]
        world[name] = Matrix.Translation(delta.translation) @ (delta.to_3x3() @ rest.to_3x3()).to_4x4()
        parent = rigging.PARENT[name]
        if parent:
            base = rig.data.bones[parent].matrix_local.inverted() @ rest
            bone = rig.pose.bones[name]
            bone.rotation_mode = "QUATERNION"
            bone.matrix_basis = base.inverted() @ world[parent].inverted() @ world[name]


def props():
    """Objetos de apoyo. No se exportan."""
    out = {}

    def add(name, kit, place=(0, 0, 0)):
        obj = kit.build("Prop_" + name)
        obj.location = place
        out[name] = obj

    k = MeshKit(); k.rod((0, 0, 0), (0, 0, 2.6), 0.15, "Leather", 0.13, 9); add("tree", k, (-0.12, 0.80, 0))
    k = MeshKit(); k.rod((0, 0, 0), (0, 0, 0.30), 0.16, "Leather", 0.14, 9); add("stump", k, (0, 1.05, 0))
    k = MeshKit(); k.rod((-0.9, 0, 0), (0.9, 0, 0), 0.15, "Leather", 0.14, 9); add("log", k, (0, 0.85, 0.15))
    k = MeshKit(); k.rod((0, 0, 0), (0, 1.3, 0), 0.13, "Leather", 0.12, 9); add("drag", k, (0.35, 0.5, 0.27))
    k = MeshKit(); k.loft([((0, 0, 0), X, Y, 0.45, 0.42), ((0, 0, 0.25), X, Y, 0.50, 0.45), ((0.03, 0, 0.48), X, Y, 0.30, 0.28)], "Stone", 7)
    add("rock", k, (0, 1.22, 0))
    k = MeshKit(); k.box((0, 0, 1.3), (0.9, 0.05, 0.7), "Wood")
    for s in (-1, 1):
        k.box((s * 0.4, 0.02, 0.8), (0.07, 0.07, 1.6), "Leather")
    k.box((0.05, -0.03, 1.32), (0.36, 0.01, 0.46), "PaintLight"); add("board", k, (0, 0.62, 0))
    centre, radius = clips.PUSH_LOG
    k = MeshKit(); k.rod((-0.9, 0, 0), (0.9, 0, 0), radius, "Leather", radius * 0.95, 9); add("roll", k, centre)
    out["folder"] = places_model.portfolio().children[0]
    k = MeshKit(); k.loft([((0, 0, -0.10), X, Y, 0.13, 0.12), ((0, 0, 0.02), X, Y, 0.17, 0.16), ((0.01, 0, 0.14), X, Y, 0.09, 0.09)], "Stone", 7)
    add("stone", k, (0, 0.50, 0.95))
    k = MeshKit(); k.box((0, 0, 0), (0.30, 0.26, 0.24), "Canvas", bevel=0.03); add("bag", k)
    return out


class Stage:
    def __init__(self, size):
        meshkit.reset_scene(clips.FPS)
        self.rig = character_model.build()
        self.vehicle = car.build()
        self.tools = {name: build() for name, build in tools_model.BUILDERS.items()}
        self.props = props()
        self.camera, self.floor = studio.setup(size, samples=8)
        self.chassis = set(self.tree(self.vehicle))

    def tree(self, obj):
        return [obj, *obj.children_recursive]

    def show(self, objects):
        for obj in bpy.data.objects:
            if obj not in (self.camera, self.floor) and obj.type == "MESH":
                obj.hide_render = obj not in objects

    def put(self, clip, time):
        if isinstance(clip, PartClip):
            return set_part(self, clip, time)
        matrices, _ = clip.at(time)
        prop = clip.prop
        inside = clip.root is not None
        pose_rig(self.rig, matrices, clip.root)
        self.rig.matrix_world = clip.root or Matrix()
        visible = set(self.tree(self.rig))
        self.floor.location.z = car.GROUND if inside else 0
        self.vehicle.matrix_world = Matrix()
        for part in ("DoorLeft", "Tailgate", "SteeringWheel", "FrontLeft", "FrontRight"):
            bpy.data.objects[part].rotation_mode = "QUATERNION"
            bpy.data.objects[part].rotation_quaternion = (1, 0, 0, 0)
        if prop in ("car", "bed_load", "bed_unload", "gate"):
            visible |= self.chassis
            if inside:
                # La mochila no cabe en el asiento: el juego la oculta al subir.
                visible.discard(bpy.data.objects["Backpack"])
            if clip.name.startswith("drive"):
                visible -= {bpy.data.objects[n] for n in ("Glass", "RoofGear", "DoorLeft", "DoorGlassLeft", "DoorGlassRight")}
            if prop == "gate":
                self.vehicle.matrix_world = Matrix.Translation((0, 2.12, -car.GROUND))
            elif prop != "car":
                self.vehicle.matrix_world = (Matrix.Translation(Vector((-1.10, -1.0, car.GROUND))) @ Matrix.Rotation(math.radians(-90), 4, "Z")).inverted()
            for name, _, _, parts in clips.VEHICLE:
                if name == clip.name or (name, clip.name) in (("steer", "drive_steer"), ("tailgate_dump", "cargo_dump")):
                    for part, (channel, function) in parts.items():
                        bpy.data.objects[part].rotation_quaternion = clips.part_rotation(channel, function(time))
        elif prop == "air":
            # En el juego sube el cuerpo entero; aquí se imita para que se entienda.
            self.rig.matrix_world = Matrix.Translation(Z * height(clip, time))
        elif prop:
            visible.add(self.props[prop])
            if prop == "roll":
                self.props[prop].rotation_euler.x = -math.radians(280) * time / clip.length
        if (prop == "bed_load" and time < 0.5) or (prop == "bed_unload" and time > 0.35):
            self.props["bag"].matrix_world = matrices["Tool"]
            visible.add(self.props["bag"])
        tool = clip.tool or {"tool_swap": "pickaxe" if time < 0.2 else "shovel"}.get(clip.name)
        if tool:
            self.tools[tool].matrix_world = matrices["Tool"]
            visible |= set(self.tree(self.tools[tool]))
            load = bpy.data.objects["Load"]
            full = {"shovel_dig": time >= 0.34 or time < 0.03, "shovel_deposit": time < 0.22}.get(clip.name, False)
            if not full:
                visible.discard(load)
        self.show(visible)

    def frame(self, clip):
        """Encuadre: el mismo para todos los fotogramas de una animación."""
        if isinstance(clip, PartClip):
            studio.aim(self.camera, *clip.view[:2], ortho=clip.view[2])
        elif clip.name.startswith("drive"):
            studio.aim(self.camera, (-0.2, 0.08, 0.55), (-1, 0.42, 0.30), ortho=1.55)
        elif clip.root is not None:
            studio.aim(self.camera, (-0.75, -0.10, 0.40), (-0.7, -1.0, 0.45), ortho=2.7)
        elif clip.prop == "gate":
            studio.aim(self.camera, (0, 0.35, 0.95), (1, -0.55, 0.45), ortho=2.6)
        elif clip.prop in ("bed_load", "bed_unload"):
            studio.aim(self.camera, (0, 0.35, 0.95), (1, -0.45, 0.45), ortho=2.4)
        elif clip.prop == "air":
            studio.aim(self.camera, (0, 0.05, 1.55), (1, 0.45, 0.22), ortho=3.4)
        elif clip.prop == "folder":
            studio.aim(self.camera, (0, 0.10, 1.10), (1, 0.75, 0.45), ortho=1.7)
        elif clip.prop == "board":
            studio.aim(self.camera, (0, 0.30, 0.92), (1, -0.8, 0.35), ortho=2.3)
        elif clip.name == "pickaxe_break":
            studio.aim(self.camera, (0, 0.40, 1.12), (1, 0.42, 0.28), ortho=2.85)
        elif clip.tool or clip.prop:
            studio.aim(self.camera, (0, 0.45, 0.88), (1, 0.42, 0.28), ortho=2.35)
        else:
            studio.aim(self.camera, (0, 0.05, 0.92), (1, 0.45, 0.22), ortho=2.15)


def height(clip, time):
    """Altura del salto: sube 1,15 m con la gravedad del juego."""
    return 1.15 - 4.9 * (0.484 - time) ** 2 if clip.name == "jump_rise" else 0.45


def read(path, size):
    image = bpy.data.images.load(str(path))
    pixels = np.empty(size[0] * size[1] * 4, np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(size[1], size[0], 4)


def write(path, pixels):
    h, w = pixels.shape[:2]
    image = bpy.data.images.new("Strip", w, h)
    image.pixels.foreach_set(pixels.astype(np.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


class PartClip:
    """Animación de una pieza del vehículo, sin personaje."""
    VIEWS = {"steer": ((0, 0.3, 0.35), (-0.8, 1, 0.55), 3.4), "suspension": ((0, 0, 0.35), (-1, 0.25, 0.10), 4.2),
             "wheels_roll": ((0, 0, 0.35), (-1, 0.12, 0.08), 4.0), "tailgate_dump": ((0, -0.6, 0.4), (-0.7, -1, 0.5), 2.8)}

    def __init__(self, name):
        self.name, self.length, self.loop, self.parts = next(c for c in clips.VEHICLE if c[0] == name)
        self.view = self.VIEWS.get(name, ((0, 0, 0.45), (-0.8 if "left" in name else 0.8, 0.9, 0.5), 3.9))


def set_part(stage, clip, time):
    stage.floor.location.z = car.GROUND
    stage.vehicle.matrix_world = Matrix()
    for _, _, _, parts in clips.VEHICLE:
        for part in parts:
            bpy.data.objects[part].rotation_mode = "QUATERNION"
            bpy.data.objects[part].rotation_quaternion = (1, 0, 0, 0)
            if part.endswith("Visual"):
                bpy.data.objects[part].location.z = car.REST - car.TRAVEL
    for part, (channel, function) in clip.parts.items():
        obj = bpy.data.objects[part]
        obj.rotation_mode = "QUATERNION"
        if channel == "lift":
            # El suelo no se mueve: baja la carrocería cuando se comprime la suspensión.
            obj.location.z = function(time)
            stage.vehicle.location.z = car.REST - car.TRAVEL - function(time)
        else:
            obj.rotation_quaternion = clips.part_rotation(channel, function(time))
    stage.show(stage.chassis)


def video(stage, clip, path):
    """El movimiento a su velocidad real. Los bucles se repiten hasta durar al menos 2 s."""
    scene = bpy.context.scene
    repeats = math.ceil(2.0 / clip.length) if clip.loop else 1
    pause = 0 if clip.loop else 12
    scene.render.fps = clips.FPS
    scene.render.resolution_x, scene.render.resolution_y = 432, 480
    scene.render.image_settings.media_type = "VIDEO"
    scene.render.ffmpeg.format, scene.render.ffmpeg.codec = "MPEG4", "H264"
    frames = round(clip.length * clips.FPS)
    scene.frame_start, scene.frame_end = 0, frames * repeats + pause
    update = lambda s, *_: stage.put(clip, (s.frame_current % frames if clip.loop else min(s.frame_current, frames)) / clips.FPS)
    bpy.app.handlers.frame_change_pre.append(update)
    scene.render.filepath = str(path)
    bpy.ops.render.render(animation=True)
    bpy.app.handlers.frame_change_pre.clear()
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x, scene.render.resolution_y = TILE


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    films = "--video" in args
    args = [a for a in args if a != "--video"]
    out = pathlib.Path(args[0]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    stage = Stage(TILE)
    parts = [c[0] for c in clips.VEHICLE if c[0] not in clips.BY_NAME]
    for name in args[1:] or list(clips.BY_NAME) + parts:
        clip = clips.BY_NAME.get(name) or PartClip(name)
        if films:
            stage.frame(clip)
            video(stage, clip, out / f"{name}.mp4")
            continue
        stage.frame(clip)
        tiles = []
        for i in range(FRAMES):
            time = clip.length * i / (FRAMES if clip.loop else FRAMES - 1)
            stage.put(clip, time)
            tile = out / f"_{name}_{i}.png"
            studio.shoot(tile)
            pixels = read(tile, TILE)
            pixels[:, -2:, :3] = 1.0
            tiles.append(pixels)
            tile.unlink()
        write(out / f"{name}.png", np.concatenate(tiles, axis=1))


if __name__ == "__main__":
    main()
