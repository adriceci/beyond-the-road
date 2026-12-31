class_name ParticleKind
extends RefCounted
## Las clases de partículas del juego y cómo se crea un emisor de cada una.

enum Kind { EARTH, MUD, GRAVEL, WATER, WOOD, SAWDUST, ROCK, LEAVES, DUST, SNOW, SAND }

## Tamaño, cuántas como mucho, cuánto duran, caída y apertura en grados.
const SETUPS: Dictionary[int, Array] = {
	Kind.EARTH: [Vector3(0.075, 0.055, 0.065), 44, 0.85, 9.8, 24.0],
	Kind.MUD: [Vector3(0.085, 0.13, 0.085), 48, 0.85, 11.0, 18.0],
	Kind.GRAVEL: [Vector3(0.06, 0.045, 0.055), 46, 0.8, 9.8, 20.0],
	Kind.WATER: [Vector3(0.05, 0.09, 0.05), 56, 0.6, 9.8, 32.0],
	Kind.WOOD: [Vector3(0.11, 0.015, 0.035), 22, 0.9, 8.0, 45.0],
	Kind.SAWDUST: [Vector3(0.022, 0.014, 0.022), 40, 0.7, 7.0, 22.0],
	Kind.ROCK: [Vector3(0.07, 0.05, 0.06), 20, 0.8, 9.8, 48.0],
	Kind.LEAVES: [Vector3(0.09, 0.004, 0.045), 26, 2.4, 1.4, 75.0],
	Kind.DUST: [Vector3(0.7, 0.7, 0.7), 9, 1.3, -0.15, 55.0],
	Kind.SNOW: [Vector3(0.06, 0.05, 0.06), 56, 1.0, 5.5, 26.0],
	Kind.SAND: [Vector3(0.026, 0.02, 0.026), 60, 0.75, 9.8, 22.0],
}
const COLORS: Dictionary[int, Color] = {
	Kind.EARTH: Color(0.5, 0.36, 0.23),
	Kind.MUD: Color(0.3, 0.2, 0.125),
	Kind.GRAVEL: Color(0.52, 0.59, 0.66),
	Kind.WATER: Color(0.62, 0.74, 0.8),
	Kind.WOOD: Color(0.84, 0.66, 0.42),
	Kind.SAWDUST: Color(0.9, 0.76, 0.52),
	Kind.ROCK: Color(0.52, 0.48, 0.43),
	Kind.LEAVES: Color(0.2, 0.33, 0.16),
	Kind.DUST: Color(0.64, 0.54, 0.42, 0.45),
	Kind.SNOW: Color(0.9, 0.93, 0.97),
	Kind.SAND: Color(0.82, 0.7, 0.5),
}
## Hasta dónde pueden llegar respecto al emisor. Fuera de cámara no se dibujan.
const REACH := AABB(Vector3(-7.0, -2.0, -7.0), Vector3(14.0, 9.0, 14.0))
## Más lejos no se ven.
const VISIBLE_M: float = 60.0

static var _meshes: Dictionary[int, Mesh] = {}


## Emisor parado. El frente (-Z) del nodo es hacia donde salen.
static func create(kind: Kind) -> GPUParticles3D:
	var setup: Array = SETUPS[kind]
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.FORWARD
	process.spread = setup[4]
	process.gravity = Vector3.DOWN * setup[3]
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.25 if kind == Kind.DUST else 0.08
	process.scale_min = 0.5
	process.scale_max = 1.5
	process.color = COLORS[kind]
	if kind == Kind.DUST:
		# Crece y se deshace.
		process.damping_min = 1.0
		process.damping_max = 2.0
		process.scale_curve = _make_curve([Vector2(0.0, 0.35), Vector2(1.0, 1.3)])
		process.alpha_curve = _make_curve([Vector2(0.0, 0.0), Vector2(0.15, 1.0), Vector2(1.0, 0.0)])
	else:
		process.particle_flag_rotate_y = false
		process.angle_min = -180.0
		process.angle_max = 180.0
		process.scale_curve = _make_curve([Vector2(0.0, 1.0), Vector2(0.75, 1.0), Vector2(1.0, 0.0)])
		if kind == Kind.LEAVES:
			process.turbulence_enabled = true
			process.turbulence_noise_strength = 1.2
	var result := GPUParticles3D.new()
	result.name = String(Kind.keys()[kind]).to_pascal_case()
	result.amount = setup[1]
	result.lifetime = setup[2]
	result.process_material = process
	result.draw_pass_1 = _get_mesh(kind)
	result.local_coords = false
	result.emitting = false
	result.visibility_aabb = REACH
	result.visibility_range_end = VISIBLE_M
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if kind != Kind.DUST:
		# Cada trozo se orienta según hacia donde vuela: así no salen todos iguales.
		result.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	return result


## Color y velocidad, en m/s, de lo que va a salir.
static func aim(emitter: GPUParticles3D, direction: Vector3, speed: float, color: Color) -> void:
	var process: ParticleProcessMaterial = emitter.process_material
	var up: Vector3 = Vector3.UP if absf(direction.normalized().y) < 0.95 else Vector3.RIGHT
	emitter.global_basis = Basis.looking_at(direction, up)
	if absf(process.initial_velocity_max - speed) > 0.25:
		process.initial_velocity_min = speed * 0.45
		process.initial_velocity_max = speed
	if process.color != color:
		process.color = color


static func _make_curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 2.0
	for point: Vector2 in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


static func _get_mesh(kind: Kind) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.25 if kind == Kind.WATER or kind == Kind.MUD else 1.0
	var mesh: PrimitiveMesh
	if kind == Kind.DUST:
		var quad := QuadMesh.new()
		quad.size = Vector2(SETUPS[kind][0].x, SETUPS[kind][0].y)
		mesh = quad
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		material.albedo_texture = _make_puff()
	elif kind == Kind.WATER or kind == Kind.MUD:
		var drop := SphereMesh.new()
		drop.radius = SETUPS[kind][0].x * 0.5
		drop.height = SETUPS[kind][0].y
		drop.radial_segments = 6
		drop.rings = 3
		mesh = drop
	else:
		var box := BoxMesh.new()
		box.size = SETUPS[kind][0]
		mesh = box
	mesh.material = material
	_meshes[kind] = mesh
	return mesh


static func _make_puff() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture
