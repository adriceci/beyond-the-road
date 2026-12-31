"""Piezas simples para construir modelos por código en Blender.

Ejes de Blender: X derecha, Y adelante, Z arriba. Al exportar a glTF, Y pasa a ser -Z, que
es el frente en Godot. Todas las medidas están en metros.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# nombre: (color sRGB, rugosidad, metálico, opacidad, emisión)
MATERIALS = {
    # Personaje
    "Jacket": ("2F6685", 0.9, 0, 1, 0),
    "JacketDark": ("234B62", 0.9, 0, 1, 0),
    "Trousers": ("4A4438", 0.95, 0, 1, 0),
    "Leather": ("5B3A22", 0.85, 0, 1, 0),
    "Sole": ("1F1C1A", 0.95, 0, 1, 0),
    "Skin": ("D9A680", 0.8, 0, 1, 0),
    "Hair": ("3A2618", 0.9, 0, 1, 0),
    "Beanie": ("D09A32", 0.95, 0, 1, 0),
    "Canvas": ("8A7B57", 0.95, 0, 1, 0),
    "Bedroll": ("6B7D58", 0.95, 0, 1, 0),
    # Herramientas
    "Wood": ("9A6B3C", 0.85, 0, 1, 0),
    "Steel": ("9BA1A6", 0.45, 0.6, 1, 0),
    "SteelDark": ("4B5054", 0.55, 0.5, 1, 0),
    "ToolOrange": ("E0701C", 0.6, 0, 1, 0),
    "Rubber": ("232527", 0.9, 0, 1, 0),
    "Stone": ("8C8780", 1.0, 0, 1, 0),
    "Load": ("54382A", 1.0, 0, 1, 0),
    # Vehículo
    "Paint": ("C9301F", 0.65, 0, 1, 0),
    "PaintLight": ("E8E0CC", 0.6, 0, 1, 0),
    "Trim": ("26292C", 0.75, 0, 1, 0),
    "Glass": ("9FC4CF", 0.1, 0, 0.35, 0),
    "Interior": ("5A5148", 0.9, 0, 1, 0),
    "Headlight": ("FFF3CF", 0.3, 0, 1, 1.0),
    "TailLight": ("A3130C", 0.4, 0, 1, 0.4),
    "Indicator": ("E88A1A", 0.4, 0, 1, 0.3),
    # Lugares: los colores de scenes/places
    "LogA": ("5C4029", 0.95, 0, 1, 0),
    "LogB": ("6E4D30", 0.95, 0, 1, 0),
    "Beam": ("332419", 0.95, 0, 1, 0),
    "Masonry": ("6B6961", 0.95, 0, 1, 0),
    "MasonryLight": ("7D7A70", 0.95, 0, 1, 0),
    "RoofRed": ("6B3021", 0.95, 0, 1, 0),
    "RoofRedDark": ("572518", 0.95, 0, 1, 0),
    "RoofBlue": ("2B4D61", 0.8, 0, 1, 0),
    "RoofBlueDark": ("213D4E", 0.8, 0, 1, 0),
    "Window": ("CC9957", 0.4, 0, 1, 0.12),
    "DoorOrange": ("B84D1F", 0.9, 0, 1, 0),
    "Flag": ("CC331F", 0.9, 0, 1, 0),
    "Panel": ("805C38", 0.95, 0, 1, 0),
    "Paper": ("E6DBBD", 0.95, 0, 1, 0),
    # Escenario: los colores de forest_meshes.gd
    "Bark": ("543B26", 1, 0, 1, 0),
    "BarkDark": ("46301F", 1, 0, 1, 0),
    "CutWood": ("B88F5C", 1, 0, 1, 0),
    "CutRing": ("9C7547", 1, 0, 1, 0),
    "DeadWood": ("7A6E5E", 1, 0, 1, 0),
    "Fir1": ("2B4729", 1, 0, 1, 0),
    "Fir2": ("335230", 1, 0, 1, 0),
    "Fir3": ("3D5E33", 1, 0, 1, 0),
    "Fir4": ("476A39", 1, 0, 1, 0),
    "FirUnder": ("1C2F1C", 1, 0, 1, 0),
    "Olive1": ("334A26", 1, 0, 1, 0),
    "Olive2": ("3A5229", 1, 0, 1, 0),
    "Olive3": ("456031", 1, 0, 1, 0),
    # Hoja ancha: con muy poco azul, que es como el shader la distingue del abeto.
    "Leaf1": ("4C7A26", 1, 0, 1, 0),
    "Leaf2": ("5E8C2E", 1, 0, 1, 0),
    "Leaf3": ("73A036", 1, 0, 1, 0),
    "LeafUnder": ("2F4D17", 1, 0, 1, 0),
    "Rock": ("787369", 1, 0, 1, 0),
    "RockDark": ("67625A", 1, 0, 1, 0),
    "RockLight": ("878277", 1, 0, 1, 0),
    "Moss": ("5C6B3A", 1, 0, 1, 0),
    "Earth": ("8A6239", 1, 0, 1, 0),
    "Gravel": ("8596A8", 1, 0, 1, 0),
    "Grass": ("66803A", 1, 0, 1, 0),
    "GrassDark": ("4F6A30", 1, 0, 1, 0),
    "Goods": ("5C7345", 1, 0, 1, 0),
    "GoodsLight": ("A3AE97", 1, 0, 1, 0),
}


def _linear(value):
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def material(name):
    found = bpy.data.materials.get(name)
    if found:
        return found
    color, rough, metal, alpha, glow = MATERIALS[name]
    rgb = [_linear(int(color[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (*rgb, 1)
    node.inputs["Roughness"].default_value = rough
    node.inputs["Metallic"].default_value = metal
    node.inputs["Alpha"].default_value = alpha
    if glow:
        node.inputs["Emission Color"].default_value = (*rgb, 1)
        node.inputs["Emission Strength"].default_value = glow
    if alpha < 1:
        mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = alpha == 1
    mat.diffuse_color = (*rgb, alpha)
    return mat


def scenery_material(both_sides=False):
    """Un solo material para todo el escenario: el color va en los vértices, como hoy en el juego.
    Las hojas de hierba no tienen grosor y usan el que se ve por ambas caras."""
    name = "SceneryLeaf" if both_sides else "Scenery"
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = not both_sides
    mat.use_nodes = True
    tree = mat.node_tree
    node = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Roughness"].default_value = 1
    color = tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Color"
    tree.links.new(color.outputs["Color"], node.inputs["Base Color"])
    return mat


class MeshKit:
    """Acumula piezas cerradas en una sola malla de caras planas."""

    def __init__(self):
        self.verts, self.faces, self.mats, self.weights = [], [], [], []

    def _append(self, bm, mat, weight):
        """weight: dict fijo {hueso: peso}, lista por vértice o None."""
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.verts.index_update()
        start = len(self.verts)
        for i, vert in enumerate(bm.verts):
            self.verts.append(vert.co.copy())
            self.weights.append(weight[i] if isinstance(weight, list) else weight or {})
        for face in bm.faces:
            self.faces.append([start + v.index for v in face.verts])
            self.mats.append(mat)
        bm.free()

    def solid(self, points, faces, mat, weight=None, bevel=0.0, matrix=None):
        bm = bmesh.new()
        verts = [bm.verts.new(p) for p in points]
        for face in faces:
            bm.faces.new([verts[i] for i in face])
        if bevel:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            edges = [e for e in bm.edges if e.calc_face_angle(0) > 0.35]
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        if matrix is not None:
            bm.transform(matrix)
        self._append(bm, mat, weight)

    def hull(self, points, paint, matrix=None):
        """Casco convexo. paint(normal, centro) da el material de cada cara."""
        bm = bmesh.new()
        for p in points:
            bm.verts.new(p)
        out = bmesh.ops.convex_hull(bm, input=bm.verts)
        loose = {e for e in out["geom_interior"] + out["geom_unused"] if isinstance(e, bmesh.types.BMVert)}
        bmesh.ops.delete(bm, geom=list(loose), context="VERTS")
        if matrix is not None:
            bm.transform(matrix)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        mats = [paint(f.normal.copy(), f.calc_center_median()) for f in bm.faces]
        self._append(bm, None, None)
        self.mats[-len(mats):] = mats

    def box(self, center, size, mat, weight=None, bevel=0.0, rot=None, taper=(1, 1)):
        """taper reduce la cara superior en X e Y."""
        hx, hy, hz = (s / 2 for s in size)
        points = [(sx * hx * (taper[0] if sz > 0 else 1), sy * hy * (taper[1] if sz > 0 else 1), sz * hz)
                  for sz in (-1, 1) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        matrix = Matrix.Translation(center) @ (rot.to_4x4() if rot else Matrix())
        self.solid(points, faces, mat, weight, bevel, matrix)

    def prism(self, outline, x0, x1, mat, weight=None, bevel=0.0, top_in=None):
        """Extruye a lo ancho (X) un perfil de puntos (y, z). top_in(z) mete los lados hacia dentro."""
        n = len(outline)
        inset = top_in or (lambda z: 0.0)
        side = lambda x, z: x - math.copysign(inset(z), x)
        points = [(side(x, z), y, z) for x in (x0, x1) for y, z in outline]
        faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        self.solid(points, faces, mat, weight, bevel)

    def strip(self, path, x0, x1, thick, mat, bevel=0.0):
        """Chapa de grosor thick que sigue un camino de puntos (y, z)."""
        pts = [Vector(p) for p in path]
        outer = []
        for i, p in enumerate(pts):
            a = (pts[i] - pts[i - 1]).normalized() if i else (pts[1] - pts[0]).normalized()
            b = (pts[i + 1] - pts[i]).normalized() if i + 1 < len(pts) else a
            t = (a + b).normalized()
            normal = Vector((-t.y, t.x))
            if normal.y < 0 and abs(normal.y) > 0.3:
                normal = -normal
            outer.append(p + normal * thick / max(t.dot(a), 0.4))
        self.prism([tuple(p) for p in pts] + [tuple(p) for p in reversed(outer)], x0, x1, mat, bevel=bevel)

    def loft(self, rings, mat, sides=8, weight=None, square=1.0, turn=0.5):
        """Une anillos. Anillo: (centro, eje u, eje v, radio u, radio v[, pesos])."""
        bm = bmesh.new()
        weights, loops = [], []
        for ring in rings:
            center, u, v, ru, rv = ring[:5]
            loop = []
            for i in range(sides):
                a = math.tau * (i + turn) / sides
                c, s = math.cos(a), math.sin(a)
                c, s = math.copysign(abs(c) ** square, c), math.copysign(abs(s) ** square, s)
                loop.append(bm.verts.new(Vector(center) + Vector(u) * ru * c + Vector(v) * rv * s))
                weights.append(ring[5] if len(ring) > 5 else weight or {})
            loops.append(loop)
        for a, b in zip(loops, loops[1:]):
            for i in range(sides):
                bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
        bm.faces.new(loops[0])
        bm.faces.new(reversed(loops[-1]))
        self._append(bm, mat, weights)

    def rod(self, start, end, r0, mat, r1=None, sides=8, weight=None):
        start, end = Vector(start), Vector(end)
        axis = (end - start).normalized()
        u = axis.cross(Z if abs(axis.z) < 0.9 else X).normalized()
        v = axis.cross(u)
        self.loft([(start, u, v, r0, r0), (end, u, v, r1 or r0, r1 or r0)], mat, sides, weight)

    def tube(self, path, radius, mat, sides=6, weight=None):
        for a, b in zip(path, path[1:]):
            self.rod(a, b, radius, mat, sides=sides, weight=weight)

    def ring(self, center, axis, radius, thick, mat, segments=16, sides=6):
        """Aro cerrado, como un volante."""
        axis = Vector(axis).normalized()
        u = axis.cross(Z if abs(axis.z) < 0.9 else X).normalized()
        v = axis.cross(u)
        bm = bmesh.new()
        loops = []
        for i in range(segments):
            a = math.tau * i / segments
            out = u * math.cos(a) + v * math.sin(a)
            loops.append([bm.verts.new(Vector(center) + out * (radius + thick * math.cos(b)) + axis * thick * math.sin(b))
                          for b in (math.tau * j / sides for j in range(sides))])
        for i in range(segments):
            a, b = loops[i], loops[(i + 1) % segments]
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], b[(j + 1) % sides], b[j]))
        self._append(bm, mat, None)

    def build(self, name, location=(0, 0, 0), parent=None, colors=False, both_sides=False):
        """Crea el objeto. Los vértices se dan respecto al origen del modelo y location es el pivote."""
        location = Vector(location)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([v - location for v in self.verts], [], self.faces)
        names = list(dict.fromkeys(self.mats))
        for n in names if not colors else ():
            mesh.materials.append(material(n))
        for poly, mat in zip(mesh.polygons, self.mats):
            poly.material_index = 0 if colors else names.index(mat)
            poly.use_smooth = False
        if colors:
            mesh.materials.append(scenery_material(both_sides))
            paint = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
            for poly, mat in zip(mesh.polygons, self.mats):
                rgb = [_linear(int(MATERIALS[mat][0][i:i + 2], 16) / 255) for i in (0, 2, 4)]
                for loop in poly.loop_indices:
                    paint.data[loop].color = (*rgb, 1)
        # UV por la cara dominante, 1 unidad por metro: sirve para añadir texturas más adelante.
        layer = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            axis = max(range(3), key=lambda i: abs(poly.normal[i]))
            for loop in poly.loop_indices:
                co = mesh.vertices[mesh.loops[loop].vertex_index].co
                layer.data[loop].uv = [co[i] for i in range(3) if i != axis]
        mesh.validate()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for i, weights in enumerate(self.weights):
            for bone, value in weights.items():
                group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                group.add([i], value, "REPLACE")
        place(obj, location, parent)
        return obj


def place(obj, location, parent):
    """location es siempre respecto al origen del modelo."""
    if parent:
        obj.parent = parent
        location = Vector(location) - origin_of(parent)
    obj.location = location


def origin_of(obj):
    total = Vector()
    while obj:
        total += obj.location
        obj = obj.parent
    return total


def empty(name, location=(0, 0, 0), parent=None, rotation=None):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.08
    bpy.context.scene.collection.objects.link(obj)
    place(obj, location, parent)
    if rotation:
        obj.rotation_euler = rotation
    return obj


def reset_scene(fps=40):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = fps
    scene.unit_settings.system = "METRIC"
    return scene


def triangles(objects):
    total = 0
    for obj in objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            total += len(obj.data.loop_triangles)
    return total
