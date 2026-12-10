shader_type spatial;

// Madeira do timão do Macacos Me Mordam, com o veio seguindo cada peça: ao longo dos
// raios e dos punhos, na corda de cada cambota do aro (duas camadas, com as
// emendas desencontradas), ao longo do eixo no cubo e no mancal, em pé na placa da
// parede e deitado na tabuleta do nome.
// Marcas de tempo: madeira acinzentada pelo sol e pelo sal com restos de verniz
// descascando, anéis e fibras em relevo, rachaduras de secagem saindo da medula,
// furos de cupim, mossas, riscos, linhas de sal, cantos do aro gastos até a
// madeira crua, azinhavre escorrido da cinta de latão, ferrugem escorrida dos
// parafusos da placa, encardido nos cantos e punhos lustrados pelas mãos.
// O vertex color é o tom de cada peça (cinza: 1 é o normal).

uniform mat4 to_wheel;  // da malha para o timão: aro no plano XY, Z para a frente
uniform float hub_r = 0.11;
uniform float rim_in = 0.262;
uniform float rim_out = 0.346;
uniform float rim_h = 0.034;  // espessura de cada camada de cambotas
uniform float band_in = 0.294;  // cinta de latão na frente do aro
uniform float band_out = 0.315;
uniform float spokes = 8.0;
uniform float tilt = 0.12;  // o timão gira isso em relação à placa e à tabuleta
uniform vec2 board_center = vec2(0.0, -0.7);

varying vec3 wp;
varying vec3 wn;  // normal no timão: z > 0 é a frente, que pegou sol e maresia

void vertex() {
	wp = (to_wheel * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(to_wheel) * NORMAL);
}

float hash1(float n) {
	return fract(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash3(i);
	float b = hash3(i + vec3(1.0, 0.0, 0.0));
	float c = hash3(i + vec3(0.0, 1.0, 0.0));
	float d = hash3(i + vec3(1.0, 1.0, 0.0));
	float e = hash3(i + vec3(0.0, 0.0, 1.0));
	float g = hash3(i + vec3(1.0, 0.0, 1.0));
	float h = hash3(i + vec3(0.0, 1.0, 1.0));
	float k = hash3(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(17.1, 9.7, 3.3);
		a *= 0.5;
	}
	return s / 0.9375;
}

// Relevo pela derivada da altura h (em metros) na tela.
vec3 bump(vec3 n, vec3 p, float h) {
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - g);
}

// Em que peça está o ponto p e as coordenadas dela: q.xy atravessa a peça a partir
// do meio dela e q.z corre ao longo do veio.
// kind: 0 cubo e mancal, 1 aro, 2 raio, 3 punho, 4 tábua (placa e tabuleta).
void piece(vec3 p, out vec3 q, out float id, out float kind) {
	float r = length(p.xy);
	float s = (atan(p.y, p.x) - PI * 0.5) / (TAU / spokes);
	vec2 b = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * p.xy;
	if (r > 0.6) {
		q = vec3(b.y - board_center.y, p.z + 0.14, b.x - board_center.x);
		id = 2.0;
		kind = 4.0;
	} else if (p.z < -0.112) {
		q = vec3(b.x, p.z + 0.145, b.y);
		id = 3.0;
		kind = 4.0;
	} else if (r < hub_r + 0.004) {
		q = p;
		id = p.z < -0.07 ? 4.0 : 5.0;
		kind = 0.0;
	} else if (r > rim_in - 0.001 && r < rim_out + 0.0006 && abs(p.z) < rim_h + 0.004) {
		// a cambota é serrada reta: o veio vai pela corda e sai nas bordas
		float front = step(0.0, p.z);
		float t = s - 0.5 * front;  // emendas: na frente entre os raios, atrás nos raios
		float seg = floor(t);
		float la = (t - seg - 0.5) * TAU / spokes;
		q = vec3(r * cos(la) - (rim_in + rim_out) * 0.5, p.z - (front - 0.5) * rim_h, r * sin(la));
		id = 10.0 + front * 10.0 + mod(seg, spokes);
		kind = 1.0;
	} else {
		float k = floor(s + 0.5);
		float la = (s - k) * TAU / spokes;
		q = vec3(r * sin(la), p.z, r * cos(la));
		kind = r > rim_out ? 3.0 : 2.0;
		id = 30.0 + kind * 10.0 + mod(k, spokes);
	}
}

