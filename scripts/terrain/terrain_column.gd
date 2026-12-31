class_name TerrainColumn
extends RefCounted
## Copia editable del suelo que hay bajo una muestra. Las operaciones modifican
## columnas y las entregan en una TerrainMutation; nunca tocan los datos del chunk.
##
## Es una pila de capas sobre la roca (ver ADR-0007). La altura se deriva de la masa
## de cada capa, por lo que no se puede cambiar sin mover material.
##
## Se llama «superficie» a las capas superiores seguidas del mismo material:
## normalmente una firme y otra suelta encima.

const MAX_LAYERS: int = 4
## Grosor con el que se mezcla la humedad al unir material suelto a la capa firme.
const MOISTURE_LAYER_M: float = 0.15
## Lado de la huella de un neumático, en metros. Fija cómo se reparte la carga.
const LOAD_SIDE_M: float = 0.25
## Grosor suelto que oculta por completo la firmeza de lo que hay debajo.
const LOOSE_SUPPORT_M: float = 0.1
## Compactación con la que resiste el material suelto.
const LOOSE_SUPPORT_COMPACTION: float = 0.05
## Presión que aguanta la roca, en kPa.
const ROCK_STRENGTH_KPA: float = 1000.0
## Una capa suelta más fina que esto se une entera a la firme al compactar.
const MIN_LOOSE_M: float = 0.0001

## Coordenadas globales de la muestra.
var grid: Vector2i
## Superficie que representa la muestra, en m².
var area: float
## Altura de la roca, en metros.
var bedrock: float
## De abajo arriba. Sin capas, la roca queda a la vista.
var layers: Array[TerrainLayer] = []


## Null si solo queda roca.
func get_top() -> TerrainLayer:
	return null if layers.is_empty() else layers[-1]


func get_total_mass() -> float:
	var total: float = 0.0
	for layer: TerrainLayer in layers:
		total += layer.mass
	return total


func get_height() -> float:
	var height: float = bedrock
	for layer: TerrainLayer in layers:
		height += layer.get_volume() / area
	return height


func get_depth(layer: TerrainLayer) -> float:
	return layer.get_volume() / area


## Posición en layers de la capa más baja de la superficie, o -1 si no hay.
func get_surface_start() -> int:
	var index: int = layers.size() - 1
	while index > 0 and layers[index - 1].material == layers[index].material:
		index -= 1
	return index


## Grosor de la superficie, en metros.
func get_surface_depth() -> float:
	var depth: float = 0.0
	if not layers.is_empty():
		for i: int in range(get_surface_start(), layers.size()):
			depth += get_depth(layers[i])
	return depth


## Parte de la presión aplicada arriba (0 a 1) que llega a cada capa. Los materiales
## de encima la reparten; los sueltos, la mitad que los compactados.
func get_load_ratios() -> PackedFloat64Array:
	var ratios := PackedFloat64Array()
	ratios.resize(layers.size())
	if get_surface_start() <= 0:
		ratios.fill(1.0)
		return ratios
	var spread: float = 0.0
	var pending: float = 0.0
	for i: int in range(layers.size() - 1, -1, -1):
		var layer: TerrainLayer = layers[i]
		# Dentro de un mismo material no hay reparto: se comporta como un solo suelo.
		if i < layers.size() - 1 and layers[i + 1].material != layer.material:
			spread += pending
			pending = 0.0
		var ratio: float = LOAD_SIDE_M / (LOAD_SIDE_M + spread)
		ratios[i] = ratio * ratio
		pending += get_depth(layer) * (0.5 + 0.5 * layer.compaction)
	return ratios


## Presión en la superficie que soporta el conjunto sin ceder, en kPa. Manda la capa
## que peor aguanta la parte que le llega.
func get_support_kpa() -> float:
	var support: float = ROCK_STRENGTH_KPA
	var ratios: PackedFloat64Array = get_load_ratios()
	for i: int in layers.size():
		var layer: TerrainLayer = layers[i]
		var strength: float = layer.material.get_strength_kpa(
				maxf(layer.compaction, LOOSE_SUPPORT_COMPACTION), layer.moisture) / ratios[i]
		if layer.is_loose():
			support = lerpf(support, strength, minf(get_depth(layer) / LOOSE_SUPPORT_M, 1.0))
		else:
			support = minf(support, strength)
	return support


## Masa que se puede sacar sin llegar a otro material, en kg.
func get_surface_mass() -> float:
	var total: float = 0.0
	if not layers.is_empty():
		for i: int in range(get_surface_start(), layers.size()):
			total += layers[i].mass
	return total


