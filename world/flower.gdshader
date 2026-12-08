shader_type spatial;
render_mode cull_disabled;
// Flores dos arbustos: a cor de cada flor vem do dado da instância (MultiMesh);
// COLOR.a diz quanto dela tinge o vértice (pétala 1, pistilo 0).

varying vec3 tint;

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 c = mix(COLOR.rgb, COLOR.rgb * tint, COLOR.a);
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.35;
}
