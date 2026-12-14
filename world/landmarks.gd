extends Node3D
## As construções da ilha: o píer, a cabana, o farol, a mansão da sereia no fundo
## do mar e o guarda-sol com a canga no ponto de partida da Claire.
##
## Cada uma anota na planta da ilha (island_plan.gd) o que os outros vão usar:
## lugares do /tp, áreas sem vegetação, poleiros e obstáculos dos pássaros e o
## desenho visto de cima para o minimapa.

const Terrain := preload("res://world/terrain.gd")
const Props := preload("res://world/props.gd")
const Hut := preload("res://world/hut.gd")
const MermaidHouse := preload("res://world/mermaid_house.gd")
const Lighthouse := preload("res://world/lighthouse.gd")

## Onde a Claire começa: na praia, olhando o mar.
var spawn: Vector3
## Ponta do píer (a última concha fica lá).
var pier_end: Vector3
var lighthouse: StaticBody3D
var mermaid: Node3D


## Monta tudo, nesta ordem (a ordem gasta o sorteador da planta, e a ilha só sai
## igual se ela não mudar). `sun` vai para o farol; `sea_level` é a altura da
## água, para a mansão da sereia.
func build(plan: RefCounted, sun: DirectionalLight3D, sea_level: float) -> void:
	var terrain: StaticBody3D = plan.terrain
	spawn = plan.beach_point(0.0, 1.0)
	plan.reserve(spawn)
	pier_end = _build_pier(plan, 0.45)
	plan.places["inicio"] = spawn
	plan.places["pier"] = pier_end
	plan.places["ilhota"] = Vector3(Terrain.ISLET_POS.x, terrain.height(Terrain.ISLET_POS.x, Terrain.ISLET_POS.y), Terrain.ISLET_POS.y)
	plan.places["centro"] = Vector3(0.0, terrain.height(0.0, 0.0), 0.0)
	plan.counts["Píer"] = 1
	_build_hut(plan)
	_build_lighthouse(plan, sun)
	_build_mermaid_house(plan, sea_level)
	plan.counts["Guarda-sol"] = 1
	_build_umbrella(plan)


func _build_pier(plan: RefCounted, angle: float) -> Vector3:
	var deck_y := 0.95
	var start: Vector3 = plan.beach_point(angle, deck_y + 0.05)
	var length := 46.0
	var pier := Props.pier(length, deck_y)
	pier.name = "Pier"
	pier.position = Vector3(start.x, 0.0, start.z)
	pier.rotation.y = angle
	add_child(pier)
	var along := Vector2(sin(angle), cos(angle)) * length * 0.5
	plan.map_shapes.append({"rect": [Vector2(start.x, start.z) + along, 1.3, length * 0.5, angle],
		"color": Color(0.55, 0.4, 0.25), "edge": Color(0.27, 0.18, 0.11)})
	var dir := Vector3(sin(angle), 0.0, cos(angle))
	var i := 0.0
	while i < length:
		plan.reserve(start + dir * i)
		i += 4.0
	# topo dos postes (Props.pier: a 1,25 m do meio, a cada 5 m, 40 cm acima do deque)
	for side in [-1.0, 1.0]:
		var z := 1.0
		while z < length + 0.1:
			plan.perches.append({"pos": pier.transform * Vector3(side * 1.25, deck_y + 0.42, z), "kind": "post",
				"yaw": 0.9 + plan.rng.randf_range(-0.25, 0.25), "taken": false})
			z += 5.0
	return start + dir * (length - 1.5) + Vector3(0, deck_y - start.y, 0)


## Cabana de madeira e folhas perto do meio da ilha, no trecho mais plano.
func _build_hut(plan: RefCounted) -> void:
	var terrain: StaticBody3D = plan.terrain
	var hut := Hut.new()
	var x := -14.0
	var z := -13.0
	plan.bird_obstacles.append([Vector3(x, terrain.height(x, z), z), 7.0, 8.0])
	var body := hut.build(terrain, x, z)
	add_child(body)
	plan.map_shapes.append({"rect": [Vector2(x, z + 0.95), 3.3, 3.75, 0.0],
		"color": Color(0.66, 0.55, 0.34), "edge": Color(0.3, 0.22, 0.12)})
	var door := hut.entrance()
	plan.places["casa"] = door
	plan.counts["Cabana"] = 1
	plan.keep_clear(x, z + 0.8, 6.8)
	plan.keep_clear(door.x, door.z - 1.5, 3.0)


