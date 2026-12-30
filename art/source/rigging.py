"""De una postura descrita con pocos datos a la posición de cada hueso.

Una postura es un diccionario. Todo va en metros y grados, en los ejes del personaje
(X derecha, Y delante, Z arriba, suelo a z = 0):

  hips    desplazamiento de la cadera respecto a estar de pie
  hips_r  giro de la cadera (cabeceo hacia delante, ladeo a la derecha, giro a la izquierda)
  torso   giro añadido del tronco, repartido entre tres huesos (mismo orden)
  look    dirección de la cabeza (cabeceo, ladeo, giro), sin contar el cuerpo
  foot_L  x, y, z de la planta, inclinación (positiva: talón arriba) y giro del pie
  knee_L  hacia dónde apunta la rodilla
  hand_L  punto que agarra la mano, si no sujeta una herramienta
  thumb_L dirección del pulgar
  curl_L  cierre de los dedos, de 0 a 1
  elbow_L hacia dónde apunta el codo
  arm_L   brazo suelto, en vez de hand_L: balanceo del hombro (positivo: adelante), separación
          del cuerpo y flexión del codo, en grados. Cuelga recto, se incline o no el tronco
  tool    punto de agarre de la mano principal
  aim     punto al que apunta la herramienta
  roll    giro de la herramienta sobre su mango
  grip    1 si las manos sujetan la herramienta, 0 si van a hand_L y hand_R
"""
import math

import bpy
from mathutils import Matrix, Quaternion, Vector

from character_model import BONES
from meshkit import X, Y, Z
from tools_model import GRIPS

HEAD = {name: Vector(data[1]) for name, data in BONES.items()}
PARENT = {name: data[0] for name, data in BONES.items()}
SOLE = 0.09           # altura del tobillo sobre la planta
BALL, HEEL = 0.12, -0.07
SLIDE = {"shovel": 0.42, "rake": 0.36}  # lo que puede correr la mano izquierda por el mango
GRIP_AT = (0.105, 0.034)  # distancia de la muñeca al centro del puño, a lo largo y hacia la palma

BASE = {
    "hips": (0, 0, -0.004), "hips_r": (0, 0, 0), "torso": (0, 0, 0), "look": (0, 0, 0),
    "foot_L": (-0.13, 0.03, 0, 0, 6), "foot_R": (0.13, -0.03, 0, 0, -6),
    "knee_L": (-0.12, 1, 0), "knee_R": (0.12, 1, 0),
    "hand_L": (-0.245, 0.058, 0.70), "hand_R": (0.245, 0.058, 0.70),
    "thumb_L": (0.25, 1, 0), "thumb_R": (-0.25, 1, 0),
    "curl_L": (0.35,), "curl_R": (0.35,),
    "elbow_L": (-0.5, -0.8, -0.2), "elbow_R": (0.5, -0.8, -0.2),
    "tool": (0.30, -0.08, 0.92), "aim": (-0.2, 0.8, 1.1), "roll": (0,), "grip": (0,),
}


def euler(pitch, side, yaw):
    """Cabeceo hacia delante, ladeo a la derecha y giro a la izquierda, en grados."""
    return (Quaternion(Z, math.radians(yaw)) @ Quaternion(X, math.radians(-pitch))
            @ Quaternion(Y, math.radians(side)))


def frame(primary, secondary):
    a = Vector(primary).normalized()
    b = Vector(secondary)
    b = b - a * b.dot(a)
    b = b.normalized() if b.length > 1e-6 else a.orthogonal().normalized()
    return Matrix((a, b, a.cross(b))).transposed()


def turn(from_a, from_b, to_a, to_b):
    return (frame(to_a, to_b) @ frame(from_a, from_b).transposed()).to_quaternion()


def bend(start, goal, l1, l2, pole):
    """Articulación de dos tramos. Devuelve codo, final alcanzado, polo y lo que falta para llegar."""
    line = goal - start
    distance = line.length
    reach = min(max(distance, abs(l1 - l2) + 0.02), (l1 + l2) * 0.9995)
    direction = line.normalized()
    side = Vector(pole) - direction * Vector(pole).dot(direction)
    side.normalize()
    along = (l1 * l1 - l2 * l2 + reach * reach) / (2 * reach)
    height = math.sqrt(max(l1 * l1 - along * along, 0))
    return start + direction * along + side * height, start + direction * reach, side, abs(distance - reach)


