"""Cámara, luz y fondo para las imágenes de referencia."""
import math

import bpy
from mathutils import Vector

from meshkit import _linear


def setup(size=(640, 640), samples=16, ground=0.0):
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.eevee.taa_render_samples = samples
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Sky")
    scene.world = world
    world.use_nodes = True
    node = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    node.inputs[0].default_value = (0.62, 0.68, 0.72, 1)
    node.inputs[1].default_value = 0.75
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = 3.0, 0.05, (1, 0.93, 0.82)
    sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(35))
    scene.collection.objects.link(sun)
    mesh = bpy.data.meshes.new("Floor")
    s = 40
    mesh.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    floor = bpy.data.objects.new("Floor", mesh)
    floor.location.z = ground
    mat = bpy.data.materials.new("Floor")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (_linear(0.66), _linear(0.62), _linear(0.55), 1)
    bsdf.inputs["Roughness"].default_value = 1
    mesh.materials.append(mat)
    scene.collection.objects.link(floor)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    return camera, floor


def aim(camera, target, direction, distance=None, ortho=None, lens=50):
    target, direction = Vector(target), Vector(direction).normalized()
    camera.location = target + direction * (distance or 10)
    camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO" if ortho else "PERSP"
    camera.data.lens = lens
    if ortho:
        camera.data.ortho_scale = ortho


def shoot(path):
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
