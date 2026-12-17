extends CharacterBody3D
## Charlotte, a vira-lata caramelo que mora na frente do farol. Sozinha, ela
## passeia por ali: anda, fareja o chão, senta e olha o movimento. Quando a
## Claire chega perto, ela vem correndo fazer festa e depois segue a Claire, do
## lado esquerdo e um pouco atrás (o lugar do Cebola é à frente e à direita).
## De vez em quando faz festa de novo: reverência, pulos em pé pedindo carinho,
## voltinhas, pulinhos e latidinhos.
##
## Ela não sai de perto do farol: se a Claire vai além do raio dela, ela para na
## beira e fica olhando; com a Claire longe por um tempo, volta a passear. Também
## não entra no mar (espera na beira da água) nem no farol (espera do lado da
## porta e, quando a Claire sai depois de um tempo, faz festa).
## O corpo nunca gira: só o Model vira para onde ela anda.

const CharlotteModel := preload("res://player/charlotte_model.gd")
const DogModel := preload("res://player/dog_model.gd")
const AudioGen := preload("res://world/audio_gen.gd")

enum Mode { WANDER, GREET, PARTY, FOLLOW, WAIT, HOME }

## Raio (metros, em volta do farol) de onde ela não sai.
const HOME_RADIUS := 25.0
## Passeando, ela vai a pontos até esta distância da frente da porta.
const WANDER_RADIUS := 10.0
## A casa dela: este tanto à frente da porta do farol.
const HOME_AHEAD := 4.0
## Quão perto a Claire tem de chegar para ela ver e vir.
const NOTICE_DIST := 16.0
## Lugar dela em relação à Claire, seguindo (metros): à esquerda e um pouco atrás.
const SIDE := 1.3
const BEHIND := 0.5
## Na festa ela chega pertinho assim da Claire; em pé, mais ainda, para as
## patas da frente quase encostarem nela.
const PARTY_DIST := 1.15
const STAND_DIST := 0.95
const WALK_SPEED := 1.2
const TROT_SPEED := 3.4
const RUN_SPEED := 9.5
const SWIM_SPEED := 4.0
const ACCEL := 26.0
const GRAVITY := 28.0
## Pulinho para subir degrau, pedra ou raiz em que ela empacou.
const HOP := 5.2
## Pulinho da festa.
const PARTY_HOP := 3.4
## Profundidade (patas abaixo da superfície) em que ela passa a nadar, em que
## boia e em que volta a ficar em pé (as do Cebola, maiores porque ela é mais alta).
const SWIM_ENTER := 0.44
const SWIM_FLOAT := 0.50
const SWIM_EXIT := 0.36
## Água acima do chão em que ela ainda pisa (mais fundo que isso ela não vai).
const WADE := 0.12
## O farol e a base dele, com folga: ela contorna em vez de bater.
const TOWER_CLEAR := 5.4
## Camadas que ela enxerga e em que bate (o chão e o cenário, e os guarda-corpos
## e móveis do farol); ela fica na camada 3, como o Cebola.
const SOLID_MASK := 1 | 2
const LAYER := 4
## Parada ao lado da Claire parada, senta depois deste tempo.
const SIT_AFTER := 9.0
## Presa (empacada) por este tempo seguindo a Claire, ela reaparece no lugar dela.
const STUCK_GIVE_UP := 4.0
## Com a Claire fora do alcance por este tempo (e longe), ela volta a passear.
const FORGET_AFTER := 8.0
## Sem a Claire por perto por este tempo, ela faz festa quando a Claire volta.
const MISS_AFTER := 25.0
## Entre uma festa e outra, seguindo a Claire (segundos, sorteado entre os dois).
const PARTY_GAP := Vector2(18.0, 40.0)
## Duração de cada truque da festa (segundos).
const STEP_TIME := {"em-pe": 1.4, "reverencia": 1.2, "volta": 0.9, "pulinhos": 1.1}
## A festa de chegada, sempre igual: pulinhos, em pé, voltinha, reverência e em pé.
const GREETING := ["pulinhos", "em-pe", "volta", "reverencia", "em-pe"]
## Quantas versões do latidinho existem.
const YIPS := 4

