extends Node3D
## O farol abandonado: o que o tempo deixou dentro dos três andares.
##  - Teias de aranha velhas (world/cobweb.gdshader) nos cantos do teto com a
##    parede, embaixo dos degraus, nos cantos das janelinhas, na luminária e presas nos móveis: entre os raios do timão, dos barris de rum e
##    de pólvora até a escada, entre a mesa e o banquinho, embaixo da
##    escrivaninha, na corda da rede e nos baús, e no corrimão da escada. Fios soltos pendurados do
##    teto balançam com o ar, e em cada andar uma aranhazinha sobe e desce no fio.
##  - Poeira: pó acumulado no chão junto da parede (world/floor_dust.gdshader) e
##    grãos de pó flutuando no ar. O pó por cima dos móveis é pintado nos vértices
##    por uma segunda passada nos materiais do interior (world/dust_overlay.gdshader).
##  - Paredes e teto: umidade escorrida embaixo das janelinhas, mofo no rodapé,
##    reboco descascado mostrando a pedra, com rachaduras, e manchas de
##    infiltração no teto (decalques com textura feita por código).
##  - Coisas largadas: folhas secas e areia (world/sand_drift.gdshader) que
##    entraram pela porta, cogumelos no canto úmido, um ninho abandonado com
##    casca de ovo numa janelinha, ampulheta com a areia toda embaixo, tocos de
##    vela derretidos, páginas do diário caídas no chão, uma garrafa quebrada e
##    um buraco de rato.
## As peças sólidas entram nas malhas do interior (mesmos materiais), por isso
## build() roda antes de o interior fechar as malhas.

const WebShader := preload("res://world/cobweb.gdshader")
const FloorDustShader := preload("res://world/floor_dust.gdshader")
const SandShader := preload("res://world/sand_drift.gdshader")

const R := 3.0          # raio de dentro da parede
const RW := R - 0.016   # onde prender coisas na parede (os gomos são retos: no meio ficam a R·cos 5°)
const WAX := Color(0.93, 0.88, 0.74)
const BLACK := Color(0.08, 0.07, 0.07)
const LEAVES := [Color(0.55, 0.38, 0.16), Color(0.45, 0.3, 0.13), Color(0.66, 0.52, 0.26), Color(0.36, 0.24, 0.12)]

var _it          # o interior (lighthouse_interior.gd)
var _lh          # o farol (lighthouse.gd)
var _fh := 4.5
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _web := SurfaceTool.new()
var _webs := 0
## Janelinhas: [grau inicial, grau final, y de baixo, y de cima, y da escada
## embaixo], tudo em y absoluto.
var _windows: Array = []
var _spiders: Array = []
var _time := 0.0


func build(interior, lh) -> void:
	_it = interior
	_lh = lh
	_fh = lh.FLOOR_H
	_rng.seed = 4511
	_noise.seed = 4511
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.05
	_web.begin(Mesh.PRIMITIVE_TRIANGLES)
	_find_windows()
	for k in int(lh.FLIGHTS):
		var y := k * _fh
		_ceiling_webs(k, y)
		_stair_webs(k, y)
		_strands(k, y)
		_floor_dust(k, y)
		_motes(y)
	_window_webs()
	_rail_webs()
	_furniture_webs()
	_walls()
	_things()
	var mi := MeshInstance3D.new()
	mi.name = "Teias"
	mi.mesh = _web.commit()
	var mat := ShaderMaterial.new()
	mat.shader = WebShader
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_spiders_build(mat)


func _process(delta: float) -> void:
	_time += delta
	for sp in _spiders:
		# desce devagar, para um pouco e sobe de novo, girando no fio
		var w: float = sp.speed * _time + sp.phase
		var t := 0.5 - 0.5 * cos(w)
		t = t * t * (3.0 - 2.0 * t)
		var drop: float = lerpf(sp.lo, sp.hi, t)
		var body: Node3D = sp.body
		body.position = sp.anchor - Vector3.UP * drop
		body.rotation.y = 0.6 * sin(_time * 0.37 + sp.phase)
		var thread: Node3D = sp.thread
		thread.scale = Vector3(1.0, drop, 1.0)


# ---------------------------------------------------------------- lugares

func _p(deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a) * r, y, sin(a) * r)


func _wall(deg: float) -> Basis:
	return Basis(Vector3.UP, -deg_to_rad(deg) - PI * 0.5)


## Altura do teto do andar k, medida do piso dele (embaixo da laje de cima).
func _ceil(k: int) -> float:
	var top: bool = k + 1 == int(_lh.FLIGHTS)
	return _fh - (_lh.DECK_T if top else _lh.SLAB_T)


## Parte de baixo do degrau s de um lance, medida do piso do andar.
func _under(s: int) -> float:
	return (s + 0.5) * _fh / _lh.STEPS - _lh.STEP_T


## As mesmas janelinhas que lighthouse.gd abre na parede.
func _find_windows() -> void:
	var row_h: float = _lh.WALL_TOP / _lh.ROWS
	var seg: float = 360.0 / _lh.SEGS
	for f in int(_lh.FLIGHTS):
		for deg in [50.0, 150.0, 295.0]:
			var i := int(deg / seg)
			var yc: float = f * _fh + _fh * deg / 360.0 + 1.45
			var j := int(yc / row_h)
			if j + 1 >= _lh.ROWS - 1:
				continue
			_windows.append([i * seg, (i + 1) * seg, (j - 1) * row_h, (j + 1) * row_h, f * _fh + _fh * deg / 360.0])


