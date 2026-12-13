extends Node3D
## Albatroz da missão do farol: um albatroz-de-sobrancelha-negra (o que aparece na
## costa do Brasil), feito com as mesmas malhas dos pássaros da ilha (bird_mesh.gd)
## a partir da ficha do gaivotão, mudada: maior, asas longas e estreitas escuras
## por cima, bico amarelo com a ponta rosada e a "sobrancelha" escura no olho.
##
## O voo é guiado pela missão (mission_albatross.gd), que escolhe o modo:
##   ARRIVE: chega do mar em bando até o lugar dele (slot) perto do farol;
##   HOLD:   plana em círculos em volta do slot, quase sem bater as asas;
##   ATTACK: mergulha na lanterna com um graveto no bico (para o ninho);
##   FLEE:   atingido ou depois de largar o graveto, foge para o mar batendo asas;
##           com come_back (no modo fácil, depois de largar o graveto no ninho)
##           só se afasta um pouco e volta ao slot (ARRIVE) para buscar outro.
## O pássaro olha para -Z; rotation = (arfagem, rumo, inclinação), como em birds.gd.

const BirdMesh := preload("res://world/bird_mesh.gd")
const Species := preload("res://world/bird_species.gd")

enum { ARRIVE, HOLD, ATTACK, HIT, FLEE }

## Tamanho em relação à ficha (o albatroz comum; o Albatroz Mestre da 3ª onda é maior).
const SCALE := 1.7
const DARK := Color(0.16, 0.16, 0.18)
const WHITE := Color(0.95, 0.95, 0.93)

static var _spec: Dictionary

## As malhas (de build_meshes()), feitas uma vez pela missão e passadas a todos.
var meshes: Dictionary

var mode := ARRIVE
var pos := Vector3.ZERO
var vel := Vector3.ZERO
## Pedradas que ainda aguenta (o Albatroz Mestre aguenta mais).
var hp := 1
var size_mult := 1.0
## Tamanho usado para a área de acerto (0: o mesmo size_mult). O Albatroz Mestre
## tem a área menor que o corpo, para o tamanho não deixá-lo mais fácil.
var hit_size := 0.0
## Raio da área em que a pedra acerta, em metros: hit_base (do modo da missão)
## vezes o tamanho.
var hit_base := 1.3
var hit_radius := 1.3
var carrying := false
## Onde ele plana (centro do círculo), o raio e o sentido do giro.
var slot := Vector3.ZERO
var orbit_r := 10.0
var orbit_dir := 1.0
var target := Vector3.ZERO
var speed := 11.0
## Velocidade da chegada do mar até o slot (0: a mesma de `speed`).
var arrive_speed := 0.0
## Com arrive_brake > 0, nos últimos arrive_brake metros até o círculo dele a
## velocidade cai de arrive_speed até `speed` (o Albatroz Mestre chega muito
## rápido e, sem frear, passaria direto pelo farol).
var arrive_brake := 0.0
## Zigue-zague do mergulho (metros), nas ondas mais difíceis.
var weave := 0.0
## Tempo no modo atual; some (gone) depois de fugir para longe.
var mode_time := 0.0
var gone := false
## Depois de largar o graveto, volta para buscar outro (em vez de ir embora).
var come_back := false

var _orbit_a := 0.0
var _phase := 0.0
var _amp := 0.0
var _roll := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _spin := 0.0
var _flap_timer := 0.0
var _seed := 0.0
var _neck: Node3D
var _twig: Node3D
var _shoulders: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []
var _glow: Material
var _wrists: Array[Node3D] = []


## A ficha do albatroz: a do gaivotão, mudada.
static func spec() -> Dictionary:
	if not _spec.is_empty():
		return _spec
	var gull: Dictionary = {}
	for sp in Species.LIST:
		if sp.name == "Gaivotão":
			gull = sp
	var sp: Dictionary = gull.duplicate(true)
	sp.name = "Albatroz"
	sp.zones = {
		"white": [WHITE, WHITE, 0.0],
		"mantle": [DARK, WHITE, 0.4],
		"beak": [Color(0.97, 0.66, 0.18), Color(0.95, 0.6, 0.16), 0.0, 0.5],
	}
	sp.iris = Color(0.12, 0.08, 0.06)
	# sobrancelha escura em volta do olho e a ponta do bico rosada
	var eye: Vector3 = sp.head.eye[0]
	sp.patches = [[eye + Vector3(0.0, 0.006, 0.006), 0.016, Color(0.14, 0.14, 0.15), 1.0],
		[Vector3(0.0, 0.082, -0.335), 0.013, Color(0.93, 0.45, 0.33), 0.5]]
	sp.tail.top = Color(0.3, 0.3, 0.32)
	sp.tail.under = Color(0.36, 0.36, 0.38)
	var w: Dictionary = sp.wing
	w.span = 0.68
	w.root = 0.15
	w.wrist = 0.13
	w.tip = 0.02
	w.sweep = 0.1
	w.top = DARK
	w.under = WHITE
	w.zones_top = []
	# por baixo: branca com a borda de ataque, a ponta e a borda de trás escuras
	w.zones_under = [[0.0, 1.0, 0.0, 0.22, DARK], [0.78, 1.0, 0.0, 1.0, DARK], [0.0, 1.0, 0.86, 1.0, Color(0.3, 0.3, 0.32)]]
	sp.legs.color = Color(0.86, 0.76, 0.76)
	_spec = sp
	return _spec


