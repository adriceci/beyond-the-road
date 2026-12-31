"""Genera los modelos con sus animaciones, los .blend editables y los .glb para Godot.

  blender --background --factory-startup --python-exit-code 1 --python art/source/build.py
"""
import math
import pathlib
import sys

import bpy
from mathutils import Quaternion, Vector

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import character_model  # noqa: E402
import clips  # noqa: E402
import meshkit  # noqa: E402
import places_model  # noqa: E402
import rigging  # noqa: E402
import scenery_model  # noqa: E402
import tools_model  # noqa: E402
import vehicle_model  # noqa: E402

EXPORT, BLEND = HERE.parent / "export", HERE.parent / "blend"


def export(name):
    # Sin "optimizar": eso borra los huesos quietos, que en Godot volverían a la postura en T.
    scene = bpy.context.scene
    for obj in bpy.data.objects:
        if obj.animation_data:
            obj.animation_data.action = None
    bpy.ops.export_scene.gltf(filepath=str(EXPORT / f"{name}.glb"), export_format="GLB", export_yup=True, export_apply=False,
                              export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                              export_optimize_animation_size=False,
                              export_skins=True, export_morph=True, export_morph_normal=False, export_cameras=False, export_lights=False)
    scene.frame_set(0)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND / f"{name}.blend"), compress=True)


def build_character():
    meshkit.reset_scene(clips.FPS)
    rig = character_model.build()
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    worst = {}
    for clip in clips.CHARACTER:
        solved = [clip.at(i / clips.FPS) for i in range(clip.frames + 1)]
        rigging.bake(rig, clip.export_name(), [m for m, _ in solved], clip.root)
        for i, (_, errors) in enumerate(solved):
            for key, value in errors.items():
                if value > 0.004 and value > worst.get((clip.name, key), (0, 0))[0]:
                    worst[(clip.name, key)] = (value, i / clips.FPS)
    for (clip, limb), (value, when) in worst.items():
        print(f"ALCANCE {clip} {limb}: faltan {value * 1000:.0f} mm en {when:.3f} s")
    bpy.context.scene.frame_end = 160
    print("character", meshkit.triangles(bpy.data.objects), "triángulos,", len(clips.CHARACTER), "animaciones")
    export("character")
    return rig


def build_vehicle(reference=False, name="compact_4x4"):
    """Godot da a cada animación una clave de todas las piezas animadas del archivo. Por eso las
    que mueven ruedas y volante, que en el juego dependen de la física, van en otro archivo."""
    meshkit.reset_scene(clips.FPS)
    vehicle_model.build(name)
    chosen = [c for c in clips.VEHICLE if reference or c[0] not in clips.PHYSICS_DRIVEN]
    for clip, length, loop, parts in chosen:
        times = [i / clips.FPS for i in range(round(length * clips.FPS) + 1)]
        for part, (channel, function) in parts.items():
            obj = bpy.data.objects[part]
            obj.rotation_mode = "QUATERNION"
            if channel == "lift":
                rigging.record(obj, clip, {("location", 2, "Location"): [function(t) for t in times]})
                continue
            values = [clips.part_rotation(channel, function(t)) for t in times]
            for a, b in zip(values, values[1:]):
                if a.dot(b) < 0:
                    b.negate()
            rigging.record(obj, clip + ("-loop" if loop else ""),
                           {("rotation_quaternion", i, "Rotation"): [q[i] for q in values] for i in range(4)})
    print(name, meshkit.triangles(bpy.data.objects), "triángulos,", len(chosen), "animaciones")
    export("compact_4x4_reference" if reference else name)


def build_tools(names):
    for name in names:
        builder = tools_model.BUILDERS[name]
        meshkit.reset_scene(clips.FPS)
        root = builder()
        if name == "chainsaw":
            animate_chainsaw(root)
        print(name, meshkit.triangles(bpy.data.objects), "triángulos")
        export(name)


def build_still(builders, names):
    """Modelos sin animaciones."""
    for name in names:
        meshkit.reset_scene(clips.FPS)
        builders[name]()
        print(name, meshkit.triangles(bpy.data.objects), "triángulos")
        export(name)


def animate_chainsaw(root):
    chain = bpy.data.objects["Chain"]
    chain.shape_key_add(name="Basis")
    advance = chain.shape_key_add(name="Advance")
    for i, co in enumerate(tools_model.chain_vertices(2 * tools_model.CHAIN_LENGTH / tools_model.CHAIN_LINKS)):
        advance.data[i].co = co
    keys = chain.data.shape_keys
    for name, length, shake, moving in clips.CHAINSAW:
        frames = round(length * clips.FPS)
        wave = [math.sin(math.tau * i / frames) for i in range(frames + 1)]
        for obj in (bpy.data.objects["ChainsawMesh"], chain):
            rigging.record(obj, name + "-loop", {("location", 0, "Location"): [shake * w for w in wave],
                                                 ("location", 2, "Location"): [shake * 0.6 * -w for w in wave]})
        if moving:
            rigging.record(keys, name + "-loop", {('key_blocks["Advance"].value', 0, "Advance"): [i / frames for i in range(frames + 1)]})


if __name__ == "__main__":
    EXPORT.mkdir(exist_ok=True)
    BLEND.mkdir(exist_ok=True)
    # Sin nombres lo genera todo; con nombres, solo eso, para lanzar varios a la vez.
    asked = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not asked or "character" in asked:
        build_character()
    for vehicle in vehicle_model.SPECS:
        if not asked or vehicle in asked:
            build_vehicle(name=vehicle)
    if not asked or "compact_4x4_reference" in asked:
        build_vehicle(reference=True)
    build_tools([name for name in tools_model.BUILDERS if not asked or name in asked])
    for group, builders in (("places", places_model.BUILDERS), ("scenery", scenery_model.BUILDERS)):
        build_still(builders, [name for name in builders if not asked or group in asked or name in asked])
