extends RefCounted
## Construtores de malhas do cenário (palmeiras, pedras, nuvens...), tudo por código.


static func noise_texture(frequency: float, normal_map: bool, noise_seed := 0, bump := 6.0, octaves := 4, full_range := false) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.as_normal_map = normal_map
	tex.bump_strength = bump
	tex.generate_mipmaps = true
	tex.noise = noise
	if not normal_map and not full_range:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.55, 0.55))
		ramp.set_color(1, Color(1, 1, 1))
		tex.color_ramp = ramp
	return tex


## Material com textura e relevo de ruído projetados em 3 eixos (pedra, casca, areia).
static func rough_material(color: Color, scale: Vector3, bump := 1.0, roughness := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = noise_texture(0.012, false, 11)
	m.normal_enabled = true
	m.normal_texture = noise_texture(0.02, true, 12, 9.0)
	m.normal_scale = bump
	m.uv1_triplanar = true
	m.uv1_scale = scale
	m.roughness = roughness
	m.metallic_specular = 0.3
	return m


static func material(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


static var _trunk_mat: StandardMaterial3D
static var _leaf_mat: ShaderMaterial


static func trunk_material() -> StandardMaterial3D:
	if _trunk_mat == null:
		_trunk_mat = rough_material(Color(0.42, 0.33, 0.24), Vector3(1.5, 5.0, 1.5), 1.6, 0.95)
	return _trunk_mat


static func leaf_material() -> ShaderMaterial:
	if _leaf_mat == null:
		_leaf_mat = ShaderMaterial.new()
		_leaf_mat.shader = preload("res://world/leaf.gdshader")
	return _leaf_mat


## Palmeira: tronco curvo (superfície 0) e folhas arqueadas (superfície 1).
static func palm_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total_h := rng.randf_range(5.0, 7.5)
	var segments := 8
	var seg_h := total_h / segments
	var lean := rng.randf_range(0.15, 0.5)
	var p := Vector3.ZERO
	var b := Basis.IDENTITY
	for i in segments:
		var f0 := float(i) / segments
		var f1 := float(i + 1) / segments
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = lerpf(0.24, 0.13, f0) * 1.1
		cyl.top_radius = lerpf(0.24, 0.13, f1)
		cyl.height = seg_h * 1.04
		cyl.radial_segments = 8
		cyl.rings = 1
		b = Basis(Vector3.FORWARD, lean * pow(f1, 1.4))
		trunk.append_from(cyl, 0, Transform3D(b, p + b.y * seg_h * 0.5))
		p += b.y * seg_h
	for i in 3:
		var nut := SphereMesh.new()
		nut.radius = 0.14
		nut.height = 0.28
		nut.radial_segments = 8
		nut.rings = 4
		var a := i * TAU / 3.0 + rng.randf()
		trunk.append_from(nut, 0, Transform3D(Basis.IDENTITY, p + Vector3(cos(a) * 0.2, -0.22, sin(a) * 0.2)))
	var mesh := trunk.commit()

	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds := 15
	for k in fronds:
		var yaw := k * TAU / fronds + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var length := rng.randf_range(2.4, 3.3)
		var rise := rng.randf_range(0.3, 1.1)
		var droop := rng.randf_range(1.3, 2.2)
		var steps := 9
		var prev := []
		for s in steps + 1:
			var f := float(s) / steps
			var center := p + dir * (length * f) + Vector3.UP * (rise * sin(f * PI * 0.8) - droop * f * f)
			var width := 0.8 * sin(PI * clampf(f * 0.9 + 0.1, 0.0, 1.0))
			var sag := Vector3.UP * (-0.35 * width)
			var row := [center - side * width + sag, center, center + side * width + sag]
			if s > 0:
				var f_prev := float(s - 1) / steps
				for q in 2:
					var order := [[prev[q], q, f_prev], [row[q], q, f], [row[q + 1], q + 1, f], [prev[q], q, f_prev], [row[q + 1], q + 1, f], [prev[q + 1], q + 1, f_prev]]
					for v in order:
						leaves.set_uv(Vector2(v[1] * 0.5, v[2]))
						leaves.add_vertex(v[0])
			prev = row
	leaves.generate_normals()
	leaves.commit(mesh)
	# topo do tronco, onde as folhas nascem (as araras pousam ali)
	mesh.set_meta("crown", p)

	mesh.surface_set_material(0, trunk_material())
	mesh.surface_set_material(1, leaf_material())
	return mesh


## Pedra: uma esfera deformada por ruído em várias escalas, com textura e relevo.
## Com `textured` falso vira um volume liso de cor chapada (arbustos, corais).
static func rock_mesh(rng: RandomNumberGenerator, color: Color, flatten := 0.7, bump := 0.45, textured := true) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 22
	sphere.rings = 12
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.6
	noise.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in indices:
		var v := verts[i].normalized()
		var d := 1.0 + noise.get_noise_3dv(v * 1.4) * bump
		st.add_vertex(v * d * Vector3(1.0, flatten, 1.0))
	st.generate_normals()
	var mesh := st.commit()
	if textured:
		mesh.surface_set_material(0, rough_material(color, Vector3(0.6, 0.6, 0.6), 1.4))
	else:
		mesh.surface_set_material(0, material(color, 0.85))
	return mesh


## Flor de hibisco aberta, virada para +Y: 5 pétalas em concha e o pistilo
## amarelo no meio. COLOR.a = 1 onde a cor da flor (dado de cada instância)
## tinge a pétala; o pistilo fica com a cor própria.
static func hibiscus_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.075
	var rows := 4
	var cols := 4
	for k in 5:
		var a := k * TAU / 5.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var grid := []
		for i in rows + 1:
			var f := float(i) / rows
			var row := []
			for j in cols + 1:
				var u := float(j) / cols * 2.0 - 1.0
				var w := 0.048 * sin(PI * clampf(f * 0.85 + 0.12, 0.0, 1.0)) * (1.0 - 0.15 * f)
				# concha: a pétala sobe para fora e as bordas levantam um pouco
				var y := 0.03 * f * f + 0.012 * u * u * f + 0.004 * sin(f * 9.0 + u * 3.0)
				row.append(dir * (0.006 + f * length) + side * u * w + Vector3.UP * y)
			grid.append(row)
		for i in rows:
			for j in cols:
				var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
				for idx in [0, 2, 1, 0, 3, 2]:
					var c: Array = q[idx]
					var f := float(c[0]) / rows
					# garganta escura no meio da flor
					var throat := 1.0 - smoothstep(0.0, 0.35, f)
					st.set_color(Color(1.0, 1.0, 1.0, 1.0).lerp(Color(0.35, 0.05, 0.08, 0.4), throat))
					st.add_vertex(grid[c[0]][c[1]])
	# pistilo
	var stem := CylinderMesh.new()
	stem.top_radius = 0.003
	stem.bottom_radius = 0.004
	stem.height = 0.06
	stem.radial_segments = 5
	stem.rings = 1
	var tip := SphereMesh.new()
	tip.radius = 0.008
	tip.height = 0.016
	tip.radial_segments = 6
	tip.rings = 3
	var lean := Basis(Vector3.RIGHT, 0.35)
	for part in [[stem, Transform3D(lean, lean * Vector3(0, 0.03, 0)), Color(0.95, 0.85, 0.75, 0.6)],
			[tip, Transform3D(lean, lean * Vector3(0, 0.062, 0)), Color(0.98, 0.78, 0.1, 0.0)]]:
		var arrays: Array = (part[0] as PrimitiveMesh).get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var xf: Transform3D = part[1]
		for i in arrays[Mesh.ARRAY_INDEX]:
			st.set_color(part[2])
			st.add_vertex(xf * verts[i])
	st.generate_normals()
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/flower.gdshader")
	mesh.surface_set_material(0, mat)
	return mesh


## Tufo de capim: várias lâminas finas (um triângulo cada). UV.y vai da base (0) à ponta (1).
static func grass_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var yaw := rng.randf() * TAU
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var base := Vector3(rng.randf_range(-0.28, 0.28), 0.0, rng.randf_range(-0.28, 0.28))
		var h := rng.randf_range(0.22, 0.5)
		var w := rng.randf_range(0.012, 0.022)
		var tip := base + Vector3.UP * h + dir * rng.randf_range(0.05, 0.22)
		for v in [[base - side * w, 0.0], [tip, 1.0], [base + side * w, 0.0]]:
			st.set_uv(Vector2(0.5, v[1]))
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()


static func cloud_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var puffs := rng.randi_range(4, 7)
	for i in puffs:
		var s := SphereMesh.new()
		var r := rng.randf_range(9.0, 18.0)
		s.radius = r
		s.height = r * 1.1
		s.radial_segments = 12
		s.rings = 6
		var pos := Vector3(rng.randf_range(-26.0, 26.0), rng.randf_range(-2.0, 3.0), rng.randf_range(-10.0, 10.0))
		st.append_from(s, 0, Transform3D(Basis.IDENTITY, pos))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1)
	mat.disable_fog = true
	mesh.surface_set_material(0, mat)
	return mesh


static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func cylinder(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 12
	m.rings = 1
	m.material = mat
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi


## Píer de madeira com colisão. O +Z local aponta para o mar.
static func pier(length: float, deck_y: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var wood := rough_material(Color(0.5, 0.43, 0.34), Vector3(0.8, 0.8, 3.0), 1.2)
	var dark := rough_material(Color(0.3, 0.25, 0.2), Vector3(0.8, 0.8, 3.0), 1.2)
	var width := 2.6
	var plank := 0.5
	var count := int(length / plank)
	for i in count:
		var shade := wood if i % 3 != 0 else dark
		box(body, Vector3(width, 0.1, plank - 0.04), Vector3(0.0, deck_y - 0.05, (i + 0.5) * plank), shade)
	for side in [-1.0, 1.0]:
		box(body, Vector3(0.14, 0.14, length), Vector3(side * (width * 0.5 - 0.1), deck_y - 0.17, length * 0.5), dark)
		var z := 1.0
		while z < length + 0.1:
			cylinder(body, 0.11, 0.13, 7.0, Vector3(side * (width * 0.5 - 0.05), deck_y - 3.1, z), dark)
			z += 5.0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.3, length)
	col.shape = shape
	col.position = Vector3(0.0, deck_y - 0.15, length * 0.5)
	body.add_child(col)
	return body


const UMBRELLA_RIBS := 8
const UMBRELLA_R := 1.5
const UMBRELLA_DROP := 0.5


## Guarda-sol de praia: 8 gomos de pano estampado, varetas, tirantes, corredor
## na haste e articulação para inclinar a parte de cima.
static func umbrella() -> Node3D:
	var root := Node3D.new()
	var metal := material(Color(0.86, 0.86, 0.84), 0.35)
	metal.metallic = 0.7
	var plastic := material(Color(0.95, 0.95, 0.93), 0.5)
	var navy := material(Color(0.07, 0.17, 0.33), 0.6)

	# haste de baixo (fincada na areia) e articulação
	cylinder(root, 0.024, 0.03, 1.85, Vector3(0, 0.63, 0), metal)
	cylinder(root, 0.04, 0.04, 0.1, Vector3(0, 1.0, 0), navy)  # trava de altura
	var hinge := Node3D.new()
	hinge.position = Vector3(0, 1.55, 0)
	hinge.rotation.z = 0.16
	root.add_child(hinge)
	var knuckle := MeshInstance3D.new()
	var ks := SphereMesh.new()
	ks.radius = 0.04
	ks.height = 0.08
	ks.material = navy
	knuckle.mesh = ks
	hinge.add_child(knuckle)

	# haste de cima e o topo
	var top_y := 0.85
	cylinder(hinge, 0.02, 0.02, top_y, Vector3(0, top_y * 0.5, 0), metal)
	var canopy := Node3D.new()
	canopy.position = Vector3(0, top_y, 0)
	hinge.add_child(canopy)

	var cloth := MeshInstance3D.new()
	cloth.mesh = _umbrella_cloth()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/umbrella.gdshader")
	cloth.material_override = mat
	canopy.add_child(cloth)

	# ponteira e coroa no topo
	cylinder(canopy, 0.05, 0.06, 0.05, Vector3(0, 0.02, 0), navy)
	var finial := MeshInstance3D.new()
	var fs := SphereMesh.new()
	fs.radius = 0.035
	fs.height = 0.07
	fs.material = plastic
	finial.mesh = fs
	finial.position = Vector3(0, 0.08, 0)
	canopy.add_child(finial)

	# varetas por baixo do pano, tirantes até o corredor e ponteiras
	var runner_y := -0.62
	cylinder(canopy, 0.04, 0.04, 0.12, Vector3(0, runner_y, 0), plastic)
	cylinder(canopy, 0.045, 0.045, 0.06, Vector3(0, -0.04, 0), plastic)  # cubo das varetas
	for i in UMBRELLA_RIBS:
		var a := TAU * i / UMBRELLA_RIBS
		var prev := _rib_point(a, 0.04) + Vector3(0, -0.04, 0)
		for k in range(1, 9):
			var cur := _rib_point(a, UMBRELLA_R * k / 8.0) + Vector3(0, -0.018, 0)
			rod(canopy, prev, cur, 0.009, metal)
			prev = cur
		var tip := MeshInstance3D.new()
		var ts := SphereMesh.new()
		ts.radius = 0.018
		ts.height = 0.036
		ts.material = plastic
		tip.mesh = ts
		tip.position = prev
		canopy.add_child(tip)
		var joint := _rib_point(a, UMBRELLA_R * 0.55) + Vector3(0, -0.02, 0)
		var base := Vector3(cos(a) * 0.04, runner_y + 0.04, sin(a) * 0.04)
		rod(canopy, base, joint, 0.007, metal)

	return root


## Canga estendida na areia (1,1 x 1,8 m, com franjas nas pontas). ground(x, z)
## dá a altura da areia no espaço local da canga, para o pano acompanhar o chão.
static func canga(ground: Callable) -> MeshInstance3D:
	var w := 1.1
	var l := 1.8
	var fringe := 0.07
	var nx := 12
	var nz := 22
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for k in nz + 3:
		# linha 0 e a última são a ponta das franjas
		var v: float
		if k == 0:
			v = -fringe / l
		elif k == nz + 2:
			v = 1.0 + fringe / l
		else:
			v = float(k - 1) / nz
		var row := []
		for j in nx + 1:
			var u := float(j) / nx
			var x := (u - 0.5) * w
			var z := (v - 0.5) * l
			# pano fino: dobrinhas suaves e uma ponta meio levantada pelo vento
			var y: float = ground.call(x, z) + 0.012
			y += 0.008 * sin(x * 9.0 + z * 4.0) * sin(z * 6.5)
			if v > 0.85 and u > 0.7:
				y += 0.05 * pow((v - 0.85) / 0.2, 2.0) * (u - 0.7) / 0.3
			row.append([Vector3(x, y, z), Vector2(u, v)])
		grid.append(row)
	for k in grid.size() - 1:
		for j in nx:
			var q := [grid[k][j], grid[k][j + 1], grid[k + 1][j + 1], grid[k + 1][j]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_uv(q[idx][1])
				st.add_vertex(q[idx][0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/canga.gdshader")
	mat.set_shader_parameter("size", Vector2(w, l))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Ponto da vareta no ângulo a, à distância r do centro (curva do guarda-sol).
static func _rib_point(a: float, r: float) -> Vector3:
	var y := -UMBRELLA_DROP * pow(r / UMBRELLA_R, 1.5)
	return Vector3(cos(a) * r, y, sin(a) * r)


## Cilindro de a até b.
static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var dir := b - a
	var mi := cylinder(parent, radius, radius, dir.length(), (a + b) * 0.5, mat)
	(mi.mesh as CylinderMesh).radial_segments = 6
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up))
	return mi


## Pano: cada gomo é a corda reta entre duas varetas, cedendo um pouco no meio,
## com um babado recortado em ondinhas na borda.
static func _umbrella_cloth() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nt := 10
	var nr := 14
	var nh := 3
	for i in UMBRELLA_RIBS:
		var a0 := TAU * i / UMBRELLA_RIBS
		var a1 := TAU * (i + 1) / UMBRELLA_RIBS
		var grid := []
		for k in nr + 1 + nh:
			var row := []
			for j in nt + 1:
				var t := float(j) / nt
				var pos: Vector3
				var v: float
				if k <= nr:
					var r := UMBRELLA_R * k / nr
					pos = _rib_point(a0, r).lerp(_rib_point(a1, r), t)
					pos.y -= 0.07 * (r / UMBRELLA_R) * sin(PI * t)
					v = float(k) / nr
				else:
					var h := float(k - nr) / nh
					var edge := _rib_point(a0, UMBRELLA_R).lerp(_rib_point(a1, UMBRELLA_R), t)
					edge.y -= 0.07 * sin(PI * t)
					var flat := Vector3(edge.x, 0, edge.z).normalized()
					var depth := 0.1 + 0.05 * sin(PI * fmod(t * 2.0, 1.0))
					pos = edge + flat * 0.02 * h + Vector3(0, -depth * h, 0)
					v = 1.0 + 0.15 * h
				row.append([pos, Vector2(i + clampf(t, 0.001, 0.999), v)])
			grid.append(row)
		for k in grid.size() - 1:
			for j in nt:
				var q := [grid[k][j], grid[k][j + 1], grid[k + 1][j + 1], grid[k + 1][j]]
				for idx in [0, 2, 1, 0, 3, 2]:
					st.set_uv(q[idx][1])
					st.add_vertex(q[idx][0])
	st.generate_normals()
	return st.commit()