static func build_meshes() -> Dictionary:
	return BirdMesh.build(spec())


func _ready() -> void:
	var sp := spec()
	var m := meshes
	scale = Vector3.ONE * SCALE * size_mult
	hit_radius = hit_base * _hit_mult()
	_seed = randf()
	_phase = randf() * TAU
	_flap_timer = randf_range(0.5, 3.0)
	_mi(self, m.body)
	_neck = Node3D.new()
	_neck.position = sp.head.pivot
	add_child(_neck)
	_mi(_neck, m.head)
	# graveto no bico (para o ninho na lanterna)
	_twig = Node3D.new()
	_twig.position = Vector3(0.0, 0.07, -0.33)
	_neck.add_child(_twig)
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.01
	cyl.height = 0.34
	cyl.radial_segments = 5
	cyl.rings = 1
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.25, 0.15)
	wood.roughness = 0.9
	cyl.material = wood
	stick.mesh = cyl
	stick.rotation = Vector3(0.0, 0.2, PI * 0.5)
	_twig.add_child(stick)
	var fork := MeshInstance3D.new()
	fork.mesh = cyl
	fork.scale = Vector3(0.7, 0.4, 0.7)
	fork.position = Vector3(0.07, 0.02, 0.0)
	fork.rotation = Vector3(0.0, 0.0, PI * 0.5 - 0.6)
	_twig.add_child(fork)
	_twig.visible = false
	var w: Dictionary = sp.wing
	var wp := BirdMesh.wrist_point(w)
	for side in [1.0, -1.0]:
		var k := "r" if side > 0.0 else "l"
		var sh := Node3D.new()
		sh.position = Vector3(w.at.x * side, w.at.y, w.at.z)
		add_child(sh)
		_mi(sh, m["arm_" + k])
		var wr := Node3D.new()
		wr.position = Vector3(wp.x * side, wp.y, wp.z)
		sh.add_child(wr)
		_mi(wr, m["hand_" + k])
		_shoulders.append(sh)
		_wrists.append(wr)
	position = pos


