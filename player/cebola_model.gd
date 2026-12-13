extends Node3D
## Cebola, o cachorro da Claire: modelo 3D `cebola.glb` (malha estática gerada a
## partir de uma foto, sem esqueleto nem animações). Como na Claire, o esqueleto é
## montado por código: os pesos de cada vértice saem da geometria (patas abaixo da
## barriga, rabo atrás e acima da garupa, cabeça à frente do pescoço) e todas as
## poses (parado, sentado, passo, trote, galope, pulo e nado) são calculadas aqui.
## A frente deste nó é o -Z (o modelo original olha para +Z e é girado aqui).

const ModelScene := preload("res://player/claire/cebola.glb")

## Metros por unidade da malha: a cernelha fica a ~1,25 unidade das patas (0,5 m).
const S := 0.40
## Giro que alinha o corpo com o eixo Z: na malha ele está ~6° de lado.
const ALIGN_YAW := 0.1113
## Na foto ele olha para a câmera: a cabeça está virada ~25° para a esquerda dele.
## O pescoço e a cabeça desviram isso em todas as poses.
const NECK_FIX := -0.18
const HEAD_FIX := -0.26

# Marcos da malha (unidades, já alinhada, olhando para +Z; +X é a esquerda dele).
const MID_X := -0.055
const FEET_Y := -0.873
## Meio entre as patas da frente e as de trás: fica sobre a origem do nó.
const CENTER_Z := -0.185
## Altura do ponto em torno do qual o corpo inclina no nado (metros).
const PIVOT_HEIGHT := 0.3

enum { B_PELVIS, B_CHEST, B_NECK, B_HEAD, B_TAIL1, B_TAIL2, B_LEGS }
const BONE_COUNT := 18
## Patas: frente-esquerda, frente-direita, trás-esquerda, trás-direita.
## Cada uma tem 3 ossos: de cima (ombro/quadril), de baixo (cotovelo/joelho) e
## a pata (pulso/jarrete). x é o meio da pata na malha.
const LEG_X := [0.119, -0.229, 0.156, -0.267]
const LEG_NAMES := ["frente-esq", "frente-dir", "tras-esq", "tras-dir"]
const FRONT_JOINTS := [Vector3(0, 0.02, 0.38), Vector3(0, -0.30, 0.34), Vector3(0, -0.72, 0.36)]
const REAR_JOINTS := [Vector3(0, 0.08, -0.64), Vector3(0, -0.24, -0.66), Vector3(0, -0.58, -0.84)]

## Eixo em que o rabo (que sobe da garupa e se enrola para a frente) abana de lado.
const WAG_AXIS := Vector3(0.0, 0.5, 0.85)

## Fase (em voltas) de cada pata em cada andadura; a pata vai à frente quando
## sin(fase) > 0. Passo: TE, FE, TD, FD. Trote: diagonais juntas. Galope: as de
## trás quase juntas e as da frente meia volta depois.
const GAIT_WALK := [0.25, 0.75, 0.0, 0.5]
const GAIT_TROT := [0.0, 0.5, 0.5, 0.0]
const GAIT_GALLOP := [0.5, 0.62, 0.0, 0.12]

var _pivot: Node3D
var _body: Node3D
var _skeleton: Skeleton3D
var _pelvis_rest: Vector3
var _phase := 0.0
var _time := 0.0
var _wag := 0.0
var _wag_speed := 9.0
var _look_yaw := 0.0
var _look_pitch := 0.0
var _sit := 0.0
var _swim := 0.0
var _idle_look := 0.0
var _idle_look_timer := 2.0