def swing_arm(joint, body, s, angles, l1, l2):
    """Brazo que cuelga y se balancea. Devuelve codo, muñeca, lado del codo y hacia dónde mira."""
    swing, away, flex = angles
    ahead = body @ Y
    heading = Quaternion(Z, math.atan2(-ahead.x, ahead.y))
    # El antebrazo solo se dobla hacia delante, en el plano del balanceo.
    plane = heading @ Quaternion(Y, math.radians(-s * away))
    point = lambda degrees: plane @ Quaternion(X, math.radians(degrees)) @ -Z
    elbow = joint + point(swing) * l1
    front = plane @ Quaternion(X, math.radians(swing + flex)) @ Y
    return elbow, elbow + point(swing + flex) * l2, -front, front


def tool_matrix(pose, tool):
    grip = GRIPS[tool]
    r = Vector(grip["R"][0])
    if tool == "tamper":
        r.x = 0
    direction = (Vector(pose["aim"]) - Vector(pose["tool"])).normalized()
    side = X - direction * X.dot(direction)
    side.normalize()
    rot = Matrix((side, direction, side.cross(direction))).transposed()
    rot = rot @ Matrix.Rotation(math.radians(pose["roll"][0]), 3, "Y")
    return Matrix.Translation(Vector(pose["tool"]) - rot @ r) @ rot.to_4x4()


