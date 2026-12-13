shader_type spatial;
// Pena solta (world/feathers.gd): a textura desenhada por código dá a forma
// (metade esquerda: pena de contorno, com haste, barbas, rasgos e penugem na
// base; metade direita: penugem fofa; INSTANCE_CUSTOM.y escolhe) e a cor de cada
// pena vem da MultiMesh. A luz atravessa um pouco (backlight), como numa pena de
// verdade contra o sol. Para sumir, ela se desfaz em grãos (INSTANCE_CUSTOM.x de
// 0 a 1).
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D feather_tex : source_color, filter_linear_mipmap, repeat_disable;

varying float v_fade;
varying float v_kind;

void vertex() {
	v_fade = INSTANCE_CUSTOM.x;
	v_kind = INSTANCE_CUSTOM.y;
}

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 t = texture(feather_tex, vec2(UV.x * 0.5 + v_kind * 0.5, UV.y));
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a * step(v_fade, grain(UV * vec2(14.0, 46.0)) * 0.98 + 0.01);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	BACKLIGHT = COLOR.rgb * 0.5;
	// a pena espalha a luz do céu por dentro: mesmo vista por baixo, contra o céu
	// claro, a branca continua branca (senão vira uma sombra escura)
	EMISSION = ALBEDO * 0.32;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
