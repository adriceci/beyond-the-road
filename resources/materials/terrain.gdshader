shader_type spatial;
// Desplaza la malla plana del chunk según su estado y colorea la superficie.
// Los vértices siguen el orden de las muestras (ver TerrainMeshBuilder).
// Todo lo que se dibuja sale de los datos del terreno: material, humedad,
// compactación y grosor suelto (ver docs/art-direction.md).
#include "res://resources/materials/ground_patterns.gdshaderinc"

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
uniform vec3 grass_tint : source_color = vec3(1.0);
// Parte visible de nieve, arena y asfalto, si el chunk tiene.
uniform sampler2D extra_materials : filter_nearest, repeat_disable, hint_default_black;
uniform bool has_extra = false;
// Cuadrícula de 1 m del modo observador.
uniform float grid_strength : hint_range(0.0, 1.0) = 0.0;
// El tiempo (ver GroundWeather y WeatherView).
global uniform float weather_wetness;
global uniform float weather_frost;
global uniform float weather_snow;
global uniform float weather_rain;

varying vec3 state;
varying vec3 weights;
varying vec3 extra;
varying vec2 ground;
varying float hollow;
varying float grass;

struct Ground {
	vec3 color;
	vec2 tilt;
	float roughness;
};

// Cuánto se ve un dibujo de ese tamaño, en metros: desaparece antes de ser más pequeño
// que un píxel.
float get_detail(float size, float footprint) {
	return 1.0 - smoothstep(0.3, 1.0, footprint / size);
}

// Tierra removida: terrones redondeados. xy, inclinación; z, claridad.
vec3 get_clods(vec2 p, float footprint, float size) {
	Piece clod = find_piece(p / size + (noise(p * 9.0) - 0.5) * 0.5);
	float seen = get_detail(size, footprint);
	float gap = 1.0 - smoothstep(0.0, 0.3, clod.edge);
	return vec3(clod.offset * 0.9 * seen,
			mix(1.0, mix(0.78, 1.22, clod.id) * (1.0 - 0.45 * gap), seen));
}

Ground get_earth(vec2 p, float footprint, float firmness, float loose) {
	Ground result;
	result.roughness = 0.95;
	// Manchas de varios metros, de contorno irregular: se ven también de lejos.
	vec2 bend = vec2(noise(p * 0.55), noise(p * 0.55 + 31.0)) * 2.4;
	float broad = noise(p * 0.16 + bend * 0.35);
	float middle = noise(p * 0.8 + bend);
	vec3 bumps = noise_slope(p * 3.1) * get_detail(0.3, footprint);
	vec3 grit = noise_slope(p * 24.0) * get_detail(0.04, footprint);
	float packed = firmness * (1.0 - loose);
	result.tilt = -bumps.xy * 0.13 - grit.xy * 0.07;

	// Vetas: tres ocres con el borde marcado.
	float value = broad * 0.5 + middle * 0.35 + 0.075 + (noise(p * 5.0) - 0.5) * 0.3
			+ (noise(p * 17.0) - 0.5) * 0.12 * get_detail(0.06, footprint);
	vec3 color = tone(0.43, 0.30, 0.20);
	color = mix(color, tone(0.51, 0.37, 0.24), smoothstep(0.35, 0.44, value));
	color = mix(color, tone(0.60, 0.46, 0.32), smoothstep(0.52, 0.62, value));
	vec3 clods = get_clods(p, footprint, 0.075);
	color *= mix(mix(1.0, 0.82, packed), clods.z * 1.12, loose);
	result.color = color * mix(0.93, 1.07, grit.z);
	result.tilt += clods.xy * loose;
	return result;
}

