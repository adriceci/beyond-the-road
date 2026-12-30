class_name RoughTerrainGenerator
extends SpikeTerrainGenerator
## Relieve irregular de hasta 20 cm entre muestras, repetible y dependiente solo de
## la posición en el mundo. Delata diagonales o bordes mal calculados.


func get_height(point: Vector2) -> float:
	var noise: float = fposmod(sin(point.x * 127.1 + point.y * 311.7) * 43758.5, 1.0)
	return point.x * 0.1 - point.y * 0.05 + snappedf(noise, 0.001) * 0.2