func _window(floor_k: int, deg: float) -> Array:
	for w in _windows:
		if is_equal_approx(w[0], deg) and int(floor(w[2] / _fh)) == floor_k:
			return w
	return []


# ---------------------------------------------------------------- teias

## Teia em leque presa no canto hub; a borda é um fio de a até b, caído um pouco
## para o canto. A malha leva o desenho no UV (veja cobweb.gdshader).
func _fan(hub: Vector3, a: Vector3, b: Vector3, sag := 0.45) -> void:
	var n := (a - hub).cross(b - hub)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var sd := fmod(_webs * 0.6180339 + 0.13, 1.0)
	_webs += 1
	var ns := 12
	var nt := 6
	var ctrl := ((a + b) * 0.5).lerp(hub, sag)
	var rim: Array[Vector3] = []
	var width := 0.0
	for i in ns + 1:
		var s := float(i) / ns
		var p := a.lerp(ctrl, s).lerp(ctrl.lerp(b, s), s)
		if i > 0:
			width += p.distance_to(rim[i - 1])
		rim.append(p)
	var length := hub.distance_to(rim[ns >> 1])
	var belly := 0.07 * length
	var grid := []
	for i in ns + 1:
		var s := float(i) / ns
		var row: Array[Vector3] = []
		for j in nt + 1:
			var t := float(j) / nt
			row.append(hub.lerp(rim[i], t) + n * belly * sin(PI * t) * sin(PI * s))
		grid.append(row)
	var size := Vector2(width, length)
	var col := Color(sd, 0.0, 0.0)
	for i in ns:
		for j in nt:
			var s0 := float(i) / ns
			var s1 := float(i + 1) / ns
			var t0 := float(j) / nt
			var t1 := float(j + 1) / nt
			if j > 0:
				_web_tri([grid[i][j], grid[i + 1][j], grid[i + 1][j + 1]],
						[Vector2(s0, t0), Vector2(s1, t0), Vector2(s1, t1)], size, col, n)
			_web_tri([grid[i][j], grid[i + 1][j + 1], grid[i][j + 1]],
					[Vector2(s0, t0), Vector2(s1, t1), Vector2(s0, t1)], size, col, n)


func _web_tri(v: Array, uv: Array, size: Vector2, col: Color, n: Vector3) -> void:
	for i in 3:
		_web.set_color(col)
		_web.set_normal(n)
		_web.set_uv(uv[i])
		_web.set_uv2(size)
		_web.add_vertex(v[i])


## Fio solto pendurado de top: duas fitas cruzadas, a ponta de baixo balança.
func _strand(top: Vector3, length: float) -> void:
	var w := 0.014
	var col := Color(_rng.randf(), 1.0, 0.0)
	var size := Vector2(w, length)
	for d in [Vector3.RIGHT, Vector3.BACK]:
		var side: Vector3 = d * w * 0.5
		var bot := top - Vector3.UP * length
		var n: Vector3 = d.cross(Vector3.UP)
		_web_tri([top - side, top + side, bot + side], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)], size, col, n)
		_web_tri([top - side, bot + side, bot - side], [Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)], size, col, n)


## Teia esticada na quina entre o teto (ou a parte de baixo de um degrau) e a
## parede: o centro fica na quina, uma ponta corre pelo teto (ao longo da quina
## e um pouco para dentro) e a outra desce pela parede. Assim a teia fica de
## frente para o meio da torre, e não de lado, como uma barbatana.
## side: +1 abre para os ângulos maiores, -1 para os menores.
func _corner(deg: float, top: float, along: float, inward: float, back: float, drop: float, side: float) -> void:
	var a := rad_to_deg(along / R) * side
	var b := rad_to_deg(back / R) * side
	_fan(_p(deg, RW, top - 0.006), _p(deg + a, R - inward, top - 0.005), _p(deg - b, RW, top - drop))


## Cantos do teto com a parede. O teto só existe de 0° a 175° perto da parede
## (de 175° a 360° fica o vão da escada).
func _ceiling_webs(k: int, y: float) -> void:
	var c := y + _ceil(k)
	var spots: Array = [[30.0, 88.0, 165.0], [15.0, 100.0, 142.0], [40.0, 68.0, 168.0]][k]
	for deg in spots:
		var along := _rng.randf_range(0.65, 0.95)
		var back := _rng.randf_range(0.35, 0.5)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		if deg + rad_to_deg(along / R) > 172.0:
			side = -1.0
		elif deg - rad_to_deg(back / R) > 172.0:
			side = 1.0
		_corner(deg, c, along, _rng.randf_range(0.3, 0.5), back, _rng.randf_range(0.5, 0.75), side)
		if _rng.randf() < 0.7:
			_strand(_p(deg + side * 4.0, R - 0.2, c - 0.05), _rng.randf_range(0.1, 0.3))
	# a luminária (120°): da ponta do braço de ferro até a parede
	_fan(_p(123.0, RW, y + 3.62), _p(120.6, 2.72, y + 3.6), _p(127.0, RW, y + 3.2), 0.3)


## Embaixo dos degraus, na quina com a parede: a teia corre por baixo do próprio
## degrau e desce pela parede embaixo dele (sem encostar no degrau de antes).
func _stair_webs(k: int, y: float) -> void:
	var da: float = 360.0 / _lh.STEPS
	var picks: Array = [[4, 13, 15, 20], [5, 10, 14, 19], [3, 11, 16, 21]][k]
	for s in picks:
		var under: float = y + _under(s)
		var a0: float = s * da + 2.0
		var drop := minf(_rng.randf_range(0.35, 0.55), under - y - 0.1)
		if drop < 0.15:
			continue
		_fan(_p(a0, RW, under - 0.006), _p(a0 + 11.0, R - _rng.randf_range(0.2, 0.35), under - 0.005),
				_p(a0 + 6.0, RW, under - drop))
		if _rng.randf() < 0.6:
			_strand(_p(a0 + 8.0, R - 0.25, under - 0.03), _rng.randf_range(0.08, 0.25))