// Barro empapado: más oscuro y brillante en lo bajo y en las rodadas. El agua de los
// charcos no se pinta aquí: la dibuja water.gdshader donde la hay de verdad.
Ground get_mud(vec2 p, float footprint, float moisture, float firmness, float loose,
		float depth) {
	Ground result;
	vec2 bend = vec2(noise(p * 0.9), noise(p * 0.9 + 23.0)) - 0.5;
	float broad = noise(p * 0.45 + bend);
	vec3 lumps = noise_slope(p * 5.0 + bend * 3.0) * get_detail(0.2, footprint);
	vec3 grit = noise_slope(p * 19.0) * get_detail(0.05, footprint);
	float smoothed = firmness * (1.0 - loose);
	float level = broad * 0.62 + lumps.z * 0.16 + noise(p * 1.7) * 0.22;
	float wetness = (moisture - 0.7) * 0.7 + clamp(depth * 0.9, -0.15, 0.3) - loose * 0.22;
	float soaked = smoothstep(-0.16, 0.06, 0.41 + wetness - level);
	// Cuanto más mojado, más oscuro: junto al agua se ve siempre el anillo húmedo.
	soaked = max(soaked, smoothstep(0.64, 0.86, moisture) * mix(0.7, 1.0, broad));
	vec3 color = mix(tone(0.42, 0.30, 0.21), tone(0.27, 0.185, 0.125), soaked);
	result.color = color * mix(0.85, 1.15, grit.z) * mix(1.0, 1.15, loose);
	result.tilt = -(lumps.xy * 0.2 + grit.xy * 0.12) * (1.0 - 0.5 * smoothed) * (1.0 - 0.4 * soaked);
	result.roughness = mix(0.88, 0.6, soaked);
	return result;
}

Ground get_gravel(vec3 base, vec2 p, float footprint, float firmness, float loose) {
	Ground result;
	result.roughness = 0.9;
	float relief = mix(1.0 - 0.75 * firmness, 1.0, loose);
	vec2 bend = vec2(noise(p * 0.8), noise(p * 0.8 + 47.0)) * 1.6;
	float broad = noise(p * 0.35 + bend * 0.5);
	float middle = noise(p * 1.9 + bend);
	float patches = broad * 0.5 + middle * 0.5;
	// Grano que sigue viéndose cuando ya no se distinguen las piedras.
	float coarse = mix(1.0, mix(0.8, 1.2, noise(p * 7.0)), get_detail(0.14, footprint));

	// Mezcla de tamaños: piedras grandes sueltas entre otras pequeñas.
	Piece small = find_piece(p / 0.036);
	Piece large = find_piece(p / 0.12 + 5.0);
	float fine = get_detail(0.036, footprint);
	float seen = get_detail(0.09, footprint);
	float gap = 1.0 - smoothstep(0.02, 0.24, small.edge);
	vec3 near = get_stone_color(base, small.id, fract(small.id * 9.7)) * (1.0 - gap * mix(0.3, 0.6, relief));
	vec3 color = mix(base * 0.8, near, fine);
	result.tilt = small.offset * mix(0.25, 1.0, relief) * fine;
	// Hay más piedras grandes en unas zonas que en otras.
	float share = mix(0.88, 0.45, smoothstep(0.35, 0.65, patches));
	float radius = 0.28 + 0.2 * fract(large.id * 5.1);
	float outline = length(large.offset) + (0.3 - min(large.edge, 0.3)) * 0.4;
	float stone = step(share, large.id) * seen;
	float inside = (1.0 - smoothstep(radius - 0.05, radius, outline)) * stone;
	float shadow = (1.0 - smoothstep(radius, radius + 0.12, outline)) * stone;
	color *= 1.0 - 0.45 * shadow * relief;
	color = mix(color, base * mix(0.75, 1.45, fract(large.id * 11.3)), inside);
	result.tilt = mix(result.tilt, large.offset * mix(0.4, 1.5, relief), inside);
	result.color = color * mix(0.66, 1.2, smoothstep(0.25, 0.75, patches));
	result.color *= mix(coarse, 1.0, get_detail(0.04, footprint) * 0.7) * mix(0.9, 1.0, relief);
	return result;
}

// Nieve: ondulada por el viento donde está virgen; gris y prieta en las rodadas.
Ground get_snow(vec2 p, float footprint, float firmness, float loose) {
	Ground result;
	vec2 bend = vec2(noise(p * 0.4), noise(p * 0.4 + 19.0)) * 2.0;
	float broad = noise(p * 0.22 + bend * 0.4);
	vec3 waves = noise_slope(vec2(p.x * 0.8 + bend.x * 0.4, p.y * 2.2)) * get_detail(0.5, footprint);
	vec3 grit = noise_slope(p * 21.0) * get_detail(0.05, footprint);
	float packed = smoothstep(0.35, 0.8, firmness) * (1.0 - loose);
	vec3 clods = get_clods(p, footprint, 0.09);
	vec3 color = mix(tone(0.80, 0.85, 0.92), tone(0.92, 0.94, 0.97), broad * 0.6 + waves.z * 0.4);
	color = mix(color, tone(0.66, 0.71, 0.78) * mix(0.92, 1.06, grit.z), packed * 0.75);
	color *= mix(1.0, clamp(clods.z, 0.85, 1.05), loose * 0.7);
	result.color = color;
	result.tilt = -waves.xy * 0.10 * (1.0 - packed) - grit.xy * mix(0.04, 0.09, packed) + clods.xy * loose * 0.6;
	result.roughness = mix(0.82, 0.55, packed);
	return result;
}

