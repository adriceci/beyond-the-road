extends TestCase
## Criterio de salida de la Fase 1: malla, consulta y colisión comparten
## coordenadas y elevación, también entre muestras.

const POINTS: int = 500
## 1 mm: muy por debajo de lo que se ve o nota una rueda.
const TOLERANCE_M: float = 0.001


func test_agreement_at_0_5_m() -> void:
	await _compare(65, 0.5)


func test_agreement_at_0_25_m() -> void:
	await _compare(129, 0.25)


func test_agreement_at_0_125_m() -> void:
	await _compare(257, 0.125)


func test_body_rests_on_surface() -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			tree, TerrainFixture.flat_generator(), 33, 0.25)
	var ball := RigidBody3D.new()
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	collision.shape = sphere
	ball.add_child(collision)
	ball.position = Vector3(0.1, 1.0, 0.1)
	tree.root.add_child(ball)
	await TerrainFixture.wait_ticks(tree, 180)
	# Jolt deja que los cuerpos en reposo penetren hasta este margen (2 cm).
	var slop: float = ProjectSettings.get_setting(
			"physics/jolt_physics_3d/simulation/penetration_slop")
	check_near(ball.position.y, 0.4, slop + 0.002, "altura de una bola de 0,4 m en reposo")
	await TerrainFixture.free_nodes(tree, [ball, world])


func _compare(resolution: int, spacing: float) -> void:
	var world: TerrainWorld = await TerrainFixture.spawn_world(
			tree, TerrainFixture.rough_generator(), resolution, spacing)
	check_none(TerrainFixture.find_mismatches(world, POINTS, TOLERANCE_M))
	await TerrainFixture.free_nodes(tree, [world])