## O mar (sea.gd: level()), o terreno (terrain.gd: height(x, z)), a Claire, o
## Cebola (ela não esbarra nele) e o farol (lighthouse.gd: entrance(), inside()).
var sea: Node3D
var terrain: Node3D
var player: CharacterBody3D
var cebola: CharacterBody3D
var lighthouse: StaticBody3D
var model: Node3D
var swimming := false
var sitting := false
## Para o /status e o console: o que ela está fazendo.
var state := "passeando"
## /charlotte senta: fica sentada até a Claire se afastar.
var stay := false

var _mode := Mode.WANDER
var _rng := RandomNumberGenerator.new()
var _tower := Vector3.ZERO
var _home := Vector3.ZERO
var _door_spot := Vector3.ZERO
var _door_out := Vector3.FORWARD
var _goal := Vector3.INF
var _act := "olhando"
var _act_time := 0.0
var _trot := false
var _look := Vector3.INF
var _look_time := 0.0
var _since_seen := 1000.0
var _out_time := 0.0
var _mode_time := 0.0
var _party_timer := 20.0
var _steps: Array = []
var _step := ""
var _step_time := 0.0
var _spin_dir := 1.0
var _hop_timer := 0.0
var _settled := false
var _idle_time := 0.0
var _stuck_time := 0.0
var _lost_time := 0.0
var _edge := ""
var _happy := 0.4
var _anim_speed := 0.0
var _voice: AudioStreamPlayer3D
var _yip_task := -1
var _yip_wavs: Array = []


func _ready() -> void:
	_rng.randomize()
	collision_layer = LAYER
	collision_mask = SOLID_MASK
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.24
	shape.shape = sphere
	shape.position.y = 0.25
	add_child(shape)
	model = CharlotteModel.new()
	model.name = "Model"
	add_child(model)
	if player:
		add_collision_exception_with(player)
	if lighthouse:
		_tower = Vector3(lighthouse.global_position.x, 0.0, lighthouse.global_position.z)
		var door: Vector3 = lighthouse.entrance()
		_door_out = _flat(door - _tower).normalized()
		var side := Vector3(-_door_out.z, 0.0, _door_out.x)
		_home = door + _door_out * HOME_AHEAD
		_door_spot = door + _door_out * 1.0 + side * 1.6
	_voice = AudioStreamPlayer3D.new()
	_voice.volume_db = -4.0
	_voice.unit_size = 4.0
	_voice.max_distance = 45.0
	_voice.position.y = 0.5
	add_child(_voice)
	# os latidinhos são feitos numa thread, para não atrasar a abertura
	_yip_task = WorkerThreadPool.add_task(func() -> void:
		for i in YIPS:
			_yip_wavs.append(AudioGen.dog_yip(i)))


func _exit_tree() -> void:
	if _yip_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_yip_task)
		_yip_task = -1


# ------------------------------------------------------------ comandos

## Leva a Charlotte para a casa dela, na frente do farol, passeando.
func go_home() -> void:
	_place(_home)
	_set_mode(Mode.WANDER)
	_next_act()


## Põe a Charlotte ao lado da Claire, seguindo (console).
func come_to_claire() -> void:
	_place(_follow_spot(player.global_position, false))
	_since_seen = 0.0
	_set_mode(Mode.FOLLOW)


## Faz festa agora (console); longe da Claire, ela aparece pertinho antes.
func party() -> void:
	var ppos := player.global_position
	if _flat(ppos - global_position).length() > 3.0:
		var away := _flat(global_position - ppos).normalized()
		if away == Vector3.ZERO:
			away = Vector3.BACK
		_place(ppos + away * PARTY_DIST)
	_start_party(false)


## Distância (no chão) até o farol, para o /status.
func home_distance() -> float:
	return _flat(global_position - _tower).length()


# ------------------------------------------------------------ cada quadro

