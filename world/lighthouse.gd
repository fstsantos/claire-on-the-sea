extends StaticBody3D
## Farol de pedra perto da praia: torre listrada de vermelho e branco num pedestal
## de pedra, escada caracol de três lances (um giro completo por andar) colada na
## parede, dois andares no meio, sala da lanterna com a lente girando e uma varanda
## circular com guarda-corpo em volta, onde dá para andar. Tudo por código.
##
## Eixos locais: o ângulo a vai de +X para +Z e ponto(a, r, y) = (cos a·r, y, sin a·r).
## A porta de baixo fica em a = 270° (-Z local) e a porta da varanda em a = 90° (+Z).
## Cada lance da escada começa em a = 0 no piso de um andar e sobe com o ângulo
## até o piso de cima. Guarda-corpos e vidros ficam na camada de colisão 2, que a
## Claire enxerga mas a câmera atravessa.

const Props := preload("res://world/props.gd")

const SEGS := 36                 # gomos da parede (10° cada)
const ROWS := 29                 # fileiras da parede
const R_IN := 3.0                # raio de dentro da torre
const R_OUT_BASE := 3.75         # raio de fora embaixo
const R_OUT_TOP := 3.35          # raio de fora em cima
const FLOOR_H := 4.5             # altura de cada andar
const FLIGHTS := 3               # lances de escada (andares)
const TOP_Y := FLOOR_H * FLIGHTS # piso da lanterna e da varanda
const DECK_T := 0.3
const WALL_TOP := TOP_Y - DECK_T
const SLAB_T := 0.25
const STAIR_R0 := 1.75
const STAIR_R1 := 3.0
const STEPS := 24                # degraus por lance
const STEP_T := 0.24
const RAIL_START := 30.0 * PI / 180.0
const HOLE_R := 1.7              # vão da escada no piso: anel de HOLE_R até a parede...
const HOLE_A := 175.0 * PI / 180.0   # ...de HOLE_A até 360°
const RAIL_H := 1.0
const PLINTH_R := 4.6
const GALLERY_R := 4.85
const LANTERN_R := 3.15
const LANTERN_SIDES := 12
const LANTERN_DOOR := 3          # painel da porta da varanda (90°)
const PARAPET_H := 1.0
const GLASS_TOP := 3.3
const DOOR_TOP := 2.2
const DOOR_SEGS := [26, 27]      # vão da porta de baixo (260°–280°)
const DOOR_ROWS := 5

## Sol do mundo: à noite a luz do farol acende e os fachos aparecem.
var sun: DirectionalLight3D

var _terrain
var _yaw := 0.0
var _low := 0.0
var _entry := Vector3.ZERO
var _rails: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _lens: Node3D
var _beams: Array[MeshInstance3D] = []
var _beam_mat: ShaderMaterial
var _lamp_light: OmniLight3D
var _iron_st: SurfaceTool

var _wall_mat: StandardMaterial3D
var _stone_mat: StandardMaterial3D
var _step_mat: StandardMaterial3D
var _plank_mat: StandardMaterial3D
var _deck_mat: StandardMaterial3D
var _iron_mat: StandardMaterial3D
var _frame_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _copper_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _lens_mat: StandardMaterial3D
var _bulb_mat: StandardMaterial3D
var _rug_mat: StandardMaterial3D
var _barrel_mat: StandardMaterial3D


## Monta o farol em (x, z). yaw gira a torre; a porta de baixo fica em -Z local.
func build(terrain, x: float, z: float, yaw: float) -> void:
	_terrain = terrain
	_yaw = yaw
	_rng.seed = 1890
	var top := -INF
	var low := INF
	for gx in range(-6, 7):
		for gz in range(-6, 7):
			if Vector2(gx, gz).length() > PLINTH_R + 0.6:
				continue
			var h: float = terrain.height(x + gx, z + gz)
			top = maxf(top, h)
			low = minf(low, h)
	position = Vector3(x, top + 0.3, z)
	rotation.y = yaw
	_low = low - position.y

	_rails = StaticBody3D.new()
	_rails.name = "GuardaCorpos"
	_rails.collision_layer = 2
	_rails.collision_mask = 0
	add_child(_rails)

	_make_materials()
	_iron_st = _begin()
	_build_plinth()
	_build_entrance()
	_build_wall()
	_build_floors()
	_build_stairs()
	_build_gallery()
	_build_lantern()
	_build_lamp()
	_build_interior()
	_add_mesh(_iron_st, _iron_mat)


## Ponto no chão na frente da porta de baixo.
func entrance() -> Vector3:
	var p := _to_world(_entry)
	p.y = _terrain.height(p.x, p.z)
	return p


