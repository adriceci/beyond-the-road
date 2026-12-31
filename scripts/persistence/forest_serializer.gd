class_name ForestSerializer
extends RefCounted
## Guarda lo que ha cambiado en el bosque: árboles talados, rocas golpeadas o rotas y
## troncos sueltos. Lo que sigue intacto no se guarda. Las piedras pequeñas, todas.
##
## Cada árbol se identifica por su sitio y no por su número, que cambiaría al retocar el
## reparto del bosque.

## Diferencia máxima entre el sitio guardado y el del árbol.
const SAME_PLACE_M: float = 0.05
const MAX_LOGS: int = 5000
const MAX_STONES: int = 5000
## Con golpes muy cortos caben muchos en una roca, pero no más de 900.
const MAX_HITS: int = 2000
const MAX_CUTS: int = 500


static func capture(terrain: TerrainWorld) -> Dictionary:
	var changed: Array[Dictionary] = []
	var logs: Array[Dictionary] = []
	if terrain.timber != null:
		for obstacle: Obstacle in terrain.obstacles.obstacles:
			if obstacle.state != Obstacle.State.INTACT or obstacle.damage > 0.0 \
					or not obstacle.cuts.is_empty():
				changed.append({"position": obstacle.position, "state": int(obstacle.state),
					"damage": obstacle.damage, "hits": obstacle.hits.duplicate(),
					"cut_height": obstacle.cut_height, "cuts": obstacle.cuts.duplicate()})
		for wood: WoodLog in terrain.timber.logs:
			logs.append({"kind": int(wood.kind), "tree_scale": wood.tree_scale, "length": wood.length,
				"branches": wood.has_branches, "base_height": wood.base_height, "transform": wood.transform,
				"linear_velocity": wood.linear_velocity, "angular_velocity": wood.angular_velocity,
				"resting": wood.sleeping or wood.stuck, "stuck": wood.stuck, "bedded": wood.bedded,
				"cuts": wood.cuts.duplicate()})
	var stones: Array[Dictionary] = []
	if terrain.stones != null:
		for stone: Stone in terrain.stones.stones:
			stones.append({"position": stone.position, "size": stone.size, "yaw": stone.yaw, "source": stone.source})
	return {"changed": changed, "logs": logs, "stones": stones}


## Un diccionario vacío es válido: el bosque está como al principio.
static func is_valid(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	if state.is_empty():
		return true
	if not (state.get("changed") is Array and state.get("logs") is Array) \
			or state["logs"].size() > MAX_LOGS:
		return false
	for entry: Variant in state["changed"]:
		if not (entry is Dictionary and entry.get("position") is Vector2 and entry.get("state") is int
				and entry.get("damage") is float and entry["position"].is_finite()
				and entry.get("cut_height") is float and entry.get("hits") is PackedVector4Array):
			return false
		if not Obstacle.State.values().has(entry["state"]) or not (entry["damage"] >= 0.0 and entry["damage"] <= 1.0):
			return false
		if not (entry["cut_height"] >= 0.0 and entry["cut_height"] <= Forest.MAX_CUT_HEIGHT_M + 0.01) \
				or entry["hits"].size() > MAX_HITS or not _are_valid_cuts(entry.get("cuts")):
			return false
		for hit: Vector4 in entry["hits"]:
			if not (hit.is_finite() and hit.w > 0.0 and hit.w < 5.0):
				return false
	for entry: Variant in state["logs"]:
		if not _is_valid_log(entry):
			return false
	return _are_valid_stones(state.get("stones", []))


static func restore(terrain: TerrainWorld, state: Dictionary) -> void:
	terrain.reset_forest()
	if state.is_empty() or terrain.timber == null:
		return
	for entry: Dictionary in state["changed"]:
		# Si el árbol ya no existe en este bosque, no hay nada que cambiar.
		var obstacle: Obstacle = _find_at(terrain.obstacles, entry["position"])
		if obstacle != null:
			obstacle.state = entry["state"]
			obstacle.damage = entry["damage"]
			obstacle.hits = entry["hits"].duplicate()
			obstacle.cut_height = entry["cut_height"]
			obstacle.cuts = entry["cuts"].duplicate()
	terrain.settle_forest()
	terrain.timber.clear()
	for entry: Dictionary in state["logs"]:
		var wood: WoodLog = terrain.timber.add_log(entry["kind"], entry["tree_scale"],
				entry["length"], entry["branches"], entry["transform"], entry["base_height"])
		wood.linear_velocity = entry["linear_velocity"]
		wood.angular_velocity = entry["angular_velocity"]
		wood.stuck = entry["stuck"]
		if entry.get("bedded", false):
			wood.bedded = true
		wood.cuts = entry["cuts"].duplicate()
		if entry["resting"] and not wood.stuck:
			wood.rest_here()
	# Una partida anterior a la versión 11 no las tiene: se quedan las del principio.
	if state.has("stones"):
		terrain.stones.clear()
		for entry: Dictionary in state["stones"]:
			terrain.stones.add(entry["position"], entry["size"], entry["yaw"], entry["source"])


static func _are_valid_stones(stones: Variant) -> bool:
	if not stones is Array or stones.size() > MAX_STONES:
		return false
	for entry: Variant in stones:
		if not (entry is Dictionary and entry.get("position") is Vector3 and entry["position"].is_finite()
				and entry.get("size") is float and entry["size"] > 0.01 and entry["size"] < 2.0
				and entry.get("yaw") is float and is_finite(entry["yaw"]) and entry.get("source") is Vector2):
			return false
	return true


static func _are_valid_cuts(cuts: Variant) -> bool:
	if not cuts is PackedVector3Array or cuts.size() > MAX_CUTS:
		return false
	for wood_cut: Vector3 in cuts:
		if not (wood_cut.is_finite() and wood_cut.x >= 0.0 and wood_cut.x < 50.0 \
				and wood_cut.y >= 0.0 and wood_cut.y <= 1.0):
			return false
	return true


static func _find_at(map: ObstacleMap, place: Vector2) -> Obstacle:
	for obstacle: Obstacle in map.obstacles:
		if obstacle.position.distance_to(place) < SAME_PLACE_M:
			return obstacle
	return null


static func _is_valid_log(entry: Variant) -> bool:
	if not (entry is Dictionary and entry.get("kind") is int and entry.get("tree_scale") is float
			and entry.get("length") is float and entry.get("branches") is bool
			and entry.get("transform") is Transform3D and entry.get("linear_velocity") is Vector3
			and entry.get("angular_velocity") is Vector3 and entry.get("resting") is bool
			and entry.get("stuck") is bool and entry.get("bedded", false) is bool and entry.get("base_height") is float
			and _are_valid_cuts(entry.get("cuts"))):
		return false
	var place: Transform3D = entry["transform"]
	return [Obstacle.Kind.SLIM_FIR, Obstacle.Kind.WIDE_FIR].has(entry["kind"]) \
			and entry["tree_scale"] > 0.1 and entry["tree_scale"] < 10.0 \
			and entry["base_height"] >= 0.0 and entry["base_height"] < 50.0 \
			and entry["length"] > 0.05 and entry["length"] < 50.0 and place.is_finite() \
			and absf(place.basis.determinant() - 1.0) < 0.01 \
			and entry["linear_velocity"].is_finite() and entry["angular_velocity"].is_finite()
