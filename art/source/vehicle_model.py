"""Compacto 4x4 con caja de carga. Respeta las medidas de scenes/vehicle/test_vehicle.tscn:
origen del chasis, anclajes, tamaño de las ruedas y hueco de la carga. En reposo el suelo
queda a z = -0,52."""
import math

from mathutils import Matrix, Vector

from meshkit import X, Y, Z, MeshKit, empty

GROUND = -0.52
WHEEL_RADIUS, TIRE_WIDTH = 0.36, 0.25
TRAVEL, REST = 0.30, 0.09          # recorrido y compresión en reposo
STEER_DEGREES = 32.0
ANCHORS = {"FrontLeft": (-0.7, 1.1, 0.05), "FrontRight": (0.7, 1.1, 0.05),
           "RearLeft": (-0.7, -1.1, 0.05), "RearRight": (0.7, -1.1, 0.05)}
SEAT = Vector((-0.29, -0.20, 0.0))       # origen del personaje al conducir
DOOR_MARK = Vector((-1.12, -0.50, GROUND))  # pies del personaje al abrir la puerta, mirando a +X
WHEEL_CENTER = Vector((-0.29, 0.20, 0.56))
WHEEL_AXIS = Vector((0, -0.80, 0.60)).normalized()  # hacia el conductor
WHEEL_RIM = 0.165
DOOR_HINGE = (0.62, 0.62, 0.55)
TAILGATE_HINGE = (0, -1.52, 0.32)
DOOR_HANDLE = Vector((-0.665, -0.21, 0.57))


def build():
    root = empty("Compact4x4")
    _body().build("Chassis", parent=root)
    _glass().build("Glass", parent=root)
    _gear().build("RoofGear", parent=root)
    _snorkel().build("Snorkel", parent=root)
    _bull_bar().build("BullBar", parent=root)
    _skid_plates().build("SkidPlates", parent=root)
    _containers().build("Containers", parent=root)
    for side, s in (("Left", -1), ("Right", 1)):
        hinge = (s * DOOR_HINGE[0], *DOOR_HINGE[1:])
        door = _door(s).build("Door" + side, hinge, root)
        _door_glass(s).build("DoorGlass" + side, hinge, door)
    _tailgate().build("Tailgate", TAILGATE_HINGE, root)
    _steering().build("SteeringWheel", WHEEL_CENTER, root)
    wheels = empty("Wheels", parent=root)
    mesh = None
    for name, anchor in ANCHORS.items():
        hub = empty(name, anchor, wheels)
        visual = empty(name + "Visual", (anchor[0], anchor[1], anchor[2] - TRAVEL + REST), hub)
        wheel = _wheel().build(name + "Mesh", (0, 0, 0))
        wheel.parent = visual
        if mesh:
            wheel.data = mesh
        mesh = wheel.data
        # El dibujo de la llanta mira siempre hacia fuera.
        if anchor[0] < 0:
            wheel.rotation_euler.z = math.pi
    marks = empty("Markers", parent=root)
    for name, point in {"DriverSeat": SEAT, "DoorMarkLeft": DOOR_MARK, "CargoBed": (0, -1.0, 0.32),
                        "TailgateMark": (0.0, -2.12, GROUND), "BedSideMark": (-1.10, -1.0, GROUND),
                        "HeadlightLeft": (-0.43, 1.49, 0.50), "HeadlightRight": (0.43, 1.49, 0.50),
                        "Exhaust": (0.45, -1.50, -0.02), "TowFront": (0, 1.58, 0.08), "TowRear": (0, -1.56, 0.08)}.items():
        empty(name, point, marks)
    return root


def _side_in(z):
    """La cabina se estrecha por encima de la cintura."""
    return max(z - 0.62, 0.0) * 0.13


