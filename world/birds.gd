extends Node3D
## Pássaros da ilha: oito espécies (fichas em bird_species.gd), cada uma com o
## seu jeito. Gaivotões circulam e pousam no píer, no farol, na praia ou no mar;
## tesourões planam lá no alto; atobás mergulham de cabeça para pescar;
## trinta-réis param no ar antes de mergulhar no raso; garças pescam andando no
## raso; maçaricos correm em bando atrás das ondas; araras voam em casal de
## palmeira em palmeira; beija-flores visitam as flores dos arbustos.
## Quando escurece, cada um procura onde dormir, e acorda de manhã.

signal spotted(text: String)

const BirdMesh := preload("res://world/bird_mesh.gd")
const Species := preload("res://world/bird_species.gd")
const Terrain := preload("res://world/terrain.gd")
const AudioGen := preload("res://world/audio_gen.gd")

enum { FLY, LAND, REST, WATER, DIVE, UNDER, HOVER, TAKEOFF }
const STATE_NAMES := ["voando", "pousando", "pousado", "boiando", "mergulhando", "embaixo d'água", "parado no ar", "levantando voo"]
## Onde o pássaro pousa.
enum { GROUND, PERCH, SEA }

const SHORE_STEPS := 360
const VOICES := 8
## Outros nomes aceitos no console.
const ALIASES := {
	"gaivota": 0, "gaivotao": 0, "fragata": 1, "tesourao": 1, "atoba": 2, "trinta": 3, "trinta-reis": 3,
	"garca": 4, "macarico": 5, "arara": 6, "beija": 7, "beija-flor": 7,
}


class Bird:
	var sp: Dictionary
	var index := 0
	var node: Node3D
	var neck: Node3D
	var head: Node3D
	var head_fly: Node3D
	var folded: Node3D
	var shoulders: Array = []
	var wrists: Array = []
	var hips: Array = []
	## Bando (maçaricos) ou casal (araras).
	var group = null
	var pos := Vector3.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var roll := 0.0
	var lean := 0.0
	var speed := 0.0
	var vy := 0.0
	var yaw_rate := 0.0
	var state := 0
	var timer := 0.0
	var target := Vector3.ZERO
	var land_kind := 0
	var land_yaw := INF
	var perch := -1
	var home := Vector3.ZERO
	# asas
	var phase := 0.0
	var amp := 0.0
	var flapping := true
	var flap_timer := 0.0
	var flap_mult := 1.0
	var amp_mult := 1.0
	var lift := 0.0
	var sweep := 0.0
	var unfold := 1.0
	# pernas e cabeça
	var legs := 0.0
	var step := 0.0
	var stride := 0.0
	var look := Vector2.ZERO
	var head_rot := Vector2.ZERO
	var look_timer := 0.0
	var peck := 0.0
	var sleep := 0.0
	var act := 0
	var act_timer := 0.0
	var walk_to := Vector3.INF
	var bob := 0.0
	# voo em círculo ou ao longo da costa
	var center := Vector3.ZERO
	var radius := 20.0
	var dir := 1.0
	var alt := 10.0
	var off := 20.0
	var slot := Vector3.ZERO
	var seed := 0.0
	var call_timer := 0.0


class Group:
	var birds: Array = []
	var flying := false
	var timer := 0.0
	# bando: posição ao longo da praia (ângulo a partir do centro da ilha)
	var angle := 0.0
	var dir := 1.0
	var t := 0.0
	var dur := 1.0
	var from := 0.0
	var to := 0.0
	var lead := Vector3.ZERO
	var lead_yaw := 0.0
	var lead_rate := 0.0
	# casal: palmeira onde está e os dois lugares nela
	var palm := -1
	var spots: Array = []
	var yaw := 0.0


## O mar (sea.gd: level()) e o céu (day_cycle.gd: daylight), de setup().
var sea: Node3D
var day_cycle: Node3D
var terrain: Node3D
## A Claire: os pássaros fogem dela e só fazem barulho perto dela.
var player: Node3D
## Lugares para pousar: {pos, kind ("palm", "post", "rail"), yaw, taken}.
var perches: Array = []
## Flores dos arbustos, para os beija-flores: [posição, normal].
var flowers: Array = []
## Construções a contornar no voo: [base, raio, altura].
var obstacles: Array = []

var _birds: Array = []
var _groups: Array = []
var _meshes := {}
var _float := {}
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _wl := 0.0
var _player_pos := Vector3.INF
var _shore := PackedFloat32Array()
var _seen := {}
## Começa alto para não cobrir a mensagem de boas-vindas.
var _spot_timer := 8.0
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_i := 0
var _calls := {}
var _splashes: Array[CPUParticles3D] = []
var _splash_sounds: Array[AudioStreamPlayer3D] = []
var _splash_i := 0


func setup(p_sea: Node3D, p_day_cycle: Node3D, p_terrain: Node3D, p_perches: Array, p_flowers: Array, p_obstacles: Array, rng_seed := 4242) -> void:
	sea = p_sea
	day_cycle = p_day_cycle
	terrain = p_terrain
	perches = p_perches
	flowers = p_flowers
	obstacles = p_obstacles
	_rng.seed = rng_seed
	_wl = sea.level()
	_build_shore()
	_build_sound()
	_build_splashes()
	for i in Species.LIST.size():
		for k in Species.LIST[i].count:
			_spawn(i, Vector3.INF, true)


## Bando e pássaro apontam um para o outro: desfaz o laço ao sair (/reiniciar).
func _exit_tree() -> void:
	for g in _groups:
		g.birds.clear()
	for b in _birds:
		b.group = null


# --- console ---

func all() -> Array:
	return _birds


func species() -> Array:
	return Species.LIST


func state_name(b: Bird) -> String:
	return STATE_NAMES[b.state]


## Índice da espécie pelo nome (sem acentos, pedaço do nome ou apelido), ou -1.
func species_index(query: String) -> int:
	var q := _plain(query)
	if q.is_empty():
		return -1
	for key in ALIASES:
		if q.begins_with(key) or key.begins_with(q) and q.length() >= 4:
			return ALIASES[key]
	for i in Species.LIST.size():
		if _plain(Species.LIST[i].name).contains(q):
			return i
	return -1


static func _plain(text: String) -> String:
	text = text.to_lower()
	var from := "áàâãéêíóôõúç"
	var to := "aaaaeeiooouc"
	for i in from.length():
		text = text.replace(from[i], to[i])
	return text


func count(index := -1) -> int:
	var n := 0
	for b in _birds:
		if index < 0 or b.index == index:
			n += 1
	return n


## Cria pássaros da espécie perto de `around`; devolve quantos nasceram.
func spawn(index: int, around: Vector3) -> int:
	return _spawn(index, around, false)


## Tira os pássaros da espécie (ou todos, com -1) e devolve quantos saíram.
func remove(index := -1) -> int:
	var kept: Array = []
	var n := 0
	for b in _birds:
		if index < 0 or b.index == index:
			if b.perch >= 0:
				perches[b.perch].taken = false
			if b.group != null:
				b.group.birds.erase(b)
			b.node.queue_free()
			n += 1
		else:
			kept.append(b)
	_birds = kept
	var groups: Array = []
	for g in _groups:
		if g.birds.is_empty():
			if g.palm >= 0:
				perches[g.palm].taken = false
		else:
			groups.append(g)
	_groups = groups
	return n


# --- criação ---

