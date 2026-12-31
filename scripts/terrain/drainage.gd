class_name Drainage
extends RefCounted
## Charcos que se vacían y se vuelven a llenar. El agua no se simula: de cada charco se busca
## el camino por el que podría salir y su punto más alto manda. Si alguien cava una zanja más
## baja que el agua hasta fuera del charco, el nivel baja hasta el fondo de la zanja. Vacío
## del todo, el barro se va secando y ya se puede arreglar (ver ADR-0010).

## Metros por segundo que bajan y suben las aguas.
const DRAIN_SPEED: float = 0.012
const FILL_SPEED: float = 0.0012
## Lejos de la orilla ya cuenta como fuera del charco.
const OUTSIDE_M: float = 1.0
## Desnivel con el que el agua corre, y agua que ya no es un charco.
const FALL_M: float = 0.01
const DRY_M: float = 0.012
## Parte del charco con agua por debajo de la cual se da por vacío.
const DRY_SHARE: float = 0.15
## Escalones de altura con los que se busca la salida.
const HEIGHT_STEP_M: float = 0.004
const TICK_SECONDS: float = 0.25
## Humedad a la que deja el barro un charco vacío y lo que se seca cada segundo.
const DRY_MOISTURE: float = 0.4
const DRY_SPEED: float = 0.012
const DRY_COLUMNS_PER_TICK: int = 90


class Pool:
	extends RefCounted
	var shape: Vector4
	## Altura del agua con el charco lleno, ahora y hasta donde puede llegar.
	var full: float
	var level: float
	var spill: float
	var floor_height: float
	var grids: Array[Vector2i] = []
	var soaks := PackedFloat32Array()
	var ids: Array[Vector2i] = []
	var has_water: bool = true
	var dirty: bool = true
	## Muestra por la que va el secado, o -1.
	var drying: int = -1


## Cuánto llueve, de 0 a 1. Lo fija el clima.
var rain: float = 0.0
var pools: Array[Pool] = []

var _world: TerrainWorld
var _wait: float = 0.0
var _ready: bool = false


func _init(world: TerrainWorld) -> void:
	_world = world


func has_pools() -> bool:
	return _world.generator.water != null and not _world.generator.pools.is_empty()


## El terreno es otro, por ejemplo al cargar una partida.
func reset() -> void:
	_ready = false
	pools.clear()


## Vuelve a mirar los charcos que toca una zona (X, Z) que ha cambiado.
func wake(area: Rect2) -> void:
	for pool: Pool in pools:
		if area.grow(pool.shape.z * 1.3 + OUTSIDE_M).has_point(Vector2(pool.shape.x, pool.shape.y)):
			pool.dirty = true


func find_pool(point: Vector2) -> Pool:
	_prepare()
	for pool: Pool in pools:
		if point.distance_to(Vector2(pool.shape.x, pool.shape.y)) <= pool.shape.z * 1.3 + OUTSIDE_M:
			return pool
	return null


func advance(delta: float) -> void:
	if not has_pools():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += TICK_SECONDS
	_prepare()
	# Como mucho se busca la salida de uno por vez.
	for pool: Pool in pools:
		if pool.dirty:
			pool.dirty = false
			_find_spill(pool)
			break
	for pool: Pool in pools:
		_move_water(pool)
		if pool.drying >= 0:
			_dry(pool)


func _prepare() -> void:
	if _ready:
		return
	_ready = true
	pools.clear()
	var service: TerrainService = _world.service
	var water: WaterDefinition = _world.generator.water
	if water == null:
		return
	for shape: Vector4 in _world.generator.pools:
		var pool := Pool.new()
		pool.shape = shape
		pool.full = _world.generator.get_pool_level(shape)
		pool.level = pool.full
		pool.spill = INF
		var center := Vector2(shape.x, shape.y)
		var reach: float = shape.z * 1.22 + water.get_reach()
		var first := Vector2i(service.world_to_grid(center - Vector2.ONE * reach).floor())
		var last := Vector2i(service.world_to_grid(center + Vector2.ONE * reach).ceil())
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var grid := Vector2i(x, z)
				var soak: float = water.get_soak(SpikeTerrainGenerator.get_shore_distance(service.grid_to_world(grid), shape))
				if soak <= 0.0 or is_nan(service.get_grid_height(grid)):
					continue
				pool.grids.append(grid)
				pool.soaks.append(soak)
				for id: Vector2i in service.get_holder_ids(grid):
					if not pool.ids.has(id):
						pool.ids.append(id)
		if pool.grids.is_empty():
			continue
		var water_now: Vector2 = service.get_grid_water(Vector2i(service.world_to_grid(center).round()))
		pool.has_water = water_now.y >= 1.0
		if pool.has_water:
			pool.level = water_now.x
		pools.append(pool)


