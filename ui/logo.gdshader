shader_type canvas_item;
// Logo do Pereira Games (ui/splash.gd): acende e apaga pelo `fade`; depois de
// aceso, uma faixa de brilho atravessa as letras de mármore na diagonal
// (`sweep`: 0 = começo, 1 = fim). O fundo preto da imagem fica preto de verdade
// (o JPEG deixa um chiado no preto).

uniform float fade = 0.0;
uniform float sweep = -1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = max(c.r, max(c.g, c.b));
	float letters = smoothstep(0.06, 0.22, lum);
	// faixa diagonal: estreita e forte, com um halo largo e fraco em volta
	float d = (UV.x + (1.0 - UV.y) * 0.45) / 1.45 - (sweep * 1.3 - 0.15);
	float band = exp(-d * d / 0.0018) + 0.3 * exp(-d * d / 0.02);
	vec3 col = c.rgb;
	col += vec3(1.0, 0.88, 1.0) * band * letters * 0.55;
	col *= smoothstep(0.02, 0.06, lum);
	COLOR = vec4(col * fade, 1.0);
}
