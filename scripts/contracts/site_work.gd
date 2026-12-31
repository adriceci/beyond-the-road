class_name SiteWork
extends RefCounted
## Trabajos que se hacen en el propio sitio: dejar firme un tramo, sacar un coche, quitar
## troncos del camino y reponer vallas. Mira cómo está el mundo; no guarda nada.

## Media anchura que tiene que quedar libre a cada lado del centro del camino.
const CLEAR_HALF_M: float = 1.5
## Un trozo más ligero que esto no estorba.
const SMALL_KG: float = 5.0
const ALONG_STEP_M: float = 0.3
## Madera que se lleva cada tramo de valla, y desde dónde se llega con el mismo tronco.
const FENCE_KG: float = 18.0
const FENCE_REACH_M: float = 2.4
const FENCE_AROUND_M: float = 5.0


## Está hecho todo lo que no es llevar algo.
static func is_ready(contract: ContractDefinition, session: SpikeSession) -> bool:
	return get_problem(contract, session).is_empty()


## Lo que falta, en una frase, o vacío.
static func get_problem(contract: ContractDefinition, session: SpikeSession) -> String:
	if not session.is_road_ready(contract):
		return "El tramo todavía no aguanta un vehículo."
	if not session.is_car_out(contract):
		return "El coche sigue atascado."
	if not get_logs_in_way(contract, session.terrain).is_empty():
		return "Todavía hay troncos en medio del camino."
	if not get_broken_fences(contract, session.terrain).is_empty():
		return "Quedan vallas rotas."
	return ""


## Cómo se llama en la pantalla lo que hay que ir a arreglar.
static func get_spot_name(contract: ContractDefinition, session: SpikeSession) -> String:
	if contract.is_rescue():
		return "Coche atascado"
	if contract.is_clearing() and not get_logs_in_way(contract, session.terrain).is_empty():
		return "Tronco en el camino"
	return "Valla rota" if contract.is_fencing() else "Barro"


## Prepara el sitio al aceptar: caen los árboles y se rompen las vallas del encargo. Si ya
## estaba así, no pone más.
static func begin(contract: ContractDefinition, terrain: TerrainWorld) -> void:
	if contract.is_clearing() and get_logs_in_way(contract, terrain).size() < contract.fallen_trunks.size():
		for trunk: Vector4 in contract.fallen_trunks:
			terrain.drop_trunk(trunk)
	if contract.is_fencing():
		var left: int = contract.fences_to_mend - get_broken_fences(contract, terrain).size()
		for piece: Breakable in get_fences(contract, terrain):
			if left > 0 and not piece.is_broken:
				left -= 1
				piece.break_down(Vector2.RIGHT, false)


## Troncos que cortan el tramo que hay que dejar libre. El que se lleva a rastras también cuenta.
static func get_logs_in_way(contract: ContractDefinition, terrain: TerrainWorld) -> Array[WoodLog]:
	var result: Array[WoodLog] = []
	if not contract.is_clearing() or terrain.timber == null:
		return result
	var generator: RegionGenerator = terrain.generator
	for wood: WoodLog in terrain.timber.logs:
		if wood.mass >= SMALL_KG and not wood.bedded and _is_in_way(wood, contract.clear_stretch, generator):
			result.append(wood)
	return result


static func _is_in_way(wood: WoodLog, stretch: Vector2, generator: RegionGenerator) -> bool:
	var center: Vector3 = wood.global_position
	if center.z > stretch.x + wood.length or center.z < stretch.y - wood.length:
		return false
	var ends: PackedVector3Array = wood.get_ends()
	var steps: int = maxi(ceili(wood.length / ALONG_STEP_M), 1)
	for i: int in steps + 1:
		var point: Vector3 = ends[0].lerp(ends[1], float(i) / steps)
		if point.z <= stretch.x and point.z >= stretch.y \
				and absf(point.x - generator.get_road_point(point.z).x) < CLEAR_HALF_M + wood.radius:
			return true
	return false


static func get_fences(contract: ContractDefinition, terrain: TerrainWorld) -> Array[Breakable]:
	return terrain.roadside.pieces.filter(func(piece: Breakable) -> bool:
		return piece.kind == Breakable.Kind.FENCE and piece.place.y <= contract.fence_stretch.x \
				and piece.place.y >= contract.fence_stretch.y)


static func get_broken_fences(contract: ContractDefinition, terrain: TerrainWorld) -> Array[Breakable]:
	if not contract.is_fencing():
		return []
	return get_fences(contract, terrain).filter(func(piece: Breakable) -> bool: return piece.is_broken)


## La valla o la señal rota más cercana a un punto, o null.
static func find_broken(point: Vector2, reach: float, terrain: TerrainWorld) -> Breakable:
	var best: Breakable = null
	for piece: Breakable in terrain.roadside.pieces:
		if piece.is_broken and piece.kind != Breakable.Kind.BRANCH and piece.place.distance_to(point) < reach \
				and (best == null or piece.place.distance_to(point) < best.place.distance_to(point)):
			best = piece
	return best


## Repone lo que dé de sí un tronco, empezando por lo más cercano. Devuelve cuántas piezas.
static func mend_with(wood: WoodLog, point: Vector2, terrain: TerrainWorld) -> int:
	var count: int = 0
	for i: int in floori(wood.mass / FENCE_KG):
		var piece: Breakable = find_broken(point, FENCE_REACH_M if count == 0 else FENCE_AROUND_M, terrain)
		if piece == null:
			break
		piece.mend()
		count += 1
	if count > 0:
		terrain.timber.remove_log(wood)
	return count


## Dónde está el trabajo, en X y Z, visto desde un punto.
static func get_spot(contract: ContractDefinition, terrain: TerrainWorld, from: Vector2) -> Vector2:
	var best := Vector2.INF
	for wood: WoodLog in get_logs_in_way(contract, terrain):
		var at := Vector2(wood.global_position.x, wood.global_position.z)
		if at.distance_to(from) < best.distance_to(from):
			best = at
	for piece: Breakable in get_broken_fences(contract, terrain):
		if piece.place.distance_to(from) < best.distance_to(from):
			best = piece.place
	return best