## El punto más alto del camino más bajo que lleva desde el centro hasta fuera. Por encima
## del nivel lleno no se busca: el charco ya no llega ahí.
func _find_spill(pool: Pool) -> void:
	var service: TerrainService = _world.service
	var center := Vector2(pool.shape.x, pool.shape.y)
	var outside: float = pool.shape.z * 1.22 + OUTSIDE_M
	pool.floor_height = INF
	var start := Vector2i(service.world_to_grid(center).round())
	for i: int in pool.grids.size():
		if pool.soaks[i] >= 1.0:
			var height: float = service.get_grid_height(pool.grids[i])
			if height < pool.floor_height:
				pool.floor_height = height
				start = pool.grids[i]
	pool.spill = INF
	if pool.floor_height >= pool.full:
		return
	var steps: int = ceili((pool.full - pool.floor_height) / HEIGHT_STEP_M) + 1
	var queues: Array[Array] = []
	for i: int in steps:
		queues.append([])
	queues[0].append(start)
	var seen: Dictionary[Vector2i, bool] = {start: true}
	for step: int in steps:
		var top: float = pool.floor_height + step * HEIGHT_STEP_M
		while not queues[step].is_empty():
			var grid: Vector2i = queues[step].pop_back()
			var height: float = service.get_grid_height(grid)
			if service.grid_to_world(grid).distance_to(center) >= outside:
				if height < pool.full - FALL_M:
					pool.spill = top
					return
				continue
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = grid + side
				if seen.has(next):
					continue
				seen[next] = true
				var next_height: float = service.get_grid_height(next)
				if is_nan(next_height) or next_height >= pool.full:
					continue
				queues[maxi(step, ceili((next_height - pool.floor_height) / HEIGHT_STEP_M))].append(next)


func _move_water(pool: Pool) -> void:
	var target: float = minf(pool.full, pool.spill)
	if pool.has_water:
		if pool.level > target + 0.0005:
			_set_level(pool, maxf(pool.level - DRAIN_SPEED * TICK_SECONDS, target))
		elif rain > 0.0 and pool.level < target - 0.0005:
			_set_level(pool, minf(pool.level + FILL_SPEED * rain * TICK_SECONDS, target))
		elif pool.spill < pool.full and _is_almost_dry(pool):
			_empty(pool)
	elif rain > 0.0 and is_finite(pool.floor_height) and pool.floor_height < target - DRY_M * 2.0:
		pool.has_water = true
		pool.drying = -1
		_set_level(pool, pool.floor_height + DRY_M * 1.5)


## Lo que quede en el fondo de la zanja no cuenta como charco.
func _is_almost_dry(pool: Pool) -> bool:
	var wet: int = 0
	var inside: int = 0
	for i: int in pool.grids.size():
		if pool.soaks[i] >= 1.0:
			inside += 1
			wet += int(pool.level - _world.service.get_grid_height(pool.grids[i]) > DRY_M)
	return wet < inside * DRY_SHARE


## Cambia la altura del agua en todas sus muestras y vuelve a mojar la orilla.
func _set_level(pool: Pool, level: float) -> void:
	pool.level = level
	for i: int in pool.grids.size():
		_world.service.set_grid_water(pool.grids[i], level, pool.soaks[i])
	_show(pool)


## Ya no queda agua. El barro deja de estar siempre mojado y empieza a secarse.
func _empty(pool: Pool) -> void:
	pool.has_water = false
	pool.drying = 0
	for grid: Vector2i in pool.grids:
		_world.service.set_grid_water(grid, TerrainChunkData.NO_WATER, 0.0)
	_show(pool)


func _show(pool: Pool) -> void:
	for id: Vector2i in pool.ids:
		_world.get_chunk(id).replace_data(_world.service.get_chunk_data(id))


## Seca unas pocas muestras cada vez, dando vueltas hasta que todas llegan.
func _dry(pool: Pool) -> void:
	var mutation := TerrainMutation.new(TerrainMutation.Operation.LEVEL)
	var laps: float = ceilf(float(pool.grids.size()) / DRY_COLUMNS_PER_TICK)
	var loss: float = DRY_SPEED * TICK_SECONDS * laps
	var end: int = mini(pool.drying + DRY_COLUMNS_PER_TICK, pool.grids.size())
	for i: int in range(pool.drying, end):
		var column: TerrainColumn = _world.service.read_column(pool.grids[i])
		var wet: bool = false
		for layer: TerrainLayer in column.layers:
			if layer.moisture > DRY_MOISTURE + 0.001:
				layer.moisture = maxf(layer.moisture - loss, DRY_MOISTURE)
				wet = true
		if wet:
			mutation.columns.append(column)
	if not mutation.columns.is_empty():
		_world.service.apply_mutation(mutation, true)
		pool.dirty = false
	pool.drying = end
	if end < pool.grids.size():
		return
	pool.drying = 0
	for grid: Vector2i in pool.grids:
		if _world.service.get_grid_moisture(grid) > DRY_MOISTURE + 0.001:
			return
	pool.drying = -1
