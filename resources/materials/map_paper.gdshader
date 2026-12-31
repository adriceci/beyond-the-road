shader_type canvas_item;
// Mapa de papel: el terreno solo se ve donde se ha explorado; en el resto, el papel con el
// camino a trazos. Todo se lee suavizado, para que no se noten los píxeles ni las casillas.

uniform sampler2D ground : filter_linear, repeat_disable, source_color;
uniform sampler2D paper : filter_linear, repeat_disable, source_color;
uniform sampler2D seen : filter_linear, repeat_disable;

// Muestra con una curva cúbica, en cuatro lecturas.
vec4 read_smooth(sampler2D image, vec2 uv) {
	vec2 size = vec2(textureSize(image, 0));
	vec2 at = uv * size - 0.5;
	vec2 f = fract(at);
	at -= f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 low = (at - 0.5 + w1 / g0) / size;
	vec2 high = (at + 1.5 + w3 / (w2 + w3)) / size;
	return mix(
			mix(textureLod(image, high, 0.0), textureLod(image, vec2(low.x, high.y), 0.0), g0.x),
			mix(textureLod(image, vec2(high.x, low.y), 0.0), textureLod(image, low, 0.0), g0.x), g0.y);
}

void fragment() {
	float share = smoothstep(0.3, 0.7, read_smooth(seen, UV).r);
	COLOR = vec4(mix(read_smooth(paper, UV).rgb, read_smooth(ground, UV).rgb, share), 1.0);
}
