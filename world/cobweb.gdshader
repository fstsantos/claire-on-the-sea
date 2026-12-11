shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap, specular_disabled;

// Teias de aranha velhas e fios soltos (world/lighthouse_decay.gd).
// Teia (COLOR.g < 0.5): leque com o centro no canto onde ela está presa. UV.x vai
// de uma ponta da borda à outra, UV.y do centro (0) até a borda (1); UV2 traz a
// largura da borda e o comprimento do leque em metros, e COLOR.r a semente.
// Desenho: raios saindo do centro, a espiral caída entre os raios, a linha da
// borda, pedaços de fio partidos, um rasgo, bolotas de poeira presas e um véu de
// pó mais grosso perto do centro.
// Fio solto (COLOR.g > 0.5): fita fina pendurada (UV.y desce de 0 a 1), com
// fiapos de pó, balançando de leve com o ar.
// Os fios são finos demais para a tela: a espessura vira transparência quando o
// fio fica menor que um pixel, para não tremular.

uniform vec3 thread_color : source_color = vec3(0.86, 0.85, 0.8);
uniform vec3 dust_color : source_color = vec3(0.5, 0.48, 0.44);
uniform float thread_w = 0.0017;
uniform float sway = 1.0;      // 0 no fio da aranha (quem mexe é o script)

varying vec2 size;
varying float seed;
varying float kind;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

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

// Cobertura de um fio de meia-largura w a uma distância d, com px metros por pixel.
float thread(float d, float w, float px) {
	float cov = min(1.0, 2.0 * w / px);
	return cov * (1.0 - smoothstep(max(w - 0.5 * px, 0.0), w + 0.5 * px, d));
}

void vertex() {
	size = UV2;
	seed = COLOR.r;
	kind = COLOR.g;
	if (kind > 0.5) {
		// fio solto: a ponta de baixo balança
		float t = UV.y * UV.y * sway;
		float ph = seed * 40.0;
		VERTEX.x += (sin(TIME * 0.9 + ph) + 0.4 * sin(TIME * 2.3 + ph * 1.7)) * 0.025 * t * size.y;
		VERTEX.z += (cos(TIME * 0.7 + ph * 1.3) + 0.4 * sin(TIME * 1.9 + ph)) * 0.025 * t * size.y;
	} else {
		// a teia respira de leve com o ar
		float b = sin(3.14159 * UV.x) * sin(3.14159 * UV.y);
		VERTEX += NORMAL * sin(TIME * 0.8 + seed * 60.0) * 0.006 * b;
	}
}

void fragment() {
	float px = max(length(dFdx(VERTEX)), length(dFdy(VERTEX))) + 1e-5;
	float a = 0.0;
	float dusty = 0.0;   // quanto do que se vê é véu de pó (cinza) e não fio (branco)
	vec2 uv = UV;
	if (kind > 0.5) {
		// fio solto: uma linha no meio da fita, com fiapos de pó
		float d = abs(uv.x - 0.5) * size.x;
		a = thread(d, thread_w * 1.2, px);
		float fz = smoothstep(0.75, 0.95, vnoise(vec2(uv.y * size.y * 40.0, seed * 50.0)));
		a = max(a, fz * thread(d, thread_w * 2.5, px) * 0.5);
		a *= smoothstep(1.0, 0.85, uv.y);
	} else {
		float W = size.x;
		float L = size.y;
		float s = uv.x;
		float t = uv.y;
		// raios: as duas pontas (presas no canto) e de 5 a 8 no meio, tortos
		float n_sp = 6.0 + floor(hash(seed * 3.1 + 0.2) * 4.0);
		float sk = s * n_sp;
		float k = floor(sk + 0.5);
		float inner = step(0.5, k) * step(k, n_sp - 0.5);
		float jit = (hash(seed * 7.3 + k) - 0.5) * 0.35 * inner;
		float d_spoke = abs(sk - k - jit) / n_sp * max(t, 0.04) * W;
		float spoke_ok = 1.0 - inner * step(0.86, hash(seed * 11.0 + k)) * step(0.45, t);
		a = max(a, thread(d_spoke, thread_w, px) * spoke_ok);
		// espiral: voltas caindo entre os raios, algumas partidas
		float n_r = 6.0 + floor(hash(seed * 5.3 + 0.7) * 5.0);
		float cell = floor(sk);
		float f = fract(sk);
		float sagv = (0.06 + 0.08 * hash(seed + cell)) * sin(3.14159 * f) / n_r;
		float tr = (t + sagv) * n_r;
		float j = floor(tr + 0.5);
		float d_ring = abs(tr - j) / n_r * L;
		float ring_ok = step(0.5, j) * step(j, n_r - 0.5) * step(0.2, hash2(vec2(cell + seed * 13.0, j)));
		a = max(a, thread(d_ring, thread_w * 0.9, px) * ring_ok);
		// fio da borda, caindo um pouco no meio
		float d_rim = abs(1.0 - t) * L;
		a = max(a, thread(d_rim, thread_w * 1.2, px));
		// rasgo: um buraco que corta os fios
		vec2 m = vec2(s * W, t * L);
		float tear = smoothstep(0.7, 0.76, vnoise(m * 4.0 + seed * 31.0)) * step(0.35, t);
		a *= 1.0 - tear;
		// véu de pó: mais grosso perto do centro, aos tufos
		float veil = vnoise(m * 9.0 + seed * 17.0);
		float film = (0.14 + 0.18 * veil) * (1.0 - smoothstep(0.0, 0.8, t)) + 0.06 * veil;
		// bolotas de poeira presas nos fios
		float clump = smoothstep(0.86, 0.96, vnoise(m * 30.0 + seed * 9.0)) * 0.35;
		float dust = (film + clump) * (1.0 - tear);
		dusty = step(a, dust);
		a = max(a, dust);
		// o centro, onde a aranha morava: um tufo mais branco
		a = max(a, 0.55 * (1.0 - smoothstep(0.0, 0.1, t)));
	}
	vec3 col = mix(thread_color, dust_color, max(dusty, 0.35 * vnoise(uv * 13.0 + seed * 7.0)));
	ALBEDO = col;
	EMISSION = col * 0.12;
	ALPHA = clamp(a, 0.0, 0.85);
}
