"""Personaje: 1,75 m, un esqueleto con los nombres del perfil humanoide de Godot y un hueso
extra, Tool, donde se cuelga la herramienta. Mira hacia +Y (-Z en Godot), en postura de T."""
import bpy
from mathutils import Vector

from meshkit import X, Y, Z, MeshKit, place

# hueso: (padre, inicio, fin). Los izquierdos se copian en espejo a la derecha.
CENTER = {
    "Root": (None, (0, 0, 0), (0, 0.2, 0)),
    "Hips": ("Root", (0, 0, 0.95), (0, 0, 1.03)),
    "Spine": ("Hips", (0, 0, 1.03), (0, 0, 1.14)),
    "Chest": ("Spine", (0, 0, 1.14), (0, 0, 1.26)),
    "UpperChest": ("Chest", (0, 0, 1.26), (0, 0, 1.43)),
    "Neck": ("UpperChest", (0, 0, 1.43), (0, 0.01, 1.50)),
    "Head": ("Neck", (0, 0.01, 1.50), (0, 0.01, 1.75)),
    "Tool": ("UpperChest", (0.3, 0.2, 1.0), (0.3, 0.2, 1.2)),
}
LEFT = {
    "Shoulder": ("UpperChest", (-0.04, 0, 1.385), (-0.185, 0, 1.385)),
    "UpperArm": ("Shoulder", (-0.185, 0, 1.385), (-0.465, 0, 1.385)),
    "LowerArm": ("UpperArm", (-0.465, 0, 1.385), (-0.725, 0, 1.385)),
    "Hand": ("LowerArm", (-0.725, 0, 1.385), (-0.815, 0, 1.385)),
    "MiddleProximal": ("Hand", (-0.815, 0, 1.385), (-0.860, 0, 1.385)),
    "MiddleIntermediate": ("MiddleProximal", (-0.860, 0, 1.385), (-0.900, 0, 1.385)),
    "UpperLeg": ("Hips", (-0.10, 0, 0.93), (-0.10, 0.005, 0.50)),
    "LowerLeg": ("UpperLeg", (-0.10, 0.005, 0.50), (-0.10, 0, 0.09)),
    "Foot": ("LowerLeg", (-0.10, 0, 0.09), (-0.10, 0.12, 0.03)),
    "Toes": ("Foot", (-0.10, 0.12, 0.03), (-0.10, 0.20, 0.03)),
}
BONES = dict(CENTER)
for _name, (_parent, _a, _b) in LEFT.items():
    for _side, _s in (("Left", 1), ("Right", -1)):
        BONES[_side + _name] = (_parent if _parent in CENTER else _side + _parent,
                                (_a[0] * _s, *_a[1:]), (_b[0] * _s, *_b[1:]))


def build():
    armature = bpy.data.armatures.new("CharacterRig")
    rig = bpy.data.objects.new("Character", armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head, tail) in BONES.items():
        bone = armature.edit_bones.new(name)
        bone.head, bone.tail = head, tail
        if parent:
            bone.parent = armature.edit_bones[parent]
        if name == "Tool":
            # Ejes iguales a los de Godot: la herramienta se cuelga con la transformación a cero.
            bone.align_roll(-Y)
        elif "Leg" in name or name in CENTER:
            bone.align_roll(Y)
        else:
            bone.align_roll(Z)
        bone.use_deform = name not in ("Root", "Tool")
    bpy.ops.object.mode_set(mode="OBJECT")
    body = _body().build("Body")
    body.parent = rig
    body.modifiers.new("Rig", "ARMATURE").object = rig
    pack = _pack().build("Backpack")
    pack.parent = rig
    pack.modifiers.new("Rig", "ARMATURE").object = rig
    return rig