func _physics_process(delta: float) -> void:
	if player == null or sea == null or lighthouse == null:
		return
	_mode_time += delta
	var ppos := player.global_position
	var claire_dist := _flat(ppos - global_position).length()
	# perdida (caiu, foi parar longe): volta para casa
	if global_position.y < -40.0 or home_distance() > HOME_RADIUS + 15.0:
		go_home()
		return
	_unstick()
	var reach := _reachable(ppos)
	if stay and claire_dist > 6.0:
		stay = false

	model.trick = ""
	model.sniff = 0.0
	var desired := Vector3.ZERO
	match _mode:
		Mode.WANDER:
			desired = _wander(delta, ppos, claire_dist, reach)
		Mode.HOME:
			desired = _go_home_walk(ppos, claire_dist, reach)
		Mode.GREET:
			desired = _greet(ppos, claire_dist, reach)
		Mode.PARTY:
			desired = _party(delta, ppos, claire_dist, reach)
		Mode.FOLLOW:
			desired = _follow(delta, ppos, claire_dist, reach)
		Mode.WAIT:
			desired = _wait(delta, ppos, claire_dist, reach)
	# depois de decidir: assim a saudade (MISS_AFTER) vale também quando a
	# Claire aparece de repente pertinho dela
	if reach and claire_dist < 6.0:
		_since_seen = 0.0
	else:
		_since_seen += delta
	desired = _avoid_cebola(desired)
	desired = desired.limit_length(SWIM_SPEED if swimming else RUN_SPEED)
	if not sitting and model.sit_amount() > 0.05:
		desired = Vector3.ZERO  # primeiro levanta, depois anda
	_move(delta, desired)
	_face_and_animate(delta, ppos)


## A Claire está onde ela pode ir: perto do farol, no chão (nem dentro do farol,
## nem lá em cima, nem voando).
func _reachable(ppos: Vector3) -> bool:
	if _flat(ppos - _tower).length() > HOME_RADIUS + 3.0:
		return false
	if lighthouse.inside(ppos) or player.flying:
		return false
	if player.swimming:
		return true
	return ppos.y - terrain.height(ppos.x, ppos.z) < 2.0


## Dentro do farol ou lá em cima dele (varanda): ela espera na porta.
func _claire_in_lighthouse(ppos: Vector3) -> bool:
	if _flat(ppos - _tower).length() > 7.0:
		return false
	return lighthouse.inside(ppos) or ppos.y > lighthouse.global_position.y + 2.0


func _set_mode(m: Mode) -> void:
	_mode = m
	_mode_time = 0.0
	_goal = Vector3.INF
	_settled = false
	_idle_time = 0.0
	_out_time = 0.0
	_lost_time = 0.0


## Passeando perto da porta: anda até um ponto, fareja, senta ou olha em volta.
func _wander(delta: float, ppos: Vector3, claire_dist: float, reach: bool) -> Vector3:
	if reach and claire_dist < NOTICE_DIST and not player.swimming:
		if _since_seen > MISS_AFTER:
			_yip()
			_set_mode(Mode.GREET)
		else:
			_set_mode(Mode.FOLLOW)
		return Vector3.ZERO
	if _claire_in_lighthouse(ppos) and _mode_time > 2.0:
		_set_mode(Mode.WAIT)
		return Vector3.ZERO
	_act_time -= delta
	sitting = _act == "sentada"
	_happy = 0.35
	match _act:
		"andando":
			if _goal.is_finite() and _flat(_goal - global_position).length() > 0.5 and _act_time > 0.0:
				# andando devagar, às vezes vai farejando o caminho
				if not _trot and _act_time < 4.0:
					model.sniff = 0.6
				return _go(_goal, TROT_SPEED if _trot else WALK_SPEED)
			_next_act()
		"farejando":
			model.sniff = 1.0
			if _act_time <= 0.0:
				_next_act()
		_:
			if _act_time <= 0.0:
				_next_act()
	return Vector3.ZERO


## Sorteia o que ela faz agora, passeando.
func _next_act() -> void:
	var r := _rng.randf()
	if r < 0.45:
		_act = "andando"
		_goal = _wander_point()
		_trot = _rng.randf() < 0.25
		_act_time = _rng.randf_range(8.0, 14.0)
	elif r < 0.7:
		_act = "farejando"
		_act_time = _rng.randf_range(2.0, 4.5)
	elif r < 0.9:
		_act = "sentada"
		_act_time = _rng.randf_range(6.0, 14.0)
	else:
		_act = "olhando"
		_act_time = _rng.randf_range(2.0, 4.0)
		_look = global_position + Vector3(_rng.randf_range(-8, 8), 0.8, _rng.randf_range(-8, 8))
	_look_time = _rng.randf_range(2.0, 5.0)


## Um ponto de terra seca perto da casa dela, fora do farol, que ela enxerga daqui.
func _wander_point() -> Vector3:
	for i in 12:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * WANDER_RADIUS
		var p := _home + Vector3(cos(a) * r, 0.0, sin(a) * r)
		if _flat(p - _tower).length() < TOWER_CLEAR + 0.5 or not _dry(p):
			continue
		p.y = terrain.height(p.x, p.z)
		if _clear(global_position, p):
			return p
	return _home