## No corrimão de dentro da escada: entre o corrimão e um balaústre.
func _rail_webs() -> void:
	var rail_r: float = _lh.STAIR_R0 + 0.07
	var da: float = 360.0 / _lh.STEPS
	for e in [[0, 5], [0, 16], [1, 8], [1, 19], [2, 4], [2, 13]]:
		var y: float = e[0] * _fh
		var am: float = (e[1] + 0.5) * da
		var top := func(deg: float) -> float: return y + _fh * deg / 360.0 + 0.95 - 0.03
		_fan(_p(am, rail_r, top.call(am)), _p(am + 9.0, rail_r, top.call(am + 9.0)),
				_p(am, rail_r, top.call(am) - _rng.randf_range(0.3, 0.42)), 0.35)


## Canto de cima de cada janelinha, entre o lintel e o batente.
func _window_webs() -> void:
	for w in _windows:
		var a0: float = w[0]
		var top: float = w[3]
		_fan(_p(a0 + 0.4, 3.1, top - 0.008), _p(a0 + 4.6, 3.05, top - 0.008), _p(a0 + 0.4, 3.04, top - 0.25), 0.3)


func _furniture_webs() -> void:
	# --- térreo
	# entre os raios do timão (248°, a 1,45 m), perto do cubo
	var base := Transform3D(_wall(248.0), _p(248.0, 2.83, 1.45))
	var xf := base * Transform3D(Basis(Vector3.BACK, 0.12), Vector3.ZERO)
	for k in [1, 4]:
		var t0: float = PI * 0.5 + TAU * k / 8.0
		var t1 := t0 + TAU / 8.0
		var tm := (t0 + t1) * 0.5
		_fan(xf * Vector3(cos(tm) * 0.12, sin(tm) * 0.12, 0.0),
				xf * Vector3(cos(t0 + 0.1) * 0.25, sin(t0 + 0.1) * 0.25, 0.0),
				xf * Vector3(cos(t1 - 0.1) * 0.25, sin(t1 - 0.1) * 0.25, 0.0), 0.12)
	# barris de rum embaixo da escada (116° e 130°): uma teia de um barril ao
	# outro presa no degrau de cima, e outra do canto do degrau 7 até o barril
	_fan(_p(124.0, 2.4, _under(8) - 0.006), _p(119.0, 2.4, 0.86), _p(128.0, 2.4, 0.86), 0.3)
	_fan(_p(108.0, RW, _under(7) - 0.006), _p(114.0, 2.5, 0.86), _p(104.0, RW, 0.5))
	# entre a mesa-barril e o banquinho de 238°
	var tc := _p(205.0, 0.95, 0.022)
	var dir := Vector3(cos(deg_to_rad(238.0)), 0.0, sin(deg_to_rad(238.0)))
	var perp := Vector3.UP.cross(dir)
	_fan(tc + dir * 0.36 + Vector3.UP * 0.685, tc + dir * 0.66 + perp * 0.06 + Vector3.UP * 0.43,
			tc + dir * 0.3 - perp * 0.05 + Vector3.UP * 0.22, 0.3)
	# --- 1º andar
	var y1 := _fh
	# embaixo da escrivaninha (138°): no fundo e do lado
	var desk := Transform3D(_wall(138.0), _p(138.0, 2.42, y1))
	_fan(desk * Vector3(-0.42, 0.69, -0.19), desk * Vector3(-0.02, 0.695, -0.21), desk * Vector3(-0.42, 0.28, -0.19))
	_fan(desk * Vector3(0.45, 0.69, 0.17), desk * Vector3(0.45, 0.69, -0.17), desk * Vector3(0.45, 0.3, 0.17))
	# na corda da rede, junto do gancho do teto
	var axis := _p(70.0, 1.0, 0.0)
	var side := Vector3.UP.cross(axis)
	var hook := axis * 1.55 + Vector3.UP * (y1 + _fh - 0.25)
	var ring := axis * 1.15 + Vector3.UP * (y1 + 1.04)
	var down := (ring - hook).normalized()
	_fan(hook - Vector3.UP * 0.012 + side * 0.02, hook + down * 0.42 + side * 0.012, hook - Vector3.UP * 0.01 + side * 0.4 + axis * 0.12)
	# do baú (100°) até o canto do degrau 6
	_fan(_p(97.0, RW, y1 + _under(6) - 0.006), _p(104.0, 2.55, y1 + 0.42), _p(92.0, RW, y1 + 0.55))
	# --- 2º andar
	var y2 := _fh * 2.0
	# no vão entre os dois barris de pólvora (82° e 95°), do chão até a boca
	_fan(_p(88.5, 2.5, y2 + 0.03), _p(86.3, 2.5, y2 + 0.44), _p(90.7, 2.5, y2 + 0.44), 0.25)
	# do barril de 95° até o canto do degrau 6
	_fan(_p(97.0, RW, y2 + _under(6) - 0.006), _p(104.0, 2.6, y2 + _under(6) - 0.005), _p(93.0, 2.4, y2 + 0.455))
	# no baú do tesouro (125°): entre a tampa aberta e a beirada da caixa
	var chest := Transform3D(_wall(125.0), _p(125.0, 2.4, y2))
	_fan(chest * Vector3(-0.385, 0.365, -0.22), chest * Vector3(-0.385, 0.72, -0.3), chest * Vector3(-0.33, 0.365, 0.02), 0.3)