## Farol na beira da praia, à esquerda de quem olha o mar a partir do início,
## com a porta virada para o meio da ilha.
func _build_lighthouse(plan: RefCounted, sun: DirectionalLight3D) -> void:
	var terrain: StaticBody3D = plan.terrain
	var angle := -0.68
	var dir := Vector2(sin(angle), cos(angle))
	var r := 140.0
	while r > 0.0 and terrain.shore_distance(dir.x * r, dir.y * r) > -12.0:
		r -= 0.25
	var x := dir.x * r
	var z := dir.y * r
	lighthouse = Lighthouse.new()
	lighthouse.name = "Farol"
	lighthouse.sun = sun
	lighthouse.build(terrain, x, z, atan2(x, z))
	add_child(lighthouse)
	plan.map_shapes.append({"disk": [Vector2(x, z), 4.8], "color": Color(0.95, 0.95, 0.93), "edge": Color(0.1, 0.1, 0.12)})
	plan.map_shapes.append({"disk": [Vector2(x, z), 3.0], "color": Color(0.78, 0.15, 0.13)})
	var door: Vector3 = lighthouse.entrance()
	plan.places["farol"] = door
	plan.places["varanda"] = lighthouse.gallery_point()
	plan.places["cabine"] = lighthouse.floor_point(1, 330.0, 1.2)
	plan.places["paiol"] = lighthouse.floor_point(2, 20.0, 1.0)
	plan.counts["Farol"] = 1
	plan.counts["Papagaio do farol"] = 1
	var base := Vector3(x, lighthouse.position.y, z)
	plan.bird_obstacles.append([base, 5.5, lighthouse.height() + 1.0])
	for p in lighthouse.rail_points(12):
		var out: Vector3 = p - base
		plan.perches.append({"pos": p, "kind": "rail", "yaw": atan2(-out.x, -out.z), "taken": false})
	plan.keep_clear(x, z, 7.5)
	plan.keep_clear(door.x, door.z, 3.5)
	plan.reserve(Vector3(x, 0.0, z))


## Mansão da sereia: bem longe da ilha (245–285 m do centro), no fundo do mar,
## num lugar diferente a cada partida (sorteio à parte, fora da planta).
func _build_mermaid_house(plan: RefCounted, sea_level: float) -> void:
	var terrain: StaticBody3D = plan.terrain
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var p := Vector3.INF
	for attempt in 600:
		var a := rng.randf() * TAU
		var r := rng.randf_range(245.0, 285.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var h: float = terrain.height(x, z)
		var deep := -20.0 if attempt < 400 else -14.0
		if h > deep:
			continue
		if Vector2(x, z).distance_to(Terrain.ISLET_POS) < 45.0:
			continue
		if Vector2(x, z).distance_to(Vector2(pier_end.x, pier_end.z)) < 35.0:
			continue
		p = Vector3(x, h, z)
		break
	if not p.is_finite():
		p = Vector3(0.0, terrain.height(0.0, -265.0), -265.0)
	# Porta virada para a ilha.
	var yaw := atan2(-p.x, -p.z)
	var house := MermaidHouse.new()
	var node := house.build(terrain, p, yaw, sea_level, rng.randi())
	add_child(node)
	mermaid = house.mermaid
	plan.places["sereia"] = mermaid.global_position + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, 4.0)
	plan.keep_clear(p.x, p.z, 24.0)


## Guarda-sol e canga ao lado do ponto de partida.
func _build_umbrella(plan: RefCounted) -> void:
	var terrain: StaticBody3D = plan.terrain
	var u := Props.umbrella()
	var p := spawn + Vector3(-4.0, 0.0, -3.0)
	p.y = terrain.height(p.x, p.z)
	u.position = p
	u.rotation.y = 0.4
	add_child(u)
	# a canga fica com o pé virado para o ponto de partida: quem chega vê o leão em pé
	var c_pos := Vector3(0.9, 0.0, 0.3)
	var to_spawn := spawn - u.transform * c_pos
	var yaw := atan2(to_spawn.x, to_spawn.z) - u.rotation.y + 0.12
	var c_xf := Transform3D(Basis(Vector3.UP, yaw), c_pos)
	var to_world := u.transform * c_xf
	var c := Props.canga(func(x: float, z: float) -> float:
		var wp := to_world * Vector3(x, 0.0, z)
		return terrain.height(wp.x, wp.z) - to_world.origin.y)
	c.transform = c_xf
	u.add_child(c)
	plan.reserve(p)