## Ponto na varanda, do lado de fora da porta da lanterna.
func gallery_point() -> Vector3:
	return _to_world(_p(PI * 0.5, (LANTERN_R + GALLERY_R) * 0.5, TOP_Y))


## Pontos em cima do corrimão da varanda, no mundo (os gaivotões pousam ali).
func rail_points(count: int) -> Array:
	var out := []
	for i in count:
		out.append(_to_world(_p(TAU * (i + 0.5) / count, GALLERY_R - 0.1, TOP_Y + 1.19)))
	return out


## Altura do topo (ponta do para-raios) acima do chão, para o /status.
func height() -> float:
	return TOP_Y + GLASS_TOP + 3.6 - _low


func _process(delta: float) -> void:
	if _lens == null:
		return
	_lens.rotation.y += delta * 0.45
	var day := 1.0
	if sun:
		day = clampf(sun.light_energy / 1.7, 0.0, 1.0)
	var night := 1.0 - smoothstep(0.2, 0.7, day)
	_beam_mat.set_shader_parameter("strength", night * 0.65)
	for b in _beams:
		b.visible = night > 0.02
	_lamp_light.light_energy = lerpf(0.5, 3.0, night)
	_bulb_mat.emission_energy_multiplier = lerpf(2.5, 9.0, night)


# --- geometria ---

func _p(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * r, y, sin(a) * r)


func _rad(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, sin(a))


func _tan(a: float) -> Vector3:
	return Vector3(-sin(a), 0.0, cos(a))


## Base que deixa o X local tangente e o Z local apontando para o centro.
func _facing(a: float) -> Basis:
	return Basis(Vector3.UP, -a - PI * 0.5)


func _to_world(local: Vector3) -> Vector3:
	return position + Basis(Vector3.UP, _yaw) * local


## Altura do terreno embaixo de um ponto local, em coordenadas locais.
func _ground(local: Vector3) -> float:
	var w := _to_world(local)
	return _terrain.height(w.x, w.z) - position.y


func _r_out(y: float) -> float:
	return lerpf(R_OUT_BASE, R_OUT_TOP, clampf(y / WALL_TOP, 0.0, 1.0))