## Voltando para casa devagar (a Claire foi embora).
func _go_home_walk(ppos: Vector3, claire_dist: float, reach: bool) -> Vector3:
	_happy = 0.3
	sitting = false
	if reach and claire_dist < NOTICE_DIST * 0.6:
		_set_mode(Mode.FOLLOW)
		return Vector3.ZERO
	if _flat(_home - global_position).length() < 1.0:
		_set_mode(Mode.WANDER)
		_next_act()
		return Vector3.ZERO
	return _go(_home, TROT_SPEED)


## Correndo para a Claire, para fazer festa.
func _greet(ppos: Vector3, claire_dist: float, reach: bool) -> Vector3:
	_happy = 1.0
	sitting = false
	if not reach or player.swimming or _mode_time > 8.0:
		_set_mode(Mode.FOLLOW)
		return Vector3.ZERO
	if claire_dist < PARTY_DIST + 0.6:
		_start_party(true)
		return Vector3.ZERO
	var away := _flat(global_position - ppos).normalized()
	return _go(ppos + away * PARTY_DIST, RUN_SPEED)


func _start_party(greeting: bool) -> void:
	_set_mode(Mode.PARTY)
	stay = false
	sitting = false
	_steps.clear()
	if greeting:
		_steps = GREETING.duplicate()
	else:
		var pool: Array = STEP_TIME.keys()
		var last := ""
		for i in _rng.randi_range(2, 3):
			var s: String = pool[_rng.randi() % pool.size()]
			while s == last:
				s = pool[_rng.randi() % pool.size()]
			_steps.append(s)
			last = s
	_party_timer = _rng.randf_range(PARTY_GAP.x, PARTY_GAP.y)
	_next_step()


func _next_step() -> void:
	if _steps.is_empty():
		_since_seen = 0.0
		_set_mode(Mode.FOLLOW)
		_settled = true
		return
	_step = _steps.pop_front()
	_step_time = STEP_TIME[_step] * _rng.randf_range(0.85, 1.15)
	_spin_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_hop_timer = 0.0
	if _rng.randf() < 0.8:
		_yip()


## Fazendo festa: um truque depois do outro, de frente para a Claire.
func _party(delta: float, ppos: Vector3, claire_dist: float, reach: bool) -> Vector3:
	_happy = 1.0
	sitting = false
	if not reach or player.swimming or claire_dist > 4.5:
		_set_mode(Mode.FOLLOW)
		return Vector3.ZERO
	_step_time -= delta
	if _step_time <= 0.0:
		_next_step()
		return Vector3.ZERO
	var desired := Vector3.ZERO
	# perto demais ela recua um pouco; longe, chega mais (menos na voltinha)
	var to := _flat(ppos - global_position)
	var near := STAND_DIST if _step == "em-pe" else PARTY_DIST
	if claire_dist < near - 0.2:
		desired = -to.normalized() * 1.2
	elif claire_dist > near + 0.15 and _step != "volta":
		desired = to.normalized() * clampf((claire_dist - near) * 3.0, 0.6, 1.8)
	match _step:
		"em-pe":
			model.trick = DogModel.TRICK_STAND
		"reverencia":
			model.trick = DogModel.TRICK_BOW
		"pulinhos":
			_hop_timer -= delta
			if _hop_timer <= 0.0 and is_on_floor():
				velocity.y = PARTY_HOP
				_hop_timer = 0.38
				if _rng.randf() < 0.35:
					_yip()
	return desired


