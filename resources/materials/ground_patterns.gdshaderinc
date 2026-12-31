// Dibujos y colores comunes al suelo, a las piedras y al agua (ver docs/material-options.md).

// Los colores se escriben como se ven en pantalla.
vec3 tone(float r, float g, float b) {
	return pow(vec3(r, g, b), vec3(2.2));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Ruido con su pendiente: xy, pendiente; z, valor.
vec3 noise_slope(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash(i);
	float b = hash(i + vec2(1, 0));
	float c = hash(i + vec2(0, 1));
	float d = hash(i + vec2(1, 1));
	float k = a - b - c + d;
	return vec3(du * (vec2(b - a, c - a) + k * u.yx),
			a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y);
}

// Reparte el suelo en piezas: piedras, terrones o placas.
struct Piece {
	float id; // Valor al azar de la pieza.
	vec2 offset; // Desde su centro.
	float edge; // Distancia al borde con la vecina, aproximada.
	vec2 edge_slope; // Hacia dónde crece esa distancia.
};

Piece find_piece(vec2 p) {
	vec2 cell = floor(p);
	float nearest = 8.0;
	float second = 8.0;
	vec2 offset = vec2(0.0);
	vec2 other = vec2(0.0);
	vec2 id = cell;
	for (int z = -1; z <= 1; z++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(z));
			vec2 v = p - c - 0.15 - 0.7 * vec2(hash(c), hash(c + 57.0));
			float d = length(v);
			if (d < nearest) {
				second = nearest;
				other = offset;
				nearest = d;
				offset = v;
				id = c;
			} else if (d < second) {
				second = d;
				other = v;
			}
		}
	}
	Piece piece;
	piece.id = hash(id + 13.0);
	piece.offset = offset;
	piece.edge = second - nearest;
	piece.edge_slope = other / max(second, 0.001) - offset / max(nearest, 0.001);
	return piece;
}

// Color de una piedra de grava. pick y shade son valores al azar de la piedra.
vec3 get_stone_color(vec3 base, float pick, float shade) {
	return pick > 0.86 ? tone(0.52, 0.50, 0.46) * mix(0.7, 1.2, shade) : base * mix(0.55, 1.35, shade);
}

// Color de un terrón de tierra suelta.
vec3 get_clod_color(float shade) {
	return mix(tone(0.46, 0.30, 0.19), tone(0.60, 0.46, 0.32), shade);
}
