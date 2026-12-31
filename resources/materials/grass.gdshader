shader_type spatial;
render_mode cull_disabled;
// Matas de hierba. Cada instancia se coloca sola a partir de su número y de los datos del
// terreno, como las piedras de clutter.gdshader: aplastarla no mueve nada en la CPU.

uniform sampler2D surface_state : filter_nearest, repeat_disable;
// Hierba de cada muestra, sin margen.
uniform sampler2D grass_map : filter_nearest, repeat_disable;
uniform int resolution = 129;
uniform float spacing = 0.25;
// Primera celda del chunk en coordenadas globales: evita que el dibujo se repita.
uniform ivec2 grid_origin;
// Altura mínima y máxima, en metros. Baja, para no tapar los surcos.
uniform vec2 height_range = vec2(0.1, 0.24);
uniform vec3 dark_color : source_color = vec3(0.27, 0.36, 0.17);
uniform vec3 light_color : source_color = vec3(0.5, 0.52, 0.27);
uniform vec3 grass_tint : source_color = vec3(1.0);
uniform float fade_start = 20.0;
uniform float fade_end = 30.0;

varying flat vec3 tint;
varying float tip;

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
			+ uint(INSTANCE_ID / (cells * cells)) * 104729u);
	vec2 f = vec2(draw(seed), draw(seed));
	float lot = draw(seed);
	float size = mix(height_range.x, height_range.y, draw(seed));
	float angle = draw(seed) * TAU;
	float shade = draw(seed);

	// Cuanta menos hierba queda, menos matas hay y más bajas son.
	float amount = texelFetch(grass_map, cell + ivec2(round(f)), 0).r;
	size *= lot < amount * 1.25 ? mix(0.35, 1.0, amount) : 0.0;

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
	vec3 world = (MODEL_MATRIX * vec4(origin, 1.0)).xyz;
	size *= 1.0 - smoothstep(fade_start, fade_end, distance(world, CAMERA_POSITION_WORLD));

	tip = VERTEX.y;
	vec3 blade = VERTEX;
	// Inclinación propia y un poco de viento, más en la punta. La hierba gastada se tumba.
	blade.x += tip * tip * ((shade - 0.5) * 0.5 + (1.0 - amount) * 0.7
			+ sin(TIME * 1.4 + world.x * 0.8 + world.z * 0.6) * 0.07);
	float c = cos(angle);
	float s = sin(angle);
	blade = vec3(blade.x * c + blade.z * s, blade.y, blade.z * c - blade.x * s);
	VERTEX = origin + blade * size;
	tint = mix(dark_color, light_color, shade * 0.7 + 0.3 * (1.0 - amount));
}

global uniform float weather_snow;
global uniform float weather_rain;

void fragment() {
	ALBEDO = mix(tint * grass_tint * mix(0.5, 1.15, tip) * mix(1.0, 0.85, weather_rain), vec3(0.72, 0.75, 0.79),
			smoothstep(0.1, 0.9, weather_snow) * mix(0.55, 0.95, tip));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	// Se ilumina como el suelo, para que no parpadee según el giro de cada mata.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
