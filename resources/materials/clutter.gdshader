shader_type spatial;
render_mode cull_disabled;
#include "res://resources/materials/ground_patterns.gdshaderinc"

// Piedras y terrones sobre el material suelto. Cada instancia se coloca sola a partir
// de su número y de los datos del terreno, así que deformar no cuesta nada en la CPU.
// Dónde hay piedras lo decide TerrainSurfaceTexture en el cuarto canal.

uniform sampler2D surface_state : filter_nearest, repeat_disable;
uniform sampler2D surface_materials : filter_nearest, repeat_disable;
uniform vec3 material_colors[3] : source_color;
uniform int resolution = 129;
uniform float spacing = 0.25;
// Primera celda del chunk en coordenadas globales: evita que el dibujo se repita.
uniform ivec2 grid_origin;
// Diámetro mínimo y máximo, en metros. Por debajo de 4 cm la forma visible del
// suelo sigue siendo la real.
uniform vec2 size_range = vec2(0.022, 0.039);
uniform float clod_share : hint_range(0.0, 1.0) = 0.25;
uniform float fade_start = 18.0;
uniform float fade_end = 26.0;

varying flat vec3 tint;

uint mix_bits(uint v) {
	v = v * 747796405u + 2891336453u;
	uint w = ((v >> ((v >> 28u) + 4u)) ^ v) * 277803737u;
	return (w >> 22u) ^ w;
}

float draw(inout uint seed) {
	seed = mix_bits(seed);
	return float(seed >> 8u) / 16777216.0;
}

float height_at(ivec2 texel) {
	return texelFetch(surface_state, texel + ivec2(1), 0).r;
}

void vertex() {
	int cells = resolution - 1;
	int index = INSTANCE_ID % (cells * cells);
	ivec2 cell = ivec2(index % cells, index / cells);
	ivec2 world_cell = cell + grid_origin;
	uint seed = mix_bits(uint(world_cell.x + 65536)) ^ mix_bits(uint(world_cell.y + 65536) * 31u
			+ uint(INSTANCE_ID / (cells * cells)) * 7919u);
	vec2 f = vec2(draw(seed), draw(seed));
	float diameter = mix(size_range.x, size_range.y, pow(draw(seed), 2.0));
	float angle = draw(seed) * TAU;
	float shade = draw(seed);
	float lot = draw(seed);

	ivec2 nearest = cell + ivec2(round(f)) + ivec2(1);
	vec4 material = texelFetch(surface_materials, nearest, 0);
	bool gravel = material.g > 0.5;
	bool shown = material.a > 0.5 && (gravel || lot < clod_share);

	// Misma división en triángulos que la malla y la colisión.
	float h10 = height_at(cell + ivec2(1, 0));
	float h01 = height_at(cell + ivec2(0, 1));
	float height;
	if (f.x + f.y <= 1.0) {
		float h00 = height_at(cell);
		height = h00 + (h10 - h00) * f.x + (h01 - h00) * f.y;
	} else {
		float h11 = height_at(cell + ivec2(1));
		height = h11 + (h01 - h11) * (1.0 - f.x) + (h10 - h11) * (1.0 - f.y);
	}
	vec3 origin = vec3((vec2(cell) + f - float(cells) * 0.5) * spacing, height).xzy;
	float distance_to_eye = distance((MODEL_MATRIX * vec4(origin, 1.0)).xyz, CAMERA_POSITION_WORLD);
	float scale = shown ? diameter * (1.0 - smoothstep(fade_start, fade_end, distance_to_eye)) : 0.0;

	float c = cos(angle);
	float s = sin(angle);
	mat3 turn = mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
	vec3 proportions = vec3(1.0, 0.75, mix(0.65, 1.0, shade));
	VERTEX = origin + turn * (VERTEX * proportions) * scale;
	NORMAL = normalize(turn * (NORMAL / proportions));
	float moisture = texelFetch(surface_state, nearest, 0).g;
	tint = gravel ? get_stone_color(material_colors[1], draw(seed), shade) * mix(1.0, 0.6, moisture)
			: get_clod_color(shade);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.95;
}
