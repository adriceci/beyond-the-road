shader_type spatial;
// Color del material por vértice y una cuadrícula de 1 m para leer el relieve.

uniform float grid_step = 1.0;
uniform float grid_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 cell = UV / grid_step;
	vec2 width = fwidth(cell);
	vec2 dist = abs(fract(cell - 0.5) - 0.5) / max(width, vec2(1e-5));
	float line = 1.0 - min(min(dist.x, dist.y), 1.0);
	// A lo lejos las líneas se desvanecen para no crear ruido.
	line *= 1.0 - smoothstep(0.2, 0.6, max(width.x, width.y));
	// Los colores de la paleta están en sRGB y ALBEDO espera valores lineales.
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = base * (1.0 - line * grid_strength);
	ROUGHNESS = 0.95;
}
