extends SceneTree
## Comprueba en un proyecto vacío de Godot que lo importado coincide con lo calculado:
## cada hueso en cada animación, y la mano derecha en el agarre de cada herramienta.

const LIMIT_M: float = 0.01
## Aquí se mira también entre fotogramas, donde un giro rápido separa la mano algo más.
const GRIP_LIMIT_M: float = 0.02
const TOOLS: Dictionary = {
	"shovel": ["hold_shovel", "shovel_dig", "shovel_deposit", "shovel_stump"],
	"tamper": ["hold_tamper", "tamper_compact"],
	"rake": ["hold_rake", "rake_level"],
	"chainsaw": ["hold_chainsaw", "chainsaw_tree_low", "chainsaw_tree_high", "chainsaw_log"],
	"pickaxe": ["hold_pickaxe", "pickaxe_break"],
}
## Escenario: piezas que debe tener cada modelo y límites de su caja, en ejes de Godot. Salen
## de scenes/places y de los scripts que hoy crean árboles, troncos y piedras.
const SCENERY: Dictionary = {
	"cabin": [["Base", "Walls", "Roof", "Details", "Smoke", "DoorMark"], Vector3(-3.1, -1.3, -2.9), Vector3(3.1, 5.3, 2.9)],
	"refuge": [["Base", "Walls", "Roof", "Details", "Pole", "Flag", "DoorMark"], Vector3(-3.6, -1.35, -4.0), Vector3(3.1, 6.65, 3.1)],
	"notice_board": [["Frame", "Paper1", "Paper2", "Paper3", "SheetArea", "ReadMark"], Vector3(-1.0, -0.8, -0.45), Vector3(1.0, 2.4, 0.45)],
	"portfolio": [["Book"], Vector3(-0.3, 0.9, -0.6), Vector3(0.3, 1.4, -0.2)],
	"notice_board_refuge": [["Frame", "Paper1", "Paper2", "SheetArea", "ReadMark"], Vector3(-1.0, -0.8, -0.45), Vector3(1.0, 2.4, 0.45)],
	"fir_slim": [["Trunk", "Crown"], Vector3(-1.0, -0.8, -1.0), Vector3(1.0, 5.1, 1.0)],
	"fir_wide": [["Trunk", "Crown"], Vector3(-1.25, -0.8, -1.25), Vector3(1.25, 3.9, 1.25)],
	"fir_dead": [["Trunk"], Vector3(-0.75, -0.8, -0.75), Vector3(0.75, 3.75, 0.75)],
	"stump": [["Roots", "Bark", "Top"], Vector3(-0.36, -0.8, -0.36), Vector3(0.36, 0.38, 0.36)],
	"log": [["Bark", "EndBase", "EndTop"], Vector3(-0.15, -0.5, -0.15), Vector3(0.15, 0.5, 0.15)],
	"rock_a": [["Rock"], Vector3(-0.6, -0.35, -0.6), Vector3(0.6, 0.62, 0.6)],
	"rock_b": [["Rock"], Vector3(-0.6, -0.35, -0.6), Vector3(0.6, 0.62, 0.6)],
	"rock_c": [["Rock"], Vector3(-0.6, -0.35, -0.6), Vector3(0.6, 0.62, 0.6)],
	"stone_a": [["Rock"], Vector3(-0.6, -0.35, -0.6), Vector3(0.6, 0.62, 0.6)],
	"stone_b": [["Rock"], Vector3(-0.6, -0.35, -0.6), Vector3(0.6, 0.62, 0.6)],
	"gravel_chip": [["Chip"], Vector3(-0.5, -0.1, -0.5), Vector3(0.5, 0.5, 0.5)],
	"earth_clod": [["Chip"], Vector3(-0.5, -0.1, -0.5), Vector3(0.5, 0.5, 0.5)],
	"grass_tuft": [["Tuft"], Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 1.0, 0.5)],
	"bush": [["Leaves"], Vector3(-0.75, -0.1, -0.7), Vector3(0.75, 0.75, 0.7)],
	"supply_crate": [["Crate"], Vector3(-0.16, 0.0, -0.155), Vector3(0.16, 0.26, 0.155)],
	"signpost": [["Post", "ArrowUpper", "ArrowLower"], Vector3(-0.9, -0.6, -0.4), Vector3(0.9, 2.3, 0.4)],
	"fence": [["Fence"], Vector3(-1.15, -0.5, -0.2), Vector3(1.15, 1.15, 0.2)],
	"fence_broken": [["Fence"], Vector3(-1.2, -0.5, -0.45), Vector3(1.15, 1.15, 0.2)],
}
const PLACES: Array[String] = ["cabin", "refuge", "notice_board", "notice_board_refuge", "portfolio"]
## De la muñeca al centro del puño.
const GRIP_M: float = 0.1104

