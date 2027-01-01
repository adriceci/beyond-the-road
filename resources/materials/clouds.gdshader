shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Nubes sobre una cúpula que va con la cámara, por detrás de todo. Son cuatro capas y cada
// clima usa las suyas: CloudView dice cuánto hay de cada una.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// Hilos altos, copos sueltos, manto y banco bajo, de 0 a 1.
uniform vec4 layers = vec4(0.0);
uniform vec2 drift = vec2(0.0);
uniform vec3 sun_side = vec3(0.0, 1.0, 0.0);
uniform vec3 lit : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.6);

varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX * 10.0, 1.0);
	// En el fondo del todo: la profundidad va de 1, cerca, a 0.
	POSITION.z = 0.0;
}

float puffs_at(vec2 at) {
	float shape = texture(noise, at * 0.11 + drift).r;
	float detail = texture(noise, at * 0.37 + drift * 1.6).r;
	return shape * 0.72 + detail * 0.28;
}

void fragment() {
	vec3 dir = normalize(way);
	float up = max(dir.y, 0.0);
	vec2 at = dir.xz / (up + 0.16);
	float over = smoothstep(0.015, 0.14, dir.y);

	// Copos: bordes definidos y vientre en sombra.
	float body = puffs_at(at);
	float edge = mix(0.74, 0.3, layers.y);
	float puff = smoothstep(edge, edge + 0.07, body) * step(0.01, layers.y);
	float toward = puffs_at(at + sun_side.xz * 0.45);
	float light = clamp(0.62 + (body - toward) * 3.2 - (body - edge) * 0.9, 0.0, 1.0);

	// Manto: cubre todo, con manchas anchas.
	float wide = texture(noise, at * 0.045 + drift * 0.6).r * 0.6 + texture(noise, at * vec2(0.16, 0.1) + drift).r * 0.4;
	float sheet = smoothstep(mix(0.7, 0.05, layers.z), mix(1.0, 0.4, layers.z), wide) * layers.z;

	// Hilos: muy estirados.
	float thread = texture(noise, at * vec2(0.035, 0.21) + drift * 0.4).r;
	thread = smoothstep(0.5, 0.85, thread) * 0.55 * layers.x;

	// Banco bajo, pegado al horizonte.
	float bank = texture(noise, vec2(atan(dir.x, dir.z) * 0.477, dir.y * 1.4) + drift * 0.8).r;
	bank = layers.w * smoothstep(0.62, 0.0, dir.y + (0.5 - bank) * 0.5);

	vec3 color = mix(lit, shade, 0.12);
	float alpha = thread * over;
	float a = sheet * over;
	color = mix(color, mix(shade, lit, 0.15 + wide * 0.45), a);
	alpha = max(alpha, a);
	a = puff * over;
	color = mix(color, mix(shade, lit, light), a);
	alpha = max(alpha, a);
	a = bank * 0.85 * smoothstep(-0.05, 0.02, dir.y);
	color = mix(color, mix(shade, lit, 0.7), a);
	alpha = max(alpha, a);
	ALBEDO = color;
	ALPHA = alpha;
}