def _body():
    k = MeshKit()
    # Bastidor y bajos, dentro de la forma de colisión actual.
    for s in (-1, 1):
        k.box((s * 0.33, 0, -0.03), (0.09, 2.94, 0.10), "Trim")
        for y in (1.1, -1.1):
            k.rod((s * 0.12, y, -0.14), (s * 0.55, y, -0.16), 0.045, "SteelDark", sides=6)
    k.box((0, 0, -0.10), (0.62, 1.2, 0.16), "SteelDark", bevel=0.03)
    for y in (1.1, -1.1):
        k.rod((0.02, y - 0.09, -0.15), (0.02, y + 0.09, -0.15), 0.10, "SteelDark", 0.08, 8)
    k.rod((0.45, -0.45, -0.06), (0.45, -1.50, -0.02), 0.028, "Steel", sides=6)
    # Vano del motor: estrecho abajo para que las ruedas giren.
    k.box((0, 1.10, 0.22), (0.72, 0.78, 0.44), "Trim")
    k.prism([(0.66, 0.44), (0.66, 0.66), (0.80, 0.665), (1.38, 0.615), (1.47, 0.56), (1.47, 0.44)], -0.565, 0.565, "Paint", bevel=0.025)
    k.prism([(0.78, 0.655), (0.80, 0.685), (1.28, 0.645), (1.30, 0.61)], -0.30, 0.30, "Paint", bevel=0.012)
    # Frontal.
    k.box((0, 1.445, 0.31), (0.78, 0.05, 0.28), "Trim", bevel=0.01)
    k.box((0, 1.475, 0.50), (0.60, 0.025, 0.11), "Trim")
    for i in range(6):
        k.box((-0.25 + i * 0.10, 1.488, 0.50), (0.022, 0.012, 0.09), "PaintLight")
    for s in (-1, 1):
        k.rod((s * 0.43, 1.46, 0.50), (s * 0.43, 1.492, 0.50), 0.078, "Trim", sides=12)
        k.rod((s * 0.43, 1.48, 0.50), (s * 0.43, 1.502, 0.50), 0.060, "Headlight", 0.052, 12)
        k.box((s * 0.545, 1.468, 0.50), (0.05, 0.02, 0.06), "Indicator")
    # Paragolpes con ganchos de remolque.
    k.box((0, 1.535, 0.13), (1.20, 0.09, 0.13), "Trim", bevel=0.02)
    k.box((0, -1.545, 0.12), (1.20, 0.05, 0.11), "Trim", bevel=0.015)
    for s in (-1, 1):
        k.box((s * 0.33, 1.50, 0.06), (0.07, 0.10, 0.10), "Trim")
        k.ring((s * 0.33, 1.595, 0.13), X, 0.032, 0.011, "ToolOrange", 10, 5)
    k.rod((-0.42, 1.57, 0.25), (0.42, 1.57, 0.25), 0.022, "Trim")
    for x in (-0.42, 0.42):
        k.rod((x, 1.54, 0.16), (x, 1.57, 0.25), 0.022, "Trim")
    # Aletas: dejan sitio a la rueda con la suspensión a tope y girada.
    for s in (-1, 1):
        a, b = sorted((s * 0.40, s * 0.845))
        k.strip([(0.645, 0.02), (0.715, 0.43), (1.42, 0.45), (1.535, 0.30)], a, b, 0.035, "Trim", 0.008)
        a, b = sorted((s * 0.555, s * 0.845))
        k.strip([(-0.645, 0.02), (-0.715, 0.43), (-1.44, 0.45), (-1.535, 0.30)], a, b, 0.035, "Trim", 0.008)
        # Estribo.
        a, b = sorted((s * 0.60, s * 0.76))
        k.box(((a + b) / 2, 0.0, -0.045), (b - a, 1.24, 0.035), "Trim", bevel=0.008)
    # Bañera de la cabina.
    k.box((0, 0.10, -0.01), (1.20, 1.14, 0.05), "Trim")
    k.box((0, 0.655, 0.32), (1.20, 0.04, 0.68), "Trim")
    k.box((0, -0.465, 0.30), (1.24, 0.05, 0.66), "Paint", bevel=0.01)
    for s in (-1, 1):
        k.box((s * 0.60, -0.40, 0.30), (0.05, 0.14, 0.66), "Paint", bevel=0.01)
        k.box((s * 0.60, 0.645, 0.33), (0.05, 0.05, 0.66), "Paint", bevel=0.01)
        k.box((s * 0.60, 0.14, 0.00), (0.05, 1.0, 0.07), "Paint")
        # Montantes.
        k.rod((s * 0.590, 0.665, 0.64), (s * 0.525, 0.43, 1.21), 0.030, "Paint", 0.028, 6)
        k.rod((s * 0.590, -0.44, 0.62), (s * 0.525, -0.42, 1.21), 0.045, "Paint", 0.040, 6)
    k.box((0, 0.0, 1.235), (1.10, 0.96, 0.05), "PaintLight", bevel=0.02, taper=(0.95, 0.95))
    k.box((0, -0.435, 0.66), (1.14, 0.05, 0.08), "Paint")
    k.rod((-0.56, 0.665, 0.655), (0.56, 0.665, 0.655), 0.032, "Paint", sides=6)
    # Interior.
    k.prism([(0.64, 0.30), (0.64, 0.66), (0.46, 0.64), (0.40, 0.56), (0.42, 0.42), (0.50, 0.30)], -0.56, 0.56, "Interior", bevel=0.012)
    k.box((-0.29, 0.40, 0.655), (0.22, 0.08, 0.05), "Trim", bevel=0.01)
    k.rod((-0.29, 0.44, 0.44), tuple(WHEEL_CENTER), 0.020, "Trim", sides=6)
    k.box((0, 0.20, 0.08), (0.14, 0.60, 0.16), "Interior", bevel=0.02)
    k.rod((0, 0.26, 0.14), (0, 0.20, 0.34), 0.012, "SteelDark", sides=6)
    k.rod((0, 0.20, 0.34), (0, 0.195, 0.38), 0.022, "Trim", sides=6)
    for s in (-1, 1):
        k.box((s * 0.29, -0.13, 0.075), (0.36, 0.40, 0.11), "Interior", bevel=0.02)
        k.box((s * 0.29, -0.36, 0.40), (0.36, 0.09, 0.60), "Interior", bevel=0.025, rot=Matrix.Rotation(math.radians(9), 3, "X"))
    for x in (-0.24, -0.33):
        k.box((x, 0.56, 0.12), (0.055, 0.02, 0.09), "SteelDark", rot=Matrix.Rotation(math.radians(-35), 3, "X"))
    # Caja: 1,00 x 0,95 m útiles y fondo a 0,32, como en CargoView.
    k.box((0, -1.0, 0.29), (1.08, 1.04, 0.06), "Trim")
    k.box((0, -0.98, 0.13), (0.98, 0.94, 0.27), "Trim")
    for s in (-1, 1):
        k.box((s * 0.53, -1.0, 0.46), (0.05, 1.04, 0.34), "Paint", bevel=0.012)
        k.box((s * 0.535, -1.0, 0.64), (0.075, 1.04, 0.03), "Trim", bevel=0.008)
        for y in (-0.70, -1.0, -1.30):
            k.box((s * 0.560, y, 0.50), (0.02, 0.05, 0.22), "Paint")
        k.box((s * 0.48, -1.535, 0.24), (0.12, 0.03, 0.07), "TailLight", bevel=0.006)
        k.box((s * 0.57, -1.535, 0.24), (0.05, 0.03, 0.07), "Indicator", bevel=0.006)
    k.box((0, -0.505, 0.46), (1.08, 0.04, 0.34), "Paint", bevel=0.01)
    # Tubo de protección detrás de la cabina.
    k.tube([(-0.51, -0.56, 0.62), (-0.49, -0.55, 1.16), (0.49, -0.55, 1.16), (0.51, -0.56, 0.62)], 0.025, "Trim", 7)
    return k


