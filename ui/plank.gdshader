shader_type canvas_item;

// Tábua de madeira velha dos botões do menu, desenhada aqui (fica nítida em
// qualquer tamanho de tela): veios, um nó, uma rachadura saindo da ponta, pregos
// enferrujados com o escorrido da ferrugem, manchas de água com linha de sal,
// riscos, um canto lascado, uma ponta quebrada torta e as bordas encardidas,
// com a sombra embaixo. Cada tábua tem o seu "seed".
// hot: a tábua escolhida fica mais clara, quente e com a borda dourada;
// press: escurece no clique; paint: restos de tinta verde (botão ligado).

uniform vec2 rect_size = vec2(372.0, 78.0);
uniform float margin = 6.0;
uniform float seed = 0.0;
uniform float hot = 0.0;
uniform float press = 0.0;
uniform float paint = 0.0;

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

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return s / 0.9375;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

// Distância (em pixels) até o contorno da tábua: negativa dentro.
float plank(vec2 p) {
	vec2 c = rect_size * 0.5;
	vec2 h = c - vec2(margin);
	vec2 q = abs(p - c) - h + vec2(3.0);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 3.0;
	// bordas tortas e gastas
	d += 1.6 * (vnoise(p * 0.06 + seed * 13.0) - 0.5);
	// canto lascado
	vec2 corner = vec2(hash(vec2(seed, 1.0)) > 0.5 ? rect_size.x - margin : margin,
			hash(vec2(seed, 2.0)) > 0.5 ? rect_size.y - margin : margin);
	d = max(d, -(length(p - corner) - 5.0 - 5.0 * hash(vec2(seed, 3.0)) - 2.0 * vnoise(p * 0.4)));
	// ponta quebrada torta, com farpas
	bool right = hash(vec2(seed, 4.0)) > 0.5;
	float tip = right ? rect_size.x - margin - p.x : p.x - margin;
	float cut = (p.y - margin) / (rect_size.y - 2.0 * margin);
	float jag = 7.0 * abs(fract(cut * 3.0 + seed) - 0.5) + 6.0 * cut * hash(vec2(seed, 5.0));
	return max(d, jag - tip);
}

