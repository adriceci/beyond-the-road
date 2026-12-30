class_name TerrainChunk
extends Node3D
## Representación en escena de un chunk: malla visible y colisión.

@onready var _mesh_instance: MeshInstance3D = $Mesh
@onready var _collision: CollisionShape3D = $Body/Collision


## Regenera malla y colisión desde el mismo estado. El nodo debe estar en el árbol.
func rebuild(data: TerrainChunkData, palette: MaterialPalette) -> void:
	_mesh_instance.mesh = TerrainMeshBuilder.build(data, palette)
	TerrainCollisionBuilder.apply(data, _collision)
