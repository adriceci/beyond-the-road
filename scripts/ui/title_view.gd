class_name TitleView
extends Control
## Fondo de la pantalla de inicio: sierras al amanecer, abetos y el camino que se pierde.

const RIDGES: int = 5
const NEAR := Color(0.11, 0.15, 0.12)
const FAR := Color(0.78, 0.6, 0.47)
const SKY_TOP := Color(0.33, 0.45, 0.58)
const SKY_LOW := Color(0.97, 0.79, 0.56)
const ROAD := Color(0.42, 0.3, 0.2)


func _draw() -> void:
	var colors := PackedColorArray([SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), Vector2(size.x, size.y * 0.62), Vector2(0.0, size.y * 0.62)]), colors)
	draw_circle(Vector2(size.x * 0.72, size.y * 0.4), size.y * 0.07, Color(1.0, 0.93, 0.76), true, -1.0, true)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.0022
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for i: int in RIDGES:
		var part: float = float(i) / (RIDGES - 1)
		var color: Color = FAR.lerp(NEAR, pow(part, 0.75))
		var base: float = size.y * lerpf(0.44, 0.86, part)
		var ridge := PackedVector2Array([Vector2(size.x, size.y), Vector2(0.0, size.y)])
		var x: float = 0.0
		while x <= size.x + 12.0:
			ridge.append(Vector2(x, base - noise.get_noise_2d(x * lerpf(1.6, 0.8, part), i * 900.0) * size.y * lerpf(0.26, 0.12, part)))
			x += 12.0
		draw_colored_polygon(ridge, color)
		if i < 2:
			continue
		for j: int in 26 + i * 14:
			var at: Vector2 = ridge[2 + random.randi_range(0, ridge.size() - 3)]
			if i == RIDGES - 1 and absf(at.x - size.x * 0.66) < size.x * 0.08:
				continue
			_draw_fir(at + Vector2(random.randf_range(-5.0, 5.0), 6.0), size.y * lerpf(0.03, 0.13, part) * random.randf_range(0.7, 1.2), color.darkened(0.12))
	# El camino, del borde de abajo hasta perderse tras la última loma.
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i: int in 25:
		var part: float = i / 24.0
		var middle := Vector2(size.x * (0.66 + 0.05 * sin(part * 5.0) * (1.0 - part)), lerpf(size.y, size.y * 0.85, part))
		var half: float = size.x * lerpf(0.07, 0.006, sqrt(part))
		left.append(middle - Vector2(half, 0.0))
		right.append(middle + Vector2(half, 0.0))
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left, ROAD)


func _draw_fir(at: Vector2, height: float, color: Color) -> void:
	for i: int in 3:
		var low: float = height * i * 0.27
		var half: float = height * (0.24 - i * 0.055)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-half, -low), at + Vector2(half, -low), at + Vector2(0.0, -low - height * 0.46)]), color)
