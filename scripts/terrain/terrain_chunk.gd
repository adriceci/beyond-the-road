class_name TerrainChunk
extends Node3D
## Representación en escena de un chunk: malla visible y colisión.

## Margen vertical de la caja de recorte sobre la altura máxima inicial.
const AABB_HEADROOM: float = 5.0

## Duración de la última actualización de cada parte, en ms.
var last_mesh_ms: float = 0.0
var last_collision_ms: float = 0.0

var _surface: TerrainSurfaceTexture
var _grass_map: ImageTexture
## Copia de lo último que se envió a la GPU.
var _drawn_grass: PackedByteArray
var _resolution: int
var _collision: TerrainCollisionBuilder

var _collision_changed: bool = false
## El suelo ya usa la textura de la nieve, la arena y el asfalto.
var _has_extra: bool = false

## Mallas planas, de más a menos detalle.
var _grids: Array[ArrayMesh] = []
## Hierba de lejos. Null si no se dibuja hierba.
var thin_grass: MultiMesh
var _full_grass: MultiMesh
var _detail: int = 0

var _mesh_instance: MeshInstance3D
var _clutter: MultiMeshInstance3D
var _grass: MultiMeshInstance3D
var _water: MeshInstance3D


## grids, clutter y grass son las mallas planas, las piedras y la hierba comunes a todos
## los chunks. Sin grass no se dibuja hierba. El nodo puede estar fuera del árbol.
func setup(data: TerrainChunkData, grids: Array[ArrayMesh], clutter: MultiMesh, grass: MultiMesh,
		palette: MaterialPalette, grass_tint: Color = Color.WHITE) -> void:
	_mesh_instance = $Mesh
	_clutter = $Clutter
	_grass = $Grass
	_grass.add_to_group(GameSettings.GRASS_GROUP)
	_water = $Water
	_surface = TerrainSurfaceTexture.new(data.resolution, palette)
	_collision = TerrainCollisionBuilder.new($Body/Collision as CollisionShape3D, data.resolution, data.sample_spacing)
	_grids = grids
	_mesh_instance.mesh = grids[0]
	_water.mesh = grids[0]

	_clutter.multimesh = clutter
	_grass.multimesh = grass
	_full_grass = grass
	_resolution = data.resolution
	_grass_map = ImageTexture.create_from_image(_create_grass_image(data))

	var colors := PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK])
	for material: MaterialDefinition in palette.materials + [palette.rock]:
		if palette.get_channel(material.material_id) < colors.size():
			colors[palette.get_channel(material.material_id)] = material.surface_color
	for shader_material: ShaderMaterial in [_mesh_instance.material_override,
			_clutter.material_override, _grass.material_override, _water.material_override]:
		shader_material.set_shader_parameter("surface_state", _surface.texture)
		shader_material.set_shader_parameter("grass_map", _grass_map)
		shader_material.set_shader_parameter("surface_materials", _surface.material_texture)
		shader_material.set_shader_parameter("material_colors", colors)
		shader_material.set_shader_parameter("resolution", data.resolution)
		shader_material.set_shader_parameter("spacing", data.sample_spacing)
		shader_material.set_shader_parameter("grid_origin", data.chunk_id * (data.resolution - 1))
		shader_material.set_shader_parameter("grass_tint", grass_tint)

	if palette.water != null:
		(_water.material_override as ShaderMaterial).set_shader_parameter("water_color", palette.water.surface_color)
	_refresh_water(data)

	# La GPU mueve los vértices, así que la malla no conoce su altura real.
	var lowest: float = INF
	var highest: float = -INF
	for i: int in data.heights.size():
		lowest = minf(lowest, data.bedrock[i])
		highest = maxf(highest, data.heights[i])
	var size: float = data.get_size()
	_mesh_instance.custom_aabb = AABB(Vector3(-size * 0.5, lowest, -size * 0.5),
			Vector3(size, highest - lowest + AABB_HEADROOM, size))
	_clutter.custom_aabb = _mesh_instance.custom_aabb
	_grass.custom_aabb = _mesh_instance.custom_aabb
	_water.custom_aabb = _mesh_instance.custom_aabb


## Con level 0 se dibujan todas las muestras.
func set_detail(level: int) -> void:
	if level == _detail:
		return
	_detail = level
	_mesh_instance.mesh = _grids[level]
	_water.mesh = _grids[level]
	_grass.multimesh = _full_grass if level == 0 or thin_grass == null else thin_grass


