shader_type spatial;
// Penas dos pássaros. A cor vem de cada vértice (COLOR.rgb).
// COLOR.a: 1 = penas, 0.5 = bico e pernas (liso), 0 = olho (brilhante).
// Nas asas e na cauda, UV = (ao longo da envergadura, ao longo da corda) e
// UV2.x = 1: desenha de leve a separação entre as penas grandes.

uniform float feather_lines = 13.0;

void fragment() {
	vec3 c = COLOR.rgb;
	float kind = COLOR.a;
	float wing = UV2.x;
	if (wing > 0.5) {
		float f = abs(fract(UV.x * feather_lines) - 0.5) * 2.0;
		float line = smoothstep(0.82, 1.0, f) * smoothstep(0.3, 0.75, UV.y);
		c *= 1.0 - 0.2 * line;
		// a pena clareia um pouco na ponta
		c *= 0.94 + 0.08 * UV.y;
	}
	ALBEDO = c;
	if (kind < 0.25) {
		ROUGHNESS = 0.06;
		SPECULAR = 0.9;
	} else if (kind < 0.75) {
		ROUGHNESS = 0.42;
		SPECULAR = 0.45;
	} else {
		ROUGHNESS = 0.82;
		SPECULAR = 0.22;
		RIM = 0.25;
		RIM_TINT = 0.7;
		// penas finas deixam passar um pouco da luz (contraluz nas asas)
		BACKLIGHT = c * (0.08 + 0.22 * wing);
	}
}
