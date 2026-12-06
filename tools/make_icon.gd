extends SceneTree
## Gera o ícone do jogo: o retrato da Claire (player/claire/claire.png, a imagem
## em que o modelo 3D foi baseado) recortado do fundo branco, sobre um céu de
## pôr do sol e mar, num quadrado de cantos arredondados.
##
## Para refazer:  godot --headless --path . --script tools/make_icon.gd
## Saída: icon.png (512) e build/icon_<n>.png, que viram icon.ico (PNGs
## empacotados num .ico com 256/128/64/48/32/16 px por tools/make_ico.py).

const PORTRAIT := "res://player/claire/claire.png"
const SIZE := 1024  # trabalha grande e reduz, para suavizar as bordas
const OUT := 512
## Recorte quadrado do retrato (em pixels da imagem de 1024): cabeça e ombros,
## com um pouco de céu acima do cabelo e o "love" da camiseta embaixo.
const CROP := Rect2(132, -40, 760, 760)


func _initialize() -> void:
	var src := Image.load_from_file(ProjectSettings.globalize_path(PORTRAIT))
	src.convert(Image.FORMAT_RGBA8)
	_cut_out(src)
	var portrait := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var crop := Image.create(int(CROP.size.x), int(CROP.size.y), false, Image.FORMAT_RGBA8)
	crop.blit_rect(src, Rect2i(CROP.position.max(Vector2.ZERO), CROP.size), Vector2i((-CROP.position).max(Vector2.ZERO)))
	crop.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	portrait.blit_rect(crop, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)

	var icon := _compose(portrait)
	icon.resize(OUT, OUT, Image.INTERPOLATE_LANCZOS)
	icon.save_png("res://icon.png")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	for s in [256, 128, 64, 48, 32, 16]:
		var small := icon.duplicate() as Image
		small.resize(s, s, Image.INTERPOLATE_LANCZOS)
		small.save_png("res://build/icon_%d.png" % s)
	print("icone salvo")
	quit()


## Tira o fundo branco: inunda a partir das bordas por pixels quase brancos e,
## na borda da figura, estima a transparência pela mistura com o branco.
func _cut_out(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var bg := PackedByteArray()
	bg.resize(w * h)
	var stack := PackedInt32Array()
	for x in w:
		stack.append_array([x, (h - 1) * w + x])
	for y in h:
		stack.append_array([y * w, y * w + w - 1])
	while not stack.is_empty():
		var i := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		if bg[i]:
			continue
		var c := img.get_pixel(i % w, i / w)
		if minf(c.r, minf(c.g, c.b)) < 0.86:
			continue
		bg[i] = 1
		var x := i % w
		if x > 0: stack.append(i - 1)
		if x < w - 1: stack.append(i + 1)
		if i >= w: stack.append(i - w)
		if i < w * (h - 1): stack.append(i + w)
	for y in h:
		for x in w:
			var i := y * w + x
			if not bg[i]:
				continue
			var c := img.get_pixel(x, y)
			# pixel claro encostado na figura: parte figura, parte branco
			var a := clampf((1.0 - minf(c.r, minf(c.g, c.b))) / 0.14, 0.0, 1.0)
			var near := false
			for d in [-1, 1, -w, w]:
				var j: int = i + d
				if j >= 0 and j < w * h and not bg[j]:
					near = true
			if not near or a <= 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
				continue
			var fg := Color((c.r - (1.0 - a)) / a, (c.g - (1.0 - a)) / a, (c.b - (1.0 - a)) / a, a)
			img.set_pixel(x, y, fg.clamp())


func _compose(claire_img: Image) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var radius := SIZE * 0.2
	var horizon := SIZE * 0.66
	var sun_c := Vector2(SIZE * 0.84, horizon - SIZE * 0.15)
	var sun_r := SIZE * 0.09
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5)
			var col: Color
			if p.y < horizon:
				# céu: azul no alto, pêssego/rosa perto do horizonte
				var t := p.y / horizon
				col = Color(0.20, 0.42, 0.78).lerp(Color(0.98, 0.62, 0.55), pow(t, 1.6))
				var d := p.distance_to(sun_c)
				col = col.lerp(Color(1.0, 0.85, 0.55), clampf(1.0 - (d - sun_r) / (sun_r * 1.6), 0.0, 1.0) * 0.55)
				if d < sun_r:
					col = Color(1.0, 0.93, 0.7)
			else:
				# mar: turquesa clara no horizonte, azul fundo embaixo, com ondas
				var t := (p.y - horizon) / (SIZE - horizon)
				col = Color(0.18, 0.66, 0.78).lerp(Color(0.04, 0.24, 0.48), t)
				var wave := sin(p.x * 0.035 + t * 40.0) * 0.5 + 0.5
				if wave > 0.93 and fmod(p.y, 34.0) < 5.0:
					col = col.lerp(Color(0.85, 0.97, 1.0), 0.55)
				# reflexo do sol na água
				var refl := 1.0 - absf(p.x - sun_c.x) / (sun_r * (1.0 + t * 1.5))
				if refl > 0.0 and fmod(p.y + p.x * 0.1, 22.0) < 9.0:
					col = col.lerp(Color(1.0, 0.85, 0.6), refl * 0.6 * (1.0 - t))
			# cantos arredondados (com antisserrilhado)
			var q := Vector2(
				maxf(absf(p.x - SIZE * 0.5) - (SIZE * 0.5 - radius), 0.0),
				maxf(absf(p.y - SIZE * 0.5) - (SIZE * 0.5 - radius), 0.0))
			col.a = clampf(radius - q.length() + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, col)
	# retrato por cima, cortado pela mesma máscara
	for y in SIZE:
		for x in SIZE:
			var c := claire_img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var b := img.get_pixel(x, y)
			var a := b.a
			var out := b.lerp(Color(c.r, c.g, c.b), c.a)
			out.a = a
			img.set_pixel(x, y, out)
	return img