func _mi(parent: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	_meshes.append(mi)


## Brilho por cima do corpo e das asas (o que vai mergulhar no ninho, no modo
## fácil); null apaga.
func set_glow(mat: Material) -> void:
	if mat == _glow:
		return
	_glow = mat
	for mi in _meshes:
		mi.material_overlay = mat


func set_mode(m: int) -> void:
	mode = m
	mode_time = 0.0
	if m == HOLD:
		_orbit_a = atan2(pos.z - slot.z, pos.x - slot.x)


func carry(on: bool) -> void:
	carrying = on
	if _twig:
		_twig.visible = on


## Raio de acerto visto da Claire (`eye`): perto dela é o do corpo (1,3 m vezes o
## tamanho) e cresce até hit_radius a partir de uns 14 m (no modo fácil o
## hit_radius é maior: só os longe ficam mais fáceis, os que passam do lado dela
## não pegam a pedra que ela atirou em outro).
func reach(eye: Vector3) -> float:
	var body := 1.3 * _hit_mult()
	return lerpf(body, maxf(hit_radius, body), clampf((pos.distance_to(eye) - 4.0) / 10.0, 0.0, 1.0))


func _hit_mult() -> float:
	return hit_size if hit_size > 0.0 else size_mult


## Espantado de vez: foge para o mar e some.
func is_scared() -> bool:
	return mode == FLEE and not come_back


func scare() -> void:
	come_back = false
	carry(false)
	set_mode(FLEE)


## Pedrada: true se ele se assustou de vez (foge); o Albatroz Mestre só se
## assusta na última, antes disso ele larga o graveto, dá uma cambalhota e volta a rondar.
func hit(from_dir: Vector3) -> bool:
	hp -= 1
	come_back = false
	carry(false)
	vel = (vel * 0.3 + from_dir * 7.0 + Vector3.UP * 3.0)
	_spin = 1.0
	set_mode(HIT)
	return hp <= 0


func update(delta: float, home: Vector3, away: Vector3) -> void:
	mode_time += delta
	var want := vel
	var spd := speed
	var turn := 1.6
	match mode:
		ARRIVE:
			want = slot - pos
			turn = 1.2
			if arrive_speed > 0.0:
				spd = arrive_speed
				if arrive_brake > 0.0:
					spd = lerpf(speed, arrive_speed, clampf((want.length() - orbit_r) / arrive_brake, 0.0, 1.0))
			if want.length() < orbit_r:
				set_mode(HOLD)
		HOLD:
			# segue um ponto à frente no círculo: curvas largas e lisas
			_orbit_a += orbit_dir * spd * 0.8 / orbit_r * delta
			var p := slot + Vector3(cos(_orbit_a), 0.0, sin(_orbit_a)) * orbit_r
			p.y += 1.5 * sin(_orbit_a * 2.0 + _seed * 6.0)
			want = p - pos
			spd = speed * 0.8
			turn = 2.0
		ATTACK:
			var to := target - pos
			var side := to.cross(Vector3.UP).normalized()
			want = to + side * weave * sin(mode_time * 2.3 + _seed * 6.0) * clampf(to.length() / 15.0, 0.0, 1.0)
			spd = speed * lerpf(1.0, 1.35, clampf(mode_time / 3.0, 0.0, 1.0))
			turn = 2.6
		HIT:
			# cambalhota no ar, caindo um pouco
			vel += Vector3.DOWN * 9.0 * delta
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-1.5 * delta))
			pos += vel * delta
			_spin = maxf(0.0, _spin - delta * 1.2)
			if mode_time > 0.8:
				set_mode(FLEE if hp <= 0 else HOLD)
			_animate(delta, 3.6, 1.0)
			_apply(delta)
			return
		FLEE:
			want = (away + Vector3.UP * 0.35).normalized() * 50.0
			spd = speed * 1.5
			turn = 1.8
			if come_back:
				if mode_time > 1.6:
					come_back = false
					set_mode(ARRIVE)
			elif mode_time > 7.0 or pos.distance_to(home) > 140.0:
				gone = true
	if want.length_squared() < 0.0001:
		want = -global_basis.z
	var dir := vel.normalized() if vel.length_squared() > 0.01 else want.normalized()
	var new_dir := dir.slerp(want.normalized(), minf(turn * delta, 1.0))
	var yaw_before := atan2(-dir.x, -dir.z)
	vel = new_dir * lerpf(vel.length(), spd, 1.0 - exp(-1.5 * delta))
	pos += vel * delta
	var yaw_rate := angle_difference(yaw_before, atan2(-new_dir.x, -new_dir.z)) / maxf(delta, 0.0001)
	_roll = lerpf(_roll, clampf(yaw_rate * 0.55, -1.0, 1.0), 1.0 - exp(-4.0 * delta))
	# asas: plana rondando, bate firme no mergulho e na fuga, de vez em quando para ganhar altura
	var flap := 0.0
	var hz := 2.0
	match mode:
		ATTACK:
			flap = 0.5
			hz = 2.4
		FLEE:
			flap = 0.75
			hz = 3.0
		_:
			_flap_timer -= delta
			if _flap_timer < 0.0:
				flap = 0.45
				if _flap_timer < -1.4:
					_flap_timer = randf_range(3.0, 7.0)
	_animate(delta, hz, flap)
	_apply(delta)


func _animate(delta: float, hz: float, flap: float) -> void:
	_phase = fmod(_phase + TAU * hz * delta, TAU * 64.0)
	_amp = lerpf(_amp, flap, 1.0 - exp(-5.0 * delta))
	var s := sin(_phase)
	var up_stroke := maxf(cos(_phase), 0.0)
	var lift := 0.0
	if mode == ATTACK:
		lift = -0.1
	for i in 2:
		var side := 1.0 - 2.0 * i
		_shoulders[i].rotation = Vector3(0.0, 0.0, side * (0.06 + _amp * s + lift))
		_wrists[i].rotation = Vector3(0.0, -side * (0.05 + _amp * 0.6 * up_stroke), side * (-0.08 + _amp * 0.55 * sin(_phase - 0.9)))


func _apply(delta: float) -> void:
	if vel.length_squared() > 0.01:
		var d := vel.normalized()
		_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * delta))
		_pitch = lerpf(_pitch, asin(clampf(d.y, -1.0, 1.0)) * 0.8, 1.0 - exp(-5.0 * delta))
	position = pos
	rotation = Vector3(_pitch, _yaw, _roll + _spin * _spin * 9.0 * sin(mode_time * 12.0))
	_neck.rotation = Vector3(-_pitch * 0.6, 0.0, -_roll * 0.4)
