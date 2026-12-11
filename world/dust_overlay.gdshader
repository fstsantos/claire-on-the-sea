shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

// Pó assentado: segunda passada (next_pass) dos materiais dos móveis do farol
// (lighthouse_interior.gd). Desenha por cima de tudo o que está virado para
// cima, em manchas macias com grão fino; dos lados e embaixo não fica nada.
// A malha sobe um tiquinho pela normal para não disputar a profundidade com a
// peça de baixo.

uniform vec3 dust_color : source_color = vec3(0.64, 0.61, 0.56);
uniform float amount = 0.7;

varying vec3 wn;
varying vec3 wp;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	VERTEX += NORMAL * 0.0012;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = smoothstep(0.45, 0.92, normalize(wn).y);
	vec2 q = wp.xz + wp.y * 0.37;
	float n = 0.55 * vnoise(q * 6.0) + 0.3 * vnoise(q * 19.0) + 0.15 * vnoise(q * 83.0);
	ALBEDO = dust_color * (0.9 + 0.2 * n);
	ROUGHNESS = 1.0;
	ALPHA = up * amount * smoothstep(0.18, 0.75, n);
}
