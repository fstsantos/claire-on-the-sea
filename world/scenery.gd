extends Node3D
## O cenário espalhado pela ilha: palmeiras, pedras (na praia, nas colinas e no
## fundo do mar), arbustos com hibiscos, corais com algas e o capim.
##
## Os lugares saem do sorteio da planta da ilha (island_plan.gd), e o cenário
## anota nela a contagem, as copas das palmeiras (poleiros) e as flores (para os
## beija-flores). Troncos e pedras ganham colisão num corpo só ("Solids").

const Terrain := preload("res://world/terrain.gd")
const Props := preload("res://world/props.gd")
const GrassShader := preload("res://world/grass.gdshader")

var _plan: RefCounted
var _rng: RandomNumberGenerator
var _solids: StaticBody3D


## Monta tudo, nesta ordem (a ordem gasta o sorteador da planta, e a ilha só sai
## igual se ela não mudar).
func build(plan: RefCounted) -> void:
	_plan = plan
	_rng = plan.rng
	_solids = StaticBody3D.new()
	_solids.name = "Solids"
	add_child(_solids)
	_build_palms()
	_build_rocks()
	_build_bushes()
	_build_corals()
	_build_grass()


func _height(x: float, z: float) -> float:
	return _plan.terrain.height(x, z)


func _add_collider(shape: Shape3D, xform: Transform3D) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xform
	_solids.add_child(col)


func _build_palms() -> void:
	var variants: Array[ArrayMesh] = []
	for i in 4:
		variants.append(Props.palm_mesh(_rng))
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.24
	trunk_shape.height = 3.0
	var spots: Array[Vector3] = []
	for i in 60:
		spots.append(_plan.spot(1.1, 5.0, 5.0, 110.0))
	for i in 4:
		spots.append(_plan.spot(0.55, 5.0, 4.0, 14.0, Terrain.ISLET_POS))
	for p in spots:
		if not p.is_finite():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = variants[_rng.randi() % variants.size()]
		mi.position = p - Vector3(0, 0.15, 0)
		mi.rotation.y = _rng.randf() * TAU
		var s := _rng.randf_range(0.85, 1.25)
		mi.scale = Vector3(s, s, s)
		add_child(mi)
		_plan.tally("Palmeiras")
		var crown: Vector3 = mi.transform * (mi.mesh.get_meta("crown") as Vector3)
		_plan.perches.append({"pos": crown + Vector3(0, 0.05, 0), "kind": "palm", "yaw": INF, "taken": false})
		_add_collider(trunk_shape, Transform3D(Basis.IDENTITY, p + Vector3(0, 1.5, 0)))


func _add_rock(mesh: ArrayMesh, p: Vector3, size: float) -> void:
	var scl := Vector3(size, size * _rng.randf_range(0.7, 1.2), size * _rng.randf_range(0.8, 1.3))
	var basis := Basis(Vector3.UP, _rng.randf() * TAU)
	var pos := p - Vector3(0, size * 0.2, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(basis.scaled_local(scl), pos)
	add_child(mi)
	_plan.tally("Pedras")
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var points := PackedVector3Array()
	for i in range(0, verts.size(), 11):
		points.append(verts[i] * scl)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_collider(shape, Transform3D(basis, pos))


func _build_rocks() -> void:
	var grey: Array[ArrayMesh] = []
	for i in 5:
		var tone := _rng.randf_range(0.3, 0.44)
		grey.append(Props.rock_mesh(_rng, Color(tone, tone * 0.97, tone * 0.93)))
	for i in 30:
		var p: Vector3 = _plan.spot(-1.3, 0.9, 3.0)
		if p.is_finite():
			_add_rock(grey[_rng.randi() % grey.size()], p, _rng.randf_range(0.4, 1.7))
	for i in 12:
		var p: Vector3 = _plan.spot(3.0, 20.0, 5.0)
		if p.is_finite():
			_add_rock(grey[_rng.randi() % grey.size()], p, _rng.randf_range(0.6, 2.2))
	for i in 26:
		var p: Vector3 = _plan.spot(-11.0, -2.0, 6.0)
		if p.is_finite():
			_add_rock(grey[_rng.randi() % grey.size()], p, _rng.randf_range(0.8, 2.8))


func _build_corals() -> void:
	var colors := [Color(1.0, 0.45, 0.5), Color(1.0, 0.62, 0.25), Color(0.7, 0.4, 0.9), Color(0.95, 0.85, 0.35), Color(0.3, 0.8, 0.7)]
	var variants: Array[ArrayMesh] = []
	for c in colors:
		variants.append(Props.rock_mesh(_rng, c, 1.0, 0.75, false))
	var weed_mat := Props.material(Color(0.1, 0.32, 0.16), 0.8)
	for i in 34:
		var center: Vector3 = _plan.spot(-9.0, -1.8, 5.0, 175.0)
		if not center.is_finite():
			continue
		for k in _rng.randi_range(3, 6):
			var off := Vector3(_rng.randf_range(-1.6, 1.6), 0.0, _rng.randf_range(-1.6, 1.6))
			var p := center + off
			p.y = _height(p.x, p.z)
			var mi := MeshInstance3D.new()
			mi.mesh = variants[_rng.randi() % variants.size()]
			var s := _rng.randf_range(0.25, 0.7)
			mi.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(s, s * _rng.randf_range(0.8, 1.8), s)), p + Vector3(0, s * 0.3, 0))
			add_child(mi)
			_plan.tally("Corais")
		for k in _rng.randi_range(2, 5):
			var off := Vector3(_rng.randf_range(-2.2, 2.2), 0.0, _rng.randf_range(-2.2, 2.2))
			var p := center + off
			p.y = _height(p.x, p.z)
			var h := _rng.randf_range(0.8, 2.0)
			_plan.tally("Algas")
			var weed := Props.cylinder(self, 0.01, 0.07, h, p + Vector3(0, h * 0.5, 0), weed_mat)
			weed.rotation = Vector3(_rng.randf_range(-0.2, 0.2), 0.0, _rng.randf_range(-0.2, 0.2))