## Fios soltos pendurados do teto.
func _strands(k: int, y: float) -> void:
	var c := y + _ceil(k)
	var made := 0
	while made < 7:
		var deg := _rng.randf_range(0.0, 360.0)
		var r := _rng.randf_range(0.3, 2.85)
		if r > 1.6 and (deg > 172.0 or deg < 3.0):
			continue          # vão da escada: aí não tem teto
		if r > 2.2 and absf(deg - 120.0) < 12.0:
			continue          # a luminária
		_strand(_p(deg, r, c - 0.004), _rng.randf_range(0.12, 0.55))
		made += 1


# ---------------------------------------------------------------- aranhas

## Uma aranhazinha por andar, pendurada no fio, descendo e subindo devagar.
func _spiders_build(web_mat: ShaderMaterial) -> void:
	var y1 := _fh
	var axis := _p(70.0, 1.0, 0.0)
	var hook := axis * 1.55 + Vector3.UP * (y1 + _fh - 0.25)
	var down := (axis * 1.15 + Vector3.UP * (y1 + 1.04) - hook).normalized()
	var spots := [
		[_p(127.0, 2.55, _ceil(0) - 0.005), 0.5, 1.4],
		[hook + down * 0.3 + Vector3.UP.cross(axis) * 0.03, 0.2, 0.75],
		[_p(128.0, 2.05, _fh * 2.0 + _ceil(2) - 0.005), 0.7, 1.6],
	]
	var thread_mat := web_mat.duplicate() as ShaderMaterial
	thread_mat.set_shader_parameter("sway", 0.0)
	var body_mesh := _spider_mesh()
	var thread_mesh := _thread_mesh()
	for i in spots.size():
		var e: Array = spots[i]
		var root := Node3D.new()
		root.name = "Aranha%d" % (i + 1)
		add_child(root)
		var thread := MeshInstance3D.new()
		thread.mesh = thread_mesh
		thread.material_override = thread_mat
		thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		thread.position = e[0]
		root.add_child(thread)
		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		root.add_child(body)
		_spiders.append({"anchor": e[0], "lo": e[1], "hi": e[2], "body": body, "thread": thread,
				"speed": 0.21 + 0.05 * i, "phase": 1.7 * i})


## Fio de 1 m para baixo (a escala em Y dá o comprimento).
func _thread_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.01
	var size := Vector2(w, 1.0)
	var col := Color(0.5, 1.0, 0.0)
	for d in [Vector3.RIGHT, Vector3.BACK]:
		var side: Vector3 = d * w * 0.5
		var bot := Vector3.DOWN
		var n: Vector3 = d.cross(Vector3.UP)
		for v in [[-side, Vector2(0, 0)], [side, Vector2(1, 0)], [bot + side, Vector2(1, 1)],
				[-side, Vector2(0, 0)], [bot + side, Vector2(1, 1)], [bot - side, Vector2(0, 1)]]:
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(v[1])
			st.set_uv2(size)
			st.add_vertex(v[0])
	return st.commit()


## Aranha de uns 7 cm de pata a pata: abdômen, cabeça, oito pernas dobradas.
func _spider_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color(0.07, 0.055, 0.05)
	_ellipsoid(st, Vector3(0, 0.004, 0.012), Vector3(0.014, 0.012, 0.017), dark)
	_ellipsoid(st, Vector3(0, 0.0, -0.01), Vector3(0.008, 0.007, 0.009), dark)
	for e in [Vector3(-0.003, 0.003, -0.018), Vector3(0.003, 0.003, -0.018)]:
		_ellipsoid(st, e, Vector3(0.0017, 0.0017, 0.0017), Color(0.5, 0.45, 0.4))
	for sx in [-1.0, 1.0]:
		for i in 4:
			var z := -0.014 + i * 0.006
			var a := deg_to_rad(-55.0 + i * 36.0)
			var out := Vector3(sx * cos(a) * 0.5 + sx * 0.5, 0.0, sin(a) * 0.7).normalized()
			var hip := Vector3(sx * 0.006, 0.0, z)
			var knee := hip + out * 0.018 + Vector3.UP * 0.014
			var foot := knee + out * 0.022 - Vector3.UP * 0.02
			_tube(st, hip, knee, 0.0013, dark)
			_tube(st, knee, foot, 0.001, dark)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.45
	mesh.surface_set_material(0, mat)
	return mesh


func _ellipsoid(st: SurfaceTool, c: Vector3, radii: Vector3, col: Color) -> void:
	var rings := 6
	var segs := 10
	var pt := func(i: int, j: int) -> Array:
		var th := PI * i / rings
		var ph := TAU * j / segs
		var u := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		return [c + u * radii, (u / radii).normalized()]
	for i in rings:
		for j in segs:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal(q[k][1])
				st.add_vertex(q[k][0])


func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := d.cross(x)
	var sides := 5
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var n0 := x * cos(a0) + z * sin(a0)
		var n1 := x * cos(a1) + z * sin(a1)
		for v in [[a, n0], [b, n0], [b, n1], [a, n0], [b, n1], [a, n1]]:
			st.set_color(col)
			st.set_normal(v[1])
			st.add_vertex(v[0] + v[1] * r)


# ---------------------------------------------------------------- poeira

