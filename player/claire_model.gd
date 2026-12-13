extends Node3D
## Claire: modelo 3D `claire.glb` (malha estática de meio corpo: cabeça, tronco,
## braços e saia). Como ele não tem esqueleto, pernas nem animações, aqui se monta
## um esqueleto por código, os pesos de cada vértice saem da geometria (braços pela
## largura em cada altura, cabeça acima do pescoço, quadril na saia), as pernas são
## feitas de cápsulas e todas as animações (parada, andar, correr, pular, nadar)
## são poses calculadas por código.
## A frente deste nó é o -Z (o modelo original olha para +Z e é girado aqui).
## O modelo Kenney anterior está guardado em tools/claire_model_kenney.gd.txt.

const ModelScene := preload("res://player/claire/claire.glb")

## Metros por unidade da malha: ela vai de y=-1 (barra da saia) a y=1 (topo do cabelo).
const S := 0.43
## Altura do quadril em metros (tamanho das pernas); a Claire fica com ~1,38 m.
const HIP_HEIGHT := 0.64
## Altura do ponto em torno do qual o corpo deita para nadar.
const PIVOT_HEIGHT := 0.75

# Marcos da malha (unidades da malha, olhando para +Z).
const MID_X := -0.02
const BODY_Z := -0.04
const HIP_Y := -0.72
const WAIST_Y := -0.55
const NECK_Y := 0.10
const SHOULDER_Y := 0.03
const HIP_SPREAD := 0.15

# Pernas em metros.
const THIGH := 0.30
const SHIN := 0.27
const SKIN := Color(0.81, 0.58, 0.45)

enum { B_HIPS, B_TORSO, B_HEAD, B_ARM_L, B_ARM_R }

var _pivot: Node3D
var _body: Node3D
var _skeleton: Skeleton3D
var _hip_rest: Vector3
var _legs := []  # [{hip: Node3D, knee: Node3D}] esquerda (x<0 na malha), direita
var _phase := 0.0
var _time := 0.0
var _was_swimming := false
## Mira do estilingue: aim vai de 0 (solta) a 1 (os dois braços esticados à
## frente segurando o estilingue); aim_pitch é o quanto ela mira para cima (rad).
var aim := 0.0
var aim_pitch := 0.0


