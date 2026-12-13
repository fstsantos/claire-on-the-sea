extends MultiMeshInstance3D
## Punhado de penas soltas quando uma pedra acerta um albatroz (a missão cria um
## por pedrada, e cada um se apaga sozinho; um não corta o outro).
##
## Dois tipos, desenhados por código numa textura só (metade de cada um):
## - pena de contorno (do corpo e das asas): estreita na base e mais larga perto
##   da ponta arredondada, com a haste no meio e o cálamo nu na base, um lado mais
##   estreito que o outro, as barbas em listras finas inclinadas para a ponta, a
##   borda irregular, uns rasgos onde as barbas se separaram e penugem na base;
## - penugem: plumas pequenas e fofas, de fios soltos em volta de uma haste curta.
## Cada pena é uma lâmina curvada (arqueada no comprimento, com o meio da largura
## mais alto que as bordas), iluminada e deixando passar um pouco de luz. Quase
## todas brancas, como o corpo do albatroz; algumas cinzentas ou escuras (asas).
##
## Movimento: a pancada joga as penas para todo lado (mais para o lado da pedra),
## rodopiando, e o ar freia logo; depois cada uma desce devagar balançando de um
## lado para o outro, como folha caindo (inclina mais nas pontas do balanço e cai
## mais rápido no meio), levada pela brisa do mar, e se desfaz no fim. A
## penugem cai mais devagar ainda e vai mais com o vento.

const FeatherShader := preload("res://world/feather.gdshader")

## Cada metade da textura (a da esquerda é a pena de contorno, a da direita a penugem).
const TEX_W := 64
const TEX_H := 256
## Brisa do mar levando as penas (m/s).
const BREEZE := Vector3(0.35, 0.0, 0.2)
const WHITE := Color(0.97, 0.96, 0.93)
const GRAY := Color(0.74, 0.74, 0.77)
const DARK := Color(0.2, 0.2, 0.23)
## Parte das penas que é penugem.
const DOWN_SHARE := 0.4

## A malha e o material (de make_shared()), feitos uma vez pela missão e passados
## a todos os punhados.
var res: Dictionary

var _f: Array[Dictionary] = []
var _t := 0.0


## Malha e material compartilhados por todos os punhados.
static func make_shared() -> Dictionary:
	var img := _draw_texture()
	img.generate_mipmaps()
	var mat := ShaderMaterial.new()
	mat.shader = FeatherShader
	mat.set_shader_parameter("feather_tex", ImageTexture.create_from_image(img))
	return {"mesh": _feather_mesh(), "material": mat}


## Solta `count` penas em `at` (posição global), espalhadas para todo lado e mais
## para o lado de `push` (a direção da pedra); `size` é o comprimento médio (m)
## das penas de contorno. Chamar antes de add_child.
func setup(at: Vector3, push: Vector3, count: int, size: float) -> void:
	top_level = true
	transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = res.material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = res.mesh
	mm.instance_count = count
	multimesh = mm
	var bias := push.normalized() if push.length_squared() > 0.0001 else Vector3.ZERO
	for i in count:
		var down := randf() < DOWN_SHARE
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		dir = (dir.normalized() + bias * 0.7).normalized()
		var col := WHITE
		if not down:
			var tone := randf()
			col = WHITE if tone < 0.8 else (GRAY if tone < 0.92 else DARK)
		mm.set_instance_color(i, col.lerp(Color.WHITE, randf_range(-0.05, 0.05)))
		_f.append({
			"down": down,
			"pos": at + dir * randf_range(0.0, 0.35) * size,
			"vel": dir * randf_range(2.5, 7.5) * (0.7 if down else 1.0) + Vector3.UP * randf_range(0.3, 1.8),
			"scale": size * randf_range(0.55, 1.3) * (0.5 if down else 1.0),
			# o rodopio do começo (ângulos e velocidades, que o ar vai freando)
			"tumble": Vector3(randf() * TAU, randf() * TAU, randf() * TAU),
			"twirl": Vector3(randf_range(-14.0, 14.0), randf_range(-6.0, 6.0), randf_range(-14.0, 14.0)),
			# a queda balançando: rumo, giro lento, fase, ritmo, largura do balanço e queda
			"yaw": randf() * TAU,
			"spin": randf_range(0.3, 1.4) * (1.0 if randf() < 0.5 else -1.0),
			"phase": randf() * TAU,
			"freq": randf_range(2.0, 3.0) if down else randf_range(2.6, 4.4),
			"amp": randf_range(0.15, 0.35) if down else randf_range(0.25, 0.6),
			"fall": randf_range(0.3, 0.55) if down else randf_range(0.6, 1.1),
			"wind": 1.6 if down else 1.0,
			"tilt": randf_range(-0.25, 0.25),
			"life": randf_range(4.5, 6.5),
		})
	_step(0.0)