## Seguindo a Claire, sem sair de perto do farol nem entrar no mar.
func _follow(delta: float, ppos: Vector3, claire_dist: float, reach: bool) -> Vector3:
	_happy = lerpf(_happy, 0.85 if _settled else 0.65, 1.0 - exp(-2.0 * delta))
	if _claire_in_lighthouse(ppos):
		_set_mode(Mode.WAIT)
		return Vector3.ZERO
	# fora do alcance (longe do farol, voando): espera um tempo e volta para casa
	if not reach:
		_out_time += delta
		if _out_time > FORGET_AFTER and claire_dist > 12.0:
			_set_mode(Mode.HOME)
			return Vector3.ZERO
	else:
		_out_time = 0.0
	# de vez em quando, com a Claire parada pertinho, faz festa de novo
	_party_timer -= delta
	var claire_vel := _flat(player.velocity)
	var claire_speed := claire_vel.length()
	if _party_timer <= 0.0 and reach and not player.swimming and claire_speed < 0.3 and claire_dist < 3.5 and not stay:
		_start_party(false)
		return Vector3.ZERO
	var raw := _follow_spot(ppos, false)
	var spot := _follow_spot(ppos, true)
	_edge = ""
	if spot.distance_to(raw) > 0.5:
		_edge = "agua" if not _dry(raw) and _flat(raw - _tower).length() <= HOME_RADIUS else "beira"
	var to_goal := _flat(spot - global_position)
	var dist := to_goal.length()
	var desired := Vector3.ZERO
	if _edge != "":
		# na beira: vai até lá e espera olhando para ela
		_settled = dist < 0.6
		if not _settled:
			desired = _go(spot, clampf(dist * 2.0, 1.5, RUN_SPEED))
	else:
		if _settled and (dist > 0.9 or claire_speed > 0.5):
			_settled = false
		elif not _settled and dist < 0.3 and claire_speed < 0.3:
			_settled = true
		if not _settled:
			if dist > 3.0:
				desired = _go(spot, clampf(maxf(claire_speed + 1.5, dist * 2.0), 2.5, RUN_SPEED))
			else:
				desired = claire_vel + to_goal * 2.2
		desired = _around_claire(desired, ppos)
	if stay:
		desired = Vector3.ZERO
		_settled = true
	if _settled and claire_speed < 0.3:
		_idle_time += delta
	else:
		_idle_time = 0.0
	sitting = (stay or _idle_time > SIT_AFTER or (_edge != "" and _settled and _idle_time > 2.0)) and not swimming
	return desired


## O lugar dela ao lado da Claire. limited: sem sair do raio do farol, sem entrar
## no mar e sem atravessar o farol.
func _follow_spot(ppos: Vector3, limited: bool) -> Vector3:
	var yaw: float = player.model.rotation.y
	var f := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var r := Vector3(cos(yaw), 0.0, -sin(yaw))
	var s := ppos - r * SIDE - f * BEHIND
	if not limited:
		return s
	var rel := _flat(s - _tower)
	if rel.length() > HOME_RADIUS:
		s = _tower + rel.normalized() * HOME_RADIUS
	if not _dry(s):
		s = _shore(s)
	rel = _flat(s - _tower)
	if rel.length() < TOWER_CLEAR:
		var pushed := _tower + rel.normalized() * TOWER_CLEAR
		if _dry(pushed):
			s = pushed
	s.y = terrain.height(s.x, s.z)
	return s


## Esperando a Claire sair do farol, do lado da porta.
func _wait(delta: float, ppos: Vector3, claire_dist: float, reach: bool) -> Vector3:
	if not _claire_in_lighthouse(ppos):
		if reach:
			# ficou um tempão lá dentro: festa quando ela sai
			if _mode_time > MISS_AFTER * 0.8:
				_yip()
				_set_mode(Mode.GREET)
			else:
				_set_mode(Mode.FOLLOW)
			return Vector3.ZERO
		if _mode_time > FORGET_AFTER:
			_set_mode(Mode.HOME)
			return Vector3.ZERO
	var dist := _flat(_door_spot - global_position).length()
	_happy = 0.3
	if dist > 0.5:
		sitting = false
		return _go(_door_spot, TROT_SPEED)
	sitting = true
	return Vector3.ZERO


## Empacada há um tempo: passeando, ela desiste e faz outra coisa; voltando
## para casa, aparece lá; seguindo a Claire ou esperando, aparece no lugar dela.
func _unstick() -> void:
	match _mode:
		Mode.WANDER:
			if _lost_time > 1.5:
				_lost_time = 0.0
				_next_act()
		Mode.HOME:
			if _lost_time > 1.5:
				go_home()
		Mode.FOLLOW, Mode.GREET:
			if _lost_time > STUCK_GIVE_UP:
				var mode := _mode
				_place(_follow_spot(player.global_position, true))
				_set_mode(mode)
		Mode.WAIT:
			if _lost_time > STUCK_GIVE_UP:
				_place(_door_spot)
				_lost_time = 0.0


# ------------------------------------------------------------ andar

