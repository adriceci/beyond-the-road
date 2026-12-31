class_name RoadMark
extends Node3D
## Enseña en el suelo el tramo que hay que arreglar: un borde con cuatro estacas y el interior
## en ámbar donde aún se hunde y en verde donde ya está firme. Sigue la forma del terreno.

const PENDING := Color(0.949, 0.694, 0.204, 0.15)
const FIRM := Color(0.5, 0.8, 0.42, 0.12)
const EDGE_ALPHA: float = 0.95
const EDGE_M: float = 0.13
const LIFT_M: float = 0.05
const STAKE_M: float = 1.35

var _check: RoadCheck
var _shown: int = -1
var _surface := MeshInstance3D.new()
var _stakes: Array[Node3D] = []


func _init(check: RoadCheck) -> void:
	_check = check
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface.material_override = material
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)
	for i: int in 4:
		var stake: Node3D = _make_stake()
		_stakes.append(stake)
		add_child(stake)


## Solo se rehace cuando se ha vuelto a medir el tramo.
func update() -> void:
	if _shown == _check.version:
		return
	_shown = _check.version
	var rows: int = _check.rows.size()
	var last: int = _check.rows[0].size() - 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in rows - 1:
		var color: Color = FIRM if _check.passable[r] else PENDING
		for i: int in last:
			_add_quad(tool, color, [_at(r, i), _at(r, i + 1), _at(r + 1, i + 1), _at(r + 1, i)])
		for i: int in [0, last]:
			var out: Vector3 = (_at(r, i) - _at(r, last - i)).normalized() * EDGE_M
			_add_quad(tool, Color(color, EDGE_ALPHA), [_at(r, i), _at(r, i) + out, _at(r + 1, i) + out, _at(r + 1, i)])
	for r: int in [0, rows - 1]:
		var color := Color(FIRM if _check.passable[r] else PENDING, EDGE_ALPHA)
		var out: Vector3 = (_at(r, 0) - _at(1 if r == 0 else r - 1, 0)).normalized() * EDGE_M
		for i: int in last:
			_add_quad(tool, color, [_at(r, i), _at(r, i + 1), _at(r, i + 1) + out, _at(r, i) + out])
	_surface.mesh = tool.commit()
	for n: int in 4:
		_stakes[n].position = _at(0 if n < 2 else rows - 1, 0 if n % 2 == 0 else last)


func _at(row: int, i: int) -> Vector3:
	var point: Vector2 = _check.rows[row][i]
	return Vector3(point.x, _check.heights[row][i] + LIFT_M, point.y)


func _add_quad(tool: SurfaceTool, color: Color, corners: Array[Vector3]) -> void:
	for n: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(color)
		tool.add_vertex(corners[n])


## Estaca con una cinta, para ver el tramo desde lejos y entre la hierba. No estorba al pasar.
func _make_stake() -> Node3D:
	var stake := Node3D.new()
	for part: Array in [[Vector3(0.06, STAKE_M, 0.06), Vector3(0.0, STAKE_M * 0.5, 0.0), Color(0.62, 0.45, 0.29)],
			[Vector3(0.075, 0.24, 0.075), Vector3(0.0, STAKE_M - 0.16, 0.0), HudStyle.WARNING]]:
		var box := BoxMesh.new()
		box.size = part[0]
		var material := StandardMaterial3D.new()
		material.albedo_color = part[2]
		material.roughness = 1.0
		box.material = material
		var view := MeshInstance3D.new()
		view.mesh = box
		view.position = part[1]
		stake.add_child(view)
	return stake