## Pó acumulado no chão, mais grosso junto da parede. Nos andares de cima o piso
## só existe de 0° a 175° perto da parede (o resto é o vão da escada).
func _floor_dust(k: int, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0 := 1.9
	var r1 := R + 0.02
	var a0 := 292.0 if k == 0 else 0.0
	var a1 := 608.0 if k == 0 else 175.0
	var n := int((a1 - a0) / 3.0)
	for i in n:
		var b0 := a0 + (a1 - a0) * i / n
		var b1 := a0 + (a1 - a0) * (i + 1) / n
		var q := [_p(b0, r0, y + 0.005), _p(b1, r0, y + 0.005), _p(b1, r1, y + 0.005), _p(b0, r1, y + 0.005)]
		for j in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[j])
	var mi := MeshInstance3D.new()
	mi.name = "Po%d" % k
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FloorDustShader
	mat.set_shader_parameter("r_in", r0)
	mat.set_shader_parameter("r_wall", R)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Grãos de pó flutuando devagar no ar de um andar.
func _motes(y: float) -> void:
	var p := GPUParticles3D.new()
	p.name = "Graos"
	p.amount = 110
	p.lifetime = 18.0
	p.preprocess = 18.0
	p.position = Vector3(0.0, y + 2.1, 0.0)
	p.visibility_aabb = AABB(Vector3(-3.0, -2.2, -3.0), Vector3(6.0, 4.4, 6.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 2.6
	pm.emission_ring_inner_radius = 0.0
	pm.emission_ring_height = 3.8
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.004
	pm.initial_velocity_max = 0.025
	pm.gravity = Vector3(0.0, -0.003, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.01
	pm.turbulence_influence_max = 0.03
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.011, 0.011)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.95, 0.9, 0.8, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.22, 0.18)
	var dot := GradientTexture2D.new()
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	dot.gradient = g
	mat.albedo_texture = dot
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


# ---------------------------------------------------------------- paredes e teto

func _walls() -> void:
	var streak := _tex(96, 160, _streak_px)
	var mold := _tex(256, 128, _mold_px)
	var peel := _tex(192, 192, _peel_px)
	var ring := _tex(128, 128, _ring_px)
	# umidade escorrida embaixo de cada janelinha
	# (sem descer até os degraus que passam embaixo)
	for w in _windows:
		var drip := minf(0.72, w[2] - w[4] - 0.14)
		_wall_decal(streak, (w[0] + w[1]) * 0.5, w[2] - 0.01 - drip * 0.5, Vector2(0.5, drip))
	# mofo no rodapé: [graus, andar]
	# (nos andares de cima o chão só encosta na parede de 0° a 175°)
	for e in [[88.0, 0], [325.0, 0], [82.0, 1], [150.0, 1], [65.0, 2], [168.0, 2]]:
		_wall_decal(mold, e[0], e[1] * _fh + 0.3, Vector2(1.2, 0.6))
	# reboco descascado com rachaduras: [graus, andar, altura do meio]
	for e in [[25.0, 0, 3.0], [322.0, 0, 1.9], [75.0, 1, 3.2], [330.0, 1, 1.6], [18.0, 2, 3.0], [232.0, 2, 1.3]]:
		_wall_decal(peel, e[0], e[1] * _fh + e[2], Vector2(0.95, 0.95))
	# infiltração no teto: [graus, raio, andar, tamanho]
	for e in [[60.0, 0.9, 0, 1.3], [30.0, 2.3, 0, 0.9], [200.0, 0.7, 1, 1.2], [110.0, 2.2, 1, 0.8],
			[300.0, 1.0, 2, 1.3], [70.0, 2.4, 2, 0.9]]:
		var k: int = e[2]
		var d := Decal.new()
		d.texture_albedo = ring
		d.size = Vector3(e[3], 0.12, e[3])
		d.position = _p(e[0], e[1], k * _fh + _ceil(k))
		d.basis = Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, _rng.randf() * TAU)
		d.upper_fade = 0.1
		d.lower_fade = 0.1
		d.normal_fade = 0.3
		add_child(d)


## Decalque na parede curva: centro no ângulo deg e na altura yc.
func _wall_decal(tex: Texture2D, deg: float, yc: float, size: Vector2) -> void:
	var d := Decal.new()
	d.texture_albedo = tex
	d.size = Vector3(size.x, 0.16, size.y)
	var a := deg_to_rad(deg)
	var x := Vector3(-sin(a), 0.0, cos(a))
	var up := Vector3(-cos(a), 0.0, -sin(a))
	d.basis = Basis(x, up, x.cross(up))
	d.position = _p(deg, R + 0.01, yc)
	d.upper_fade = 0.1
	d.lower_fade = 0.1
	d.normal_fade = 0.3
	add_child(d)


func _tex(w: int, h: int, px: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, px.call(x, y, w, h))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


## Umidade: mancha molhada no alto (embaixo do peitoril) e escorridos para baixo,
## cada um de um comprimento, com a linha de sal mais escura na ponta.
func _streak_px(x: int, y: int, w: int, h: int) -> Color:
	var u := (x + 0.5) / w
	var v := (y + 0.5) / h
	var drip := 0.3 + 0.62 * (0.5 + 0.5 * _noise.get_noise_1d(x * 9.0))
	var power := 0.5 + 0.5 * _noise.get_noise_1d(x * 3.0 + 300.0)
	var a := 0.0
	if v < drip:
		a = (0.18 + 0.4 * power) * (1.0 - _ss(drip - 0.15, drip, v))
		a += 0.3 * (1.0 - _ss(0.0, 0.025, absf(v - drip + 0.03)))
	a = maxf(a, 0.55 * (1.0 - _ss(0.0, 0.2 + 0.06 * _noise.get_noise_1d(x * 5.0 + 70.0), v)))
	a *= 1.0 - _ss(0.28, 0.5, absf(u - 0.5))
	var col := Color(0.42, 0.34, 0.2).lerp(Color(0.3, 0.33, 0.2), 1.0 - v)
	col.a = clampf(a, 0.0, 0.7)
	return col


