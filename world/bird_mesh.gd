extends RefCounted
## Malhas dos pássaros, feitas por código a partir da ficha de cada espécie
## (SPECIES em birds.gd). O pássaro olha para -Z, com +Y para cima e o centro
## do corpo na origem. Cada parte que se mexe é uma malha separada: corpo (com
## a cauda), cabeça (com o pescoço e o bico), as duas partes de cada asa
## (braço e mão), as asas fechadas e a perna.

const BirdShader := preload("res://world/bird.gdshader")

const SIDES := 12
## Tipo de superfície, guardado no alfa da cor (veja bird.gdshader).
const FEATHER := 1.0
const HORN := 0.5
const EYE := 0.0
## Estações da asa: ao longo da envergadura (braço, mão) e da corda.
const ARM_STEPS := 4
const HAND_STEPS := 8
const CHORD_STEPS := 6

static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = BirdShader
	return _mat


## Todas as malhas de uma espécie.
static func build(sp: Dictionary) -> Dictionary:
	var out := {}
	out.body = _body_mesh(sp)
	out.head = _head_mesh(sp, sp.head)
	if sp.has("head_fly"):
		out.head_fly = _head_mesh(sp, sp.head_fly)
	out.folded = _folded_mesh(sp)
	for side in [1.0, -1.0]:
		var key := "r" if side > 0.0 else "l"
		out["arm_" + key] = _wing_mesh(sp, side, false)
		out["hand_" + key] = _wing_mesh(sp, side, true)
	out.leg = _leg_mesh(sp)
	return out


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _commit(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, material())
	return mesh


# --- cores ---

## Cor de um anel de tubo: cima e baixo, com a divisa em `split` (-1 a 1).
static func _zone_color(sp: Dictionary, zone: String, cy: float) -> Color:
	var z: Array = sp.zones[zone]
	var split: float = z[2]
	var col: Color = (z[1] as Color).lerp(z[0], smoothstep(split - 0.2, split + 0.2, cy))
	col.a = z[3] if z.size() > 3 else FEATHER
	return col


## Manchas: [centro (x >= 0, espelhado), raio, cor, tipo].
static func _patch(col: Color, v: Vector3, patches: Array) -> Color:
	for p in patches:
		var d := Vector3(absf(v.x), v.y, v.z).distance_to(p[0])
		var r: float = p[1]
		var k := 1.0 - smoothstep(r * 0.7, r, d)
		if k > 0.0:
			var c: Color = col.lerp(p[2], k)
			c.a = p[3] if k > 0.5 else col.a
			col = c
	return col


## Cor de um ponto da asa ou da cauda. s: ao longo da envergadura (0 = raiz),
## c: ao longo da corda (0 = borda de ataque). zones: [s0, s1, c0, c1, cor].
static func _area_color(base: Color, zones: Array, s: float, c: float) -> Color:
	var col := base
	for z in zones:
		if s >= z[0] and s <= z[1] and c >= z[2] and c <= z[3]:
			col = z[4]
	col.a = FEATHER
	return col


# --- peças ---