func _build_bushes() -> void:
	var variants: Array[ArrayMesh] = []
	for i in 3:
		variants.append(Props.rock_mesh(_rng, Color(0.13, _rng.randf_range(0.24, 0.34), 0.09), 0.75, 0.35))
	# hibiscos em parte dos arbustos (sorteio à parte, para não mudar o resto do mundo)
	var flower_rng := RandomNumberGenerator.new()
	flower_rng.seed = 1807
	var flower_xf: Array[Transform3D] = []
	var flower_col: Array[Color] = []
	var palette := [Color(0.9, 0.08, 0.12), Color(0.98, 0.42, 0.58), Color(1.0, 0.36, 0.04), Color(0.99, 0.82, 0.2), Color(0.95, 0.2, 0.35)]
	for i in 70:
		var p: Vector3 = _plan.spot(1.9, 20.0, 2.5, 100.0)
		if not p.is_finite():
			continue
		var mi := MeshInstance3D.new()
		var variant := _rng.randi() % variants.size()
		mi.mesh = variants[variant]
		var s := _rng.randf_range(0.5, 1.3)
		mi.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(s, s * 0.9, s)), p + Vector3(0, s * 0.25, 0))
		add_child(mi)
		_plan.tally("Arbustos")
		if flower_rng.randf() < 0.45:
			var color: Color = palette[flower_rng.randi() % palette.size()]
			_add_flowers(mi, flower_rng, color, flower_xf, flower_col)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Props.hibiscus_mesh()
	mm.instance_count = flower_xf.size()
	for i in flower_xf.size():
		mm.set_instance_transform(i, flower_xf[i])
		mm.set_instance_custom_data(i, flower_col[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Flores"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_plan.counts["Flores"] = flower_xf.size()


## Põe de 3 a 6 flores na parte de cima do arbusto, viradas para fora.
func _add_flowers(bush: MeshInstance3D, rng: RandomNumberGenerator, color: Color, xforms: Array[Transform3D], colors: Array[Color]) -> void:
	var arrays := bush.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var xf := bush.transform
	var nbasis := xf.basis.inverse().transposed()
	var placed: Array[Vector3] = []
	var want := rng.randi_range(3, 6)
	for k in 40:
		if placed.size() >= want:
			break
		var i := rng.randi() % verts.size()
		var n := (nbasis * normals[i]).normalized()
		if n.y < 0.15:
			continue
		var p := xf * verts[i]
		var ok := true
		for q in placed:
			if q.distance_to(p) < 0.25:
				ok = false
		if not ok:
			continue
		placed.append(p)
		var up := n.lerp(Vector3.UP, 0.25).normalized()
		var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var bx := up.cross(ref).normalized()
		var basis := Basis(bx, up, bx.cross(up)).rotated(up, rng.randf() * TAU)
		var size := rng.randf_range(0.85, 1.2)
		xforms.append(Transform3D(basis.scaled_local(Vector3.ONE * size), p - n * 0.01))
		colors.append(color.lerp(Color.WHITE, rng.randf_range(0.0, 0.12)))
		_plan.flowers.append([p, n])


## Capim nas colinas e tufos esparsos na parte alta da praia, num único MultiMesh.
func _build_grass() -> void:
	var mesh := Props.grass_mesh(_rng)
	var mat := ShaderMaterial.new()
	mat.shader = GrassShader
	mesh.surface_set_material(0, mat)
	var xforms: Array[Transform3D] = []
	var centers := [[Vector2.ZERO, 108.0, 150000], [Terrain.ISLET_POS, 16.0, 2500]]
	for c in centers:
		var center: Vector2 = c[0]
		var radius: float = c[1]
		for i in c[2]:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * radius
			var x := center.x + cos(a) * r
			var z := center.y + sin(a) * r
			var h: float = _height(x, z)
			if h < 1.1 or _plan.in_clear_zone(x, z):
				continue
			var chance := 0.015 + 0.985 * smoothstep(1.8, 2.9, h)
			if _rng.randf() > chance:
				continue
			var s := _rng.randf_range(0.7, 1.5)
			var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(s, s * _rng.randf_range(0.7, 1.4), s))
			xforms.append(Transform3D(basis, Vector3(x, h - 0.03, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	_plan.counts["Tufos de capim"] = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