## Mofo: manchas verde-escuras subindo do rodapé, em nuvens, com a auréola
## amarelada da umidade em volta e colônias redondas soltas mais acima.
func _mold_px(x: int, y: int, w: int, h: int) -> Color:
	var u := (x + 0.5) / w
	var v := (y + 0.5) / h
	var n := _noise.get_noise_2d(x * 0.9, y * 0.9) + 0.45 * _noise.get_noise_2d(x * 2.6 + 90.0, y * 2.6)
	var level := n + 1.3 * v - 0.75 - 0.5 * absf(u - 0.5)
	var body := _ss(0.0, 0.18, level)
	var halo := _ss(-0.28, -0.02, level) * (1.0 - body)
	var dots := _ss(0.5, 0.62, _noise.get_noise_2d(x * 3.2 + 400.0, y * 3.2)) * _ss(0.3, 0.7, v)
	var col := Color(0.16, 0.19, 0.12).lerp(Color(0.3, 0.33, 0.2), _ss(0.0, 0.3, 0.3 - level))
	var a := maxf(body * 0.78, dots * 0.6)
	if halo * 0.3 > a:
		col = Color(0.55, 0.47, 0.28)
		a = halo * 0.3
	a *= 1.0 - _ss(0.35, 0.5, absf(u - 0.5))
	a *= 1.0 - _ss(0.85, 1.0, 1.0 - v)
	col.a = clampf(a, 0.0, 0.85)
	return col


## Reboco que caiu: aparece a pedra com as juntas, a borda do reboco fazendo
## sombra, uma auréola encardida em volta e rachaduras saindo do buraco.
func _peel_px(x: int, y: int, w: int, h: int) -> Color:
	var c := Vector2((x + 0.5) / w - 0.5, (y + 0.5) / h - 0.5)
	var r := c.length()
	var n := _noise.get_noise_2d(x * 1.1, y * 1.1)
	var d := r + 0.16 * n
	if d < 0.24:
		# pedra: fiadas com as juntas desencontradas
		var row := floori(y / 14.0)
		var bx := fposmod(x + (row % 2) * 13.0, 26.0)
		var by := fposmod(float(y), 14.0)
		var joint := minf(minf(bx, 26.0 - bx), minf(by, 14.0 - by))
		var stone := Color(0.6, 0.55, 0.48) * (0.85 + 0.15 * _noise.get_noise_2d(x * 6.0, y * 6.0))
		stone = stone.lerp(Color(0.32, 0.29, 0.25), 1.0 - _ss(0.6, 1.8, joint))
		stone = stone.lerp(Color(0.3, 0.26, 0.2), _ss(0.17, 0.24, d) * 0.75)
		stone.a = 1.0
		return stone
	var a := 0.0
	var col := Color(0.62, 0.58, 0.5)
	if d < 0.4:
		a = 0.22 * (1.0 - _ss(0.25, 0.4, d))
	var crack := absf(_noise.get_noise_2d(x * 2.4 + 500.0, y * 2.4))
	var reach := 1.0 - _ss(0.3, 0.5, r)
	if crack < 0.03 and reach > 0.0:
		a = maxf(a, 0.85 * reach * (1.0 - crack / 0.03))
		col = Color(0.2, 0.17, 0.14)
	col.a = clampf(a, 0.0, 0.9)
	return col


## Infiltração no teto de tábuas: o miolo molhado mais escuro e anéis claros
## de sal onde a água secou, uma vez depois da outra.
func _ring_px(x: int, y: int, w: int, h: int) -> Color:
	var c := Vector2((x + 0.5) / w - 0.5, (y + 0.5) / h - 0.5)
	var d := c.length() * 2.0 + 0.1 * _noise.get_noise_2d(x * 0.7, y * 0.7) + 0.03 * _noise.get_noise_2d(x * 3.0, y * 3.0)
	var col := Color(0.12, 0.08, 0.05)
	var a := 0.35 * (1.0 - _ss(0.3, 0.75, d))
	for rr in [0.8, 0.63, 0.45]:
		var line := 1.0 - _ss(0.0, 0.035, absf(d - rr))
		if line * 0.4 > a:
			col = Color(0.62, 0.56, 0.46)
			a = line * 0.4
	col.a = clampf(a, 0.0, 0.6) * (1.0 - _ss(0.85, 0.95, d))
	return col


# ---------------------------------------------------------------- coisas largadas

func _things() -> void:
	# o que entrou pela porta e os cogumelos são recentes: material sem pó ("fresh")
	_leaves_and_sand()
	_mushrooms(88.0, 0.0)
	var w: Array = _window(1, 50.0)
	if not w.is_empty():
		_nest(_p(55.0, 3.17, w[2]))
	var desk := Transform3D(_wall(138.0), _p(138.0, 2.42, _fh))
	_hourglass(desk * Vector3(-0.44, 0.74, 0.15), desk.basis)
	for e in [[0, 50.0], [2, 50.0]]:
		var ww: Array = _window(e[0], e[1])
		if not ww.is_empty():
			_candle_stub(_p(e[1] + 3.0, 3.13, ww[2]))
	_candle_stub(_p(176.0, 2.3, _fh * 2.0))
	_pages(_fh)
	_broken_bottle(_p(333.0, 1.95, 0.0))
	_mousehole(345.0)