## Altura da rampa (e do meio de cada degrau) do lance f no ângulo a.
func _ramp(f: int, a: float) -> float:
	return f * FLOOR_H + FLOOR_H * a / TAU


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _add_mesh(st: SurfaceTool, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Triângulo com a frente para o lado das normais (o Godot usa ordem horária).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	if n.dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for v in [[a, na], [b, nb], [c, nc]]:
		st.set_color(col)
		st.set_normal(v[1])
		st.set_uv(Vector2(v[0].x + v[0].z, v[0].y))
		st.add_vertex(v[0])


func _quad(st: SurfaceTool, v: Array, n: Array, col: Color) -> void:
	_tri(st, v[0], v[1], v[2], n[0], n[1], n[2], col)
	_tri(st, v[0], v[2], v[3], n[0], n[2], n[3], col)


func _flat(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_quad(st, [a, b, c, d], [n, n, n, n], col)


## Fatia de anel com espessura: de r0 a r1, de a0 a a1, topo em y_top.
func _slab(st: SurfaceTool, r0: float, r1: float, a0: float, a1: float, y_top: float, thick: float, col: Color, segs := 0) -> void:
	var n := segs if segs > 0 else maxi(1, ceili((a1 - a0) / deg_to_rad(5.0)))
	var yb := y_top - thick
	for s in n:
		var t0 := lerpf(a0, a1, float(s) / n)
		var t1 := lerpf(a0, a1, float(s + 1) / n)
		_flat(st, _p(t0, r0, y_top), _p(t1, r0, y_top), _p(t1, r1, y_top), _p(t0, r1, y_top), Vector3.UP, col)
		_flat(st, _p(t0, r0, yb), _p(t1, r0, yb), _p(t1, r1, yb), _p(t0, r1, yb), Vector3.DOWN, col)
		_quad(st, [_p(t0, r1, yb), _p(t1, r1, yb), _p(t1, r1, y_top), _p(t0, r1, y_top)],
				[_rad(t0), _rad(t1), _rad(t1), _rad(t0)], col)
		if r0 > 0.01:
			_quad(st, [_p(t0, r0, yb), _p(t1, r0, yb), _p(t1, r0, y_top), _p(t0, r0, y_top)],
					[-_rad(t0), -_rad(t1), -_rad(t1), -_rad(t0)], col)
	if a1 - a0 < TAU - 0.001:
		_flat(st, _p(a0, r0, yb), _p(a0, r1, yb), _p(a0, r1, y_top), _p(a0, r0, y_top), -_tan(a0), col)
		_flat(st, _p(a1, r0, yb), _p(a1, r1, yb), _p(a1, r1, y_top), _p(a1, r0, y_top), _tan(a1), col)


## Tubo de ferro passando pelos pontos (corrimãos, balaústres).
func _tube(pts: Array, radius: float, sides := 6) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = dir.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(dir).normalized()
		for k in sides:
			var t0 := TAU * k / sides
			var t1 := TAU * (k + 1) / sides
			var n0 := side * cos(t0) + up * sin(t0)
			var n1 := side * cos(t1) + up * sin(t1)
			_quad(_iron_st, [a + n0 * radius, b + n0 * radius, b + n1 * radius, a + n1 * radius], [n0, n0, n1, n1], Color.WHITE)


## Colisão de triângulos soltos (rampa da escada, faixas dos guarda-corpos).
func _trimesh(body: StaticBody3D, faces: PackedVector3Array) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)


func _band(faces: PackedVector3Array, a: Vector3, b: Vector3, h: float) -> void:
	var up := Vector3(0.0, h, 0.0)
	faces.append_array([a, b, b + up, a, b + up, a + up])


## Caixa num ângulo da torre, com o X tangente.
func _box_at(size: Vector3, a: float, r: float, y: float, mat: Material) -> MeshInstance3D:
	var mi := Props.box(self, size, Vector3.ZERO, mat)
	mi.transform = Transform3D(_facing(a), _p(a, r, y))
	return mi


func _box_col(body: StaticBody3D, size: Vector3, xform: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xform
	body.add_child(col)


func _ring(r: float, y: float, tube: float, mat: Material) -> void:
	var m := TorusMesh.new()
	m.inner_radius = r - tube
	m.outer_radius = r + tube
	m.rings = 72
	m.ring_segments = 6
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = Vector3(0.0, y, 0.0)
	add_child(mi)


# --- materiais ---

## Tinta/reboco: textura de ruído fina e de pouco contraste (a de Props é forte demais
## para parede pintada).
func _paint(color: Color, scale: float, contrast: float, bump: float, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	var noise := FastNoiseLite.new()
	noise.seed = 1890
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.03
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE.darkened(contrast))
	ramp.set_color(1, Color.WHITE)
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.normal_enabled = true
	m.normal_texture = Props.noise_texture(0.05, true, 1891, 4.0)
	m.normal_scale = bump
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	m.roughness = roughness
	return m


func _make_materials() -> void:
	_wall_mat = _paint(Color.WHITE, 0.45, 0.16, 0.5)
	_wall_mat.vertex_color_use_as_albedo = true
	_stone_mat = Props.rough_material(Color(0.58, 0.56, 0.52), Vector3(1.0, 1.0, 1.0), 1.4)
	_step_mat = _paint(Color(0.7, 0.68, 0.64), 0.8, 0.3, 1.0)
	_step_mat.vertex_color_use_as_albedo = true
	_plank_mat = Props.rough_material(Color(0.5, 0.39, 0.27), Vector3(3.0, 0.8, 0.8), 1.2)
	_deck_mat = _paint(Color(0.4, 0.4, 0.39), 1.2, 0.3, 0.8, 0.65)
	_iron_mat = Props.material(Color(0.09, 0.1, 0.1), 0.45)
	_iron_mat.metallic = 0.6
	_frame_mat = Props.material(Color(0.08, 0.14, 0.11), 0.5)
	_frame_mat.metallic = 0.5
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.albedo_color = Color(0.55, 0.68, 0.72, 0.2)
	_glass_mat.roughness = 0.04
	_glass_mat.metallic = 0.2
	_glass_mat.metallic_specular = 0.9
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_copper_mat = Props.rough_material(Color(0.33, 0.52, 0.45), Vector3(1.5, 1.5, 1.5), 0.8, 0.6)
	_copper_mat.metallic = 0.3
	_brass_mat = Props.material(Color(0.7, 0.55, 0.25), 0.35)
	_brass_mat.metallic = 0.8
	_lens_mat = StandardMaterial3D.new()
	_lens_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lens_mat.albedo_color = Color(0.9, 0.82, 0.6, 0.35)
	_lens_mat.roughness = 0.05
	_lens_mat.metallic_specular = 1.0
	_lens_mat.emission_enabled = true
	_lens_mat.emission = Color(1.0, 0.85, 0.5)
	_lens_mat.emission_energy_multiplier = 0.4
	_lens_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bulb_mat = StandardMaterial3D.new()
	_bulb_mat.albedo_color = Color(1.0, 0.95, 0.8)
	_bulb_mat.emission_enabled = true
	_bulb_mat.emission = Color(1.0, 0.88, 0.6)
	_bulb_mat.emission_energy_multiplier = 2.5
	_rug_mat = Props.rough_material(Color(0.52, 0.16, 0.12), Vector3(4.0, 4.0, 4.0), 0.6)
	_barrel_mat = Props.rough_material(Color(0.42, 0.3, 0.2), Vector3(1.0, 5.0, 1.0), 1.4)


# --- partes ---

func _build_plinth() -> void:
	var bottom := _low - 1.2
	var h := -bottom
	(Props.cylinder(self, PLINTH_R, PLINTH_R + 0.3, h, Vector3(0.0, bottom * 0.5, 0.0), _stone_mat).mesh as CylinderMesh).radial_segments = 36
	# Rodapé de pedra onde a torre encosta no pedestal: só um anel do lado de fora,
	# aberto na porta (um cilindro cheio tampava o chão de dentro e escondia os pés).
	# As pontas recuam um pouco do batente para não ficarem no mesmo plano dele.
	var da := TAU / SEGS
	var gap := 0.004
	var st := _begin()
	_slab(st, R_OUT_BASE - 0.05, R_OUT_BASE + 0.15, (DOOR_SEGS[-1] + 1) * da + gap, DOOR_SEGS[0] * da + TAU - gap, 0.35, 0.4, Color.WHITE)
	_add_mesh(st, _stone_mat)
	var shape := CylinderShape3D.new()
	shape.radius = PLINTH_R
	shape.height = h
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, bottom * 0.5, 0.0)
	add_child(col)


## Escadinha de pedra da porta até o chão, com colisão de rampa lisa.
func _build_entrance() -> void:
	var z0 := -PLINTH_R + 0.05
	var length := 0.8
	var drop := 0.0
	for i in 80:
		drop = -_ground(Vector3(0.0, 0.0, z0 - length))
		if drop / length <= tan(deg_to_rad(24.0)):
			break
		length += 0.25
	_entry = Vector3(0.0, 0.0, z0 - length - 1.5)
	if drop < 0.04:
		return
	var count := maxi(1, ceili(drop / 0.17))
	var depth := length / count
	for i in count:
		var zc := z0 - depth * (i + 0.5)
		var top := -drop * (i + 0.5) / count
		var bottom := minf(_ground(Vector3(0.0, 0.0, zc)) - 0.4, top - 0.2)
		Props.box(self, Vector3(1.9, top - bottom, depth + 0.02), Vector3(0.0, (top + bottom) * 0.5, zc), _stone_mat)
	var slope_len := sqrt(length * length + drop * drop)
	var basis := Basis(Vector3.RIGHT, -atan2(drop, length))
	_box_col(self, Vector3(1.9, 0.12, slope_len + 0.2), Transform3D(basis, Vector3(0.0, -drop * 0.5, z0 - length * 0.5) - basis.y * 0.06))


func _openings() -> Dictionary:
	var open := {}
	var row_h := WALL_TOP / ROWS
	for i in DOOR_SEGS:
		for j in DOOR_ROWS:
			open[Vector2i(i, j)] = "porta"
	# Janelinhas ao longo da escada, na altura dos olhos de quem sobe.
	for f in FLIGHTS:
		for deg in [50.0, 150.0, 295.0]:
			var i := int(deg / (360.0 / SEGS))
			var yc := _ramp(f, deg_to_rad(deg)) + 1.45
			var j := int(yc / row_h)
			if j + 1 >= ROWS - 1:
				continue
			open[Vector2i(i, j - 1)] = "janela"
			open[Vector2i(i, j)] = "janela"
	return open


func _build_wall() -> void:
	var open := _openings()
	var row_h := WALL_TOP / ROWS
	var da := TAU / SEGS
	var st := _begin()
	var glass := _begin()
	var white := Color(0.92, 0.9, 0.85)
	var red := Color(0.62, 0.13, 0.1)
	var plaster := Color(0.84, 0.8, 0.72)
	for i in SEGS:
		var a0 := i * da
		var a1 := a0 + da
		for j in ROWS:
			var y0 := j * row_h
			var y1 := y0 + row_h
			var o0 := _r_out(y0)
			var o1 := _r_out(y1)
			var key := Vector2i(i, j)
			if not open.has(key):
				var c := red if ((ROWS - 1 - j) / 5) % 2 == 0 else white
				_quad(st, [_p(a0, o0, y0), _p(a1, o0, y0), _p(a1, o1, y1), _p(a0, o1, y1)],
						[_rad(a0), _rad(a1), _rad(a1), _rad(a0)], c)
				_quad(st, [_p(a0, R_IN, y0), _p(a1, R_IN, y0), _p(a1, R_IN, y1), _p(a0, R_IN, y1)],
						[-_rad(a0), -_rad(a1), -_rad(a1), -_rad(a0)], plaster)
				continue
			# Vão: as faces de dentro do vão só onde ele encosta na parede.
			if j + 1 >= ROWS or not open.has(Vector2i(i, j + 1)):
				_flat(st, _p(a0, R_IN, y1), _p(a1, R_IN, y1), _p(a1, o1, y1), _p(a0, o1, y1), Vector3.DOWN, plaster)
			# (na porta, j = 0, o chão é o topo do pedestal: uma face aqui pisca com ele)
			if j > 0 and not open.has(Vector2i(i, j - 1)):
				_flat(st, _p(a0, R_IN, y0), _p(a1, R_IN, y0), _p(a1, o0, y0), _p(a0, o0, y0), Vector3.UP, plaster)
			if not open.has(Vector2i((i - 1 + SEGS) % SEGS, j)):
				_flat(st, _p(a0, R_IN, y0), _p(a0, o0, y0), _p(a0, o1, y1), _p(a0, R_IN, y1), _tan(a0), plaster)
			if not open.has(Vector2i((i + 1) % SEGS, j)):
				_flat(st, _p(a1, R_IN, y0), _p(a1, o0, y0), _p(a1, o1, y1), _p(a1, R_IN, y1), -_tan(a1), plaster)
			if open[key] == "janela":
				var rm := (R_IN + (o0 + o1) * 0.5) * 0.5
				_flat(glass, _p(a0, rm, y0), _p(a1, rm, y0), _p(a1, rm, y1), _p(a0, rm, y1), _rad((a0 + a1) * 0.5), Color.WHITE)
		var ot := _r_out(WALL_TOP)
		_flat(st, _p(a0, R_IN, WALL_TOP), _p(a1, R_IN, WALL_TOP), _p(a1, ot, WALL_TOP), _p(a0, ot, WALL_TOP), Vector3.UP, plaster)
	_add_mesh(st, _wall_mat)
	_add_mesh(glass, _glass_mat)
	# Lintel de pedra por cima da porta, do lado de fora.
	var door_h := DOOR_ROWS * row_h
	_box_at(Vector3(1.6, 0.28, 0.25), 1.5 * PI, _r_out(door_h) + 0.06, door_h + 0.14, _stone_mat)

	# Colisão: três caixas por gomo (o raio de fora diminui com a altura); a porta fica livre.
	for i in SEGS:
		var a := (i + 0.5) * da
		for c in 3:
			var y0 := WALL_TOP * c / 3.0
			var y1 := WALL_TOP * (c + 1) / 3.0
			if c == 0 and i in DOOR_SEGS:
				y0 = door_h
			var ro := _r_out(y0)
			var depth := ro - R_IN
			_box_col(self, Vector3(2.0 * ro * tan(da * 0.5) + 0.04, y1 - y0, depth),
					Transform3D(_facing(a), _p(a, R_IN + depth * 0.5, (y0 + y1) * 0.5)))


func _build_floors() -> void:
	for k in range(1, FLIGHTS + 1):
		var y := k * FLOOR_H
		var top := k == FLIGHTS
		var st := _begin()
		var thick := DECK_T if top else SLAB_T
		_slab(st, 0.0, HOLE_R, 0.0, TAU, y, thick, Color.WHITE)
		_slab(st, HOLE_R, R_IN + 0.05, 0.0, HOLE_A, y, thick, Color.WHITE)
		if top:
			# Piso da lanterna e varanda numa peça só.
			_slab(st, R_IN + 0.05, GALLERY_R, 0.0, TAU, y, DECK_T, Color.WHITE)
		var mi := _add_mesh(st, _deck_mat if top else _plank_mat)
		var shape := mi.mesh.create_trimesh_shape()
		var col := CollisionShape3D.new()
		col.shape = shape
		add_child(col)
		_hole_rail(y)


## Guarda-corpo em volta do vão da escada num piso.
func _hole_rail(y: float) -> void:
	var r := HOLE_R - 0.03
	var faces := PackedVector3Array()
	var step := deg_to_rad(5.0)
	var a := HOLE_A
	while a < TAU - 0.001:
		var b := minf(a + step, TAU)
		_band(faces, _p(a, r, y), _p(b, r, y), RAIL_H + 0.2)
		a = b
	_band(faces, _p(HOLE_A, r, y), _p(HOLE_A, R_IN, y), RAIL_H + 0.2)
	_trimesh(_rails, faces)
	for h in [RAIL_H, RAIL_H * 0.5]:
		var pts := []
		a = HOLE_A
		while a < TAU + 0.001:
			pts.append(_p(a, r, y + h))
			a += step
		_tube(pts, 0.03 if h == RAIL_H else 0.018)
		_tube([_p(HOLE_A, r, y + h), _p(HOLE_A, R_IN, y + h)], 0.03 if h == RAIL_H else 0.018)
	var n := ceili((TAU - HOLE_A) * r / 0.28)
	for i in n + 1:
		var t := lerpf(HOLE_A, TAU, float(i) / n)
		_tube([_p(t, r, y), _p(t, r, y + RAIL_H)], 0.04 if i == 0 or i == n else 0.015)
	var m := ceili((R_IN - r) / 0.28)
	for i in range(1, m):
		var rr := lerpf(r, R_IN, float(i) / m)
		_tube([_p(HOLE_A, rr, y), _p(HOLE_A, rr, y + RAIL_H)], 0.015)


func _build_stairs() -> void:
	var st := _begin()
	var rise := FLOOR_H / STEPS
	var da := TAU / STEPS
	var rail_r := STAIR_R0 + 0.07
	for f in FLIGHTS:
		for s in STEPS:
			var top := f * FLOOR_H + (s + 0.5) * rise
			var c := Color.WHITE.darkened(_rng.randf() * 0.15)
			_slab(st, STAIR_R0, STAIR_R1 + 0.05, s * da, (s + 1) * da + 0.015, top, STEP_T, c, 3)
			var am := (s + 0.5) * da
			if am > RAIL_START:
				_tube([_p(am, rail_r, top), _p(am, rail_r, _ramp(f, am) + 0.95)], 0.016)
		# Corrimão em hélice no lado de dentro.
		var pts := []
		var a := RAIL_START
		while a <= TAU + 0.001:
			pts.append(_p(a, rail_r, _ramp(f, a) + 0.95))
			a += deg_to_rad(5.0)
		_tube(pts, 0.03)
		# Colisão: rampa lisa em hélice (a Claire sobe andando) e a faixa do corrimão.
		var ramp := PackedVector3Array()
		var band := PackedVector3Array()
		var n := 72
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var h0 := _ramp(f, a0)
			var h1 := _ramp(f, a1)
			var q := [_p(a0, STAIR_R0, h0), _p(a1, STAIR_R0, h1), _p(a1, STAIR_R1, h1), _p(a0, STAIR_R1, h0)]
			ramp.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
			if a0 >= RAIL_START - 0.001:
				_band(band, _p(a0, STAIR_R0 + 0.02, h0), _p(a1, STAIR_R0 + 0.02, h1), RAIL_H + 0.15)
		_trimesh(self, ramp)
		_trimesh(_rails, band)
	_add_mesh(st, _step_mat)


func _build_gallery() -> void:
	# Mísulas de pedra segurando a varanda.
	var st := _begin()
	var white := Color(0.92, 0.9, 0.85)
	var count := 24
	var r0 := _r_out(WALL_TOP) - 0.05
	var r1 := GALLERY_R - 0.2
	for i in count:
		var a := TAU * (i + 0.5) / count
		var t := _tan(a) * 0.12
		var top_in := _p(a, r0, WALL_TOP)
		var bot_in := _p(a, r0, WALL_TOP - 1.0)
		var top_out := _p(a, r1, WALL_TOP)
		_tri(st, top_in - t, bot_in - t, top_out - t, -_tan(a), -_tan(a), -_tan(a), white)
		_tri(st, top_in + t, bot_in + t, top_out + t, _tan(a), _tan(a), _tan(a), white)
		var n := (_rad(a) * 1.0 + Vector3.DOWN * (r1 - r0)).normalized()
		_flat(st, bot_in - t, bot_in + t, top_out + t, top_out - t, n, white)
	_add_mesh(st, _wall_mat)
	# Guarda-corpo de ferro em volta. A colisão fica num corpo à parte, do grupo
	# "pulavel", com a altura do corrimão: andando ou no pulo comum ela bate nele,
	# mas pulando de frente para ele ela passa por cima (player._vault_height).
	var grade := StaticBody3D.new()
	grade.name = "GradeVaranda"
	grade.collision_layer = 2
	grade.collision_mask = 0
	grade.add_to_group("pulavel")
	add_child(grade)
	var rr := GALLERY_R - 0.1
	var posts := 36
	var top := 1.2
	for i in posts:
		var a := TAU * i / posts
		_tube([_p(a, rr, TOP_Y), _p(a, rr, TOP_Y + 1.15)], 0.035)
		_box_col(grade, Vector3(2.0 * rr * tan(PI / posts) + 0.06, top, 0.12),
				Transform3D(_facing(a + PI / posts), _p(a + PI / posts, rr, TOP_Y + top * 0.5)))
	for h in [0.35, 0.75]:
		_ring(rr, TOP_Y + h, 0.016, _iron_mat)
	_ring(rr, TOP_Y + 1.15, 0.04, _iron_mat)


func _build_lantern() -> void:
	var y := TOP_Y
	var da := TAU / LANTERN_SIDES
	var half_w := LANTERN_R * tan(da * 0.5)
	var rp := LANTERN_R - 0.09
	for j in LANTERN_SIDES:
		var a := j * da
		var door := j == LANTERN_DOOR
		var g0 := DOOR_TOP if door else PARAPET_H
		if not door:
			_box_at(Vector3(2.0 * half_w, PARAPET_H, 0.18), a, rp, y + PARAPET_H * 0.5, _frame_mat)
		_box_at(Vector3(2.0 * half_w, GLASS_TOP - g0, 0.03), a, rp, y + (g0 + GLASS_TOP) * 0.5, _glass_mat)
		_box_at(Vector3(2.0 * half_w, 0.08, 0.12), a, rp, y + g0, _frame_mat)
		if not door:
			_box_at(Vector3(2.0 * half_w, 0.05, 0.08), a, rp, y + (g0 + GLASS_TOP) * 0.5, _frame_mat)
		var y_col := DOOR_TOP if door else 0.0
		_box_col(_rails, Vector3(2.0 * half_w + 0.05, GLASS_TOP - y_col, 0.22),
				Transform3D(_facing(a), _p(a, rp, y + (y_col + GLASS_TOP) * 0.5)))
		# Montante no canto entre dois painéis.
		var ac := a + da * 0.5
		var mul := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, GLASS_TOP, 0.1)
		bm.material = _frame_mat
		mul.mesh = bm
		mul.transform = Transform3D(_facing(ac), _p(ac, LANTERN_R / cos(da * 0.5) - 0.09, y + GLASS_TOP * 0.5))
		add_child(mul)
	# Cornija, cúpula de cobre, respiro com bola e para-raios.
	var roof_y := y + GLASS_TOP
	(Props.cylinder(self, 3.65, 3.5, 0.25, Vector3(0.0, roof_y + 0.12, 0.0), _frame_mat).mesh as CylinderMesh).radial_segments = 36
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.4
	sm.height = 3.2
	sm.is_hemisphere = true
	sm.radial_segments = 36
	sm.rings = 10
	sm.material = _copper_mat
	dome.mesh = sm
	dome.position = Vector3(0.0, roof_y + 0.24, 0.0)
	add_child(dome)
	# Colisão do telhado: a câmera para nele em vez de entrar na cúpula (a tela
	# ficava preta quando a Claire pulava na varanda com a câmera na lanterna).
	var cornice := CylinderShape3D.new()
	cornice.radius = 3.65
	cornice.height = 0.25
	var col := CollisionShape3D.new()
	col.shape = cornice
	col.position = Vector3(0.0, roof_y + 0.12, 0.0)
	add_child(col)
	col = CollisionShape3D.new()
	col.shape = sm.create_convex_shape()
	col.position = dome.position
	add_child(col)
	Props.cylinder(self, 0.3, 0.4, 0.55, Vector3(0.0, roof_y + 1.95, 0.0), _copper_mat)
	var ball := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.38
	bs.height = 0.76
	bs.material = _copper_mat
	ball.mesh = bs
	ball.position = Vector3(0.0, roof_y + 2.5, 0.0)
	add_child(ball)
	Props.cylinder(self, 0.015, 0.035, 1.4, Vector3(0.0, roof_y + 3.4, 0.0), _iron_mat)