def _snorkel():
    """Mejora: toma de aire elevada."""
    k = MeshKit()
    k.tube([(0.605, 0.80, 0.60), (0.625, 0.70, 0.70), (0.565, 0.47, 1.22), (0.565, 0.47, 1.30)], 0.026, "Trim", 7)
    k.box((0.565, 0.485, 1.33), (0.07, 0.09, 0.08), "Trim", bevel=0.012)
    return k


def _bull_bar():
    """Mejora: defensa de tubo delante de la parrilla, sin tapar los faros."""
    k = MeshKit()
    k.box((0, 1.575, 0.16), (1.26, 0.10, 0.17), "SteelDark", bevel=0.02)
    for s in (-1, 1):
        k.tube([(s * 0.30, 1.60, 0.20), (s * 0.30, 1.64, 0.46), (s * 0.26, 1.61, 0.66)], 0.024, "SteelDark", 7)
        k.box((s * 0.52, 1.61, 0.17), (0.12, 0.04, 0.07), "PaintLight", bevel=0.008)
    k.rod((-0.26, 1.61, 0.66), (0.26, 1.61, 0.66), 0.024, "SteelDark", sides=7)
    k.rod((-0.30, 1.64, 0.44), (0.30, 1.64, 0.44), 0.020, "SteelDark", sides=7)
    return k