func _leaves_and_sand() -> void:
	var st: SurfaceTool = _it._s("fresh")
	for i in 34:
		var deg := _rng.randf_range(250.0, 292.0)
		var r := _rng.randf_range(1.5, 2.95)
		if i >= 24:
			deg = _rng.randf_range(215.0, 320.0)
			r = _rng.randf_range(0.4, 1.5)
		_leaf(st, _p(deg, r, 0.026 if r < 1.3 else 0.008), _rng.randf() * TAU, _rng.randf_range(0.07, 0.11), LEAVES[i % LEAVES.size()])
	# areia trazida pelo vento pela porta, em línguas com marolas
	# (world/sand_drift.gdshader), num retângulo da soleira para dentro
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := [Vector3(-1.1, 0.006, -3.7), Vector3(1.1, 0.006, -3.7), Vector3(1.1, 0.006, -1.4), Vector3(-1.1, 0.006, -1.4)]
	for j in [0, 1, 2, 0, 2, 3]:
		st2.set_normal(Vector3.UP)
		st2.add_vertex(q[j])
	var mi := MeshInstance3D.new()
	mi.name = "Areia"
	mi.mesh = st2.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SandShader
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Folha seca caída: nervura no meio, bordas enroladas para cima.
func _leaf(st: SurfaceTool, pos: Vector3, yaw: float, length: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var curl := _rng.randf_range(0.2, 0.6)
	var n := 6
	var pt := func(t: float, side: float) -> Vector3:
		var wdt := pow(sin(PI * t), 0.8) * length * 0.32
		var lx := (t - 0.5) * length
		var lz := side * wdt
		var ly := curl * wdt * wdt / (length * 0.32) * absf(side) + 0.01 * sin(PI * t) * 0.3
		return pos + b * Vector3(lx, ly, lz)
	var c := col * _rng.randf_range(0.85, 1.1)
	c.a = 1.0
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		for side in [-1.0, 1.0]:
			_it._quad(st, [pt.call(t0, 0.0), pt.call(t1, 0.0), pt.call(t1, side), pt.call(t0, side)],
					[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], c)
	# talo
	_it._rod("fresh", pos + b * Vector3(-length * 0.5, 0.002, 0.0), pos + b * Vector3(-length * 0.72, 0.004, 0.0), 0.0012, c * 0.8, 4)


## Cogumelos no canto úmido, rente à parede.
func _mushrooms(deg: float, y: float) -> void:
	for i in 7:
		var d := deg + _rng.randf_range(-2.4, 2.4)
		var r := R - _rng.randf_range(0.06, 0.2)
		var pos := _p(d, r, y)
		var hgt := _rng.randf_range(0.025, 0.065)
		var cap := _rng.randf_range(0.013, 0.028)
		var tilt := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.25))
		var xf := Transform3D(tilt, pos)
		_it._lathe("fresh", [Vector2(0, 0), Vector2(cap * 0.3, 0), Vector2(cap * 0.24, hgt), Vector2(0, hgt)], xf, Color(0.86, 0.81, 0.69), 8)
		_it._lathe("fresh", [Vector2(0, hgt - 0.003), Vector2(cap, hgt - 0.002), Vector2(cap * 0.92, hgt + cap * 0.35),
				Vector2(cap * 0.5, hgt + cap * 0.62), Vector2(0, hgt + cap * 0.68)], xf,
				Color(0.6, 0.45, 0.28).lerp(Color(0.74, 0.62, 0.42), _rng.randf()), 12)


## Ninho abandonado no peitoril: gravetos em roda, fundo escuro e casca de ovo.
func _nest(c: Vector3) -> void:
	for i in 48:
		var a0 := _rng.randf() * TAU
		var a1 := a0 + _rng.randf_range(0.5, 1.1)
		var r0 := _rng.randf_range(0.055, 0.09)
		var h0 := _rng.randf_range(0.004, 0.05)
		var p0 := c + Vector3(cos(a0) * r0, h0, sin(a0) * r0)
		var p1 := c + Vector3(cos(a1) * (r0 + _rng.randf_range(-0.015, 0.015)), h0 + _rng.randf_range(-0.012, 0.012), sin(a1) * (r0 + _rng.randf_range(-0.015, 0.015)))
		var col := Color(0.42, 0.32, 0.2).lerp(Color(0.6, 0.48, 0.3), _rng.randf())
		_it._rod("wood", p0, p1, 0.0024, col, 4)
	_it._sphere("matte", c + Vector3.UP * 0.012, 1.0, Color(0.3, 0.23, 0.15), 10, Vector3(0.065, 0.018, 0.065))
	var shell := [Vector2(0, 0), Vector2(0.008, 0.001), Vector2(0.013, 0.006), Vector2(0.015, 0.013), Vector2(0.0145, 0.017)]
	_it._lathe("matte", shell, Transform3D(Basis(Vector3.RIGHT, 0.3), c + Vector3(0.01, 0.022, -0.012)), Color(0.82, 0.88, 0.86), 10)
	_it._lathe("matte", shell, Transform3D(Basis(Vector3.BACK, 2.6), c + Vector3(-0.02, 0.04, 0.015)), Color(0.82, 0.88, 0.86), 10)


