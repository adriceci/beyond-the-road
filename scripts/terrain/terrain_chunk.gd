class_name TerrainChunk
extends Node3D
## Representación en escena de un chunk: malla visible y colisión.

## Margen vertical de la caja de recorte sobre la altura máxima inicial.
const AABB_HEADROOM: float = 5.0

## Duración de la última actualización de cada parte, en ms.
var last_mesh_ms: float = 0.0
var last_collision_ms: float = 0.0

var _surface: TerrainSurfaceTexture
var _collision: TerrainCollisionBuilder
var _material: MaterialDefinition

@onready var _mesh_instance: MeshInstance3D = $Mesh
@onready var _collision_node: CollisionShape3D = $Body/Collision


## grid_mesh es la malla plana común. El nodo debe estar en el árbol.
func setup(data: TerrainChunkData, grid_mesh: ArrayMesh, material: MaterialDefinition) -> void:
	_material = material
	_surface = TerrainSurfaceTexture.new(data.resolution)
	_collision = TerrainCollisionBuilder.new(_collision_node, data.resolution, data.sample_spacing)
	_mesh_instance.mesh = grid_mesh

	var shader_material: ShaderMaterial = _mesh_instance.material_override
	shader_material.set_shader_parameter("surface_state", _surface.texture)
	shader_material.set_shader_parameter("resolution", data.resolution)
	shader_material.set_shader_parameter("spacing", data.sample_spacing)
	shader_material.set_shader_parameter("dry_color", material.surface_color)

	# La GPU mueve los vértices, así que la malla no conoce su altura real.
	var lowest: float = INF
	var highest: float = -INF
	for i: int in data.heights.size():
		lowest = minf(lowest, data.bedrock[i])
		highest = maxf(highest, data.heights[i])
	var size: float = data.get_size()
	_mesh_instance.custom_aabb = AABB(Vector3(-size * 0.5, lowest, -size * 0.5),
			Vector3(size, highest - lowest + AABB_HEADROOM, size))


## Actualiza malla y colisión desde el mismo estado. region está en muestras
## globales y puede salirse una muestra del chunk.
func refresh(terrain: TerrainService, data: TerrainChunkData, region: Rect2i) -> void:
	var start: int = Time.get_ticks_usec()
	_surface.update(terrain, data, _material, region)
	last_mesh_ms = (Time.get_ticks_usec() - start) / 1000.0
	last_collision_ms = 0.0
	var inner: Rect2i = terrain.get_chunk_grid_rect(data.chunk_id)
	var local: Rect2i = region.intersection(inner)
	if local.has_area():
		start = Time.get_ticks_usec()
		local.position -= inner.position
		_collision.update(data, local)
		last_collision_ms = (Time.get_ticks_usec() - start) / 1000.0


## Altura con la que se dibuja una muestra local.
func get_visual_height(coords: Vector2i) -> float:
	return _surface.get_height(coords)
