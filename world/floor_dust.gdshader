shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

// Pó acumulado no chão dos andares do farol (world/lighthouse_decay.gd): mais
// grosso junto da parede, onde ninguém pisa, manchado e com tufos de poeira.
// A malha é um anel de r_in até a parede; a conta usa a posição local (o eixo
// da torre é a origem).

uniform float r_in = 1.9;
uniform float r_wall = 3.0;
uniform vec3 dust_color : source_color = vec3(0.6, 0.57, 0.52);

varying vec3 lp;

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
	lp = VERTEX;
}

void fragment() {
	float r = length(lp.xz);
	float edge = smoothstep(r_in, r_wall - 0.04, r);
	float n = vnoise(lp.xz * 5.0) * 0.6 + vnoise(lp.xz * 21.0) * 0.4;
	float a = pow(edge, 1.5) * (0.3 + 0.5 * n);
	// tufos de poeira encostados na parede
	float tuft = smoothstep(0.78, 0.9, vnoise(lp.xz * 13.0 + 7.0)) * smoothstep(r_wall - 0.5, r_wall - 0.1, r);
	a = max(a, tuft * 0.75);
	ALBEDO = dust_color * (0.9 + 0.2 * n);
	ROUGHNESS = 1.0;
	ALPHA = clamp(a, 0.0, 0.7);
}
