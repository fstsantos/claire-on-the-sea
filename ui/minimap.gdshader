shader_type canvas_item;
// Minimapa redondo: recorta o mapa da ilha num círculo, gira junto com a câmera
// (o alto do círculo é para onde a câmera olha) e desenha o aro escuro.

uniform sampler2D map_tex : source_color, filter_linear, repeat_disable;
// Metade do lado do mapa, em metros (o mapa vai de -map_half a +map_half em x e z).
uniform float map_half = 192.0;
// Posição da Claire (x, z), em metros.
uniform vec2 center = vec2(0.0);
// Giro da câmera em volta do eixo vertical (rotation.y), em radianos.
uniform float yaw = 0.0;
// Metros do centro até a borda de dentro do aro.
uniform float radius_m = 60.0;
// Espessura do aro, em fração do raio.
uniform float rim = 0.06;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float aa = fwidth(d) * 1.5;
	float r_in = 1.0 - rim;

	// direita e frente da câmera no chão (x, z)
	vec2 right = vec2(cos(yaw), -sin(yaw));
	vec2 fwd = vec2(-sin(yaw), -cos(yaw));
	vec2 w = center + (right * p.x - fwd * p.y) * (radius_m / r_in);
	vec3 col = texture(map_tex, (w + map_half) / (2.0 * map_half)).rgb;

	// escurece de leve perto da borda, como uma lente
	col *= mix(1.0, 0.8, smoothstep(0.6, r_in, d));
	// aro escuro, com um filete claro bem fino por dentro
	vec3 rim_col = vec3(0.05, 0.06, 0.07);
	float ring = smoothstep(r_in - aa, r_in, d);
	col = mix(col, rim_col, ring);
	float glint = smoothstep(r_in - 2.5 * aa, r_in - aa, d) * (1.0 - ring);
	col = mix(col, vec3(0.85), glint * 0.5);

	float inside = 1.0 - smoothstep(1.0 - aa, 1.0, d);
	COLOR = vec4(col, inside * 0.96);
}