## Velocidade para ir até goal, freando na chegada e contornando o farol.
func _go(goal: Vector3, speed: float) -> Vector3:
	var to := _flat(goal - global_position)
	var d := to.length()
	if d < 0.05:
		return Vector3.ZERO
	var aim := _around_tower(goal)
	var dir := _flat(aim - global_position).normalized()
	return dir * minf(speed, maxf(d * 2.5, 0.6))


## Se o caminho até goal passa pelo farol, devolve um ponto ao lado dele, pelo
## lado mais curto.
func _around_tower(goal: Vector3) -> Vector3:
	var a := _flat(global_position - _tower)
	var b := _flat(goal - _tower)
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return goal
	var t := clampf(-a.dot(ab) / len2, 0.0, 1.0)
	if (a + ab * t).length() > TOWER_CLEAR:
		return goal
	var out := a.normalized()
	var side := 1.0 if a.cross(b).y > 0.0 else -1.0
	var tangent := Vector3(-out.z, 0.0, out.x) * side
	return _tower + (out + tangent * 1.2).normalized() * (TOWER_CLEAR + 1.0)


## Terra seca (ou água rasinha) em p.
func _dry(p: Vector3) -> bool:
	return terrain.height(p.x, p.z) > sea.level() - WADE


## A beira da água entre p (no mar) e ela: o primeiro ponto seco indo de p até
## onde ela está (ou até a casa dela, se ela estiver na água).
func _shore(p: Vector3) -> Vector3:
	var from := global_position if _dry(global_position) else _home
	var to := _flat(from - p)
	var steps := maxi(1, int(to.length() / 0.4))
	for i in range(1, steps + 1):
		var q := p + to * (float(i) / steps)
		if _dry(q):
			return q
	return from


func _clear(a: Vector3, b: Vector3, height := 0.35) -> bool:
	var up := Vector3.UP * height
	var q := PhysicsRayQueryParameters3D.create(a + up, b + up, SOLID_MASK, [get_rid(), player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Não atravessa a Claire: perto dela, empurra para fora e contorna pela esquerda
## dela (onde fica o lugar da Charlotte).
func _around_claire(desired: Vector3, ppos: Vector3) -> Vector3:
	if player.swimming and player.underwater:
		return desired
	var away := _flat(global_position - ppos)
	var d := away.length()
	if d < 0.001 or d > 1.5:
		return desired
	var out := away / d
	if d < 0.95:
		desired += out * (0.95 - d) * 8.0
	if desired.length() > 0.5 and desired.normalized().dot(-out) > 0.3:
		var tangent := Vector3(-out.z, 0.0, out.x)
		var yaw: float = player.model.rotation.y
		var left := -Vector3(cos(yaw), 0.0, -sin(yaw))
		if tangent.dot(left) < 0.0:
			tangent = -tangent
		desired += tangent * desired.length() * 0.8
	return desired


## Não esbarra no Cebola (os dois ficam na mesma camada e não se veem).
func _avoid_cebola(desired: Vector3) -> Vector3:
	if cebola == null:
		return desired
	var away := _flat(global_position - cebola.global_position)
	var d := away.length()
	if d < 0.001 or d > 1.0:
		return desired
	return desired + away / d * (1.0 - d) * 5.0


## Física: acelera até desired, nada na água, cai, pula quando empaca.
func _move(delta: float, desired: Vector3) -> void:
	var horizontal := _flat(velocity).move_toward(desired, ACCEL * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var surface: float = sea.level()
	var depth := surface - global_position.y
	var ground: float = terrain.height(global_position.x, global_position.z)
	if not swimming and depth > SWIM_ENTER:
		swimming = true
	elif swimming and (ground > surface - SWIM_EXIT or (is_on_floor() and depth < SWIM_EXIT)):
		swimming = false
	if swimming:
		var below := surface - SWIM_FLOAT - global_position.y
		velocity.y = lerpf(velocity.y, clampf(below * 5.0, -3.0, 3.0), 1.0 - exp(-8.0 * delta))
		# caiu na água: nada de volta para a casa dela
		if _mode != Mode.PARTY:
			var home := _flat(_home - global_position).normalized() * SWIM_SPEED
			velocity.x = home.x
			velocity.z = home.z
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# empacou (degrau, pedra, raiz): um pulinho; se ficar presa muito tempo, volta para casa
	var moved := _flat(get_real_velocity()).length()
	if desired.length() > 1.2 and moved < desired.length() * 0.3 and is_on_floor():
		_stuck_time += delta
		_lost_time += delta
		if _stuck_time > 0.35:
			velocity.y = HOP
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0
		_lost_time = maxf(0.0, _lost_time - delta)


## Para onde ela olha e vira, e a animação.
func _face_and_animate(delta: float, ppos: Vector3) -> void:
	var hv := _flat(velocity)
	var to_claire := _flat(ppos - global_position)
	var face_claire := atan2(-to_claire.x, -to_claire.z)
	var claire_head := ppos + Vector3.UP * 1.1
	var look := Vector3.INF
	var speed := hv.length()
	if _mode == Mode.PARTY:
		look = claire_head
		if _step == "volta":
			model.rotation.y += TAU / STEP_TIME["volta"] * _spin_dir * delta
			speed = 3.0
		else:
			model.rotation.y = lerp_angle(model.rotation.y, face_claire, minf(8.0 * delta, 1.0))
			if speed < 1.0:
				speed = 0.0
	elif hv.length() > 0.6:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-hv.x, -hv.z), minf(9.0 * delta, 1.0))
		if hv.length() < 2.0 and _mode == Mode.FOLLOW:
			look = claire_head
	elif _mode == Mode.FOLLOW:
		# parada: vira devagar para ficar meio de lado para a Claire
		model.rotation.y = lerp_angle(model.rotation.y, face_claire - 0.6, minf(2.0 * delta, 1.0))
		look = claire_head
	elif _mode == Mode.WAIT:
		# de frente para a porta, esperando
		var to_door := -_door_out
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to_door.x, -to_door.z) + 0.5, minf(2.0 * delta, 1.0))
		look = lighthouse.entrance() + Vector3.UP * 1.0
	elif _mode == Mode.WANDER:
		_look_time -= delta
		if _look_time <= 0.0:
			_look_time = _rng.randf_range(2.0, 5.0)
			_look = Vector3.INF
			if cebola and _flat(cebola.global_position - global_position).length() < 8.0 and _rng.randf() < 0.5:
				_look = cebola.global_position + Vector3.UP * 0.4
			elif _rng.randf() < 0.5:
				_look = global_position + Vector3(_rng.randf_range(-8, 8), _rng.randf_range(0.0, 2.0), _rng.randf_range(-8, 8))
		look = _look
	model.animate(delta, speed, is_on_floor(), swimming, velocity.y, sitting, look, _happy)
	_update_state()


