extends Node3D
## Cardumes de peixes coloridos nadando em roda perto do fundo.
## (Os pássaros ficam em birds.gd.)

var _fish: Array = []
var school_centers: Array[Vector3] = []
var _t := 0.0


## Oito cardumes em lugares sorteados na planta da ilha (island_plan.gd), perto
## do fundo, entre 2,5 e 9 m de profundidade.
func populate(plan: RefCounted) -> void:
	var colors := [Color(1.0, 0.55, 0.15), Color(0.95, 0.85, 0.2), Color(0.3, 0.7, 1.0), Color(1.0, 0.4, 0.55)]
	for i in 8:
		var p: Vector3 = plan.spot(-9.0, -2.5, 12.0, 170.0)
		if p.is_finite():
			add_school(p + Vector3(0, 1.2, 0), 9, colors[i % colors.size()])


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	return m


func add_school(center: Vector3, count: int, color: Color) -> void:
	school_centers.append(center)
	var mat := _mat(color)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.25
	for i in count:
		var fish := Node3D.new()
		var body := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.1
		bm.height = 0.2
		bm.radial_segments = 8
		bm.rings = 4
		bm.material = mat
		body.mesh = bm
		body.scale = Vector3(0.45, 0.8, 1.7)
		fish.add_child(body)
		var tail := MeshInstance3D.new()
		var tm := PrismMesh.new()
		tm.size = Vector3(0.16, 0.14, 0.02)
		tm.material = mat
		tail.mesh = tm
		tail.rotation = Vector3(PI * 0.5, 0.0, PI * 0.5)
		tail.position = Vector3(0.0, 0.0, 0.2)
		fish.add_child(tail)
		add_child(fish)
		_fish.append({
			"node": fish, "tail": tail, "center": center,
			"radius": randf_range(1.5, 4.0), "speed": randf_range(0.35, 0.6),
			"phase": randf() * TAU, "height": randf_range(-0.5, 0.6),
		})


func fish_count() -> int:
	return _fish.size()


func clear_fish() -> int:
	var n := _fish.size()
	for f in _fish:
		f.node.queue_free()
	_fish.clear()
	school_centers.clear()
	return n


func _process(delta: float) -> void:
	_t += delta
	for f in _fish:
		var a: float = f.phase + _t * f.speed
		var c: Vector3 = f.center
		var r: float = f.radius
		var node: Node3D = f.node
		node.position = c + Vector3(cos(a) * r, f.height + sin(a * 3.0) * 0.15, sin(a) * r)
		node.rotation.y = -a + PI
		f.tail.rotation.y = sin(_t * 9.0 + f.phase) * 0.5