def _skid_plates():
    """Mejora: chapas bajo el motor y la transmisión."""
    k = MeshKit()
    k.prism([(1.50, 0.10), (1.44, 0.02), (0.75, -0.19), (0.70, -0.17), (1.42, 0.06)], -0.30, 0.30, "Steel", bevel=0.006)
    k.box((0, 0.05, -0.195), (0.60, 1.20, 0.018), "Steel", bevel=0.004)
    return k


def _containers():
    """Mejora: cajones a los lados de la caja, por encima de los costados."""
    k = MeshKit()
    for s in (-1, 1):
        k.box((s * 0.44, -1.0, 0.73), (0.24, 0.94, 0.20), "SteelDark", bevel=0.015)
        k.box((s * 0.44, -1.0, 0.838), (0.25, 0.95, 0.022), "PaintLight", bevel=0.006)
        for y in (-1.22, -0.78):
            k.box((s * 0.565, y, 0.75), (0.014, 0.07, 0.05), "ToolOrange", bevel=0.004)
    return k


def _glass():
    k = MeshKit()
    k.solid([(-0.565, 0.668, 0.68), (0.565, 0.668, 0.68), (0.51, 0.438, 1.205), (-0.51, 0.438, 1.205)], [(0, 1, 2, 3)], "Glass")
    k.solid([(-0.545, -0.44, 0.70), (0.545, -0.44, 0.70), (0.49, -0.425, 1.205), (-0.49, -0.425, 1.205)], [(0, 1, 2, 3)], "Glass")
    return k


def _gear():
    """Equipaje del techo, en una pieza aparte."""
    k = MeshKit()
    z = 1.315
    for s in (-1, 1):
        k.rod((s * 0.47, -0.42, z), (s * 0.47, 0.36, z), 0.014, "Trim", sides=6)
        for y in (-0.36, 0.30):
            k.rod((s * 0.47, y, 1.25), (s * 0.47, y, z), 0.014, "Trim", sides=6)
    for i in range(5):
        k.rod((-0.47, -0.42 + i * 0.195, z), (0.47, -0.42 + i * 0.195, z), 0.012, "Trim", sides=6)
    k.rod((-0.40, 0.27, z + 0.075), (0.18, 0.27, z + 0.075), 0.065, "Bedroll", sides=9)
    for x in (-0.28, 0.06):
        k.rod((x - 0.014, 0.27, z + 0.075), (x + 0.014, 0.27, z + 0.075), 0.070, "Leather", sides=9)
    k.box((-0.18, -0.12, z + 0.12), (0.50, 0.42, 0.21), "Canvas", bevel=0.03)
    for x in (-0.30, -0.06):
        k.box((x, -0.12, z + 0.12), (0.035, 0.43, 0.218), "Leather", bevel=0.01)
    k.box((0.28, -0.13, z + 0.17), (0.15, 0.32, 0.30), "ToolOrange", bevel=0.02)
    k.box((0.28, -0.13, z + 0.335), (0.03, 0.18, 0.03), "ToolOrange", bevel=0.006)
    return k