func _build_lamp() -> void:
	var y := TOP_Y
	Props.cylinder(self, 0.42, 0.55, 0.9, Vector3(0.0, y + 0.45, 0.0), _frame_mat)
	_lens = Node3D.new()
	_lens.name = "Lente"
	_lens.position = Vector3(0.0, y + 1.75, 0.0)
	add_child(_lens)
	var glass := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 1.5
	cm.radial_segments = 16
	cm.material = _lens_mat
	glass.mesh = cm
	_lens.add_child(glass)
	# Anéis de Fresnel e as tampas de latão.
	for k in 7:
		var tm := TorusMesh.new()
		var rr := 0.62 - absf(k - 3) * 0.02
		tm.inner_radius = rr - 0.02
		tm.outer_radius = rr + 0.02
		tm.rings = 24
		tm.ring_segments = 4
		tm.material = _brass_mat
		var ring := MeshInstance3D.new()
		ring.mesh = tm
		ring.position = Vector3(0.0, -0.6 + k * 0.2, 0.0)
		_lens.add_child(ring)
	for s in [-1.0, 1.0]:
		var cap := Props.cylinder(_lens, 0.35 if s > 0.0 else 0.62, 0.62 if s > 0.0 else 0.35, 0.18, Vector3(0.0, s * 0.84, 0.0), _brass_mat)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.22
	bs.height = 0.44
	bs.material = _bulb_mat
	bulb.mesh = bs
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lens.add_child(bulb)
	# Dois fachos opostos, que só aparecem quando escurece.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.0;
