extends CharacterBody3D
## Cebola, o cachorro da Claire: começa a aventura com ela e anda junto, um pouco
## à frente e à direita dela. Quando esse lugar não dá (parede, beira do píer,
## dentro do farol), ele fica do lado ou atrás; quando não enxerga o lugar, segue
## o rastro dela; se ficar preso ou longe demais, reaparece perto dela. Na água
## ele nada na superfície (não mergulha). Parado com ela por um tempo, senta.
## O corpo nunca gira: só o Model vira para onde ele anda.

const CebolaModel := preload("res://player/cebola_model.gd")

## Lugar dele em relação à Claire (metros): à frente e à direita.
const AHEAD := 1.4
const SIDE := 1.0
const RUN_SPEED := 11.5
const SWIM_SPEED := 6.5
const ACCEL := 32.0
const GRAVITY := 28.0
## Pulinho para subir degrau, pedra ou raiz em que ele empacou.
const HOP := 5.2
## Profundidade (patas abaixo da superfície) em que ele passa a nadar, em que
## boia e em que volta a ficar em pé.
const SWIM_ENTER := 0.36
const SWIM_FLOAT := 0.42
const SWIM_EXIT := 0.30
## Longe assim da Claire ele reaparece perto dela.
const TELEPORT_DIST := 35.0
## Rastro da Claire: um ponto a cada meio metro, os últimos 45 m.
const TRAIL_STEP := 0.5
const TRAIL_MAX := 90
## Camadas que ele enxerga e em que bate: o chão e o cenário (1) e os
## guarda-corpos e móveis do farol (2). Ele mesmo fica na camada 3, que nem as
## conchas nem a câmera veem.
const SOLID_MASK := 1 | 2
const LAYER := 4
## Segundos parado com a Claire parada até ele sentar.
const SIT_AFTER := 7.0

## O mar (sea.gd: level()) e o terreno (terrain.gd: height(x, z)).
var sea: Node3D
var terrain: Node3D
var player: CharacterBody3D
var model: Node3D
var swimming := false
var sitting := false
## Para o /status: o que ele está fazendo e se está seguindo o rastro dela.
var state := "parado"
var on_trail := false
## /cebola senta: fica sentado até a Claire se afastar.
var stay := false
## Cena (cutscene) e missão: quem conduz põe ele no lugar e vira o Model; aqui ele
## só anima (andando a scripted_speed, sentado ou não) e olha para scripted_look.
var scripted := false
var scripted_speed := 0.0
var scripted_sit := false
var scripted_look := Vector3.INF

var _heading := 0.0
var _trail: Array[Vector3] = []
var _settled := false
var _idle_time := 0.0
var _stuck_time := 0.0
var _far_time := 0.0
var _lost_time := 0.0
var _last_ppos := Vector3.INF
var _route_timer := 0.0
var _route := Vector3.INF
var _happy := 0.6
var _player_was_on_floor := true
var _hop_delay := -1.0


func _ready() -> void:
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
	model = CebolaModel.new()
	model.name = "Model"
	add_child(model)
	if player:
		add_collision_exception_with(player)
		_heading = player.model.rotation.y


## Leva o Cebola para o lugar dele ao lado da Claire (começo do jogo, /cebola,
## e quando ele se perde).
func come() -> void:
	_heading = player.model.rotation.y
	var spot := _spot()
	global_position = _ground_at(spot, player.global_position.y)
	velocity = Vector3.ZERO
	model.rotation.y = _heading + 0.3
	_trail.clear()
	_route = Vector3.INF
	_lost_time = 0.0
	_stuck_time = 0.0
	_far_time = 0.0
	_last_ppos = player.global_position
	_settled = true
	swimming = sea.level() - global_position.y > SWIM_ENTER