def _body():
    kit = MeshKit()
    ring = lambda z, rx, ry, w, y=0.0, x=0.0: ((x, y, z), X, Y, rx, ry, w)
    # Cadera y chaqueta.
    kit.loft([ring(0.84, 0.150, 0.105, {"Hips": 1}), ring(0.90, 0.172, 0.122, {"Hips": 1}),
              ring(1.00, 0.165, 0.118, {"Hips": 1})], "Trousers", 10, square=0.8)
    kit.loft([ring(0.89, 0.190, 0.140, {"Hips": 1}), ring(0.94, 0.186, 0.138, {"Hips": 1}),
              ring(1.05, 0.166, 0.124, {"Hips": 0.4, "Spine": 0.6}),
              ring(1.16, 0.174, 0.128, {"Spine": 0.4, "Chest": 0.6}),
              ring(1.28, 0.198, 0.138, {"Chest": 0.4, "UpperChest": 0.6}),
              ring(1.38, 0.196, 0.126, {"UpperChest": 1}),
              ring(1.435, 0.130, 0.095, {"UpperChest": 1}), ring(1.455, 0.075, 0.075, {"UpperChest": 1})],
             "Jacket", 10, square=0.8)
    # Cinturón, cremallera y bolsillos.
    kit.loft([ring(1.000, 0.180, 0.135, {"Hips": 0.7, "Spine": 0.3}), ring(1.035, 0.176, 0.132, {"Hips": 0.5, "Spine": 0.5})],
             "Leather", 10, square=0.8)
    kit.box((0, 0.136, 1.018), (0.05, 0.02, 0.04), "Steel", {"Hips": 0.6, "Spine": 0.4})
    kit.box((0, 0.135, 1.29), (0.022, 0.016, 0.22), "JacketDark", {"Chest": 0.4, "UpperChest": 0.6})
    for s in (-1, 1):
        kit.box((s * 0.095, 0.130, 1.30), (0.085, 0.022, 0.085), "JacketDark", {"Chest": 0.3, "UpperChest": 0.7}, 0.006)
        kit.box((s * 0.105, 0.130, 0.945), (0.095, 0.022, 0.075), "JacketDark", {"Hips": 1}, 0.006)
    # Cuello alzado, cuello y cabeza.
    kit.loft([ring(1.42, 0.098, 0.092, {"UpperChest": 1}), ring(1.50, 0.088, 0.086, {"UpperChest": 0.5, "Neck": 0.5}, 0.004)],
             "JacketDark", 8)
    kit.loft([ring(1.42, 0.055, 0.055, {"Neck": 1}), ring(1.54, 0.055, 0.058, {"Head": 1}, 0.008)], "Skin", 8)
    head = {"Head": 1}
    kit.loft([ring(1.500, 0.052, 0.058, head, 0.035), ring(1.530, 0.080, 0.090, head, 0.022),
              ring(1.590, 0.098, 0.110, head, 0.012), ring(1.660, 0.102, 0.114, head, 0.008),
              ring(1.720, 0.090, 0.100, head, 0.004), ring(1.745, 0.05, 0.06, head, 0.0)], "Skin", 10, square=0.85)
    kit.box((0, 0.128, 1.598), (0.028, 0.036, 0.042), "Skin", head, 0.008, taper=(0.6, 0.6))
    for s in (-1, 1):
        kit.box((s * 0.041, 0.116, 1.628), (0.018, 0.014, 0.024), "Sole", head, 0.003)
        kit.box((s * 0.042, 0.118, 1.655), (0.040, 0.014, 0.010), "Hair", head)
        kit.box((s * 0.101, 0.005, 1.610), (0.022, 0.034, 0.052), "Skin", head, 0.007)
    # Pelo por detrás y gorro con vuelta.
    kit.loft([ring(1.555, 0.080, 0.050, head, -0.062), ring(1.62, 0.104, 0.075, head, -0.045),
              ring(1.68, 0.106, 0.085, head, -0.036)], "Hair", 8)
    kit.loft([ring(1.660, 0.118, 0.129, head, 0.005), ring(1.705, 0.119, 0.130, head, 0.003)], "Leather", 10, square=0.9)
    kit.loft([ring(1.695, 0.111, 0.121, head, 0.002), ring(1.740, 0.100, 0.108, head, -0.004),
              ring(1.775, 0.068, 0.072, head, -0.012), ring(1.788, 0.02, 0.02, head, -0.014)], "Beanie", 10, square=0.9)
    for side, s in (("Left", -1), ("Right", 1)):
        _arm(kit, side, s)
        _leg(kit, side, s)
    return kit


def _arm(kit, side, s):
    b = lambda name: side + name
    ring = lambda x, ry, rz, w, z=1.385, y=0.0: ((s * x, y, z), Y, Z, ry, rz, w)
    kit.loft([ring(0.115, 0.075, 0.062, {"UpperChest": 0.6, b("Shoulder"): 0.4}, 1.372),
              ring(0.175, 0.078, 0.076, {b("Shoulder"): 0.6, b("UpperArm"): 0.4}, 1.380),
              ring(0.235, 0.068, 0.068, {b("UpperArm"): 1}),
              ring(0.400, 0.056, 0.056, {b("UpperArm"): 1}),
              ring(0.465, 0.054, 0.054, {b("UpperArm"): 0.5, b("LowerArm"): 0.5}),
              ring(0.530, 0.053, 0.053, {b("LowerArm"): 1}),
              ring(0.690, 0.044, 0.044, {b("LowerArm"): 1})], "Jacket", 8)
    kit.loft([ring(0.665, 0.050, 0.050, {b("LowerArm"): 1}), ring(0.705, 0.050, 0.050, {b("LowerArm"): 1})], "JacketDark", 8)
    # Guante: palma, dos tramos de dedos y pulgar.
    hand, near, far = {b("Hand"): 1}, {b("MiddleProximal"): 1}, {b("MiddleIntermediate"): 1}
    kit.loft([ring(0.690, 0.036, 0.034, {b("LowerArm"): 0.5, b("Hand"): 0.5}), ring(0.735, 0.038, 0.030, hand),
              ring(0.760, 0.044, 0.024, hand), ring(0.822, 0.045, 0.021, hand)], "Leather", 8, square=0.7)
    kit.box((s * 0.838, 0, 1.385), (0.050, 0.086, 0.036), "Leather", near, 0.008)
    kit.box((s * 0.880, 0, 1.385), (0.046, 0.080, 0.032), "Leather", far, 0.009)
    kit.rod((s * 0.752, 0.036, 1.376), (s * 0.795, 0.068, 1.362), 0.016, "Leather", 0.013, 6, hand)


