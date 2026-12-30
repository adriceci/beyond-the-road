class_name TerrainColumn
extends RefCounted
## Copia editable del suelo que hay bajo una muestra. Las operaciones modifican
## columnas y las entregan en una TerrainMutation; nunca tocan los datos del chunk.
##
## De abajo arriba: roca (fija), capa firme y capa suelta. La altura se deriva de
## la masa de cada capa, por lo que no se puede cambiar sin mover material.

## Grosor con el que se mezcla la humedad del material añadido.
const MOISTURE_LAYER_M: float = 0.15

## Coordenadas globales de la muestra.
var grid: Vector2i
var material: MaterialDefinition
## Superficie que representa la muestra, en m².
var area: float
## Altura de la roca, en metros.
var bedrock: float
## Masa seca de cada capa, en kg.
var firm_mass: float
var loose_mass: float
## Compactación de la capa firme, de 0 a 1. La capa suelta siempre es 0.
var compaction: float
## Humedad de la superficie, de 0 a 1.
var moisture: float


func get_total_mass() -> float:
	return firm_mass + loose_mass


func get_firm_depth() -> float:
	return firm_mass / (area * material.get_density(compaction))


func get_loose_depth() -> float:
	return loose_mass / (area * material.loose_density)


func get_height() -> float:
	return bedrock + get_firm_depth() + get_loose_depth()


## Quita masa empezando por la capa suelta. No comprueba que haya suficiente.
func remove_mass(mass: float) -> void:
	var from_loose: float = minf(mass, loose_mass)
	loose_mass -= from_loose
	firm_mass -= mass - from_loose


## Masa que hay que quitar para bajar la superficie esa distancia, en kg.
func get_mass_in_top(depth: float) -> float:
	var loose_depth: float = get_loose_depth()
	if depth <= loose_depth:
		return depth * area * material.loose_density
	var firm: float = (depth - loose_depth) * area * material.get_density(compaction)
	return loose_mass + minf(firm, firm_mass)


func add_loose(mass: float, added_moisture: float) -> void:
	var layer: float = MOISTURE_LAYER_M * area * material.loose_density
	moisture = lerpf(moisture, added_moisture, mass / (mass + layer))
	loose_mass += mass


## Integra parte de la capa suelta (de 0 a 1) en la firme y aumenta la compactación
## de esta hasta target. Conserva la masa; solo reduce volumen.
func compact(loose_fraction: float, target: float) -> void:
	var moved: float = loose_mass * loose_fraction
	if moved > 0.0:
		var volume: float = firm_mass / material.get_density(compaction) \
				+ moved / material.get_density(target)
		firm_mass += moved
		loose_mass -= moved
		compaction = material.get_compaction(firm_mass / volume)
	compaction = maxf(compaction, target)


func is_valid() -> bool:
	return is_finite(firm_mass) and is_finite(loose_mass) and is_finite(compaction) \
			and is_finite(moisture) and firm_mass >= 0.0 and loose_mass >= 0.0 \
			and compaction >= 0.0 and compaction <= 1.0 and moisture >= 0.0 and moisture <= 1.0
