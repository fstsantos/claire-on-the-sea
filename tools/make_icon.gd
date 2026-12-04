extends SceneTree
## Gera o ícone do jogo: retrato da Claire (o mesmo modelo do jogo) sobre um
## fundo de céu ao pôr do sol e mar, num quadrado de cantos arredondados.
##
## Para refazer (precisa de janela, não roda em --headless):
##   godot --path . --script tools/make_icon.gd -- --no-capture
## Saída: icon.png (512) e build/icon_<n>.png, que viram icon.ico (PNGs
## empacotados num .ico com 256/128/64/48/32/16 px).

const ClaireModel := preload("res://player/claire_model.gd")
const SIZE := 1024  # renderiza grande e reduz, para suavizar as bordas
const OUT := 512

var _vp: SubViewport
var _frames := 0
var _claire: Node3D


func _initialize() -> void:
	root.unfocusable = true
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_8X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	# luz quente do sol vindo da frente-direita, preenchimento azul do outro lado
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.5
	_vp.add_child(sun)
	sun.look_at_from_position(Vector3(1.2, 2.2, -2.0), Vector3(0, 0.9, 0))
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.6, 0.8, 1.0)
	rim.light_energy = 0.9
	_vp.add_child(rim)
	rim.look_at_from_position(Vector3(-1.5, 1.6, 1.5), Vector3(0, 0.9, 0))

	_claire = ClaireModel.new()
	_vp.add_child(_claire)

	var cam := Camera3D.new()
	cam.fov = 30.0
	_vp.add_child(cam)
	# a frente da Claire é -Z; câmera em 3/4, um pouco abaixo dos olhos
	cam.look_at_from_position(Vector3(0.8, 1.2, -2.6), Vector3(0.04, 0.98, 0.0))


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 40:
		return false
	var claire_img := _vp.get_texture().get_image()
	claire_img.convert(Image.FORMAT_RGBA8)
	var icon := _compose(claire_img)
	icon.resize(OUT, OUT, Image.INTERPOLATE_LANCZOS)
	icon.save_png("res://icon.png")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	for s in [256, 128, 64, 48, 32, 16]:
		var small := icon.duplicate() as Image
		small.resize(s, s, Image.INTERPOLATE_LANCZOS)
		small.save_png("res://build/icon_%d.png" % s)
	print("icone salvo")
	return true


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
	# Claire por cima, cortada pela mesma máscara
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
