shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Barro sobre la carrocería: sube desde abajo en manchas según lo sucio que esté.
#include "res://resources/materials/ground_patterns.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 mud_color : source_color = vec3(0.36, 0.25, 0.165);

varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float spots = noise(place.zy * 5.0 + place.x * 2.0) * 0.6 + noise(place.xz * 13.0 + place.y * 11.0) * 0.4;
	float height = clamp((place.y + 0.4) / 1.5, 0.0, 1.0);
	float level = amount * 1.5 - height * 0.85;
	float mud = smoothstep(0.42, 0.58, level * 0.75 + spots * 0.5);
	ALBEDO = mud_color * mix(0.8, 1.15, noise(place.xz * 21.0 + place.y * 17.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	ALPHA = mud * smoothstep(0.0, 0.08, amount) * 0.96;
}