## Ampulheta parada: a areia toda já caiu.
func _hourglass(pos: Vector3, b: Basis) -> void:
	var xf := Transform3D(b, pos)
	for yy in [0.0, 0.152]:
		_it._lathe("wood", [Vector2(0, 0), Vector2(0.046, 0), Vector2(0.046, 0.012), Vector2(0, 0.012)],
				xf * Transform3D(Basis(), Vector3(0, yy, 0)), Color(0.4, 0.26, 0.15), 14)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var o := Vector3(cos(a) * 0.038, 0.0, sin(a) * 0.038)
		_it._rod("wood", xf * (o + Vector3.UP * 0.012), xf * (o + Vector3.UP * 0.152), 0.0045, Color(0.42, 0.28, 0.16), 6)
	_it._lathe("matte", [Vector2(0, 0.013), Vector2(0.026, 0.014), Vector2(0.018, 0.03), Vector2(0.006, 0.042), Vector2(0, 0.044)],
			xf, Color(0.8, 0.7, 0.5), 12)
	_it._lathe("glass", [Vector2(0, 0.012), Vector2(0.028, 0.014), Vector2(0.031, 0.038), Vector2(0.022, 0.066),
			Vector2(0.004, 0.082), Vector2(0.022, 0.098), Vector2(0.031, 0.126), Vector2(0.028, 0.15), Vector2(0, 0.152)],
			xf, Color(0.82, 0.86, 0.85, 0.3), 14)


## Toco de vela derretido até quase o fim, com a poça de cera endurecida.
func _candle_stub(pos: Vector3) -> void:
	var h := _rng.randf_range(0.018, 0.035)
	_it._sphere("matte", pos, 1.0, WAX * 0.96, 12, Vector3(0.04, 0.005, 0.034), Basis(Vector3.UP, _rng.randf() * TAU))
	_it._lathe("matte", [Vector2(0, 0), Vector2(0.014, 0), Vector2(0.013, h), Vector2(0.006, h + 0.004), Vector2(0, h + 0.003)],
			Transform3D(Basis(), pos), WAX, 10)
	for i in 3:
		var a := _rng.randf() * TAU
		_it._sphere("matte", pos + Vector3(cos(a) * 0.014, h * 0.5, sin(a) * 0.014), 1.0, WAX, 6, Vector3(0.005, h * 0.45, 0.005))
	_it._rod("matte", pos + Vector3.UP * (h + 0.002), pos + Vector3(0.002, h + 0.012, 0.0), 0.0012, BLACK, 4)


## Páginas do diário caídas no chão da cabine.
func _pages(y: float) -> void:
	var tex: ImageTexture = _it._image(64, 84, _page_px)
	for e in [[150.0, 1.85, 0.6], [127.0, 1.55, 2.2], [163.0, 1.45, 4.0]]:
		_it._plane(tex, _p(e[0], e[1], y + 0.007), Vector2(0.15, 0.2), e[2])


## Página velha: papel queimado nas bordas e linhas de tinta desbotada.
func _page_px(p: Vector2) -> Color:
	var col: Color = _it._parchment(p, Vector2(64, 84))
	var line := fposmod(p.y - 10.0, 7.0)
	var row := floori((p.y - 10.0) / 7.0)
	var ln := 50.0 - 18.0 * absf(sin(row * 2.3))
	if p.y > 10.0 and p.y < 76.0 and p.x > 8.0 and p.x < 8.0 + ln and line < 1.4:
		if _noise.get_noise_2d(p.x * 9.0, row * 40.0) > -0.25:
			col = col.lerp(Color(0.22, 0.15, 0.1), 0.55)
	return col


## Garrafa quebrada: cacos de vidro espalhados e o gargalo.
func _broken_bottle(c: Vector3) -> void:
	var st: SurfaceTool = _it._s("glass")
	var col := Color(0.16, 0.44, 0.2, 0.62)
	for i in 9:
		var p := c + Vector3(_rng.randf_range(-0.14, 0.14), 0.007, _rng.randf_range(-0.14, 0.14))
		var a := _rng.randf() * TAU
		var s := _rng.randf_range(0.012, 0.03)
		var v := [p + Vector3(cos(a), 0, sin(a)) * s, p + Vector3(cos(a + 2.2), 0.004, sin(a + 2.2)) * s * 0.8,
				p + Vector3(cos(a + 4.0), 0, sin(a + 4.0)) * s * 1.1]
		_it._tri(st, v[0], v[1], v[2], Vector3.UP, Vector3.UP, Vector3.UP, col)
	var neck := Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, PI * 0.5), c + Vector3(0.05, 0.016, 0.02))
	_it._lathe("glass", [Vector2(0.016, 0.0), Vector2(0.015, 0.04), Vector2(0.012, 0.06), Vector2(0.014, 0.064), Vector2(0.0, 0.066)],
			neck, col, 10)


## Buraco de rato no rodapé.
func _mousehole(deg: float) -> void:
	var st: SurfaceTool = _it._s("matte")
	var a := deg_to_rad(deg)
	var inward := Vector3(-cos(a), 0.0, -sin(a))
	var tang := Vector3(-sin(a), 0.0, cos(a))
	var base := _p(deg, R * cos(deg_to_rad(5.0)) - 0.003, 0.0)
	var arch := func(f: float, grow: float) -> Vector3:
		return base + tang * cos(f) * 0.06 * grow + Vector3.UP * sin(f) * 0.085 * grow
	var n := 14
	for i in n:
		var f0 := PI * i / n
		var f1 := PI * (i + 1) / n
		_it._tri(st, base, arch.call(f0, 1.0), arch.call(f1, 1.0), inward, inward, inward, Color(0.03, 0.025, 0.02))
		_it._quad(st, [arch.call(f0, 1.0) - inward * 0.0005, arch.call(f0, 1.2) - inward * 0.0005,
				arch.call(f1, 1.2) - inward * 0.0005, arch.call(f1, 1.0) - inward * 0.0005],
				[inward, inward, inward, inward], Color(0.5, 0.45, 0.39))