def _door(s):
    k = MeshKit()
    a, b = sorted((s * 0.595, s * 0.635))
    k.prism([(0.615, 0.04), (0.615, 0.64), (-0.315, 0.64), (-0.315, 0.04)], a, b, "Paint", bevel=0.012)
    a, b = sorted((s * 0.575, s * 0.597))
    k.prism([(0.55, 0.10), (0.55, 0.58), (-0.27, 0.58), (-0.27, 0.10)], a, b, "Interior")
    # Marco de la ventanilla.
    frame = [(s * 0.600, 0.585, 0.65), (s * 0.545, 0.39, 1.185), (s * 0.545, -0.335, 1.185), (s * 0.600, -0.300, 0.65)]
    k.tube(frame, 0.017, "Trim", 6)
    k.box((s * 0.648, -0.21, 0.57), (0.022, 0.12, 0.028), "Trim", bevel=0.005)
    k.box((s * 0.638, 0.15, 0.30), (0.012, 0.86, 0.035), "Trim")
    # Retrovisor.
    k.rod((s * 0.625, 0.50, 0.68), (s * 0.71, 0.50, 0.74), 0.011, "Trim", sides=6)
    k.box((s * 0.735, 0.50, 0.77), (0.12, 0.05, 0.15), "Trim", bevel=0.014)
    k.box((s * 0.735, 0.474, 0.77), (0.095, 0.006, 0.12), "Steel")
    return k


def _door_glass(s):
    k = MeshKit()
    k.solid([(s * 0.598, 0.575, 0.66), (s * 0.545, 0.385, 1.18), (s * 0.545, -0.33, 1.18), (s * 0.598, -0.30, 0.66)], [(0, 1, 2, 3)], "Glass")
    return k


def _tailgate():
    k = MeshKit()
    k.box((0, -1.535, 0.475), (1.00, 0.04, 0.31), "Paint", bevel=0.012)
    k.box((0, -1.535, 0.64), (1.00, 0.055, 0.03), "Trim", bevel=0.008)
    k.box((0, -1.560, 0.56), (0.16, 0.02, 0.035), "Trim", bevel=0.005)
    for x in (-0.3, 0.3):
        k.box((x, -1.558, 0.46), (0.05, 0.012, 0.22), "Paint")
    return k


def _steering():
    k = MeshKit()
    c = WHEEL_CENTER
    k.ring(c, WHEEL_AXIS, WHEEL_RIM, 0.014, "Trim", 18, 6)
    up = WHEEL_AXIS.cross(X)
    k.rod(c - WHEEL_AXIS * 0.02, c + WHEEL_AXIS * 0.015, 0.036, "Trim", sides=8)
    for angle in (90, 210, 330):
        a = math.radians(angle)
        out = X * math.sin(a) - up * math.cos(a) if up.z > 0 else X * math.sin(a) + up * math.cos(a)
        k.rod(c, c + out * WHEEL_RIM, 0.010, "SteelDark", sides=5)
    return k


def _wheel():
    """Rueda centrada en el origen, con el eje en X y la cara vista hacia +X."""
    k = MeshKit()
    w, r = TIRE_WIDTH / 2, WHEEL_RADIUS
    ring = lambda x, radius: ((x, 0, 0), Y, Z, radius, radius)
    k.loft([ring(-w, 0.235), ring(-w, r - 0.05), ring(-w * 0.72, r - 0.018), ring(w * 0.72, r - 0.018),
            ring(w, r - 0.05), ring(w, 0.235), ring(w - 0.075, 0.225)], "Rubber", 20)
    for i in range(20):
        a = math.tau * i / 20
        rot = Matrix.Rotation(a, 3, "X")
        for s in (-1, 1):
            shift = Matrix.Rotation(a + (math.tau / 40 if s > 0 else 0), 3, "X")
            k.box(shift @ Vector((s * 0.062, 0, r - 0.014)), (0.115, 0.052, 0.028), "Rubber", rot=shift)
    k.loft([ring(0.05, 0.22), ring(w - 0.012, 0.236), ring(w + 0.004, 0.236), ring(w + 0.004, 0.205), ring(w - 0.070, 0.19)],
           "PaintLight", 16)
    k.rod((w - 0.074, 0, 0), (w - 0.066, 0, 0), 0.188, "Trim", sides=16)
    for i in range(5):
        rot = Matrix.Rotation(math.tau * i / 5, 3, "X")
        k.box(rot @ Vector((w - 0.035, 0, 0.125)), (0.03, 0.075, 0.17), "PaintLight", bevel=0.008, rot=rot)
    k.rod((w - 0.06, 0, 0), (w + 0.012, 0, 0), 0.058, "SteelDark", 0.045, 10)
    k.loft([ring(-w + 0.02, 0.225), ring(-w + 0.05, 0.20)], "SteelDark", 12)
    return k