def solve(pose, tool=None):
    """Devuelve ({hueso: matriz}, {medida: error})."""
    turnings, heads, errors = {}, {}, {}

    def put(name, rotation):
        parent = PARENT[name]
        turnings[name] = rotation
        heads[name] = heads[parent] + turnings[parent] @ (HEAD[name] - HEAD[parent])

    turnings["Root"], heads["Root"] = Quaternion(), Vector()
    turnings["Hips"] = euler(*pose["hips_r"])
    heads["Hips"] = HEAD["Hips"] + Vector(pose["hips"])

    # Tobillos.
    ankles, soles = {}, {}
    for side in "LR":
        x, y, z, pitch, yaw = pose["foot_" + side]
        flat = Quaternion(Z, math.radians(yaw))
        tilt = flat @ Quaternion(X, math.radians(-pitch))
        pivot = Vector((0, BALL if pitch > 0 else HEEL, 0))
        ankles[side] = Vector((x, y, z)) + flat @ pivot + tilt @ (Vector((0, 0, SOLE)) - pivot)
        soles[side] = (flat, tilt, pitch)

    # Si las piernas no llegan, baja la cadera.
    l1 = (HEAD["LeftLowerLeg"] - HEAD["LeftUpperLeg"]).length
    l2 = (HEAD["LeftFoot"] - HEAD["LeftLowerLeg"]).length
    for side, label in (("L", "Left"), ("R", "Right")):
        offset = turnings["Hips"] @ (HEAD[label + "UpperLeg"] - HEAD["Hips"])
        gap = heads["Hips"] + offset - ankles[side]
        flat = math.hypot(gap.x, gap.y)
        limit = (l1 + l2) * 0.992
        if gap.length > limit and flat < limit and gap.z > 0:
            heads["Hips"].z -= gap.z - math.sqrt(limit * limit - flat * flat)

    third = [v / 3 for v in pose["torso"]]
    body = turnings["Hips"]
    for name in ("Spine", "Chest", "UpperChest"):
        body = body @ euler(*third)
        put(name, body)
    look = euler(*pose["look"])
    put("Neck", body.slerp(look, 0.5))
    put("Head", look)

    for side, label in (("L", "Left"), ("R", "Right")):
        up, low, foot, toes = (label + n for n in ("UpperLeg", "LowerLeg", "Foot", "Toes"))
        hip = heads["Hips"] + turnings["Hips"] @ (HEAD[up] - HEAD["Hips"])
        knee, end, pole, miss = bend(hip, ankles[side], l1, l2, pose["knee_" + side])
        errors["foot_" + side] = miss
        put(up, turn(HEAD[low] - HEAD[up], Y, knee - hip, pole))
        put(low, turn(HEAD[foot] - HEAD[low], Y, end - knee, pole))
        flat, tilt, pitch = soles[side]
        put(foot, tilt)
        put(toes, flat if pitch > 0 else tilt)

    held = tool_matrix(pose, tool) if tool else None
    grip = pose["grip"][0] if tool else 0.0
    palms = {side: Vector(pose["hand_" + side]) for side in "LR"}
    for side, label, s in (("L", "Left", -1), ("R", "Right", 1)):
        point, thumb = Vector(pose["hand_" + side]), Vector(pose["thumb_" + side])
        curl = pose["curl_" + side][0]
        slide = SLIDE.get(tool, 0) if side == "L" else 0
        if grip > 0:
            local, axis = GRIPS[tool][side]
            point = point.lerp(held @ Vector(local), grip)
            thumb = thumb.normalized().lerp(held.to_3x3() @ Vector(axis), grip)
            curl += (1 - curl) * grip
        names = [label + n for n in ("Shoulder", "UpperArm", "LowerArm", "Hand", "MiddleProximal", "MiddleIntermediate")]
        clav, up, low, hand, near, tip = names
        out = X * s
        rest = heads["UpperChest"] + body @ (HEAD[clav] - HEAD["UpperChest"])
        joint = rest + body @ (HEAD[up] - HEAD[clav])
        # La clavícula acompaña un poco, sobre todo si el punto está lejos.
        want = (point - joint)
        far_away = min(max((want.length - 0.45) / 0.25, 0), 1)
        follow = (body @ out).rotation_difference(want.normalized())
        put(clav, Quaternion().slerp(follow, 0.10 + 0.16 * far_away) @ body)
        joint = heads[clav] + turnings[clav] @ (HEAD[up] - HEAD[clav])
        # Los dedos rodean el mango en la dirección que trae el brazo.
        thumb.normalize()
        elbow_pole = Vector(pose["elbow_" + side])
        a = (HEAD[low] - HEAD[up]).length
        b = (HEAD[hand] - HEAD[low]).length

        def wrist_for(target):
            guess = joint + (target - joint) * 0.5 + elbow_pole.normalized() * 0.12
            fingers = target - guess
            rotation = turn(out, Y, fingers - thumb * fingers.dot(thumb), thumb)
            return rotation, target - rotation @ (out * GRIP_AT[0] - Z * GRIP_AT[1])

        # La mano izquierda se desliza por el mango hacia la derecha cuando no llega.
        shaft = held.to_3x3() @ Y * -slide if slide and grip > 0 else Vector()
        low_u, high_u = 0.0, 1.0
        far = lambda u: (wrist_for(point + shaft * u)[1] - joint).length > (a + b) * 0.985
        if shaft.length and far(0.0):
            for _ in range(12):
                middle = (low_u + high_u) / 2
                low_u, high_u = (middle, high_u) if far(middle) else (low_u, middle)
            point = point + shaft * high_u
        if "arm_" + side in pose:
            elbow, end, pole, front = swing_arm(joint, body, s, pose["arm_" + side], a, b)
            rotation = turn(out, Y, end - elbow, front)
            palms[side] = end + rotation @ (out * GRIP_AT[0] - Z * GRIP_AT[1])
        else:
            rotation, wrist = wrist_for(point)
            elbow, end, pole, miss = bend(joint, wrist, a, b, elbow_pole)
            errors["hand_" + side] = miss
        put(up, turn(out, -Y, elbow - joint, pole))
        put(low, turn(out, -Y, end - elbow, pole))
        put(hand, rotation)
        close = lambda degrees: Quaternion(Y, math.radians(s * degrees * curl))
        put(near, rotation @ close(85))
        put(tip, rotation @ close(175))

    matrices = {}
    if tool is None and "carry" in pose:
        # La mano derecha lleva la herramienta suelta mientras se cambia.
        held = tool_matrix(merge(pose, {"tool": pose["hand_R"]}), "pickaxe")
    for name in BONES:
        if name != "Tool":
            matrices[name] = Matrix.Translation(heads[name]) @ turnings[name].to_matrix().to_4x4()
    if held:
        matrices["Tool"] = held
    else:
        # Sin herramienta, el hueso queda entre las manos y sirve para colgar un bulto.
        middle = (palms["L"] + palms["R"]) / 2
        matrices["Tool"] = Matrix.Translation(middle) @ body.to_matrix().to_4x4()
    return matrices, errors


# --- Curvas ---------------------------------------------------------------

def merge(*poses):
    out = {}
    for pose in poses:
        out.update({k: tuple(v) if isinstance(v, (tuple, list, Vector)) else (v,) for k, v in pose.items()})
    return out


def sample(keys, time, loop=False, base=BASE):
    """Interpola posturas [(segundo, postura)]. Lo que una clave no dice lo toma de base."""
    keys = [(t, merge(pose)) for t, pose in keys]
    names = set(base)
    for _, pose in keys:
        names |= set(pose)
    result = {}
    for name in names:
        points = [(t, pose[name]) for t, pose in keys if name in pose]
        if not points:
            result[name] = base[name]
            continue
        result[name] = _curve(points, time, loop, keys[-1][0])
    return result


