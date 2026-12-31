shader_type spatial;
// Árboles y rocas. El color viene en los vértices, ya lineal, con una
// variación por ejemplar.

// Distancia de la cámara a lo que se mira: las ramas que quedan en medio se despejan.
uniform float clear_distance = 0.0;
// De 0 a 1, un tono fijo para lo que se mueve. Negativo: depende del sitio.
uniform float fixed_shade = -1.0;

varying flat vec3 tint;

void vertex() {
	vec2 place = MODEL_MATRIX[3].xz;
	float shade = fract(sin(dot(place, vec2(12.99, 78.23))) * 437.5);
	if (fixed_shade >= 0.0) {
		shade = fixed_shade;
	}
	tint = COLOR.rgb * mix(0.85, 1.2, shade);
}

global uniform float weather_snow;
global uniform float weather_rain;

void fragment() {
	if (!IN_SHADOW_PASS && clear_distance > 0.0) {
		float depth = -VERTEX.z;
		float off_center = length(VERTEX.xy) / max(depth, 0.01);
		float hidden = (1.0 - smoothstep(clear_distance * 0.75, clear_distance, depth))
				* (1.0 - smoothstep(0.3, 0.55, off_center));
		// Trama de puntos: no necesita ordenar transparencias.
		float dither = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
		if (dither < hidden * 0.88) {
			discard;
		}
	}
	// La nieve se queda en lo que mira hacia arriba.
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = mix(tint * mix(1.0, 0.82, weather_rain), vec3(0.76, 0.79, 0.83), smoothstep(0.3, 0.6, up.y) * smoothstep(0.1, 0.6, weather_snow));
	ROUGHNESS = mix(0.95, 0.6, weather_rain);
	SPECULAR = 0.2;
}