func _process(delta: float) -> void:
	_t += delta
	_step(delta)


func _step(delta: float) -> void:
	var alive := false
	var mm := multimesh
	for i in _f.size():
		var f: Dictionary = _f[i]
		var kind := 1.0 if f.down else 0.0
		var life: float = f.life
		if _t > life:
			mm.set_instance_custom_data(i, Color(1.0, kind, 0, 0))
			continue
		alive = true
		# a pancada: sai voando e o ar freia rápido
		var vel: Vector3 = f.vel * exp(-3.2 * delta)
		vel.y -= 1.2 * delta
		f.vel = vel
		# a queda de pena entra aos poucos: desce balançando, com a brisa
		var settle := 1.0 - exp(-_t * 1.3)
		f.phase += f.freq * delta
		var ph: float = f.phase
		var yaw: float = f.yaw + f.spin * delta * settle
		f.yaw = yaw
		var across := Vector3(cos(yaw), 0.0, -sin(yaw))
		var sway: Vector3 = across * f.amp * f.freq * cos(ph)
		var drop: Vector3 = Vector3.DOWN * f.fall * (0.55 + 0.45 * absf(cos(ph)))
		var wind: Vector3 = BREEZE * f.wind
		f.pos += (vel + (sway + drop + wind) * settle) * delta
		# o rodopio do começo vai parando e a pena passa a só balançar
		var twirl: Vector3 = f.twirl * exp(-2.4 * delta)
		f.twirl = twirl
		f.tumble += twirl * delta
		var tumble: Vector3 = f.tumble
		var spun := Quaternion.from_euler(Vector3(tumble.x, yaw + tumble.y, tumble.z))
		var rocking := Quaternion.from_euler(Vector3(f.tilt + 0.15 * sin(ph * 0.5), yaw, -0.6 * sin(ph)))
		var q := spun.slerp(rocking, smoothstep(0.0, 1.0, settle))
		var s: float = f.scale
		mm.set_instance_transform(i, Transform3D(Basis(q).scaled(Vector3(s, s, s)), f.pos))
		mm.set_instance_custom_data(i, Color(smoothstep(life - 1.3, life, _t), kind, 0, 0))
	if not alive and delta > 0.0:
		queue_free()


## A pena deitada no plano XZ, com 1 m de comprimento (a haste ao longo de Z, a
## base em -Z) e 0,34 m de largura: arqueada no comprimento e com o meio da
## largura mais alto que as bordas. UV: u na largura, v da base (0) à ponta (1).
static func _feather_mesh() -> ArrayMesh:
	var nl := 10
	var nw := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nl + 1:
		for k in nw + 1:
			var u := float(k) / nw
			var v := float(j) / nl
			var e := 0.01
			var p := _feather_point(u, v)
			var n := (_feather_point(u, v + e) - p).cross(_feather_point(u + e, v) - p).normalized()
			st.set_normal(n if n.y >= 0.0 else -n)
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	for j in nl:
		for k in nw:
			var a := j * (nw + 1) + k
			var b := a + nw + 1
			for idx in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(idx)
	return st.commit()


static func _feather_point(u: float, v: float) -> Vector3:
	var x := (u * 2.0 - 1.0) * 0.17
	var z := v - 0.5
	var y := 0.07 * (1.0 - pow(v * 2.0 - 1.0, 2.0)) - 0.22 * x * x / 0.17 + 0.03 * v * v
	return Vector3(x, y, z)


static func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