// Arena: rizos del viento donde está suelta o sin pisar.
Ground get_sand(vec2 p, float footprint, float moisture, float firmness, float loose) {
	Ground result;
	vec2 bend = vec2(noise(p * 0.5), noise(p * 0.5 + 41.0)) * 1.8;
	float broad = noise(p * 0.3 + bend * 0.5);
	float seen = get_detail(0.16, footprint) * (1.0 - smoothstep(0.6, 0.85, firmness) * (1.0 - loose));
	float phase = dot(p, vec2(7.0, 20.0)) + noise(p * 1.4) * 7.0;
	vec3 grit = noise_slope(p * 34.0) * get_detail(0.03, footprint);
	vec3 color = mix(tone(0.72, 0.60, 0.42), tone(0.86, 0.75, 0.55), broad * 0.7 + 0.15 + 0.15 * sin(phase) * seen);
	result.color = color * mix(0.9, 1.1, grit.z) * mix(1.0, 0.55, smoothstep(0.2, 0.8, moisture));
	result.tilt = vec2(0.33, 0.94) * cos(phase) * -0.16 * seen - grit.xy * 0.06;
	result.roughness = mix(0.95, 0.6, smoothstep(0.4, 0.9, moisture));
	return result;
}

// Asfalto viejo: árido fino, parches y grietas. Levantado se ve en trozos.
Ground get_asphalt(vec2 p, float footprint, float moisture, float loose) {
	Ground result;
	float broad = noise(p * 0.35 + 7.0);
	vec3 grit = noise_slope(p * 46.0) * get_detail(0.025, footprint);
	Piece slab = find_piece(p * 0.75 + (vec2(noise(p * 2.3), noise(p * 2.3 + 9.0)) - 0.5) * 0.5);
	float crack = (1.0 - smoothstep(0.012, 0.04, slab.edge)) * step(0.3, noise(p * 0.5 + 60.0)) * get_detail(0.06, footprint);
	vec3 clods = get_clods(p, footprint, 0.11);
	vec3 color = mix(tone(0.25, 0.26, 0.28), tone(0.37, 0.37, 0.38), broad * 0.7 + slab.id * 0.3);
	color *= mix(0.8, 1.2, grit.z) * mix(1.0, 0.4, crack);
	result.color = color * mix(1.0, clods.z, loose) * mix(1.0, 0.7, moisture);
	result.tilt = -grit.xy * 0.08 + clods.xy * loose;
	result.roughness = mix(0.9, 0.45, moisture);
	return result;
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
	extra = has_extra ? texelFetch(extra_materials, texel, 0).rgb : vec3(0.0);
	grass = texelFetch(grass_map, texel - ivec2(1), 0).r;
	// Los huecos reciben menos luz del cielo: así se leen los surcos en sombra.
	hollow = ((left + right + up + down) * 0.25 - center.r) / spacing;
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float moisture = weather_wetness > 0.0 ? mix(state.x, 1.0, weather_wetness * 0.6)
			: state.x * (1.0 + weather_wetness * 0.5);
	float firmness = state.y;
	float loose = smoothstep(0.0, 0.02, state.z);
	float mud = smoothstep(0.3, 0.62, moisture);
	// El detalle desaparece antes de ser más pequeño que un píxel.
	float footprint = max(length(dFdx(ground)), length(dFdy(ground)));
	vec2 tilt = vec2(0.0);

	// Tierra y barro.
	float patches = noise(ground * 0.7) * 0.6 + noise(ground * 2.3) * 0.4;
	float clods = noise(ground * 16.0) * 0.6 + noise(ground * 37.0) * 0.4;
	Ground dry = Ground(vec3(0.0), vec2(0.0), 0.95);
	Ground wet = dry;
	if (weights.r > 0.0) {
		if (mud < 1.0) {
			dry = get_earth(ground, footprint, firmness, loose);
		}
		if (mud > 0.0) {
			wet = get_mud(ground, footprint, moisture, firmness, loose, hollow);
		}
	}
	vec3 earth = mix(dry.color, wet.color, mud);
	float earth_roughness = mix(dry.roughness, wet.roughness, mud);

	// Grava: piedras en relieve si está suelta; planas y encajadas si no.
	vec3 gravel = material_colors[1];
	if (weights.g > 0.0) {
		Ground stones = get_gravel(material_colors[1], ground, footprint, firmness, loose);
		gravel = stones.color;
		tilt += stones.tilt * weights.g;
	}
	gravel *= mix(1.0, 0.6, moisture);

	// Bajo las matas el suelo es verdoso; de lejos, donde ya no se dibujan, las sustituye.
	float far = smoothstep(16.0, 30.0, length(VERTEX));
	float turf = grass * mix(0.72, 0.95, far);
	tilt += mix(dry.tilt * (1.0 - turf), wet.tilt, mud) * weights.r;
	earth = mix(earth, grass_color * grass_tint * mix(0.8, 1.15, patches) * mix(0.8, 1.1, clods), turf);

	vec3 rock = material_colors[2] * mix(0.8, 1.1, noise(ground * 4.0));
	vec3 color = earth * weights.r + gravel * weights.g + rock * weights.b;
	float extra_roughness = 0.0;
	if (extra.r > 0.0) {
		Ground snow = get_snow(ground, footprint, firmness, loose);
		color += snow.color * extra.r;
		tilt += snow.tilt * extra.r;
		extra_roughness += snow.roughness * extra.r;
	}
	if (extra.g > 0.0) {
		Ground sand = get_sand(ground, footprint, moisture, firmness, loose);
		color += sand.color * extra.g;
		tilt += sand.tilt * extra.g;
		extra_roughness += sand.roughness * extra.g;
	}
	if (extra.b > 0.0) {
		Ground asphalt = get_asphalt(ground, footprint, moisture, loose);
		color += asphalt.color * extra.b;
		tilt += asphalt.tilt * extra.b;
		extra_roughness += asphalt.roughness * extra.b;
	}
	color *= 1.0 - clamp(hollow * 1.1, -0.12, 0.35);

	vec2 cell = ground;
	vec2 width = fwidth(cell);
	vec2 dist = abs(fract(cell - 0.5) - 0.5) / max(width, vec2(1e-5));
	float line = 1.0 - min(min(dist.x, dist.y), 1.0);
	// A lo lejos las líneas se desvanecen para no crear ruido.
	line *= 1.0 - smoothstep(0.2, 0.6, max(width.x, width.y));

	// La lluvia oscurece y abrillanta; la helada blanquea lo mojado y la nieve lo tapa a manchas,
	// menos donde hay rodadas.
	color *= mix(1.0, 0.8, weather_rain * (1.0 - mud));
	float rime = weather_frost * smoothstep(0.35, 0.8, moisture) * mix(0.25, 0.6, noise(ground * 9.0));
	color = mix(color, vec3(0.72, 0.78, 0.84), rime);
	float drift = noise(ground * 0.9) * 0.55 + noise(ground * 6.0) * 0.2 + 0.25;
	float white = smoothstep(0.0, 0.25, weather_snow * 1.35 - drift + hollow * 0.4)
			* mix(1.0, 0.55, firmness * (1.0 - turf) * step(0.62, state.x));
	color = mix(color, vec3(0.72, 0.75, 0.79) * mix(0.94, 1.03, noise(ground * 14.0)), white);
	tilt *= 1.0 - 0.8 * white;

	ALBEDO = color * (1.0 - line * grid_strength);
	ROUGHNESS = earth_roughness * weights.r + mix(0.9, 0.6, moisture) * weights.g + 0.85 * weights.b
			+ extra_roughness;
	ROUGHNESS = mix(ROUGHNESS * mix(1.0, 0.6, weather_rain), 0.8, white);
	SPECULAR = 0.4;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
}
