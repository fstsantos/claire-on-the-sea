shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Bandeira pirata velha do Capitão Barba-Ruiva, desenhada inteira aqui (sem
// imagem, então fica nítida mesmo de perto). Pano preto desbotado pelo sol, com
// trama, manchas de água, mofo, bainhas costuradas, ilhoses de latão, um remendo,
// furos de bala chamuscados, um rasgo de sabre, um canto queimado, a barra de
// baixo desfiada e a ponta solta rasgada em tiras. A caveira e os ossos são de
// tinta branca amarelada, rachada e descascando.
// UV (0,0) fica em cima à esquerda, junto da verga; o vermelho da cor do vértice
// escurece o fundo das dobras do pano.

uniform float aspect = 1.5;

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

float seg_t(vec2 p, vec2 a, vec2 b, out float t) {
	vec2 ab = b - a;
	t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

float seg(vec2 p, vec2 a, vec2 b) {
	float t;
	return seg_t(p, a, b, t);
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

float ellipse(vec2 p, vec2 c, vec2 r, float a) {
	vec2 d = rot(p - c, a);
	return (length(d / r) - 1.0) * min(r.x, r.y);
}

float rbox(vec2 p, vec2 h, float r) {
	vec2 d = abs(p) - h + vec2(r);
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
}

// Osso: a haste com dois nós arredondados em cada ponta.
float bone(vec2 p, vec2 a, vec2 b) {
	vec2 dir = normalize(b - a);
	vec2 side = vec2(-dir.y, dir.x);
	float d = seg(p, a, b) - 0.022;
	vec2 e0 = a - dir * 0.012;
	vec2 e1 = b + dir * 0.012;
	d = smin(d, length(p - e0 - side * 0.025) - 0.029, 0.012);
	d = smin(d, length(p - e0 + side * 0.025) - 0.029, 0.012);
	d = smin(d, length(p - e1 - side * 0.025) - 0.029, 0.012);
	d = smin(d, length(p - e1 + side * 0.025) - 0.029, 0.012);
	return d;
}

// Contorno da caveira: crânio, maçãs do rosto e queixo.
float skull_shape(vec2 p) {
	float d = length((p - vec2(0.72, 0.35)) / vec2(1.0, 1.06)) - 0.165;
	d = smin(d, rbox(p - vec2(0.72, 0.535), vec2(0.092, 0.07), 0.035), 0.05);
	d = smin(d, length(p - vec2(0.605, 0.455)) - 0.04, 0.03);
	d = smin(d, length(p - vec2(0.835, 0.455)) - 0.04, 0.03);
	return d;
}

// O que fica sem tinta dentro da caveira: olhos, nariz, dentes e uma rachadura.
float skull_holes(vec2 p) {
	float h = min(ellipse(p, vec2(0.66, 0.415), vec2(0.053, 0.043), -0.28),
			ellipse(p, vec2(0.78, 0.415), vec2(0.053, 0.043), 0.28));
	h = min(h, min(ellipse(p, vec2(0.709, 0.493), vec2(0.011, 0.025), 0.35),
			ellipse(p, vec2(0.731, 0.493), vec2(0.011, 0.025), -0.35)));
	float row = max(abs(p.y - 0.567) - 0.0035, abs(p.x - 0.72) - 0.072);
	float gaps = abs(fract((p.x - 0.72) / 0.026 + 0.5) - 0.5) * 0.026 - 0.0022;
	gaps = max(gaps, max(abs(p.y - 0.571) - 0.028, abs(p.x - 0.72) - 0.072));
	h = min(h, min(row, gaps));
	float crack = seg(p, vec2(0.762, 0.198), vec2(0.784, 0.252));
	crack = min(crack, seg(p, vec2(0.784, 0.252), vec2(0.769, 0.296)));
	crack = min(crack, seg(p, vec2(0.769, 0.296), vec2(0.792, 0.338)));
	crack = min(crack, seg(p, vec2(0.769, 0.296), vec2(0.748, 0.318)));
	return min(h, crack - 0.0022);
}

float bullet(vec2 q, vec2 c, float r) {
	vec2 d = q - c;
	float jag = 0.75 + 0.5 * vnoise(vec2(atan(d.y, d.x) * 3.0, r * 100.0));
	return length(d) - r * jag;
}

void fragment() {
	vec2 q = UV * vec2(aspect, 1.0);
	// a bainha de cima, presa na verga, nunca rasga
	float top_safe = smoothstep(0.08, 0.2, UV.y);

	// --- buracos e rasgos (o pano some) ---
	// ponta solta rasgada em tiras de comprimentos diferentes
	float rib_v = q.y * 11.0 + 0.7 * vnoise(vec2(q.x * 7.0, 3.0));
	float rib = floor(rib_v);
	float rib_f = fract(rib_v);
	float tear = (0.03 + 0.2 * hash(vec2(rib, 7.0))) * top_safe + 0.012 * vnoise(vec2(q.y * 45.0, 1.0));
	if (q.x > aspect - tear) {
		discard;
	}
	float slit_start = aspect - 0.3 + 0.08 * hash(vec2(rib, 3.0));
	if (q.x > slit_start && top_safe > 0.5 && (rib_f < 0.06 || rib_f > 0.94)) {
		discard;
	}
	// barra de baixo desfiada: só sobram os fios
	float hem_bottom = 0.975 - 0.02 * vnoise(vec2(q.x * 22.0, 5.0));
	if (UV.y > hem_bottom && fract(q.x * 170.0 + 0.3 * vnoise(q * 90.0)) > 0.4) {
		discard;
	}
	// canto de baixo, do lado da verga, queimado
	float burn = length(q - vec2(0.0, 1.0)) - (0.09 + 0.05 * fbm(q * 18.0));
	if (burn < 0.0) {
		discard;
	}
	// rasgo de sabre
	float st;
	float sd = seg_t(q, vec2(1.02, 0.55), vec2(1.18, 0.75), st);
	float sw = 0.011 * sin(3.14159 * st) * (0.6 + 0.8 * vnoise(q * 70.0));
	if (sd < sw) {
		discard;
	}
	// furos de bala (um deles na testa da caveira)
	float holes = bullet(q, vec2(0.3, 0.27), 0.013);
	holes = min(holes, bullet(q, vec2(1.1, 0.4), 0.011));
	holes = min(holes, bullet(q, vec2(0.93, 0.19), 0.013));
	holes = min(holes, bullet(q, vec2(0.69, 0.27), 0.01));
	holes = min(holes, bullet(q, vec2(0.38, 0.63), 0.009));
	if (holes < 0.0) {
		discard;
	}

	// --- o pano ---
	float fade = clamp(fbm(q * 2.2 + vec2(1.3, 4.1)) * 1.25 - 0.4 + 0.4 * UV.x * UV.y + 0.22 * UV.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.09, 0.085, 0.09), vec3(0.4, 0.365, 0.32), pow(fade, 1.3));
	// trama (some de longe para não tremer)
	float ph = 900.0 * max(fwidth(q.x), fwidth(q.y));
	float wf = clamp(1.0 - (ph - 0.8) / 1.5, 0.0, 1.0);
	col *= 1.0 + 0.07 * wf * (sin(q.x * 900.0) + sin(q.y * 900.0));
	// manchas de água do mar: área mais clara, com a linha de sal na borda
	float s = fbm(q * 2.6 + vec2(7.0, 2.0));
	col = mix(col, col * 1.45 + vec3(0.06, 0.045, 0.015), smoothstep(0.6, 0.63, s) * 0.9);
	float salt = (1.0 - smoothstep(0.0, 0.01, abs(s - 0.615))) * (0.6 + 0.4 * vnoise(q * 60.0));
	col = mix(col, vec3(0.5, 0.47, 0.41), salt * 0.55);
	// mofo: pontinhos esverdeados
	float mold = step(0.8, vnoise(q * 150.0)) * smoothstep(0.52, 0.66, fbm(q * 3.0 + vec2(11.0, 3.0)));
	col = mix(col, vec3(0.3, 0.34, 0.25), mold * 0.6);
	// bainhas dobradas em cima e do lado
	if (q.y < 0.062 || q.x < 0.028) {
		col *= 0.78;
	}
	// remendo costurado
	vec2 pp = rot(q - vec2(0.24, 0.76), 0.12);
	float pd = rbox(pp, vec2(0.1, 0.075), 0.004);
	if (pd < 0.0) {
		col = vec3(0.17, 0.18, 0.21) * (0.85 + 0.3 * fbm(q * 14.0));
		col *= 1.0 + 0.05 * wf * (sin(pp.x * 1100.0) + sin(pp.y * 1100.0));
	}

	// --- a caveira e os ossos cruzados ---
	float hole = skull_holes(q);
	float b1 = bone(q, vec2(0.47, 0.66), vec2(0.97, 0.9));
	float b2 = bone(q, vec2(0.47, 0.9), vec2(0.97, 0.66));
	float paint_d = min(max(skull_shape(q), -hole), min(b1, b2));
	float aa = fwidth(paint_d) + 0.0005;
	float inside = 1.0 - smoothstep(-aa, aa, paint_d);
	float flake = smoothstep(0.66, 0.68, fbm(q * 38.0 + vec2(3.0, 8.0)));
	float paint = inside * (1.0 - flake);
	vec3 white = vec3(0.86, 0.81, 0.68) * (0.88 + 0.16 * fbm(q * 9.0));
	// mais escuro junto das bordas e dos furos (pincelada gasta)
	white *= mix(0.72, 1.0, smoothstep(0.0, 0.025, min(-paint_d, hole)));
	// craquelado da tinta
	float craq = abs(vnoise(q * 55.0) - 0.5);
	white = mix(white, white * 0.55, (1.0 - smoothstep(0.0, 0.012, craq)) * 0.6);
	// o osso de cima tem contorno escuro onde passa sobre o de baixo
	white = mix(white, white * 0.35, (1.0 - smoothstep(0.0, 0.004, abs(b2))) * step(b1, 0.0));
	// onde a tinta caiu sobra um resto claro no pano
	col = mix(col, col * 1.7 + vec3(0.03), inside * flake * 0.6);
	col = mix(col, white, paint);

	// --- costuras, ilhoses e chamuscados ---
	vec3 thread = vec3(0.55, 0.49, 0.38) * (0.75 + 0.35 * vnoise(q * 40.0));
	float stitch = step(abs(q.y - 0.07), 0.0028) * step(fract(q.x * 52.0), 0.55) * step(0.04, q.x);
	stitch = max(stitch, step(abs(q.x - 0.036), 0.0028) * step(fract(q.y * 52.0), 0.55) * step(0.075, q.y));
	stitch = max(stitch, step(abs(pd + 0.009), 0.0026) * step(fract((pp.x - pp.y) * 55.0), 0.5));
	col = mix(col, thread, stitch * 0.85);
	for (int k = 0; k < 5; k++) {
		vec2 c = vec2(clamp(float(k) * 0.375, 0.035, 1.465), 0.036);
		float r = length(q - c);
		float ring = 1.0 - smoothstep(0.0035, 0.0055, abs(r - 0.011));
		vec3 brass = mix(vec3(0.62, 0.48, 0.24), vec3(0.33, 0.5, 0.42), vnoise(q * 220.0));
		col = mix(col, brass, ring);
		col = mix(col, vec3(0.02), step(r, 0.0075));
	}
	col = mix(col, vec3(0.13, 0.08, 0.04), (1.0 - smoothstep(0.0, 0.025, holes)) * 0.8);
	col = mix(col, vec3(0.1, 0.06, 0.03), (1.0 - smoothstep(0.0, 0.035, burn)) * 0.9);
	col = mix(col, vec3(0.03, 0.025, 0.02), 1.0 - smoothstep(0.0, 0.01, burn));
	col = mix(col, col * 0.55, 1.0 - smoothstep(0.0, 0.008, sd - sw));
	// sujeira mais forte embaixo
	col *= 1.0 - 0.18 * UV.y * fbm(q * 5.0 + vec2(2.0, 9.0));

	col *= mix(0.6, 1.0, COLOR.r);
	ALBEDO = pow(clamp(col, vec3(0.0), vec3(1.0)), vec3(2.2));
	ROUGHNESS = mix(0.96, 0.8, paint);
	SPECULAR = 0.25;
}