func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.position.y = PIVOT_HEIGHT
	add_child(_pivot)

	_body = Node3D.new()
	_body.rotation.y = PI
	_body.scale = Vector3.ONE * S
	# patas no chão (y = 0) e o meio entre elas na origem do nó
	_body.position = Vector3(MID_X * S, -FEET_Y * S - PIVOT_HEIGHT, -CENTER_Z * S)
	_pivot.add_child(_body)

	var scene: Node = ModelScene.instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var albedo: Texture2D = (src.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture
	var arrays: Array = src.mesh.surface_get_arrays(0)
	scene.free()

	_skeleton = Skeleton3D.new()
	_body.add_child(_skeleton)
	_build_skeleton()
	_align(arrays)
	_skin_mesh(arrays, albedo)


func _joint(leg: int, seg: int) -> Vector3:
	var p: Vector3 = (FRONT_JOINTS if leg < 2 else REAR_JOINTS)[seg]
	return Vector3(LEG_X[leg], p.y, p.z)


func _build_skeleton() -> void:
	var defs := [
		["bacia", -1, Vector3(MID_X, 0.10, -0.55)],
		["peito", B_PELVIS, Vector3(MID_X, 0.10, 0.20)],
		["pescoco", B_CHEST, Vector3(MID_X, 0.22, 0.50)],
		["cabeca", B_NECK, Vector3(MID_X, 0.42, 0.62)],
		["rabo", B_PELVIS, Vector3(MID_X, 0.34, -0.78)],
		["rabo-ponta", B_TAIL1, Vector3(MID_X, 0.58, -0.92)],
	]
	for leg in 4:
		var base := B_LEGS + leg * 3
		defs.append(["%s-cima" % LEG_NAMES[leg], B_CHEST if leg < 2 else B_PELVIS, _joint(leg, 0)])
		defs.append(["%s-baixo" % LEG_NAMES[leg], base, _joint(leg, 1)])
		defs.append(["%s-pata" % LEG_NAMES[leg], base + 1, _joint(leg, 2)])
	for d in defs:
		var i := _skeleton.add_bone(d[0])
		var parent_pos: Vector3 = Vector3.ZERO if d[1] < 0 else defs[d[1]][2]
		if d[1] >= 0:
			_skeleton.set_bone_parent(i, d[1])
		_skeleton.set_bone_rest(i, Transform3D(Basis(), d[2] - parent_pos))
	_skeleton.reset_bone_poses()
	_pelvis_rest = defs[0][2]


## Endireita a malha: gira vértices, normais e tangentes em torno do Y.
func _align(arrays: Array) -> void:
	var b := Basis(Vector3.UP, ALIGN_YAW)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] = b * verts[i]
	arrays[Mesh.ARRAY_VERTEX] = verts
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in normals.size():
			normals[i] = b * normals[i]
		arrays[Mesh.ARRAY_NORMAL] = normals
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, tangents.size(), 4):
			var t := b * Vector3(tangents[i], tangents[i + 1], tangents[i + 2])
			tangents[i] = t.x
			tangents[i + 1] = t.y
			tangents[i + 2] = t.z
		arrays[Mesh.ARRAY_TANGENT] = tangents


## Centro (em z) de cada pata em cada altura: a de trás desce inclinada até o jarrete.
static func _leg_z(front: bool, y: float) -> float:
	var ys: Array
	var zs: Array
	if front:
		ys = [-0.87, -0.75, -0.6, -0.3, 0.1]
		zs = [0.46, 0.36, 0.34, 0.34, 0.38]
	else:
		ys = [-0.87, -0.75, -0.6, -0.45, -0.3, -0.15, 0.1]
		zs = [-0.72, -0.78, -0.84, -0.76, -0.68, -0.66, -0.66]
	if y <= ys[0]:
		return zs[0]
	for i in range(1, ys.size()):
		if y <= ys[i]:
			return lerpf(zs[i - 1], zs[i], (y - ys[i - 1]) / (ys[i] - ys[i - 1]))
	return zs[-1]


