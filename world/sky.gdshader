shader_type sky;

// Céu com atmosfera, sol com halo e duas camadas de nuvens procedurais
// (cúmulos iluminados pelo sol + cirros altos), que se movem com o vento.
// Acompanha a altura do sol (world.set_sun): de dia azul, no pôr do sol
// laranja perto do horizonte, e de noite escuro com estrelas e lua.

uniform vec3 top_color : source_color = vec3(0.1, 0.25, 0.52);
uniform vec3 horizon_color : source_color = vec3(0.7, 0.76, 0.78);
uniform vec3 ground_color : source_color = vec3(0.2, 0.26, 0.28);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.8, 0.55);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.96, 0.9);
uniform vec3 cloud_shade : source_color = vec3(0.36, 0.39, 0.44);
uniform vec3 night_top : source_color = vec3(0.004, 0.009, 0.028);
uniform vec3 night_horizon : source_color = vec3(0.025, 0.04, 0.07);
uniform vec3 dusk_color : source_color = vec3(1.0, 0.42, 0.16);
uniform vec3 moon_color : source_color = vec3(0.86, 0.89, 0.95);
uniform sampler2D noise_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_b : repeat_enable, filter_linear_mipmap;
uniform float coverage = 0.5;
uniform float cloud_speed = 0.006;
// Direções (para onde olhar para ver o sol e a lua), vindas do world.gd.
uniform vec3 sun_dir = vec3(-0.79, 0.45, -0.42);
uniform vec3 moon_dir = vec3(0.7, 0.57, 0.37);

float density(vec2 uv, float t) {
	float n = texture(noise_a, uv * 0.6 + t * vec2(1.0, 0.3)).r * 0.52;
	n += texture(noise_b, uv * 1.7 + t * vec2(1.6, 0.7)).r * 0.3;
	n += texture(noise_a, uv * 4.3 - t * vec2(0.8, 2.0)).r * 0.12;
	n += texture(noise_b, uv * 9.1 + t * vec2(2.0, -1.0)).r * 0.06;
	return n;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453);
}

