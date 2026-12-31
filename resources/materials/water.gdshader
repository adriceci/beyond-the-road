shader_type spatial;
render_mode cull_disabled;
// Agua de los charcos. Usa la misma malla plana que el suelo, colocada a la altura del
// agua, y solo se ve donde el suelo queda por debajo. Así una rodada se llena y un relleno
// la hace desaparecer sin mover nada en la CPU.
#include "res://resources/materials/ground_patterns.gdshaderinc"

uniform sampler2D surface_state : filter_nearest, repeat_disable;
// Altura del agua y humedad obligada de cada muestra, sin margen. Con humedad 1 hay agua.
uniform sampler2D water_map : filter_nearest, repeat_disable;
uniform int resolution = 129;
uniform vec3 water_color : source_color;
// Profundidad a la que ya no se ve el fondo, en metros.
uniform float opaque_depth = 0.14;

varying float depth;
varying float inside;
varying vec2 ground;

void vertex() {
	ivec2 texel = ivec2(VERTEX_ID % resolution, VERTEX_ID / resolution);
	vec2 water = texelFetch(water_map, texel, 0).rg;
	depth = water.r - texelFetch(surface_state, texel + ivec2(1), 0).r;
	inside = step(0.999, water.g);
	VERTEX.y = water.r;
	NORMAL = vec3(0.0, 1.0, 0.0);
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (depth <= 0.0 || inside <= 0.01) {
		discard;
	}
	float footprint = max(length(dFdx(ground)), length(dFdy(ground)));
	// Ondas muy suaves, que se apagan de lejos.
	float seen = 1.0 - smoothstep(0.05, 0.25, footprint);
	vec2 ripples = noise_slope(ground * 5.0 + TIME * vec2(0.25, 0.18)).xy
			+ noise_slope(ground * 9.0 - TIME * vec2(0.2, 0.3)).xy * 0.5;
	ALBEDO = water_color * mix(1.0, 0.55, smoothstep(0.0, opaque_depth, depth));
	ALPHA = smoothstep(0.0, 0.012, depth) * inside * mix(0.6, 0.96, smoothstep(0.0, opaque_depth, depth));
	ROUGHNESS = 0.04;
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-ripples.x, 0.0, -ripples.y, 0.0)).xyz * 0.012 * seen);
}
