shader_type spatial;
// Desplaza la malla plana del chunk según su estado y colorea la superficie.
// Los vértices siguen el orden de las muestras (ver TerrainMeshBuilder).
// Todo lo que se dibuja sale de los datos del terreno: material, humedad,
// compactación y grosor suelto (ver docs/art-direction.md).

// Altura, humedad, compactación y grosor suelto. Con margen de una muestra.
uniform sampler2D surface_state : filter_nearest, repeat_disable;
// Parte visible de tierra, grava y roca. Mismo tamaño que surface_state.
uniform sampler2D surface_materials : filter_nearest, repeat_disable;
// Hierba de cada muestra, sin margen.
uniform sampler2D grass_map : filter_nearest, repeat_disable;
uniform vec3 material_colors[3] : source_color;
uniform int resolution = 129;
uniform float spacing = 0.25;
uniform vec3 grass_color : source_color = vec3(0.36, 0.41, 0.2);
uniform vec3 mud_color : source_color = vec3(0.17, 0.1, 0.06);
// Tamaño de las piedras dibujadas en la grava, en metros.
uniform float stone_size = 0.036;
// Cuadrícula de 1 m del modo observador.
uniform float grid_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 state;
varying vec3 weights;
varying vec2 ground;
varying float hollow;
varying float grass;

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

// Piedra más cercana: x, valor al azar de la piedra; y, distancia a su borde;
// zw, inclinación de su cara.
vec4 stones(vec2 p) {
	vec2 cell = floor(p);
	float nearest = 8.0;
	float second = 8.0;
	vec2 id = cell;
	for (int z = -1; z <= 1; z++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(z));
			vec2 center = c + 0.15 + 0.7 * vec2(hash(c), hash(c + 57.0));
			float d = length(p - center);
			if (d < nearest) {
				second = nearest;
				nearest = d;
				id = c;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return vec4(hash(id + 13.0), second - nearest, hash(id + 71.0) - 0.5, hash(id + 113.0) - 0.5);
}

void vertex() {
	ivec2 texel = ivec2(VERTEX_ID % resolution, VERTEX_ID / resolution) + ivec2(1);
	vec4 center = texelFetch(surface_state, texel, 0);
	float left = texelFetch(surface_state, texel - ivec2(1, 0), 0).r;
	float right = texelFetch(surface_state, texel + ivec2(1, 0), 0).r;
	float up = texelFetch(surface_state, texel - ivec2(0, 1), 0).r;
	float down = texelFetch(surface_state, texel + ivec2(0, 1), 0).r;
	VERTEX.y = center.r;
	NORMAL = normalize(vec3(left - right, 2.0 * spacing, up - down));
	state = center.gba;
	weights = texelFetch(surface_materials, texel, 0).rgb;
	grass = texelFetch(grass_map, texel - ivec2(1), 0).r;
	// Los huecos reciben menos luz del cielo: así se leen los surcos en sombra.
	hollow = ((left + right + up + down) * 0.25 - center.r) / spacing;
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float moisture = state.x;
	float firmness = state.y;
	float loose = smoothstep(0.0, 0.02, state.z);
	float mud = smoothstep(0.3, 0.62, moisture);
	// El detalle desaparece antes de ser más pequeño que un píxel.
	float footprint = max(length(dFdx(ground)), length(dFdy(ground)));
	float fine = 1.0 - smoothstep(0.25, 0.9, footprint / stone_size);
	float medium = 1.0 - smoothstep(0.02, 0.12, footprint);
	vec2 tilt = vec2(0.0);

	// Tierra y barro.
	float patches = noise(ground * 0.7) * 0.6 + noise(ground * 2.3) * 0.4;
	float clods = noise(ground * 16.0) * 0.6 + noise(ground * 37.0) * 0.4;
	vec3 dry = material_colors[0] * mix(0.88, 1.1, patches);
	dry *= mix(mix(1.05, 0.78, firmness), 1.16, loose);
	vec3 wet = mud_color * mix(0.85, 1.15, patches) * mix(1.0, 1.25, loose);
	vec3 earth = mix(dry, wet, mud);
	float rough = mix(0.08, 0.5, loose) * (1.0 - 0.5 * firmness * mud);
	earth *= mix(1.0, mix(0.75, 1.2, clods), medium * mix(0.25, 0.8, loose));
	vec2 slope = vec2(noise(ground * 16.0 + vec2(0.15, 0.0)) - noise(ground * 16.0 - vec2(0.15, 0.0)),
			noise(ground * 16.0 + vec2(0.0, 0.15)) - noise(ground * 16.0 - vec2(0.0, 0.15)));
	tilt += slope * rough * 3.0 * medium * weights.r;
	float gloss = mud * firmness * (1.0 - loose);
	float earth_roughness = mix(0.97, 0.4, smoothstep(0.2, 0.6, gloss));

	// Grava: piedras en relieve si está suelta; planas y encajadas si no.
	vec3 gravel = material_colors[1];
	if (weights.g > 0.0) {
		vec4 stone = stones(ground / stone_size);
		float relief = mix(1.0 - 0.75 * firmness, 1.0, loose);
		float gap = 1.0 - smoothstep(0.02, 0.22, stone.y);
		vec3 detail = gravel * mix(1.0, mix(0.82, 1.12, stone.x), mix(0.4, 1.0, relief));
		detail *= 1.0 - gap * mix(0.2, 0.45, relief);
		gravel = mix(gravel * 0.9, detail, fine);
		gravel *= mix(0.88, 1.0, relief) * mix(0.9, 1.06, patches);
		// De lejos, donde ya no se ven las piedras, queda un grano más grueso.
		gravel *= mix(1.0, mix(0.86, 1.1, clods), mix(0.4, 1.0, relief) * (1.0 - fine));
		tilt += stone.zw * relief * 0.45 * fine * weights.g;
	}
	gravel *= mix(1.0, 0.6, moisture);

	// Bajo las matas el suelo es verdoso; de lejos, donde ya no se dibujan, las sustituye.
	float far = smoothstep(16.0, 30.0, length(VERTEX));
	float turf = grass * mix(0.72, 0.95, far);
	earth = mix(earth, grass_color * mix(0.8, 1.15, patches) * mix(0.8, 1.1, clods), turf);

	vec3 rock = material_colors[2] * mix(0.8, 1.1, noise(ground * 4.0));
	vec3 color = earth * weights.r + gravel * weights.g + rock * weights.b;
	color *= 1.0 - clamp(hollow * 1.1, -0.12, 0.35);

	vec2 cell = ground;
	vec2 width = fwidth(cell);
	vec2 dist = abs(fract(cell - 0.5) - 0.5) / max(width, vec2(1e-5));
	float line = 1.0 - min(min(dist.x, dist.y), 1.0);
	// A lo lejos las líneas se desvanecen para no crear ruido.
	line *= 1.0 - smoothstep(0.2, 0.6, max(width.x, width.y));

	ALBEDO = color * (1.0 - line * grid_strength);
	ROUGHNESS = earth_roughness * weights.r + mix(0.9, 0.6, moisture) * weights.g + 0.85 * weights.b;
	SPECULAR = 0.4;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
}