def _leg(kit, side, s):
    b = lambda name: side + name
    x0 = s * 0.10
    wide = 1.12
    ring = lambda z, rx, ry, w, y=0.0, x=0.0: ((x0 + s * x, y, z), X, Y, rx * wide, ry * wide, w)
    kit.loft([ring(0.93, 0.070, 0.095, {"Hips": 0.6, b("UpperLeg"): 0.4}, x=-0.012),
              ring(0.85, 0.084, 0.096, {"Hips": 0.2, b("UpperLeg"): 0.8}),
              ring(0.70, 0.077, 0.084, {b("UpperLeg"): 1}),
              ring(0.565, 0.065, 0.070, {b("UpperLeg"): 1}, 0.004),
              ring(0.500, 0.063, 0.068, {b("UpperLeg"): 0.5, b("LowerLeg"): 0.5}, 0.006),
              ring(0.435, 0.062, 0.066, {b("LowerLeg"): 1}, 0.002),
              ring(0.250, 0.058, 0.062, {b("LowerLeg"): 1}, -0.004)], "Trousers", 8)
    # Rodillera, caña de la bota, pie y suela.
    kit.box((x0, 0.066, 0.505), (0.095, 0.034, 0.12), "Leather", {b("UpperLeg"): 0.4, b("LowerLeg"): 0.6}, 0.010)
    kit.loft([ring(0.300, 0.068, 0.072, {b("LowerLeg"): 1}, -0.004), ring(0.265, 0.070, 0.074, {b("LowerLeg"): 1}, -0.004),
              ring(0.140, 0.055, 0.062, {b("LowerLeg"): 1}), ring(0.085, 0.054, 0.066, {b("Foot"): 1})], "Leather", 8, square=0.85)
    foot, toes = {b("Foot"): 1}, {b("Toes"): 1}
    along = lambda y, rx, rz, z, w: ((x0, y, z), X, Z, rx * 1.1, rz, w)
    kit.loft([along(-0.075, 0.040, 0.034, 0.062, foot), along(-0.055, 0.050, 0.046, 0.070, foot),
              along(0.030, 0.053, 0.050, 0.072, foot),
              along(0.120, 0.057, 0.034, 0.058, {b("Foot"): 0.5, b("Toes"): 0.5}),
              along(0.185, 0.050, 0.026, 0.050, toes), along(0.208, 0.030, 0.014, 0.042, toes)], "Leather", 8, square=0.7)
    kit.loft([along(-0.082, 0.044, 0.016, 0.016, foot), along(0.030, 0.052, 0.016, 0.016, foot),
              along(0.120, 0.060, 0.016, 0.016, {b("Foot"): 0.5, b("Toes"): 0.5}),
              along(0.205, 0.042, 0.016, 0.016, toes)], "Sole", 8, square=0.35)


def _pack():
    """Mochila aparte, para poder quitarla o cambiarla."""
    kit = MeshKit()
    w = {"UpperChest": 0.75, "Chest": 0.25}
    kit.box((0, -0.225, 1.200), (0.33, 0.17, 0.42), "Canvas", w, 0.025, taper=(0.9, 0.85))
    kit.box((0, -0.220, 1.420), (0.31, 0.19, 0.06), "Leather", w, 0.018)
    kit.box((0, -0.325, 1.120), (0.22, 0.06, 0.18), "Canvas", w, 0.016)
    kit.box((0, -0.358, 1.180), (0.225, 0.012, 0.05), "Leather", w)
    for s in (-1, 1):
        kit.box((s * 0.18, -0.225, 1.120), (0.055, 0.12, 0.19), "Canvas", w, 0.014)
        kit.box((s * 0.095, -0.318, 1.31), (0.022, 0.012, 0.18), "Leather", w)
        # Correas por delante del pecho.
        x = s * 0.105
        kit.tube([(x, -0.14, 1.40), (x, -0.07, 1.452), (x, 0.04, 1.442), (x, 0.128, 1.375), (s * 0.12, 0.150, 1.28),
                  (s * 0.150, 0.095, 1.17), (s * 0.158, -0.01, 1.11), (s * 0.14, -0.14, 1.09)], 0.017, "Leather", 5, w)
    # Esterilla enrollada.
    kit.rod((-0.23, -0.225, 1.495), (0.23, -0.225, 1.495), 0.062, "Bedroll", sides=10, weight=w)
    for s in (-1, 1):
        kit.rod((s * 0.12 - 0.012, -0.225, 1.495), (s * 0.12 + 0.012, -0.225, 1.495), 0.067, "Leather", sides=10, weight=w)
    return kit
