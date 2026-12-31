class_name WaterDefinition
extends Resource
## Agua de los charcos. No forma capas ni se excava: llena lo que queda por debajo de su
## altura. Siempre va rodeada de un anillo de barro (ver ADR-0010).

## Densidad del agua, en kg/m³.
const DENSITY: float = 1000.0
## Profundidad desde la que la película de agua bajo el neumático ya está completa.
const FILM_M: float = 0.04

@export var display_name: String = "Agua"
@export var surface_color: Color = Color(0.13, 0.15, 0.16)

@export_group("Conducción")
## Resistencia al avance de una rueda que aparta agua, sin unidad. La fuerza crece con la
## profundidad y con el cuadrado de la velocidad.
@export_range(0.0, 5.0, 0.05) var drag_coefficient: float = 1.6
## Parte de la adherencia que se pierde despacio y a la velocidad fast_speed o más.
@export_range(0.0, 0.9, 0.01) var slow_grip_loss: float = 0.2
@export_range(0.0, 0.9, 0.01) var fast_grip_loss: float = 0.55
@export_range(1.0, 30.0, 0.5, "suffix:m/s") var fast_speed: float = 12.0

@export_group("Anillo de barro")
## Ancho mínimo de barro alrededor del agua.
@export_range(0.3, 3.0, 0.05, "suffix:m") var mud_ring_m: float = 0.8
## Humedad del barro junto al agua y al final del anillo.
@export_range(0.62, 0.99, 0.01) var inner_moisture: float = 0.9
@export_range(0.62, 0.99, 0.01) var outer_moisture: float = 0.68
## Compactación máxima del barro del anillo y del fondo al crear el charco.
@export_range(0.0, 1.0, 0.01) var mud_compaction: float = 0.35
## Metros en los que el barro se va secando más allá del anillo.
@export_range(0.1, 2.0, 0.05, "suffix:m") var damp_edge_m: float = 0.5


## Fuerza que frena una rueda dentro del agua, en N.
func get_drag(depth: float, width: float, speed: float) -> float:
	return 0.5 * DENSITY * drag_coefficient * width * maxf(depth, 0.0) * speed * speed


## Parte de la adherencia que queda, de 0 a 1.
func get_grip(depth: float, speed: float) -> float:
	var loss: float = lerpf(slow_grip_loss, fast_grip_loss, clampf(absf(speed) / fast_speed, 0.0, 1.0))
	return 1.0 - loss * clampf(depth / FILM_M, 0.0, 1.0)


## Humedad mínima del suelo a esa distancia de la orilla, en metros. Con 1 puede haber agua.
func get_soak(distance: float) -> float:
	if distance <= TerrainChunkData.SHORE_M:
		return 1.0
	if distance <= mud_ring_m:
		return lerpf(inner_moisture, outer_moisture, distance / mud_ring_m)
	return outer_moisture * (1.0 - smoothstep(mud_ring_m, mud_ring_m + damp_edge_m, distance))


## Lo más lejos de la orilla que el agua cambia el suelo.
func get_reach() -> float:
	return mud_ring_m + damp_edge_m