def _curve(points, time, loop, length):
    if len(points) == 1 or time <= points[0][0]:
        if not (loop and len(points) > 1 and time < points[0][0]):
            return points[0][1]
    if time >= points[-1][0]:
        return points[-1][1]
    i = max(k for k, (t, _) in enumerate(points) if t <= time)
    (t0, a), (t1, b) = points[i], points[i + 1]
    u = (time - t0) / (t1 - t0)
    before = points[i - 1] if i else (points[-2][0] - length, points[-2][1]) if loop else None
    after = points[i + 2] if i + 2 < len(points) else (points[1][0] + length, points[1][1]) if loop else None
    out = []
    for k in range(len(a)):
        slope0 = _slope(before and (before[0], before[1][k]), (t0, a[k]), (t1, b[k]))
        slope1 = _slope((t0, a[k]), (t1, b[k]), after and (after[0], after[1][k]))
        h, d = t1 - t0, b[k] - a[k]
        out.append(a[k] + u * u * (3 - 2 * u) * d + (u ** 3 - 2 * u * u + u) * h * slope0 + (u ** 3 - u * u) * h * slope1)
    return tuple(out)


def _slope(p, q, r):
    """Pendiente que no se pasa de largo en los extremos."""
    if not p or not r:
        return 0.0
    a, b = (q[1] - p[1]) / (q[0] - p[0]), (r[1] - q[1]) / (r[0] - q[0])
    return 0.0 if a * b <= 0 else 2 * a * b / (a + b)


# --- Grabación en Blender --------------------------------------------------

def record(obj, clip, channels):
    """channels: {(ruta, índice, grupo): [valores por fotograma]}. Lo guarda como pista NLA."""
    action = bpy.data.actions.new(f"{obj.name}|{clip}")
    action.use_fake_user = True
    slot = action.slots.new(obj.id_type, obj.name)
    strip = action.layers.new("Base").strips.new(type="KEYFRAME")
    bag = strip.channelbag(slot, ensure=True)
    frames = 0
    for (path, index, group), values in channels.items():
        curve = bag.fcurves.new(path, index=index, group_name=group)
        frames = len(values)
        curve.keyframe_points.add(frames)
        flat = [v for f, value in enumerate(values) for v in (f, value)]
        curve.keyframe_points.foreach_set("co", flat)
        for point in curve.keyframe_points:
            point.interpolation = "LINEAR"
        curve.update()
    data = obj.animation_data or obj.animation_data_create()
    track = data.nla_tracks.new()
    track.name = clip
    nla = track.strips.new(clip, 0, action)
    nla.action_slot = slot
    track.mute = True
    return action


def bake(rig, clip, poses, root=None):
    """poses: lista de {hueso: matriz}. root coloca el origen del personaje en otro sitio."""
    rest = {name: rig.data.bones[name].matrix_local.copy() for name in BONES}
    still = {name: rest[name].to_3x3() for name in BONES}
    inverse = (root or Matrix()).inverted()
    channels, previous = {}, {}
    for name in BONES:
        if name != "Root":
            for i in range(4):
                channels[(f'pose.bones["{name}"].rotation_quaternion', i, name)] = []
        if name in ("Hips", "Tool"):
            for i in range(3):
                channels[(f'pose.bones["{name}"].location', i, name)] = []
    for matrices in poses:
        world = {}
        for name in BONES:
            delta = matrices[name]
            if name != "Root":
                delta = inverse @ delta
            else:
                delta = Matrix()
            turnings = delta.to_3x3() @ still[name]
            world[name] = Matrix.Translation(delta.translation) @ turnings.to_4x4()
        for name in BONES:
            if name == "Root":
                continue
            parent = PARENT[name]
            local = (rest[parent].inverted() @ rest[name]).inverted() @ world[parent].inverted() @ world[name]
            q = local.to_quaternion()
            if name in previous and previous[name].dot(q) < 0:
                q.negate()
            previous[name] = q
            for i in range(4):
                channels[(f'pose.bones["{name}"].rotation_quaternion', i, name)].append(q[i])
            if name in ("Hips", "Tool"):
                for i in range(3):
                    channels[(f'pose.bones["{name}"].location', i, name)].append(local.translation[i])
    return record(rig, clip, channels)