void fragment() {
	vec2 p = UV * rect_size;
	vec2 c = rect_size * 0.5;
	float d = plank(p);
	float inside = -d;

	// madeira: de castanha a acinzentada pelo sol, veios ondulados e um nó
	vec3 base = mix(vec3(0.5, 0.32, 0.18), vec3(0.55, 0.47, 0.37), hash(vec2(seed, 9.0)) * 0.85);
	vec2 knot = vec2(mix(0.22, 0.78, hash(vec2(seed, 10.0))) * rect_size.x,
			mix(0.38, 0.62, hash(vec2(seed, 11.0))) * rect_size.y);
	vec2 kd = (p - knot) / vec2(13.0, 6.5);
	float kr = length(kd);
	float bend = 7.0 * exp(-kr * kr * 0.35) * sign(p.y - knot.y);
	float gy = p.y + bend + 7.0 * fbm(vec2(p.x * 0.005, p.y * 0.04) + seed);
	float lines = sin(gy * 0.95 + 5.0 * fbm(vec2(p.x * 0.015, p.y * 0.15) + seed * 2.0));
	float streak = fbm(vec2(p.x * 0.004, p.y * 0.08) + seed * 3.0);
	vec3 col = base * (0.75 + 0.5 * streak);
	col *= 1.0 - 0.32 * smoothstep(0.55, 1.0, lines);
	col *= 1.0 - 0.3 * smoothstep(0.2, 1.0, sin(kr * 8.0)) * (1.0 - smoothstep(2.0, 3.5, kr));
	col = mix(col, base * 0.28, 1.0 - smoothstep(0.55, 0.95, kr));

	// manchas de água com a linha de sal na borda
	float st = fbm(p * 0.025 + seed * 5.0);
	col = mix(col, col * 1.2 + vec3(0.06, 0.06, 0.05), smoothstep(0.6, 0.66, st) * 0.55);
	col = mix(col, vec3(0.72, 0.69, 0.6), (1.0 - smoothstep(0.0, 0.012, abs(st - 0.63))) * 0.35);
	// riscos
	for (int k = 0; k < 4; k++) {
		float fk = float(k);
		vec2 a = vec2(hash(vec2(seed, 20.0 + fk)), hash(vec2(seed, 30.0 + fk))) * rect_size;
		vec2 b = a + vec2(18.0 + 30.0 * hash(vec2(seed, 40.0 + fk)), 8.0 * (hash(vec2(seed, 50.0 + fk)) - 0.5));
		col = mix(col, col * 1.35 + vec3(0.04), (1.0 - smoothstep(0.3, 0.9, seg(p, a, b))) * 0.5);
	}
	// rachadura ao longo do veio, saindo de uma ponta
	float from_end = hash(vec2(seed, 12.0)) > 0.5 ? rect_size.x - margin - p.x : p.x - margin;
	float clen = mix(0.22, 0.45, hash(vec2(seed, 13.0))) * rect_size.x;
	float cy = mix(0.3, 0.7, hash(vec2(seed, 14.0))) * rect_size.y + 2.5 * sin(p.x * 0.07 + seed)
			+ 1.5 * (vnoise(vec2(p.x * 0.3, seed)) - 0.5);
	if (from_end < clen) {
		float cw = 1.6 * (1.0 - from_end / clen);
		float cd = abs(p.y - cy);
		col = mix(col, col * 1.25, (1.0 - smoothstep(cw, cw + 1.5, cd)) * 0.6);
		col = mix(col, vec3(0.08, 0.05, 0.03), 1.0 - smoothstep(cw * 0.5, cw + 0.01, cd));
	}
	// encardido nas bordas; chanfro com luz em cima e sombra embaixo
	col *= mix(0.55, 1.0, smoothstep(0.0, 11.0, inside));
	float bevel = 1.0 - smoothstep(0.0, 3.5, inside);
	col *= 1.0 + bevel * (p.y < c.y ? 0.28 : -0.4);

	// restos de tinta verde (botão ligado)
	float flake = smoothstep(0.58, 0.62, fbm(p * 0.07 + seed * 7.0));
	vec3 green = vec3(0.24, 0.5, 0.36) * (0.85 + 0.3 * streak);
	col = mix(col, green, paint * (1.0 - flake) * 0.85 * smoothstep(2.0, 6.0, inside));

	// pregos enferrujados, com o escorrido da ferrugem
	for (int k = 0; k < 2; k++) {
		vec2 n = vec2(k == 0 ? margin + 15.0 : rect_size.x - margin - 15.0, c.y + (k == 0 ? -2.0 : 2.0));
		vec2 dn = p - n;
		float drip = (1.0 - smoothstep(1.5, 3.5, abs(dn.x + 0.08 * dn.y))) * step(0.0, dn.y) * (1.0 - smoothstep(0.0, 18.0, dn.y));
		col = mix(col, vec3(0.45, 0.2, 0.07), drip * 0.6);
		float r = length(dn);
		col = mix(col, vec3(0.42, 0.2, 0.08), (1.0 - smoothstep(5.0, 8.0, r)) * 0.55);
		vec3 iron = mix(vec3(0.55, 0.52, 0.48), vec3(0.2, 0.19, 0.18), smoothstep(-2.0, 2.5, dn.x + dn.y));
		iron *= 1.0 - 0.3 * vnoise(p * 0.8);
		col = mix(col, iron, 1.0 - smoothstep(4.0, 5.0, r));
	}

	// estado: a escolhida acende, o clique escurece
	col *= mix(0.82, 1.12, hot);
	col *= mix(vec3(1.0), vec3(1.06, 1.0, 0.88), hot);
	col *= 1.0 - 0.3 * press;
	float rim = (1.0 - smoothstep(0.0, 2.5, abs(d + 1.2))) * hot;
	col = mix(col, vec3(1.0, 0.84, 0.42), rim * 0.75);

	float a = 1.0 - smoothstep(-0.8, 0.8, d);
	float sh = (1.0 - smoothstep(-2.0, 5.0, plank(p - vec2(3.0, 4.0)))) * 0.45;
	float out_a = a + sh * (1.0 - a);
	COLOR = vec4(col * a / max(out_a, 0.001), out_a);
}
