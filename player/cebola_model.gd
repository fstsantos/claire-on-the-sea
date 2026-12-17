extends "res://player/dog_model.gd"
## Cebola, o cachorro da Claire: modelo 3D `cebola.glb` (malha estática gerada a
## partir de uma foto, sem esqueleto nem animações). O esqueleto, os pesos e as
## poses são do dog_model.gd; aqui fica só onde está cada parte do corpo dele na
## malha (unidades da malha, já alinhada, olhando para +Z; +X é a esquerda dele).


func _init() -> void:
	mesh_scene = preload("res://player/claire/cebola.glb")
	# as costas ficam a ~1,23 unidade das patas: 0,59 m, uns 3 cm abaixo das da
	# Charlotte (e a cabeça uns 2 cm abaixo da dela), como na vida real
	meters_per_unit = 0.48
	# na malha ele está ~6° de lado
	align_yaw = 0.1113
	# na foto ele olha para a câmera: a cabeça está virada ~25° para a esquerda dele
	neck_fix = -0.18
	head_fix = -0.26
	mid_x = -0.055
	feet_y = -0.873
	# a origem do nó (a bolinha de colisão) fica um pouco à frente do meio entre
	# as patas, embaixo do peito
	center_z = 0.185
	pivot_height = 0.36
	eye_height = 0.66
	leg_x = [0.119, -0.229, 0.156, -0.267]
	front_joints = [Vector3(0, 0.02, 0.38), Vector3(0, -0.30, 0.34), Vector3(0, -0.72, 0.36)]
	rear_joints = [Vector3(0, 0.08, -0.64), Vector3(0, -0.24, -0.66), Vector3(0, -0.58, -0.84)]
	body_bones = [
		Vector3(mid_x, 0.10, -0.55),  # bacia
		Vector3(mid_x, 0.10, 0.20),   # peito
		Vector3(mid_x, 0.22, 0.50),   # pescoço
		Vector3(mid_x, 0.42, 0.62),   # cabeça
		Vector3(mid_x, 0.34, -0.78),  # rabo
		Vector3(mid_x, 0.58, -0.92),  # ponta do rabo
	]
	# a pata de trás desce inclinada até o jarrete
	front_leg_z = [[-0.87, -0.75, -0.6, -0.3, 0.1], [0.46, 0.36, 0.34, 0.34, 0.38]]
	rear_leg_z = [[-0.87, -0.75, -0.6, -0.45, -0.3, -0.15, 0.1], [-0.72, -0.78, -0.84, -0.76, -0.68, -0.66, -0.66]]
	front_split_z = -0.15
	leg_top = [-0.30, -0.20]
	leg_fade = [0.22, 0.30]
	knee_y = [-0.30, -0.24]
	ankle_y = [-0.72, -0.58]
	# o rabo sobe da garupa e se enrola para a frente
	wag_axis = Vector3(0.0, 0.5, 0.85)
	sit_drop = 0.64
	# o pelo preto da foto fica escuro demais sob o sol do jogo
	fur_tint = Color(1.18, 1.16, 1.14)
	fur_roughness = 0.62
	fur_rim = 0.35


## Rabo: atrás e acima da garupa; a ponta é a parte mais alta.
func _tail_weight(p: Vector3) -> float:
	return smoothstep(-0.72, -0.80, p.z) * smoothstep(0.28, 0.38, p.y)


func _tail_tip(p: Vector3) -> float:
	return smoothstep(0.52, 0.64, p.y)


## Pescoço e cabeça pela distância até planos inclinados à frente do peito.
func _neck_weight(p: Vector3) -> float:
	return smoothstep(0.40, 0.56, p.z + (p.y - 0.2) * 0.45) * smoothstep(0.0, 0.18, p.y)


func _head_weight(p: Vector3) -> float:
	return maxf(smoothstep(0.60, 0.70, p.z + (p.y - 0.35) * 0.5) * smoothstep(0.20, 0.30, p.y),
			smoothstep(0.40, 0.48, p.y) * smoothstep(0.36, 0.46, p.z))


func _chest_weight(p: Vector3) -> float:
	return smoothstep(-0.25, 0.05, p.z)