## A textura (branca; a cor vem de cada pena), com transparência fora do desenho:
## à esquerda a pena de contorno, à direita a penugem. Linhas: da base (0) à
## ponta; colunas de cada metade: de um lado da pena ao outro.
static func _draw_texture() -> Image:
	var img := Image.create(TEX_W * 2, TEX_H, false, Image.FORMAT_RGBA8)
	for py in TEX_H:
		var v := (py + 0.5) / TEX_H
		for px in TEX_W:
			var x := (px + 0.5) / TEX_W * 2.0 - 1.0
			img.set_pixel(px, py, _contour_pixel(x, v, px))
			img.set_pixel(TEX_W + px, py, _down_pixel(x, v, px))
	return img


## Pena de contorno no ponto (x de -1 a 1 na largura, v de 0 a 1 da base à ponta).
static func _contour_pixel(x: float, v: float, px: int) -> Color:
	# onde as barbas se separaram: posição ao longo da pena, lado e quanto entra
	const GAPS := [[0.5, 1.0, 0.55], [0.68, -1.0, 0.45], [0.82, 1.0, 0.6], [0.38, -1.0, 0.7]]
	var ax := absf(x)
	# meia-largura: estreita na base, mais larga lá pelos 60% e a ponta arredondada
	var s := clampf((v - 0.1) / 0.9, 0.0, 1.0)
	var prof := sqrt(maxf(sin(PI * pow(s, 1.35)), 0.0))
	# coordenada ao longo de cada barba (elas saem inclinadas para a ponta)
	var b := v - ax * 0.3
	var side := 0.95 if x > 0.0 else 0.72
	var edge := side * prof * (0.9 + 0.1 * _hash(floorf(b * 90.0) + signf(x) * 7.0))
	var a := 1.0 - smoothstep(edge - 0.05, edge, ax)
	for g in GAPS:
		if signf(x) == g[1] and ax > edge * (1.0 - g[2]) and absf(b - g[0]) < 0.0045 + 0.004 * ax:
			a = 0.0
	# a haste, mais grossa na base, e o cálamo nu antes das barbas
	var rachis := ax < 0.06 * (1.0 - v * 0.7) and v < 0.97
	# penugem na base: fios soltos ao longo das barbas, cada um de um comprimento,
	# passando da borda
	var fluff := 0.0
	if v > 0.06 and v < 0.4 and not rachis:
		var wisp := floorf(b * 110.0) + signf(x) * 5.0
		var reach := 0.95 * sin(PI * (v - 0.06) / 0.34) * (0.55 + 0.45 * _hash(wisp * 2.3))
		if ax < reach and _hash(wisp) > 0.35 and absf(fposmod(b * 110.0, 1.0) - 0.5) < 0.32:
			fluff = 1.0 - smoothstep(reach * 0.7, reach, ax)
	var stripe := 0.5 + 0.5 * sin(b * TAU * 70.0)
	var shade := 0.84 + 0.1 * stripe + 0.05 * v
	var alpha := maxf(a, fluff)
	if rachis:
		# a haste é um pouco translúcida e mais escura que as barbas
		shade = 0.72
		alpha = 1.0
	elif fluff > a:
		shade = 0.96
	return Color(shade, shade, shade * 0.985, alpha)


## Penugem: um miolo fofo e fios finos saindo dele para todo lado, levemente
## curvos e cada um de um comprimento (como um dente-de-leão), com uma haste curta.
static func _down_pixel(x: float, v: float, px: int) -> Color:
	var d := Vector2(x, (v - 0.5) * 2.2)
	var r := d.length()
	var ang := atan2(d.y, d.x) + r * 0.45  # os fios se curvam um pouco saindo do miolo
	var k := floorf(fposmod(ang, TAU) / TAU * 46.0)
	var reach := 0.55 + 0.45 * _hash(k * 1.7)
	var on_strand := absf(fposmod(fposmod(ang, TAU) / TAU * 46.0, 1.0) - 0.5) < 0.28 and _hash(k + 3.0) > 0.2
	var core := 0.32 + 0.08 * _hash(floorf(fposmod(ang, TAU) * 9.0))
	var alpha := 1.0 - smoothstep(core - 0.08, core, r)
	if on_strand and r < reach:
		alpha = maxf(alpha, 1.0 - smoothstep(reach * 0.8, reach, r))
	# a haste curta, da base até o miolo
	if absf(x) < 0.04 and v > 0.06 and v < 0.55:
		alpha = 1.0
	var shade := 0.92 + 0.06 * _hash(px * 1.3 + floorf(v * 60.0))
	return Color(shade, shade, shade * 0.985, alpha)
