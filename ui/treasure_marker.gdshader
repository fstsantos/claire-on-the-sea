shader_type canvas_item;

// Marcador de tesouro do menu: o "X" vermelho pintado a pincel, com a trilha
// tracejada chegando nele, como nos mapas do tesouro. Tem contorno claro e
// sombra para aparecer sobre qualquer fundo, e pulsa devagar. O desenho é feito
// num quadro de 88 x 56 e esticado até o tamanho do retângulo.

const vec2 rect_size = vec2(88.0, 56.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

// x: distância até o X; y: distância até a trilha tracejada.
vec2 mark(vec2 p, float t) {
	vec2 xc = vec2(rect_size.x - 25.0, rect_size.y * 0.5);
	vec2 q = (p - xc) / (1.0 + 0.07 * sin(t * 4.0));
	// pincelada irregular, mais grossa num traço que no outro
	float w = 4.0 + 1.6 * (vnoise(p * 0.3) - 0.5);
	float x = min(seg(q, vec2(-14.0, -13.0), vec2(14.0, 14.0)) - w,
			seg(q, vec2(-13.0, 14.0), vec2(14.0, -14.0)) - w * 0.85);
	float trail = 1000.0;
	for (int k = 0; k < 3; k++) {
		float x0 = 4.0 + float(k) * 13.0;
		float y0 = rect_size.y * 0.5 + 5.0 - float(k) * 2.5;
		trail = min(trail, seg(p, vec2(x0, y0), vec2(x0 + 7.0, y0 - 1.2)) - 1.9);
	}
	return vec2(x, trail);
}

void fragment() {
	vec2 p = UV * rect_size;
	vec2 m = mark(p, TIME);
	vec2 ms = mark(p - vec2(2.0, 3.0), TIME);
	float d = min(m.x, m.y);
	vec3 ink = m.x < m.y ? vec3(0.86, 0.13, 0.08) : vec3(0.58, 0.14, 0.06);
	ink *= 0.8 + 0.35 * vnoise(p * 0.5);
	float fill = 1.0 - smoothstep(-0.7, 0.7, d);
	float line = 1.0 - smoothstep(-0.7, 0.7, d - 1.8);
	float sh = (1.0 - smoothstep(-1.0, 3.0, min(ms.x, ms.y))) * 0.5;
	vec3 col = mix(vec3(1.0, 0.92, 0.74), ink, fill);
	float out_a = line + sh * (1.0 - line);
	COLOR = vec4(col * line / max(out_a, 0.001), out_a);
}
