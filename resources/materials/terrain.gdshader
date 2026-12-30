shader_type spatial;
// Desplaza la malla plana del chunk según su estado y colorea la superficie.
// Los vértices siguen el orden de las muestras (ver TerrainMeshBuilder).

// Altura, humedad, compactación y grosor suelto. Con margen de una muestra.
uniform sampler2D surface_state : filter_nearest, repeat_disable;
uniform int resolution = 129;
uniform float spacing = 0.25;
// Parte visible de tierra, grava y roca. Mismo tamaño que surface_state.
uniform sampler2D surface_materials : filter_nearest, repeat_disable;
uniform vec3 material_colors[3] : source_color;
uniform float grid_step = 1.0;
uniform float grid_strength : hint_range(0.0, 1.0) = 0.25;

varying vec3 state;
varying vec3 weights;

void vertex() {
	ivec2 texel = ivec2(VERTEX_ID % resolution, VERTEX_ID / resolution) + ivec2(1);
	vec4 center = texelFetch(surface_state, texel, 0);
	float left = texelFetch(surface_state, texel - ivec2(1, 0), 0).r;
	float right = texelFetch(surface_state, texel + ivec2(1, 0), 0).r;
	float up = texelFetch(surface_state, texel - ivec2(0, 1), 0).r;
	float down = texelFetch(surface_state, texel + ivec2(0, 1), 0).r;
	VERTEX.y = center.r;
	NORMAL = normalize(vec3(left - right, 2.0 * spacing, up - down));
	UV = VERTEX.xz;
	state = center.gba;
	weights = texelFetch(surface_materials, texel, 0).rgb;
}

void fragment() {
	float moisture = state.x;
	float loose = smoothstep(0.0, 0.04, state.z);
	vec3 earth = material_colors[0] * mix(1.0, 0.3, moisture) * mix(1.1, 0.8, state.y);
	earth = mix(earth, earth * 1.5, loose);
	vec3 gravel = material_colors[1] * mix(1.0, 0.7, moisture);
	vec3 color = earth * weights.r + gravel * weights.g + material_colors[2] * weights.b;

	vec2 cell = UV / grid_step;
	vec2 width = fwidth(cell);
	vec2 dist = abs(fract(cell - 0.5) - 0.5) / max(width, vec2(1e-5));
	float line = 1.0 - min(min(dist.x, dist.y), 1.0);
	// A lo lejos las líneas se desvanecen para no crear ruido.
	line *= 1.0 - smoothstep(0.2, 0.6, max(width.x, width.y));

	ALBEDO = color * (1.0 - line * grid_strength);
	ROUGHNESS = mix(0.95, 0.55, moisture * (1.0 - loose) * weights.r);
}
