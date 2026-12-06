shader_type spatial;
render_mode cull_disabled;

// Tecido do guarda-sol. UV.x = gomo (0..8, a parte inteira é o índice do gomo),
// UV.y = distância do centro (0 no topo, 1 na borda, >1 no babado).
// Por cima: estampa de mar (peixes, estrelas-do-mar, bolhas, ondas na barra).
// Por baixo: o mesmo pano visto pelo avesso, mais escuro, com costuras.

uniform float panels = 8.0;

const vec3 TURQ = vec3(0.04, 0.50, 0.62);
const vec3 CREAM = vec3(0.96, 0.93, 0.84);
const vec3 NAVY = vec3(0.05, 0.16, 0.34);
const vec3 CORAL = vec3(0.98, 0.45, 0.30);
const vec3 SUN = vec3(1.0, 0.78, 0.25);
const vec3 WHITE = vec3(0.98, 0.98, 0.96);

float fish(vec2 p) {
	// p: centro do peixe na origem, nadando para +x. Retorna 1 dentro.
	float body = length(p / vec2(0.085, 0.042));
	float tail_x = -p.x - 0.07;
	float tail = step(0.0, tail_x) * step(tail_x, 0.06) * step(abs(p.y), tail_x * 0.9 + 0.006);
	return max(step(body, 1.0), tail);
}

float star(vec2 p, float size) {
	float a = atan(p.y, p.x);
	float r = length(p);
	float arm = pow(0.5 + 0.5 * cos(5.0 * a), 3.0);
	return step(r, size * (0.38 + 0.62 * arm));
}

void fragment() {
	float idx = floor(UV.x);
	float t = fract(UV.x);
	float v = UV.y;
	bool even = mod(idx, 2.0) < 0.5;
	// coordenadas locais do gomo, sem distorcer os desenhos
	vec2 p = vec2((t - 0.5) * 0.765 * max(v, 0.05), v);

	vec3 base = even ? TURQ : CREAM;
	vec3 col = base;

	if (v < 1.0) {
		// desenhos no meio do gomo
		vec2 c = p - vec2(0.0, 0.56);
		if (even) {
			float dir = mod(idx, 4.0) < 1.0 ? 1.0 : -1.0;
			vec2 fp = vec2(c.x * dir, c.y);
			float f = fish(fp - vec2(0.0, 0.03));
			col = mix(col, WHITE, f);
			float eye = step(length(fp - vec2(0.045, 0.04)), 0.010);
			col = mix(col, NAVY, eye * f);
			// um peixinho menor mais para dentro
			float f2 = fish((vec2(c.x * -dir, c.y + 0.25)) * 1.7);
			col = mix(col, SUN, f2);
			// bolhas
			for (int i = 0; i < 3; i++) {
				vec2 b = vec2(0.07 * dir + float(i) * 0.012 * dir, 0.10 + float(i) * 0.055);
				float rb = 0.012 + float(i) * 0.004;
				float d = length(c - b);
				col = mix(col, WHITE, smoothstep(0.004, 0.0, abs(d - rb)));
			}
		} else {
			float s = star(c - vec2(0.0, 0.02), 0.085);
			col = mix(col, CORAL, s);
			float dots = step(length(fract((c - vec2(0.0, 0.02)) * 45.0) - 0.5), 0.22) * s;
			col = mix(col, CORAL * 1.15 + 0.08, dots);
			// conchinha (leque) mais para dentro
			vec2 q = c + vec2(0.0, 0.26);
			float r = length(q * vec2(1.0, 1.3));
			float a = atan(q.x, q.y);
			float shell = step(r, 0.05) * step(abs(a), 1.1) * step(-0.005, q.y);
			float ridges = step(0.5, fract(a * 4.0));
			col = mix(col, mix(SUN, CORAL, ridges * 0.6), shell);
		}
		// barra de ondas perto da borda
		float wave_y = 0.86 + 0.025 * sin(t * 6.2831853 * 3.0);
		float band = smoothstep(wave_y, wave_y + 0.004, v);
		col = mix(col, NAVY, band);
		float crest = smoothstep(0.012, 0.0, abs(v - wave_y - 0.05 - 0.015 * sin(t * 6.2831853 * 3.0 + 1.5)));
		col = mix(col, WHITE, crest * band);
		// topo azul-marinho
		col = mix(NAVY, col, smoothstep(0.10, 0.11, v));
	} else {
		// babado: marinho com um friso branco em zigue-zague
		col = NAVY;
		float zz = 1.07 + 0.025 * abs(fract(t * 6.0) - 0.5) * 2.0;
		col = mix(col, WHITE, smoothstep(0.012, 0.0, abs(v - zz)));
	}

	// costuras entre os gomos e bainha
	float seam = smoothstep(0.012, 0.0, min(t, 1.0 - t) * max(v, 0.1));
	col *= 1.0 - 0.25 * seam;

	// leve estufado do pano no meio do gomo
	float bulge = 0.9 + 0.1 * sin(t * 3.1415927);

	if (FRONT_FACING) {
		ALBEDO = col * bulge;
		ROUGHNESS = 0.82;
		BACKLIGHT = col * 0.3;
	} else {
		// avesso: a estampa aparece apagada, atravessando o tecido
		vec3 back = mix(base, col, 0.35) * 0.55;
		float stitch = smoothstep(0.02, 0.0, min(t, 1.0 - t) * max(v, 0.1));
		back = mix(back, back * 0.6, stitch);
		ALBEDO = back * bulge;
		ROUGHNESS = 0.95;
		// o sol atravessa o pano e a estampa aparece em contraluz, suave
		BACKLIGHT = mix(base, col, 0.45) * 0.28 * (1.0 - 0.5 * stitch);
	}
}