func _spawn(index: int, around: Vector3, initial: bool) -> int:
	var sp: Dictionary = Species.LIST[index]
	match sp.beh:
		"flock":
			return _spawn_flock(index, around)
		"pair":
			return _spawn_pair(index, around)
	# perto da Claire, cada um num lugar um pouco diferente
	var ang := _rng.randf() * TAU if not around.is_finite() else _angle_of(around) + _rng.randf_range(-0.08, 0.08)
	var b := _make(index)
	match sp.beh:
		"wade":
			_set_rest(b, _wade_spot(ang), GROUND)
		"humming":
			var f := _nearest_flower(around if around.is_finite() else _shore_point(ang, -30.0))
			b.home = f[0] if not f.is_empty() else around
			_set_flying(b, b.home + Vector3(0.0, 1.0, 0.0))
			_next_flower(b)
		"gull":
			if initial and _rng.randf() < 0.5:
				var i := _free_perch(["post", "rail"], _shore_point(ang, 0.0), 400.0)
				if i >= 0 and _rng.randf() < 0.6:
					perches[i].taken = true
					b.perch = i
					_set_rest(b, perches[i].pos, PERCH, perches[i].yaw)
				else:
					_set_rest(b, _beach_spot(ang), GROUND)
			else:
				_set_flying(b, _fly_start(b, around, ang))
		_:
			_set_flying(b, _fly_start(b, around, ang))
	return 1


func _fly_start(b: Bird, around: Vector3, ang: float) -> Vector3:
	var p := _shore_point(ang, _rng.randf_range(-20.0, 40.0))
	if around.is_finite():
		var a := _rng.randf() * TAU
		p = around + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(6.0, 16.0)
	var alt: Array = b.sp.get("alt", [8.0, 12.0])
	p.y = maxf(terrain.height(p.x, p.z), _wl) + _rng.randf_range(alt[0], alt[1])
	return p


func _make(index: int) -> Bird:
	var sp: Dictionary = Species.LIST[index]
	var look := sp
	var key := str(index)
	if sp.has("variant") and _rng.randf() < sp.variant.chance:
		look = sp.duplicate()
		for k in sp.variant:
			if k != "chance":
				look[k] = sp.variant[k]
		key += "v"
	if not _meshes.has(key):
		_meshes[key] = BirdMesh.build(look)
	var m: Dictionary = _meshes[key]
	var b := Bird.new()
	b.sp = sp
	b.index = index
	b.seed = _rng.randf()
	b.dir = 1.0 if _rng.randf() < 0.5 else -1.0
	b.phase = _rng.randf() * TAU
	var gap: Array = sp.get("call_gap", [5.0, 10.0])
	b.call_timer = _rng.randf_range(1.0, gap[1])
	var node := Node3D.new()
	node.name = sp.name
	node.scale = Vector3.ONE * sp.get("scale", 1.0)
	add_child(node)
	b.node = node
	_mi(b, node, m.body)
	b.neck = Node3D.new()
	b.neck.position = sp.head.pivot
	node.add_child(b.neck)
	b.head = _mi(b, b.neck, m.head)
	if m.has("head_fly"):
		b.head_fly = _mi(b, b.neck, m.head_fly)
		b.head_fly.visible = false
	b.folded = _mi(b, node, m.folded)
	var w: Dictionary = sp.wing
	var wp := BirdMesh.wrist_point(w)
	var hp: Vector3 = sp.legs.hip
	for side in [1.0, -1.0]:
		var k := "r" if side > 0.0 else "l"
		var sh := Node3D.new()
		sh.position = Vector3(w.at.x * side, w.at.y, w.at.z)
		node.add_child(sh)
		_mi(b, sh, m["arm_" + k])
		var wr := Node3D.new()
		wr.position = Vector3(wp.x * side, wp.y, wp.z)
		sh.add_child(wr)
		_mi(b, wr, m["hand_" + k])
		b.shoulders.append(sh)
		b.wrists.append(wr)
		var hip := Node3D.new()
		hip.position = Vector3(hp.x * side, hp.y, hp.z)
		node.add_child(hip)
		_mi(b, hip, m.leg)
		b.hips.append(hip)
	_birds.append(b)
	return b


func _mi(b: Bird, parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not b.sp.get("shadow", true):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vis: float = b.sp.get("vis", 0.0)
	if vis > 0.0:
		mi.visibility_range_end = vis
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mi)
	return mi


func _set_flying(b: Bird, p: Vector3) -> void:
	b.pos = p
	b.state = FLY
	b.yaw = _rng.randf() * TAU
	b.speed = b.sp.speed
	b.unfold = 1.0
	b.legs = 0.0
	b.pitch = 0.0
	b.home = p
	match b.sp.beh:
		"gull", "soar":
			_new_circle(b)
			if b.sp.beh == "gull":
				b.center = Vector3(p.x, 0.0, p.z)
		"plunge", "tern":
			_new_patrol(b)
	_apply(b)


## Põe o pássaro pousado no lugar (chão, poleiro ou água).
func _set_rest(b: Bird, spot: Vector3, kind: int, yaw := INF) -> void:
	var rp: float = b.sp.get("rest_pitch", 0.0)
	b.land_kind = kind
	b.state = WATER if kind == SEA else REST
	b.pos = spot + Vector3.UP * _stand(b, rp)
	if kind == SEA:
		b.pos.y = _wl + _float_h(b)
	b.yaw = yaw if is_finite(yaw) else _rng.randf() * TAU
	b.pitch = rp
	b.roll = 0.0
	b.unfold = 0.0
	b.legs = 0.0 if kind == SEA else 1.0
	b.speed = 0.0
	b.vy = 0.0
	b.flapping = false
	b.timer = _rng.randf_range(10.0, 40.0)
	b.home = b.pos
	b.act = 0
	b.act_timer = _rng.randf_range(0.5, 3.0)
	_apply(b)


# --- costa e lugares ---

func _build_shore() -> void:
	_shore.resize(SHORE_STEPS)
	for i in SHORE_STEPS:
		var a := TAU * i / SHORE_STEPS
		var d := Vector2(sin(a), cos(a))
		var r := 40.0
		while r < 200.0 and terrain.shore_distance(d.x * r, d.y * r) < 0.0:
			r += 1.0
		var lo := r - 1.0
		var hi := r
		for k in 5:
			var mid := (lo + hi) * 0.5
			if terrain.shore_distance(d.x * mid, d.y * mid) < 0.0:
				lo = mid
			else:
				hi = mid
		_shore[i] = (lo + hi) * 0.5


func _shore_r(angle: float) -> float:
	var f := fposmod(angle, TAU) / TAU * SHORE_STEPS
	var i := int(f) % SHORE_STEPS
	return lerpf(_shore[i], _shore[(i + 1) % SHORE_STEPS], f - floorf(f))


## Ponto na direção `angle` (a partir do centro da ilha), `off` metros para fora
## da linha da costa (negativo: para dentro da praia); y é a altura do chão.
func _shore_point(angle: float, off: float) -> Vector3:
	var r := _shore_r(angle) + off
	var x := sin(angle) * r
	var z := cos(angle) * r
	return Vector3(x, terrain.height(x, z), z)


func _angle_of(p: Vector3) -> float:
	return atan2(p.x, p.z)


## Areia seca perto da água.
func _beach_spot(angle: float) -> Vector3:
	for k in 8:
		var p := _shore_point(angle, -_rng.randf_range(3.0, 10.0))
		if p.y > 0.3 and p.y < 2.5 and not _near_obstacle(p, 3.0):
			return p
		angle += 0.06
	return _shore_point(angle, -6.0)


## Raso para a garça: o fundo fica uns 25 cm abaixo da água.
func _wade_spot(angle: float) -> Vector3:
	var off := 2.0
	for k in 5:
		var p := _shore_point(angle, off)
		off = clampf(off + (p.y - (_wl - 0.25)) / 0.09, 0.3, 12.0)
	return _shore_point(angle, off)


func _sea_spot(angle: float, off: float) -> Vector3:
	var p := _shore_point(angle, off)
	return Vector3(p.x, _wl, p.z)