uniform float half_len = 35.0;
varying float along;
void vertex() {
	along = clamp(0.5 - VERTEX.y / (2.0 * half_len), 0.0, 1.0);
}
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = vec3(1.0, 0.9, 0.65);
	// some perto da lente, para não ofuscar quem está na sala da lanterna ou na varanda
	ALPHA = clamp(strength * pow(1.0 - along, 2.0) * edge * smoothstep(0.03, 0.12, along), 0.0, 1.0);
}
"""
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = shader
	for s in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.45
		bm.bottom_radius = 7.0
		bm.height = 70.0
		bm.radial_segments = 24
		bm.cap_top = false
		bm.cap_bottom = false
		beam.mesh = bm
		beam.material_override = _beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.transform = Transform3D(Basis(Vector3.BACK, s * PI * 0.5), Vector3(s * 35.0, 0.0, 0.0))
		beam.visible = false
		_lens.add_child(beam)
		_beams.append(beam)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = Color(1.0, 0.86, 0.6)
	_lamp_light.omni_range = 14.0
	_lamp_light.light_energy = 0.5
	_lamp_light.position = _lens.position
	add_child(_lamp_light)
	var shape := CylinderShape3D.new()
	shape.radius = 0.68
	shape.height = 2.7
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, y + 1.35, 0.0)
	add_child(col)


## Luminárias, tapetes e coisas de faroleiro guardadas embaixo da escada.
func _build_interior() -> void:
	for k in FLIGHTS:
		var y := k * FLOOR_H
		var a := deg_to_rad(120.0)
		_box_at(Vector3(0.08, 0.08, 0.35), a, R_IN - 0.15, y + 3.55, _iron_mat)
		var globe := MeshInstance3D.new()
		var gs := SphereMesh.new()
		gs.radius = 0.13
		gs.height = 0.3
		gs.material = _bulb_mat
		globe.mesh = gs
		globe.position = _p(a, R_IN - 0.33, y + 3.45)
		add_child(globe)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.78, 0.5)
		light.omni_range = 7.0
		light.light_energy = 1.3
		light.position = _p(a, R_IN - 0.6, y + 3.3)
		add_child(light)
		var rug := Props.cylinder(self, 1.25, 1.25, 0.02, Vector3(0.0, y + 0.012, 0.0), _rug_mat)
		(rug.mesh as CylinderMesh).radial_segments = 32
	_barrel(110.0, 0.0)
	_barrel(133.0, 0.0)
	_crate(157.0, 0.0, 0.7)
	_crate(118.0, FLOOR_H, 0.75)
	_crate(150.0, FLOOR_H, 0.6)
	_barrel(128.0, FLOOR_H * 2.0)
	_crate(155.0, FLOOR_H * 2.0, 0.65)


func _barrel(deg: float, y: float) -> void:
	var a := deg_to_rad(deg)
	var p := _p(a, 2.45, y)
	Props.cylinder(self, 0.28, 0.28, 0.85, p + Vector3(0.0, 0.425, 0.0), _barrel_mat)
	Props.cylinder(self, 0.31, 0.31, 0.45, p + Vector3(0.0, 0.425, 0.0), _barrel_mat)
	for h in [0.12, 0.42, 0.72]:
		var tm := TorusMesh.new()
		var rr := 0.3 if h == 0.42 else 0.285
		tm.inner_radius = rr
		tm.outer_radius = rr + 0.03
		tm.rings = 20
		tm.ring_segments = 4
		tm.material = _iron_mat
		var ring := MeshInstance3D.new()
		ring.mesh = tm
		ring.position = p + Vector3(0.0, h, 0.0)
		add_child(ring)
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 0.85
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = p + Vector3(0.0, 0.425, 0.0)
	add_child(col)


func _crate(deg: float, y: float, size: float) -> void:
	var a := deg_to_rad(deg)
	var mi := _box_at(Vector3(size, size, size), a, 2.4, y + size * 0.5, _plank_mat)
	mi.rotate_object_local(Vector3.UP, 0.3)
	_box_col(self, Vector3(size, size, size), mi.transform)