## Masa de la superficie que hay que quitar para bajar esa distancia, en kg.
func get_mass_in_top(depth: float) -> float:
	var total: float = 0.0
	var pending: float = depth
	if layers.is_empty():
		return 0.0
	for i: int in range(layers.size() - 1, get_surface_start() - 1, -1):
		var layer: TerrainLayer = layers[i]
		var layer_depth: float = get_depth(layer)
		if pending <= layer_depth:
			return total + pending * area * layer.material.get_density(layer.compaction)
		total += layer.mass
		pending -= layer_depth
	return total


## Quita masa de arriba abajo y devuelve la suma de masa por humedad de lo quitado.
## No comprueba que haya suficiente.
func remove_mass(mass: float) -> float:
	var moisture_mass: float = 0.0
	var pending: float = mass
	while pending > 0.0 and not layers.is_empty():
		var layer: TerrainLayer = layers[-1]
		moisture_mass += minf(pending, layer.mass) * layer.moisture
		if layer.mass > pending:
			layer.mass -= pending
			break
		pending -= layer.mass
		layers.pop_back()
	return moisture_mass


func add_loose(material: MaterialDefinition, mass: float, moisture: float) -> void:
	if mass <= 0.0:
		return
	var top: TerrainLayer = get_top()
	if top != null and top.material == material and top.is_loose():
		top.moisture = lerpf(top.moisture, moisture, mass / (top.mass + mass))
		top.mass += mass
		return
	layers.append(TerrainLayer.create(material, mass, 0.0, moisture))
	_limit_layers()


## Compacta una capa hasta target. Si está suelta, solo asienta una parte (de 0 a 1),
## que pasa a la capa firme de debajo. Conserva la masa y no toca las capas inferiores.
func compact_layer(index: int, loose_fraction: float, target: float) -> void:
	var layer: TerrainLayer = layers[index]
	if not layer.is_loose():
		layer.compaction = maxf(layer.compaction, target)
		return
	var moved: float = layer.mass * loose_fraction
	if (layer.mass - moved) / (area * layer.material.loose_density) < MIN_LOOSE_M:
		moved = layer.mass
	if moved <= 0.0 or target <= 0.0:
		return
	var below: TerrainLayer = layers[index - 1] if index > 0 else null
	if below != null and below.material == layer.material and not below.is_loose():
		var volume: float = below.get_volume() + moved / layer.material.get_density(target)
		var active: float = minf(below.mass, MOISTURE_LAYER_M * area * layer.material.loose_density)
		below.moisture = lerpf(below.moisture, layer.moisture, moved / (moved + active))
		below.mass += moved
		below.compaction = layer.material.get_compaction(below.mass / volume)
	else:
		layers.insert(index, TerrainLayer.create(layer.material, moved, target, layer.moisture))
	layer.mass -= moved
	if layer.mass <= 0.0:
		layers.erase(layer)
	_limit_layers()


## Afloja la superficie hasta esa profundidad, contando lo que ya está suelto. Conserva la
## masa y devuelve los kilos aflojados.
func loosen(depth: float) -> float:
	var index: int = layers.size() - 1
	var pending: float = depth
	while index >= 0 and layers[index].is_loose():
		pending -= get_depth(layers[index])
		index -= 1
	if index < 0 or pending <= 0.0:
		return 0.0
	var firm: TerrainLayer = layers[index]
	var mass: float = minf(firm.mass, pending * area * firm.material.get_density(firm.compaction))
	firm.mass -= mass
	if index + 1 < layers.size() and layers[index + 1].material == firm.material:
		var above: TerrainLayer = layers[index + 1]
		above.moisture = lerpf(above.moisture, firm.moisture, mass / (above.mass + mass))
		above.mass += mass
	else:
		layers.insert(index + 1, TerrainLayer.create(firm.material, mass, 0.0, firm.moisture))
	if firm.mass <= 0.0:
		layers.remove_at(index)
	_limit_layers()
	return mass


func is_valid() -> bool:
	for layer: TerrainLayer in layers:
		if not layer.is_valid():
			return false
	return layers.size() <= MAX_LAYERS


## Si sobran capas, une las dos más próximas del mismo material. La superior se
## respeta mientras haya otra pareja, para no ocultar lo recién depositado.
func _limit_layers() -> void:
	while layers.size() > MAX_LAYERS:
		if not _merge_closest(layers.size() - 1) and not _merge_closest(layers.size()):
			return


func _merge_closest(count: int) -> bool:
	for distance: int in range(1, count):
		for i: int in count - distance:
			var lower: TerrainLayer = layers[i]
			var upper: TerrainLayer = layers[i + distance]
			if lower.material != upper.material:
				continue
			var volume: float = lower.get_volume() + upper.get_volume()
			var mass: float = lower.mass + upper.mass
			var loose: bool = lower.is_loose() and upper.is_loose()
			lower.moisture = lerpf(lower.moisture, upper.moisture, upper.mass / mass)
			lower.mass = mass
			lower.compaction = 0.0 if loose else lower.material.get_compaction(mass / volume)
			layers.remove_at(i + distance)
			return true
	return false