## Pesos: cada vértice recebe até 4 ossos. Abaixo da barriga ele é todo da pata
## mais próxima (lado pelo x, frente ou trás pelo z); subindo, a pata se mistura
## ao corpo só perto dela (ombro e coxa). Rabo atrás e acima da garupa; cabeça e
## pescoço pela distância até o plano do pescoço; o resto é bacia ou peito.
func _skin_mesh(arrays: Array, albedo: Texture2D) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := verts.size()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(n * 4)
	weights.resize(n * 4)
	var w := PackedFloat32Array()
	w.resize(BONE_COUNT)
	for i in n:
		var p := verts[i]
		w.fill(0.0)
		# patas
		var front := p.z > -0.15
		var left := p.x > MID_X
		var leg := (0 if front else 2) + (0 if left else 1)
		var dz := absf(p.z - _leg_z(front, p.y))
		var dx := absf(p.x - LEG_X[leg])
		var top := -0.30 if front else -0.20
		var fade := 0.22 if front else 0.30
		var w_leg := 1.0 - smoothstep(top, top + fade, p.y)
		if p.y >= top:
			w_leg *= (1.0 - smoothstep(0.10, 0.20, dz)) * (1.0 - smoothstep(0.12, 0.22, dx))
		var knee := -0.30 if front else -0.24
		var ankle := -0.72 if front else -0.58
		var w_lo := smoothstep(knee + 0.04, knee - 0.04, p.y)
		var w_paw := smoothstep(ankle + 0.03, ankle - 0.03, p.y)
		var base := B_LEGS + leg * 3
		w[base] = w_leg * (1.0 - w_lo)
		w[base + 1] = w_leg * w_lo * (1.0 - w_paw)
		w[base + 2] = w_leg * w_lo * w_paw
		# corpo
		var rest := 1.0 - w_leg
		var w_t1 := smoothstep(-0.72, -0.80, p.z) * smoothstep(0.28, 0.38, p.y)
		var w_t2 := w_t1 * smoothstep(0.52, 0.64, p.y)
		w[B_TAIL2] = rest * w_t2
		w[B_TAIL1] = rest * (w_t1 - w_t2)
		var body := rest * (1.0 - w_t1)
		var w_neck := smoothstep(0.40, 0.56, p.z + (p.y - 0.2) * 0.45) * smoothstep(0.0, 0.18, p.y)
		var w_head := maxf(smoothstep(0.60, 0.70, p.z + (p.y - 0.35) * 0.5) * smoothstep(0.20, 0.30, p.y),
				smoothstep(0.40, 0.48, p.y) * smoothstep(0.36, 0.46, p.z))
		var hn := maxf(w_neck, w_head)
		var w_chest := smoothstep(-0.25, 0.05, p.z)
		w[B_HEAD] = body * w_head
		w[B_NECK] = body * (hn - w_head)
		w[B_CHEST] = body * (1.0 - hn) * w_chest
		w[B_PELVIS] = body * (1.0 - hn) * (1.0 - w_chest)
		# os 4 maiores, normalizados
		var total := 0.0
		for k in 4:
			var best := 0
			for b in range(1, BONE_COUNT):
				if w[b] > w[best]:
					best = b
			bones[i * 4 + k] = best
			weights[i * 4 + k] = w[best]
			total += w[best]
			w[best] = -1.0
		for k in 4:
			weights[i * 4 + k] = maxf(weights[i * 4 + k], 0.0) / maxf(total, 0.0001)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	# a textura veio da foto e o pelo preto fica escuro demais sob o sol do jogo
	mat.albedo_color = Color(1.18, 1.16, 1.14)
	mat.metallic = 0.0
	mat.roughness = 0.62
	# brilho do pelo nas bordas
	mat.rim_enabled = true
	mat.rim = 0.35
	mat.rim_tint = 0.4
	mesh.surface_set_material(0, mat)

	var skin := Skin.new()
	for b in _skeleton.get_bone_count():
		skin.add_named_bind(_skeleton.get_bone_name(b), _skeleton.get_bone_global_rest(b).affine_inverse())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.skin = skin
	_skeleton.add_child(mi)
	mi.skeleton = mi.get_path_to(_skeleton)


# ---------------------------------------------------------------- poses
# Ângulos em X: positivo leva a ponta do osso para trás (pata) ou o focinho para
# baixo (cabeça). Em Y: positivo vira o focinho para a esquerda dele.

## Quanto ele está sentado (0 = em pé, 1 = sentado): ele só sai andando em pé.
func sit_amount() -> float:
	return _sit


func _bone(b: int, target: Quaternion, k: float) -> void:
	_skeleton.set_bone_pose_rotation(b, _skeleton.get_bone_pose_rotation(b).slerp(target, k))


func _x(a: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, a)


func _leg(leg: int, up: float, lo: float, paw: float, k: float, spread := 0.0) -> void:
	var base := B_LEGS + leg * 3
	var side := 1.0 if leg % 2 == 0 else -1.0
	_bone(base, Quaternion(Vector3.BACK, spread * side) * _x(up), k)
	_bone(base + 1, _x(lo), k)
	_bone(base + 2, _x(paw), k)


func _pelvis(pitch: float, drop: float, k: float) -> void:
	_bone(B_PELVIS, _x(pitch), k)
	var cur := _skeleton.get_bone_pose_position(B_PELVIS)
	_skeleton.set_bone_pose_position(B_PELVIS, cur.lerp(_pelvis_rest + Vector3(0, drop, 0), k))