void fragment() {
	vec3 q;
	float id;
	float kind;
	piece(wp, q, id, kind);
	float px = length(fwidth(wp));  // tamanho de um pixel, em metros
	float r = length(wp.xy);

	// anéis de crescimento: a medula fica fora da peça, como numa tábua serrada
	float ha = hash1(id * 1.7) * TAU;
	vec2 pith = vec2(cos(ha), sin(ha)) * mix(0.05, 0.11, hash1(id * 2.3));
	vec2 c = q.xy - pith;
	float d = length(c);
	float warp = fbm(vec3(q.xy * 30.0, q.z * 3.0) + id * 7.0) - 0.5;
	// anéis de largura irregular (anos bons e ruins), cada peça de um jeito
	float ring = d * mix(150.0, 200.0, hash1(id * 4.1)) + 2.2 * vnoise(vec3(d * 30.0, id, 3.0))
			+ warp * 2.5 + (vnoise(vec3(q.z * 5.0, id, 1.0)) - 0.5) * 1.5;
	float aa_r = 1.0 - smoothstep(0.3, 0.8, fwidth(ring));
	float fr = fract(ring);
	float late = smoothstep(0.45, 0.85, fr) * (1.0 - smoothstep(0.88, 1.0, fr));
	late *= mix(0.45, 1.0, vnoise(vec3(floor(ring), id, 5.0)));  // anéis mais e menos marcados
	late = mix(0.25, late, aa_r);
	// fibras: riscos finos e compridos ao longo do veio
	float fib = vnoise(vec3(q.xy * 700.0, q.z * 12.0) + id * 13.0);
	float aa_f = 1.0 - smoothstep(0.0012, 0.004, px);
	fib = mix(0.5, fib, aa_f);

	vec3 col = mix(vec3(0.58, 0.42, 0.27), vec3(0.38, 0.24, 0.14), late * (kind == 3.0 ? 0.6 : 1.0));
	col *= 0.85 + 0.3 * fib;
	// listras compridas de cor ao longo do veio
	col *= 0.82 + 0.36 * fbm(vec3(q.xy * 90.0, q.z * 2.5) + id * 5.0);
	col *= (0.9 + 0.2 * hash1(id * 3.9)) * COLOR.rgb;
	float rough = 0.86;

	// cinza do sol e do sal, mais na frente, que ficava exposta (os punhos, sempre
	// na mão, quase nada)
	float expo = 0.55 + 0.45 * smoothstep(-0.3, 0.8, wn.z);
	float grey = smoothstep(0.25, 0.85, fbm(wp * 4.0 + 11.0)) * expo * (kind == 3.0 ? 0.15 : 0.6);
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(0.55, 0.52, 0.47) * (0.6 + 0.8 * lum), grey);
	// restos do verniz âmbar, descascando em placas, mais nos cantos protegidos
	float varn = smoothstep(0.57, 0.6, fbm(wp * 30.0 + 3.0)) * mix(1.0, 0.35, expo) * (kind == 3.0 ? 0.2 : 1.0);
	col = mix(col, col * vec3(0.8, 0.6, 0.42), varn);
	rough = mix(rough, 0.45, varn);

	if (kind == 3.0) {
		// punhos oleados e lustrados pelas mãos, mais claros onde a palma aperta
		col *= vec3(0.8, 0.68, 0.58);
		rough = 0.36 + 0.2 * fib;
		float palm = (smoothstep(0.425, 0.44, r) - smoothstep(0.45, 0.465, r)) + (smoothstep(0.495, 0.505, r) - smoothstep(0.515, 0.53, r));
		col = mix(col, col * 1.35 + vec3(0.04, 0.03, 0.01), palm * 0.45 * smoothstep(0.3, 0.7, vnoise(wp * 120.0)));
	}

	if (kind == 1.0) {
		// cantos do aro gastos até a madeira crua
		float ez = rim_h - abs(wp.z);
		float er = min(r - rim_in, rim_out - r);
		float corner = 1.0 - smoothstep(0.003, 0.011, max(ez, er));
		float wear = corner * smoothstep(0.35, 0.6, vnoise(wp * 90.0));
		col = mix(col, col * 1.45 + vec3(0.05, 0.04, 0.02), wear * 0.7);
		rough = mix(rough, 0.9, wear);
		// junta entre as duas camadas de cambotas
		float seam = 1.0 - smoothstep(0.0004, 0.0014 + px, abs(wp.z));
		col *= 1.0 - 0.75 * seam;
		// encardido na face de dentro
		col *= mix(0.7, 1.0, smoothstep(0.0, 0.012, r - rim_in));
		// azinhavre escorrido da cinta de latão, mais na metade de baixo
		float db = max(band_in - r, r - band_out);
		float down = 0.45 + 0.55 * smoothstep(0.1, -0.25, wp.y);
		float green = (1.0 - smoothstep(0.0, 0.016, db)) * step(rim_h - 0.006, wp.z) * down
				* smoothstep(0.3, 0.7, fbm(wp * 60.0));
		col = mix(col, vec3(0.3, 0.5, 0.42), green * 0.7);
	}

	// encardido no pé dos raios, junto do cubo e do aro, e no cubo
	float grime = 0.0;
	if (kind == 2.0) {
		grime = max(1.0 - smoothstep(hub_r, hub_r + 0.05, r), smoothstep(rim_in - 0.035, rim_in, r));
	} else if (kind == 0.0) {
		grime = 0.55;
	}
	col *= 1.0 - 0.4 * grime * (0.5 + 0.5 * fbm(wp * 40.0));

	if (kind == 4.0 && id == 3.0) {
		// ferrugem escorrida dos quatro parafusos da placa
		vec2 b = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * wp.xy;
		for (int i = 0; i < 4; i++) {
			vec2 bolt = vec2(i % 2 == 0 ? -0.115 : 0.115, i < 2 ? -0.115 : 0.115);
			vec2 dn = b - bolt;
			float wob = 0.003 * (vnoise(vec3(dn.y * 90.0, float(i), 0.0)) - 0.5);
			float drip = (1.0 - smoothstep(0.003, 0.008, abs(dn.x + wob))) * step(dn.y, 0.0)
					* (1.0 - smoothstep(0.0, 0.07 + 0.04 * hash1(float(i)), -dn.y));
			float halo = 1.0 - smoothstep(0.014, 0.032, length(dn));
			col = mix(col, vec3(0.42, 0.2, 0.08), max(drip * 0.65, halo * 0.5));
		}
	}

	// manchas de água com a linha de sal na borda, poucas
	float stn = fbm(wp * 5.0 + 21.0);
	float sw = max(0.006, fwidth(stn) * 1.2);
	float stain = smoothstep(0.66, 0.67, stn);
	col = mix(col, col * 1.1 + vec3(0.025), stain * 0.45);
	col = mix(col, vec3(0.74, 0.71, 0.64), (1.0 - smoothstep(0.0, sw, abs(stn - 0.665))) * 0.3 * (0.006 / sw));

	// rachaduras de secagem: saem da medula e correm ao longo do veio, aos pedaços
	float crack = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float ac = atan(-pith.y, -pith.x) + (hash1(id * 5.3 + fi * 17.0) - 0.5) * 0.5;
		vec2 dir = vec2(cos(ac), sin(ac));
		float side = abs(dot(c, vec2(-dir.y, dir.x)));
		float m = smoothstep(0.55, 0.8, vnoise(vec3(q.z * 9.0 + id * 3.0, fi * 7.0, 0.5)));
		float wdt = mix(0.0003, 0.0016, m);
		float cw = max(wdt, px * 0.6);
		crack = max(crack, step(0.0, dot(c, dir)) * m * (1.0 - smoothstep(cw * 0.5, cw, side)) * (wdt / cw));
	}
	col = mix(col, vec3(0.07, 0.045, 0.03), crack);
	rough = mix(rough, 1.0, crack);

	// furos de cupim, em ninhos
	float cs = 0.009;
	vec3 cell = floor(wp / cs);
	float worm = step(0.95, hash3(cell + 17.0)) * smoothstep(0.45, 0.6, fbm(wp * 5.0 + 40.0));
	vec3 ctr = (cell + 0.25 + 0.5 * vec3(hash3(cell + 1.0), hash3(cell + 2.0), hash3(cell + 3.0))) * cs;
	float rad = mix(0.0007, 0.0013, hash3(cell + 4.0));
	float dd = length(wp - ctr);
	float hole = worm * (1.0 - smoothstep(rad * 0.7, max(rad, px * 0.7), dd));
	col *= 1.0 - 0.25 * worm * (1.0 - smoothstep(rad, rad * 2.2, dd));
	col = mix(col, vec3(0.05, 0.035, 0.025), hole);

	// mossas de pancada
	float ds = 0.025;
	vec3 dc = floor(wp / ds);
	vec3 dctr = (dc + 0.3 + 0.4 * vec3(hash3(dc + 51.0), hash3(dc + 52.0), hash3(dc + 53.0))) * ds;
	float drad = mix(0.003, 0.007, hash3(dc + 54.0));
	float dent = step(0.8, hash3(dc + 50.0)) * max(0.0, 1.0 - pow(length(wp - dctr) / drad, 2.0));
	col *= 1.0 - 0.15 * dent;

	// riscos claros, em pedaços curtos
	float scr = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec3 dir = normalize(vec3(hash1(fi * 3.1 + 0.3), hash1(fi * 5.7 + 0.9), hash1(fi * 7.9 + 0.1)) - 0.5);
		float lc = dot(wp, dir) * 60.0 + fi * 0.37;
		float lw = fwidth(lc);
		float line = 1.0 - smoothstep(0.02, 0.02 + lw * 1.5, abs(fract(lc) - 0.5));
		float bit = smoothstep(0.8, 0.86, vnoise(wp * 45.0 + fi * 9.0));
		scr = max(scr, line * bit * (1.0 - smoothstep(0.3, 1.0, lw)));
	}
	col = mix(col, col * 1.4 + vec3(0.05, 0.04, 0.02), scr * 0.4);

	float h = late * 0.5 * aa_r + (fib - 0.5) * 0.4 * aa_f - crack * 1.5 - hole * 1.2 - dent * 1.0 - scr * 0.3;
	NORMAL = bump(NORMAL, VERTEX, h * 0.0006);
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2));
	ROUGHNESS = clamp(rough, 0.0, 1.0);
	SPECULAR = 0.4;
}