// Estrelas: uma por célula de uma grade na esfera, com brilho e cintilar diferentes.
float stars(vec3 dir) {
	vec3 p = dir * 140.0;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h < 0.982) {
		return 0.0;
	}
	vec3 center = cell + 0.5 + (vec3(hash(cell + 1.7), hash(cell + 3.1), hash(cell + 5.3)) - 0.5) * 0.6;
	float d = length(p - center);
	float twinkle = 0.7 + 0.3 * sin(TIME * (1.5 + h * 40.0) + h * 100.0);
	return (1.0 - smoothstep(0.08, 0.3, d)) * (0.3 + 0.7 * (h - 0.982) / 0.018) * twinkle;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 sun = normalize(sun_dir);
	vec3 moon = normalize(moon_dir);
	float sd = max(dot(dir, sun), 0.0);

	// 1 de dia, 0 de noite; o pôr do sol fica no meio, com o sol perto do horizonte.
	float day = smoothstep(-0.18, 0.25, sun.y);
	float dusk = smoothstep(-0.16, -0.02, sun.y) * (1.0 - smoothstep(0.03, 0.32, sun.y));
	vec2 flat_dir = normalize(dir.xz + vec2(0.00001));
	vec2 flat_sun = normalize(sun.xz + vec2(0.00001));
	float toward_sun = max(dot(flat_dir, flat_sun), 0.0);
	vec3 tint = mix(sun_tint, dusk_color, dusk);

	// Atmosfera: azul no alto, bruma clara no horizonte, mais quente perto do sol.
	float t = pow(1.0 - max(h, 0.0), 3.5);
	vec3 horizon = mix(night_horizon, horizon_color, day);
	vec3 col = mix(mix(night_top, top_color, day * day), horizon, t);
	// Faixa do poente: laranja no horizonte, bem mais forte do lado do sol.
	float glow = dusk * pow(1.0 - max(h, 0.0), 6.0) * (0.2 + 0.8 * pow(toward_sun, 2.5));
	col = mix(col, dusk_color * (0.5 + 0.7 * day), clamp(glow * 0.9, 0.0, 1.0));
	horizon = mix(horizon, dusk_color * (0.5 + 0.7 * day), glow * 0.7);
	float sun_up = smoothstep(-0.12, 0.0, sun.y);
	col = mix(col, tint, pow(sd, 5.0) * 0.35 * (0.4 + 0.6 * t) * sun_up);
	col += tint * pow(sd, 90.0) * 0.6 * sun_up;

	if (h > -0.02) {
		float hh = max(h, 0.0);
		float ang = acos(clamp(dot(dir, sun), -1.0, 1.0));
		col += mix(vec3(1.0, 0.93, 0.8), vec3(1.0, 0.6, 0.3), dusk) * 9.0 * (1.0 - smoothstep(0.017, 0.024, ang));

		// Noite: estrelas e lua (as nuvens passam na frente).
		float dark = 1.0 - smoothstep(0.05, 0.45, day);
		col += vec3(0.9, 0.93, 1.0) * stars(dir) * dark * 2.5 * smoothstep(0.0, 0.12, hh);
		float md = acos(clamp(dot(dir, moon), -1.0, 1.0));
		float moon_vis = (1.0 - 0.8 * day) * smoothstep(-0.02, 0.04, moon.y);
		col += moon_color * 3.0 * (1.0 - smoothstep(0.02, 0.026, md)) * moon_vis;
		col += moon_color * 0.08 * pow(max(dot(dir, moon), 0.0), 60.0) * moon_vis * dark;

		vec2 uv = dir.xz / (hh + 0.11) * 0.42;
		float tt = TIME * cloud_speed;
		float fade = smoothstep(0.0, 0.16, hh);

		// Nuvens: brancas de dia, rosadas no poente, cinza-azuladas de noite (luz da lua).
		vec3 lit_col = mix(vec3(0.035, 0.04, 0.06), cloud_lit, day);
		lit_col = mix(lit_col, vec3(1.0, 0.58, 0.42) * (0.5 + 0.6 * day), dusk * 0.8);
		vec3 shade_col = cloud_shade * mix(0.05, 1.0, day);
		shade_col = mix(shade_col, vec3(0.42, 0.3, 0.36) * (0.4 + 0.6 * day), dusk * 0.6);

		// Cirros: faixas finas e esticadas bem no alto.
		float ci = texture(noise_b, uv * vec2(0.25, 0.9) + tt * 0.4).r;
		ci *= texture(noise_a, uv * vec2(1.1, 3.0) - tt * 0.3).r * 1.8;
		col = mix(col, lit_col, smoothstep(0.3, 0.6, ci) * 0.4 * fade);

		// Cúmulos: a densidade na direção do sol decide o lado claro e o lado escuro.
		float d = density(uv, tt);
		float c = smoothstep(coverage, coverage + 0.1, d);
		vec2 sdir = normalize(sun.xz + vec2(0.0001));
		float d2 = density(uv + sdir * 0.09, tt);
		float lit = clamp(0.6 + (d - d2) * 7.0, 0.0, 1.0);
		vec3 cc = mix(shade_col, lit_col * (0.9 + 0.5 * pow(sd, 3.0)), lit);
		cc = mix(cc, shade_col * 0.75, smoothstep(coverage + 0.1, coverage + 0.3, d) * 0.6);
		cc += tint * pow(sd, 14.0) * (1.0 - c) * 1.2 * sun_up;
		cc = mix(horizon, cc, 0.25 + 0.75 * fade);
		col = mix(col, cc, c * smoothstep(0.0, 0.07, hh));
	}
	if (h < 0.0) {
		col = mix(col, ground_color * mix(0.08, 1.0, day), clamp(-h * 5.0, 0.0, 1.0));
	}
	COLOR = col;
}