## Tubo liso por uma linha de anéis. Cada anel: [centro, meia-largura,
## meia-altura, cores (SIDES cores, de cima, girando para +X)]. O "cima" de cada
## anel é perpendicular à linha, no plano que contém o eixo X.
static func _tube(st: SurfaceTool, rings: Array, origin := Vector3.ZERO, patches := []) -> void:
	var n := rings.size()
	var rows := []
	var cols := []
	for i in n:
		var r: Array = rings[i]
		var p: Vector3 = r[0]
		var t: Vector3 = (rings[mini(i + 1, n - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var side := (Vector3.RIGHT - t * t.dot(Vector3.RIGHT)).normalized()
		var up := side.cross(t)
		var row := []
		var crow := []
		for j in SIDES:
			var a := TAU * j / SIDES
			var v: Vector3 = p + side * sin(a) * r[1] + up * cos(a) * r[2]
			row.append(v - origin)
			crow.append(_patch(r[3][j], v, patches))
		rows.append(row)
		cols.append(crow)
	for i in n - 1:
		for j in SIDES:
			var j2 := (j + 1) % SIDES
			var q := [[rows[i][j], cols[i][j]], [rows[i + 1][j], cols[i + 1][j]],
				[rows[i + 1][j2], cols[i + 1][j2]], [rows[i][j2], cols[i][j2]]]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[k][1])
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(q[k][0])


## Anéis a partir dos pontos da ficha: [z, y, meia-largura, meia-altura, zona].
## Onde a zona muda, o anel é repetido, para a troca de cor ficar nítida.
static func _rings(sp: Dictionary, pts: Array) -> Array:
	var rings := []
	var last := ""
	for pt in pts:
		var p := Vector3(0.0, pt[1], pt[0])
		var zone: String = pt[4]
		if last != "" and zone != last:
			rings.append(_ring(sp, p, pt[2], pt[3], last))
		rings.append(_ring(sp, p, pt[2], pt[3], zone))
		last = zone
	return rings


static func _ring(sp: Dictionary, p: Vector3, w: float, h: float, zone: String) -> Array:
	var cols := []
	for j in SIDES:
		cols.append(_zone_color(sp, zone, cos(TAU * j / SIDES)))
	return [p, w, h, cols]


## Elipsoide (olhos). Ordem dos vértices: horário visto de fora.
static func _blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, origin := Vector3.ZERO) -> void:
	var seg := 8
	var lats := 5
	for j in lats:
		for i in seg:
			var q := []
			for d in [[0, 0], [0, 1], [1, 1], [1, 0]]:
				var lat := PI * float(j + d[1]) / lats
				var lon := TAU * float(i + d[0]) / seg
				q.append(c + Vector3(sin(lat) * cos(lon) * r.x, cos(lat) * r.y, sin(lat) * sin(lon) * r.z) - origin)
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(q[k])


## Lâmina fina (asa, cauda): grade de pontos grid[i][j] (i ao longo da envergadura
## ou da largura, j da frente para trás), com a face de cima e a de baixo.
## thick[i][j]: quanto a face de cima sobe; a de baixo sobe 30% disso (arqueada).
## flip inverte a ordem (lado esquerdo, espelhado).
static func _sheet(st: SurfaceTool, grid: Array, thick: Array, top: Array, under: Array, uvs: Array, flip: bool) -> void:
	var ni := grid.size()
	var nj: int = grid[0].size()
	for face in 2:
		var lift := 1.0 if face == 0 else 0.3
		var cols: Array = top if face == 0 else under
		st.set_smooth_group(1 + face)
		for i in ni - 1:
			for j in nj - 1:
				var ids := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
				var order := [0, 1, 2, 0, 2, 3]
				if (face == 1) != flip:
					order = [0, 2, 1, 0, 3, 2]
				for k in order:
					var a: int = ids[k][0]
					var b: int = ids[k][1]
					st.set_color(cols[a][b])
					st.set_uv(uvs[a][b])
					st.set_uv2(Vector2(1.0, 0.0))
					st.add_vertex(grid[a][b] + Vector3.UP * thick[a][b] * lift)
	st.set_smooth_group(0)


## Perfil de espessura da asa ao longo da corda (0 na borda de ataque e na de fuga).
static func _camber(c: float) -> float:
	return sin(PI * pow(c, 0.55))


# --- corpo e cauda ---

static func _body_mesh(sp: Dictionary) -> ArrayMesh:
	var st := _begin()
	_tube(st, _rings(sp, sp.body), Vector3.ZERO, sp.get("patches", []))
	_tail(st, sp.tail)
	return _commit(st)


## Cauda: leque achatado preso no fim do corpo. center/edge: comprimento das
## penas do meio e das de fora (edge > center = bifurcada; < = em cunha).
static func _tail(st: SurfaceTool, t: Dictionary) -> void:
	var nx := 8
	var nl := 6
	var grid := []
	var thick := []
	var top := []
	var under := []
	var uvs := []
	for i in nx + 1:
		var u := -1.0 + 2.0 * i / nx
		var length: float = lerpf(t.center, t.edge, pow(absf(u), 1.3))
		var g := []
		var th := []
		var tc := []
		var uc := []
		var uv := []
		for j in nl + 1:
			var f := float(j) / nl
			var half: float = lerpf(t.base, t.end, f)
			var z: float = t.z + f * length
			g.append(Vector3(u * half, t.y - f * length * t.tilt, z))
			th.append(t.thick * (1.0 - f * 0.8) * (1.0 - u * u * 0.6))
			tc.append(_area_color(t.top, t.get("zones", []), absf(u), f))
			uc.append(_area_color(t.under, t.get("zones_under", t.get("zones", [])), absf(u), f))
			uv.append(Vector2(u * 0.5 + 0.5, f))
		grid.append(g)
		thick.append(th)
		top.append(tc)
		under.append(uc)
		uvs.append(uv)
	_sheet(st, grid, thick, top, under, uvs, false)


## Meia-largura, meia-altura e altura do centro do corpo na posição z.
static func body_at(sp: Dictionary, z: float) -> Vector3:
	var pts: Array = sp.body
	# os pontos vão da cauda (z maior) para o peito
	if z >= pts[0][0]:
		return Vector3(pts[0][2], pts[0][3], pts[0][1])
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		if z <= a[0] and z >= b[0]:
			var k := inverse_lerp(a[0], b[0], z)
			return Vector3(lerpf(a[2], b[2], k), lerpf(a[3], b[3], k), lerpf(a[1], b[1], k))
	var l: Array = pts[-1]
	return Vector3(l[2], l[3], l[1])


# --- cabeça ---

static func _head_mesh(sp: Dictionary, hd: Dictionary) -> ArrayMesh:
	var st := _begin()
	var pivot: Vector3 = hd.pivot
	_tube(st, _rings(sp, hd.pts), pivot, sp.get("patches", []))
	for ex in hd.get("extras", []):
		var rings := []
		for pt in ex.pts:
			var cols := []
			for j in SIDES:
				cols.append(ex.color)
			rings.append([Vector3(0.0, pt[1], pt[0]), pt[2], pt[3], cols])
		_tube(st, rings, pivot)
	var eye: Vector3 = hd.eye[0]
	var r: float = hd.eye[1]
	var iris: Color = sp.get("iris", Color(0.12, 0.07, 0.04))
	iris.a = HORN
	var pupil := Color(0.02, 0.02, 0.02, EYE)
	for side in [1.0, -1.0]:
		var c := Vector3(eye.x * side, eye.y, eye.z)
		_blob(st, c, Vector3(r * 0.55, r, r), iris, pivot)
		_blob(st, c + Vector3(side * r * 0.3, 0.0, 0.0), Vector3(r * 0.4, r * 0.6, r * 0.6), pupil, pivot)
	return _commit(st)


# --- asas ---

## Borda de ataque (z, a partir do ombro) e corda na fração s da envergadura.
static func wing_outline(w: Dictionary, s: float) -> Vector2:
	var a: float = w.arm
	var lead: float = -w.root * 0.3
	if s <= a:
		var t := s / a
		return Vector2(lead - w.fwd * t, lerpf(w.root, w.wrist, t))
	var t := (s - a) / (1.0 - a)
	var le: float = lead - w.fwd + (w.fwd + w.sweep) * t * t
	var chord: float = w.tip + (w.wrist - w.tip) * pow(maxf(1.0 - pow(t, w.p), 0.0), w.q)
	return Vector2(le, chord)


## Onde fica o pulso (eixo da mão), a partir do ombro, no lado direito.
static func wrist_point(w: Dictionary) -> Vector3:
	var o := wing_outline(w, w.arm)
	return Vector3(w.arm * w.span, 0.0, o.x + o.y * 0.3)


static func _wing_mesh(sp: Dictionary, side: float, hand: bool) -> ArrayMesh:
	var w: Dictionary = sp.wing
	var st := _begin()
	var s0: float = w.arm if hand else 0.0
	var s1: float = 1.0 if hand else w.arm
	var steps := HAND_STEPS if hand else ARM_STEPS
	var origin := wrist_point(w) if hand else Vector3.ZERO
	origin.x *= side
	var grid := []
	var thick := []
	var top := []
	var under := []
	var uvs := []
	for i in steps + 1:
		var s := lerpf(s0, s1, float(i) / steps)
		var o := wing_outline(w, s)
		var g := []
		var th := []
		var tc := []
		var uc := []
		var uv := []
		for j in CHORD_STEPS + 1:
			var c := float(j) / CHORD_STEPS
			var z := o.x + o.y * c
			# pontas das penas da mão: borda de fuga em dente de serra
			if hand and j == CHORD_STEPS and i % 2 == 1:
				z -= w.get("notch", 0.0) * o.y
			# a asa curva um pouco para baixo na ponta
			var y: float = -w.get("droop", 0.04) * s * s * w.span
			g.append(Vector3(s * w.span * side, y, z) - origin)
			th.append(w.thick * (1.0 - 0.75 * s) * _camber(c))
			tc.append(_area_color(w.top, w.get("zones_top", []), s, c))
			uc.append(_area_color(w.under, w.get("zones_under", []), s, c))
			uv.append(Vector2(s, c))
		grid.append(g)
		thick.append(th)
		top.append(tc)
		under.append(uc)
		uvs.append(uv)
	_sheet(st, grid, thick, top, under, uvs, side < 0.0)
	return _commit(st)


## Asas fechadas, encostadas nos lados do corpo, com as pontas cruzando a cauda.
## A cor segue o desenho de cima da asa: a borda de cima é a de ataque (coberteiras)
## e a ponta de trás são as penas da mão.
static func _folded_mesh(sp: Dictionary) -> ArrayMesh:
	var w: Dictionary = sp.wing
	var fold: Dictionary = sp.fold
	var st := _begin()
	var z0: float = w.at.z - w.root * 0.25
	var n := 9
	for side in [1.0, -1.0]:
		var rings := []
		for i in n + 1:
			var f := float(i) / n
			var z: float = z0 + f * fold.len
			var b := body_at(sp, z)
			var h: float = fold.h * sin(PI * pow(f, 0.62)) + 0.0005
			var x: float = (b.x * fold.get("hug", 0.92) + fold.thick * 0.5) * side
			var y: float = b.z + b.y * fold.y - f * f * fold.get("drop", 0.0)
			var cols := []
			for j in SIDES:
				var a := TAU * j / SIDES
				var c := 0.5 - 0.5 * cos(a)
				cols.append(_area_color(w.top, w.get("zones_top", []), lerpf(0.1, 1.0, f), lerpf(0.15, 0.95, c * (1.0 - f * 0.5) + f * 0.5)))
			rings.append([Vector3(x, y, z), fold.thick * (1.0 - f * 0.7), h, cols])
		_tube(st, rings)
	return _commit(st)


# --- perna ---

## Perna com o pé, a partir do quadril (origem), apontando para -Y.
static func _leg_mesh(sp: Dictionary) -> ArrayMesh:
	var lg: Dictionary = sp.legs
	var st := _begin()
	var length: float = lg.len
	var r: float = lg.r
	var skin: Color = lg.color
	skin.a = HORN
	var feather := _zone_color(sp, sp.body[2][4], -1.0)
	var thigh: float = lg.thigh
	var ring := func(p: Vector3, rad: float, col: Color) -> Array:
		var cols := []
		for j in SIDES:
			cols.append(col)
		return [p, rad, rad, cols]
	# coxa com penas, e a canela fina
	_tube(st, [ring.call(Vector3(0, thigh * 0.6, 0), thigh * 0.3, feather), ring.call(Vector3(0, 0, 0), thigh, feather),
		ring.call(Vector3(0, -thigh * 0.9, 0.0), thigh * 0.55, feather), ring.call(Vector3(0, -thigh * 1.2, 0.0), r * 1.1, skin),
		ring.call(Vector3(0, -length + r, 0.0), r, skin), ring.call(Vector3(0, -length, 0.0), r * 0.6, skin)])
	var ankle := Vector3(0, -length + r * 0.5, 0.0)
	var toe: float = lg.toe
	var dirs := []
	if lg.get("zygo", false):
		dirs = [[-0.25, 1.0], [0.25, 1.0], [PI - 0.35, 0.8], [PI + 0.35, 0.8]]
	else:
		dirs = [[-0.5, 1.0], [0.0, 1.1], [0.5, 1.0], [PI, 0.4]]
	var tips := []
	for d in dirs:
		var dir := Vector3(sin(d[0]), 0.0, -cos(d[0]))
		var tip: Vector3 = ankle + dir * toe * d[1] + Vector3(0, -r * 0.4, 0)
		tips.append(tip)
		_tube(st, [ring.call(ankle, r * 0.8, skin), ring.call(ankle.lerp(tip, 0.6), r * 0.6, skin), ring.call(tip, r * 0.15, skin)])
	if lg.get("web", false):
		# membrana entre os dedos da frente (dos dois lados)
		var web: Color = lg.get("web_color", skin)
		web.a = HORN
		for k in 2:
			var a: Vector3 = tips[k]
			var b: Vector3 = tips[k + 1]
			var m := ankle + Vector3(0, -r * 0.3, 0)
			st.set_smooth_group(-1)
			for tri in [[m, a.lerp(m, 0.1), b.lerp(m, 0.1)], [m, b.lerp(m, 0.1), a.lerp(m, 0.1)]]:
				for v in tri:
					st.set_color(web)
					st.set_uv(Vector2.ZERO)
					st.set_uv2(Vector2.ZERO)
					st.add_vertex(v)
			st.set_smooth_group(0)
	return _commit(st)