func _physics_process(delta: float) -> void:
	if player == null or sea == null:
		return
	var ppos := player.global_position
	if scripted:
		velocity = Vector3.ZERO
		_last_ppos = ppos
		_trail.clear()
		_route = Vector3.INF
		sitting = scripted_sit
		var look := scripted_look if scripted_look.is_finite() else ppos + Vector3.UP * 1.1
		model.animate(delta, scripted_speed, true, false, 0.0, scripted_sit, look, 0.9)
		state = "sentado" if scripted_sit else ("andando" if scripted_speed > 0.3 else "parado")
		return
	# ela mudou de lugar de uma vez (console): o rastro velho não serve mais e,
	# se ela foi para longe, ele vai junto
	if _last_ppos.is_finite() and ppos.distance_to(_last_ppos) > 4.0:
		_trail.clear()
		_route = Vector3.INF
		if ppos.distance_to(global_position) > 6.0:
			stay = false
			come()
			return
	_last_ppos = ppos
	if stay and ppos.distance_to(global_position) > 6.0:
		stay = false
	# a direção da Claire, suavizada: ela vira rápido e ele não precisa ir atrás de cada giro
	_heading = lerp_angle(_heading, player.model.rotation.y, 1.0 - exp(-4.0 * delta))
	_record_trail(ppos)

	if global_position.distance_to(ppos) > TELEPORT_DIST or global_position.y < -40.0:
		come()
		return

	# --- para onde ir
	var spot := _spot()
	var goal := spot
	on_trail = false
	if _clear(global_position, spot):
		_route = Vector3.INF
		_lost_time = 0.0
	else:
		_route_timer -= delta
		if _route_timer <= 0.0 or not _route.is_finite() or _flat(_route - global_position).length() < 0.4:
			_route_timer = 0.25
			_route = _trail_point()
		if _route.is_finite():
			goal = _route
			on_trail = true
			_lost_time = 0.0
		else:
			_lost_time += delta
	# perdido (sem caminho) ou parado longe dela (preso, ou ela em outro andar): reaparece perto
	# (mergulhando ou voando ela pode estar bem acima ou abaixo dele: aí só conta a distância no chão)
	var far := _flat(ppos - global_position).length() > 4.0
	if not (player.swimming or player.flying):
		far = far or absf(ppos.y - global_position.y) > 2.5
	if far and not stay and _flat(get_real_velocity()).length() < 1.0:
		_far_time += delta
	else:
		_far_time = maxf(0.0, _far_time - delta)
	if far and not stay and (_lost_time > 3.0 or _far_time > 2.5):
		come()
		return

	var claire_vel := _flat(player.velocity)
	var claire_speed := claire_vel.length()
	var to_goal := _flat(goal - global_position)
	var dist := to_goal.length()
	var desired := Vector3.ZERO
	if on_trail:
		_settled = false
		desired = to_goal.normalized() * clampf(maxf(claire_speed + 1.5, dist * 2.0), 2.5, RUN_SPEED)
	else:
		if _settled and (dist > 0.9 or claire_speed > 0.5):
			_settled = false
		elif not _settled and dist < 0.3 and claire_speed < 0.3:
			_settled = true
		if not _settled:
			desired = claire_vel + to_goal * 2.2
	desired = _around_claire(desired, ppos)
	desired = desired.limit_length(SWIM_SPEED if swimming else RUN_SPEED)

	# --- sentar e levantar
	if stay:
		desired = Vector3.ZERO
		_settled = true
	if _settled and claire_speed < 0.3:
		_idle_time += delta
	else:
		_idle_time = 0.0
	sitting = (stay or _idle_time > SIT_AFTER) and not swimming
	if not sitting and model.sit_amount() > 0.05:
		desired = Vector3.ZERO  # primeiro levanta, depois anda

	# --- movimento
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
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	_jump_with_claire(delta)
	move_and_slide()

	# empacou (degrau, pedra, raiz): um pulinho; se não adiantar, ele reaparece perto dela
	var moved := _flat(get_real_velocity()).length()
	if desired.length() > 1.5 and moved < desired.length() * 0.3 and is_on_floor():
		_stuck_time += delta
		if _stuck_time > 0.35:
			velocity.y = HOP
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0

	# --- para onde ele olha e a animação
	var hv := _flat(velocity)
	if hv.length() > 0.6:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-hv.x, -hv.z), minf(9.0 * delta, 1.0))
	elif _settled:
		# parado: vira devagar para o mesmo lado que ela, um pouco voltado para ela
		model.rotation.y = lerp_angle(model.rotation.y, _heading + 0.3, minf(2.0 * delta, 1.0))
	var look := Vector3.INF
	if _settled or hv.length() < 2.0:
		look = ppos + Vector3.UP * 1.1
	_happy = lerpf(_happy, 0.9 if _settled else 0.5, 1.0 - exp(-2.0 * delta))
	var speed := hv.length()
	model.animate(delta, speed, is_on_floor(), swimming, velocity.y, sitting, look, _happy)
	_update_state(speed)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _record_trail(ppos: Vector3) -> void:
	if not (player.is_on_floor() or player.swimming) or player.flying:
		return
	if _trail.is_empty() or _trail[-1].distance_to(ppos) > TRAIL_STEP:
		_trail.append(ppos)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()


