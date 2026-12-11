shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

// Areia que o vento trouxe pela porta do farol (world/lighthouse_decay.gd):
// línguas de areia saindo da soleira para dentro, cada uma de um comprimento,
// falhadas nas pontas, com marolas de vento atravessadas. A conta usa a posição
// local (eixo da torre na origem; a porta fica em 270°, no -Z).

uniform vec2 door = vec2(0.0, -3.0);
uniform float half_w = 0.5;            // meia largura do vão da porta
uniform vec3 sand_color : source_color = vec3(0.84, 0.77, 0.62);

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
	vec2 inward = normalize(-door);
	vec2 d = lp.xz - door;
	float along = dot(d, inward);
	float across = dot(d, vec2(-inward.y, inward.x));
	// cada língua chega até um ponto; abre um pouco depois de passar a porta
	float reach = 0.45 + 1.0 * vnoise(vec2(across * 3.2, 4.1)) + 0.3 * vnoise(vec2(across * 9.0, 8.3));
	float width = half_w + max(along, 0.0) * 0.35;
	float shape = (1.0 - smoothstep(reach * 0.35, reach, along)) * (1.0 - smoothstep(width - 0.15, width, abs(across)));
	shape *= smoothstep(-0.75, -0.5, along);
	float n = 0.6 * vnoise(lp.xz * 8.0) + 0.4 * vnoise(lp.xz * 29.0);
	// fina e falhada nas beiradas, com grãos soltos em volta
	float a = 0.9 * smoothstep(0.12, 0.7, shape * 0.8 + (n - 0.5) * 0.5);
	float grains = step(0.78, vnoise(lp.xz * 160.0)) * smoothstep(0.0, 0.35, shape);
	a = max(a, grains * 0.55);
	float rip = 0.5 + 0.5 * sin(along * 75.0 + 7.0 * vnoise(lp.xz * 3.0));
	ALBEDO = sand_color * (0.86 + 0.14 * rip) * (0.9 + 0.18 * n);
	ROUGHNESS = 1.0;
	ALPHA = clamp(a, 0.0, 0.96);
}