func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.position.y = PIVOT_HEIGHT
	add_child(_pivot)

	_body = Node3D.new()
	_body.rotation.y = PI
	_body.scale = Vector3.ONE * S
	# leva o quadril da malha para o centro do nó, na altura do quadril
	_body.position = Vector3(MID_X * S, HIP_HEIGHT - PIVOT_HEIGHT - HIP_Y * S, BODY_Z * S)
	_pivot.add_child(_body)

	var scene: Node = ModelScene.instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var albedo: Texture2D = (src.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture

	_skeleton = Skeleton3D.new()
	_body.add_child(_skeleton)
	var arrays: Array = src.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sides := [_arm_extents(verts, -1), _arm_extents(verts, 1)]
	_build_skeleton(sides)
	_skin_mesh(arrays, verts, sides, albedo)
	_build_legs()
	_build_core()
	scene.free()


## Para cada faixa de 5 cm de altura, a coordenada x mais externa do braço daquele
## lado (side = -1 ou 1). O braço ocupa os ~10 cm para dentro desse ponto.
func _arm_extents(verts: PackedVector3Array, side: int) -> PackedFloat32Array:
	var ext := PackedFloat32Array()
	ext.resize(22)
	ext.fill(0.0)
	for p in verts:
		var b := int(floor((0.10 - p.y) / 0.05))
		if b >= 0 and b < 22:
			ext[b] = maxf(ext[b], (p.x - MID_X) * side)
	return ext


func _ext_at(ext: PackedFloat32Array, y: float) -> float:
	var f := clampf((0.10 - y) / 0.05 - 0.5, 0.0, 21.0)
	var i := int(f)
	return lerpf(ext[i], ext[mini(i + 1, 21)], f - i)


func _build_skeleton(sides: Array) -> void:
	var hips := Vector3(MID_X, HIP_Y, BODY_Z)
	var torso := Vector3(MID_X, WAIST_Y, BODY_Z)
	var head := Vector3(MID_X, NECK_Y, BODY_Z - 0.02)
	var sh_l := Vector3(MID_X - _ext_at(sides[0], -0.2) + 0.05, SHOULDER_Y, BODY_Z)
	var sh_r := Vector3(MID_X + _ext_at(sides[1], -0.2) - 0.05, SHOULDER_Y, BODY_Z)
	var defs := [
		["hips", -1, hips], ["torso", B_HIPS, torso], ["head", B_TORSO, head],
		["arm-left", B_TORSO, sh_l], ["arm-right", B_TORSO, sh_r],
	]
	for d in defs:
		var i := _skeleton.add_bone(d[0])
		var parent_pos: Vector3 = Vector3.ZERO if d[1] < 0 else defs[d[1]][2]
		if d[1] >= 0:
			_skeleton.set_bone_parent(i, d[1])
		_skeleton.set_bone_rest(i, Transform3D(Basis(), d[2] - parent_pos))
	_skeleton.reset_bone_poses()
	_hip_rest = hips


## Pesos: cada vértice recebe até 3 ossos (braço + os do corpo naquela altura).
## Perto do ombro o braço é separado pela geometria (largura em cada altura); da
## manga para baixo só os vértices cor de pele seguem o braço, porque as mãos
## encostam na saia e na lateral do tronco. Triângulos que ligam braço e corpo
## ali são descartados, para não esticarem como uma membrana quando ela mexe os braços.
func _skin_mesh(arrays: Array, verts: PackedVector3Array, sides: Array, albedo: Texture2D) -> void:
	var img := albedo.get_image()
	if img.is_compressed():
		img.decompress()
	var tex_size := Vector2(img.get_size()) - Vector2.ONE
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var n := verts.size()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var arm_w := PackedFloat32Array()
	bones.resize(n * 4)
	weights.resize(n * 4)
	arm_w.resize(n)
	for i in n:
		var p := verts[i]
		var side := -1 if p.x < MID_X else 1
		var ext := _ext_at(sides[0 if side < 0 else 1], p.y)
		var out := (p.x - MID_X) * side
		var near_body := 1.0 - smoothstep(0.12, 0.17, absf(p.z - (BODY_Z + 0.01)))
		var w_arm := 0.0
		if p.y > -0.2:
			# ombro e manga: transição suave
			w_arm = smoothstep(ext - 0.115, ext - 0.085, out) * smoothstep(0.04, -0.10, p.y) * near_body
		elif p.y > -0.96 and out > ext - 0.14 and near_body > 0.5:
			var c := img.get_pixelv(Vector2i((uvs[i] * tex_size).round()))
			var skin := c.r > 0.3 and c.g / c.r > 0.38 and c.b / c.r < 0.7
			var sleeve := p.y > -0.32 and out > ext - 0.1
			w_arm = 1.0 if skin or sleeve else 0.0
		arm_w[i] = w_arm
		# corpo: quadril (saia) -> tronco -> cabeça
		var w_head := smoothstep(0.05, 0.17, p.y)
		var w_hips := 1.0 - smoothstep(WAIST_Y - 0.12, WAIST_Y + 0.05, p.y)
		var body2 := B_HEAD if w_head > 0.0 else B_HIPS
		var w2 := w_head if w_head > 0.0 else w_hips
		var rest := 1.0 - w_arm
		bones[i * 4] = B_ARM_L if side < 0 else B_ARM_R
		bones[i * 4 + 1] = B_TORSO
		bones[i * 4 + 2] = body2
		bones[i * 4 + 3] = 0
		weights[i * 4] = w_arm
		weights[i * 4 + 1] = rest * (1.0 - w2)
		weights[i * 4 + 2] = rest * w2
		weights[i * 4 + 3] = 0.0
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights

	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		var lo := minf(arm_w[a], minf(arm_w[b], arm_w[c]))
		var hi := maxf(arm_w[a], maxf(arm_w[b], arm_w[c]))
		if hi - lo > 0.5 and minf(verts[a].y, minf(verts[b].y, verts[c].y)) < -0.14:
			continue
		kept.append_array([a, b, c])
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.roughness = 0.78
	mat.metallic = 0.0
	# o lado de dentro do braço não existe na malha original (era colado ao tronco):
	# desenhar os dois lados faz o braço parecer cheio quando se afasta do corpo
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)

	var skin := Skin.new()
	for b in _skeleton.get_bone_count():
		skin.add_named_bind(_skeleton.get_bone_name(b), _skeleton.get_bone_global_rest(b).affine_inverse())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.skin = skin
	_skeleton.add_child(mi)
	mi.skeleton = mi.get_path_to(_skeleton)