## Cabeça: o desvio da malha + para onde ele olha (yaw, pitch) + inclinação extra.
func _head(yaw: float, pitch: float, neck_pitch: float, k: float, tilt := 0.0) -> void:
	_bone(B_NECK, Quaternion(Vector3.UP, NECK_FIX + yaw * 0.4) * _x(neck_pitch), k)
	_bone(B_HEAD, Quaternion(Vector3.UP, HEAD_FIX + yaw * 0.6) * _x(pitch) * Quaternion(Vector3.BACK, tilt), k)


func _tail(lift: float, wag: float, k: float) -> void:
	var axis := WAG_AXIS.normalized()
	_bone(B_TAIL1, _x(lift) * Quaternion(axis, wag), k)
	_bone(B_TAIL2, _x(lift * 0.7) * Quaternion(axis, wag * 0.8), k)


## Chamado pelo cebola.gd a cada quadro de física.
## speed: m/s no chão; look: ponto (global) para onde ele quer olhar, ou INF;
## sitting: sentado esperando; happy: 0..1, quanto o rabo abana.
func animate(delta: float, speed: float, on_floor: bool, swimming: bool, vertical_speed: float,
		sitting: bool, look: Vector3, happy: float) -> void:
	_time += delta
	var k := 1.0 - exp(-10.0 * delta)
	var slow := 1.0 - exp(-4.0 * delta)
	_sit = move_toward(_sit, 1.0 if sitting and on_floor and not swimming else 0.0, delta * 2.2)
	_swim = move_toward(_swim, 1.0 if swimming else 0.0, delta * 3.0)

	# rabo abanando: mais rápido e largo quanto mais feliz
	_wag_speed = lerpf(_wag_speed, lerpf(7.0, 15.0, happy), slow)
	_wag += delta * _wag_speed
	var wag := sin(_wag) * lerpf(0.12, 0.55, happy)

	# para onde olhar (no espaço do modelo: -Z é a frente)
	var want_yaw := 0.0
	var want_pitch := 0.0
	if look.is_finite():
		var local := global_transform.affine_inverse() * look
		want_yaw = clampf(atan2(-local.x, -local.z), -0.9, 0.9)
		want_pitch = clampf(-atan2(local.y - 0.55, Vector2(local.x, local.z).length()), -0.5, 0.45)
		if absf(atan2(-local.x, -local.z)) > 2.2:
			want_yaw = 0.0
	_look_yaw = lerpf(_look_yaw, want_yaw, slow)
	_look_pitch = lerpf(_look_pitch, want_pitch, slow)

	if _swim > 0.01:
		_swim_pose(delta, speed, wag, k)
		return
	_pivot.rotation.x = lerp_angle(_pivot.rotation.x, 0.0, k)
	_pivot.rotation.z = lerp_angle(_pivot.rotation.z, 0.0, k)
	_pivot.position.y = lerpf(_pivot.position.y, PIVOT_HEIGHT, k)

	if not on_floor:
		_air_pose(vertical_speed, wag, k)
		return
	if speed < 0.35:
		_idle_pose(delta, wag, k)
		return
	_run_pose(delta, speed, wag, k)


func _idle_pose(delta: float, wag: float, k: float) -> void:
	var b := sin(_time * 2.4)
	# de vez em quando olha para outro lado e volta
	_idle_look_timer -= delta
	if _idle_look_timer <= 0.0:
		_idle_look_timer = randf_range(2.0, 5.0)
		_idle_look = 0.0 if randf() < 0.5 else randf_range(-0.8, 0.8)
	var yaw := lerpf(_look_yaw, _idle_look, 0.5 if _idle_look != 0.0 else 0.0)
	var s := smoothstep(0.0, 1.0, _sit)
	# sentado: o corpo empina em torno da bacia, a bacia desce até o chão, as
	# patas da frente ficam retas e as de trás dobram por baixo do corpo
	_pelvis(-0.75 * s, -0.64 * s + b * 0.004 * (1.0 - s), k)
	_bone(B_CHEST, _x(0.05 * s + b * 0.012), k)
	_head(yaw, _look_pitch + 0.55 * s, -0.12 * s, k * 0.6, sin(_time * 0.8) * 0.06)
	for leg in 2:
		_leg(leg, 0.72 * s, 0.0, -0.05 * s, k)
	for leg in [2, 3]:
		_leg(leg, -0.55 * s, 1.75 * s, -1.6 * s, k, 0.12 * s)
	_tail(lerpf(0.0, 1.1, s), wag * lerpf(1.0, 0.5, s), k)