var _bad: int = 0


func _initialize() -> void:
	await process_frame
	var hero: Node3D = _add("character")
	var skeleton: Skeleton3D = hero.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = hero.find_children("*", "AnimationPlayer", true, false)[0]
	_check_bones(skeleton, player)
	_check_grips(skeleton, player)
	for part: String in ["DoorLeft", "DoorRight", "Tailgate", "SteeringWheel", "FrontLeft", "DriverSeat", "CargoBed"]:
		if _add("compact_4x4").find_child(part, true, false) == null:
			_fail("al vehículo le falta %s" % part)
	for model: String in SCENERY:
		_check_scenery(model)
	print("Importación en Godot, fallos: %d" % _bad)
	quit(1 if _bad > 0 else 0)


func _check_scenery(model: String) -> void:
	var node: Node3D = _add(model)
	for part: String in SCENERY[model][0]:
		if node.find_child(part, true, false) == null:
			_fail("%s: falta %s" % [model, part])
	var bounds := AABB()
	for item: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = item.global_transform * item.mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
		if model in PLACES:
			continue
		# Un solo material con el color en los vértices: así se dibujan miles de una vez.
		var paint := item.mesh.surface_get_material(0) as BaseMaterial3D
		if item.mesh.get_surface_count() != 1 or not paint.vertex_color_use_as_albedo:
			_fail("%s: %s no usa un solo material con color por vértice" % [model, item.name])
	var allowed := AABB(SCENERY[model][1], SCENERY[model][2] - SCENERY[model][1]).grow(0.005)
	if not allowed.encloses(bounds):
		_fail("%s: ocupa de %s a %s" % [model, bounds.position, bounds.end])


func _add(model: String) -> Node3D:
	var node: Node3D = (load("res://%s.glb" % model) as PackedScene).instantiate()
	root.add_child(node)
	return node


func _fail(text: String) -> void:
	_bad += 1
	print("FALLO ", text)


func _check_bones(skeleton: Skeleton3D, player: AnimationPlayer) -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://expected.json"))
	for clip: String in expected:
		var worst: float = 0.0
		for row: Array in expected[clip]:
			player.play(clip)
			player.seek(row[0], true)
			skeleton.force_update_all_bone_transforms()
			var bones: Dictionary = row[1]
			for bone: String in bones:
				var p: Array = bones[bone]
				var pose: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
				worst = maxf(worst, pose.origin.distance_to(Vector3(p[0], p[1], p[2])))
		if worst > LIMIT_M:
			_fail("%s: un hueso se separa %.0f mm" % [clip, worst * 1000.0])


func _check_grips(skeleton: Skeleton3D, player: AnimationPlayer) -> void:
	for tool_name: String in TOOLS:
		var tool_node: Node3D = _add(tool_name)
		var grip: Vector3 = (tool_node.find_child("GripRight", true, false) as Node3D).global_position
		for clip: String in TOOLS[tool_name]:
			player.play(clip)
			var worst: float = 0.0
			for i: int in 21:
				player.seek(player.get_animation(clip).length * i / 20.0, true)
				skeleton.force_update_all_bone_transforms()
				var hook: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("Tool"))
				var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
				worst = maxf(worst, absf(hand.origin.distance_to(hook * grip) - GRIP_M))
			if worst > GRIP_LIMIT_M:
				_fail("%s: la mano derecha se separa %.0f mm del agarre" % [clip, worst * 1000.0])
