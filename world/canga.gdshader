shader_type spatial;
render_mode cull_disabled;

// Canga estendida na areia, com as cores da bandeira da Jamaica e a cabeça do
// Leão de Judá (o leão de Jah) num medalhão no centro.
// UV.x = largura (0..1), UV.y = comprimento (0..1); fora de 0..1 em UV.y ficam as franjas.

uniform vec2 size = vec2(1.1, 1.8);

const vec3 GREEN = vec3(0.0, 0.52, 0.22);
const vec3 GOLD = vec3(1.0, 0.76, 0.0);
const vec3 BLACK = vec3(0.04, 0.04, 0.035);
const vec3 RED = vec3(0.85, 0.08, 0.06);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float sd_capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

float sd_ellipse(vec2 p, vec2 c, vec2 r) {
	// aproximação boa o bastante para desenho chapado
	vec2 q = (p - c) / r;
	return (length(q) - 1.0) * min(r.x, r.y);
}

float sd_box(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// ---------------------------------------------------------------------------
// Cabeça do Leão de Judá de frente: coroa, juba em mechas de fogo nas cores
// rasta (verde no alto, dourado dos lados, barba vermelha) e contorno preto.
// p em metros, origem no meio do rosto, +y para cima. px = tamanho do pixel
// em metros, para suavizar as bordas.

const vec3 FACE = vec3(1.0, 0.70, 0.06);
const vec3 FACE_SHADE = vec3(0.88, 0.42, 0.03);
const vec3 FACE_LIGHT = vec3(1.0, 0.86, 0.38);
const vec3 IRIS = vec3(1.0, 0.86, 0.16);

float cover(float d, float px) {
	return clamp(0.5 - d / px, 0.0, 1.0);
}

vec3 paint(vec3 col, vec3 c, float d, float px) {
	return mix(col, c, cover(d, px));
}

// traço que afina de ra (em a) até rb (em b)
float sd_taper(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

// amêndoa (interseção de dois círculos), meia-largura w e meia-altura h
float sd_almond(vec2 p, float w, float h) {
	float r = (w * w + h * h) / (2.0 * h);
	float k = r - h;
	return max(length(p - vec2(0.0, -k)) - r, length(p - vec2(0.0, k)) - r);
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

vec3 lion_mane(vec2 p, vec3 col, float px) {
	// silhueta de gota normalizada: raio 1 na borda, barba pontuda embaixo
	vec2 q = p;
	float down = clamp(-p.y / 0.33, 0.0, 1.0);
	q.x *= 1.0 + 0.6 * down * down;
	q.y *= p.y < 0.0 ? 0.19 / 0.33 : 0.19 / 0.205;
	float rn = length(q) / 0.19;
	float a = atan(abs(q.x), -q.y);  // 0 = para baixo, PI = para cima

	// mechas: fatias de ângulo que se curvam para baixo ao sair do rosto
	float n = 10.0;
	float swirl = 1.5 * smoothstep(0.2, 1.4, a);
	float out_t = max(rn - 0.4, 0.0);
	// curva para baixo e ondula como chama
	float wave = 0.07 * sin(rn * 13.0) * smoothstep(0.45, 0.7, rn);
	float f = (a + swirl * out_t * (0.6 + out_t) + wave) / PI * n + 0.5;
	float idx = floor(f);
	float s = fract(f);
	float lock_w = max(rn * 0.19 * PI / n, 0.004);  // largura da mecha em metros

	// ponta de chama, puxada para o lado de baixo da mecha
	float tc = 0.5 - 0.16 * smoothstep(0.25, 0.9, a);
	float tip = s < tc ? s / tc : (1.0 - s) / (1.0 - tc);
	float edge = (0.86 + 0.14 * pow(tip, 0.55)) * (0.96 + 0.07 * hash(vec2(idx, 7.0)));
	// vão preto entre as mechas, fino, abrindo só perto das pontas
	float g = 0.025 + 0.1 * smoothstep(0.72, 1.0, rn / edge);
	float d_gap = (g - min(s, 1.0 - s)) * lock_w;
	float d_out = (rn - edge) * 0.19;
	float d = max(d_gap, d_out);

	vec3 c = idx <= 4.0 ? RED : (idx <= 7.0 ? GOLD : GREEN);
	// mais escuro na raiz, junto do rosto
	c *= mix(0.72, 1.0, smoothstep(0.42, 0.72, rn));
	// traço interno em cada mecha, na metade de fora
	float line_s = tc + 0.55 * (1.0 - tc);
	float d_line = abs(s - line_s) * lock_w - 0.0022;
	float in_line = smoothstep(0.62, 0.7, rn / edge) * (1.0 - smoothstep(0.86, 0.92, rn / edge));
	c = mix(c, BLACK, cover(d_line, px) * in_line);
	return paint(col, c, d, px);
}

float face_sd(vec2 p) {
	// testa mais estreita que as bochechas
	vec2 pf = vec2(p.x * (1.0 + 1.4 * max(p.y - 0.03, 0.0)), p.y);
	float d = sd_ellipse(pf, vec2(0.0, 0.02), vec2(0.09, 0.112));
	d = smin(d, sd_ellipse(p, vec2(0.0, -0.066), vec2(0.066, 0.056)), 0.03);
	vec2 m = vec2(abs(p.x), p.y);
	d = smin(d, sd_ellipse(m, vec2(0.062, -0.028), vec2(0.04, 0.04)), 0.02);
	return d;
}

vec3 lion_face(vec2 p, vec3 col, float px) {
	vec2 m = vec2(abs(p.x), p.y);

	// orelhas atrás do rosto
	float ear = length(m - vec2(0.078, 0.112)) - 0.031;
	col = paint(col, BLACK, ear - 0.007, px);
	col = paint(col, FACE, ear, px);
	float ear_in = length(m - vec2(0.081, 0.117)) - 0.016;
	col = paint(col, BLACK, ear_in - 0.003, px);
	col = paint(col, FACE_SHADE * 0.8, ear_in, px);

	float face = face_sd(p);
	col = paint(col, BLACK, face - 0.007, px);

	// preenchimento: sombra na borda, testa franzida, cano do nariz claro
	vec3 fc = mix(FACE, FACE_SHADE, smoothstep(-0.024, -0.006, face));
	float brow_zone = smoothstep(0.045, 0.06, p.y) * (1.0 - smoothstep(0.09, 0.105, p.y))
		* smoothstep(0.018, 0.03, m.x) * (1.0 - smoothstep(0.07, 0.085, m.x));
	fc = mix(fc, FACE_SHADE, brow_zone * 0.7);
	float bridge = (1.0 - smoothstep(0.012, 0.018, m.x + 0.06 * max(p.y - 0.0, 0.0)))
		* smoothstep(-0.035, -0.02, p.y) * (1.0 - smoothstep(0.06, 0.08, p.y));
	fc = mix(fc, FACE_LIGHT, bridge);
	// almofadas do bigode e queixo claros
	float pad = sd_ellipse(m, vec2(0.024, -0.066), vec2(0.03, 0.021));
	fc = mix(fc, FACE_LIGHT, cover(pad, px));
	float chin = sd_ellipse(p, vec2(0.0, -0.104), vec2(0.03, 0.016));
	fc = mix(fc, FACE_LIGHT, cover(chin, px));
	col = paint(col, fc, face, px);

	// sobrancelhas bravas e pelos da testa
	col = paint(col, BLACK, sd_taper(m, vec2(0.013, 0.047), vec2(0.075, 0.064), 0.0065, 0.0022), px);
	col = paint(col, BLACK, sd_taper(m, vec2(0.03, 0.082), vec2(0.046, 0.108), 0.0026, 0.001), px);
	col = paint(col, BLACK, sd_taper(m, vec2(0.056, 0.076), vec2(0.07, 0.096), 0.0024, 0.001), px);
	col = paint(col, BLACK, sd_taper(m, vec2(0.0, 0.07), vec2(0.0, 0.11), 0.0024, 0.0012), px);

	// olhos amendoados, canto de fora mais alto
	vec2 e = rot(m - vec2(0.044, 0.031), -0.28);
	float eye = sd_almond(e, 0.018, 0.0075);
	col = paint(col, BLACK, eye - 0.0035, px);
	col = paint(col, IRIS, eye, px);
	col = paint(col, BLACK, length(e - vec2(-0.003, 0.0006)) - 0.0042, px);
	// pálpebra de cima mais grossa
	col = paint(col, BLACK, max(eye - 0.005, -e.y + 0.002), px);
	// risco embaixo do olho descendo pela bochecha
	col = paint(col, BLACK, sd_taper(m, vec2(0.064, 0.03), vec2(0.084, -0.004), 0.002, 0.0008), px);

	// contorno do cano do nariz
	col = paint(col, BLACK, sd_taper(m, vec2(0.014, 0.044), vec2(0.02, -0.026), 0.0018, 0.0024), px);

	// nariz: triângulo arredondado para baixo, com brilho
	vec2 n = p - vec2(0.0, -0.033);
	float nose = max(n.y, (abs(n.x) - n.y - 0.022) * 0.7071) - 0.005;
	col = paint(col, BLACK, nose, px);
	col = paint(col, vec3(0.32, 0.3, 0.3), length(p - vec2(-0.008, -0.034)) - 0.0035, px);

	// boca: risco do nariz até a boca e a boca curvada
	col = paint(col, BLACK, sd_capsule(m, vec2(0.0, -0.055), vec2(0.0, -0.08), 0.0022), px);
	col = paint(col, BLACK, sd_taper(m, vec2(0.0, -0.08), vec2(0.02, -0.087), 0.0024, 0.0022), px);
	col = paint(col, BLACK, sd_taper(m, vec2(0.02, -0.087), vec2(0.044, -0.076), 0.0022, 0.001), px);

	// pintinhas do bigode
	for (int k = 0; k < 5; k++) {
		vec2 c = vec2(0.02 + float(k % 3) * 0.012 + float(k / 3) * 0.006, -0.061 - float(k / 3) * 0.009);
		col = paint(col, BLACK, length(m - c) - 0.0028, px);
	}

	// pelos na bochecha
	col = paint(col, BLACK, sd_taper(m, vec2(0.086, -0.012), vec2(0.072, -0.04), 0.0025, 0.0008), px);
	col = paint(col, BLACK, sd_taper(m, vec2(0.08, -0.046), vec2(0.064, -0.066), 0.0022, 0.0008), px);
	return col;
}

vec3 lion_crown(vec2 p, vec3 col, float px) {
	vec2 m = vec2(abs(p.x), p.y);
	float ol = 0.006;

	// cúpula com gomos que se juntam no alto
	float dome = sd_ellipse(p, vec2(0.0, 0.236), vec2(0.064, 0.055));
	dome = max(dome, 0.232 - p.y);
	col = paint(col, BLACK, dome - ol, px);
	float ang = atan(p.x, p.y - 0.2);
	vec3 dc = mix(GOLD, FACE_SHADE, smoothstep(0.4, 1.0, m.x / 0.064));
	dc = mix(dc, FACE_SHADE * 0.85, step(0.78, fract(ang * 6.0 + 0.5)));
	col = paint(col, dc, dome, px);

	// faixa larga com pontas para fora nos cantos de cima
	float t = clamp((p.y - 0.169) / 0.056, 0.0, 1.0);
	float band = max(m.x - mix(0.074, 0.09, t), abs(p.y - 0.197) - 0.028);
	float prong = sd_taper(m, vec2(0.08, 0.214), vec2(0.103, 0.243), 0.009, 0.0025);
	band = min(band, prong);
	col = paint(col, BLACK, band - ol, px);
	vec3 bc = mix(GOLD, FACE_SHADE, smoothstep(0.55, 1.0, m.x / 0.09));
	col = paint(col, bc, band, px);
	// enfeite de círculos no meio e joias dos lados
	float ring = length(p - vec2(0.0, 0.197));
	col = paint(col, BLACK, ring - 0.022, px);
	col = paint(col, GOLD, ring - 0.0175, px);
	col = paint(col, BLACK, abs(ring - 0.011) - 0.0028, px);
	col = paint(col, BLACK, ring - 0.0045, px);
	float jewel = sd_ellipse(m, vec2(0.054, 0.197), vec2(0.008, 0.014));
	col = paint(col, BLACK, jewel - 0.003, px);
	col = paint(col, FACE_SHADE, jewel, px);

	// aro de cima e aro de baixo
	float rim_top = sd_box(p, vec2(0.0, 0.229), vec2(0.086, 0.005)) - 0.002;
	col = paint(col, BLACK, rim_top - ol, px);
	col = paint(col, GOLD, rim_top, px);
	float rim_low = sd_box(p, vec2(0.0, 0.16), vec2(0.07, 0.008)) - 0.003;
	col = paint(col, BLACK, rim_low - ol, px);
	col = paint(col, mix(GOLD, FACE_SHADE, smoothstep(0.5, 1.0, m.x / 0.07)), rim_low, px);

	// pescoço, bola e ponta
	float neck = sd_box(p, vec2(0.0, 0.295), vec2(0.011, 0.007));
	float ball = length(p - vec2(0.0, 0.313)) - 0.014;
	vec2 tp = p - vec2(0.0, 0.326);
	float spike = max(-tp.y, (abs(tp.x) * 3.2 + tp.y - 0.022) * 0.3);
	float top = min(min(neck, ball), spike);
	col = paint(col, BLACK, top - ol, px);
	col = paint(col, mix(GOLD, FACE_SHADE, smoothstep(0.3, 1.0, m.x / 0.014)), top, px);
	return col;
}

vec3 lion(vec2 p, vec3 col, float px) {
	col = lion_mane(p, col, px);
	col = lion_face(p, col, px);
	col = lion_crown(p + vec2(0.0, 0.022), col, px);
	return col;
}

void fragment() {
	vec2 uv = UV;
	if (uv.y < 0.0 || uv.y > 1.0) {
		// franjas: fios com vãos entre eles, alternando verde, dourado e preto
		float id = floor(uv.x * 46.0);
		float strand = fract(uv.x * 46.0);
		float out_d = uv.y < 0.0 ? -uv.y : uv.y - 1.0;
		float jitter = hash(vec2(id, step(1.0, uv.y))) * 0.02;
		if (abs(strand - 0.5) > 0.3 || out_d > 0.055 + jitter) {
			discard;
		}
		float k = mod(id, 3.0);
		ALBEDO = k < 1.0 ? GREEN : (k < 2.0 ? GOLD : BLACK);
		ROUGHNESS = 0.95;
	} else {
		vec2 h = size * 0.5;
		vec2 p = (uv - 0.5) * size;
		float px = max(length(fwidth(p)), 0.0004);

		// bandeira da Jamaica: X dourado, triângulos verdes nas laterais
		// compridas e pretos nas pontas
		vec3 col = abs(p.y) / h.y > abs(p.x) / h.x ? BLACK : GREEN;
		float d1 = abs(p.x * h.y - p.y * h.x) / length(h);
		float d2 = abs(p.x * h.y + p.y * h.x) / length(h);
		col = mix(col, GOLD, step(min(d1, d2), 0.09));

		// medalhão: aros verde, dourado e vermelho em volta do fundo preto
		float d = length(p);
		col = mix(col, GREEN, step(d, 0.45));
		col = mix(col, GOLD, step(d, 0.43));
		col = mix(col, RED, step(d, 0.41));
		col = mix(col, BLACK, step(d, 0.39));
		float a = atan(p.y, p.x);
		col = mix(col, GOLD * 0.8, step(abs(d - 0.375), 0.003) * step(0.5, fract(a * 36.0 / 6.2831853)));
		if (d < 0.368) {
			// leão em pé ao longo do comprimento da canga
			col = lion((vec2(p.x, -p.y) - vec2(0.0, 0.008)) / 1.08, col, px / 1.08);
		}

		// bainha dourada
		vec2 e = min(uv, 1.0 - uv) * size;
		col = mix(col, GOLD, step(min(e.x, e.y), 0.018));

		// trama do tecido
		float weave = 0.94 + 0.06 * hash(floor(uv * size * 160.0));
		ALBEDO = col * weave * (FRONT_FACING ? 1.0 : 0.7);
		ROUGHNESS = 0.92;
	}
	BACKLIGHT = ALBEDO * 0.25;
}