## O lugar dele agora: o primeiro que dá entre à frente-direita (o preferido),
## à direita, à frente, atrás-direita e atrás.
func _spot() -> Vector3:
	var c := player.global_position
	var f := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var r := Vector3(cos(_heading), 0.0, -sin(_heading))
	var options := [f * AHEAD + r * SIDE, f * 0.3 + r * SIDE * 1.1, f * AHEAD * 1.1,
			r * SIDE * 0.9 - f * 0.9, -f * 1.3]
	for o in options:
		var s: Vector3 = c + o
		if _spot_ok(c, s):
			return s
	return c - f * 1.0


## Dá para ficar ali: nada entre ela e o lugar, e chão perto da altura dela
## (nem buraco nem beira do píer) — a não ser que ela esteja nadando.
func _spot_ok(c: Vector3, s: Vector3) -> bool:
	if not _clear(c, s, 0.4):
		return false
	if player.swimming or player.flying:
		return true
	var q := PhysicsRayQueryParameters3D.create(s + Vector3.UP * 0.8, s + Vector3.DOWN * 1.2, SOLID_MASK, [get_rid(), player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	return absf(c.y - hit.position.y) < 0.6


func _clear(a: Vector3, b: Vector3, height := 0.35) -> bool:
	var up := Vector3.UP * height
	var q := PhysicsRayQueryParameters3D.create(a + up, b + up, SOLID_MASK, [get_rid(), player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## O ponto mais recente do rastro da Claire que ele enxerga daqui.
func _trail_point() -> Vector3:
	for i in range(_trail.size() - 1, -1, -1):
		var p := _trail[i]
		if _flat(p - global_position).length() < 0.4:
			continue
		if _clear(global_position, p):
			return p
	return Vector3.INF


## Não atravessa a Claire: perto dela, empurra para fora e, se o caminho passa
## por ela, contorna pelo lado direito dela (onde fica o lugar dele).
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
		var r := Vector3(cos(_heading), 0.0, -sin(_heading))
		if tangent.dot(r) < 0.0:
			tangent = -tangent
		desired += tangent * desired.length() * 0.8
	return desired


## Quando a Claire pula pertinho dele, ele dá um pulinho junto.
func _jump_with_claire(delta: float) -> void:
	var on_floor: bool = player.is_on_floor()
	if _player_was_on_floor and not on_floor and player.velocity.y > 3.0 and not player.swimming \
			and is_on_floor() and global_position.distance_to(player.global_position) < 3.0:
		_hop_delay = 0.12
	_player_was_on_floor = on_floor
	if _hop_delay > 0.0:
		_hop_delay -= delta
		if _hop_delay <= 0.0 and is_on_floor() and not swimming:
			velocity.y = HOP * 0.9
			stay = false
			_idle_time = 0.0


## Chão sob p (procurando de perto da altura dela para baixo); na água, a
## altura em que ele boia.
func _ground_at(p: Vector3, ref_y: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, ref_y + 1.0, p.z), Vector3(p.x, ref_y - 40.0, p.z), SOLID_MASK, [get_rid(), player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = hit.position.y if not hit.is_empty() else terrain.height(p.x, p.z)
	y = maxf(y, sea.level() - SWIM_FLOAT)
	return Vector3(p.x, y + 0.02, p.z)


func _update_state(speed: float) -> void:
	if swimming:
		state = "nadando"
	elif not is_on_floor():
		state = "no ar"
	elif model.sit_amount() > 0.5:
		state = "sentado"
	elif speed > 7.0:
		state = "galopando"
	elif speed > 2.4:
		state = "trotando"
	elif speed > 0.35:
		state = "andando"
	else:
		state = "parado"