## Praia da ilhota, onde atobás dormem.
func _islet_spot() -> Vector3:
	var c := Terrain.ISLET_POS
	for k in 20:
		var a := _rng.randf() * TAU
		var r := 24.0
		while r > 1.0 and terrain.height(c.x + cos(a) * r, c.y + sin(a) * r) < 0.45:
			r -= 0.5
		r = maxf(r - 2.0, 0.0)
		var x := c.x + cos(a) * r
		var z := c.y + sin(a) * r
		var h: float = terrain.height(x, z)
		if h > 0.35:
			return Vector3(x, h, z)
	return Vector3(c.x, terrain.height(c.x, c.y), c.y)


func _near_obstacle(p: Vector3, extra: float) -> bool:
	for o in obstacles:
		var c: Vector3 = o[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < o[1] + extra:
			return true
	return false


## Poleiro livre de um dos tipos, de preferência perto (com um pouco de sorteio).
func _free_perch(kinds: Array, near: Vector3, max_d := 200.0, min_d := 0.0) -> int:
	var best := -1
	var best_score := INF
	for i in perches.size():
		var pr: Dictionary = perches[i]
		if pr.taken or not kinds.has(pr.kind):
			continue
		var d := Vector2(pr.pos.x - near.x, pr.pos.z - near.z).length()
		if d > max_d or d < min_d:
			continue
		var score := d + _rng.randf() * 40.0
		if score < best_score:
			best_score = score
			best = i
	return best


func _nearest_flower(p: Vector3) -> Array:
	var best: Array = []
	var best_d := INF
	for f in flowers:
		var d: float = (f[0] as Vector3).distance_to(p)
		if d < best_d:
			best_d = d
			best = f
	return best


func _ground(p: Vector3) -> float:
	return maxf(terrain.height(p.x, p.z), _wl)


## Altura do centro do corpo acima dos pés, em pé com a inclinação dada.
func _stand(b: Bird, pitch := 0.0) -> float:
	var hip: Vector3 = b.sp.legs.hip
	return (b.sp.legs.len - (hip.y * cos(pitch) - hip.z * sin(pitch))) * b.node.scale.y


## Altura do centro do corpo acima da água, boiando.
func _float_h(b: Bird) -> float:
	if not _float.has(b.index):
		var h := 0.0
		for pt in b.sp.body:
			h = maxf(h, pt[3])
		_float[b.index] = h * 0.35
	return _float[b.index] * b.node.scale.y


# --- voo ---

static func _fwd(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


static func _yaw_to(v: Vector3) -> float:
	return atan2(-v.x, -v.z)


static func _ease(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


func _night(b: Bird) -> bool:
	return day_cycle.daylight < 0.12 + 0.18 * b.seed


func _scared(b: Bird) -> bool:
	if not _player_pos.is_finite():
		return false
	var r: float = b.sp.flee * (0.7 if b.sleep > 0.5 else 1.0)
	return b.pos.distance_to(_player_pos) < r


## Voa em direção a `goal`: vira aos poucos (inclinando na curva), sobe ou desce
## sem chegar perto demais do chão e contorna o farol e a cabana.
func _fly(b: Bird, goal: Vector3, speed: float, delta: float, clearance := -1.0) -> void:
	var sp := b.sp
	if clearance < 0.0:
		clearance = sp.get("clear", 6.0)
	goal = _avoid(b, goal)
	var to := goal - b.pos
	var want := wrapf(_yaw_to(to) - b.yaw, -PI, PI)
	var turn: float = sp.turn
	b.yaw_rate = lerpf(b.yaw_rate, clampf(want * 1.5, -turn, turn), _ease(2.5, delta))
	b.yaw = wrapf(b.yaw + b.yaw_rate * delta, -PI, PI)
	b.speed = lerpf(b.speed, speed, _ease(1.0, delta))
	var fwd := _fwd(b.yaw)
	var floor_y := maxf(_ground(b.pos), _ground(b.pos + fwd * b.speed * 1.5)) + clearance
	var goal_y := maxf(goal.y, floor_y)
	var want_vy := clampf((goal_y - b.pos.y) * 0.6, -sp.sink, sp.climb)
	b.vy = lerpf(b.vy, want_vy, _ease(1.5, delta))
	b.pos += fwd * b.speed * delta + Vector3.UP * b.vy * delta
	var min_y := _ground(b.pos) + 0.6
	if b.pos.y < min_y:
		b.pos.y = min_y
		b.vy = maxf(b.vy, 0.0)
	b.pitch = lerpf(b.pitch, atan2(b.vy, maxf(b.speed, 1.0)) * 0.7, _ease(3.0, delta))
	b.roll = lerpf(b.roll, clampf(atan(b.speed * b.yaw_rate / 9.8) * 1.3, -1.0, 1.0), _ease(3.0, delta))


func _avoid(b: Bird, goal: Vector3) -> Vector3:
	for o in obstacles:
		var c: Vector3 = o[0]
		var r: float = o[1]
		# indo pousar nele: não desvia
		if Vector2(goal.x - c.x, goal.z - c.z).length() < r + 3.0:
			continue
		var flat := Vector2(b.pos.x - c.x, b.pos.z - c.z)
		if flat.length() < r + 9.0 and b.pos.y < c.y + o[2] + 3.0:
			var away := Vector3(flat.x, 0.0, flat.y).normalized()
			return b.pos + away * 10.0 + _fwd(b.yaw) * 6.0 + Vector3(0.0, goal.y - b.pos.y, 0.0)
	return goal


## Alterna batidas de asa e planeio; subindo, sempre bate.
func _flap_glide(b: Bird, delta: float) -> void:
	var f: Array = b.sp.get("flaps", [])
	b.flap_mult = 1.0
	b.amp_mult = 1.0
	b.lift = 0.0
	if f.is_empty():
		b.flapping = true
		return
	b.flap_timer -= delta
	if b.flap_timer <= 0.0:
		b.flapping = not b.flapping
		b.flap_timer = _rng.randf_range(f[0], f[1]) if b.flapping else _rng.randf_range(f[2], f[3])
	if b.vy > 1.0:
		b.flapping = true


func _new_circle(b: Bird) -> void:
	var sp := b.sp
	if sp.beh == "soar":
		var a := _rng.randf() * TAU
		b.center = Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(0.0, 130.0)
		b.radius = _rng.randf_range(25.0, 60.0)
		b.timer = _rng.randf_range(40.0, 90.0)
	else:
		b.center = _shore_point(_angle_of(b.pos) + _rng.randf_range(-0.8, 0.8), _rng.randf_range(-35.0, 45.0))
		b.radius = _rng.randf_range(12.0, 38.0)
		b.timer = _rng.randf_range(20.0, 45.0)
	b.alt = _rng.randf_range(sp.alt[0], sp.alt[1])
	b.dir = 1.0 if _rng.randf() < 0.5 else -1.0


func _circle(b: Bird, delta: float) -> void:
	if b.sp.beh == "soar":
		b.center += Vector3(sin(_t * 0.05 + b.seed * 7.0), 0.0, cos(_t * 0.04 + b.seed * 3.0)) * 0.8 * delta
	var rel := b.pos - b.center
	var ahead := atan2(rel.z, rel.x) + b.dir * 0.5
	var goal := b.center + Vector3(cos(ahead), 0.0, sin(ahead)) * b.radius
	goal.y = _wl + b.alt + sin(_t * 0.25 + b.seed * 10.0) * 2.0
	_fly(b, goal, b.sp.speed, delta)


func _new_patrol(b: Bird) -> void:
	var sp := b.sp
	b.off = _rng.randf_range(25.0, 90.0) if sp.beh == "plunge" else _rng.randf_range(4.0, 25.0)
	b.alt = _rng.randf_range(sp.alt[0], sp.alt[1])
	b.dir = 1.0 if _rng.randf() < 0.5 else -1.0
	b.timer = _rng.randf_range(8.0, 22.0)


## Voa ao longo da costa, `b.off` metros mar adentro.
func _patrol(b: Bird, delta: float) -> void:
	var goal := _shore_point(_angle_of(b.pos) + b.dir * 0.22, b.off)
	goal.y = _wl + b.alt + sin(_t * 0.3 + b.seed * 13.0)
	_fly(b, goal, b.sp.speed, delta)


func _begin_land(b: Bird, spot: Vector3, kind: int, perch_i := -1, yaw := INF) -> void:
	if perch_i >= 0:
		perches[perch_i].taken = true
	b.perch = perch_i
	b.state = LAND
	b.target = spot
	b.land_kind = kind
	b.land_yaw = yaw


## Aproximação planando e pouso: na reta final vai direto ao ponto, freando, com
## o corpo empinado, as asas batendo e as pernas para baixo. true ao encostar.
func _approach(b: Bird, delta: float) -> bool:
	var sp := b.sp
	var dest := b.target + Vector3.UP * _stand(b, sp.get("rest_pitch", 0.0))
	if b.land_kind == SEA:
		dest.y = _wl + _float_h(b)
	var to := dest - b.pos
	var flat := Vector2(to.x, to.z).length()
	var final_r: float = sp.get("final", maxf(sp.speed * 1.1, 2.5))
	if flat > final_r:
		_flap_glide(b, delta)
		var glide := dest + Vector3.UP * clampf((flat - final_r) * 0.3 + final_r * 0.25, 0.0, 40.0)
		_fly(b, glide, sp.speed, delta, 1.5)
		return false
	var dist := to.length()
	var k := clampf(dist / final_r, 0.0, 1.0)
	var v := lerpf(sp.get("touch", 0.8), sp.speed * 0.75, k)
	b.speed = v
	if dist > 0.0001:
		b.pos += to / dist * minf(v * delta, dist)
	if flat > 0.2:
		b.yaw = lerp_angle(b.yaw, _yaw_to(to), _ease(5.0, delta))
	elif is_finite(b.land_yaw):
		b.yaw = lerp_angle(b.yaw, b.land_yaw, _ease(4.0, delta))
	b.pitch = lerpf(b.pitch, 0.5 * (1.0 - k), _ease(4.0, delta))
	b.roll = lerpf(b.roll, 0.0, _ease(4.0, delta))
	b.vy = 0.0
	b.flapping = k < 0.6
	b.flap_mult = 1.4
	b.amp_mult = 1.0
	b.lift = 0.3 * (1.0 - k)
	if b.land_kind != SEA:
		b.legs = move_toward(b.legs, 1.0, delta * 2.5)
	return dist < 0.02


func _touchdown(b: Bird) -> void:
	b.state = WATER if b.land_kind == SEA else REST
	if is_finite(b.land_yaw):
		b.yaw = b.land_yaw
	b.speed = 0.0
	b.vy = 0.0
	b.roll = 0.0
	b.yaw_rate = 0.0
	b.flapping = false
	b.lift = 0.0
	b.flap_mult = 1.0
	b.legs = 0.0 if b.land_kind == SEA else 1.0
	b.timer = _rng.randf_range(12.0, 40.0)
	b.act = 0
	b.act_timer = _rng.randf_range(1.0, 3.0)
	b.home = b.pos
	if b.land_kind == SEA:
		_splash_at(b.pos, 0.15)


func _begin_takeoff(b: Bird) -> void:
	if b.perch >= 0:
		perches[b.perch].taken = false
		b.perch = -1
	if _player_pos.is_finite() and b.pos.distance_to(_player_pos) < b.sp.flee * 1.5:
		b.yaw = _yaw_to(b.pos - _player_pos) + _rng.randf_range(-0.5, 0.5)
	b.state = TAKEOFF
	b.timer = 1.3
	b.speed = maxf(b.speed, 1.0)
	b.vy = b.sp.climb
	b.flapping = true
	if b.land_kind == SEA:
		_splash_at(b.pos, 0.2)


func _takeoff(b: Bird, delta: float) -> bool:
	var sp := b.sp
	b.timer -= delta
	b.flapping = true
	b.flap_mult = 1.25
	b.amp_mult = 1.2
	b.lift = 0.0
	b.speed = lerpf(b.speed, sp.speed * 0.8, _ease(1.8, delta))
	b.vy = lerpf(b.vy, sp.climb, _ease(3.0, delta))
	b.pos += _fwd(b.yaw) * b.speed * delta + Vector3.UP * b.vy * delta
	b.pos.y = maxf(b.pos.y, _ground(b.pos) + 0.1)
	b.pitch = lerpf(b.pitch, 0.3, _ease(4.0, delta))
	b.roll = lerpf(b.roll, 0.0, _ease(4.0, delta))
	b.legs = move_toward(b.legs, 0.0, delta * 1.5)
	b.sleep = 0.0
	if b.timer <= 0.0:
		b.flap_mult = 1.0
		b.amp_mult = 1.0
		return true
	return false


## Mergulho de cabeça: empina para baixo, acelera e fecha as asas antes de
## bater na água. true ao chegar na água.
func _dive(b: Bird, delta: float, top_speed: float, angle: float) -> bool:
	b.pitch = lerpf(b.pitch, angle, _ease(2.5, delta))
	b.roll = lerpf(b.roll, 0.0, _ease(4.0, delta))
	b.speed = move_toward(b.speed, top_speed, 12.0 * delta)
	b.sweep = lerpf(b.sweep, 0.9, _ease(3.0, delta))
	b.flapping = false
	b.pos += (_fwd(b.yaw) * cos(b.pitch) + Vector3.UP * sin(b.pitch)) * b.speed * delta
	if b.pos.y <= _wl + 0.05:
		b.pos.y = _wl
		return true
	return false


## Para onde ir dormir (ou só pousar, para os gaivotões).
func _roost(b: Bird) -> void:
	var ang := _angle_of(b.pos)
	match b.sp.beh:
		"gull":
			var i := _free_perch(["post", "rail"], b.pos, 250.0)
			if i >= 0:
				_begin_land(b, perches[i].pos, PERCH, i, perches[i].yaw)
			else:
				_begin_land(b, _beach_spot(ang), GROUND)
		"soar":
			var i := _free_perch(["palm"], b.pos, 400.0)
			if i >= 0:
				_begin_land(b, perches[i].pos, PERCH, i, perches[i].yaw)
			else:
				_begin_land(b, _islet_spot(), GROUND)
		"plunge":
			_begin_land(b, _islet_spot(), GROUND)
		_:
			_begin_land(b, _beach_spot(ang), GROUND)


## Gaivotão: alguns pousam no píer, no farol, na praia ou no mar.
func _choose_landing(b: Bird) -> void:
	var r := _rng.randf()
	var ang := _angle_of(b.pos) + _rng.randf_range(-0.3, 0.3)
	if r < 0.35:
		var i := _free_perch(["post", "rail"], b.pos, 160.0)
		if i >= 0:
			_begin_land(b, perches[i].pos, PERCH, i, perches[i].yaw)
			return
	if r < 0.75:
		_begin_land(b, _beach_spot(ang), GROUND)
	else:
		_begin_land(b, _sea_spot(ang, _rng.randf_range(8.0, 50.0)), SEA)


# --- pousado ---

## Parado no chão, num poleiro ou boiando: olha em volta, anda um pouco, bica,
## dorme à noite.
func _idle(b: Bird, delta: float) -> void:
	var sp := b.sp
	b.timer -= delta
	b.flapping = false
	b.sleep = move_toward(b.sleep, 1.0 if _night(b) else 0.0, delta * 0.5)
	if b.state == WATER:
		b.pos.y = _wl + _float_h(b)
		b.yaw += sin(_t * 0.2 + b.seed * 9.0) * 0.15 * delta
		b.pos += _fwd(b.yaw) * 0.12 * delta
		b.pitch = lerpf(b.pitch, 0.0, _ease(3.0, delta))
		b.roll = sin(_t * 1.1 + b.seed * 6.0) * 0.06
		_look(b, delta)
		return
	b.pitch = lerpf(b.pitch, sp.get("rest_pitch", 0.0), _ease(3.0, delta))
	b.roll = lerpf(b.roll, 0.0, _ease(3.0, delta))
	b.legs = 1.0
	if b.sleep > 0.5:
		b.peck = 0.0
		return
	match b.act:
		0:
			_look(b, delta)
			b.act_timer -= delta
			if b.act_timer <= 0.0:
				var r := _rng.randf()
				if b.land_kind == GROUND and sp.has("walk") and r < 0.4:
					b.walk_to = _walk_target(b)
					b.act = 1
				elif sp.has("peck") and r < 0.75:
					b.act = 2
					b.peck = 0.001
				else:
					b.act_timer = _rng.randf_range(1.5, 4.0)
		1:
			if _walk(b, b.walk_to, sp.walk, delta):
				b.act = 0
				b.act_timer = _rng.randf_range(1.0, 3.0)
		2:
			b.peck += delta / (0.45 if sp.beh == "wade" else 0.7)
			if b.peck >= 1.0:
				b.peck = 0.0
				b.act = 0
				b.act_timer = _rng.randf_range(1.0, 4.0) * (2.5 if sp.beh == "wade" else 1.0)


func _look(b: Bird, delta: float) -> void:
	b.look_timer -= delta
	if b.look_timer <= 0.0:
		b.look = Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.25, 0.2))
		b.look_timer = _rng.randf_range(0.6, 3.0)


func _walk_target(b: Bird) -> Vector3:
	if b.sp.beh == "wade":
		var a := _angle_of(b.pos)
		return _wade_spot(a + _rng.randf_range(-2.5, 2.5) / maxf(_shore_r(a), 20.0))
	for k in 6:
		var a := _rng.randf() * TAU
		var p := b.home + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(0.6, 2.5)
		var h: float = terrain.height(p.x, p.z)
		if h > _wl + 0.15 and h < 4.0 and not _near_obstacle(p, 1.0):
			return Vector3(p.x, h, p.z)
	return Vector3(b.pos.x, terrain.height(b.pos.x, b.pos.z), b.pos.z)


## Anda até o ponto no chão; true ao chegar.
func _walk(b: Bird, to: Vector3, speed: float, delta: float) -> bool:
	var d := Vector2(to.x - b.pos.x, to.z - b.pos.z)
	var dist := d.length()
	if dist < 0.03:
		return true
	b.yaw = lerp_angle(b.yaw, atan2(-d.x, -d.y), _ease(8.0, delta))
	var mv := d / dist * minf(speed * delta, dist)
	b.pos.x += mv.x
	b.pos.z += mv.y
	b.pos.y = terrain.height(b.pos.x, b.pos.z) + _stand(b, b.pitch)
	var leg: float = b.sp.legs.len * b.node.scale.y
	b.step += speed / maxf(leg * 1.2, 0.01) * PI * delta
	b.stride = 0.4
	return false


# --- espécies ---

## Gaivotão e tesourão: voam em círculos (o tesourão quase sem bater as asas).
func _circler(b: Bird, delta: float) -> void:
	match b.state:
		FLY:
			if _night(b):
				_roost(b)
				return
			b.timer -= delta
			if b.timer <= 0.0:
				if b.sp.beh == "gull" and _rng.randf() < 0.45:
					_choose_landing(b)
					return
				_new_circle(b)
			_flap_glide(b, delta)
			_circle(b, delta)
		LAND:
			if _approach(b, delta):
				_touchdown(b)
		REST, WATER:
			_idle(b, delta)
			if _scared(b) or (b.timer <= 0.0 and not _night(b)):
				_begin_takeoff(b)
		TAKEOFF:
			if _takeoff(b, delta):
				b.state = FLY
				_new_circle(b)


## Atobá: patrulha o mar alto e mergulha de cabeça; boia e levanta voo de novo.
func _plunge(b: Bird, delta: float) -> void:
	match b.state:
		FLY:
			if _night(b):
				_roost(b)
				return
			_flap_glide(b, delta)
			_patrol(b, delta)
			b.timer -= delta
			if b.timer <= 0.0:
				var depth: float = _wl - terrain.height(b.pos.x, b.pos.z)
				if depth > 3.0 and b.pos.y > _wl + 9.0:
					b.state = DIVE
				else:
					b.timer = 2.0
		DIVE:
			if _dive(b, delta, 17.0, -1.3):
				_splash_at(b.pos, 1.0)
				b.state = UNDER
				b.timer = 1.2
		UNDER:
			b.timer -= delta
			var k := 1.0 - clampf(b.timer / 1.2, 0.0, 1.0)
			b.speed = lerpf(b.speed, 0.6, _ease(3.0, delta))
			b.pos += _fwd(b.yaw) * b.speed * delta
			b.pos.y = _wl - sin(k * PI) * 1.5 + _float_h(b) * k
			b.pitch = lerpf(-1.2, 0.4, k)
			if b.timer <= 0.0:
				b.state = WATER
				b.land_kind = SEA
				b.pitch = 0.0
				b.sweep = 0.0
				b.timer = _rng.randf_range(3.0, 8.0)
				_splash_at(b.pos, 0.2)
		WATER, REST:
			_idle(b, delta)
			if _scared(b) or (b.timer <= 0.0 and not _night(b)):
				_begin_takeoff(b)
		LAND:
			if _approach(b, delta):
				_touchdown(b)
		TAKEOFF:
			if _takeoff(b, delta):
				b.state = FLY
				_new_patrol(b)


## Trinta-réis: voa perto da costa olhando para baixo, para no ar batendo as
## asas e às vezes mergulha no raso e sai na hora.
func _tern(b: Bird, delta: float) -> void:
	match b.state:
		FLY:
			if _night(b):
				_roost(b)
				return
			b.flapping = true
			b.flap_mult = 1.0
			b.amp_mult = 1.0
			b.look = Vector2(0.0, -0.35)
			_patrol(b, delta)
			b.timer -= delta
			if b.timer <= 0.0 and _wl - terrain.height(b.pos.x, b.pos.z) > 0.8:
				b.state = HOVER
				b.timer = _rng.randf_range(1.2, 2.8)
		HOVER:
			b.timer -= delta
			b.speed = lerpf(b.speed, 0.0, _ease(2.5, delta))
			b.vy = lerpf(b.vy, 0.0, _ease(3.0, delta))
			b.pos += _fwd(b.yaw) * b.speed * delta + Vector3.UP * (b.vy + sin(_t * 3.0 + b.seed * 5.0) * 0.15) * delta
			b.pitch = lerpf(b.pitch, 0.55, _ease(3.0, delta))
			b.roll = lerpf(b.roll, 0.0, _ease(4.0, delta))
			b.flapping = true
			b.flap_mult = 1.9
			b.amp_mult = 1.25
			b.look = Vector2(0.0, -0.9)
			if b.timer <= 0.0:
				b.flap_mult = 1.0
				b.amp_mult = 1.0
				if _rng.randf() < 0.6:
					b.state = DIVE
					b.speed = 2.0
				else:
					b.state = FLY
					b.timer = _rng.randf_range(5.0, 12.0)
		DIVE:
			if _dive(b, delta, 11.0, -1.05):
				_splash_at(b.pos, 0.45)
				b.state = TAKEOFF
				b.land_kind = GROUND
				b.timer = 1.0
				b.speed = 2.5
				b.vy = 3.0
				b.sweep = 0.0
				b.pitch = 0.6
		LAND:
			if _approach(b, delta):
				_touchdown(b)
		REST, WATER:
			_idle(b, delta)
			if _scared(b) or (b.timer <= 0.0 and not _night(b)):
				_begin_takeoff(b)
		TAKEOFF:
			if _takeoff(b, delta):
				b.state = FLY
				_new_patrol(b)


## Garça: anda devagar no raso, para e dá botes; se a Claire chega perto, voa
## baixinho para outro trecho da costa.
func _wade(b: Bird, delta: float) -> void:
	match b.state:
		REST:
			_idle(b, delta)
			if _scared(b):
				var a := _angle_of(b.pos)
				var away := 1.0
				if _player_pos.is_finite():
					away = -signf(wrapf(_angle_of(_player_pos) - a, -PI, PI))
					if away == 0.0:
						away = 1.0
				b.target = _wade_spot(a + away * _rng.randf_range(0.4, 0.9))
				b.alt = _rng.randf_range(b.sp.alt[0], b.sp.alt[1])
				_begin_takeoff(b)
		TAKEOFF:
			if _takeoff(b, delta):
				b.state = FLY
		FLY:
			b.flapping = true
			var flat := Vector2(b.target.x - b.pos.x, b.target.z - b.pos.z).length()
			if flat < 28.0:
				_begin_land(b, b.target, GROUND)
			else:
				_fly(b, b.target + Vector3.UP * b.alt, b.sp.speed, delta, 3.0)
		LAND:
			if _approach(b, delta):
				_touchdown(b)


## Bando de maçaricos: anda junto pela praia, cada um correndo atrás da beira
## d'água que sobe e desce; com susto, o bando inteiro voa baixinho sobre o mar
## e pousa mais adiante.
func _spawn_flock(index: int, around: Vector3) -> int:
	var sp: Dictionary = Species.LIST[index]
	var g := Group.new()
	g.angle = _angle_of(around) + _rng.randf_range(-0.1, 0.1) if around.is_finite() else _rng.randf() * TAU
	g.dir = 1.0 if _rng.randf() < 0.5 else -1.0
	g.timer = _rng.randf_range(5.0, 15.0)
	var n: int = sp.get("flock", 8)
	for i in n:
		var b := _make(index)
		b.group = g
		b.slot = Vector3(_rng.randf_range(-3.5, 3.5), _rng.randf_range(0.0, 0.05), _rng.randf())
		g.birds.append(b)
		_set_rest(b, _waterline(g, b), GROUND)
		b.yaw = _yaw_to(Vector3(sin(g.angle), 0.0, cos(g.angle)))
	_groups.append(g)
	return n


## Ponto da beira d'água para este maçarico (cada um na sua altura e no seu lugar).
func _waterline(g: Group, b: Bird) -> Vector3:
	var ang: float = g.angle + b.slot.x / maxf(_shore_r(g.angle), 20.0)
	var want: float = _wl + 0.025 + b.slot.y + (0.6 if day_cycle.daylight < 0.2 else 0.0)
	var off := -0.5
	for k in 3:
		var p := _shore_point(ang, off)
		off = clampf(off + (p.y - want) / 0.08, -12.0, 8.0)
	return _shore_point(ang, off)


func _flock_step(g: Group, delta: float) -> void:
	var night: bool = day_cycle.daylight < 0.2
	if not g.flying:
		g.timer -= delta
		if g.timer <= 0.0:
			g.timer = _rng.randf_range(8.0, 25.0)
			if _rng.randf() < 0.35:
				g.dir = -g.dir
		if not night:
			g.angle += g.dir * 0.22 / maxf(_shore_r(g.angle), 20.0) * delta
		var scared := false
		for b in g.birds:
			if b.state == REST and _scared(b):
				scared = true
				break
		if scared or (not night and _rng.randf() < delta / 120.0):
			_flock_takeoff(g)
		return
	g.t += delta
	var k := clampf(g.t / g.dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var arc := sin(k * PI)
	var p := _shore_point(lerpf(g.from, g.to, e), 2.0 + 14.0 * arc)
	p.y = _wl + 0.6 + 3.2 * arc + sin(g.t * 2.1) * 0.3
	var v := (p - g.lead) / maxf(delta, 0.0001)
	g.lead = p
	if Vector2(v.x, v.z).length() > 0.5:
		var ny := _yaw_to(v)
		g.lead_rate = lerpf(g.lead_rate, wrapf(ny - g.lead_yaw, -PI, PI) / maxf(delta, 0.0001), _ease(4.0, delta))
		g.lead_yaw = ny
	if k >= 1.0:
		g.flying = false
		g.angle = g.to
		for b in g.birds:
			_begin_land(b, _waterline(g, b), GROUND)


func _flock_takeoff(g: Group) -> void:
	var r := maxf(_shore_r(g.angle), 30.0)
	var dist := _rng.randf_range(35.0, 70.0)
	var sgn := g.dir
	if _player_pos.is_finite():
		var s := -signf(wrapf(_angle_of(_player_pos) - g.angle, -PI, PI))
		if s != 0.0:
			sgn = s
	g.dir = sgn
	g.flying = true
	g.t = 0.0
	g.from = g.angle
	g.to = g.angle + sgn * dist / r
	g.dur = dist / 8.0 + 1.0
	var c := Vector3.ZERO
	for b in g.birds:
		c += b.pos
		b.state = FLY
		b.flapping = true
		b.sleep = 0.0
	g.lead = c / maxf(g.birds.size(), 1)
	var tangent := Vector3(cos(g.angle), 0.0, -sin(g.angle)) * sgn
	g.lead_yaw = _yaw_to(tangent)
	g.lead_rate = 0.0
	if not g.birds.is_empty():
		_play_call(g.birds[0])


func _sanderling(b: Bird, delta: float) -> void:
	var g: Group = b.group
	match b.state:
		FLY:
			var goal := g.lead + Basis(Vector3.UP, g.lead_yaw) * Vector3(b.slot.x * 0.3, b.slot.x * 0.06 + sin(_t * 3.0 + b.seed * 30.0) * 0.08, b.slot.z * 1.6 + 0.4)
			var prev := b.pos
			b.pos = b.pos.lerp(goal, _ease(5.0, delta))
			var v := (b.pos - prev) / maxf(delta, 0.0001)
			var flat := Vector2(v.x, v.z).length()
			b.speed = v.length()
			if flat > 0.3:
				b.yaw = lerp_angle(b.yaw, _yaw_to(v), _ease(8.0, delta))
			b.pitch = lerpf(b.pitch, clampf(atan2(v.y, maxf(flat, 0.5)), -0.5, 0.5), _ease(6.0, delta))
			b.roll = lerpf(b.roll, clampf(g.lead_rate * 0.5, -1.0, 1.0), _ease(6.0, delta))
			b.flapping = true
			b.legs = move_toward(b.legs, 0.0, delta * 4.0)
		LAND:
			if _approach(b, delta):
				_touchdown(b)
				b.act_timer = 0.0
		REST:
			b.legs = 1.0
			b.flapping = false
			b.sleep = move_toward(b.sleep, 1.0 if day_cycle.daylight < 0.2 else 0.0, delta * 0.5)
			b.pitch = lerpf(b.pitch, 0.0, _ease(3.0, delta))
			b.act_timer -= delta
			if b.act_timer <= 0.0 or not b.walk_to.is_finite():
				b.act_timer = _rng.randf_range(0.12, 0.25)
				b.walk_to = _waterline(g, b)
			var d := Vector2(b.walk_to.x - b.pos.x, b.walk_to.z - b.pos.z).length()
			if d > 0.12:
				_walk(b, b.walk_to, b.sp.walk * clampf(d / 0.6, 0.35, 1.0), delta)
				b.peck = 0.0
			elif b.sleep < 0.5:
				if b.peck > 0.0:
					b.peck += delta / 0.35
					if b.peck >= 1.0:
						b.peck = 0.0
				elif _rng.randf() < delta * 1.2:
					b.peck = 0.001
				_look(b, delta)


## Casal de araras: pousado no alto de uma palmeira, de tempos em tempos voa
## junto (o segundo do lado do primeiro) para outra palmeira, gritando.
func _spawn_pair(index: int, around: Vector3) -> int:
	var near := around if around.is_finite() else _shore_point(_rng.randf() * TAU, -40.0)
	var i := _free_perch(["palm"], near, 1000.0)
	if i < 0:
		return 0
	var g := Group.new()
	for k in 2:
		var b := _make(index)
		b.group = g
		g.birds.append(b)
	_pair_perch(g, i)
	for k in 2:
		_set_rest(g.birds[k], g.spots[k], PERCH, g.yaw)
	g.timer = _rng.randf_range(15.0, 45.0)
	_groups.append(g)
	return 2


func _pair_perch(g: Group, i: int) -> void:
	if g.palm >= 0:
		perches[g.palm].taken = false
	g.palm = i
	perches[i].taken = true
	var p: Vector3 = perches[i].pos
	g.yaw = _rng.randf() * TAU
	var side := Vector3(cos(g.yaw), 0.0, -sin(g.yaw))
	g.spots = [p + side * 0.2, p - side * 0.2]


func _pair_step(g: Group, delta: float) -> void:
	if g.flying:
		for b in g.birds:
			if b.state != REST:
				return
		g.flying = false
		return
	if day_cycle.daylight >= 0.2:
		g.timer -= delta
	var scared := false
	for b in g.birds:
		if b.state == REST and _scared(b):
			scared = true
	if g.timer > 0.0 and not scared:
		return
	g.timer = _rng.randf_range(20.0, 50.0)
	var i := _free_perch(["palm"], g.birds[0].pos, 110.0, 20.0)
	if i < 0:
		return
	_pair_perch(g, i)
	g.flying = true
	for k in g.birds.size():
		var b: Bird = g.birds[k]
		_begin_takeoff(b)
		b.target = g.spots[k]
		b.land_yaw = g.yaw
		b.timer += k * 0.4
	_play_call(g.birds[0])


func _macaw(b: Bird, delta: float) -> void:
	var g: Group = b.group
	match b.state:
		REST:
			_idle(b, delta)
		TAKEOFF:
			if _takeoff(b, delta):
				b.state = FLY
		FLY:
			b.flapping = true
			var lead: Bird = g.birds[0]
			var flat := Vector2(b.target.x - b.pos.x, b.target.z - b.pos.z).length()
			if flat < 14.0 and (b == lead or lead.state != FLY):
				_begin_land(b, b.target, PERCH, -1, b.land_yaw)
			elif b == lead:
				_fly(b, b.target + Vector3.UP * 5.0, b.sp.speed, delta)
			else:
				var slot := lead.pos + Basis(Vector3.UP, lead.yaw) * Vector3(1.2, 0.3, 1.0)
				var gap := b.pos.distance_to(slot)
				_fly(b, slot + _fwd(lead.yaw) * 3.0, b.sp.speed * clampf(0.85 + gap * 0.1, 0.8, 1.5), delta)
		LAND:
			if _approach(b, delta):
				_touchdown(b)


## Beija-flor: para no ar na frente de uma flor, depois dispara até outra.
func _humming(b: Bird, delta: float) -> void:
	match b.state:
		HOVER:
			if _night(b):
				_flower_rest(b)
				return
			b.timer -= delta
			var wobble := Vector3(sin(_t * 1.7 + b.seed * 9.0) * 0.02, sin(_t * 2.3 + b.seed * 5.0) * 0.03, 0.0)
			b.pos = b.pos.lerp(b.target + wobble, _ease(5.0, delta))
			if is_finite(b.land_yaw):
				b.yaw = lerp_angle(b.yaw, b.land_yaw, _ease(6.0, delta))
			b.pitch = lerpf(b.pitch, 0.6, _ease(5.0, delta))
			b.roll = lerpf(b.roll, 0.0, _ease(5.0, delta))
			b.flapping = true
			b.peck = 0.0
			b.look = Vector2(sin(_t * 1.3 + b.seed * 3.0) * 0.3, -0.1)
			if b.timer <= 0.0 or _scared(b):
				_next_flower(b)
		FLY:
			var to := b.target - b.pos
			var d := to.length()
			var goal := b.target
			if d > 1.5:
				goal += Vector3.UP * minf(d * 0.25, 2.0)
			var step := goal - b.pos
			var sd := step.length()
			b.speed = minf(b.sp.speed, d * 3.0 + 0.4)
			if sd > 0.0001:
				b.pos += step / sd * minf(b.speed * delta, sd)
			b.pos.y = maxf(b.pos.y, terrain.height(b.pos.x, b.pos.z) + 0.25)
			if d > 0.3:
				b.yaw = lerp_angle(b.yaw, _yaw_to(to), _ease(10.0, delta))
			b.pitch = lerpf(b.pitch, 0.15, _ease(6.0, delta))
			b.flapping = true
			if d < 0.05:
				if b.act == 9:
					b.act = 0
					_set_rest(b, b.target - Vector3.UP * _stand(b), PERCH, b.yaw)
					b.timer = _rng.randf_range(4.0, 8.0)
				else:
					b.state = HOVER
					b.timer = _rng.randf_range(1.5, 4.0)
		REST:
			_idle(b, delta)
			if not _night(b) and (b.timer <= 0.0 or _scared(b)):
				b.unfold = 1.0
				b.legs = 0.0
				_next_flower(b)


func _next_flower(b: Bird) -> void:
	var options: Array = []
	for f in flowers:
		var d: float = (f[0] as Vector3).distance_to(b.home)
		if d < 25.0 and (f[0] as Vector3).distance_to(b.pos) > 0.6:
			options.append(f)
	b.state = FLY
	b.act = 0
	if options.is_empty():
		var a := _rng.randf() * TAU
		b.target = b.home + Vector3(cos(a), 1.0, sin(a)) * 2.0
		b.land_yaw = INF
		return
	var f: Array = options[_rng.randi() % options.size()]
	var n: Vector3 = f[1]
	b.target = f[0] + n * 0.11
	b.land_yaw = _yaw_to(-Vector3(n.x, 0.0, n.z)) if Vector2(n.x, n.z).length() > 0.1 else b.yaw


## À noite o beija-flor dorme encolhido num arbusto.
func _flower_rest(b: Bird) -> void:
	var f := _nearest_flower(b.pos)
	if f.is_empty():
		_set_rest(b, Vector3(b.pos.x, terrain.height(b.pos.x, b.pos.z), b.pos.z), GROUND, b.yaw)
		return
	b.state = FLY
	b.act = 9
	b.target = f[0] + (f[1] as Vector3) * 0.04 + Vector3.UP * (0.03 + _stand(b))


# --- animação ---

func _animate(b: Bird, delta: float) -> void:
	var sp := b.sp
	b.phase = fmod(b.phase + TAU * sp.flap_hz * b.flap_mult * (0.92 + 0.16 * b.seed) * delta, TAU * 64.0)
	var want: float = sp.flap_amp * b.amp_mult if b.flapping else 0.0
	b.amp = lerpf(b.amp, want, _ease(5.0, delta))
	var open := 1.0
	match b.state:
		REST, WATER, UNDER:
			open = 0.0
		DIVE:
			open = 1.0 if b.pos.y > _wl + 4.0 else 0.0
	b.unfold = move_toward(b.unfold, open, delta * (5.0 if open < b.unfold else 4.0))
	if b.state != DIVE:
		b.sweep = lerpf(b.sweep, 0.0, _ease(4.0, delta))
	var g: Array = sp.glide
	var s := sin(b.phase)
	var up_stroke := maxf(cos(b.phase), 0.0)
	var fold := 1.0 - b.unfold
	var wings_on := b.unfold > 0.03
	for i in 2:
		var side := 1.0 - 2.0 * i
		var sh: Node3D = b.shoulders[i]
		sh.visible = wings_on
		if not wings_on:
			continue
		sh.rotation = Vector3(0.0, -side * (b.sweep * 0.9 + fold * 1.4), side * (g[0] + b.amp * s + b.lift + fold * 0.3))
		var sc := lerpf(0.35, 1.0, b.unfold)
		sh.scale = Vector3(sc, sc, sc)
		var wr: Node3D = b.wrists[i]
		wr.rotation = Vector3(0.0, -side * (g[2] + b.amp * 0.6 * up_stroke + b.sweep * 0.5 + fold * 0.8),
				side * (g[1] + b.amp * 0.55 * sin(b.phase - 0.9) - b.lift * 0.5))
	b.folded.visible = b.unfold < 0.75

	# pernas: em pé acompanham o chão; voando ficam recolhidas (a garça as leva esticadas para trás)
	b.stride = lerpf(b.stride, 0.0, _ease(4.0, delta))
	var trail: bool = sp.get("trail_legs", false)
	var legs_on := b.legs > 0.03 or (trail and b.state in [FLY, TAKEOFF, LAND])
	for i in 2:
		var hip: Node3D = b.hips[i]
		hip.visible = legs_on
		if legs_on:
			var swing := sin(b.step + PI * i) * b.stride
			hip.rotation.x = -(b.pitch + b.lean) * b.legs - 1.45 * (1.0 - b.legs) + swing

	# cabeça: olha em volta, bica, fica nivelada no voo, se esconde nas costas para dormir
	var pk := 0.0
	if b.peck > 0.0:
		pk = sin(PI * pow(clampf(b.peck, 0.0, 1.0), 0.6))
	b.lean = lerpf(b.lean, -pk * sp.get("peck", 0.6) * 0.35, _ease(14.0, delta))
	b.head_rot = b.head_rot.lerp(b.look, _ease(12.0, delta))
	var flying := b.state in [FLY, TAKEOFF, LAND, DIVE, HOVER]
	var neck := Vector3(b.head_rot.y - pk * sp.get("peck", 0.6) * 0.65, b.head_rot.x, 0.0)
	if flying:
		neck = Vector3(-b.pitch * 0.6 + b.head_rot.y * 0.5, b.head_rot.x * 0.3, -b.roll * 0.4)
	if b.sleep > 0.0:
		var tuck := Vector3(0.15, 0.5, 0.0) if b.head_fly else Vector3(-0.35, 2.6 * (1.0 if b.seed > 0.5 else -1.0), 0.0)
		neck = neck.lerp(tuck, smoothstep(0.0, 1.0, b.sleep))
	b.neck.rotation = neck
	if b.head_fly:
		var fly_head := flying or b.sleep > 0.5
		b.head_fly.visible = fly_head
		b.head.visible = not fly_head


func _apply(b: Bird) -> void:
	b.node.position = b.pos + Vector3.UP * b.bob
	b.node.rotation = Vector3(b.pitch + b.lean, b.yaw, b.roll)


# --- sons e respingos ---

func _build_sound() -> void:
	_calls = {
		"gull": AudioGen.gull_call(), "tern": AudioGen.tern_call(), "booby": AudioGen.booby_call(),
		"egret": AudioGen.egret_call(), "sanderling": AudioGen.sanderling_call(), "macaw": AudioGen.macaw_call(),
		"hummingbird": AudioGen.hummingbird_call(),
	}
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 9.0
		p.max_distance = 110.0
		add_child(p)
		_voices.append(p)


func _maybe_call(b: Bird, delta: float) -> void:
	if not b.sp.has("call"):
		return
	b.call_timer -= delta
	if b.call_timer > 0.0:
		return
	var gap: Array = b.sp.call_gap
	b.call_timer = _rng.randf_range(gap[0], gap[1])
	if b.sleep > 0.3 or b.state in [UNDER, DIVE]:
		return
	var resting := b.state in [REST, WATER]
	if resting and b.sp.beh in ["pair", "flock"] and _rng.randf() < 0.75:
		return
	_play_call(b)


func _play_call(b: Bird) -> void:
	if not _player_pos.is_finite() or b.pos.distance_to(_player_pos) > 100.0:
		return
	var stream: AudioStream = _calls.get(b.sp.get("call", ""))
	if stream == null:
		return
	var v := _voices[_voice_i]
	_voice_i = (_voice_i + 1) % _voices.size()
	v.stream = stream
	v.global_position = b.pos
	v.volume_db = b.sp.get("call_db", -6.0)
	v.pitch_scale = _rng.randf_range(0.92, 1.1)
	v.play()


func _build_splashes() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.04
	drop.height = 0.08
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.98, 1.0)
	drop.material = mat
	var sound := AudioGen.splash()
	for i in 3:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.amount = 50
		p.lifetime = 0.9
		p.explosiveness = 0.95
		p.direction = Vector3.UP
		p.spread = 30.0
		p.gravity = Vector3(0, -9.8, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		p.mesh = drop
		add_child(p)
		_splashes.append(p)
		var s := AudioStreamPlayer3D.new()
		s.stream = sound
		s.unit_size = 8.0
		s.max_distance = 90.0
		add_child(s)
		_splash_sounds.append(s)


func _splash_at(p: Vector3, strength: float) -> void:
	var e := _splashes[_splash_i]
	var s := _splash_sounds[_splash_i]
	_splash_i = (_splash_i + 1) % _splashes.size()
	e.global_position = Vector3(p.x, _wl + 0.03, p.z)
	e.amount = int(12 + 50 * strength)
	e.initial_velocity_min = 1.0 + 2.0 * strength
	e.initial_velocity_max = 2.0 + 4.5 * strength
	e.restart()
	if _player_pos.is_finite() and p.distance_to(_player_pos) < 80.0:
		s.global_position = e.global_position
		s.volume_db = lerpf(-16.0, -4.0, strength)
		s.pitch_scale = lerpf(1.5, 1.0, strength)
		s.play()


# --- quadro a quadro ---

func _process(delta: float) -> void:
	if sea == null:
		return
	_t += delta
	_wl = sea.level()
	_player_pos = player.global_position if player else Vector3.INF
	for g in _groups:
		if g.birds.is_empty():
			continue
		if g.birds[0].sp.beh == "flock":
			_flock_step(g, delta)
		else:
			_pair_step(g, delta)
	for b in _birds:
		match b.sp.beh:
			"gull", "soar":
				_circler(b, delta)
			"plunge":
				_plunge(b, delta)
			"tern":
				_tern(b, delta)
			"wade":
				_wade(b, delta)
			"flock":
				_sanderling(b, delta)
			"pair":
				_macaw(b, delta)
			"humming":
				_humming(b, delta)
		_animate(b, delta)
		_apply(b)
		_maybe_call(b, delta)
	_check_spotted(delta)


## Na primeira vez que a Claire chega perto de cada espécie, conta o que ela é.
func _check_spotted(delta: float) -> void:
	_spot_timer -= delta
	if _spot_timer > 0.0 or not _player_pos.is_finite():
		return
	_spot_timer = 0.3
	for b in _birds:
		if _seen.has(b.index):
			continue
		var d: float = b.pos.distance_to(_player_pos)
		if b.sp.get("spot_flat", false):
			d = Vector2(b.pos.x - _player_pos.x, b.pos.z - _player_pos.z).length()
		if d < b.sp.spot:
			_seen[b.index] = true
			spotted.emit("%s — %s" % [b.sp.name, b.sp.fact])
			_spot_timer = 6.0
			return