func _build_legs() -> void:
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = SKIN
	skin_mat.roughness = 0.7
	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.96, 0.95, 0.97)
	shoe_mat.roughness = 0.6
	var sole_mat := StandardMaterial3D.new()
	sole_mat.albedo_color = Color(0.85, 0.2, 0.5)
	sole_mat.roughness = 0.8

	var attach := BoneAttachment3D.new()
	attach.bone_name = "hips"
	_skeleton.add_child(attach)
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(HIP_SPREAD * side, 0.0, 0.0)
		attach.add_child(hip)
		# a partir daqui, metros (escala desfeita)
		var leg := Node3D.new()
		leg.scale = Vector3.ONE / S
		hip.add_child(leg)
		leg.add_child(_capsule(0.058, THIGH + 0.08, Vector3(0, -THIGH * 0.5, 0), skin_mat))
		var knee := Node3D.new()
		knee.position.y = -THIGH
		leg.add_child(knee)
		knee.add_child(_capsule(0.046, SHIN + 0.06, Vector3(0, -SHIN * 0.5, 0), skin_mat))
		var shoe := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		shoe.mesh = sm
		shoe.material_override = shoe_mat
		shoe.scale = Vector3(0.058, 0.045, 0.105)
		shoe.position = Vector3(0, -SHIN - 0.03, 0.035)
		knee.add_child(shoe)
		var sole := MeshInstance3D.new()
		sole.mesh = sm
		sole.material_override = sole_mat
		sole.scale = Vector3(0.062, 0.016, 0.11)
		sole.position = Vector3(0, -SHIN - 0.068, 0.035)
		knee.add_child(sole)
		_legs.append({"hip": hip, "knee": knee})


## Miolo de tecido por dentro da camiseta e da saia: onde braço e corpo foram
## separados ficam aberturas, e por elas se vê pano em vez do vazio.
func _build_core() -> void:
	var parts := [
		["torso", Color(0.68, 0.06, 0.36), 0.19, 0.19, 0.62, Vector3(MID_X, -0.25, BODY_Z + 0.03), 0.8],
		["hips", Color(0.81, 0.22, 0.46), 0.21, 0.3, 0.42, Vector3(MID_X, -0.77, BODY_Z + 0.01), 0.78],
	]
	for part in parts:
		var attach := BoneAttachment3D.new()
		attach.bone_name = part[0]
		_skeleton.add_child(attach)
		var m := CylinderMesh.new()
		m.top_radius = part[2]
		m.bottom_radius = part[3]
		m.height = part[4]
		m.cap_bottom = false
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[1]
		mat.roughness = 0.85
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		# o anexo já está na posição do osso; a peça fica no seu lugar da malha
		var bone_pos: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone(part[0])).origin
		mi.position = part[5] - bone_pos
		mi.scale = Vector3(1.0, 1.0, part[6])
		attach.add_child(mi)