func _air_pose(vertical_speed: float, wag: float, k: float) -> void:
	var up := vertical_speed > 0.5
	_pelvis(0.0, 0.0, k)
	_bone(B_CHEST, _x(-0.1 if up else 0.08), k)
	_head(_look_yaw * 0.5, -0.15 if up else 0.1, 0.0, k)
	for leg in 2:
		_leg(leg, -0.75 if up else -0.35, 0.5, 1.0 if up else 0.4, k)
	for leg in [2, 3]:
		_leg(leg, 0.65 if up else -0.2, -0.1 if up else 0.4, 0.5 if up else -0.3, k)
	_tail(0.5, wag * 0.4, k)


## Passo devagar, trote e galope, conforme a velocidade.
func _run_pose(delta: float, speed: float, wag: float, k: float) -> void:
	var trot := smoothstep(1.6, 3.2, speed)
	var gallop := smoothstep(6.8, 8.5, speed)
	# metros por ciclo (duas passadas)
	var cycle_len := lerpf(lerpf(0.75, 1.5, trot), 2.5, gallop)
	_phase += delta * speed / cycle_len * TAU
	var amp := lerpf(lerpf(0.32, 0.42, trot), 0.72, gallop)
	var lift_amp := lerpf(lerpf(0.55, 0.85, trot), 1.0, gallop)
	for leg in 4:
		var off: float = lerpf(lerpf(GAIT_WALK[leg], GAIT_TROT[leg], trot), GAIT_GALLOP[leg], gallop)
		var t := _phase + off * TAU
		var s := sin(t)
		# a pata sobe enquanto vai para a frente (cos > 0)
		var lift := pow(maxf(0.0, cos(t)), 1.5) * lift_amp
		if leg < 2:
			_leg(leg, -s * amp, lift * 0.45, lift * 1.25, 1.0)
		else:
			_leg(leg, -s * amp * 0.9, lift * 0.75 + 0.05, -lift * 0.7, 1.0)
	# galope: a coluna flexiona e estica; trote: o corpo quica duas vezes por ciclo
	var p := _phase
	var flex := sin(p - 0.6) * 0.14 * gallop
	var bounce := -absf(sin(p)) * 0.035 * trot * (1.0 - gallop) + sin(p - 0.6) * 0.06 * gallop
	_pelvis(flex, bounce, 1.0)
	_bone(B_CHEST, _x(-flex * 1.2), 1.0)
	_head(_look_yaw * 0.4, lerpf(0.05, 0.22, trot) + sin(p * 2.0) * 0.04 + flex, lerpf(0.0, 0.1, gallop), k)
	# correndo, o rabo desce e se estica para trás e abana menos
	_tail(lerpf(0.25, 0.9, gallop), wag * lerpf(0.8, 0.25, gallop), k)


## Nado "cachorrinho": corpo deitado na água, cabeça erguida, patas da frente
## remando em círculos e as de trás batendo; o rabo boia esticado.
func _swim_pose(delta: float, speed: float, wag: float, k: float) -> void:
	var moving := clampf(speed / 1.5, 0.0, 1.0)
	_phase += delta * lerpf(5.0, 9.0, moving)
	var p := _phase
	_pivot.rotation.x = lerp_angle(_pivot.rotation.x, -0.12 * _swim, k)
	_pivot.rotation.z = lerp_angle(_pivot.rotation.z, sin(p) * 0.04 * _swim, k)
	_pivot.position.y = lerpf(_pivot.position.y, PIVOT_HEIGHT + sin(p * 2.0) * 0.015, k)
	_pelvis(0.0, 0.0, k)
	_bone(B_CHEST, _x(0.0), k)
	_head(_look_yaw * 0.6, 0.25, -0.35, k)
	for leg in 2:
		var t := p + (0.0 if leg == 0 else PI)
		_leg(leg, -0.7 + sin(t) * 0.55, 0.5 + cos(t) * 0.45, 0.6, k)
	for leg in [2, 3]:
		var t := p + (PI * 0.5 if leg == 2 else PI * 1.5)
		_leg(leg, 0.35 + sin(t) * 0.35, 0.2 + cos(t) * 0.25, 0.4, k)
	_tail(1.15, wag * 0.3, k)