func _update_state() -> void:
	if swimming:
		state = "nadando de volta para a terra"
		return
	match _mode:
		Mode.WANDER:
			state = "passeando (%s)" % _act
		Mode.HOME:
			state = "voltando para o farol"
		Mode.GREET:
			state = "correndo para a Claire"
		Mode.PARTY:
			state = "fazendo festa (%s)" % _step
		Mode.WAIT:
			state = "esperando na porta do farol"
		Mode.FOLLOW:
			if stay:
				state = "sentada (esperando: /charlotte vem)"
			elif _edge == "beira":
				state = "esperando na beira (a Claire saiu de perto do farol)"
			elif _edge == "agua":
				state = "esperando na beira da água"
			else:
				state = "seguindo a Claire" + (" (sentada)" if sitting else "")


# ------------------------------------------------------------ ajudantes

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Põe a Charlotte no chão em p, parada.
func _place(p: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 3.0, p.z), Vector3(p.x, p.y - 40.0, p.z), SOLID_MASK, [get_rid(), player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = hit.position.y if not hit.is_empty() else terrain.height(p.x, p.z)
	y = maxf(y, sea.level() - SWIM_FLOAT)
	global_position = Vector3(p.x, y + 0.02, p.z)
	velocity = Vector3.ZERO
	stay = false
	swimming = sea.level() - global_position.y > SWIM_ENTER


## Um latidinho de festa (os sons ficam prontos numa thread logo no começo).
func _yip() -> void:
	if _voice.stream == null:
		if _yip_task < 0 or not WorkerThreadPool.is_task_completed(_yip_task):
			return
		WorkerThreadPool.wait_for_task_completion(_yip_task)
		_yip_task = -1
		var yips := AudioStreamRandomizer.new()
		for w in _yip_wavs:
			yips.add_stream(-1, w)
		yips.random_pitch = 1.08
		_voice.stream = yips
	_voice.play()
