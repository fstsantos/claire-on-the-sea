extends RefCounted
## Planta da ilha: o sorteio dos lugares e o caderno onde a montagem do cenário
## anota o que os outros vão usar depois.
##
## Um sorteador só, com semente fixa, passado de mão em mão na mesma ordem
## (construções, vegetação, cardumes e conchas): é isso que faz a ilha sair
## sempre igual. Quem põe alguma coisa no chão marca o lugar como ocupado, para
## nada nascer em cima de nada, e as áreas livres (porta da cabana, pé do farol,
## a mansão da sereia) ficam sem vegetação nem pedras.

## Semente do mundo: trocar muda a ilha inteira.
const SEED := 20261114

var terrain: StaticBody3D
var rng := RandomNumberGenerator.new()
## Lugares com nome para o /tp.
var places := {}
## Contagem do cenário fixo (palmeiras, pedras...), na ordem em que foi montado,
## para o /status cenario.
var counts := {}
## Onde os pássaros pousam: {pos, kind ("palm", "post", "rail"), yaw, taken}
## (veja birds.gd).
var perches: Array = []
## Flores de hibisco nos arbustos, para os beija-flores: [posição, normal].
var flowers: Array = []
## Construções que os pássaros contornam voando: [base, raio, altura].
var bird_obstacles: Array = []
## Construções vistas de cima, para o desenho do minimapa (veja Minimap.bake).
var map_shapes: Array = []

var _used: Array[Vector3] = []
## Áreas sem vegetação nem pedras: (x, z, raio).
var _clear_zones: Array[Vector3] = []


func _init(p_terrain: StaticBody3D) -> void:
	terrain = p_terrain
	rng.seed = SEED


## Marca um lugar como ocupado.
func reserve(p: Vector3) -> void:
	_used.append(p)


## Devolve o último lugar marcado (quem sorteou desistiu dele).
func release_last() -> void:
	_used.pop_back()


## Área de raio `radius` em volta de (x, z) que fica sem vegetação nem pedras.
func keep_clear(x: float, z: float, radius: float) -> void:
	_clear_zones.append(Vector3(x, z, radius))


func in_clear_zone(x: float, z: float) -> bool:
	for c in _clear_zones:
		if Vector2(x - c.x, z - c.y).length() < c.z:
			return true
	return false


func tally(key: String) -> void:
	counts[key] = counts.get(key, 0) + 1


## Sorteia um lugar livre com o chão entre `min_h` e `max_h`, a pelo menos
## `spacing` metros de tudo o que já foi posto, até `max_r` metros de `center`.
## Já marca o lugar como ocupado. Vector3.INF se não achar.
func spot(min_h: float, max_h: float, spacing: float, max_r := 190.0, center := Vector2.ZERO) -> Vector3:
	for i in 400:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * max_r
		var x := center.x + cos(a) * r
		var z := center.y + sin(a) * r
		var h: float = terrain.height(x, z)
		if h < min_h or h > max_h or in_clear_zone(x, z):
			continue
		var ok := true
		for q in _used:
			if Vector2(q.x - x, q.z - z).length() < spacing:
				ok = false
				break
		if ok:
			var p := Vector3(x, h, z)
			_used.append(p)
			return p
	return Vector3.INF


## Ponto da praia na direção `angle` (0 = +Z) onde o terreno tem a altura pedida.
func beach_point(angle: float, target_height: float) -> Vector3:
	var dir := Vector3(sin(angle), 0.0, cos(angle))
	var r := 135.0
	while r > 0.0:
		var p := dir * r
		if terrain.height(p.x, p.z) >= target_height:
			return Vector3(p.x, terrain.height(p.x, p.z), p.z)
		r -= 0.25
	return Vector3.ZERO
