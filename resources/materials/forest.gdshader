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
	ALBEDO = tint;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