func _capsule(radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	return mi


# ---------------------------------------------------------------- poses

func _bone(b: int, target: Quaternion, k: float) -> void:
	_skeleton.set_bone_pose_rotation(b, _skeleton.get_bone_pose_rotation(b).slerp(target, k))


func _leg(i: int, hip_angle: float, knee_angle: float, k: float, spread := 0.0) -> void:
	var hip: Node3D = _legs[i]["hip"]
	var knee: Node3D = _legs[i]["knee"]
	hip.rotation.x = lerp_angle(hip.rotation.x, hip_angle, k)
	hip.rotation.z = lerp_angle(hip.rotation.z, spread, k)
	knee.rotation.x = lerp_angle(knee.rotation.x, knee_angle, k)


## Braço: swing gira para a frente (negativo) ou para trás; out abre para o lado.
func _arm(b: int, swing: float, out: float, k: float) -> void:
	var side := -1.0 if b == B_ARM_L else 1.0
	_bone(b, Quaternion(Vector3.BACK, out * side) * Quaternion(Vector3.RIGHT, swing), k)


func _hips_offset(y: float, k: float) -> void:
	var rest := _hip_rest
	var cur := _skeleton.get_bone_pose_position(B_HIPS)
	_skeleton.set_bone_pose_position(B_HIPS, cur.lerp(rest + Vector3(0, y, 0), k))


## speed: velocidade horizontal em m/s. vertical_speed: usada no pulo e no mergulho.
func animate(delta: float, speed: float, on_floor: bool, swimming: bool, vertical_speed: float) -> void:
	_pose(delta, speed, on_floor, swimming, vertical_speed)
	if aim > 0.001:
		_aim_pose(delta)


## Do ombro ao meio da mão, em unidades da malha.
const ARM_LEN := 0.82
## Onde ela segura o estilingue (unidades da malha, a partir do meio dos ombros):
## para a direita dela (o -x da malha), para aparecer ao lado da cabeça na mira.
const AIM_HOLD := Vector3(-0.2, -0.02, 0.0)


## Segurando o estilingue: os dois braços esticados à frente, as mãos juntas
## (cada braço apontado para o mesmo ponto), subindo e descendo com a mira; a
## cabeça acompanha um pouco. A malha olha para +z (o Model gira 180°).
func _aim_pose(_delta: float) -> void:
	var k := clampf(aim, 0.0, 1.0)
	var sh_l := _skeleton.get_bone_global_rest(B_ARM_L).origin
	var sh_r := _skeleton.get_bone_global_rest(B_ARM_R).origin
	var mid := (sh_l + sh_r) * 0.5 + AIM_HOLD
	# o braço mais longe (o esquerdo dela, cruzando o corpo) chega no ponto; a mão
	# direita fica um pouco mais à frente: ela segura a forquilha e a esquerda puxa
	var far := absf(sh_r.x - sh_l.x) * 0.5 + absf(AIM_HOLD.x)
	var reach := sqrt(maxf(ARM_LEN * ARM_LEN - far * far, 0.01))
	var p := clampf(aim_pitch, -0.6, 1.0)
	var target := mid + Vector3(0.0, sin(p), cos(p)) * reach
	for b in [B_ARM_L, B_ARM_R]:
		var sh := _skeleton.get_bone_global_rest(b).origin
		_bone(b, Quaternion(Vector3.DOWN, (target - sh).normalized()), k)
	_bone(B_HEAD, Quaternion(Vector3.RIGHT, -p * 0.45), k * 0.7)


## Onde está a mão (meio da palma) agora, no mundo: 0 = esquerda da malha, 1 = direita.
func hand_position(i: int) -> Vector3:
	var b := B_ARM_L if i == 0 else B_ARM_R
	return _skeleton.global_transform * (_skeleton.get_bone_global_pose(b) * Vector3(0.0, -ARM_LEN, 0.0))


func _pose(delta: float, speed: float, on_floor: bool, swimming: bool, vertical_speed: float) -> void:
	_time += delta
	var k := 1.0 - exp(-10.0 * delta)
	if swimming:
		_swim_pose(delta, speed, vertical_speed, k)
		_was_swimming = true
		return
	_was_swimming = false
	_pivot.rotation.x = lerp_angle(_pivot.rotation.x, 0.0, k)
	_pivot.rotation.z = lerp_angle(_pivot.rotation.z, 0.0, k)

	if not on_floor:
		var up := vertical_speed > 0.5
		_leg(0, -0.7 if up else -0.25, 1.1 if up else 0.35, k)
		_leg(1, -0.15 if up else 0.1, 0.5 if up else 0.2, k)
		_arm(B_ARM_L, -0.3, 0.55 if up else 0.95, k)
		_arm(B_ARM_R, 0.2, 0.55 if up else 0.95, k)
		_bone(B_TORSO, Quaternion(Vector3.RIGHT, 0.08), k)
		_bone(B_HEAD, Quaternion(Vector3.RIGHT, -0.1 if up else 0.12), k)
		_hips_offset(0.0, k)
		return

	if speed < 0.5:
		# parada: respira e balança de leve
		var b := sin(_time * 2.2)
		_leg(0, 0.0, 0.0, k)
		_leg(1, 0.0, 0.0, k)
		_arm(B_ARM_L, b * 0.03, 0.06, k)
		_arm(B_ARM_R, -b * 0.03, 0.06, k)
		_bone(B_TORSO, Quaternion(Vector3.RIGHT, b * 0.015), k)
		_bone(B_HEAD, Quaternion(Vector3.UP, sin(_time * 0.7) * 0.12) * Quaternion(Vector3.FORWARD, sin(_time * 0.9) * 0.04), k * 0.5)
		_hips_offset(b * 0.004, k)
		return

	var run := smoothstep(5.0, 7.5, speed)
	# um ciclo (dois passos) cobre mais chão quanto mais rápido ela vai
	var cycle_len := lerpf(1.0, 2.2, clampf(speed / 7.5, 0.0, 1.0))
	_phase += delta * speed / cycle_len * TAU
	var p := _phase
	var amp := lerpf(clampf(speed / 3.6, 0.35, 0.6), 0.85, run)
	var s := sin(p)
	# perna vai à frente (negativo) e o joelho dobra quando ela volta e sobe
	var knee_l := maxf(0.0, cos(p)) * amp * 1.5 + 0.08
	var knee_r := maxf(0.0, -cos(p)) * amp * 1.5 + 0.08
	_leg(0, -s * amp, knee_l, 1.0)
	_leg(1, s * amp, knee_r, 1.0)
	var arm_amp := amp * lerpf(0.7, 1.1, run)
	_arm(B_ARM_L, s * arm_amp * (0.7 if s > 0.0 else 1.0), 0.08, 1.0)
	_arm(B_ARM_R, -s * arm_amp * (0.7 if s < 0.0 else 1.0), 0.08, 1.0)
	_bone(B_TORSO, Quaternion(Vector3.RIGHT, lerpf(0.04, 0.2, run)) * Quaternion(Vector3.UP, s * 0.1 * amp), k)
	_bone(B_HEAD, Quaternion(Vector3.RIGHT, lerpf(-0.03, -0.12, run)), k)
	_hips_offset(-absf(cos(p)) * 0.05 * amp, 1.0)


func _swim_pose(delta: float, speed: float, vertical_speed: float, k: float) -> void:
	var moving := clampf(speed / 1.5, 0.0, 1.0)
	_phase += delta * lerpf(2.6, 4.0 + speed * 0.8, moving)
	var p := _phase

	var pitch := lerpf(-0.12, -1.3, moving) + clampf(vertical_speed * 0.22, -0.55, 0.55)
	_pivot.rotation.x = lerp_angle(_pivot.rotation.x, pitch, 1.0 - exp(-7.0 * delta))
	_pivot.rotation.z = lerp_angle(_pivot.rotation.z, sin(p) * 0.1 * moving, k)
	_hips_offset(0.0, k)
	_bone(B_TORSO, Quaternion.IDENTITY, k)
	if moving > 0.5:
		# braçadas alternadas para a frente e pernas batendo
		_arm(B_ARM_L, -1.25 + sin(p) * 0.85, 0.2, k)
		_arm(B_ARM_R, -1.25 - sin(p) * 0.85, 0.2, k)
		_leg(0, sin(p * 2.0) * 0.35, 0.25, k)
		_leg(1, -sin(p * 2.0) * 0.35, 0.25, k)
		_bone(B_HEAD, Quaternion(Vector3.RIGHT, -0.6), k)
	else:
		# boiando: braços abertos remando, pernas pedalando
		_arm(B_ARM_L, sin(p) * 0.4, 0.55, k)
		_arm(B_ARM_R, -sin(p) * 0.4, 0.55, k)
		_leg(0, -0.3 + sin(p) * 0.4, 0.6 + cos(p) * 0.3, k)
		_leg(1, -0.3 - sin(p) * 0.4, 0.6 - cos(p) * 0.3, k)
		_bone(B_HEAD, Quaternion(Vector3.RIGHT, -0.15), k)