func has_collision() -> bool:
	return _collision.is_loaded()


func set_collision(value: bool) -> void:
	_collision.set_loaded(value)


## Los datos del chunk son otros, por ejemplo al cargar una partida.
func replace_data(data: TerrainChunkData) -> void:
	_refresh_water(data)


## Actualiza malla y colisión desde el mismo estado. regions contiene Rect2i en
## muestras globales, que pueden salirse una muestra del chunk.
func refresh(terrain: TerrainService, data: TerrainChunkData, regions: Array) -> void:
	prepare(terrain, data, regions)
	upload()


## La parte de refresh que solo hace cálculos. Varios chunks pueden hacerla a la vez en
## otros hilos si nadie cambia el terreno mientras tanto.
func prepare(terrain: TerrainService, data: TerrainChunkData, regions: Array) -> void:
	var start: int = Time.get_ticks_usec()
	_surface.prepare(terrain, data, regions)
	last_mesh_ms = (Time.get_ticks_usec() - start) / 1000.0
	last_collision_ms = 0.0
	var inner: Rect2i = terrain.get_chunk_grid_rect(data.chunk_id)
	var local: Array[Rect2i] = []
	for region: Rect2i in regions:
		var inside: Rect2i = region.intersection(inner)
		if inside.has_area():
			local.append(Rect2i(inside.position - inner.position, inside.size))
	_collision_changed = not local.is_empty()
	if _collision_changed:
		start = Time.get_ticks_usec()
		_collision.prepare(data, local)
		last_collision_ms = (Time.get_ticks_usec() - start) / 1000.0


## Lleva lo calculado a la GPU y a la física. Solo desde el hilo principal.
func upload() -> void:
	var start: int = Time.get_ticks_usec()
	_surface.upload()
	_clutter.visible = _surface.has_clutter
	if _surface.extra_texture != null and not _has_extra:
		_has_extra = true
		var ground: ShaderMaterial = _mesh_instance.material_override
		ground.set_shader_parameter("extra_materials", _surface.extra_texture)
		ground.set_shader_parameter("has_extra", true)
	last_mesh_ms += (Time.get_ticks_usec() - start) / 1000.0
	if _collision_changed:
		start = Time.get_ticks_usec()
		_collision.upload()
		last_collision_ms += (Time.get_ticks_usec() - start) / 1000.0


## Lleva la hierba a la GPU. No toca la malla ni la colisión.
func refresh_grass(data: TerrainChunkData) -> void:
	_grass_map.update(_create_grass_image(data))


## Lleva a la GPU la altura del agua. Solo cambia al crear o cargar el terreno: que suba o
## baje la profundidad lo decide el suelo.
func _refresh_water(data: TerrainChunkData) -> void:
	_water.visible = not data.water_level.is_empty()
	if not _water.visible:
		return
	var values := PackedFloat32Array()
	values.resize(data.water_level.size() * 2)
	for i: int in data.water_level.size():
		values[i * 2] = data.water_level[i]
		values[i * 2 + 1] = data.water_soak[i]
	var image := Image.create_from_data(data.resolution, data.resolution, false, Image.FORMAT_RGF, values.to_byte_array())
	(_water.material_override as ShaderMaterial).set_shader_parameter("water_map", ImageTexture.create_from_image(image))


## Hierba que se dibuja en una muestra local, de 0 a 1.
func get_visual_grass(coords: Vector2i) -> float:
	return _drawn_grass[coords.y * _resolution + coords.x] / 255.0


func _create_grass_image(data: TerrainChunkData) -> Image:
	_drawn_grass = data.grass.duplicate()
	_grass.visible = _full_grass != null and _drawn_grass.count(0) < _drawn_grass.size()
	return Image.create_from_data(
			data.resolution, data.resolution, false, Image.FORMAT_R8, data.grass)


## Altura con la que se dibuja una muestra local.
func get_visual_height(coords: Vector2i) -> float:
	return _surface.get_height(coords)


## Parte visible de un material en una muestra local, de 0 a 1.
func get_visual_weight(coords: Vector2i, channel: int) -> float:
	return _surface.get_weight(coords, channel)


## Cuadrícula de 1 m para el modo observador.
func set_grid_visible(value: bool) -> void:
	(_mesh_instance.material_override as ShaderMaterial).set_shader_parameter(
			"grid_strength", 0.25 if value else 0.0)
